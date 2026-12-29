#!/usr/bin/env bash
# Time in the shell: past the limit, pauses, and the question what you do. The card below the
# bar never takes the keyboard. The rest of the panel is in tests/focus-nested.sh.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export REPO_ROOT QS_BIN="${QS_BIN:-qs}"
NIRI_BIN="${NIRI_BIN:-niri}"
source "$REPO_ROOT/tests/lib/nested.sh"
source "$REPO_ROOT/tests/lib/focus.sh"

# The limit is reached while the shell runs: said in the minute in which the bar turns orange,
# and not in the next one. The clock is not early each time: `struck` has its own test.
begins=$((($(date +%s) + 80) / 60 * 60)) # the minute: there is time to start the shell before it
sleep $((begins - $(date +%s) > 60 ? begins - $(date +%s) - 60 : 0))
started 49 50 "shell move"; restart; bar '"over":false' || fail "it is over already: $(ipc focus state)"
sleep $((begins - $(date +%s) > 1 ? begins - $(date +%s) - 1 : 0)); expect "the limit was not reached" bar '"over":true'
expect "nobody says so in that minute" card "Time is up"
echo "focus: the limit is said on time"

# Past the limit, after a restart of the shell: a line below the bar that is left alone.
started 112 90 "shell move"; restart
# Another minute may begin meanwhile.
expect "it is not over" bar_like '"name":"shell move","spent":"1h 5[23]m of 1h 30m","over":true'
expect "nobody says so" bar_like '"card":"2[23] min over"'
expect "the card is not there" layer shell-focus
expect "the time line is not orange past the limit" shows 1000 32 ec8b49
shot 5-over
: > "$TMP/typed"; input tap:h tap:i tap:enter; expect "the card took the keyboard" grep -qx hi "$TMP/typed"
layer shell-focus || fail "typing sent it away"
open; card "" || fail "the card stays beside the panel"; no_layer shell-focus || fail "the card stays beside the panel"
has '"count":4,"selected":-1' || fail "what runs is in the list: $(ipc menus state)"; shot 6-running
type "+"; expect "+ is not more time" has '"label":"Give shell move 10 min more, until'
input tap:enter; expect "+ did not give more time" bar '"name":"shell move","spent":"1h 5'
expect "the panel stayed" closed; bar '"over":false' || fail "it is still over with more time"
grep -q '"minutes":12[2-4]' "$kept" || fail "not ten minutes from now: $(cat "$kept")"
open; type "-10m"; expect "- does not move the start" has '"label":"shell move began at'; shot 6-earlier
input tap:enter; expect "- did not move the start" bar '"name":"shell move","spent":"2h '
expect "the panel stayed" closed
open; type 30m; input tap:enter; expect "a new limit was not taken" grep -q '"minutes":15[2-4]' "$kept"
expect "the panel stayed" closed
# The same with the mouse.
started 60 50 "shell move"; restart; expect "nobody says so" card "10 min over"
expect "the card is not drawn" shows "$((middle - 100))" 38 100f0f
input click:"$((middle - 15)),48"; expect "a click on +10 min did nothing" bar '"over":false'
expect "the card stayed" no_layer shell-focus
# A break from the card has an end, so that it is said when it is over.
started 60 50 "shell move"; restart; expect "the card is not drawn" shows "$((middle - 100))" 38 100f0f
input click:"$((middle + 60)),48"; expect "a click on break did not pause" bar '"name":""'
jq -e '.rest.minutes == 10' "$state_dir/focus.json" > /dev/null || fail "the break has no end: $(cat "$state_dir/focus.json")"
echo "focus: past the limit it is said softly, and one key or click gives more time"

