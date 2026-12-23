# .zprofile

# User specific environment and startup programs
export XDG_CONFIG_HOME="$HOME/.config"
export PNPM_HOME="$HOME/.local/share/pnpm"
export PATH="$HOME/.local/bin:$PNPM_HOME:$PATH"
export QT_QPA_PLATFORMTHEME=qt6ct

# opencode
export PATH="$HOME/.opencode/bin:$PATH"
export PATH="$HOME/go:$PATH"

export EDITOR=/usr/bin/nvim
export VISUAL=/usr/bin/code


# Added by Antigravity CLI installer
export PATH="$HOME/.local/bin:$PATH"



# QODER_DISPATCHER_PATH v1
path=("$HOME/.qoder/entry" ${path:#"$HOME/.qoder/entry"})
export PATH
# END QODER_DISPATCHER_PATH v1
