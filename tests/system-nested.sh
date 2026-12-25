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
until_ok "windows did not make room for the bar" shorter_by 34
echo "system: the bar replaces Waybar"

# System tab by keyboard: volume, microphone, brightness, media, awake, two tray icons.
"$REPO_ROOT/tests/lib/fake-desktop.py" > "$TMP/desktop.log" 2>&1 & NIRI_PIDS+=("$!")
sleep 0.8
input tap:super+a until:sidebar_has_keyboard tap:shift+h
until_ok "H did not switch to System" has '"tab":"system","focused":true'
input tap:down tap:down tap:right
until_ok "Right did not raise the brightness" last_command "brightness 55%"
input tap:down tap:enter
until_ok "Enter did not pause the player" last_command "player Paused"
input tap:right
until_ok "Right did not skip the song" last_command "player next"
at() { has "\"row\":\"$1\""; }
commands() { wc -l < "$COMMAND_LOG"; }
input tap:shift+j tap:enter tap:shift+j
until_ok "J did not go on to the tray" at tray:fake-tray
shot tray
# Enter opens what an icon holds right below it; h goes out again.
input tap:enter; until_ok "Enter did not open the icon's menu" at "entry:0:Sync now"
shot tray-menu
input tap:j; until_ok "the next choice is not the submenu" at entry:0:More
input tap:l; until_ok "l did not open the submenu" at "entry:1:Deep choice"
input tap:h; until_ok "h did not go back to the submenu" at entry:0:More
input tap:h; until_ok "h did not go back to the icon" at tray:fake-tray
input tap:enter; until_ok "Enter did not open it again" at "entry:0:Sync now"
input tap:k tap:enter; until_ok "Enter did not close it" at tray:fake-tray
so_far="$(commands)"
input tap:enter; until_ok "it did not open once more" at "entry:0:Sync now"
input tap:j tap:enter; until_ok "Enter did not open the submenu" at "entry:1:Deep choice"
[[ "$(commands)" == "$so_far" ]] || fail "looking around chose something: $(tail -n 1 "$COMMAND_LOG")"
input tap:enter
until_ok "Enter did not choose" last_command "tray chose Deep choice"
until_ok "the selection did not return to the icon" at tray:fake-tray
# One that cannot be opened itself, and has a name only programs understand.
input tap:j tap:enter; until_ok "the second icon did not open" at entry:0:Dashboard
shot tray-second
input tap:j; until_ok "no switch" at entry:0:Auto-start
input tap:enter; until_ok "Enter did not switch it" last_command "tray chose Auto-start"
sleep 0.3; [[ "$(ipc sidebar state | grep -o '"value":"[a-z]*"')" == '"value":"on"' ]] || fail "it does not say that it is on now: $(ipc sidebar state)"
at entry:0:Auto-start || fail "a switch closed the menu before one could see it"
shot tray-switch
input tap:esc
until_ok "Esc did not close it" has '"open":false'
# Straight to it, and to its rows.
input tap:ctrl+alt+super+a; until_ok "its own key did not open System" has '"tab":"system","focused":true'
expect_row() { until_ok "$1 did not go to $2" at "$2"; }
input until:sidebar_has_keyboard tap:t; expect_row t tray:fake-tray
input tap:b; expect_row b brightness
input tap:v; expect_row v volume
input tap:ctrl+alt+super+a; until_ok "the same key did not close it" has '"open":false'
echo "system: the System tab and tray menus work with the keyboard alone"

# The mouse: one click opens it, another closes it, either button.
ipc sidebar system
until_ok "the sidebar is not drawn" shows "$((width - 370))" 511 100f0f
for button in click rclick; do
  input $button:"$((width - 200)),511"
  until_ok "a $button did not open the icon's menu" at "entry:0:Sync now"
  input $button:"$((width - 14)),511"
  until_ok "a $button on the sign did not close it" at tray:fake-tray
done
input click:"$((width - 200)),511" wait:200 click:"$((width - 200)),547"
until_ok "a click did not choose" last_command "tray chose _Sync now"
ipc sidebar close
echo "system: the tray works with the mouse alone"

# The screen stays on, also without the bar.
"$QS_BIN" -p "$REPO_ROOT/tests/fixtures/idle.qml" > "$TMP/idle.log" 2>&1 & NIRI_PIDS+=("$!")
idle_says() { [[ "$(grep -o "idle: [a-z]*" "$TMP/idle.log" | tail -1)" == "idle: $1" ]]; }
until_ok "the test for being idle does not start" idle_says false
until_ok "keeping the screen on did not turn on" layer shell-awake
bar toggle
until_ok "the bar did not hide" no_layer shell-bar
sleep 2.5; idle_says false || fail "the screen would turn off without the bar"
bar toggle
input tap:super+a until:sidebar_has_keyboard tap:shift+h wait:50 tap:down tap:down tap:down tap:down tap:enter tap:esc
until_ok "keeping the screen on did not turn off" no_layer shell-awake
until_ok "the screen never turns off again" idle_says true
echo "system: the screen stays on for as long as it was asked, with or without a bar"

# Keyboard and mouse together: the slider follows the first drag, the keyboard stays,
# and a click on the bar counts although it takes the keyboard away.
input tap:super+a until:sidebar_has_keyboard tap:shift+h wait:200
input drag:"$((width - 280)),207,$((width - 149)),207"
dimmed() { [[ "$(tail -n 1 "$COMMAND_LOG")" == "brightness 7"?% ]]; }
until_ok "the slider did not follow the pointer" dimmed
until_ok "dragging took the keyboard away" sidebar_has_keyboard
input tap:tab
until_ok "keys do nothing after a click in the sidebar" has '"tab":"waiting","focused":true'
input click:22,15
until_ok "the first click on the bar is lost" layer shell-leader
input tap:esc
ipc sidebar close

# Look, hiding, and what happens without the shell.
bar mode
until_ok "floating did not take the extra 6 px" shorter_by 40
shot float
bar mode
until_ok "dock did not come back" shorter_by 34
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
