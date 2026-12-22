autoload -Uz compinit
compinit
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'
zstyle ':completion:*' menu select


eval "$(zoxide init zsh --cmd cd)"

DOTFILES="$HOME/dotfiles"
source $DOTFILES/zsh/history-settings.zsh
source $DOTFILES/zsh/plugins-settings.zsh

alias syndot='$DOTFILES/install.sh'
alias n='nvim'
alias nn='nvim .'
alias lg='lazygit'
alias lzd='lazydocker'
alias pn='pnpm'
alias batcon='~/scripts/ideapad-battery-conservation.sh'
alias pa='php artisan'
alias task='go-task'
alias open='xdg-open'
alias codex='~/.config/nvm/versions/node/v24.18.0/bin/codex'
alias fm='yazi'
alias quit='exit'

alias -g H='| head'
alias -g L='| less'
alias -g G='| grep'
alias -g F='| fzf'
alias -g W='| wc -l'
alias -g J='| jq .'
alias -g T="| tr -d '\n' "
alias -g C="| wl-copy"

hash -d code='/home/arundaya/Documents/Workspace/Code_Stuff'
hash -d coll='/home/arundaya/Documents/College\ Docs'
hash -d dl='/home/arundaya/Downloads'

export PATH="/home/arundaya/.config/herd-lite/bin:$PATH"
export PHP_INI_SCAN_DIR="/home/arundaya/.config/herd-lite/bin:$PHP_INI_SCAN_DIR"
export GOPATH="/home/arundaya/go"
export PATH="$GOPATH/bin:$PATH"
export PATH="/home/arundaya/.cargo/bin:$PATH"

# Added by Antigravity CLI installer
export PATH="/home/arundaya/.local/bin:$PATH"

export NVM_DIR="$HOME/.config/nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"  # This loads nvm
[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"  # This loads nvm bash_completion

# 9Router configuration (URL is not secret; keys live in .zshrc.local)
export NINEROUTER_URL="http://localhost:20128"

# TaskForge vault pin — without this the CLI warns whenever cwd is outside the vault
export TASKFORGE_VAULT="$HOME/Documents/Workspace/simple-vault"

# Pi notifications (pi-notify): audible cue alongside the desktop notification.
# Inherited by every profile and by piw launches, so it is set once here.
export PI_NOTIFY_SOUND_CMD='paplay /usr/share/sounds/freedesktop/stereo/complete.oga'

# Local secrets (API keys, tokens) — gitignored, never versioned
[ -f "$HOME/dotfiles/zsh/.zshrc.local" ] && source "$HOME/dotfiles/zsh/.zshrc.local"

# QODER_DISPATCHER_PATH v1
path=("$HOME/.qoder/entry" ${path:#"$HOME/.qoder/entry"})
export PATH
# END QODER_DISPATCHER_PATH v1

# dropstone
export PATH=/home/arundaya/.dropstone/bin:$PATH

export PATH="/home/arundaya/.revyl/bin:$PATH"
export PATH="/home/arundaya/.docker/sbx/bin:$PATH"
