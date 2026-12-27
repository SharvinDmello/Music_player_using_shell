#!/usr/bin/env bash

CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/terminal-music-player"
DIR_FILE="$CONFIG_DIR/music_dir"
FAV_FILE="$CONFIG_DIR/favorites"
KEYS_FILE="$CONFIG_DIR/mpv_keys.conf"
SLEEP_UNTIL=0

if [[ -t 1 ]]; then
    BOLD=$'\e[1m' RED=$'\e[31m' GREEN=$'\e[32m' CYAN=$'\e[36m' RESET=$'\e[0m'
else
    BOLD='' RED='' GREEN='' CYAN='' RESET=''
fi

info() { printf '%s\n' "${GREEN}$*${RESET}"; }
error() { printf '%s\n' "${RED}$*${RESET}" >&2; }

usage() {
    cat <<USAGE
Usage: ${0##*/} [OPTION] [MUSIC_FOLDER]

  -s, --shuffle     shuffle all songs right away
  -f, --favorites   shuffle your favorites right away
  -h, --help        show this help

MUSIC_FOLDER is remembered for next time.
USAGE
}

notify() {
    if command -v notify-send >/dev/null; then
        notify-send "$1" "$2" 2>/dev/null
    fi
}

check_deps() {
    local cmd missing=()
    for cmd in mpv fzf shuf timeout; do
        command -v "$cmd" >/dev/null || missing+=("$cmd")
    done
    if ((${#missing[@]})); then
        error "Missing: ${missing[*]}"
        echo "On Ubuntu/Debian: sudo apt install mpv fzf coreutils" >&2
        exit 1
    fi
}

set_music_dir() {
    local dir="${1/#\~/$HOME}"
    if [[ -z "$dir" ]] || ! dir=$(CDPATH='' cd -- "$dir" 2>/dev/null && pwd); then
        error "Folder not found: $1"
        return 1
    fi
    MUSIC_DIR="$dir"
    printf '%s\n' "$MUSIC_DIR" >"$DIR_FILE"
}

ask_music_dir() {
    local dir
    read -rep "Music folder: " dir || return 1
    set_music_dir "$dir" && info "Using $MUSIC_DIR"
}

load_music_dir() {
    if [[ -f "$DIR_FILE" ]]; then
        MUSIC_DIR=$(<"$DIR_FILE")
    else
        MUSIC_DIR="$HOME/Music"
    fi
    while [[ ! -d "$MUSIC_DIR" ]]; do
        error "Music folder not found: $MUSIC_DIR"
        ask_music_dir || [[ -t 0 ]] || exit 1
    done
}

list_songs() {
    (cd -- "$MUSIC_DIR" && find -L . -type f \( \
        -iname '*.mp3' -o -iname '*.flac' -o -iname '*.m4a' -o \
        -iname '*.ogg' -o -iname '*.opus' -o -iname '*.wav' \) 2>/dev/null) |
        sed 's|^\./||' | sort
}

pick_songs() {
    mapfile -t SONGS < <(list_songs | fzf --multi --reverse --prompt="$1 > " \
        --header="TAB: mark several | ENTER: confirm | ESC: cancel")
    if ((${#SONGS[@]} == 0)); then
        echo "No songs selected."
        return 1
    fi
    SONGS=("${SONGS[@]/#/$MUSIC_DIR/}")
}

write_keys() {
    cat >"$KEYS_FILE" <<'KEYS'
n quit 0
> quit 0
p quit 11
< quit 11
q quit 12
Q quit 12
KEYS
}

play_songs() {
    local songs=("$@") i=0 total=$# title left limit
    while ((i < total)); do
        limit=0
        if ((SLEEP_UNTIL)); then
            left=$((SLEEP_UNTIL - $(date +%s)))
            if ((left <= 0)); then
                end_timer
                return
            fi
            limit=$left
        fi

        title=$(basename -- "${songs[i]}")
        title="${title%.*}"
        printf '\n%s\n' "${BOLD}${CYAN}♪ [$((i + 1))/$total] $title${RESET}"
        echo "SPACE pause | n next | p previous | 9/0 volume | arrows seek | q menu"
        notify "Now Playing" "$title"

        timeout --foreground "$limit" \
            mpv --no-video --input-conf="$KEYS_FILE" -- "${songs[i]}"
        case $? in
            0) i=$((i + 1)) ;;
            11) i=$((i > 0 ? i - 1 : 0)) ;;
            4 | 12 | 130) return ;;
            124) end_timer; return ;;
            *) error "Could not play: ${songs[i]}"; i=$((i + 1)) ;;
        esac
    done
}

search_play() {
    pick_songs "Play" && play_songs "${SONGS[@]}"
}

shuffle_play() {
    mapfile -t SONGS < <(list_songs | shuf)
    if ((${#SONGS[@]} == 0)); then
        error "No songs found in $MUSIC_DIR"
        return 1
    fi
    play_songs "${SONGS[@]/#/$MUSIC_DIR/}"
}

have_favorites() {
    [[ -s "$FAV_FILE" ]] || { echo "No favorites added yet!"; return 1; }
}

add_favorites() {
    pick_songs "Add to favorites" || return
    local song
    for song in "${SONGS[@]}"; do
        grep -qxF -- "$song" "$FAV_FILE" || printf '%s\n' "$song" >>"$FAV_FILE"
    done
    info "Favorites updated!"
}

remove_favorites() {
    have_favorites || return
    local remove rest
    remove=$(fzf --multi --reverse --prompt="Remove > " \
        --header="TAB: mark several | ENTER: remove | ESC: cancel" <"$FAV_FILE")
    [[ -n "$remove" ]] || { echo "Nothing removed."; return; }
    rest=$(grep -vxF -- "$remove" "$FAV_FILE")
    printf '%s' "${rest:+$rest$'\n'}" >"$FAV_FILE"
    info "Favorites updated!"
}

play_favorites() {
    have_favorites || return
    mapfile -t SONGS < <(shuf "$FAV_FILE")
    play_songs "${SONGS[@]}"
}

set_timer() {
    local mins
    read -rp "Stop music after how many minutes? (0 = off): " mins || return
    if [[ ! "$mins" =~ ^[0-9]{1,4}$ ]]; then
        error "Please enter a whole number of minutes."
    elif ((10#$mins == 0)); then
        SLEEP_UNTIL=0
        info "Sleep timer off."
    else
        SLEEP_UNTIL=$(($(date +%s) + 10#$mins * 60))
        info "Timer set. Now pick something to play."
    fi
}

end_timer() {
    SLEEP_UNTIL=0
    info "Sleep timer ended. Music stopped."
    notify "Sleep Timer" "Timer ended. Music stopped."
}

menu() {
    local choice left timer
    while true; do
        left=$((SLEEP_UNTIL - $(date +%s)))
        if ((left > 0)); then
            timer="$(((left + 59) / 60)) min left"
        else
            SLEEP_UNTIL=0
            timer="off"
        fi
        cat <<MENU

${BOLD}${CYAN}=== 🎧 Terminal Music Player ===${RESET}
Folder: $MUSIC_DIR
Favorites: $(grep -c '' "$FAV_FILE")   Sleep timer: $timer

 1. Search & play
 2. Shuffle all songs
 3. Play favorites
 4. Add favorites
 5. Remove favorites
 6. Sleep timer
 7. Change music folder
 q. Quit
MENU
        read -rp "Choose an option: " choice || break
        case "$choice" in
            1) search_play ;;
            2) shuffle_play ;;
            3) play_favorites ;;
            4) add_favorites ;;
            5) remove_favorites ;;
            6) set_timer ;;
            7) ask_music_dir ;;
            q | Q) break ;;
            *) error "Invalid choice. Try again!" ;;
        esac
    done
    echo "Goodbye 🎵"
}

main() {
    local action=menu dir=''
    while (($#)); do
        case "$1" in
            -h | --help) usage; exit ;;
            -s | --shuffle) action=shuffle_play ;;
            -f | --favorites) action=play_favorites ;;
            -*) error "Unknown option: $1"; usage >&2; exit 2 ;;
            *) dir="$1" ;;
        esac
        shift
    done

    check_deps
    mkdir -p "$CONFIG_DIR" && touch "$FAV_FILE" && write_keys || exit 1
    if [[ -n "$dir" ]]; then
        set_music_dir "$dir" || exit 1
    else
        load_music_dir
    fi
    "$action"
}

main "$@"
