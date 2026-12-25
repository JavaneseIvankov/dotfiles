#!/usr/bin/env bash
# Where the time goes that the "Now" panel tracks: every day has a file, a task has it in its
# note as well, and what is no task says so.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export REPO_ROOT QS_BIN="${QS_BIN:-qs}"
NIRI_BIN="${NIRI_BIN:-niri}"
source "$REPO_ROOT/tests/lib/nested.sh"
source "$REPO_ROOT/tests/lib/focus.sh"

notes="$TASKFORGE_VAULT/TaskNotes/Tasks"
today() { jq -e "$1" "$state_dir/days/$(date +%F).json" > /dev/null; }
tracked() { [[ "$(grep -c 'startTime: ' "$notes/$1.md" 2>/dev/null)" == "$2" ]]; } # tracked <task> <how many stretches>
owes() { jq -e ".owed | length == $1" "$state_dir/focus.json" > /dev/null; }

# A task: in the file of today by its id, and in its note.
started 30 90 "Tidy the lecture notes" notes; restart
open; expect "a task is marked" has '"label":"Tidy the lecture notes","mode":"","filter":"","locked":"","armed":false,"note":"30m"'
input tap:enter; expect "today does not have it" today '.[-1] | .name == "Tidy the lecture notes" and .id == "notes" and .until - .since >= 1800000'
expect "its note does not have it" tracked "Tidy the lecture notes" 1
grep -q '^status: open$' "$notes/Tidy the lecture notes.md" || fail "something else changed: $(cat "$notes/Tidy the lecture notes.md")"
expect "it is still to be written" owes 0
expect "the panel stayed" closed
# Going on for a moment is not worth a line.
open; input tap:enter; expect "it did not go on" bar '"name":"Tidy the lecture notes"'; expect "the panel stayed" closed
open; input tap:enter; expect "it did not pause" bar '"name":""'; expect "the panel stayed" closed
tracked "Tidy the lecture notes" 1 || fail "a few seconds are in the note"
# Back to the start takes back what was written.
open; input tap:alt+r; expect "it does not ask" has '"label":"Yes, reset it"'; input tap:enter
expect "the note still has it" tracked "Tidy the lecture notes" 0
today 'all(.void)' || fail "today still has it"
input tap:esc; expect "the panel stayed" closed
echo "time: a task has its time in its note"

# The vault cannot be written: it is kept, also over a restart, and tried again.
started 20 90 "Send the revised proposal" proposal; restart; touch "$TASKS_FILE.fail"
open; input tap:enter; expect "it is not kept for later" owes 1; expect "the panel stayed" closed
restart; sleep 0.5; owes 1 || fail "it was forgotten"
rm "$TASKS_FILE.fail"; open; expect "it is not tried again" tracked "Send the revised proposal" 1
expect "it is still to be written" owes 0
input tap:esc; expect "the panel stayed" closed
echo "time: nothing is lost when the vault cannot be written"

# No task: only its time, and that is said. When it becomes one, the time comes along.
started 15 90 "shell move"; restart
open; expect "it is not said that only the time is kept" has '"note":"time only · 15m"'
input tap:enter; expect "today does not have it" today '.[-1] | .name == "shell move" and .id == ""'
expect "the panel stayed" closed; [[ ! -e "$notes/shell move.md" ]] || fail "it is in the vault"
open; input tap:alt+e; expect "Alt+E does not show the line" has '"text":"shell move'
type "due tomorrow"; expect "the change is not understood" has 'to the vault'; input tap:enter
expect "it is not in the vault" listed "shell move"
expect "the time did not come along" tracked "shell move" 1
today '.[-1].id | startswith("new")' || fail "today does not know the task"
expect "it is still said to be time only" has '"label":"shell move","mode":"","filter":"","locked":"","armed":false,"note":"15m"'
input tap:esc; expect "the panel stayed" closed
echo "time: what is no task says so, and can become one"

# Switched off yesterday: that is where it belongs, and today is empty.
nothing; late="$(($(date -d 'yesterday 23:00' +%s) * 1000))"
printf '{"name":"Answer the client","id":"mail","path":"","since":%s,"minutes":90}' "$late" > "$kept"; echo "$((late + 1800000))" > "$state_dir/now.seen"; restart
yesterday() { jq -e '.[0].id == "mail"' "$state_dir/days/$(date -d yesterday +%F).json" > /dev/null 2>&1; }; expect "yesterday does not have it" yesterday
[[ ! -s "$state_dir/days/$(date +%F).json" ]] || fail "today has it"
expect "its note does not have it" tracked "Answer the client" 1
grep -qF "startTime: $(date -u -d "@$((late / 1000))" +%FT%T.000Z)" "$notes/Answer the client.md" || fail "not at that time: $(cat "$notes/Answer the client.md")"

# The day as a line: a task is a full block, the rest a low one.
nothing; mkdir -p "$state_dir/days"; end="$(($(date +%s) * 1000))"
at() { echo "$((end - $1 * 60000))"; }
printf '[{"name":"Tidy the lecture notes","id":"notes","since":%s,"until":%s,"done":true},{"name":"tidy the cables","id":"","since":%s,"until":%s},{"name":"Answer the client","id":"mail","since":%s,"until":%s},{"name":"relax","id":"","since":%s,"until":%s}]' \
  "$(at 400)" "$(at 310)" "$(at 300)" "$(at 270)" "$(at 220)" "$(at 100)" "$(at 60)" "$(at 5)" > "$state_dir/days/$(date +%F).json"
