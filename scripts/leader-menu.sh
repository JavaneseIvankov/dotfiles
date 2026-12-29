#!/usr/bin/env bash
# Super+E. Opens the Quickshell leader menu, or wlr-which-key when the shell is
# off, broken or stuck, so the key always opens a working menu.
#
#   leader-menu.sh          open the menu
#   leader-menu.sh on       use the Quickshell menu, now and after login
#   leader-menu.sh off      go back to wlr-which-key (and Waybar): the whole shell stops
#   leader-menu.sh status   show which one is in use
set -euo pipefail

# The short way, because the next letter may follow within 50 ms: starting `qs` to ask
# the shell takes longer than that. A version from before this answers something else.
if [[ "${SHELL_KEY_TRIED:-}" == silent ]]; then exec wlr-which-key; fi
if [[ "${1:-open}" == open ]] && command -v socat >/dev/null; then
  answer="$(socat -t1 -T1 - "UNIX-CONNECT:${XDG_RUNTIME_DIR:-}/dotfiles-menus.sock" 2>/dev/null <<< '{"op":"leader"}' || true)"
  if [[ "$answer" == *'"leader":true'* ]]; then exit 0; fi
  if [[ -z "$answer" ]]; then exec wlr-which-key; fi # off, or stuck
fi

repo="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/.." && pwd)"
unit=dotfiles-shell.service
shell="${SHELL_RELEASE_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/dotfiles-shell}/current"

ask() { timeout 1 "${QS_BIN:-qs}" ipc -p "$shell" call leader "$1" 2>/dev/null; }

case "${1:-open}" in
  open)
    if [[ -e "$shell/shell.qml" ]] && ask open >/dev/null; then exit 0; fi
    exec wlr-which-key
    ;;
  on)
    "$repo/scripts/shell-release.sh" path >/dev/null
    systemctl --user enable --now "$repo/systemd/user/$unit"
    for _ in $(seq 1 50); do
      if ask state >/dev/null; then echo "Super+E: Quickshell"; exit 0; fi
      sleep 0.1
    done
    echo "leader-menu: the shell does not answer; Super+E keeps using wlr-which-key" >&2
    echo "see: journalctl --user -u $unit" >&2
    exit 1
    ;;
  off)
    systemctl --user disable --now "$unit"
    "$repo/scripts/bar.sh" fallback
    "$repo/scripts/notifications.sh" fallback
    echo "Super+E: wlr-which-key"
    ;;
  status) if ask state >/dev/null; then echo "Super+E: Quickshell"; else echo "Super+E: wlr-which-key"; fi ;;
  *) sed -n '2,8p' "${BASH_SOURCE[0]}" >&2; exit 2 ;;
esac
