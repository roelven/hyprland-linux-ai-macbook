# MacBook Air (Arch + Hyprland) — config and recovery

Dotfiles and bootstrap for `Charon`, a 2013 MacBook Air 11" (MacBookAir6,1: Haswell, Intel HD 5000,
Broadcom BCM4360 Wi-Fi via `broadcom-wl-dkms`, Cirrus CS4208 audio).

This repository **is** `~/.config` (the `.git` directory lives there), so most of it is plain
config files in place. A `.gitignore` whitelist keeps everything else in `~/.config` out
(browser profile, app sessions, credentials).

## What is in here

| Path | What it is |
|---|---|
| `hypr/` | Hyprland (Lua config), hypridle, hyprlock, hyprpaper |
| `quickshell/shell.qml` | Top bar + control center (Wi-Fi, Bluetooth, battery, audio, brightness, keyboard backlight) |
| `spotify-launcher.conf` | Run Spotify natively on Wayland |
| `kitty/kitty.conf` | Terminal: Meslo Nerd Font, padding, starts zsh |
| `firefox/user.js` | Firefox 110% UI+page scale. Copy into your profile dir (`~/.config/mozilla/firefox/<profile>/`) |
| `fontconfig/fonts.conf` | Grayscale antialiasing + light hinting; Inter (UI), Meslo (mono), Noto Color Emoji |
| `mimeapps.list`, `gtk-3.0/bookmarks` | Default apps (Nautilus for folders), file manager sidebar |
| `home/` | Dotfiles copied to `~` (`.bash_profile` starts Hyprland on tty1, `.bashrc`, `AGENTS.md`) |
| `system/etc/` | System files copied to `/etc` (Wi-Fi driver config, zram, udev rule for `ydotool`, hostname, locale, keymap) |
| `assets/wallpaper.png` | Wallpaper used by hyprpaper |
| `bootstrap/packages.txt` | Explicitly installed pacman packages |
| `bootstrap/install.sh` | Applies all of the above to a fresh machine |

## Recovering the machine

1. Install a base Arch system (bootloader, user `roel`, network) and log in as that user.
2. Get this repository (it is public, so no login is needed):
   ```sh
   sudo pacman -S --needed git
   git clone https://github.com/roelven/hyprland-linux-ai-macbook ~/config-restore
   ```
3. Preview, then run the bootstrap:
   ```sh
   ~/config-restore/bootstrap/install.sh --dry-run
   ~/config-restore/bootstrap/install.sh
   ```
   It copies this repo (with its `.git`) into `~/.config`, so `~/.config` becomes the repository.
   After that you can delete `~/config-restore`.
4. Reboot, log in on tty1 (Hyprland starts by itself), then do the manual steps the script prints
   at the end (GitHub token, keyring password, Spotify/Vibe/Geary sign-ins).

## zsh notes

`home/.zshrc` was ported from a macOS config, not copied. Differences worth knowing:

- **oh-my-zsh** is a plain git clone in `~/.oh-my-zsh` (loaded once; the old config loaded it twice via antigen).
  Autosuggestions, syntax highlighting and completions come from pacman packages.
- **Theme `passion`** is third-party (ChesterYue/ohmyzsh-theme-passion). The bootstrap downloads it pinned to a
  reviewed commit and verifies a SHA-256. It needs `bc`.
- **No ticking clock.** The theme redraws the prompt every second, which costs ~5% of a CPU core per idle terminal on
  this laptop. `TMOUT=0` turns it off; set `TMOUT=5` in `~/.zshrc.local` for ~1%.
- **No nvm.** `nvm` refuses to run while npm's `prefix` is set, which the Claude Code CLI install needs. Node comes from pacman.
- **zsh is the login shell** (`chsh -s /usr/bin/zsh`, a manual step). `~/.zprofile` starts Hyprland on tty1 (what
  `~/.bash_profile` used to do; that file stays as a fallback), and `~/.zshenv` sets `PATH`/`LANG` for every zsh,
  including `ssh host command`. Scripts with a `#!/bin/bash` line still run under bash, which is correct.
- **Secrets** go in `~/.zshrc.local`, which is never committed.

## Deliberately not in this repo

- **Secrets and sessions:** the Firefox profile, GitHub token (lives in the gnome-keyring), mail
  account settings (Geary), Spotify and Vibe app data, `~/.npmrc`, shell history.
- **Machine identity:** `/etc/machine-id`, `/etc/fstab`, bootloader config, user passwords.
  Those belong to the Arch install itself.
- **Large downloads:** the Vibe AppImage (get it from Mistral) and Spotify's client
  (`spotify-launcher` fetches and verifies it).

## Working on it

Config changes are committed as they are made, so any one of them can be reverted with
`git revert <commit>`. Notes for AI agents working on this machine are in `home/AGENTS.md`
(installed to `~/AGENTS.md`).
