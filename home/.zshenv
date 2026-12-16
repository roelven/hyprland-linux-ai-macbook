# ~/.zshenv — read by EVERY zsh (login, interactive, ssh commands, scripts run with zsh).
# Keep it tiny and side-effect free: only environment.
export LANG=en_US.UTF-8
typeset -U path                      # no duplicate PATH entries
path=("$HOME/.local/bin" $path)
