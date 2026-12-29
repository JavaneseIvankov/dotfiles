
# for fixing zvm fzf integration issue 
# https://github.com/jeffreytse/zsh-vi-mode/issues/24 
ZVM_INIT_MODE=sourcing
ZVM_VI_INSERT_ESCAPE_BINDKEY=jk
YSU_MESSAGE_POSITION="after"

# Once per shell: loaded again by `source ~/.zshrc`, zsh-vi-mode wraps its own widgets
# until it recurses, and fzf-zsh looks for a config in ~/.fzf. New plugins: `exec zsh`.
if (( ! ${+DOTFILES_PLUGINS_LOADED} )); then
  eval "$(sheldon source)"
  typeset -g DOTFILES_PLUGINS_LOADED=1
fi

eval "$(sheldon completions --shell zsh)"
bindkey '^f' autosuggest-accept
# The fzf-zsh plugin only finds key bindings in a git install of fzf, not a packaged one.
command -v fzf >/dev/null && source <(fzf --zsh)
bindkey '^r' fzf-history-widget
