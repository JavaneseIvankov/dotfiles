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
open; expect "what runs is a row of the list" has '"count":3,"selected":-1'
input tap:super+b; expect "today does not have it" today '.[-1] | .name == "Tidy the lecture notes" and .id == "notes" and .until - .since >= 1800000'
expect "its note does not have it" tracked "Tidy the lecture notes" 1
grep -q '^status: open$' "$notes/Tidy the lecture notes.md" || fail "something else changed: $(cat "$notes/Tidy the lecture notes.md")"
expect "it is still to be written" owes 0
expect "the panel stayed" closed
# Going on for a moment is not worth a line.
open; type "lecture"; input tap:enter; expect "it did not go on" bar '"name":"Tidy the lecture notes"'; expect "the panel stayed" closed
open; input tap:super+b; expect "it did not pause" bar '"name":""'; expect "the panel stayed" closed
tracked "Tidy the lecture notes" 1 || fail "a few seconds are in the note"
# Back to the start takes back what was written.
open; input tap:super+r; expect "it does not ask" has '"label":"No, keep it"'; input tap:down tap:enter
expect "the note still has it" tracked "Tidy the lecture notes" 0
today 'all(.void)' || fail "today still has it"
input tap:esc; expect "the panel stayed" closed
echo "time: a task has its time in its note"

# The vault cannot be written: it is kept, also over a restart, and tried again.
started 20 90 "Send the revised proposal" proposal; restart; touch "$TASKS_FILE.fail"
open; input tap:super+b; expect "it is not kept for later" owes 1; expect "the panel stayed" closed
restart; sleep 0.5; owes 1 || fail "it was forgotten"
rm "$TASKS_FILE.fail"; open; expect "it is not tried again" tracked "Send the revised proposal" 1
expect "it is still to be written" owes 0
input tap:esc; expect "the panel stayed" closed
echo "time: nothing is lost when the vault cannot be written"

# No task: only its time, and that is said. When it becomes one, the time comes along.
started 15 90 "shell move"; restart
open; shot 0-alone; input tap:enter; sleep 0.3; bar '"name":"shell move"' || fail "Enter did something to what runs"
input tap:super+b; expect "today does not have it" today '.[-1] | .name == "shell move" and .id == ""'
expect "the panel stayed" closed; [[ ! -e "$notes/shell move.md" ]] || fail "it is in the vault"
open; input tap:super+e; expect "Super+E does not show the line" has '"text":"shell move'
type "due tomorrow"; expect "the change is not understood" has 'to the vault'; input tap:enter
expect "it is not in the vault" listed "shell move"
expect "the time did not come along" tracked "shell move" 1
today '.[-1].id | startswith("new")' || fail "today does not know the task"
input tap:esc; expect "the panel stayed" closed
echo "time: what is no task says so, and can become one"

# Switched off yesterday: that is where it belongs, and today is empty.
nothing; late="$(($(date -d 'yesterday 23:00' +%s) * 1000))"
ended() { printf '[{"name":"%s","id":"","since":%s,"until":%s,"done":false}]' "$1" "$(($2 - 3600000))" "$2"; } # a day with one entry
earlier="$state_dir/days/$(date -d '2 days ago' +%F).json" yesterdays="$state_dir/days/$(date -d yesterday +%F).json"; mkdir -p "$state_dir/days"
ended "long ago" "$((late - 86400000))" > "$earlier"; before="$(cat "$earlier")"; ended "dinner" "$late" > "$yesterdays"
printf '{"name":"Answer the client","id":"mail","path":"","since":%s,"minutes":90}' "$late" > "$kept"; echo "$((late + 1800000))" > "$state_dir/now.seen"; restart
yesterday() { jq -e '.[-1].id == "mail"' "$state_dir/days/$(date -d yesterday +%F).json" > /dev/null 2>&1; }; expect "yesterday does not have it" yesterday
[[ ! -s "$state_dir/days/$(date +%F).json" ]] || fail "today has it"
expect "its note does not have it" tracked "Answer the client" 1
grep -qF "startTime: $(date -u -d "@$((late / 1000))" +%FT%T.000Z)" "$notes/Answer the client.md" || fail "not at that time: $(cat "$notes/Answer the client.md")"
# The first of the new day goes in its own file, and leaves those of the days before as they are.
open; type "relax -5m"; input tap:enter; expect "the panel stayed" closed; open; input tap:super+b; expect "today does not have it" today 'map(.name) == ["relax"]'; expect "the panel stayed" closed
sleep 0.3; jq -e 'map(.name) == ["dinner", "Answer the client"]' "$yesterdays" > /dev/null || fail "yesterday has changed: $(cat "$yesterdays")"
[[ "$(cat "$earlier")" == "$before" ]] || fail "the day before has changed: $(cat "$earlier")"

