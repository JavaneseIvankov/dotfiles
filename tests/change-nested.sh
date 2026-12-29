#!/usr/bin/env bash
# Changing and resetting a task in the "Now" panel: Super+E and Super+R, with the way back to the
# list. The rest of the panel is in tests/focus-nested.sh.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export REPO_ROOT QS_BIN="${QS_BIN:-qs}"
NIRI_BIN="${NIRI_BIN:-niri}"
source "$REPO_ROOT/tests/lib/nested.sh"
source "$REPO_ROOT/tests/lib/focus.sh"

# Changing a task: its line, with Super+E. Esc and Enter go back to the list.
tasks "$(task proposal "Send the revised proposal" "\"$(day -2)\"")" "$(task notes "Tidy the lecture notes" "\"$(day 0)\"")"; nothing; restart
open; expect "the tasks are not there" has '"count":2,'; type proposal
input tap:super+e; expect "Super+E does not show the task as a line" has "\"text\":\"Send the revised proposal due $(day -2) \",\"count\":1"
has '"note":"nothing changed"' || fail "it says that something changed"
input tap:esc; expect "Esc did not go back to the list" has '"text":"proposal","count":2,"selected":0,"label":"Send the revised proposal"'
input tap:super+e tap:ctrl+backspace; type "tomorrow start today 45m"
expect "the change is not understood" has '"note":"scheduled today, due tomorrow, 45 min"'; shot 1-edit
input tap:enter; expect "Enter did not go back to the list" has '"open":true,"name":"focus","keyboard":true,"due":false,"text":"proposal"'
expect "the vault was not changed" vault "Send the revised proposal" ".due == \"$(day 1)\" and .scheduled == \"$(day 0)\" and .duration_minutes == 45"
input tap:super+e tap:home; type "re "; input tap:enter; expect "the name was not changed" listed "re Send the revised proposal"
# Both changes can be taken back, also beside what is typed, and so can another day and something new.
input tap:super+z; expect "the new name cannot be undone" vault "Send the revised proposal" ".due == \"$(day 1)\" and .duration_minutes == 45"
has '"text":"proposal"' || fail "what was typed is gone: $(ipc menus state)"
input tap:super+z; expect "the change before that cannot be undone" vault "Send the revised proposal" ".due == \"$(day -2)\" and .scheduled == null and .duration_minutes == null"
expect "it is not what it was" has '"label":"Send the revised proposal","mode":"","filter":"","locked":"","armed":false,"note":"2 days late"'
input tap:ctrl+u; type "proposal tomorrow"; expect "it is not offered for tomorrow" has '"label":"Move “Send the revised proposal” to tomorrow"'; input tap:enter
expect "it was not moved" vault "Send the revised proposal" ".due == \"$(day 1)\""; expect "the panel stayed" closed
open; bar '"undo":"move"' || fail "a move cannot be undone: $(ipc focus state)"; shot 1-undo; input tap:super+z; expect "it is not back on its day" vault "Send the revised proposal" ".due == \"$(day -2)\""
type "buy cable !"; input tap:ctrl+s; expect "it was not added" listed "buy cable"; expect "the panel stayed" closed
open; input tap:super+z; expect "what was added is still a task" vault "buy cable" '.status == "cancelled"'; expect "it is still in the list" has '"count":2,'
expect "there is more to undo" bar '"undo":""'
input tap:esc; expect "Esc did not close the list" closed
# "Super+E" where there is nothing to change does not open the leader menu, where the next word would be Power Off.
ran="$(grep -vc '^taskforge\|tasks' "$COMMAND_LOG" || true)"
open; type "xyz "; input tap:super+e; type proposal; sleep 0.3; has '"text":"xyz proposal"' || fail "it went somewhere else: $(ipc menus state), $(ipc leader state)"
[[ "$(grep -vc '^taskforge\|tasks' "$COMMAND_LOG" || true)" == "$ran" ]] || fail "a word chose $(tail -n 1 "$COMMAND_LOG")"
input tap:ctrl+u; type settings; expect "the settings are not there" has '"count":6,'; input tap:super+e; expect "Super+E does not change a setting" has '"text":"10m"'
# Without a value there is nothing to do, and never something to start. Esc is one step.
input tap:ctrl+u; expect "it does not say what it takes" has '"label":"Type a time like 10m, or off"'; shot 1-setting; input tap:enter; sleep 0.3
bar '"name":""' && has '"label":"Type a time' || fail "it did something else: $(ipc menus state), $(ipc focus state)"
input tap:esc; expect "Esc does not go back to the settings" has '"text":"settings","count":6,"selected":0'
input tap:down tap:enter; expect "Enter does not change a setting" has '"text":"20m"'; input tap:ctrl+u; type "30m"; input tap:ctrl+s
expect "it is not back at the setting that was changed" has '"text":"settings","count":6,"selected":1,"label":"Ask what you do, after","mode":"","filter":"","locked":"","armed":false,"note":"30 min"'
input tap:esc; expect "Esc did not go back to the tasks" has '"text":"","count":2'
input tap:esc; expect "Esc did not close the list" closed
# Also what runs, whether the vault has it or not.
started 5 50 "shell move"; restart
open; input tap:super+e; expect "what runs cannot be changed" has '"text":"shell move 50m "'
input tap:ctrl+backspace; type "20m due tomorrow"; expect "it does not say where it goes" has '"note":"due tomorrow, 20 min, to the vault"'
input tap:enter; expect "it is not in the vault" vault "shell move" ".due == \"$(day 1)\" and .duration_minutes == 20"
expect "what runs is not the task" grep -q '"id":"new.*"minutes":20' "$kept"
input tap:esc; expect "Esc did not close the list" closed
# Choosing between matching projects keeps the edit open until it is saved.
mkdir -p "$TASKFORGE_VAULT/10-Projects"
for project in 'Home Lab' 'Home Repairs'; do
  printf -- '---\ntype: project\nitem_status: active\n---\n' > "$TASKFORGE_VAULT/10-Projects/$project.md"
