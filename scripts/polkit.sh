#!/usr/bin/env bash
# Who asks for the password when a program needs an administrator. Only one can.
#
#   polkit.sh use quickshell   the shell's own window
#   polkit.sh use other        not the shell; polkit-mate-agent.service if there is one
#   polkit.sh status           show which one is chosen, and whether it is in use
#
# The choice is in $XDG_STATE_HOME/dotfiles-shell/polkit. Without the shell nobody
# asks; sudo in a terminal always works.
set -euo pipefail

here="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"
state="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles-shell/polkit"
other=polkit-mate-agent.service
chosen=other
if [[ -r "$state" ]]; then read -r chosen < "$state" || true; fi

ask() { "$here/shell-ipc.sh" password "$1" 2>/dev/null; }
has_other() { systemctl --user cat "$other" >/dev/null 2>&1; }
registered() { [[ "$(ask state)" == *'"registered":true'* ]]; }
choose() { mkdir -p "$(dirname "$state")"; echo "$1" > "$state"; ask reload || true; }
use_other() {
  choose other
  if ! has_other; then echo "polkit: there is no other one here, so nobody asks; sudo in a terminal works" >&2; return; fi
  systemctl --user enable --now "$other" || echo "polkit: $other did not start, so nobody asks" >&2
}

case "${1:-status}" in
  use)
    case "${2:-}" in
      quickshell)
        ask state >/dev/null || { echo "polkit: the shell does not answer or has no password window yet; keeping $chosen" >&2; exit 1; }
        if registered; then echo "polkit: quickshell"; exit; fi
        if has_other; then systemctl --user disable --now "$other" || echo "polkit: could not stop $other" >&2; fi
        choose other # one that could not register does not try again by itself
        choose quickshell
        for _ in $(seq 1 30); do
          if registered; then echo "polkit: quickshell"; exit; fi
          sleep 0.1
        done
        use_other
        echo "polkit: the shell could not register, is another password window running?" >&2
        exit 1
        ;;
      other) use_other; echo "polkit: other" ;;
      *) sed -n '2,9p' "${BASH_SOURCE[0]}" >&2; exit 2 ;;
    esac
    ;;
  status)
    echo "polkit: $chosen"
    if [[ "$chosen" == quickshell ]] && ! registered; then echo "polkit: but the shell is not registered, so nobody asks" >&2; fi
    ;;
  *) sed -n '2,9p' "${BASH_SOURCE[0]}" >&2; exit 2 ;;
esac