# You left before midnight and say so in the morning: that is of yesterday too.
late="$(($(date -d 'yesterday 22:00' +%s) * 1000))"; nothing; rm -rf "$state_dir/days"
printf '{"name":"Answer the client","id":"mail","path":"","since":%s,"minutes":0}' "$late" > "$kept"; date +%s000 > "$state_dir/now.seen"; echo "$((late + 5400000))" > "$state_dir/away.since"; restart; sleep 1.5; input move:300,400 move:310,410
if ((($(date +%s) * 1000 - late - 5400000) < 86400000)); then
  expect "nobody asks who comes back" card "Away since 23:30"; open; input tap:super+s; expect "the panel stayed" closed
  expect "yesterday does not have it" yesterday; [[ ! -s "$state_dir/days/$(date +%F).json" ]] || jq -e '. == []' "$state_dir/days/$(date +%F).json" > /dev/null || fail "today has it"
fi

# The day as a line: a task is a full block, the rest a low one.
nothing; mkdir -p "$state_dir/days"; end="$(($(date +%s) * 1000))"
at() { echo "$((end - $1 * 60000))"; }
printf '[{"name":"Tidy the lecture notes","id":"notes","since":%s,"until":%s,"done":true},{"name":"tidy the cables","id":"","since":%s,"until":%s},{"name":"Answer the client","id":"mail","since":%s,"until":%s},{"name":"relax","id":"","since":%s,"until":%s}]' \
  "$(at 400)" "$(at 310)" "$(at 300)" "$(at 270)" "$(at 220)" "$(at 100)" "$(at 60)" "$(at 5)" > "$state_dir/days/$(date +%F).json"
restart; open; shot 1-day
# What was not tracked is a line of the log, and not of the strip. Without ActivityWatch nobody
# knows whether that was work; with it lunch is not in the way.
type log; expect "the gaps are not listed" has '"count":6,"selected":0,"label":"relax"'; shot 1-gaps; input tap:down
expect "a gap does not say so" has '"selected":1,"label":"not tracked"'; input tap:esc tap:esc; expect "the panel stayed" closed
here() { printf '[{"since":%s,"until":%s,"here":true},{"since":%s,"until":%s,"here":false},{"since":%s,"until":%s,"here":true}]' "$(at 700)" "$(at 252)" "$(at 252)" "$(at 80)" "$(at 80)" "$(at 1)" > "$ACTIVITY_FILE"; }
# A fresh trace lets this check wait for this shell's startup publication.
export ACTIVITY_FILE="$TMP/activity-with-presence"
here; restart; open
week="$(for i in 6 5 4 3 2 1 0; do date -d "$i days ago" +%F; done | xargs)"
expect "it does not hear of the days it was off" grep -qsx "$week" "$ACTIVITY_FILE.told"
type log; expect "lunch is still a gap" has '"count":7'; shot 1-gaps-known; input tap:down
expect "it is not the time somebody was here" has "\"note\":\"$(date -d "@$(($(at 80) / 1000))" +%H:%M) to $(date -d "@$(($(at 60) / 1000))" +%H:%M) · 20m\""
input tap:enter; expect "it does not ask what it was" has '"count":6,"selected":0,"label":"What was it?"'; shot 1-gap
type "proposal"; expect "the task is not among what it can be" has '"count":2,"selected":0,"label":"proposal"'; input tap:down tap:enter
expect "the gap is not filled" today 'map(select(.id == "proposal")) | length == 1 and .[0].until - .[0].since == 1200000'
expect "its note does not have it" tracked "Send the revised proposal" 2 # one is from before
shot 1-filled; input tap:super+z; expect "it cannot be undone in the log" tracked "Send the revised proposal" 1
has '"text":"log","count":7' || fail "it is not the same list: $(ipc menus state)"; input tap:esc; expect "the list is not back" has '"text":""'
# With the startup batch out of the way, a correction republishes just today, and
# yesterday with it when what is there reaches back over midnight.
type log; expect "the log is not there" has '"text":"log","count":7'
published="$(wc -l < "$ACTIVITY_FILE.told")"
input tap:super+x
expect "the correction was not saved" today 'any(.[]; .name == "relax" and .void)'
published_today() { tail -n "+$((published + 1))" "$ACTIVITY_FILE.told" | grep -Exq "($(date -d yesterday +%F) )?$(date +%F)"; }
expect "the change is not told" published_today
input tap:esc; expect "the list is not back" has '"text":""'
rm "$ACTIVITY_FILE"; input tap:esc; expect "the panel stayed" closed; open; type "activitywatch off"; input tap:enter; expect "the panel stayed" closed
sleep 3.2; : > "$ACTIVITY_FILE.told"; restart; sleep 3.5; [[ ! -s "$ACTIVITY_FILE.told" ]] || fail "it is told although it is off"
open
type "tidy cables"; expect "it is not said before Enter" has '"note":"time only"'; shot 2-typed
input tap:esc tap:esc; expect "the panel stayed" closed

