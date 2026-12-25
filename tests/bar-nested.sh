#!/usr/bin/env bash
# The bar in a nested niri with real windows, and every button clicked. Programs,
# sound, tray and player are stand-ins (tests/lib/nested.sh).
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export REPO_ROOT QS_BIN="${QS_BIN:-qs}"
NIRI_BIN="${NIRI_BIN:-niri}"
source "$REPO_ROOT/tests/lib/nested.sh"
source "$REPO_ROOT/tests/lib/bar.sh"

window kitty title; until_ok "the first window did not open" windows 1
window unknown-app; until_ok "the second window did not open" windows 2
use_bar "quickshell dock"
start_shell
until_ok "the bar is not on screen" layer shell-bar
until_ok "the bar is not drawn" shows 25 8 100f0f
shot bar

leader_closed() { ipc leader state | grep -qF '"open":false'; } # where the calendar covers it
# Left: menu, apps, workspaces 1 and 2, the two windows, terminal; about 32 px each.
# At once, also right after the shell started: reading the applications one by one
# once kept it busy for five seconds.
started="$(date +%s%3N)"
input click:22,15
until_ok "the menu button did not open the menu" layer shell-leader
took=$(($(date +%s%3N) - started))
((took < 2000)) || fail "the first menu took $took ms"
input click:22,15
until_ok "the menu button did not close the menu" no_layer shell-leader
input click:54,15
until_ok "the apps button did not start the launcher" last_command "~/scripts/menus.sh apps"
until_ok "the second window is not focused" focused unknown-app
input click:151,15
until_ok "clicking the first window's icon did not focus it" focused kitty
input click:185,15
until_ok "clicking the second window's icon did not focus it" focused unknown-app
input click:118,15
until_ok "clicking 2 did not go to workspace 2" workspace 2
input click:86,15
until_ok "clicking 1 did not go to workspace 1" workspace 1
input click:218,15
until_ok "the terminal button did not show the quick terminal" last_command "~/scripts/qat-toggle --noop-if-open"
input rclick:218,15
until_ok "right click did not start a terminal" last_command kitty
input tap:h tap:i tap:enter
until_ok "clicking the bar took the keyboard" grep -qx hi "$TMP/typed"
echo "bar: every button on the left works, and the window keeps the keyboard"

# Hover: only a name, never a panel.
input move:22,15 wait:900
shot tip
no_layer shell-leader || fail "hovering opened the menu"
input move:300,400

# A button follows its window: the title in its name changes, the button stays.
input move:151,15 wait:900
tip_before="$(grim -g "0,30 700x40" -t ppm - | md5sum)"
echo renamed > "$TMP/title"
until_ok "the title did not change" bash -c '"$0" msg -j windows | grep -q "\"title\":\"renamed\""' "$NIRI_BIN"
tip_changed() { [[ "$(grim -g "0,30 700x40" -t ppm - | md5sum)" != "$tip_before" ]]; }
until_ok "the name below the button is still the old one" tip_changed
shot tip-title
input move:300,400

# The clock: a calendar, one tool at a time.
input click:"$((width / 2 - 60)),15"
until_ok "the clock did not open the calendar" layer shell-calendar
sleep 0.2; shot calendar
ipc leader open
until_ok "the calendar stayed below the menu" no_layer shell-calendar
until_ok "the menu did not open" leader_has_keyboard
input click:"$((width / 2 - 60)),15"
until_ok "the clock did not open the calendar over the menu" layer shell-calendar
until_ok "the menu stayed below the calendar" leader_closed
until_ok "the calendar has no keyboard" calendar_has_keyboard
input tap:esc
until_ok "Esc did not close the calendar over the menu" no_layer shell-calendar
ipc leader open
until_ok "the menu did not open again" leader_has_keyboard
input tap:u tap:c
until_ok "the menu has no calendar" last_command "~/scripts/menus.sh calendar"
ipc menus calendar
until_ok "no calendar" layer shell-calendar
until_ok "the opened calendar has no keyboard" calendar_has_keyboard
input tap:esc
until_ok "Esc did not close the calendar" no_layer shell-calendar

