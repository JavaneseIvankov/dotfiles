#!/usr/bin/env bash
# Nested-niri smoke test for the quickshell shell.
#
# Runs a private niri (nested in the live session) with its own runtime dir and
# IPC socket, launches quickshell against that display, and asserts:
#   1. quickshell loads the config (no QML errors)
#   2. a quickshell layer surface exists on the nested output
#   3. shell and leader IPC contracts answer and can toggle menu state
#   4. a screenshot can be captured
#
# Never touches the live session's waybar / wlr-which-key: the nested compositor
# has its own WAYLAND_DISPLAY and NIRI_SOCKET.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
QS_BIN="${QS_BIN:-qs}"
NIRI_BIN="${NIRI_BIN:-niri}"
FIXTURE="$REPO_ROOT/tests/fixtures/minimal.kdl"

TMP="$(mktemp -d /tmp/qs-smoke-XXXXXX)"
chmod 700 "$TMP"
SHELL_PID=""
NIRI_PID=""
cleanup() {
  set +e
  [[ -n "$SHELL_PID" ]] && kill "$SHELL_PID" 2>/dev/null
  [[ -n "$NIRI_PID" ]] && kill "$NIRI_PID" 2>/dev/null
  wait 2>/dev/null
  rm -rf "$TMP"
}
trap cleanup EXIT

echo "smoke: runtime dir $TMP"

# 1. Nested compositor. Keep the host WAYLAND_DISPLAY so niri can open its
#    winit window, but give it a private XDG_RUNTIME_DIR so its socket cannot
#    collide with the live session's.
# niri's winit backend needs the host Wayland socket to open its window, so
# expose the host display inside our private runtime dir via symlink.
HOST_RUNTIME="${XDG_RUNTIME_DIR:?XDG_RUNTIME_DIR must be set}"
HOST_DISPLAY="${WAYLAND_DISPLAY:?WAYLAND_DISPLAY must be set}"
ln -sf "$HOST_RUNTIME/$HOST_DISPLAY" "$TMP/$HOST_DISPLAY"

XDG_RUNTIME_DIR="$TMP" WAYLAND_DISPLAY="$HOST_DISPLAY" "$NIRI_BIN" -c "$FIXTURE" -- sleep 60 \
  > "$TMP/niri.log" 2>&1 &
NIRI_PID=$!

NIRI_SOCKET=""
for _ in $(seq 1 100); do
  NIRI_SOCKET="$(ls "$TMP"/niri.wayland-*.sock 2>/dev/null | head -1 || true)"
  [[ -n "$NIRI_SOCKET" ]] && break
  sleep 0.2
done
if [[ -z "$NIRI_SOCKET" ]]; then
  echo "FAIL: nested niri did not start" >&2
  tail -20 "$TMP/niri.log" >&2 || true
  exit 1
fi
# Niri names its IPC socket niri.<wayland-display>.<pid>.sock
WAYLAND_DISPLAY="$(basename "$NIRI_SOCKET" | sed -E 's/^niri\.(wayland-[0-9]+)\..*$/\1/')"
echo "smoke: nested niri on $WAYLAND_DISPLAY (socket $NIRI_SOCKET)"

export XDG_RUNTIME_DIR="$TMP"
export WAYLAND_DISPLAY
export NIRI_SOCKET
export QT_QPA_PLATFORM=wayland

# 2. Quickshell against the nested display.
"$QS_BIN" -p "$REPO_ROOT/quickshell" > "$TMP/qs.log" 2>&1 &
SHELL_PID=$!

for _ in $(seq 1 100); do
  if "$QS_BIN" ipc -p "$REPO_ROOT/quickshell" call shell ping 2>/dev/null | grep -q pong; then
    break
  fi
  sleep 0.2
done

if ! "$QS_BIN" ipc -p "$REPO_ROOT/quickshell" call shell ping 2>/dev/null | grep -q pong; then
  echo "FAIL: shell IPC did not answer" >&2
  tail -30 "$TMP/qs.log" >&2 || true
  exit 1