restart; open; shot 1-day
type "tidy cables"; expect "it is not said before Enter" has '"note":"time only"'; shot 2-typed
input tap:esc tap:esc; expect "the panel stayed" closed

# Corrections. All of it is minutes ago, so the hour of the test does not matter.
hm() { date -d "@$(($(date +%s) - $1 * 60))" +%H:%M; } # hm <minutes ago>
both() { cat "$state_dir"/days/*.json 2>/dev/null | jq -se "add | $1" > /dev/null; } # over midnight or not
# Where the last block of the day is: the rightmost run of one colour in its line.
block() {
  grim -g "$((middle - 360)),181 720x1" -t ppm - | python3 -I -c '
import sys
data = sys.stdin.buffer.read()[-2160:]
pixels = [data[i:i + 3] for i in range(0, 2160, 3)]
end = next(i for i in range(719, 3, -1) if pixels[i] != pixels[-1] and len({*pixels[i - 3:i + 1]}) == 1)
print(f"click:{int(sys.argv[1]) + end - 1},181")' "$((middle - 360))"
}
# Forgotten to stop.
started 60 90 "Tidy the lecture notes" notes; rm -rf "$notes"; restart
open; type "pause -20m"; expect "a pause since a while is not understood" has "\"note\":\"since $(hm 20)"; shot 3-ended
input tap:enter; expect "it did not pause back then" both '.[-1].until - .[-1].since | . >= 2340000 and . <= 2460000'
expect "it did not pause" bar_like '"paused":\["Tidy the lecture notes, (39|40|41)m"\]'
expect "its note does not have it" tracked "Tidy the lecture notes" 1; expect "the panel stayed" closed
# Forgotten to change: what is new began back then, and what ran gives that time away.
nothing; started 60 90 "Tidy the lecture notes" notes; rm -rf "$notes"; restart
open; type "client -20m"; expect "the task is not found" has '"label":"Answer the client"'
input tap:enter; expect "it did not begin back then" bar_like '"name":"Answer the client","spent":"(19|20|21)m'
expect "the old one has that time as well" bar_like '"paused":\["Tidy the lecture notes, (39|40|41)m"\]'; expect "the panel stayed" closed
open; input tap:enter; expect "it did not pause" bar '"name":""'; expect "the panel stayed" closed
both 'length == 2 and .[1].id == "mail" and .[0].until == .[1].since and (.[1].until - .[1].since | . >= 1140000 and . <= 1320000)' || fail "the day says otherwise: $(cat "$state_dir"/days/*.json)"
started 60 90 "Tidy the lecture notes" notes; rm -rf "$notes"; restart; open; type "pause -20m"; input tap:enter; expect "it did not pause" bar '"name":""'; expect "the panel stayed" closed
# Forgotten altogether: for a task, where nothing else was.
open; type "client $(hm 90)-$(hm 50)"; expect "it is not offered" has '"label":"Answer the client"'; has 'the rest is taken' || fail "what is there already is not said: $(ipc menus state)"; shot 4-record
input tap:enter; expect "it is not written down" both 'map(select(.id == "mail")) | length == 1 and (.[0].until - .[0].since | . >= 1740000 and . <= 1920000)'
expect "its note does not have it" tracked "Answer the client" 1; bar '"name":""' || fail "it began"; expect "the panel stayed" closed
open; type "relax $(hm 15)-$(hm 5)"; expect "it is not offered" has '"label":"relax"'; input tap:enter; expect "it is not written down" both 'map(select(.name == "relax" and .id == "")) | length == 1'
expect "the panel stayed" closed
# What was tracked, as a list. One is changed like a task: its line.
open; type log; expect "the day is not listed" has '"count":3,"selected":0,"label":"relax"'; shot 5-log
input tap:enter; expect "it is not a line" has "\"text\":\"relax $(hm 15)-"
input tap:ctrl+u; type "lecture $(hm 15)-$(hm 10)"; expect "the task is not among what it can be" has '"count":2,"selected":0,"label":"lecture"'; shot 6-mend
input tap:down tap:enter; expect "it is not for the task now" both 'map(select(.id == "notes")) | length == 2 and .[1].until - .[1].since < 330000'
expect "its note does not have both" tracked "Tidy the lecture notes" 2
expect "it did not go back to the list" has '"text":"log","count":3,"selected":0,"label":"Tidy the lecture notes"'
# Taken away, and back again.
input tap:alt+w; expect "it is not said that it is gone" has '"note":"removed'; expect "its note still has it" tracked "Tidy the lecture notes" 1; shot 7-removed
input tap:enter; expect "it did not come back" tracked "Tidy the lecture notes" 2; has '"note":"removed' && fail "it is still said to be gone"
input tap:esc; expect "the panel stayed" closed
# With the mouse: its block in the day.
open; expect "the day is not drawn" has '"text":""'; sleep 0.4; shot 8-line; input $(block); expect "a click on a block does not open the list" has '"text":"log"'
input tap:esc; expect "the panel stayed" closed
echo "time: what was forgotten or wrong can be corrected"

no_qml_errors
echo "time: PASS"
