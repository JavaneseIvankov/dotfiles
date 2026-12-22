#!/usr/bin/env bash
# Types into the real leader menu inside a nested niri and checks what happens:
# the keys arrive, the right command is chosen, and the menu is really on screen.
# Commands are recorded, never run.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export REPO_ROOT QS_BIN="${QS_BIN:-qs}"
NIRI_BIN="${NIRI_BIN:-niri}"
FIXTURE="$REPO_ROOT/tests/fixtures/leader.kdl"
source "$REPO_ROOT/tests/lib/nested.sh"

# Super+E goes through the real wrapper, pointed at this checkout as the daily
# version, with a stand-in for the old menu it falls back to.
export SHELL_RELEASE_DIR="$TMP/release"
SHELL_PATH="$SHELL_RELEASE_DIR/current"
mkdir "$SHELL_RELEASE_DIR" "$TMP/bin"
ln -s "$REPO_ROOT/quickshell" "$SHELL_PATH"
printf '#!/bin/sh\necho old-menu >> "$COMMAND_LOG"\n' > "$TMP/bin/wlr-which-key"
chmod +x "$TMP/bin/wlr-which-key"
export PATH="$TMP/bin:$PATH"

start_niri outer "$REPO_ROOT/tests/fixtures/outer.kdl"
OUTER_RUNTIME="$XDG_RUNTIME_DIR" OUTER_DISPLAY="$WAYLAND_DISPLAY"
start_niri niri "$FIXTURE"

input() { XDG_RUNTIME_DIR="$OUTER_RUNTIME" WAYLAND_DISPLAY="$OUTER_DISPLAY" "$REPO_ROOT/tests/lib/input.py" "$@"; }
fail() { echo "FAIL: $*" >&2; tail -n 20 "$TMP/qs.log" >&2; exit 1; }
ipc() { "$QS_BIN" ipc -p "$SHELL_PATH" call "$@" 2>/dev/null; }
# Wait for a condition instead of guessing how long it takes.
until_ok() { local what="$1"; shift; for _ in $(seq 1 60); do "$@" && return; sleep 0.05; done; fail "$what (state: $(ipc leader state))"; }
state_has() { ipc leader state | grep -qF -- "$1"; }
last_command() { [[ "$(tail -n 1 "$COMMAND_LOG")" == "$1" ]]; }
on_screen() { "$NIRI_BIN" msg layers | grep -qF 'Namespace: "shell-leader"'; }
off_screen() { ! on_screen; }
open_menu() { input tap:super+e; until_ok "Super+E did not open the menu" state_has '"open":true'; until_ok "menu is open but not on screen" on_screen; sleep 0.15; }

"$QS_BIN" -p "$SHELL_PATH" > "$TMP/qs.log" 2>&1 &
SHELL_PID=$!
until_ok "shell did not start" ipc shell ping >/dev/null
off_screen || fail "menu is on screen before it is opened"
export SCREEN_SIZE="$("$NIRI_BIN" msg -j outputs | python3 -c 'import json,sys; o=list(json.load(sys.stdin).values())[0]["logical"]; print("%dx%d" % (o["width"], o["height"]))')"
sleep 0.3
grim "$TMP/before.png"

open_menu
grim "$TMP/menu.png"
[[ "$(magick compare -metric AE "$TMP/before.png" "$TMP/menu.png" null: 2>&1 | cut -d' ' -f1)" != 0 ]] || fail "opening the menu changed nothing on screen"
[[ -z "${LEADER_SHOTS:-}" ]] || cp "$TMP/menu.png" "$LEADER_SHOTS/menu.png"
echo "leader: Super+E puts the menu on screen"

input tap:esc
until_ok "Escape did not close the menu" state_has '"open":false'
until_ok "menu stayed on screen after Escape" off_screen

# Super held down across both keys, the way a fast Super+E, e is typed.
input down:super tap:e wait:300 tap:e wait:50 up:super
until_ok "Super+E then e with Super held did not reach Launch" state_has '"path":["e"]'
[[ -z "${LEADER_SHOTS:-}" ]] || { sleep 0.1; grim "$LEADER_SHOTS/launch.png"; }
input tap:backspace
until_ok "Backspace did not go up a level" state_has '"path":[]'
input tap:super+d
until_ok "d with Super held did not open Dictation" state_has '"path":["d"]'
grep -q super-d "$COMMAND_LOG" && fail "niri took Super+D while the menu was open"
input tap:esc
until_ok "menu stayed on screen" off_screen
input tap:super+d
until_ok "niri shortcuts did not come back after closing" last_command super-d
echo "leader: Super may stay held, and niri gets its shortcuts back"

