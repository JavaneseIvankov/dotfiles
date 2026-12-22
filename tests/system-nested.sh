#!/usr/bin/env bash
# The System tab with the keyboard alone, and changing between this bar and Waybar.
# Waybar, brightness, tray and player are stand-ins (tests/lib/nested.sh).
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export REPO_ROOT QS_BIN="${QS_BIN:-qs}"
NIRI_BIN="${NIRI_BIN:-niri}"
source "$REPO_ROOT/tests/lib/nested.sh"
source "$REPO_ROOT/tests/lib/bar.sh"

window kitty; until_ok "the first window did not open" windows 1
before="$(window_height)"

# Waybar is chosen until told otherwise.
start_shell
bar sync
until_ok "sync did not start Waybar" waybar_runs
no_layer shell-bar || fail "the bar is there although Waybar is chosen"
bar use quickshell
until_ok "the bar is not on screen" layer shell-bar
no_waybar || fail "two bars"
until_ok "windows did not make room for the bar" shorter_by 30
echo "system: the bar replaces Waybar"

# System tab by keyboard: volume, microphone, brightness, media, awake, cpu, memory, temperature, tray.
"$REPO_ROOT/tests/lib/fake-desktop.py" > "$TMP/desktop.log" 2>&1 & NIRI_PIDS+=("$!")
sleep 0.8
input tap:super+a until:sidebar_has_keyboard tap:tab wait:50 tap:tab
until_ok "Tab did not switch to System" has '"tab":"system","focused":true'
input tap:down tap:down tap:right
until_ok "Right did not raise the brightness" last_command "brightness 55%"
input tap:down tap:enter
until_ok "Enter did not pause the player" last_command "player Paused"
input tap:right
until_ok "Right did not skip the song" last_command "player next"
input tap:down tap:enter tap:down tap:down tap:down tap:down tap:enter
until_ok "Enter did not activate the tray icon" last_command "tray activated"
shot awake
input tap:m
sleep 0.3; shot tray-menu
input tap:down tap:down tap:enter wait:300 tap:down tap:enter
until_ok "the tray menu did not work with the keyboard" last_command "tray chose Deep choice"
input tap:esc
until_ok "Esc did not close it" has '"open":false'
echo "system: the System tab and tray menus work with the keyboard alone"

# Look, hiding, and what happens without the shell.
bar mode
until_ok "floating did not take the extra 6 px" shorter_by 36
shot float
bar mode
until_ok "dock did not come back" shorter_by 30
bar toggle
until_ok "toggle did not hide the bar" no_layer shell-bar
until_ok "the window did not get the height back" shorter_by 0
bar toggle
until_ok "toggle did not show the bar" layer shell-bar
no_waybar || fail "Waybar came along"
kill "$SHELL_PID"; wait "$SHELL_PID" 2>/dev/null || true
bar fallback
until_ok "no bar at all without the shell" waybar_runs
rm "$RUNNING/waybar"
BAR_WAIT=5 bar sync
until_ok "no bar at login without the shell" waybar_runs
rm "$RUNNING/waybar"
bar toggle
until_ok "the bar key does nothing without the shell" waybar_runs
bar toggle
until_ok "the bar key does not hide Waybar" no_waybar
bar fallback
start_shell
bar sync
until_ok "both bars after the shell came back" no_waybar
until_ok "the bar did not come back" layer shell-bar
bar use waybar
until_ok "going back did not start Waybar" waybar_runs
until_ok "going back left this bar on screen" no_layer shell-bar
echo "system: one command back to Waybar, and Waybar steps in when the shell is gone"

if grep -nE '(^|[[:space:]])(FATAL):|ReferenceError|TypeError|Unable to assign|Binding loop' "$TMP/qs.log"; then fail "QML errors in the log"; fi
echo "system: PASS"
