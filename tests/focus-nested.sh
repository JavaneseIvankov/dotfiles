#!/usr/bin/env bash
# The one thing you do now (services/Focus.qml): its panel, its place in the bar and
# parking a thought, inside a nested niri with real keys and clicks. The tasks are made up
# (tests/lib/fake-taskforge.py) and the vault is an empty folder.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export REPO_ROOT QS_BIN="${QS_BIN:-qs}"
NIRI_BIN="${NIRI_BIN:-niri}"
source "$REPO_ROOT/tests/lib/nested.sh"
source "$REPO_ROOT/tests/lib/focus.sh"

not_open() { vault "$1" '.status == "cancelled"'; }
# A task of the vault: what is late is first, Enter starts it.
open; has '"count":4,"selected":0,"label":"Send the revised proposal"' || fail "wrong list: $(ipc menus state)"
has '"note":"2 days late"' || fail "it is not said that it is late"
shot 1-panel
input tap:super+t; expect "the same key did not close it" closed
open; input tap:down tap:enter; expect "Enter did not start the second task" bar_like '"name":"Tidy the lecture notes","spent":"[0-9]m"'
expect "the panel stayed" closed
expect "the window has no focus again" focused editor
listed "Tidy the lecture notes" || fail "starting changed the task"
echo "focus: a task from the vault can be started"

# Only some of them.
open; type /; expect "a slash does not say what to look for" has '"label":"late"'; shot 1-ways
input tap:enter; expect "it does not show only what is late" has '"count":1,"selected":0,"label":"Send the revised proposal"'
shot 1-late; input tap:esc; expect "Esc did not close it" closed
echo "focus: a slash shows only some"

# Anything that is typed, with a limit.
open; type "shell move 90m"
expect "what was typed is not offered" has '"count":1,"selected":0,"label":"shell move"'
until_in() { has "\"note\":\"time only, until $(date -d "$1 minutes" +%H:%M)\""; } # and the minute may just have changed
limited() { until_in 90 || until_in 89; }; expect "the limit is not understood" limited
shot 2-typed
input tap:enter; expect "Enter did not start it" bar '"name":"shell move"'
expect "the panel stayed" closed
grep -q '"minutes":90' "$kept" || fail "the limit was not kept"
bar_like '"paused":\["Tidy the lecture notes, [0-9]m"\]' || fail "what ran before does not wait: $(ipc focus state)"
shot 3-bar
echo "focus: so can anything that is typed, with a limit"

# A thought on the way: it is kept and the work goes on.
input tap:super+shift+t; expect "Super+Shift+T does not ask" menu_takes_keys park
type "another font for kitty"; shot 4-park
input tap:enter; expect "the question stayed" closed
expect "the thought was not kept" test -s "$TASKFORGE_VAULT/20-Inbox/another font for kitty.md"
expect "the window has no focus again" focused editor
input tap:o tap:k tap:enter; expect "typing does not go on in the window" grep -qx ok "$TMP/typed"
bar '"name":"shell move"' || fail "parking changed what runs"
input tap:super+shift+t; expect "Super+Shift+T does not ask" menu_takes_keys park
input tap:space tap:enter; sleep 0.2; menu_takes_keys park || fail "Enter with nothing typed chose a parked thought"
input tap:esc; expect "the question stayed" closed
input tap:super+shift+t; expect "Super+Shift+T does not ask" menu_takes_keys park
input tap:super+shift+t; expect "the same key did not close it" closed
sleep 0.3; [[ "$(ls "$TASKFORGE_VAULT/20-Inbox" | wc -l)" == 1 ]] || fail "nothing was written down as a thought"
# Another panel in its place does not lose it, and neither does a click beside it.
input tap:super+shift+t; expect "Super+Shift+T does not ask" menu_takes_keys park; type "kept "
input tap:super+t; expect "no other panel" menu_takes_keys focus; has '"text":""' || fail "it is in the other panel"; input tap:esc; expect "the panel stayed" closed
input tap:super+shift+t; expect "Super+Shift+T does not ask" menu_takes_keys park; expect "the thought is gone" has '"text":"kept "'
type thought; input click:"200,700"; expect "a click beside it did not close it" closed
input tap:super+shift+t; expect "Super+Shift+T does not ask" menu_takes_keys park; expect "the thought is gone" has '"text":"kept thought"'; shot 4-kept
input tap:enter; expect "the thought was not kept" test -s "$TASKFORGE_VAULT/20-Inbox/kept thought.md"
input tap:super+shift+t; expect "Super+Shift+T does not ask" menu_takes_keys park; expect "it is still there" has '"text":""'; input tap:esc; expect "the question stayed" closed
open; type "> a second one"; input tap:enter; expect "> does not park" test -s "$TASKFORGE_VAULT/20-Inbox/a second one.md"
expect "the panel stayed" closed
echo "focus: a thought is parked without leaving the window"

