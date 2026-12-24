#!/usr/bin/env bash
# idle.service with the real swayidle, seconds instead of minutes, and "Keep screen on"
# in the real sidebar. Locking, sleeping and the display are stand-ins.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export REPO_ROOT QS_BIN="${QS_BIN:-qs}"
NIRI_BIN="${NIRI_BIN:-niri}"
[[ -x /usr/bin/swayidle ]] || { echo "idle: SKIPPED, swayidle is not installed"; exit 0; }
source "$REPO_ROOT/tests/lib/nested.sh"
source "$REPO_ROOT/tests/lib/bar.sh"

use_bar "quickshell dock"
start_shell
until_ok "the bar is not on screen" layer shell-bar

# The stand-ins are for swayidle only: the test itself talks to niri.
export IDLE_LOG="$TMP/idle"; : > "$IDLE_LOG"
mkdir "$TMP/idle-bin"
fake() { printf '#!/bin/sh\n%s\n' "$2" > "$TMP/idle-bin/$1"; chmod +x "$TMP/idle-bin/$1"; }
fake niri 'echo "display $3" >> "$IDLE_LOG"'
fake systemctl 'echo "$1" >> "$IDLE_LOG"'
fake lock 'echo locked >> "$IDLE_LOG"'
fake systemd-ac-power "[ -e '$TMP/plugged-in' ]"
command="$(sed -n '/^ExecStart=/,/[^\\]$/p' "$REPO_ROOT/systemd/user/idle.service" | sed -e 's/^ExecStart=//' -e 's/\\$//' | tr '\n' ' ')"
command="${command//%h\/dotfiles\/scripts\/lock-before-sleep/$TMP/idle-bin/lock}"
command="${command/timeout 300/timeout 2}"; command="${command/timeout 330/timeout 3}"; command="${command/timeout 900/timeout 4}"
[[ "$command" == *"timeout 2 "*"timeout 3 "*"timeout 4 "* && "$command" != *%h* ]] || fail "the service changed, this test did not: $command"
PATH="$TMP/idle-bin:$PATH" bash -c "exec $command" > "$TMP/swayidle.log" 2>&1 & NIRI_PIDS+=("$!")
IDLE_PID=$!
said() { [[ "$(tr '\n' ',' < "$IDLE_LOG")" == "$1" ]]; }
wake() { input tap:esc; sleep 0.4; : > "$IDLE_LOG"; }

sleep 0.5; wake
sleep 5; kill -0 "$IDLE_PID" || fail "swayidle ended: $(cat "$TMP/swayidle.log")"
said "locked,display power-off-monitors,suspend," || fail "on battery: $(cat "$IDLE_LOG")"
input tap:esc
until_ok "a key did not turn the display on" said "locked,display power-off-monitors,suspend,display power-on-monitors,"
echo "idle: locks, turns the display off, sleeps on battery, and a key brings the display back"

touch "$TMP/plugged-in"; wake
sleep 5; said "locked,display power-off-monitors," || fail "plugged in: $(cat "$IDLE_LOG")"
echo "idle: does not sleep when plugged in"
rm "$TMP/plugged-in"

at_awake() { ipc sidebar state | grep -qF '"row":"awake"'; }
switch_awake() {
  input tap:super+a until:sidebar_has_keyboard tap:shift+h wait:200
  for _ in 1 2 3 4 5 6; do at_awake && break; input tap:down; sleep 0.1; done
  at_awake || fail "no Keep screen on in the sidebar: $(ipc sidebar state)"
  input tap:enter wait:100 tap:esc
}
switch_awake; until_ok "Keep screen on did not turn on" layer shell-awake
wake; sleep 6; said "" || fail "Keep screen on did not hold it off: $(cat "$IDLE_LOG")"
switch_awake; until_ok "Keep screen on did not turn off" no_layer shell-awake
wake; sleep 5; said "locked,display power-off-monitors,suspend," || fail "after Keep screen on: $(cat "$IDLE_LOG")"
echo "idle: Keep screen on holds all of it off, for as long as it is on"
