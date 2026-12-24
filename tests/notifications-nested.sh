#!/usr/bin/env bash
# Real notifications on a private bus: popups, the Notif tab, actions, do not
# disturb, and changing between the shell and (a stand-in for) swaync.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export REPO_ROOT QS_BIN="${QS_BIN:-qs}"
NIRI_BIN="${NIRI_BIN:-niri}"
source "$REPO_ROOT/tests/lib/nested.sh"
source "$REPO_ROOT/tests/lib/bar.sh"

part() { "$REPO_ROOT/scripts/notifications.sh" "$@"; }
in_charge() { part status | grep -qF "in charge: $1"; }
state() { ipc notifications state | grep -qF -- "$1"; }
send() { /usr/bin/notify-send "$@"; }
drawn() { until_ok "the popups are not drawn" shows "$((width - 384))" 42 100f0f; }
no_popups() { state '"popups":[]'; }

window kitty; until_ok "the window did not open" windows 1
use_bar "quickshell dock"
part sync
until_ok "swaync is not in charge at first" in_charge python3
start_shell
part use quickshell
in_charge q || fail "the shell did not take over from swaync"
[[ ! -e "$RUNNING/swaync" ]] || fail "swaync still runs"
echo "notifications: the shell takes over from swaync"

# Popups: shown, gone after their time, kept in the list; the window keeps the keyboard.
send -a Files "Copy finished" "Report <b>final</b>.pdf & 3 others"
until_ok "no popup" layer shell-popups
state '"unread":1' || fail "not counted"
send -a Files -t 700 "Short" "one"
until_ok "no second popup" state '"popups":["Short","Copy finished"]'
input tap:o tap:k tap:enter
until_ok "a popup took the keyboard" grep -qx ok "$TMP/typed"
shot popups
until_ok "the short one stayed" state '"popups":["Copy finished"]'
state '"unread":2' || fail "a popup that timed out was not kept"
# Left click: what the app offers. The sender prints the chosen action.
send -a Chat -A default=Open -A later="Remind me" "Message" "Your code is 482913" > "$TMP/action" &
until_ok "no popup with actions" state '"popups":["Message","Copy finished"]'
drawn; shot actions
input click:"$((width - 200)),58"
until_ok "clicking did not run the default action" grep -qx default "$TMP/action"
until_ok "it stayed after its action" state '"popups":["Copy finished"]'
input rclick:"$((width - 200)),58"
until_ok "right click did not close it" no_popups
input move:300,400 # a popup under the pointer stays
until_ok "the popup window stayed" no_layer shell-popups
state '"unread":1' || fail "closed ones are still counted"
echo "notifications: popups come, go, and act on clicks"

# Do not disturb, critical, replaced and passing ones.
ipc notifications quiet
until_ok "do not disturb did not turn on" state '"quiet":true'
send "Hidden" "x"; until_ok "it did not arrive" state '"unread":2'
no_popups || fail "do not disturb let a normal one through"
send -u critical "Battery empty" "x"
until_ok "a critical one was held back" state '"popups":["Battery empty"]'
ipc notifications quiet; ipc notifications clear
until_ok "clear left something" state '"ids":[]'
send -h string:x-canonical-private-synchronous:volume "Volume 40" -h int:value:40
send -h string:x-canonical-private-synchronous:volume "Volume 42" -h int:value:42
until_ok "the second did not replace the first" state '"popups":["Volume 42"]'
id="$(send -p "Upload" "1 of 2")"; send -r "$id" "Upload" "2 of 2"
until_ok "a replaced one shows twice" state '"popups":["Upload","Volume 42"]'
state '"unread":2' || fail "the replaced one is counted twice"
shot progress
ipc notifications clear
send -e -t 1500 "Passing" "x"; until_ok "it did not pop up" state '"popups":["Passing"]'
until_ok "a passing one was kept" state '"popups":[],"ids":[]'
send -e -u critical "Passing but critical" "x"
until_ok "a critical passing one is not in the list" state '"popups":["Passing but critical"],"ids":["n:'
ipc notifications clear
until_ok "it cannot be closed" state '"popups":[],"ids":[]'
echo "notifications: do not disturb, critical, replaced and passing ones"

# The Updates tab: what is on screen there has been read, a new one still pops up.
send -a Files "Copied" "x"; send -a Team "First" "x"; send -a Team "Second" "y"
until_ok "they did not arrive" state '"unread":3'
input tap:super+a
until_ok "Super+A did not open Updates" has '"open":true,"tab":"updates","focused":true'
until_ok "Updates has no keyboard" sidebar_has_keyboard
until_ok "still unread although Updates shows them" state '"unread":0'
send -a Mail "While looking" "x"
until_ok "a new one does not pop up" state '"unread":0,"popups":["While looking"'
shot now
input tap:j tap:x
until_ok "x did not close the first one" bash -c '! "$0" ipc -p "$1" call notifications state | grep -q "While looking"' "$QS_BIN" "$SHELL_PATH"
input tap:enter
until_ok "Enter did not open the app's notifications" has '"tab":"notif"'
until_ok "the group is not open" state '"ids":["app:Team","n:'
input tap:esc; until_ok "Esc did not close it" has '"open":false'
ipc notifications clear; until_ok "clear left something" state '"ids":[]'
echo "notifications: the Updates tab shows, closes and opens them"

