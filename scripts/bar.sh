#!/usr/bin/env bash
# The status bar: Quickshell's, or Waybar as the fallback. One of them, never both.
#
#   bar.sh use quickshell|waybar   choose the bar, now and after login
#   bar.sh toggle                  hide or show it
#   bar.sh mode                    switch between dock and float
#   bar.sh sync                    put the chosen bar on screen; Waybar when the
#                                  shell does not answer (login, shell start)
#   bar.sh fallback                Waybar until the shell is back
#   bar.sh status                  show which one is chosen and running
#
# The choice is one line in $XDG_STATE_HOME/dotfiles-shell/bar, for example
# "quickshell dock". Only this script writes it; the shell follows the file.
set -euo pipefail

here="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"
state="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles-shell/bar"
read -r chosen look _ < <(cat "$state" 2>/dev/null || true; echo) || true
chosen="${chosen:-waybar}"
look="${look:-dock}"

say() { echo "bar: $*"; }
ask() { "$here/shell-ipc.sh" bar "$1" 2>/dev/null; }
write() { mkdir -p "$(dirname "$state")"; echo "$1 $2" > "$state"; ask reload || true; }
answers() { ask state | grep -q '"enabled":true'; }
wait_for_shell() { for _ in $(seq 1 "$1"); do answers && return; sleep 0.1; done; return 1; }
# niri starts it, so it does not stop together with whatever called this script.
start_waybar() { niri msg action spawn-sh -- "'$here/waybar-variant.sh' ${1:-}" >/dev/null; }
stop_waybar() { pkill -x waybar || true; }

case "${1:-status}" in
  use)
    case "${2:-}" in
      quickshell)
        write quickshell "$look"
        if ! wait_for_shell 30; then
          write waybar "$look"
          echo "bar: the shell does not show its bar; keeping Waybar" >&2
          echo "see: journalctl --user -u dotfiles-shell" >&2
          exit 1
        fi
        ask reveal || true
        stop_waybar
        ;;
      waybar)
        write waybar "$look"
        start_waybar "$look"
        ;;
      *) sed -n '2,10p' "${BASH_SOURCE[0]}" >&2; exit 2 ;;
    esac
    say "$2"
    ;;
  toggle)
    # A bar that is meant to be Quickshell's but is not there: get any bar back.
    if [[ "$chosen" == quickshell ]] && answers; then ask toggle; else exec "$here/toggle-waybar.sh"; fi
    ;;
  mode)
    if [[ "$look" == dock ]]; then look=float; else look=dock; fi
    write "$chosen" "$look"
    if [[ "$chosen" != quickshell ]] || ! answers; then start_waybar "$look"; fi
    say "$look"
    ;;
  sync)
    # At login niri and the shell's unit both call this.
    exec 9> "${XDG_RUNTIME_DIR:?}/dotfiles-bar.lock"
    flock 9
    if [[ "$chosen" != quickshell ]]; then start_waybar "$look"; say waybar
    elif wait_for_shell "${BAR_WAIT:-50}"; then stop_waybar; say quickshell
    else start_waybar "$look"; say "waybar (the shell does not answer)"; fi
    ;;
  fallback)
    [[ "$chosen" == quickshell ]] || exit 0
    start_waybar "$look"
    say "waybar, until the shell is back"
    ;;
  status)
    say "chosen: $chosen $look"
    if answers; then say "running: quickshell"; fi
    if pgrep -x waybar >/dev/null; then say "running: waybar"; fi
    ;;
  *) sed -n '2,10p' "${BASH_SOURCE[0]}" >&2; exit 2 ;;
esac
