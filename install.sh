#!/usr/bin/env bash
set -euo pipefail

link() {
  src="$1"
  dest="$2"
  sudo_flag="${3:-}"   # optional: "sudo" if we need root

  if [ -e "$dest" ] && [ ! -L "$dest" ]; then
    echo "Backing up $dest to ${dest}.bak"
    if [ "$sudo_flag" = "sudo" ]; then
      sudo mv "$dest" "${dest}.bak"
    else
      mv "$dest" "${dest}.bak"
    fi
  fi

  if [ -L "$dest" ]; then
    echo "Removing existing symlink $dest"
    if [ "$sudo_flag" = "sudo" ]; then
      sudo rm "$dest"
    else
      rm "$dest"
    fi
  fi

  echo "Linking $dest -> $src"
  [ "$sudo_flag" = "sudo" ] || mkdir -p "$(dirname "$dest")"
  if [ "$sudo_flag" = "sudo" ]; then
    sudo ln -s "$src" "$dest"
  else
    ln -s "$src" "$dest"
  fi
}

# User-level configs
link "$HOME/dotfiles/nvim" "$HOME/.config/nvim"
link "$HOME/dotfiles/ModuleVim" "$HOME/.config/mvim"
link "$HOME/dotfiles/fuzzel" "$HOME/.config/fuzzel"
link "$HOME/dotfiles/hypr" "$HOME/.config/hypr"
link "$HOME/dotfiles/lazygit" "$HOME/.config/lazygit"
link "$HOME/dotfiles/zed" "$HOME/.config/zed"
link "$HOME/dotfiles/zsh/sheldon" "$HOME/.config/sheldon"
link "$HOME/dotfiles/waybar" "$HOME/.config/waybar"
link "$HOME/dotfiles/swaync" "$HOME/.config/swaync"
link "$HOME/dotfiles/xremap" "$HOME/.config/xremap"
link "$HOME/dotfiles/kanata" "$HOME/.config/kanata"
link "$HOME/dotfiles/hyprwhspr" "$HOME/.config/hyprwhspr"
link "$HOME/dotfiles/hyprwhspr-id" "$HOME/.config/hyprwhspr-id"
link "$HOME/dotfiles/swaylock" "$HOME/.config/swaylock"
link "$HOME/dotfiles/tmux" "$HOME/.config/tmux"
link "$HOME/dotfiles/sioyek" "$HOME/.config/sioyek"
link "$HOME/dotfiles/niri" "$HOME/.config/niri"
link "$HOME/dotfiles/wlr-which-key" "$HOME/.config/wlr-which-key"
link "$HOME/dotfiles/nirimap" "$HOME/.config/nirimap"
link "$HOME/dotfiles/walker" "$HOME/.config/walker"
link "$HOME/dotfiles/wl-kbptr" "$HOME/.config/wl-kbptr"
link "$HOME/dotfiles/code/argv.json" "$HOME/.config/Code/argv.json"
link "$HOME/dotfiles/lektra" "$HOME/.config/lektra"
link "$HOME/dotfiles/activitywatch/aw-server-rust.toml" "$HOME/.config/activitywatch/aw-server-rust/config.toml"
link "$HOME/dotfiles/activitywatch/awatcher.toml" "$HOME/.config/awatcher/config.toml"
mkdir -p "$HOME/.config/kitty"
link "$HOME/dotfiles/kitty/quick-access-terminal.conf" "$HOME/.config/kitty/quick-access-terminal.conf"
# A kitty.conf of this machine stays in use: it only needs the one line that is in ours.
if [ -e "$HOME/.config/kitty/kitty.conf" ] && [ ! -L "$HOME/.config/kitty/kitty.conf" ]; then
  echo "Keeping your kitty.conf. For the colours of the shell's theme, add at its end: globinclude ../tethershell/kitty.conf"
else
  link "$HOME/dotfiles/kitty/kitty.conf" "$HOME/.config/kitty/kitty.conf"
fi

# Pi agent dir + profiles. Definition only: models.json and auth.json hold
# credentials (inline apiKeys, OAuth tokens) and stay machine-local.
mkdir -p "$HOME/.pi/agent" "$HOME/.pi/profiles/assistant"
link "$HOME/dotfiles/pi/agent/settings.json" "$HOME/.pi/agent/settings.json"
link "$HOME/dotfiles/pi/agent/AGENTS.md" "$HOME/.pi/agent/AGENTS.md"
link "$HOME/dotfiles/pi/agent/mcp.json" "$HOME/.pi/agent/mcp.json"
link "$HOME/dotfiles/pi/profiles/assistant/settings.json" "$HOME/.pi/profiles/assistant/settings.json"
link "$HOME/dotfiles/pi/profiles/assistant/AGENTS.md" "$HOME/.pi/profiles/assistant/AGENTS.md"

