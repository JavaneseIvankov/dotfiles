#!/usr/bin/env bash
# The AI sidebar and the "needs you" message inside a nested niri, next to a real
# window, with real keys and clicks. Sessions are made up and jumps are recorded.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export REPO_ROOT QS_BIN="${QS_BIN:-qs}"
NIRI_BIN="${NIRI_BIN:-niri}"
source "$REPO_ROOT/tests/lib/nested.sh"
use_checkout_as_daily
start_nested_pair "$REPO_ROOT/tests/fixtures/sidebar.kdl"
width=${SCREEN_SIZE%x*} height=${SCREEN_SIZE#*x}

has() { ipc sidebar state | grep -qF -- "$1"; }
window_width() { "$NIRI_BIN" msg -j windows | python3 -c 'import json,sys; print(int(json.load(sys.stdin)[0]["layout"]["tile_size"][0]))'; }
narrower() { (( $(window_width) <= full - 370 )); }
full_width() { [[ "$(window_width)" == "$full" ]]; }
typed() { [[ "$(cat "$TMP/typed")" == "$1" ]]; }
# session <id> <state> <minutes ago> [name]
session() { printf '{"id":"%s","name":"%s","title":"Chat about %s","agent":"claude","state":"%s","detail":"%s","since":%s,"unread":true,"app":"orca-ide","active":%s,"pids":[]}' \
  "$1" "${4:-$1}" "$1" "$2" "Which layout should I use?" "$(( ($(date +%s) - $3 * 60) * 1000 ))" "${ACTIVE:-false}"; }
sessions() { local IFS=,; echo "[$*]" >> "$SESSIONS_FILE"; }

# A window standing in for Orca; what it is typed ends up in a file.
: > "$TMP/typed"
kitty --config NONE --class orca-ide -o confirm_os_window_close=0 sh -c "stty -echo; echo ordinary window; exec cat > '$TMP/typed'" > "$TMP/kitty.log" 2>&1 &
NIRI_PIDS+=("$!")
until_ok "the test window did not open" window_width >/dev/null 2>&1
sessions "$(session w working 11 docs-cleanup)" "$(session n1 needs 6 api-refactor)" "$(session d done 24 fix-login)"
start_shell
full="$(window_width)"
until_ok "sessions did not arrive" has '"counts":{"needs":1,"working":1,"finished":1,"fresh":1}'
has '"notice":null' || fail "a message about a session that was waiting before the shell started"
grep -qF "1!" "$XDG_RUNTIME_DIR/ai-sessions.waybar" || fail "Waybar's file has no count"

# The message: shown for a new wait, keyboard stays in the window.
sessions "$(session w needs 0 docs-cleanup)" "$(session n1 needs 6 api-refactor)" "$(session d done 24 fix-login)"
until_ok "no message for a session that started waiting" layer shell-notice
shot notice
input tap:h tap:i tap:enter
until_ok "the message took the keyboard" typed hi
until_ok "the message is not drawn" shows "$((width / 2 - 60))" 4 100f0f
input click:"$((width / 2 - 60)),15"
until_ok "clicking the message did not jump" last_command "jump w"
until_ok "the message stayed after the jump" no_layer shell-notice
sessions "$(session w working 0)"
sessions "$(session w needs 0)"
until_ok "no second message" layer shell-notice
sessions "$(session w working 0)"
until_ok "the message stayed after it was answered" no_layer shell-notice
# While something else uses the centre it waits, and its ten seconds begin after that.
start_apps() { ipc menus apps; until_ok "Apps did not open" menu_takes_keys apps; }
start_apps; sessions "$(session w needs 0)"
until_ok "session did not arrive" has '"notice":"w"'; no_layer shell-notice || fail "a message over an open panel"
sleep 10.5; ipc menus close; until_ok "its time ran out unseen" layer shell-notice
sessions "$(session w working 0)"; until_ok "the message stayed after it was answered" no_layer shell-notice
# The keys go where it calls from, not to the longest wait.
sessions "$(session w needs 0)" "$(session n1 needs 6)"; until_ok "no third message" layer shell-notice
sleep 0.5; shot called; : > "$COMMAND_LOG"; input tap:super+a until:sidebar_has_keyboard; shot called-open; input tap:enter
until_ok "Super+A, Enter did not go to the one that called" last_command "jump w"
until_ok "the message stayed after the jump" no_layer shell-notice
sessions "$(session w working 0)" "$(session n1 needs 6)"; sessions "$(session w needs 0)" "$(session n1 needs 6)"
until_ok "no fourth message" layer shell-notice; sleep 0.5; : > "$COMMAND_LOG"; ipc sidebar jumpToWaiting
until_ok "a right click in Waybar did not go to the one that called" last_command "jump w"
ipc sidebar jumpToWaiting; until_ok "without a message it is not the longest wait" last_command "jump n1"
sessions "$(session w working 0)"; until_ok "session did not update" has '"needs":0'
input move:300,400 # a message under the pointer has another colour
sessions "$(session w needs 0)"; until_ok "no fifth message" layer shell-notice; : > "$COMMAND_LOG"
until_ok "the message is not drawn" shows "$((width / 2 - 60))" 4 100f0f; input rclick:"$((width / 2 - 60)),15"
until_ok "a right click on the message did not go there" last_command "jump w"
sessions "$(session w working 0)"; until_ok "session did not update" has '"needs":0'
ACTIVE=true
# Somebody who goes there without the message needs it no more.
kitty --config NONE --class other -o confirm_os_window_close=0 sleep 600 > /dev/null 2>&1 & other=$!
until_ok "no other window" focused other
sessions "$(session w needs 0)"; until_ok "no message about a session behind another window" layer shell-notice
kill "$other"; until_ok "the window is not in front" focused orca-ide
until_ok "the message stayed although you are there" no_layer shell-notice
sessions "$(session w working 0)"; until_ok "session did not update" has '"needs":0'
sessions "$(session w needs 0)"
until_ok "session did not update" has '"needs":1'
no_layer shell-notice || fail "a message about the session being looked at ($(ipc sidebar state); $("$NIRI_BIN" msg -j focused-window))"
ACTIVE=false
echo "sidebar: the message appears, jumps, goes away, and never takes the keyboard"

# Keyboard: Super+Shift+A for System; Super+A, arrows, Enter.
sessions "$(session w working 11 docs-cleanup)" "$(session n1 needs 6 api-refactor)" "$(session n2 needs 2 quickshell-explore)" "$(session d done 24 fix-login)"
until_ok "sessions did not update" has '"needs":2'
input tap:super+shift+a
until_ok "Super+Shift+A did not open System" has '"tab":"system","focused":true'
input tap:super+shift+a
until_ok "the same key did not close it" no_layer shell-sidebar
input tap:super+a until:sidebar_has_keyboard tap:enter
until_ok "Super+A, Enter did not go to the longest wait" last_command "jump n1"
until_ok "the sidebar stayed after going to the longest wait" no_layer shell-sidebar
input tap:super+a
until_ok "Super+A did not open the sidebar" layer shell-sidebar
until_ok "the sidebar has no keyboard" sidebar_has_keyboard
shot waiting
has '"tab":"waiting"' || fail "Super+A did not open Waiting"
input tap:shift+g tap:g tap:j tap:enter
until_ok "G, g, j, Enter did not jump to the second session" last_command "jump n2"
until_ok "the sidebar stayed after the jump" no_layer shell-sidebar
input tap:o tap:k tap:enter
until_ok "the keyboard did not return to the window" typed $'hi\nok'
echo "sidebar: usable with the keyboard alone"

# Pin: the window makes room; Esc returns the keyboard and it stays.
input tap:super+a
until_ok "Super+A did not open the sidebar again" sidebar_has_keyboard
input tap:p
until_ok "the window did not make room for the pinned sidebar" narrower
shot pinned
input tap:esc
until_ok "Esc did not give up the keyboard" has '"focused":false,"pinned":true'
input tap:a tap:enter
until_ok "the keyboard did not return to the window beside a pinned sidebar" typed $'hi\nok\na'
input tap:super+a
until_ok "Super+A did not focus the pinned sidebar" sidebar_has_keyboard
input click:"200,$((height - 60))"
until_ok "clicking the window did not take the keyboard back" has '"focused":false,"pinned":true'
input tap:b tap:enter
until_ok "typing after clicking the window went elsewhere" typed $'hi\nok\na\nb'
echo "sidebar: pinning makes room, and the keyboard is never stuck"

# Mouse only.
input click:"$((width - 36)),28"
until_ok "esc did not close the pinned sidebar" no_layer shell-sidebar
until_ok "the window did not get its width back" full_width
ipc sidebar click
until_ok "a click did not open the sidebar" layer shell-sidebar
has '"focused":false' || fail "opening by click took the keyboard"
until_ok "the sidebar is not drawn" shows "$((width - 370))" 400 100f0f
input click:"$((width - 190)),120"
until_ok "clicking the first session did not jump" last_command "jump n1"
ipc sidebar click
until_ok "a click did not open the sidebar again" layer shell-sidebar
until_ok "the sidebar is not drawn again" shows "$((width - 370))" 400 100f0f
input click:"200,$((height - 60))"
until_ok "clicking outside did not close it" no_layer shell-sidebar
echo "sidebar: usable with the mouse alone"

no_qml_errors
echo "sidebar: PASS"