# While something is being done others have to wait: only their number is shown.
started 5 0 "shell move"; restart
/usr/bin/notify-send -a Chat "Budi" "look at this"; session needs
expect "the notification did not arrive" news '"unread":1'
expect "the session did not arrive" ai '"needs":1'
news '"popups":[]' && ! layer shell-popups || fail "a notification came in between"
# But not the answer to what you did yourself, as the scripts send it.
mkdir "$TMP/real"; ln -s /usr/bin/notify-send "$TMP/real/"
PATH="$TMP/real:$PATH" sh -c "$(jq -r '.. | objects | .command? | strings | select(contains("Screenshot copied"))' "$REPO_ROOT/quickshell/generated/leader.json")"
expect "your own screenshot says nothing" news '"unread":1,"popups":["Screenshot copied"]'; shot 9-own
/usr/bin/notify-send -e -t 1500 -a niri "Screenshot captured"; expect "a screenshot of niri says nothing" news '"Screenshot captured"'
expect "the answer stayed" news '"unread":1,"popups":[],"ids":["n:'
ai '"notice":null' || fail "a session came in between"
shot 9-held
/usr/bin/notify-send -a Power -u critical "Battery empty" "x"
expect "a critical one was held back" news '"popups":["Battery empty"]'
session working; expect "the session did not go on" ai '"needs":0'
open; type done; input tap:enter; expect "done did not finish it" bar '"name":""'
has '"open":true,"name":"focus"' || fail "it does not show what is next"
expect "the list is not what can be done" has '"count":4,"selected":0'; shot 10-next
has '"foot":"2 waiting for you"' && news '"unread":2' || fail "the panel and the bar count differently: $(ipc menus state) $(ipc notifications state)"
news '"popups":["Battery empty"]' || fail "what was held came all at once"
input click:"$((middle - 180)),519"; expect "who waited is not one key away" ai '"open":true,"tab":"waiting"'
expect "they were not read" news '"unread":0'; input tap:super+a; expect "the sidebar stayed" ai '"open":false'
open; expect "what was read still waits" has '"foot":""'; input tap:esc
! has '"open":true' || input tap:esc; expect "Esc did not close it" closed
/usr/bin/notify-send -a Chat "Budi" "done?"; session needs
expect "nothing pops up afterwards" news '"popups":["Budi"]'
expect "the session says nothing afterwards" ai '"notice":"a"'
ipc notifications clear; session working; expect "the message stayed" ai '"notice":null'
# One that comes while the panel is open waits for it, and is dropped when something begins there.
open; session needs; expect "the session says nothing" ai '"notice":"a"'; input tap:enter; expect "Enter began nothing" bar_like '"name":"[A-Z]'
expect "it is still going to be said" ai '"notice":null'; session working
echo "focus: others wait until it is done"

