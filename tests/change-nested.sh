#!/usr/bin/env bash
# Changing and resetting a task in the "Now" panel: Alt+E and Alt+R, with the way back to the
# list. The rest of the panel is in tests/focus-nested.sh.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export REPO_ROOT QS_BIN="${QS_BIN:-qs}"
NIRI_BIN="${NIRI_BIN:-niri}"
source "$REPO_ROOT/tests/lib/nested.sh"
source "$REPO_ROOT/tests/lib/focus.sh"

# Changing a task: its line, with Alt+E. Esc and Enter go back to the list.
tasks "$(task proposal "Send the revised proposal" "\"$(day -2)\"")" "$(task notes "Tidy the lecture notes" "\"$(day 0)\"")"; nothing; restart
open; expect "the tasks are not there" has '"count":2,'; type proposal
input tap:alt+e; expect "Alt+E does not show the task as a line" has "\"text\":\"Send the revised proposal due $(day -2) \",\"count\":1"
has '"note":"nothing changed"' || fail "it says that something changed"
input tap:esc; expect "Esc did not go back to the list" has '"text":"proposal","count":2,"selected":0,"label":"Send the revised proposal"'
input tap:alt+e tap:ctrl+backspace; type "tomorrow start today 45m"
expect "the change is not understood" has '"note":"scheduled today, due tomorrow, 45 min"'; shot 1-edit
input tap:enter; expect "Enter did not go back to the list" has '"open":true,"name":"focus","keyboard":true,"due":false,"text":"proposal"'
expect "the vault was not changed" vault "Send the revised proposal" ".due == \"$(day 1)\" and .scheduled == \"$(day 0)\" and .duration_minutes == 45"
input tap:alt+e tap:home; type "re "; input tap:enter; expect "the name was not changed" listed "re Send the revised proposal"
input tap:esc; expect "Esc did not close the list" closed
# Also what runs, whether the vault has it or not.
started 5 50 "shell move"; restart
open; input tap:alt+e; expect "what runs cannot be changed" has '"text":"shell move 50m "'
input tap:ctrl+backspace; type "20m due tomorrow"; expect "it does not say where it goes" has '"note":"due tomorrow, 20 min, to the vault"'
input tap:enter; expect "it is not in the vault" vault "shell move" ".due == \"$(day 1)\" and .duration_minutes == 20"
expect "what runs is not the task" grep -q '"id":"new.*"minutes":20' "$kept"
input tap:esc; expect "Esc did not close the list" closed
echo "change: a task is changed as a line"

# Back to the start, with Alt+R. It asks first.
started 25 50 "Tidy the lecture notes" notes; restart
open; shot 4-keys; input tap:alt+r; expect "Alt+R does not ask" has '"count":2,"selected":0,"label":"Yes, reset it"'
bar_like '"name":"Tidy the lecture notes","spent":"2[0-9]m"' || fail "it did not wait for the answer"
has '→ 0m, stops"' || fail "it does not say what goes: $(ipc menus state)"; shot 2-reset
input tap:esc; expect "Esc did not go back to the list" has '"label":"Tidy the lecture notes"'
bar_like '"spent":"2[0-9]m"' || fail "Esc reset it"
input tap:alt+r tap:down tap:enter; expect "No did not go back" has '"label":"Tidy the lecture notes"'
bar_like '"spent":"2[0-9]m"' || fail "No reset it"
sleep 0.6; input tap:alt+r tap:enter; expect "it still runs" bar '"name":"","spent":""'
bar '"paused":[]' || fail "it waits with its time: $(ipc focus state)"
has '"open":true,"name":"focus"' || fail "the list is gone"; listed "Tidy the lecture notes" || fail "the task is gone"
# Finished by mistake: its name finds it, and it is open again.
type tidy; expect "the task is not found" has '"label":"Tidy the lecture notes"'
sleep 0.6; input tap:alt+d; expect "Alt+D did not finish it" vault "Tidy the lecture notes" '.status == "done"'
type tidy; expect "a finished one is not found, below something new" has '"count":2,"selected":0,"label":"tidy"'; input tap:down
expect "it is not said that it is finished" has '"label":"Tidy the lecture notes","mode":"","filter":"","locked":"","armed":false,"note":"done"'; shot 3-finished
input tap:enter; expect "it does not ask" has '"note":"done → open"'
input tap:enter; expect "it is not open again" vault "Tidy the lecture notes" '.status == "todo"'
input tap:esc; expect "Esc did not close the list" closed
open; expect "it is not in the list" has '"count":3,'; input tap:esc; expect "Esc did not close the list" closed
echo "change: reset asks first, and brings back what was finished"

# The vault cannot be written: the task is as it was, and it is said.
touch "$TASKS_FILE.fail"; open; type tidy; expect "the task is not found" has '"label":"Tidy the lecture notes"'
input tap:alt+e tap:home; type "re "; input tap:enter
expect "nobody says that it failed" grep -q "^notify-send --urgency=critical.*Not changed.*Tidy the lecture notes" "$COMMAND_LOG"
expect "it still has the new name" has '"label":"Tidy the lecture notes"'
rm "$TASKS_FILE.fail"

if grep -nE '(^|[[:space:]])(ERROR|FATAL):|ReferenceError|TypeError|Unable to assign|Binding loop' "$TMP/qs.log"; then fail "QML errors in the log"; fi
echo "change: PASS"