# Middle: AI, the message, dictation.
input click:"$((width / 2 + 57)),15"
until_ok "the AI button did not open the sidebar" has '"open":true,"tab":"ai"'
input wait:250 click:"$((width / 2 + 57)),15"
until_ok "the AI button did not close the sidebar" has '"open":false'
# The clock stays in the middle, whatever comes beside it. Where its text begins and ends;
# another minute may make it a few pixels wider or narrower.
clock() { grim -g "$((width / 2 - 118)),0 144x32" -t ppm - | python3 -c '
import sys
data = sys.stdin.buffer.read(); head = data.split(b"\n", 3); w = int(head[1].split()[0]); pixels = head[3]
bright = [x for x in range(w) if any(pixels[(y * w + x) * 3 + 1] > 110 for y in range(4, 28))]
print(bright[0], bright[-1])'; }
stays() { read -r a b <<< "$1"; read -r c d <<< "$2"; ((a - c <= 4 && c - a <= 4 && b - d <= 4 && d - b <= 4)); }
sleep 0.2; clock_before="$(clock)"
echo "[$(session a working)]" >> "$SESSIONS_FILE"
until_ok "sessions did not arrive" has '"working":1'
sleep 0.2; clock_after="$(clock)"
stays "$clock_before" "$clock_after" || fail "the clock moved when a session came: $clock_before, then $clock_after"
echo "[$(session a needs)]" >> "$SESSIONS_FILE"
until_ok "no message" has '"notice":"a"'
shot notice
no_layer shell-notice || fail "the message is in the bar and in its own window"
input click:"$((width / 2 + 120)),15"
until_ok "clicking the message in the bar did not jump" last_command "jump a"
echo id >> "$DICTATION_FILE"
dictation_is() { ipc bar state | grep -qF "\"dictation\":\"$1\""; }
until_ok "the bar did not notice the recording" dictation_is id
sleep 0.2; shot dictation
input click:"$((width / 2 + 120)),15"
until_ok "clicking the recording did not stop it" last_command "dictation toggle id"
echo transcribing >> "$DICTATION_FILE"
until_ok "the bar did not notice the transcribing" dictation_is transcribing
sleep 0.2; shot transcribing
input click:"$((width / 2 + 57)),15" wait:200
has '"open":false' || fail "the AI button is still there while it transcribes"
echo idle >> "$DICTATION_FILE"
until_ok "the transcribing stayed" dictation_is idle
echo "[]" >> "$SESSIONS_FILE"
# The helper stops: say so, and go on when it is back.
echo stop >> "$SESSIONS_FILE"
until_ok "nobody says that sessions cannot be read" has '"ai":"failed"'
shot ai-failed
echo "[$(session a needs)]" >> "$SESSIONS_FILE"
until_ok "sessions did not come back" bash -c 'for _ in $(seq 60); do "$0" ipc -p "$1" call sidebar state | grep -qF "\"ai\":\"ok\"" && exit; sleep 0.1; done; exit 1' "$QS_BIN" "$SHELL_PATH"
has '"notice":null' || fail "what was waiting all along is news after a restart"
echo "[]" >> "$SESSIONS_FILE"
echo "bar: AI, the message and dictation share the middle"

# Right: CPU, memory, dictation and volume (there is no battery here).
input click:"$((width - 226)),15"
until_ok "the microphone did not start dictation" last_command "dictation toggle id"
input rclick:"$((width - 226)),15"
until_ok "right click did not start English dictation" last_command "dictation toggle en"
input rclick:"$((width - 35)),15"
until_ok "right click on the volume did not open the mixer" last_command pavucontrol
for x in 174 101; do
  input click:"$((width - x)),15"
  until_ok "the button $x px from the right did not open the System tab" has '"open":true,"tab":"system"'
  ipc sidebar close
done
"$REPO_ROOT/tests/lib/fake-desktop.py" > "$TMP/desktop.log" 2>&1 & NIRI_PIDS+=("$!")
sleep 0.8; shot media
# The song stays when it is paused, and play goes to the same player.
song="$((width - 258)),15"
input click:"$song"; until_ok "clicking the song did not pause it" last_command "player Paused"
sleep 0.4; shot media-paused
input move:300,400 move:"$song" wait:900; shot media-tip
input click:"$song"; until_ok "clicking the paused song did not play it again" last_command "player Playing"
input rclick:"$song"; until_ok "right click did not go to the next song" last_command "player next"
input mclick:"$song"; until_ok "middle click did not go to the previous song" last_command "player previous"
# The counts in the middle have room beside the right side.
many() { for i in $(seq 100); do session "$1$i" "$1"; printf ,; done; }
echo "[$(many needs)$(many working)$(many done)$(session last done)]" >> "$SESSIONS_FILE"
until_ok "the sessions did not arrive" has '"needs":100,"working":100'
ipc sidebar click; ipc sidebar close # they have been seen: no message
sleep 0.4; shot many-sessions
input click:"$((width / 2 + 156)),15"
until_ok "the right side covers the AI button" has '"open":true,"tab":"ai"'
ipc sidebar close; echo "[]" >> "$SESSIONS_FILE"
input click:"$((width - 35)),15"
until_ok "the volume did not open the System tab" has '"open":true,"tab":"system"'
shot system
input click:"$((width - 35)),15"
until_ok "the volume did not close the System tab" has '"open":false'
echo "bar: the right side works"

# Without a pin the sidebar goes when the focus does: to another window, or to a
# surface that is not a window, as the drop-down terminal is.
is_open() { has '"open":true'; }
is_closed() { has '"open":false'; }
sleep 1.5 # a press on the bar just now would excuse the loss of focus
input tap:super+l # the second window, wherever the focus was
for how in key click; do
  for away in super+h super+s; do
    ipc sidebar "$how"; until_ok "it did not open by $how" is_open
    [[ $how == click ]] || until_ok "it has no keyboard" sidebar_has_keyboard
    input tap:$away
    until_ok "opened by $how it stayed open after $away" is_closed
    [[ $away != super+s ]] || { until_ok "no drop-down" layer drop-down; input tap:esc; until_ok "the drop-down stayed" no_layer drop-down; }
    input tap:super+l wait:100
  done
done
# Clicks on the bar: another tab, then the same one closes it.
ipc sidebar key; until_ok "it has no keyboard" sidebar_has_keyboard
input click:"$((width - 35)),15" wait:200
has '"open":true,"tab":"system"' || fail "a click on the bar closed it instead of changing the tab"
input click:"$((width - 35)),15"
until_ok "the button did not close it" is_closed
ipc sidebar notifications; until_ok "it has no keyboard" sidebar_has_keyboard
ipc sidebar system; until_ok "the other tab did not come" has '"tab":"system"'
input click:"$((width - 35)),15" wait:200
is_closed || fail "it came back after the button closed it"
# The pinned one stays, and the keyboard can come and go.
ipc sidebar key; until_ok "it has no keyboard" sidebar_has_keyboard
input tap:p tap:super+h wait:200
has '"open":true' || fail "the pinned one went away"
ipc sidebar close
echo "bar: the sidebar closes when the focus goes elsewhere, unless pinned"

if grep -nE '(^|[[:space:]])(FATAL):|ReferenceError|TypeError|Unable to assign|Binding loop' "$TMP/qs.log"; then fail "QML errors in the log"; fi
echo "bar: PASS"