done
started 5 50 "Tidy the lecture notes" notes; restart
open; input tap:super+e; type "+home"
expect "matching projects were not offered" has '"count":2,"selected":0,"label":"Home Lab"'
input tap:down tap:enter
expect "choosing a project left Edit" has '+home-repairs ","count":1,"selected":0,"label":"Tidy the lecture notes"'
expect "the project was not ready to save" has '"note":"Home Repairs"'
shot 1-project
input tap:enter
expect "the project was not saved to the task" vault "Tidy the lecture notes" '.projects == ["[[Home Repairs]]"]'
expect "the timer did not stay on the task" bar '"name":"Tidy the lecture notes"'
input tap:esc; expect "Esc did not close the list" closed
echo "change: a task is changed as a line"

# Back to the start, with Super+R. It asks first.
started 25 50 "Tidy the lecture notes" notes; restart
open; shot 4-keys; input tap:super+r; expect "Super+R does not ask" has '"count":2,"selected":0,"label":"No, keep it"'
bar_like '"name":"Tidy the lecture notes","spent":"2[0-9]m"' || fail "it did not wait for the answer"
shot 2-reset; input tap:down; expect "it does not say what goes" has '→ 0m, stops"'
input tap:esc; expect "Esc did not go back to the list" has '"count":2,"selected":-1'
bar_like '"spent":"2[0-9]m"' || fail "Esc reset it"
input tap:super+r tap:enter tap:enter; expect "Enter did not go back" has '"count":2,"selected":-1'
bar_like '"spent":"2[0-9]m"' || fail "Enter hit twice reset it"
sleep 0.6; input tap:super+r tap:down tap:enter; expect "it still runs" bar '"name":"","spent":""'
bar '"paused":[]' || fail "it waits with its time: $(ipc focus state)"
has '"open":true,"name":"focus"' || fail "the list is gone"; listed "Tidy the lecture notes" || fail "the task is gone"
# Finished by mistake: its name finds it, and it is open again.
type tidy; expect "the task is not found" has '"label":"Tidy the lecture notes"'
sleep 0.6; input tap:super+f; expect "Super+F did not finish it" vault "Tidy the lecture notes" '.status == "done"'
type tidy; expect "a finished one is not found, below something new" has '"count":2,"selected":0,"label":"tidy"'
input tap:down; expect "it is not said that it is finished" has '"label":"Tidy the lecture notes","mode":"","filter":"","locked":"","armed":false,"note":"done"'; shot 3-finished
input tap:enter; expect "it is not open again" vault "Tidy the lecture notes" '.status == "todo"'; expect "it did not start" bar '"name":"Tidy the lecture notes"'
expect "the panel stayed" closed
# With its time, in the day and in its note.
started 25 50 "Tidy the lecture notes" notes; rm -rf "$TASKFORGE_VAULT/TaskNotes/Tasks"; restart
note="$TASKFORGE_VAULT/TaskNotes/Tasks/Tidy the lecture notes.md"; tracked() { [[ "$(grep -c 'startTime: ' "$note")" == 1 ]]; }
open; input tap:super+f; expect "Super+F did not finish it" vault "Tidy the lecture notes" '.status == "done"'; expect "its note does not have the time" tracked
expect "it cannot be undone" bar '"undo":"finish"'; shot 5-undo
sleep 0.6; input tap:super+z; expect "it is not open again" vault "Tidy the lecture notes" '.status == "todo"'
bar_like '"name":"Tidy the lecture notes","spent":"2[56]m"' || fail "it does not go on: $(ipc focus state)"
untracked() { ! grep -q "startTime: " "$note"; }; expect "its note still has the time" untracked
sleep 0.6; input tap:super+f; expect "its note does not have the time" tracked
type "tidy the"; input tap:down; expect "its time is not said" has '"note":"done · 2'; input tap:enter; expect "it did not go on" bar_like '"name":"Tidy the lecture notes","spent":"2[56]m"'
expect "the panel stayed" closed; tracked || fail "its note lost the time"
open; input tap:super+f; expect "Super+F did not finish it" bar '"name":""'; type "tidy the"; input tap:down tap:super+r; expect "Super+R does not ask" has '"label":"No, keep it"'
input tap:down tap:enter; expect "its note still has the time" untracked
input tap:esc; expect "Esc did not close the list" closed
echo "change: reset asks first, and what was finished by mistake keeps its time"

