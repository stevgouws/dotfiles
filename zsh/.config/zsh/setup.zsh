# https://www.youtube.com/watch?v=9U8LCjuQzdct
# https://www.youtube.com/watch?v=9U8LCjuQzdc
# https://ohmyposh.dev/docs/installation/fonts

# zsh colors module
autoload -U colors && colors

ZINIT_HOME="${XDG_DATA_HOME:-${HOME}/.local/share}/zinit/zinit.git"
[ ! -d $ZINIT_HOME ] && mkdir -p "$(dirname $ZINIT_HOME)"
[ ! -d $ZINIT_HOME/.git ] && git clone https://github.com/zdharma-continuum/zinit.git "$ZINIT_HOME"

source "${ZINIT_HOME}/zinit.zsh"

if [[ -f "/opt/homebrew/bin/brew" ]]; then
 # If you're using macOS, you'll want this enabled to make brew installed packages available in your path
  eval "$(/opt/homebrew/bin/brew shellenv)"
fi

# Manual steps
# brew install jandedobbeleer/oh-my-posh/oh-my-posh
# also need to manually install font: https://ohmyposh.dev/docs/installation/fonts#nerd-fonts
# oh-my-posh font install meslo # shouldn't be needed if we used brew to install nerd-fonts in Brewfile.base
# brew install fzf
#
eval "$(oh-my-posh init zsh --config $HOME/.config/ohmyposh/zen.toml)"

# Vim mode
# typeset -g ZVM_ESCAPE_KEYTIMEOUT=0
#bindkey -v
# zinit ice depth=1
# zinit light jeffreytse/zsh-vi-mode # feels slow???

## Add in zsh plugins
zinit light zsh-users/zsh-syntax-highlighting
zinit light zsh-users/zsh-completions
zinit light Aloxaf/fzf-tab

# Disable autosuggestions in repos where history suggestions are noisy
if [[ $PWD != $HOME/projects/practice && $PWD != $HOME/projects/practice/glob ]]; then
  zinit light zsh-users/zsh-autosuggestions
fi

# Load completions
fpath=(~/.config/zsh/completions $fpath)
autoload -U compinit && compinit

zinit cdreplay -q

# Use Neovim when terminal programs need a text editor.
export EDITOR=nvim
export VISUAL=nvim

# Keybindings
# Use Emacs-style line editing explicitly. When $EDITOR/$VISUAL contains "vi"
# (for example, nvim), Zsh can otherwise start in the viins keymap, where
# Alt+T is not bound to transpose-words.
bindkey -e

# Open the current command line in $VISUAL (Ctrl-X, then Ctrl-E). Mimic behaviour of Bash/readline.
# Make the edit-command-line function available for lazy loading.
autoload -Uz edit-command-line
# Register that function as a Zsh Line Editor widget.
zle -N edit-command-line
bindkey '^X^E' edit-command-line

# Allow forward/backward search to filter by partial history completion
bindkey '^n' history-search-forward
bindkey '^p' history-search-backward

# Forward-delete key (fn+Delete) isn't bound by default without oh-my-zsh's
# key-bindings module, so it self-inserts a literal "~" instead of deleting.
bindkey '^[[3~' delete-char

# History
HISTSIZE=5000
HISTFILE=~/.zsh_history
SAVEHIST=$HISTSIZE
HISTDUP=erase # erase duplicates
setopt appendhistory
# setopt sharehistory # share across instances
setopt hist_ignore_space # in case you don't want sensitive info to be saved, prefix with space
setopt hist_ignore_all_dups
setopt hist_save_no_dups
setopt hist_ignore_dups
setopt hist_find_no_dups

# Completion styling
# zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}' # make matches case-insensitive
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*' menu no
zstyle ':fzf-tab:complete:cd:*' fzf-preview 'ls --color $realpath'
zstyle ':fzf-tab:complete:__zoxide_z:*' fzf-preview 'ls --color $realpath'

export PATH="/opt/homebrew/opt/grep/libexec/gnubin:$PATH" # use GNU grep instead of BSD(mac) grep  

# Aliases
alias ls='ls --color'
alias grep='grep --color=auto'
alias fgrep='fgrep -F --color=auto'
alias egrep='egrep -E --color=auto'
alias vim='nvim'
alias c='clear'
alias l='ls -la'

# Pick one of package.json's "admin:" scripts with fzf (previewing its command) and run it with pnpm;
# extra args are passed through
admin() {
  local picked
  picked=$(jq -r '.scripts | to_entries[] | select(.key | startswith("admin:")) | "\(.key | ltrimstr("admin:"))\t\(.value)"' package.json |
    fzf --delimiter='\t' --with-nth=1 --preview='echo {2}' --preview-window=down,3,wrap) || return
  pnpm run "admin:${picked%%$'\t'*}" "$@"
}

# Shell integrations
eval "$(fzf --zsh)"
eval "$(zoxide init --cmd cd zsh)"

# print grey & reset colour
echo "${fg[grey]}Loaded setup.zsh…${reset_color}"

alias alacritty="/Applications/Alacritty.app/Contents/MacOS/alacritty"

export PATH="$HOME/.config/scripts:$PATH"

# Disable terminal flow control so Ctrl-S can be used as the tmux prefix instead of freezing output
stty -ixon

# Always start tmux for new shell
# if [[ -z "$TMUX_PANE" ]]; then
#   tmux new-session -A -s dotfiles -c "$HOME/dotfiles"
# fi

# Tab width: `tabs` sets the terminal tab stops (cat, unpaged output);
# less expands tabs itself and ignores terminal stops, so set -x too.
# Only when output goes to a terminal: piped or captured output would otherwise get the escape codes.
[[ -t 1 ]] && tabs -2
# --mouse lets the scroll wheel, or a swipe in a phone SSH app like Termius, scroll less (and so git
# diffs through delta). Without it, tmux hands the scroll to less, which ignores it.
export LESS="-R -x2 --mouse"