# The list by keyboard, as the leader menu opens it.
send -a Chat "First" "x"; send -a Chat "Second" "y"
send -a Mail -A default=Open -A archive=Archive "Mail" "code 1234" > "$TMP/mail" &
until_ok "they did not arrive" state '"unread":3'
part toggle
until_ok "the list did not open with the keyboard" has '"open":true,"tab":"notif","focused":true'
until_ok "popups stayed beside the list" no_popups
state '"unread":0' || fail "still unread while the list is open"
until_ok "the list has no keyboard" sidebar_has_keyboard; shot list
input tap:1
until_ok "1 did not copy the code" last_command "wl-copy 1234"
until_ok "copying did not close it" state '"ids":["app:Chat"]'
input tap:enter
until_ok "Enter did not open the group" bash -c '"$0" ipc -p "$1" call notifications state | grep -q "app:Chat\",\"n:"' "$QS_BIN" "$SHELL_PATH"
shot group
input tap:down tap:backspace
until_ok "Backspace did not close one" bash -c '! "$0" ipc -p "$1" call notifications state | grep -q "app:Chat"' "$QS_BIN" "$SHELL_PATH"
send -a Mail -A default=Open "Again" "x" > "$TMP/mail" &
until_ok "it is not in the open list" bash -c '"$0" ipc -p "$1" call notifications state | grep -q "n:.*n:"' "$QS_BIN" "$SHELL_PATH"
input tap:up tap:up tap:enter
until_ok "Enter did not run the action" grep -qx default "$TMP/mail"
until_ok "the list stayed after an action" has '"open":false'
part toggle; until_ok "the list did not open again" sidebar_has_keyboard
# Scrolled down, a new one is out of view: it pops up after all.
for i in $(seq 14); do send -a "App $i" "Number $i" "x"; done
until_ok "they did not arrive in the list" state '"unread":0,"popups":[],"ids":["n:'
send -e -t 700 "Just passing" "x"
until_ok "a passing one is lost while the list is open" state '"popups":["Just passing"]'
until_ok "the passing one stayed" no_popups
input tap:end wait:200
send -u critical -a Disk "Disk full" "x"
until_ok "a critical one out of view says nothing" state '"unread":1,"popups":["Disk full"]'
shot scrolled
input click:"$((width - 262)),15"
until_ok "the bell closes the list instead of going to the new one" state '"unread":0,"popups":[]'
has '"open":true' || fail "the bell closed the list"
part toggle; until_ok "the list did not get the keyboard back" sidebar_has_keyboard
input tap:end wait:200
id="$(send -p -a Talk "One" "x")"
until_ok "an ordinary one out of view says nothing" state '"unread":1'
input tap:home
until_ok "it is still new after the list went to it" state '"unread":0,"popups":[]'
send -a Disk2 "In view" "x"; sleep 0.3
state '"unread":0,"popups":[]' || fail "one that is in view pops up"
input tap:end wait:200
send -r "$id" -a Talk "Two" "x"
until_ok "a second message in place of the first is not counted" state '"unread":1,"popups":["Two"]'
input tap:home
until_ok "the second message stays unread" state '"unread":0'
input tap:shift+c
until_ok "C did not clear the list" state '"ids":[]'
# Opened with a critical one in it: the others below it are read as well.
part toggle; until_ok "the list did not close" has '"open":false'
send -u critical -a Disk "Disk full" "x"; for i in 1 2 3; do send -a "App $i" "Number $i" "x"; done
until_ok "they were not counted" state '"unread":4'
input click:"$((width - 262)),15"
until_ok "the others stay unread below a critical one" state '"unread":0,"popups":[]'
part toggle; until_ok "the list did not take the keyboard" sidebar_has_keyboard
# Scrolled down, one message is waiting; another app replaces its own: both are new.
ids=(); for i in $(seq 4 24); do ids+=("$(send -p -a "App $i" "Number $i" "x")"); done
input move:"$((width - 200)),400" wheel:3 wait:600
send -a Late "One more" "x"; until_ok "it was not announced" state '"unread":1'
for i in 10 7 12 16 5 14 9 3; do # which one matters depends on where the rows are
  before="$(ipc notifications state | grep -oP '"unread":\K[0-9]+')"
  send -r "${ids[i]}" -a "App $((i + 4))" "Are you there?" "x"
  sleep 0.2; state "\"unread\":$((before + 1))" || fail "replacing number $i marks the others as read"
done
input tap:shift+c
until_ok "C did not clear the list again" state '"ids":[]'
part toggle; until_ok "the same key did not close the list" has '"open":false'
echo "notifications: the list works with the keyboard alone"

# Without the shell swaync takes over, also when a notification comes first.
kill "$SHELL_PID"; wait "$SHELL_PID" 2>/dev/null || true
part fallback
until_ok "nobody shows notifications without the shell" in_charge python3
start_shell
part sync
in_charge q || fail "the shell did not take over again"
part use swaync
kill "$SHELL_PID"; wait "$SHELL_PID" 2>/dev/null || true # systemctl is a stand-in here
grep -qF "systemctl --user restart dotfiles-shell.service" "$COMMAND_LOG" || fail "the shell was not told to let go"
until_ok "swaync did not come back" in_charge python3
start_shell
sleep 0.3
in_charge python3 || fail "the shell took the job although swaync is chosen"
ipc notifications quiet
[[ "$(cat "$XDG_STATE_HOME/dotfiles-shell/do-not-disturb")" == off ]] || fail "do not disturb changed while swaync has the job"
part toggle
until_ok "toggle did not reach swaync" last_command "swaync-client -t"
echo "notifications: one command back to swaync"

if grep -nE '(^|[[:space:]])(FATAL):|ReferenceError|TypeError|Unable to assign|Binding loop' "$TMP/qs.log"; then fail "QML errors in the log"; fi
echo "notifications: PASS"