fi
echo "smoke: shell IPC answers"
SHELL_STATUS="$("$QS_BIN" ipc -p "$REPO_ROOT/quickshell" call shell status)"
if [[ "$SHELL_STATUS" != ok ]]; then
  echo "FAIL: shell status returned $SHELL_STATUS" >&2
  exit 1
fi

# Leader IPC is the menu boundary; explicit open/close and submenu traversal work.
"$QS_BIN" ipc -p "$REPO_ROOT/quickshell" call leader open >/dev/null
LEADER_OPEN="$("$QS_BIN" ipc -p "$REPO_ROOT/quickshell" call leader state)"
if ! grep -q '"open":true' <<<"$LEADER_OPEN"; then
  echo "FAIL: leader open did not open the menu" >&2
  echo "$LEADER_OPEN" >&2
  exit 1
fi
"$QS_BIN" ipc -p "$REPO_ROOT/quickshell" call leader close >/dev/null
LEADER_CLOSED="$("$QS_BIN" ipc -p "$REPO_ROOT/quickshell" call leader state)"
if ! grep -q '"open":false' <<<"$LEADER_CLOSED"; then
  echo "FAIL: leader close did not close the menu" >&2
  echo "$LEADER_CLOSED" >&2
  exit 1
fi
"$QS_BIN" ipc -p "$REPO_ROOT/quickshell" call leader open >/dev/null

# A submenu key updates state, Escape closes.
LEADER_OPEN="$("$QS_BIN" ipc -p "$REPO_ROOT/quickshell" call leader state)"
if ! grep -q '"open":true' <<<"$LEADER_OPEN"; then
  echo "FAIL: leader open did not leave the menu open" >&2
  echo "$LEADER_OPEN" >&2
  exit 1
fi
"$QS_BIN" ipc -p "$REPO_ROOT/quickshell" call leader press e >/dev/null
LEADER_CHILD="$("$QS_BIN" ipc -p "$REPO_ROOT/quickshell" call leader state)"
if ! grep -q '"path":\["e"\]' <<<"$LEADER_CHILD"; then
  echo "FAIL: leader press did not descend into the generated menu" >&2
  echo "$LEADER_CHILD" >&2
  exit 1
fi
"$QS_BIN" ipc -p "$REPO_ROOT/quickshell" call leader press Escape >/dev/null
LEADER_CLOSED="$("$QS_BIN" ipc -p "$REPO_ROOT/quickshell" call leader state)"
if ! grep -q '"open":false' <<<"$LEADER_CLOSED"; then
  echo "FAIL: Escape did not close the leader menu" >&2
  echo "$LEADER_CLOSED" >&2
  exit 1
fi
echo "smoke: shell status and leader open/close/traverse/escape IPC answers"

# shell and leader IPC, then layer surface.
for _ in $(seq 1 50); do
  if "$NIRI_BIN" msg layers 2>/dev/null | grep -q 'Namespace: "quickshell"'; then
    break
  fi
  sleep 0.2
done
if ! "$NIRI_BIN" msg layers 2>/dev/null | grep -q 'Namespace: "quickshell"'; then
  echo "FAIL: no quickshell layer surface on the nested output" >&2
  "$NIRI_BIN" msg layers >&2 || true
  tail -30 "$TMP/qs.log" >&2 || true
  exit 1
fi
echo "smoke: layer surface present"
if grep -nE '(^|[[:space:]])(ERROR|FATAL):|ReferenceError|TypeError' "$TMP/qs.log"; then
  echo "FAIL: Quickshell log contains QML/runtime errors" >&2
  exit 1
fi

# 4. Screenshot.
SHOT="${SMOKE_SCREENSHOT:-$TMP/shot.png}"
grim "$SHOT"
if [[ ! -s "$SHOT" ]]; then
  echo "FAIL: screenshot not produced" >&2
  exit 1
fi
echo "smoke: screenshot at $SHOT"
if [[ -n "${SMOKE_SCREENSHOT:-}" ]]; then
  cp "$SHOT" "${SMOKE_SCREENSHOT}" 2>/dev/null || true
fi
echo "smoke: PASS"
