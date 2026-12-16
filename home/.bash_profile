#
# ~/.bash_profile
#

[[ -f ~/.bashrc ]] && . ~/.bashrc
if [ -z "${WAYLAND_DISPLAY:-}" ] && [ "$(tty)" = /dev/tty1 ]; then
  exec Hyprland
fi


# Added by Antigravity CLI installer
export PATH="/home/roel/.local/bin:$PATH"
