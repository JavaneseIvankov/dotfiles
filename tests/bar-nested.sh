#!/usr/bin/env bash
# The bar in a nested niri with real windows, and every button clicked. Programs,
# sound, tray and player are stand-ins (tests/lib/nested.sh).
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export REPO_ROOT QS_BIN="${QS_BIN:-qs}"
NIRI_BIN="${NIRI_BIN:-niri}"
source "$REPO_ROOT/tests/lib/nested.sh"
source "$REPO_ROOT/tests/lib/bar.sh"

window kitty; until_ok "the first window did not open" windows 1
window unknown-app; until_ok "the second window did not open" windows 2
use_bar "quickshell dock"
start_shell
until_ok "the bar is not on screen" layer shell-bar
until_ok "the bar is not drawn" shows 25 8 100f0f
shot bar

# Left: menu, apps, workspaces 1 and 2, the two windows, terminal; 30 px each.
input click:15,15
until_ok "the menu button did not open the menu" layer shell-leader
input click:15,15
until_ok "the menu button did not close the menu" no_layer shell-leader
input click:45,15
until_ok "the apps button did not start the launcher" last_command "~/scripts/menus.sh apps"
until_ok "the second window is not focused" focused unknown-app
input click:136,15
until_ok "clicking the first window's icon did not focus it" focused kitty
input click:167,15
until_ok "clicking the second window's icon did not focus it" focused unknown-app
input click:105,15
until_ok "clicking 2 did not go to workspace 2" workspace 2
input click:75,15
until_ok "clicking 1 did not go to workspace 1" workspace 1
input click:197,15
until_ok "the terminal button did not show the quick terminal" last_command "~/scripts/qat-toggle --noop-if-open"
input rclick:197,15
until_ok "right click did not start a terminal" last_command kitty
input tap:h tap:i tap:enter
until_ok "clicking the bar took the keyboard" grep -qx hi "$TMP/typed"
echo "bar: every button on the left works, and the window keeps the keyboard"

# Hover: only a name, never a panel.
input move:15,15 wait:900
shot tip
no_layer shell-leader || fail "hovering opened the menu"
input move:300,400

# Middle: AI, the message, dictation.
input click:"$((width / 2 + 76)),15"
until_ok "the AI button did not open the sidebar" has '"open":true,"tab":"ai"'
input wait:250 click:"$((width / 2 + 76)),15"
until_ok "the AI button did not close the sidebar" has '"open":false'
echo "[$(session a working)]" >> "$SESSIONS_FILE"
until_ok "sessions did not arrive" has '"working":1'
echo "[$(session a needs)]" >> "$SESSIONS_FILE"
until_ok "no message" has '"notice":"a"'
shot notice
no_layer shell-notice || fail "the message is in the bar and in its own window"
input click:"$((width / 2 - 20)),15"
until_ok "clicking the message in the bar did not jump" last_command "jump a"
echo id >> "$DICTATION_FILE"
sleep 0.4; shot dictation
input click:"$((width / 2 - 20)),15"
until_ok "clicking the recording did not stop it" last_command "dictation toggle id"
echo idle >> "$DICTATION_FILE"
echo "[]" >> "$SESSIONS_FILE"
echo "bar: AI, the message and dictation share the middle"

# Right: dictation and volume (there is no battery here).
input click:"$((width - 68)),15"
until_ok "the microphone did not start dictation" last_command "dictation toggle id"
input rclick:"$((width - 68)),15"
until_ok "right click did not start English dictation" last_command "dictation toggle en"
input rclick:"$((width - 25)),15"
until_ok "right click on the volume did not open the mixer" last_command pavucontrol
"$REPO_ROOT/tests/lib/fake-desktop.py" > "$TMP/desktop.log" 2>&1 & NIRI_PIDS+=("$!")
sleep 0.8; shot media
input click:"$((width - 25)),15"
until_ok "the volume did not open the System tab" has '"open":true,"tab":"system"'
shot system
input click:"$((width - 25)),15"
until_ok "the volume did not close the System tab" has '"open":false'
echo "bar: the right side works"

if grep -nE '(^|[[:space:]])(FATAL):|ReferenceError|TypeError|Unable to assign|Binding loop' "$TMP/qs.log"; then fail "QML errors in the log"; fi
echo "bar: PASS"
