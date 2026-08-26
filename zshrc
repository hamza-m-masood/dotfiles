# options
setopt extended_glob    # equivalent to shopt -s extglob
setopt auto_cd          # equivalent to shopt -s autocd
setopt hist_append      # append to history instead of overwriting

# brew
eval "$(/opt/homebrew/bin/brew shellenv)"

# starship
eval "$(starship init zsh)"

# fzf
eval "$(fzf --zsh)"

# path
export PATH="/Users/hamzamasood/.bin:$PATH"
export PATH="/Users/hamzamasood/scripts:$PATH"
export PATH="/Users/hamzamasood/.local/bin:$PATH"
export PATH="/Users/hamzamasood/.config/emacs/bin:$PATH"
export GOPATH=/Users/hamzamasood/go
export PATH=$PATH:$GOPATH/bin
export PATH="/opt/homebrew/opt/openjdk/bin:$PATH"
export PATH="/Users/hamzamasood/Library/Python/3.9/bin:$PATH"
export PATH="/opt/homebrew/opt/node@22/bin:$PATH"
export PATH="${KREW_ROOT:-$HOME/.krew}/bin:$PATH"
export ATAC_KEY_BINDINGS="/Users/hamzamasood/.config/ATAC/keybindings.toml"
# ANTHROPIC_API_KEY is set in a local, untracked file — not committed here

# env vars
export SECOND_BRAIN="/Users/hamzamasood/Documents/second-brain"
export EDITOR='nvim'

# aliases
alias l="eza -l --no-user --no-time --icons --no-permissions --no-filesize"
alias ll="eza -l --no-user --icons"
alias la="ll -a"
alias lt="ll -aT"
alias llt="ll -aT"
alias vim=nvim
alias ..="cd .."
alias day="source day"
alias kx="kubectx"
alias k="kubectl"
alias kg="kubectl get"
alias sb="source second-brain"
alias grep='ggrep --color=auto -n'
alias dgrep='ggrep --color=auto -n -R -w'
alias sed='gsed'
alias awk='gawk'
# alias cat='bat'
alias vcat='cat'
alias zenv='. /Users/hamzamasood/scripts/zeebe-env.sh'

# yazi
function y() {
  local tmp="$(mktemp -t "yazi-cwd.XXXXXX")" cwd
  yazi "$@" --cwd-file="$tmp"
  if cwd="$(command cat -- "$tmp")" && [ -n "$cwd" ] && [ "$cwd" != "$PWD" ]; then
    builtin cd -- "$cwd"
  fi
  rm -f -- "$tmp"
}

# vim mode
source $(brew --prefix)/opt/zsh-vi-mode/share/zsh-vi-mode/zsh-vi-mode.plugin.zsh
# aut suggestions
source $(brew --prefix)/share/zsh-autosuggestions/zsh-autosuggestions.zsh

# atuin
export ATUIN_NOBIND="true"
eval "$(atuin init zsh)"

# bind atuin via zsh-vi-mode's hook (runs after zvm resets keymaps)
zvm_after_init() {
  bindkey '^r' atuin-search
  bindkey '^[[A' atuin-up-search  # up arrow
}

# zoxide
eval "$(zoxide init zsh)"

# kubech
source ~/.kubech/kubech
[[ -f ~/.kubech/completion/kubech.zsh ]] && source ~/.kubech/completion/kubech.zsh

# Google Cloud SDK
if [ -f '/Users/hamzamasood/Downloads/google-cloud-sdk/path.bash.inc' ]; then
  source '/Users/hamzamasood/Downloads/google-cloud-sdk/path.zsh.inc'
fi
if [ -f '/Users/hamzamasood/Downloads/google-cloud-sdk/completion.zsh.inc' ]; then
  source '/Users/hamzamasood/Downloads/google-cloud-sdk/completion.zsh.inc'
fi

# rust
. "$HOME/.cargo/env"

# wt
if command -v wt >/dev/null 2>&1; then eval "$(command wt config shell init zsh)"; fi
