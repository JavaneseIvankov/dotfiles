#!/usr/bin/env bash
# Who shows notifications: the Quickshell shell, or swaync as the fallback.
#
#   notifications.sh use quickshell|swaync   choose, now and after login
#   notifications.sh toggle                  open or close the list
#   notifications.sh sync                    put the chosen one in charge; swaync when
#                                            the shell does not answer (login, shell start)
#   notifications.sh fallback                swaync until the shell is back
#   notifications.sh status                  show which one is chosen and in charge
#
# The choice is in $XDG_STATE_HOME/dotfiles-shell/notifications. Only one program can
# own the D-Bus name; the other has to let go of it first.
set -euo pipefail

here="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"
state="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles-shell/notifications"
chosen="$(cat "$state" 2>/dev/null || echo swaync)"

say() { echo "notifications: $*"; }
ask() { "$here/shell-ipc.sh" "$@" 2>/dev/null; }
write() { mkdir -p "$(dirname "$state")"; echo "$1" > "$state"; ask notifications reload || true; }
answers() { ask notifications state | grep -q '"enabled":true'; }
try() { local times="$1"; shift; for _ in $(seq 1 "$times"); do "$@" && return; sleep 0.1; done; return 1; }
owner() {
  local pid
  pid="$(busctl --user status org.freedesktop.Notifications 2>/dev/null | sed -n 's/^PID=//p')" || true
  if [[ -n "$pid" ]]; then cat "/proc/$pid/comm"; else echo nobody; fi
}
shell_owns() { [[ "$(owner)" == q* ]]; } # qs or quickshell
# D-Bus starts one of these by itself when a notification finds nobody in charge.
stop_others() {
  systemctl --user stop swaync.service xfce4-notifyd.service 2>/dev/null || true
  pkill -x swaync || true
}
# niri starts it, so it does not stop together with whatever called this script.
start_swaync() {
  niri msg action spawn-sh -- 'pgrep -x swaync || GSK_RENDERER=vulkan exec swaync -c "$HOME/dotfiles/swaync/config.json" -s "$HOME/dotfiles/swaync/style.css"' >/dev/null
}
shell_takes_over() { try "$1" answers && { shell_owns || { stop_others; try 30 shell_owns; }; }; }
# The shell holds the name for as long as it runs.
shell_lets_go() { if shell_owns; then systemctl --user restart dotfiles-shell.service; fi; }

case "${1:-status}" in
  use)
    case "${2:-}" in
      quickshell)
        write quickshell
        if ! shell_takes_over 30; then
          write swaync
          start_swaync
          echo "notifications: the shell does not take over; keeping swaync" >&2
          echo "see: journalctl --user -u dotfiles-shell" >&2
          exit 1
        fi
        ;;
      swaync)
        write swaync
        shell_lets_go
        start_swaync
        ;;
      *) sed -n '2,10p' "${BASH_SOURCE[0]}" >&2; exit 2 ;;
    esac
    say "$2"
    ;;
  toggle) if [[ "$chosen" == quickshell ]] && answers; then ask sidebar notifications; else exec swaync-client -t; fi ;;
  sync)
    exec 9> "${XDG_RUNTIME_DIR:?}/dotfiles-notifications.lock"
    flock 9
    if [[ "$chosen" == quickshell ]] && shell_takes_over "${BAR_WAIT:-50}"; then say quickshell
    else start_swaync; say swaync; fi
    ;;
  fallback) if [[ "$chosen" == quickshell ]]; then start_swaync; say "swaync, until the shell is back"; fi ;;
  status) say "chosen: $chosen"; say "in charge: $(owner)" ;;
  *) sed -n '2,10p' "${BASH_SOURCE[0]}" >&2; exit 2 ;;
esac
