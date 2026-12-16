# ~/.zprofile — login shells only. zsh equivalent of ~/.bash_profile.
# Start Hyprland when logging in on the first virtual console (tty1), but not over ssh
# or in a terminal emulator.
if [[ -z ${WAYLAND_DISPLAY:-} && $(tty) == /dev/tty1 ]]; then
  exec Hyprland
fi