# Corrections. All of it is minutes ago, so the hour of the test does not matter.
from="$(date +%s)"; hm() { date -d "@$((from - $1 * 60))" +%H:%M; } # hm <minutes ago>, the same also when the minute changes meanwhile
both() { cat "$state_dir"/days/*.json 2>/dev/null | jq -se "add | $1" > /dev/null; } # over midnight or not
# Where the last block of the day is: the rightmost run of one colour in its line.
block() {
  grim -g "$((middle - 360)),216 720x1" -t ppm - | python3 -I -c '
import sys
data = sys.stdin.buffer.read()[-2160:]
pixels = [data[i:i + 3] for i in range(0, 2160, 3)]
end = next(i for i in range(719, 3, -1) if pixels[i] != pixels[-1] and len({*pixels[i - 3:i + 1]}) == 1)
print(f"click:{int(sys.argv[1]) + end - 1},216")' "$((middle - 360))"
}
# Forgotten to stop.
started 60 90 "Tidy the lecture notes" notes; rm -rf "$notes"; restart
open; type "pause -20m"; expect "a pause since a while is not understood" has "Pause Tidy the lecture notes at $(hm 20), with 40m"; shot 3-ended
input tap:enter; expect "it did not pause back then" both '.[-1].until - .[-1].since | . >= 2340000 and . <= 2460000'
expect "it did not pause" bar_like '"paused":\["Tidy the lecture notes, (39|40|41)m"\]'
expect "its note does not have it" tracked "Tidy the lecture notes" 1; expect "the panel stayed" closed
# Forgotten to change: what is new began back then, and what ran gives that time away.
nothing; started 60 90 "Tidy the lecture notes" notes; rm -rf "$notes"; restart
open; type "client -20m"; expect "the task is not found" has '"label":"Answer the client"'
input tap:enter; expect "it did not begin back then" bar_like '"name":"Answer the client","spent":"(19|20|21)m'
expect "the old one has that time as well" bar_like '"paused":\["Tidy the lecture notes, (39|40|41)m"\]'; expect "the panel stayed" closed
open; input tap:super+b; expect "it did not pause" bar '"name":""'; expect "the panel stayed" closed
both 'length == 2 and .[1].id == "mail" and .[0].until == .[1].since and (.[1].until - .[1].since | . >= 1140000 and . <= 1320000)' || fail "the day says otherwise: $(cat "$state_dir"/days/*.json)"
started 60 90 "Tidy the lecture notes" notes; rm -rf "$notes"; restart; open; type "pause -20m"; input tap:enter; expect "it did not pause" bar '"name":""'; expect "the panel stayed" closed
# Forgotten altogether: for a task, where nothing else was.
open; type "client $(hm 90)-$(hm 50)"; expect "it is not offered" has 'to “Answer the client”"'; has 'the rest is taken' || fail "what is there already is not said: $(ipc menus state)"; shot 4-record
input tap:enter; expect "it is not written down" both 'map(select(.id == "mail")) | length == 1 and (.[0].until - .[0].since | . >= 1740000 and . <= 1920000)'
expect "its note does not have it" tracked "Answer the client" 1; bar '"name":""' || fail "it began"; expect "the panel stayed" closed
open; type "relax $(hm 15)-$(hm 5)"; expect "it is not offered" has 'to “relax”"'; input tap:enter; expect "it is not written down" both 'map(select(.name == "relax" and .id == "")) | length == 1'
expect "the panel stayed" closed
# What was tracked, as a list. One is changed like a task: its line.
open; type log; expect "the day is not listed" has '"count":3,"selected":0,"label":"relax"'; shot 5-log
input tap:enter; expect "it is not a line" has "\"text\":\"relax $(hm 15)-"
input tap:ctrl+u; type "lecture $(hm 15)-$(hm 10)"; expect "the task is not among what it can be" has '"count":2,"selected":0,"label":"lecture"'; shot 6-mend
input tap:down tap:enter; expect "it is not for the task now" both 'map(select(.id == "notes")) | length == 2 and .[1].until - .[1].since < 330000'
expect "its note does not have both" tracked "Tidy the lecture notes" 2
expect "it did not go back to the list" has '"text":"log","count":3,"selected":0,"label":"Tidy the lecture notes"'
# A time that has not been, and one that ends before it begins, are said and not saved.
kept_days() { cat "$state_dir"/days/*.json; }; days_before="$(kept_days)"
input tap:enter tap:ctrl+u; type "lecture $(hm 15)-$(hm -90)"; expect "it does not say that it is still to come" has "\"note\":\"$(hm -90) is still to come\""; shot 6-to-come
input tap:enter; sleep 0.3; has '"text":"lecture' || fail "Enter saved it: $(ipc menus state)"
input tap:ctrl+u; type "lecture $(hm 15)-$(hm 20)"; expect "it does not say that it ends too soon" has "\"note\":\"$(hm 20) is not after $(hm 15)\""
input tap:enter; sleep 0.3; [[ "$(kept_days)" == "$days_before" ]] || fail "the days have changed: $(kept_days)"
input tap:esc; expect "it did not go back to the list" has '"text":"log","count":3,"selected":0'
# What is corrected can move in the list, and the next key is still about it. And back again, one by one.
input tap:enter tap:ctrl+u; type "tidy the lecture notes $(hm 118)-$(hm 100)"; expect "the change is not understood" has "$(hm 118) to $(hm 100)"; input tap:enter
expect "it is not the chosen one any more" has '"text":"log","count":4,"selected":3,"label":"Tidy the lecture notes"'; shot 6-moved
input tap:super+x; expect "another one was removed" both 'map(select(.void)) | length == 1 and .[0].id == "notes"'
input tap:super+z; expect "the removal is not undone" both 'map(select(.void)) == []'; has '"selected":3,"label":"Tidy the lecture notes"' || fail "what came back is not chosen: $(ipc menus state)"
input tap:super+z; expect "the change is not undone" bash -c '[[ "$(cat "$1"/days/*.json | jq -sc "add | map([.name, .since, .until])")" == "$(jq -sc "add | map([.name, .since, .until])" <<< "$2")" ]]' _ "$state_dir" "$days_before"
has '"text":"log","count":3,"selected":0,"label":"Tidy the lecture notes"' || fail "what came back is not chosen: $(ipc menus state)"
expect "its note does not have both" tracked "Tidy the lecture notes" 2
# Taken away, and back again.
input tap:super+x; expect "it is not said that it is gone" has '"note":"removed'; expect "its note still has it" tracked "Tidy the lecture notes" 1; shot 7-removed
input tap:enter; expect "it did not come back" tracked "Tidy the lecture notes" 2; has '"note":"removed' && fail "it is still said to be gone"
# Also when the one comes while the other is still being written.
touch "$TASKS_FILE.slow"; input tap:super+x; expect "it is not said that it is gone" has '"note":"removed'; sleep 0.5
tracked "Tidy the lecture notes" 2 || fail "it is not being written any more, so this says nothing"; input tap:enter; expect "it did not come back" both 'map(select(.void)) == []'; sleep 1
expect "its note does not have what came meanwhile" tracked "Tidy the lecture notes" 2; expect "it is still owed" owes 0; tracked "Tidy the lecture notes" 2 || fail "its note does not have both"; rm "$TASKS_FILE.slow"
input tap:esc tap:esc; expect "the panel stayed" closed
# With the mouse: its block in the day.
open; expect "the day is not drawn" has '"text":""'; sleep 0.4; shot 8-line; input $(block); expect "a click on a block does not open the list" has '"text":"log"'
input tap:esc tap:esc; expect "the panel stayed" closed
echo "time: what was forgotten or wrong can be corrected"

no_qml_errors
echo "time: PASS"