# Done, cancelled, changed and added. Pausing and changing leave the vault alone.
started 5 0 "Tidy the lecture notes" notes; restart
open; has '"count":3,"selected":-1,"label":""' || fail "what runs is in the list, or something is chosen: $(ipc menus state)"
input tap:enter; sleep 0.3; bar '"name":"Tidy the lecture notes"' && has '"open":true' || fail "Enter did something with nothing chosen"
input tap:down tap:enter; expect "Enter on another task did not change to it" bar '"name":"Send the revised proposal"'
expect "the panel stayed" closed; listed "Tidy the lecture notes" || fail "changing finished the task"
bar_like '"paused":\["Tidy the lecture notes, [0-9]m' || fail "the first one does not wait"
open; input tap:super+f; expect "Super+F did not finish the task" bar '"name":""'
expect "the vault does not know" not_listed "Send the revised proposal"
has '"open":true,"name":"focus"' || fail "it closed after one"
expect "the list is still the old one" has '"count":3'
type "answer"; expect "the task is not found" has '"label":"Answer the client"'
input tap:super+x; expect "Super+X did not cancel it" grep -qF '"status": "cancelled"' "$TASKS_FILE"
input tap:esc; expect "Esc did not close it" closed
open; expect "a cancelled one is still listed" has '"count":2'
type "buy cable tomorrow !"; expect "it is not offered for tomorrow" has '"label":"Add “buy cable” as a new task, due tomorrow"'; shot 11-add
input tap:ctrl+s; expect "Ctrl+S did not add it" listed "buy cable"
expect "the panel stayed" closed; bar '"name":""' || fail "adding started it"
vault "buy cable" ".due == \"$(day 1)\" and .scheduled == null and .priority == \"high\"" || fail "the details are not in the vault: $(cat "$TASKS_FILE")"
# Only what is typed is added, and only where that is the chosen row.
open; type "back up"; expect "it is not found" has '"label":"Back up the old laptop"'; input tap:ctrl+s; sleep 0.4
[[ "$(jq length "$TASKS_FILE")" == 5 ]] && has '"open":true' || fail "Ctrl+S added what was only searched: $(cat "$TASKS_FILE")"
input tap:down; expect "the new one is not below it" has '"label":"back up"'; input tap:ctrl+s; expect "Ctrl+S did not add it" listed "back up"
expect "the panel stayed" closed; open; input tap:super+z; expect "it is still a task" not_open "back up"; input tap:esc; expect "the panel stayed" closed
open; input tap:super+g; expect "Super+G did not open the note" last_command "$SHELL_TASKS open $TASKFORGE_VAULT/TaskNotes/Tasks/Tidy the lecture notes.md"
expect "the panel stayed" closed
echo "focus: done, cancel, change, add and open"

# Break and finish are about what runs, whatever is chosen or typed. The rest is in "more".
tasks "$(task backup "Back up the old laptop")" "$(task mail "Answer the client" "\"$(day 3)\"")" "$(task notes "Tidy the lecture notes" "\"$(day 0)\"")"
started 12 50 "shell move"; restart
open; expect "the tasks are not there" has '"count":3,"selected":-1'; shot 14-runs
input tap:right; expect "there is no more of what runs" has '"count":4,"selected":0,"label":"More time"'; shot 15-more-runs
input tap:enter; expect "it does not ask how much" has '"text":"+","count":1'; input tap:backspace
input tap:down; expect "no task is chosen" has '"selected":0,"label":"Tidy the lecture notes"'; shot 16-chosen
input tap:super+l; expect "there is no more of the task" has '"count":4,"selected":0,"label":"Edit"'; shot 17-more
input tap:super+h; expect "the way back is another" has '"count":3,"selected":0,"label":"Tidy the lecture notes"'
input tap:right tap:super+e; expect "the key it tells does nothing there" has '"text":"Tidy the lecture notes due'
input tap:esc; expect "Esc is not one step" has '"count":4,"selected":0,"label":"Edit"'; input tap:esc; expect "Esc is not one step" has '"count":3,"selected":0'
input tap:right; type "done"; expect "it cannot be marked as done" has '"count":1,"selected":0,"label":"Mark as done"'; input tap:enter
expect "it was not finished" not_listed "Tidy the lecture notes"; bar '"name":"shell move"' || fail "what runs was finished"
expect "it is not back in the list" has '"text":"","count":2,"selected":0,"label":"Answer the client"'
type "back"; expect "the task is not found" has '"label":"Back up the old laptop"'; shot 18-typed
input tap:super+f; expect "Super+F did not finish what runs" bar '"name":""'; listed "Back up the old laptop" || fail "Super+F finished what was searched"
has '"text":"back","count":2,"selected":0,"label":"Back up the old laptop"' || fail "what was typed is gone: $(ipc menus state)"
sleep 0.6; input tap:super+z; expect "it does not go on" bar '"name":"shell move"'; input tap:esc; expect "Esc did not close it" closed
echo "focus: what runs has its keys, and a task has the rest one step further"

