#!/usr/bin/env bash
# The one thing you do now (services/Focus.qml): its panel, its place in the bar and
# parking a thought, inside a nested niri with real keys and clicks. The tasks are made up
# (tests/lib/fake-taskforge.py) and the vault is an empty folder.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export REPO_ROOT QS_BIN="${QS_BIN:-qs}"
NIRI_BIN="${NIRI_BIN:-niri}"
source "$REPO_ROOT/tests/lib/nested.sh"

fonts="$HOME/.local/share/fonts"
export HOME="$TMP/home" XDG_CACHE_HOME="$TMP/home/.cache" XDG_DATA_HOME="$TMP/data" XDG_DATA_DIRS="$TMP/none"
export SHELL_MENUS="$REPO_ROOT/scripts/menus.sh" SHELL_TASKS="$REPO_ROOT/scripts/tasks.sh"
export TASKFORGE_VAULT="$TMP/vault" TASKS_FILE="$TMP/tasks.json"
mkdir -p "$XDG_CACHE_HOME" "$XDG_DATA_HOME" "$TASKFORGE_VAULT/20-Inbox"
ln -s "$fonts" "$XDG_DATA_HOME/fonts" # the same letters as on the desktop
ln -s "$REPO_ROOT/tests/lib/fake-taskforge.py" "$TMP/bin/taskforge"
ln -s "$REPO_ROOT/tests/lib/stand-in.sh" "$TMP/bin/fuzzel"
printf '#!/bin/sh\necho "fuzzel-utils $*" >> "$COMMAND_LOG"\n' > "$TMP/bin/fuzzel-utils"; chmod +x "$TMP/bin/fuzzel-utils"
day() { date -d "$1 days" +%F; }
task() { printf '{"id":"x%s","stable_id":"%s","title":"%s","priority":"%s","due":%s,"scheduled":null,"file_path":"TaskNotes/Tasks/%s.md"}' "$1" "$1" "$2" "${4:-none}" "${3:-null}" "$2"; }
tasks() { local IFS=,; echo "[$*]" > "$TASKS_FILE"; }
tasks "$(task backup "Back up the old laptop")" "$(task mail "Answer the client" "\"$(day 3)\"")" "$(task notes "Tidy the lecture notes" "\"$(day 0)\"")" \
  "$(task proposal "Send the revised proposal" "\"$(day -2)\"")"

use_checkout_as_daily
start_nested_pair "$REPO_ROOT/tests/fixtures/focus.kdl"
width=${SCREEN_SIZE%x*} middle=$((${SCREEN_SIZE%x*} / 2))
mkdir -p "$XDG_STATE_HOME/dotfiles-shell"; echo quickshell | tee "$XDG_STATE_HOME/dotfiles-shell/menus" > "$XDG_STATE_HOME/dotfiles-shell/notifications"
kept="$XDG_STATE_HOME/dotfiles-shell/now.json"
use_bar "quickshell dock"
: > "$TMP/typed"