# A pause with a line for later. The time goes on where it was.
started 20 50 "shell move"; restart
open; type "break 5m: figure 3"; expect "no break is offered" has '"label":"Take a break for 5 min, until'; shot 7-break
input tap:enter; expect "it did not pause" bar '"name":"","spent":""'
bar '"paused":["shell move, 2' && bar 'figure 3"]' || fail "the line was not kept: $(ipc focus state)"
expect "the panel stayed" closed; shot 8-paused
open; has '"selected":0,"label":"shell move"' && has '"note":"figure 3' || fail "what waits is not first: $(ipc menus state)"
input tap:enter; expect "it did not go on" bar '"name":"shell move","spent":"2'
bar '"paused":[]' || fail "it still waits"
expect "the panel stayed" closed
open; input tap:super+b; expect "Super+B did not pause it" bar '"name":""'; expect "the panel stayed" closed
# The last thing can be undone, whatever it was.
open; has '"selected":0,"label":"shell move"' || fail "what waits is not first"; bar '"undo":"break"' || fail "it cannot be undone"; shot 9-undo
input tap:super+z; expect "Super+Z did not go on with it" bar_like '"name":"shell move","spent":"2.*"paused":\[\]'; bar '"undo":"start"' || fail "undone twice: $(ipc focus state)"
input tap:esc; expect "the panel stayed" closed
# Switched off half an hour ago: that was no work.
started 60 90 "shell move"; echo "$((($(date +%s) - 1800) * 1000))" > "$state_dir/now.seen"; restart
expect "the time went on while it was off" bar '"name":"","spent":"","over":false,"tasks":"ok","paused":["shell move, 30m"]'
echo "focus: a pause, also when the machine was off, keeps the time"

# Half an hour here without a word: a question, with the task that is in front.
nothing; export SHELL_PRESENT_MINUTES=30; restart
expect "nobody asks" card "Doing what?"; expect "the question is not there" layer shell-focus; shot 12-ask
kitty --config NONE --class reader -T "lecture-notes.md - tidy" -o confirm_os_window_close=0 sleep 999 > /dev/null 2>&1 & NIRI_PIDS+=("$!")
expect "no second window" focused reader; restart
expect "it does not see what is in front" card "Tidy the lecture notes?"; shot 13-guess
expect "the card is not drawn" shows "$((middle - 100))" 38 100f0f
open; has '"selected":0,"label":"Tidy the lecture notes"' && has '"note":"in front of you"' || fail "it is not the first answer"
input tap:super+s; expect "it did not begin back then" bar '"name":"Tidy the lecture notes","spent":"3'
expect "the panel stayed" closed
nothing; restart; expect "nobody asks again" card "Tidy the lecture notes?"
open; shot 15-asked; input tap:super+n; expect "the panel stayed" closed
restart; sleep 0.5; card "" || fail "it asks although Super+N said no"
nothing; restart; expect "nobody asks once more" card "Tidy the lecture notes?"
open; type "not working 2 hours"; expect "it is not understood" has '"label":"Ask nothing until'
input tap:enter; expect "the panel stayed" closed; restart; sleep 0.5; card "" || fail "it asks although nobody works"
open; type "ask after 0"; expect "the question cannot be turned off" has '"label":"Never ask what I do"'
input tap:enter; expect "the panel stayed" closed
sed -i 's/"quiet":[0-9]*/"quiet":0/' "$state_dir/focus.json"; restart; sleep 0.5; card "" || fail "it asks although it was turned off"
# Forgotten to go on: since you are here, unless it is only now.
waits() { nothing; printf '{"paused":[{"name":"shell move","id":"","path":"","spent":10,"minutes":90,"line":"","at":%s}]}\n' "$((($(date +%s) - 7200) * 1000))" > "$state_dir/focus.json"; restart; }
waits; open; expect "what waits is not first" has '"selected":0,"label":"shell move"'; shot 18-forgotten
input tap:super+s; expect "the time since you are here is not counted" bar_like '"name":"shell move","spent":"4[0-2]m'
expect "the panel stayed" closed
waits; open; type "go on"; expect "it is not understood" has '"count":1,"selected":0,"label":"Go on with shell move from now"'
input tap:enter; expect "it did not go on from now" bar_like '"name":"shell move","spent":"1[0-2]m'
expect "the panel stayed" closed
waits; open; input tap:enter; expect "Enter did not go on from now" bar_like '"name":"shell move","spent":"1[0-2]m'
expect "the panel stayed" closed
# Nobody is asked anything while away, and who comes back starts anew.
nothing; export SHELL_AWAY_SECONDS=2; restart; expect "nobody asks before that" card "Tidy the lecture notes?"
expect "it asks someone who is away" card ""
input move:300,400; sleep 0.5; card "" || fail "it asks at once who comes back"
unset SHELL_PRESENT_MINUTES SHELL_AWAY_SECONDS
echo "focus: it asks what you do, and lets you be"