# The vault cannot be read: the tasks are those from before, and it says so.
mv "$TASKS_FILE" "$TASKS_FILE.away"; echo "{" > "$TASKS_FILE"; open; expect "it was read" bar '"tasks":"failed"'; has '"count":2' || fail "the tasks are gone"; shot 19-stale
input tap:esc; expect "Esc did not close it" closed; mv "$TASKS_FILE.away" "$TASKS_FILE"; open; expect "it is not read again" bar '"tasks":"ok"'; input tap:esc; expect "Esc did not close it" closed
# A break that has an end tells it.
open; type "break 10m"; input tap:enter; expect "it did not pause" bar '"name":""'; expect "the panel stayed" closed; shot 20-break
tasks "$(task backup "Back up the old laptop")" "$(task mail "Answer the client" "\"$(day 3)\"")" "$(task notes "Tidy the lecture notes" "\"$(day 0)\"")"

# The vault cannot be written: the task comes back, and it is said.
nothing; restart; touch "$TASKS_FILE.fail"
open; expect "the tasks are not there" has '"count":3,'
input tap:super+f; expect "it is not asked for once more" has '"armed":true'; sleep 0.6
input tap:super+f; expect "nobody says that it failed" grep -q "^notify-send --urgency=critical.*Tidy the lecture notes" "$COMMAND_LOG"
expect "the task did not come back" has '"count":3,'
input tap:esc; expect "Esc did not close it" closed; rm "$TASKS_FILE.fail"

# Only with the mouse.
open; expect "the panel is not drawn" shows "$((middle + 200))" 47 100f0f
sleep 0.3; input click:"$((middle - 200)),195"; expect "a click did not start the task" bar '"name":"Tidy the lecture notes"'
expect "the panel stayed" closed
input click:"$((middle - 60)),15"; expect "a click on the name did not open the panel" menu_takes_keys focus
input click:"$((middle - 60)),15"; expect "a click on the bar did not close it" closed
# The pointer goes over the other tasks to the bottom of the panel, and Super+F is still about what runs.
open; sleep 0.3; input move:"$((middle - 200)),150" move:"$((middle - 200)),320" move:"$((middle - 200)),362"; sleep 0.2; shot 12-pointer
has '"selected":-1' || fail "a pointer on its way chose a task: $(ipc menus state)"
input rclick:"$((middle - 200)),362"; expect "the right button does not choose" has '"selected":1,"label":"Back up the old laptop"'; shot 13-chosen
input rclick:"$((middle - 200)),362"; expect "once more does not let go" has '"selected":-1'
input tap:super+f; expect "Super+F did not finish what runs" bar '"name":""'
expect "the vault does not know" not_listed "Tidy the lecture notes"; listed "Back up the old laptop" || fail "the task under the pointer was finished"
input tap:esc; expect "Esc did not close it" closed
echo "focus: the mouse is enough"

# Without the shell the old list is still there.
kill "$SHELL_PID"; wait "$SHELL_PID" 2>/dev/null || true; : > "$COMMAND_LOG"
input tap:super+t; expect "Super+T does nothing without the shell" last_command "fuzzel-utils todo"
input tap:super+shift+t; expect "Super+Shift+T does nothing without the shell" grep -q "^fuzzel --dmenu --lines 0 --prompt PARK" "$COMMAND_LOG"
start_shell
no_qml_errors
echo "focus: PASS"