# Shared extension: auto-discovered from <agent dir>/extensions, so one file
# linked into each agent dir behaves identically in every profile.
mkdir -p "$HOME/.pi/agent/extensions" "$HOME/.pi/profiles/assistant/extensions"
link "$HOME/dotfiles/pi/extensions/notify-context.ts" "$HOME/.pi/agent/extensions/notify-context.ts"
link "$HOME/dotfiles/pi/extensions/notify-context.ts" "$HOME/.pi/profiles/assistant/extensions/notify-context.ts"
link "$HOME/dotfiles/pi/extensions/voice-vim-hold.ts" "$HOME/.pi/agent/extensions/voice-vim-hold.ts"
link "$HOME/dotfiles/pi/extensions/voice-vim-hold.ts" "$HOME/.pi/profiles/assistant/extensions/voice-vim-hold.ts"
link "$HOME/dotfiles/pi/extensions/retry-503-unlimited.ts" "$HOME/.pi/agent/extensions/retry-503-unlimited.ts"
link "$HOME/dotfiles/pi/extensions/retry-503-unlimited.ts" "$HOME/.pi/profiles/assistant/extensions/retry-503-unlimited.ts"


mkdir -p "$HOME/.local/bin"
link "$HOME/dotfiles/scripts" "$HOME/scripts"
link "$HOME/dotfiles/scripts/restart-touchpad.sh" "$HOME/.local/bin/restart-touchpad"
# On PATH for every tool shell: the assistant calls `apps`, not a path.
link "$HOME/dotfiles/scripts/apps" "$HOME/.local/bin/apps"
# Installs AppImages with their icon and desktop entry.
link "$HOME/dotfiles/scripts/appimage" "$HOME/.local/bin/appimage"
link "$HOME/dotfiles/scripts/ub-tunnel.sh" "$HOME/.local/bin/ub-tunnel"
link "$HOME/dotfiles/scripts/mouse-chord" "$HOME/.local/bin/mouse-chord"
link "$HOME/dotfiles/scripts/piw" "$HOME/.local/bin/piw"
link "$HOME/dotfiles/scripts/piw" "$HOME/.local/bin/pi-assistant"

# Menus: fuzzel-utils, a private repo and a submodule here. Fetched only when the folder is
# empty, because an update would take a folder in use off its branch.
menus="$HOME/dotfiles/scripts/fuzzel-utils"
if [ ! -f "$menus/Makefile" ]; then
  echo "Fetching fuzzel-utils..."
  GIT_TERMINAL_PROMPT=0 git -C "$HOME/dotfiles" submodule update --init scripts/fuzzel-utils ||
    echo "fuzzel-utils not fetched. It is private: run 'gh auth login' and 'gh auth setup-git', then install.sh again"
fi
if [ -f "$menus/Makefile" ] && command -v go >/dev/null 2>&1; then
  echo "Building fuzzel-utils..."
  make -C "$menus" install || echo "fuzzel-utils build failed; its menus will not open"
fi

# Waybar window taskbar (cffi/niri-taskbar): a Rust cdylib, built from a pinned
# upstream commit into ~/.local/lib/waybar. Skips itself when already current.
if command -v cargo >/dev/null 2>&1; then
  echo "Building niri-taskbar..."
  "$HOME/dotfiles/scripts/build-niri-taskbar.sh" || echo "niri-taskbar build failed; Waybar will run without it"
fi

# Systemd user units
mkdir -p "$HOME/.config/systemd/user"
for unit in "$HOME/dotfiles/systemd/user"/*.service; do
  [ -e "$unit" ] || continue
  link "$unit" "$HOME/.config/systemd/user/$(basename "$unit")"
done

# ActivityWatch: the server and the Wayland watcher, without aw-qt, which would start a
# second server on the same port. Only where the bundle is installed.
aw="$HOME/.local/share/activitywatch"
if [ -x "$aw/aw-server-rust/aw-server-rust" ] && [ -x "$aw/aw-awatcher" ] && command -v systemctl >/dev/null 2>&1; then
  echo "Enabling ActivityWatch..."
  { systemctl --user daemon-reload && systemctl --user enable --now aw-server-rust.service aw-awatcher.service; } ||
    echo "ActivityWatch not enabled; run 'systemctl --user enable --now aw-server-rust aw-awatcher' after login"
fi

for entry in "$HOME/dotfiles/desktop-entry"/*.desktop; do
  [ -e "$entry" ] || continue
  link "$entry" "$HOME/.local/share/applications/$(basename "$entry")"
done

link "$HOME/dotfiles/zsh/.zshrc" "$HOME/.zshrc"
link "$HOME/dotfiles/zsh/.zprofile" "$HOME/.zprofile"
link "$HOME/dotfiles/.gitconfig" "$HOME/.gitconfig"
