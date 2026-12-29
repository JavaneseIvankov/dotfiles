#!/usr/bin/env bash
# How the Quickshell shell looks. A theme is a file in themes/ with only what differs
# from quickshell/components/Tokens.qml; saving the chosen one shows at once.
#
#   theme.sh pick        choose one from a menu
#   theme.sh use NAME    now and after login
#   theme.sh list        all of them
#   theme.sh status      the chosen one, and what is wrong with it
#
# The choice is in $XDG_STATE_HOME/dotfiles-shell/theme. What a theme can set is in
# docs/shell-design.md.
set -euo pipefail

here="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"
themes="${SHELL_THEMES_DIR:-$here/../themes}"
themes="$(cd "$themes" && pwd)"
state="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles-shell/theme"
own=flexoki-dark

ask() { "$here/shell-ipc.sh" theme "$@" 2>/dev/null; }
list() { (cd "$themes" && printf '%s\n' *.json) | sed 's/\.json$//'; }
chosen() { if [[ -s "$state" ]]; then basename "$(cat "$state")" .json; else echo "$own"; fi; }
problems() { ask state | python3 -c 'import json, sys; print("\n".join(json.load(sys.stdin)["problems"]))' 2>/dev/null || true; }

use() {
  if [[ ! -f "$themes/$1.json" ]]; then
    echo "theme: no such theme: $1. There are: $(list | paste -sd' ')" >&2
    exit 1
  fi
  mkdir -p "$(dirname "$state")"
  echo "$themes/$1.json" > "$state"
  ask reload || true
}

pick() {
  # As in menus.sh: the shell answers in fuzzel's place when it is chosen for that.
  if [[ "$("$here/menus.sh" status)" == "menus: quickshell" ]]; then
    if "$here/menu-bin/fuzzel" --press theme; then exit 0; fi
    export MENU_NAME=theme PATH="$here/menu-bin:$PATH"
  fi
  local name wrong
  name="$(list | fuzzel --dmenu --no-sort -p "THEME:")" || exit 0
  [[ -n "$name" ]] || exit 0
  use "$name"
  wrong="$(problems)"
  [[ -z "$wrong" ]] || notify-send --transient --hint=boolean:swaync-bypass-dnd:true "Theme $name" "$wrong"
}

case "${1:-status}" in
  pick) pick ;;
  use)
    [[ -n "${2:-}" ]] || { sed -n '2,12p' "${BASH_SOURCE[0]}" >&2; exit 2; }
    use "$2"
    echo "theme: $2"
    problems
    ;;
  list) list ;;
  status) echo "theme: $(chosen)"; problems ;;
  *) sed -n '2,12p' "${BASH_SOURCE[0]}" >&2; exit 2 ;;
esac
