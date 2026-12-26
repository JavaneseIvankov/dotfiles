#!/usr/bin/env bash
# How long from "open" until the first picture, on the real graphics card, and the memory.
#
#   frame-latency.sh                  the launcher's window as it is: kept ready
#   frame-latency.sh new              a window made for each opening, to compare
#   frame-latency.sh warm halftone    with a theme of themes/
#
# It runs a copy of quickshell/ with frame-latency.qml as its root, on the desktop you are
# looking at, but it cannot be seen, clicked or typed in. Runtime folder, state and D-Bus
# are its own: a second shell would take the menu socket away from the one in use.
set -euo pipefail

here="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
repo="$(cd "$here/../../../.." && pwd)"
how="${1:-warm}" theme="${2:-flexoki-dark}"
[[ "$how" == warm || "$how" == new ]] || { sed -n '2,6p' "$0" >&2; exit 2; }
[[ -r "$repo/themes/$theme.json" ]] || { echo "no theme $theme" >&2; exit 2; }

tmp="$(mktemp -d)"
trap 'kill "${pid:-}" 2>/dev/null || true; wait 2>/dev/null || true; rm -rf "$tmp"' EXIT
mkdir -m 700 "$tmp/runtime"
cp -r "$repo/quickshell" "$tmp/shell"
cp "$here/frame-latency.qml" "$tmp/shell/shell.qml"
window="$tmp/shell/modules/WarmWindow.qml"
sed -i 's/mask: root.opened ? null : nothing/mask: nothing/; s/sourceComponent: root.content/&; opacity: 0.004/' "$window"
# If WarmWindow.qml was rewritten these no longer match, and it would be in the way.
grep -q 'mask: nothing' "$window" && grep -q 'opacity: 0.004' "$window" ||
  { echo "modules/WarmWindow.qml has changed: adapt the sed above first" >&2; exit 1; }

: > "$tmp/log"
display="$WAYLAND_DISPLAY"
[[ "$display" == /* ]] || display="$XDG_RUNTIME_DIR/$display"
env HOW="$how" THEME="$(jq -c . "$repo/themes/$theme.json")" WAYLAND_DISPLAY="$display" XDG_RUNTIME_DIR="$tmp/runtime" \
  XDG_STATE_HOME="$tmp/state" DBUS_SESSION_BUS_ADDRESS=unix:path=/nonexistent DBUS_SYSTEM_BUS_ADDRESS=unix:path=/nonexistent \
  "${QS_BIN:-qs}" -p "$tmp/shell" > "$tmp/log" 2>&1 &
pid=$!
for _ in $(seq 1 300); do
  if grep -q "RESULT done" "$tmp/log" || ! kill -0 "$pid" 2>/dev/null; then break; fi
  sleep 0.1
done
echo "$how window, $theme"
sed 's/\x1b\[[0-9;]*m//g' "$tmp/log" | grep -E "RESULT .* ms|RESULT [0-9]+ apps" | sed 's/.*RESULT /  /' ||
  { tail -20 "$tmp/log" >&2; exit 1; }
awk '/^Pss:/ { printf "  memory when closed again: %d MB (Pss)\n", $2 / 1024 }' "/proc/$pid/smaps_rollup"