# A key that is held, or hit twice, is about one task.
tasks "$(task a "first one")" "$(task b "second one")" "$(task c "third one")"; nothing; restart
# Only here a held key goes on as on the real desktop: repeats <delay> <rate>.
repeats() { sed -E "s/repeat-delay [0-9]+; repeat-rate [0-9]+/repeat-delay $1; repeat-rate $2/" "$REPO_ROOT/tests/fixtures/focus.kdl" > "$TMP/repeat.kdl"; "$NIRI_BIN" msg action load-config-file --path "$TMP/repeat.kdl"; sleep 0.3; }
left() { [[ "$(jq '[.[] | select(.status != "done" and .status != "cancelled")] | length' "$TASKS_FILE")" == "$1" ]]; }
# The first one is selected by itself: nobody chose it, so it is asked once more.
open; expect "the tasks are not there" has '"count":3,'; input tap:super+f; expect "it does not ask for the key once more" has '"armed":true'; shot 5-again; left 3 || fail "Super+F finished what nobody chose"
input tap:down tap:up; expect "moving does not let go of it" has '"armed":false'; repeats 300 20; input down:super down:f wait:1500 up:f up:super; repeats 10000 1; expect "Super+F did nothing" left 2; sleep 0.5; left 2 || fail "holding Super+F finished the next one"
sleep 0.5; input tap:super+x tap:super+x; expect "Super+X did nothing" left 1; sleep 0.5; left 1 || fail "Super+X twice took the next one"
sleep 0.6; input tap:super+f; expect "a second one on purpose was ignored" left 0
input tap:esc; expect "Esc did not close the list" closed
tasks "$(task proposal "Send the revised proposal" "\"$(day -2)\"")" "$(task notes "Tidy the lecture notes" "\"$(day 0)\"")"; nothing; restart
echo "change: a held key takes one task"

# The vault cannot be written: the task is as it was, and it is said.
touch "$TASKS_FILE.fail"; open; type tidy; expect "the task is not found" has '"label":"Tidy the lecture notes"'
input tap:super+e tap:home; type "re "; input tap:enter
expect "nobody says that it failed" grep -q "^notify-send --urgency=critical.*Not changed.*Tidy the lecture notes" "$COMMAND_LOG"
expect "it still has the new name" has '"label":"Tidy the lecture notes"'
input tap:esc; expect "Esc did not close the list" closed
# Not finished after all: it waits with its time.
started 25 50 "Tidy the lecture notes" notes; restart
open; input tap:super+f; expect "its time is gone" bar_like '"paused":\["Tidy the lecture notes, 2[56]m"\]'
jq -e '[.closed[] | select(.id == "notes")] == []' "$state_dir/focus.json" > /dev/null || fail "it is said to be finished: $(cat "$state_dir/focus.json")"
input tap:esc; expect "Esc did not close the list" closed
rm "$TASKS_FILE.fail"
# A stretch that is taken back is gone from what was finished, too.
started 25 50 "Tidy the lecture notes" notes; restart
open; input tap:super+f; expect "Super+F did not finish it" vault "Tidy the lecture notes" '.status == "done"'
type log; expect "the day is not listed" has '"label":"Tidy the lecture notes"'; input tap:super+x
expect "it is not taken back" jq -e '.[-1].void' "$state_dir/days/$(date +%F).json"
input tap:esc tap:esc; expect "Esc did not close the list" closed
jq -e '.closed[0].spent == 0' "$state_dir/focus.json" > /dev/null || fail "it still has the time: $(cat "$state_dir/focus.json")"
echo "change: what fails or is taken back leaves the right time"

no_qml_errors
echo "change: PASS"
