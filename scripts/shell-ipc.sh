#!/usr/bin/env bash
# Ask the running Quickshell shell to do something: shell-ipc.sh sidebar key
set -euo pipefail
shell="${SHELL_RELEASE_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/dotfiles-shell}/current"
exec timeout 1 "${QS_BIN:-qs}" ipc -p "$shell" call "$@"
