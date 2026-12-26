#!/usr/bin/env bash
# Menus to pick from: shown by the Quickshell shell, or by fuzzel as the fallback.
#
#   menus.sh apps                    the app launcher
#   menus.sh calendar                the month below the clock
#   menus.sh focus                   the one thing you do now, and your tasks
#   menus.sh park                    write down a thought for later
#   menus.sh switch|cliphist|todo|…  any menu of fuzzel-utils
#   menus.sh use quickshell|fuzzel   choose who shows them
#   menus.sh modes inline|chips|off  prefixes in the launcher (experiment)
#   menus.sh status                  show which one is chosen
#
# The same menu again closes it, another one takes its place. fuzzel-utils does not
# know the difference: scripts/menu-bin/fuzzel answers in fuzzel's place, and hands
# over to the real one when the shell does not answer.
# The choice is in $XDG_STATE_HOME/dotfiles-shell/menus.
set -euo pipefail

here="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"
state="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles-shell/menus"
chosen=fuzzel
if [[ -r "$state" ]]; then read -r chosen < "$state" || true; fi
stand_in="$here/menu-bin/fuzzel"

# The quick way for these, which a shortcut starts directly. It comes back here when the
# shell does not answer ("silent"), or is one from before it ("old").
tried="${SHELL_KEY_TRIED:-}"
unset SHELL_KEY_TRIED
if [[ "$tried" == silent ]]; then chosen=fuzzel; fi
case "${1:-status}" in
  use|modes|mode|status|calendar) ;;
  *) if [[ "$chosen" == quickshell && -z "$tried" ]] && command -v zsh >/dev/null; then exec "$here/shell-key" "$@"; fi ;;
esac

case "${1:-status}" in
  use)
    case "${2:-}" in
      quickshell)
        if ! "$here/shell-ipc.sh" menus state >/dev/null 2>&1; then
          echo "menus: the shell does not answer or has no menus yet; keeping $chosen" >&2
          exit 1
        fi
        ;;
      fuzzel) ;;
      *) sed -n '2,12p' "${BASH_SOURCE[0]}" >&2; exit 2 ;;
    esac
    mkdir -p "$(dirname "$state")"
    echo "$2" > "$state"
    echo "menus: $2"
    ;;
  modes)
    case "${2:-}" in
      inline|chips|off) ;;
      *) sed -n '2,12p' "${BASH_SOURCE[0]}" >&2; exit 2 ;;
    esac
    mkdir -p "$(dirname "$state")"
    echo "$2" > "$(dirname "$state")/picker-modes"
    "$here/shell-ipc.sh" menus modes 2>/dev/null || true
    echo "modes: $2"
    ;;
  mode)
    # Asked by the shell: a list of fuzzel-utils inside the launcher, named "$3" there.
    export MENU_NAME="$3" PATH="$here/menu-bin:$PATH"
    exec fuzzel-utils "$2"
    ;;
  status) echo "menus: $chosen" ;;
  calendar)
    "$here/shell-ipc.sh" menus calendar 2>/dev/null ||
      exec kitty --hold cal -3
    ;;
  focus)
    # Without the shell, or with one from before this: the plain list there always was.
    if [[ "$chosen" == quickshell ]] && "$stand_in" --focus; then exit 0; fi
    exec "$here/menus.sh" todo
    ;;
  park)
    if [[ "$chosen" == quickshell ]]; then
      # "park@4": it is open already, and only waits for the question.
      if [[ "${MENU_NAME:-}" != park@* ]] && "$stand_in" --press park; then exit 0; fi
      export MENU_NAME="${MENU_NAME:-park}" PATH="$here/menu-bin:$PATH"
    fi
    text="$(fuzzel --dmenu --lines 0 --prompt "PARK: " --placeholder "what came up, for later" < /dev/null)" || exit 0
    if [[ "$text" == *[![:space:]]* ]]; then exec "$here/tasks.sh" park "$text"; fi
    ;;
  apps) if [[ "$chosen" == quickshell ]]; then exec "$stand_in" --apps; else exec fuzzel; fi ;;
  *)
    if [[ "$chosen" == quickshell ]]; then
      if "$stand_in" --press "$1"; then exit 0; fi
      export MENU_NAME="$1" PATH="$here/menu-bin:$PATH"
    fi
    exec fuzzel-utils "$@"
    ;;
esac