has() { ipc menus state | grep -qF -- "$1"; }
bar() { ipc focus state | grep -qF -- "$1"; }
closed() { has '"open":false' && ! layer shell-picker; }
listed() { grep -qF "\"title\": \"$1\"" "$TASKS_FILE" || grep -qF "\"title\":\"$1\"" "$TASKS_FILE"; }
not_listed() { ! listed "$1"; }
focused() { "$NIRI_BIN" msg -j focused-window | grep -qF "\"app_id\":\"$1\""; }
last_command() { [[ "$(tail -n 1 "$COMMAND_LOG")" == "$1" ]]; }
expect() { local what="$1"; shift; for _ in $(seq 1 100); do "$@" && return; sleep 0.05; done; fail "$what (menus: $(ipc menus state), focus: $(ipc focus state), last command: $(tail -n 1 "$COMMAND_LOG"))"; }
open() { input tap:super+t; expect "Super+T did not open the panel" has '"name":"focus","keyboard":true'; }
keys() { local i letter; for ((i = 0; i < ${#1}; i++)); do letter="${1:i:1}"; if [[ "$letter" == ' ' ]]; then printf 'tap:space '; else printf 'tap:%s ' "$letter"; fi; done; }
type() { input $(keys "$1"); }
shot() { [[ -z "${SHOTS:-}" ]] || { sleep 0.4; grim "$SHOTS/$1.png"; }; }
# started <minutes ago> <limit> <name> [id]: as if the shell had kept it.
started() { printf '{"name":"%s","id":"%s","path":"%s","since":%s,"minutes":%s}' "$3" "${4:-}" "${4:+$TASKFORGE_VAULT/$4.md}" "$((($(date +%s) - $1 * 60) * 1000))" "$2" > "$kept"; }
news() { ipc notifications state | grep -qF -- "$1"; }
session() { printf '[{"id":"a","name":"api-refactor","title":"Chat","agent":"claude","state":"%s","detail":"Which?","since":%s,"unread":true,"app":"orca-ide","active":false,"pids":[]}]\n' "$1" "$(($(date +%s) * 1000))" >> "$SESSIONS_FILE"; }
ai() { ipc sidebar state | grep -qF -- "$1"; }
restart() { kill "$SHELL_PID"; wait "$SHELL_PID" 2>/dev/null || true; start_shell; }

start_shell
kitty --config NONE --class editor -o confirm_os_window_close=0 sh -c "stty -echo; exec cat >> '$TMP/typed'" > /dev/null 2>&1 & NIRI_PIDS+=("$!")
expect "no window" focused editor
expect "the tasks were not read" bar '"name":"","spent":"","over":false,"tasks":"ok"'

# A task of the vault: what is late is first, Enter starts it.
open; has '"count":4,"selected":0,"label":"Send the revised proposal"' || fail "wrong list: $(ipc menus state)"
has '"note":"2 days late"' || fail "it is not said that it is late"
shot 1-panel
input tap:super+t; expect "the same key did not close it" closed
open; input tap:down tap:enter; expect "Enter did not start the second task" bar '"name":"Tidy the lecture notes","spent":"0:0'
expect "the panel stayed" closed
expect "the window has no focus again" focused editor
listed "Tidy the lecture notes" || fail "starting changed the task"
echo "focus: a task from the vault can be started"

# Anything that is typed, with a limit.
open; type "shell move 90m"
expect "what was typed is not offered" has '"count":1,"selected":0,"label":"shell move"'
has "\"note\":\"until $(date -d '90 minutes' +%H:%M)\"" || has "\"note\":\"until $(date -d '89 minutes' +%H:%M)\"" || fail "the limit is not understood"
shot 2-typed
input tap:enter; expect "Enter did not start it" bar '"name":"shell move"'
expect "the panel stayed" closed
grep -q '"minutes":90' "$kept" || fail "the limit was not kept"
shot 3-bar
echo "focus: so can anything that is typed, with a limit"

# A thought on the way: it is kept and the work goes on.
input tap:super+shift+t; expect "Super+Shift+T does not ask" has '"name":"park","keyboard":true'
type "another font for kitty"; shot 4-park
input tap:enter; expect "the question stayed" closed
expect "the thought was not kept" test -s "$TASKFORGE_VAULT/20-Inbox/another font for kitty.md"
expect "the window has no focus again" focused editor
input tap:o tap:k tap:enter; expect "typing does not go on in the window" grep -qx ok "$TMP/typed"
bar '"name":"shell move"' || fail "parking changed what runs"
input tap:super+shift+t; expect "Super+Shift+T does not ask" has '"name":"park","keyboard":true'
input tap:space tap:enter; expect "the question stayed" closed
input tap:super+shift+t; expect "Super+Shift+T does not ask" has '"name":"park","keyboard":true'
input tap:super+shift+t; expect "the same key did not close it" closed
sleep 0.3; [[ "$(ls "$TASKFORGE_VAULT/20-Inbox" | wc -l)" == 1 ]] || fail "nothing was written down as a thought"
echo "focus: a thought is parked without leaving the window"

# Over the limit, after a restart of the shell.
started 112 90 "shell move"; restart
expect "it is not over" bar '"name":"shell move","spent":"1:52 of 1:30","over":true'
sleep 0.5; shows "$((middle - 60))" 1 ec8b49 || fail "the bar does not show that it is over"
shot 5-over
open; has '"selected":0,"label":"shell move"' || fail "what runs is not first"; shot 6-running
type 30m; input tap:enter; expect "a new limit was not taken" bar '"name":"shell move","spent":"1:5'
expect "the panel stayed" closed; bar '"over":false' || fail "it is still over with a new limit"
open; input tap:enter; expect "Enter did not finish it" bar '"name":""'
expect "the panel stayed" closed
[[ ! -s "$kept" ]] || fail "it is still kept"
echo "focus: time over the limit is seen, also after a restart"

# While something is being done others have to wait: only their number is shown.
started 5 0 "shell move"; restart
/usr/bin/notify-send -a Chat "Budi" "look at this"; session needs
expect "the notification did not arrive" news '"unread":1'
expect "the session did not arrive" ai '"needs":1'
news '"popups":[]' && ! layer shell-popups || fail "a notification came in between"
ai '"notice":null' || fail "a session came in between"
shot 7-held
/usr/bin/notify-send -a Power -u critical "Battery empty" "x"
expect "a critical one was held back" news '"popups":["Battery empty"]'
session working; expect "the session did not go on" ai '"needs":0'
open; input tap:enter; expect "Enter did not finish it" bar '"name":""'
expect "the panel stayed" closed
news '"popups":["Battery empty"]' || fail "what was held came all at once"
/usr/bin/notify-send -a Chat "Budi" "done?"; session needs
expect "nothing pops up afterwards" news '"popups":["Budi","Battery empty"]'
expect "the session says nothing afterwards" ai '"notice":"a"'
shot 8-after
echo "focus: others wait until it is done"

# Finishing, stopping and changing. Only finishing changes the vault.
started 5 0 "Tidy the lecture notes" notes; restart
open; has '"count":4,"selected":0,"label":"Tidy the lecture notes"' || fail "it is listed twice"
input tap:alt+3; expect "Alt+3 did not stop it" bar '"name":""'; expect "the panel stayed" closed
listed "Tidy the lecture notes" || fail "stopping finished the task"
open; input tap:down tap:enter; expect "it did not start again" bar '"name":"Tidy the lecture notes"'
expect "the panel stayed" closed
open; input tap:down tap:enter; expect "Enter on another task did not change to it" bar '"name":"Send the revised proposal"'
expect "the panel stayed" closed; listed "Tidy the lecture notes" || fail "changing finished the task"
open; input tap:enter; expect "Enter did not finish the task" bar '"name":""'
expect "the vault does not know" not_listed "Send the revised proposal"
open; input tap:down tap:alt+1; expect "Alt+1 did not finish the other one" not_listed "Answer the client"
has '"open":true,"name":"focus"' || fail "it closed after one"
expect "the list is still the old one" has '"count":2'
type "buy cable"; input tap:ctrl+s; expect "Ctrl+S did not add it" listed "buy cable"
expect "the panel stayed" closed; bar '"name":""' || fail "adding started it"
open; input tap:alt+2; expect "Alt+2 did not open the note" last_command "$SHELL_TASKS open $TASKFORGE_VAULT/TaskNotes/Tasks/Tidy the lecture notes.md"
echo "focus: done, stop, change, add and open"

# The vault cannot be written: the task comes back, and it is said.
touch "$TASKS_FILE.fail"
open; input tap:alt+1; expect "nobody says that it failed" grep -q "^notify-send --urgency=critical.*Tidy the lecture notes" "$COMMAND_LOG"
expect "the task did not come back" has '"count":3,'
input tap:esc; expect "Esc did not close it" closed; rm "$TASKS_FILE.fail"

# Only with the mouse.
open; expect "the panel is not drawn" shows "$((middle + 200))" 47 100f0f
input click:"$((middle - 200)),$((32 + 57 + 20))"; expect "a click did not start the task" bar '"name":"Tidy the lecture notes"'
expect "the panel stayed" closed
input click:"$((middle - 60)),15"; expect "a click on the name did not open the panel" has '"name":"focus","keyboard":true'
input click:"$((middle - 60)),15"; expect "a click on the bar did not close it" closed
echo "focus: the mouse is enough"

# A long name gives way.
started 700 25 "Compare every kind of bread in the whole town and write down the best one"; restart
expect "it is not over" bar '"spent":"11:40 of 0:25","over":true'; shot 9-long

# Without the shell the old list is still there.
kill "$SHELL_PID"; wait "$SHELL_PID" 2>/dev/null || true; : > "$COMMAND_LOG"
input tap:super+t; expect "Super+T does nothing without the shell" last_command "fuzzel-utils todo"
input tap:super+shift+t; expect "Super+Shift+T does nothing without the shell" grep -q "^fuzzel --dmenu --lines 0 --prompt PARK" "$COMMAND_LOG"
start_shell
if grep -nE '(^|[[:space:]])(ERROR|FATAL):|ReferenceError|TypeError|Unable to assign|Binding loop' "$TMP/qs.log"; then fail "QML errors in the log"; fi
echo "focus: PASS"