# Left alone while something runs, also when the shell started again meanwhile. Then somebody
# is back, and is asked about it.
left_at() { when="$(($(date +%s) - $1 * 60))"; echo "${when}000" > "$state_dir/away.since"; when="$(date -d "@$when" +%H:%M)"; } # left_at <minutes ago>
gone() { started 60 0 "shell move"; left_at "$1"; restart; sleep 1.5; card "" || fail "it asks nobody"; input move:300,400 move:310,410; }
gone 40; expect "nobody asks who comes back" card "Away since $when"; expect "the question is not drawn" shows "$((middle - 100))" 38 100f0f; shot 19-away
bar_like '"name":"shell move","spent":"(60|61)m|1h' || fail "the time was cut without asking: $(ipc focus state)"
[[ ! -s "$state_dir/away.since" ]] || fail "it is still kept that nobody is here"
open; shot 20-away-panel; input tap:super+s; expect "it did not pause back then" bar_like '"paused":\["shell move, (19|20|21)m"\]'; expect "the panel stayed" closed
open; input tap:super+z; expect "it cannot be undone" bar_like '"name":"shell move","spent":"1h'; input tap:esc; expect "the panel stayed" closed
gone 40; expect "nobody asks who comes back" card "Away since $when"; input click:"$((middle + 5)),48"; expect "a click on pause then did nothing" bar_like '"paused":\["shell move, (19|20|21)m"\]'
gone 40; expect "nobody asks who comes back" card "Away since $when"; input click:"$((middle + 80)),48"; expect "the card stayed" no_layer shell-focus
bar_like '"name":"shell move","spent":"1h' || fail "keep it did not keep it: $(ipc focus state)"
open; input tap:super+s; sleep 0.3; bar_like '"name":"shell move"' || fail "it is still offered"; input tap:esc; expect "the panel stayed" closed
gone 40; expect "nobody asks who comes back" card "Away since $when"
open; expect "a row is selected while the task is running" has '"selected":-1'
input tap:down tap:super+f
expect "Super+F did not finish the running task" bar '"name":"","spent":""'
listed "Tidy the lecture notes" || fail "Super+F finished the highlighted task"
input tap:esc; expect "the panel stayed" closed
gone 10; sleep 0.5; card "" || fail "ten minutes are nothing"
# On battery the laptop fell asleep after a while, which paused it. The time until then counts, unless you say so.
asleep() { started 60 0 "shell move"; left_at 40; echo "$((($(date +%s) - 25 * 60) * 1000))" > "$state_dir/now.seen"; restart; sleep 1.5; input move:300,400 move:310,410; expect "it does not ask" card "Away since $when"; }
asleep; bar_like '"paused":\["shell move, (34|35|36)m"\]' || fail "it is not paused since it slept: $(ipc focus state)"
open; expect "a row is selected while the panel asks about the time away" has '"selected":-1'
input tap:super+f tap:super+f
has '"selected":-1' || fail "Super+F chose a row after sleep"
bar_like '"paused":\["shell move, (34|35|36)m"\]' || fail "Super+F finished the paused task without a selection"
listed "Tidy the lecture notes" || fail "Super+F finished a different task"
shot 21-slept; input tap:super+s; expect "it did not end back then" bar_like '"paused":\["shell move, (19|20|21)m"\]'; expect "the panel stayed" closed
open; input tap:super+z; expect "it cannot be undone" bar_like '"paused":\["shell move, (34|35|36)m"\]'; input tap:esc; expect "the panel stayed" closed
echo "focus: who comes back says what the time was"

# A long name gives way.
started 700 25 "Compare every kind of bread in the whole town and write down the best one"; restart
expect "it is not over" bar_like '"spent":"11h 4[0-2]m of 25m","over":true'; shot 14-long
# How a time is written is a choice, and it is kept.
open; type settings; expect "the settings are not listed" has '"count":6,"selected":0,"label":"Remind past the limit, every"'
input tap:down tap:down tap:down tap:down; expect "it is not among them" has '"label":"How a time is written"'; shot 16-settings
input tap:enter; expect "it does not say what will be" has '"text":"1:20","count":1,"selected":0,"label":"Write times as 1:20"'
input tap:enter; expect "the time is written as before" bar_like '"spent":"11:4[0-9] of 0:25"'
expect "it is not back at the settings" has '"text":"settings","count":6,"selected":4'; input tap:esc tap:esc; expect "the panel stayed" closed; shot 17-clock
restart; expect "it was not kept" bar_like '"spent":"11:4[0-9] of 0:25"'

no_qml_errors
echo "reminders: PASS"
