#!/usr/bin/env bash
# Bootstrap this MacBook Air (Arch Linux + Hyprland) from this repository.
#
#   bootstrap/install.sh             do it for real (asks for sudo when needed)
#   bootstrap/install.sh --dry-run   only print what would be done
#
# Assumes a working base Arch install (bootloader, user, network) and that you are
# logged in as the normal user. Safe to re-run: files are backed up, packages use --needed.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DRY=0
[[ "${1:-}" == "--dry-run" ]] && DRY=1

run()  { if ((DRY)); then printf '[dry-run] %s\n' "$*"; else "$@"; fi; }
step() { printf '\n==> %s\n' "$*"; }
# Commands that may legitimately fail outside a graphical login session.
soft() { if ((DRY)); then printf '[dry-run] %s\n' "$*"; else "$@" || printf '    (skipped: %s - run again after logging in)\n' "$1"; fi; }

if [[ $EUID -eq 0 ]]; then
    echo "Run this as your normal user, not root (it uses sudo where needed)." >&2
    exit 1
fi

step "1/9  Packages"
mapfile -t PKGS < <(grep -vE '^\s*(#|$)' "$REPO/bootstrap/packages.txt")
run sudo pacman -S --needed "${PKGS[@]}"

step "2/9  User config into ~/.config"
if [[ "$REPO" != "$HOME/.config" ]]; then
    # Copies the tracked config (and .git, so ~/.config becomes this repo). Existing files are kept.
    run mkdir -p "$HOME/.config"
    run cp -an "$REPO/." "$HOME/.config/"
else
    echo "    repo already lives in ~/.config"
fi

step "3/9  Home dotfiles (existing ones are backed up as *.~N~)"
for f in "$REPO"/home/.[!.]* "$REPO"/home/*; do
    [[ -f "$f" ]] || continue
    run install -Dm644 --backup=numbered "$f" "$HOME/$(basename "$f")"
done

step "4/9  System files into /etc"
while IFS= read -r f; do
    rel="${f#"$REPO/system"}"
    run sudo install -Dm644 --backup=numbered "$f" "$rel"
done < <(find "$REPO/system" -type f | sort)
run sudo ln -sf /usr/share/zoneinfo/Europe/Berlin /etc/localtime
run sudo sed -i 's/^#\(en_US\.UTF-8 UTF-8\)/\1/' /etc/locale.gen
run sudo locale-gen
run sudo udevadm control --reload
soft sudo udevadm trigger /dev/uinput

step "5/9  Services"
run sudo systemctl enable --now NetworkManager.service bluetooth.service systemd-timesyncd.service
run sudo systemctl daemon-reload
run sudo systemctl start systemd-zram-setup@zram0.service
soft systemctl --user enable --now pipewire.socket pipewire-pulse.socket wireplumber.service gnome-keyring-daemon.socket

step "6/9  Wallpaper and folders"
run install -Dm644 "$REPO/assets/wallpaper.png" "$HOME/Pictures/wallpaper.png"
run mkdir -p "$HOME/Documents" "$HOME/Downloads" "$HOME/Applications"

step "7/9  Git identity, Nautilus (Finder-style) and font settings"
run git config --global user.name "Roel"
run git config --global user.email "hello@roelvanderven.com"
soft gsettings set org.gnome.nautilus.preferences default-folder-viewer 'list-view'
soft gsettings set org.gnome.nautilus.list-view use-tree-view true
soft gsettings set org.gnome.nautilus.list-view default-visible-columns "['name', 'size', 'type', 'date_modified']"
soft gsettings set org.gnome.desktop.interface font-name 'Inter 10'
soft gsettings set org.gnome.desktop.interface document-font-name 'Inter 10'
soft gsettings set org.gnome.desktop.interface monospace-font-name 'MesloLGS Nerd Font Mono 10'
soft gsettings set org.gnome.desktop.interface font-antialiasing 'grayscale'
soft gsettings set org.gnome.desktop.interface font-hinting 'slight'
soft gsettings set org.gnome.desktop.interface text-scaling-factor 1.1
run fc-cache -f
soft xdg-mime default org.gnome.Nautilus.desktop inode/directory

step "8/9  zsh: oh-my-zsh, the passion theme (pinned + checksum-verified), command-not-found database"
# ~/.zshrc itself came from home/ in step 3. oh-my-zsh is a plain git clone (no installer script).
if [[ -d "$HOME/.oh-my-zsh" ]]; then
    echo "    ~/.oh-my-zsh already present"
else
    run git clone --depth 1 https://github.com/ohmyzsh/ohmyzsh.git "$HOME/.oh-my-zsh"
fi
# Third-party theme (ChesterYue/ohmyzsh-theme-passion). Pinned to the commit that was reviewed.
THEME_URL="https://raw.githubusercontent.com/ChesterYue/ohmyzsh-theme-passion/7f06398c0a3c046f80f6162047b64a1c0ab7f76d/passion.zsh-theme"
THEME_SHA256="3a0781bfc9e745cb45dd79d33f803d0920526929146b1fadc8f46088ed2b90ff"
THEME_FILE="$HOME/.oh-my-zsh/custom/themes/passion.zsh-theme"
run mkdir -p "$(dirname "$THEME_FILE")"
run curl -fsSL -o "$THEME_FILE" "$THEME_URL"
if ((DRY)); then
    echo "[dry-run] verify sha256 of $THEME_FILE"
elif ! echo "$THEME_SHA256  $THEME_FILE" | sha256sum -c - >/dev/null; then
    rm -f "$THEME_FILE"
    echo "passion theme checksum mismatch - removed it, not using it" >&2
    exit 1
fi
run sudo pkgfile -u

step "9/9  Claude Code CLI (npm, user prefix)"
run npm config set prefix "$HOME/.local"
run npm install -g @anthropic-ai/claude-code

cat <<'EOF'

==> Done. What this script cannot do for you (needs you, a browser, or a password):

  1. Reboot once. The Broadcom Wi-Fi driver (wl, built by DKMS) and the udev rule load at boot.
     Log in on tty1: ~/.bash_profile starts Hyprland, which autostarts the bar, wallpaper,
     idle daemon and ydotoold.
  2. GitHub:       gh auth login --hostname github.com --git-protocol https --web
                   gh auth setup-git
  3. Keyring:      the first app that saves a password (Geary, Vibe, gh) asks you to create the
                   gnome-keyring password. Pick one you will remember.
  4. Spotify:      run `spotify-launcher` once (it downloads Spotify's own client), then log in.
                   Wayland flags are already in ~/.config/spotify-launcher.conf.
  5. Vibe desktop: download the AppImage in a browser (the link sits behind a Cloudflare check):
                   https://chat.mistral.ai/download/vibe-desktop/linux-appimage?from=docs
                   chmod +x it and put it in ~/Applications/vibe-desktop/, then run it once.
  6. Geary:        add your mail account. For iCloud use an app-specific password, IMAP on
                   imap.mail.me.com (TLS) and SMTP on smtp.mail.me.com with StartTLS (port 587).
  7. Firefox:      sign in to sync your profile.
  7a. Login shell: run  chsh -s /usr/bin/zsh  (asks your password). Hyprland starts from ~/.zprofile on tty1.
  7b. Secrets:     put API keys/tokens for zsh in ~/.zshrc.local (sourced by ~/.zshrc, never committed).
  8. Antigravity CLI (optional, was installed with its own script):
                   curl -fsSL https://antigravity.google/cli/install.sh | bash
                   Read the script first if you want to.
EOF
