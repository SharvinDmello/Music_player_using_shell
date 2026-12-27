# 🎧 Terminal Music Player

A lightweight music player for the Linux terminal, written in a single Bash script. It uses `mpv` to play and `fzf` to search.

## 🚀 Features

- **Search & play**: fuzzy-search your library and play one or several songs.
- **Shuffle**: play your whole library in random order.
- **Favorites**: add, remove and shuffle favorites. They are saved between sessions.
- **Sleep timer**: stops the music after the number of minutes you set.
- **Next / previous** controls while playing.
- **Desktop notifications** with the current song (optional).
- Plays MP3, FLAC, M4A, OGG, OPUS and WAV.

## 📋 Requirements

Bash 4+, `mpv`, `fzf`, and optionally `notify-send` for notifications.

```bash
sudo apt install mpv fzf libnotify-bin
```

## 📖 Usage

| Command | What it does |
| --- | --- |
| `./music_player.sh` | Open the menu |
| `./music_player.sh ~/Music/SONGS` | Use this music folder (remembered) |
| `./music_player.sh --shuffle` | Shuffle everything right away |
| `./music_player.sh --favorites` | Shuffle favorites right away |
| `./music_player.sh --help` | Show help |

The default folder is `~/Music`. You can also change it from the menu.

## ⌨️ Controls while playing

| Key | Action |
| --- | --- |
| `Space` | Pause / play |
| `n` or `>` | Next song |
| `p` or `<` | Previous song |
| `←` / `→` | Seek |
| `9` / `0` | Volume down / up |
| `q` | Back to menu |

## 🗂️ Saved data

Favorites and the music folder are stored in `~/.config/terminal-music-player/`.