open_menu; input tap:p tap:s
until_ok "p s did not choose Sleep" last_command 'swaylock --grace 0; systemctl suspend'
until_ok "menu stayed on screen after choosing" off_screen
open_menu; input tap:f tap:shift+m
until_ok "f M did not choose Thunar" last_command thunar
open_menu; input tap:f tap:m
until_ok "f m did not choose Yazi" last_command 'kitty -o confirm_os_window_close=0 --class yazi yazi'
count="$(wc -l < "$COMMAND_LOG")"
open_menu; input tap:z tap:9; sleep 0.2
state_has '"path":[]' || fail "an unknown key moved the menu"
[[ "$(wc -l < "$COMMAND_LOG")" == "$count" ]] || fail "an unknown key ran something"
input tap:esc; until_ok "menu stayed on screen" off_screen
echo "leader: keys choose the right commands, unknown keys do nothing"

# The first six rows, two per line: e s / f r / t d. Files & Search is the third.
row_y() { echo $((36 + 30 * $1 + 15)); }
left=$((${SCREEN_SIZE%x*} / 2 - 160)) right=$((${SCREEN_SIZE%x*} / 2 + 160))
open_menu; input click:"$left,$(row_y 1)"
until_ok "clicking Files & Search did not open it" state_has '"path":["f"]'
input click:"$((left - 130)),16"
until_ok "clicking back did not go up a level" state_has '"path":[]'
input click:"$((right + 135)),16"
until_ok "clicking close did not close the menu" off_screen
open_menu; input click:"$left,$((${SCREEN_SIZE#*x} - 20))"
until_ok "clicking outside did not close the menu" off_screen
[[ "$(wc -l < "$COMMAND_LOG")" == "$count" ]] || fail "clicking around ran something"
echo "leader: the mouse alone is enough"

# The recorder takes a screenshot the moment the command starts.
kill "$SHELL_PID"; wait "$SHELL_PID" 2>/dev/null || true
SHOT_ON_COMMAND="$TMP/on-command.png" "$QS_BIN" -p "$SHELL_PATH" >> "$TMP/qs.log" 2>&1 &
SHELL_PID=$!
until_ok "shell did not restart" ipc shell ping >/dev/null
for _ in 1 2 3; do
  open_menu; : > "$COMMAND_LOG"; input tap:s tap:s
  until_ok "s s did not choose a screenshot" test -s "$COMMAND_LOG"
  [[ "$(magick compare -metric AE "$TMP/before.png" "$TMP/on-command.png" null: 2>&1 | cut -d' ' -f1)" == 0 ]] || fail "the menu is visible in a screenshot taken from it"
done
echo "leader: the menu is never in its own screenshots"

# Without the recorder, on a menu whose only command is harmless.
kill "$SHELL_PID"; wait "$SHELL_PID" 2>/dev/null || true
input tap:super+e
until_ok "Super+E did not fall back to the old menu when the shell is off" last_command old-menu
cp -r "$REPO_ROOT/quickshell" "$TMP/harmless"
cat > "$TMP/harmless/generated/leader.json" <<'JSON'
{"root": {"kind": "submenu", "key": null, "label": "Leader", "children": [
  {"kind": "action", "key": "x", "label": "Harmless", "action": {"kind": "launch", "target": "x"},
   "command": "echo \"it's $ONLY_FROM_NIRI\" >> \"$COMMAND_LOG\""}
]}}
JSON
ln -sfn "$TMP/harmless" "$SHELL_PATH"
SHELL_COMMAND_RUNNER="" "$QS_BIN" -p "$SHELL_PATH" >> "$TMP/qs.log" 2>&1 &
SHELL_PID=$!
until_ok "shell did not start with the harmless menu" ipc shell ping >/dev/null
open_menu; input tap:x
until_ok "a chosen command did not run through niri" last_command "it's yes"
kill -STOP "$SHELL_PID"
input tap:super+e
until_ok "Super+E did not fall back to the old menu when the shell is stuck" last_command old-menu
kill -CONT "$SHELL_PID"
echo "leader: niri runs the command, and the old menu opens when the shell cannot"

if grep -nE '(^|[[:space:]])(ERROR|FATAL):|ReferenceError|TypeError|Unable to assign' "$TMP/qs.log"; then fail "QML errors in the log"; fi
echo "leader: PASS"
