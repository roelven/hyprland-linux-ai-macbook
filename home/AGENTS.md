# Machine notes for AI agents

- Arch Linux on a 2013/2014 MacBook Air 11" (Haswell, Intel HD 5000, Broadcom Wi-Fi via wl-dkms).
- Compositor: Hyprland. Config: ~/.config/hypr/ (reloads on save, or `hyprctl reload`).
- Shell/GUI: Quickshell. Config: ~/.config/quickshell/shell.qml (live reload on save).
- Take a screenshot to check your work: `grim /tmp/shot.png`.
- Commit config changes to git before and after each change so they can be reverted.
- Do not touch the wl blacklist in /etc/modprobe.d/broadcom-wl.conf or the dkms package.
- Use pacman for system packages. Ask before removing packages or editing /etc.
