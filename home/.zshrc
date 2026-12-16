# ~/.zshrc
#
# Ported from my macOS zsh config to Arch Linux. Not a 1:1 copy:
# the changes are noted inline as "Mac:". This file is tracked in a PUBLIC git repo
# (home/.zshrc), so keep secrets out of it. Put tokens and API keys in ~/.zshrc.local,
# which is loaded at the end and is never committed.

# Opt-in startup profiling: `ZSH_PROF=1 zsh -i -c exit`
# Mac: zsh/zprof was loaded on every shell, which slows every startup.
[[ -n $ZSH_PROF ]] && zmodload zsh/zprof

# --- Environment -------------------------------------------------------------
# LANG and PATH (~/.local/bin) live in ~/.zshenv so ssh commands and scripts get them too.
# Mac: also had yarn and pyenv-shims paths, /usr/local/bin and SSH_KEY_PATH. None apply here.

# --- pyenv (only when installed) ----------------------------------------------
# Mac: `eval "$(pyenv init -)"` ran unconditionally, which errors in every new shell
# when pyenv is missing. Install with `sudo pacman -S pyenv` to activate it.
(( $+commands[pyenv] )) && eval "$(pyenv init -)"

# --- oh-my-zsh ------------------------------------------------------------------
# Mac: the path was /Users/roel/.oh-my-zsh, and antigen loaded oh-my-zsh a second time
# (then `source $ZSH/oh-my-zsh.sh` loaded it again). Antigen is gone; oh-my-zsh loads once.
export ZSH="$HOME/.oh-my-zsh"

# "passion" is a third-party theme (ChesterYue/ohmyzsh-theme-passion), kept in
# $ZSH/custom/themes. It needs `bc`. It redraws the prompt every second (TMOUT, set by the theme).
ZSH_THEME="passion"

ENABLE_CORRECTION="true"
COMPLETION_WAITING_DOTS="true"
zstyle ':omz:update' mode reminder     # remind about updates instead of auto-pulling code

# Mac: command-not-found was an antigen bundle. On Arch it needs the `pkgfile` package.
plugins=(git git-prompt command-not-found)

# Mac: fpath was extended after antigen had already run compinit, so ~/.zfunc was ignored.
# It has to be set before oh-my-zsh runs compinit.
fpath=("$HOME/.zfunc" $fpath)
zstyle ':completion:*' menu select

source "$ZSH/oh-my-zsh.sh"

# The passion theme sets TMOUT=1 to redraw its clock every second. Measured on this laptop that costs
# about 5% of a CPU core per idle terminal (1.1% at 5 s, 0.3% at 15 s), which drains the battery.
# Off by default. For a live clock set it to e.g. TMOUT=5 in ~/.zshrc.local.
TMOUT=0

# --- Plugins that were antigen bundles on the Mac --------------------------------
# Arch packages instead of cloned repos: zsh-autosuggestions, zsh-syntax-highlighting.
# Syntax highlighting has to be sourced last. Mac: also had zsh-nvm (see README notes: nvm
# refuses to run when npm's `prefix` is set, as it is here for the Claude Code CLI).
for _p in /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh \
          /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh; do
    [[ -r $_p ]] && source "$_p"
done
unset _p

# --- Helpers ---------------------------------------------------------------------
# Time ten interactive startups. Mac: used /usr/bin/time (not installed on Arch) and
# defaulted to $SHELL, which is bash here. zsh's own `time` works everywhere.
timezsh() {
    local sh=${1:-zsh}
    local i
    for i in {1..10}; do time $sh -i -c exit; done
}

# Machine-local and secret settings (never committed).
[[ -r ~/.zshrc.local ]] && source ~/.zshrc.local

[[ -n $ZSH_PROF ]] && zprof
