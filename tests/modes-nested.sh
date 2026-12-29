#!/usr/bin/env bash
# The prefixes of the launcher (services/Modes.qml) inside a nested niri, with real keys
# and made-up data (tests/lib/modes.sh).
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export REPO_ROOT QS_BIN="${QS_BIN:-qs}"
NIRI_BIN="${NIRI_BIN:-niri}"
source "$REPO_ROOT/tests/lib/modes.sh"

sessions "$(session api-refactor needs 6 "Split the API client" "Keep the old endpoints for one more release, or remove them now?")" \
  "$(session docs-cleanup working 11 "Tidy the docs")" "$(session fix-login done 24 "Login fails on Safari")"
window planner "Shopping list"; window browser "Release notes"; window terminal "Build log"
echo '{ "remove": "Ctrl+X", "copy": "q" }' > "$SHELL_KEYS" # what a machine can change; "q" cannot be used
start_shell

# Off until chosen: a prefix is only text.
open; shot before-apps
type .a; expect "a dot is not searched as text" has '"text":".a"'
has '"mode":"","filter":""' || fail "there are modes without choosing them"
has '"count":0' || fail "\".a\" finds something"
shot before-a; input tap:esc; expect "Esc did not close it" closed
echo "modes: nothing changes until they are chosen"

menus modes inline > /dev/null
expect "the choice did not arrive" has '"style":"inline"'
open; shot inline-0; type .; expect "no list of modes" has '"mode":".","filter":""'; shot inline-1-dot
type a; expect ".a does not list the sessions" has '"text":".a","count":3,"selected":0,"label":"api-refactor","mode":".a"'
shot inline-2-a
type " fix"; expect "typing does not search the sessions" has '"count":1,"selected":0,"label":"fix-login"'; shot inline-3-a-fix
input tap:enter; expect "Enter did not go to the session" last_command "jump fix-login"
expect "the launcher stayed" closed
open; type .a!; expect ".a! is not only those waiting" has '"count":1,"selected":0,"label":"api-refactor","mode":".a","filter":"!"'
shot inline-a-waiting; input tap:esc; expect "Esc did not close it" closed
open; type .calen; expect "a dot before a word is a mode" has '"mode":""'
input tap:esc; expect "Esc did not close it" closed
input tap:super+a; expect "a shortcut does not open a mode" has '"count":3,"selected":0,"label":"api-refactor","mode":".a"'
# The list changes while it is open: Enter still means the same session.
expect "no keyboard" menu_takes_keys
input tap:down; expect "Down did not move" has '"label":"docs-cleanup"'
sessions "$(session new-one needs 1 "Just asked" "Yes?")" "$(session api-refactor needs 6 "Split" "Keep?")" "$(session docs-cleanup working 11 "Tidy the docs")"
expect "the selection moved to another session" has '"selected":2,"label":"docs-cleanup"'
input tap:esc; expect "Esc did not close it" closed
echo "modes: AI sessions, those waiting, and a shortcut to them"

# Windows: the one before first. It can be closed and brought here.
open; type .w; expect ".w does not list the windows" has '"count":3,"selected":0,"label":"Release notes (browser)","mode":".w"'
shot inline-w; input tap:enter; expect "Enter did not go to the window before" focused browser
expect "the launcher stayed" closed
open; type ".w build"; input tap:super+x; has '"count":1' || fail "the key that was changed still works"
input tap:ctrl+x; expect "the key of this machine did not close the window" has '"count":0'
echo "{}" > "$SHELL_KEYS"
input tap:esc; expect "Esc did not close it" closed
input tap:super+pagedown; expect "no empty workspace" bash -c "[[ \"\$('$NIRI_BIN' msg -j focused-window)\" == null ]]"
open; type ".w shopping"; expect "the other workspace is not said" has '"note":"workspace 1"'
input tap:super+m; expect "Super+M did not bring it" bash -c "'$NIRI_BIN' msg -j focused-window | python3 -c 'import json,sys; w=json.load(sys.stdin); sys.exit(w[\"app_id\"] != \"planner\")'"
"$NIRI_BIN" msg -j workspaces | python3 -c 'import json,sys; sys.exit(next(w["idx"] for w in json.load(sys.stdin) if w["is_focused"]) != 2)' || fail "it went to the window instead of bringing it"
expect "the launcher stayed" closed
echo "modes: windows can be reached, closed and brought here"

# Commands of the leader menu; what cannot be undone asks for Enter twice.
open; type ".e area"; expect ".e does not find a command" has '"label":"Screenshot › Area","mode":".e"'
has '"note":"super+e s a"' || fail "its keys are not said"
input tap:enter; expect "Enter did not run it" last_command "~/scripts/area-screenshot.sh"
expect "the launcher stayed" closed
open; type ".e lau"; shot inline-e; input tap:esc; expect "Esc did not close it" closed
count="$(wc -l < "$COMMAND_LOG")"
open; type ".e reboot"; input tap:enter; expect "Enter did not ask once more" has '"armed":true'
shot inline-e-danger; [[ "$(wc -l < "$COMMAND_LOG")" == "$count" ]] || fail "one Enter was enough to reboot"
input tap:esc; expect "Esc did not close it" closed

# System: Enter does what the row is for, a number sets it. The list stays.
open; type ".s bright"; expect "no brightness" has '"label":"Brightness","mode":".s"'
type " 40"; expect "the number is not understood" has '"note":"50% → 40%"'; shot inline-s
input tap:enter; expect "it was not set" last_command "brightness 40%"
has '"open":true' || fail "it closed after a change"
input tap:esc; expect "Esc did not close it" closed
open; type "=80+10%"; expect "it cannot count" has '"count":1,"selected":0,"label":"88","mode":"="'; shot inline-sum
input tap:enter; expect "the result was not copied" last_command "copied 88"
open; type ".f"; expect "no folders" has '"count":4,"selected":0,"label":"~/code/web-shop"'; shot inline-f
input tap:enter; expect "no terminal there" last_command "sh -c cd \"\$1\"; shift; exec \"\$@\" sh $HOME/code/web-shop kitty"
echo "modes: commands, system, sums and folders"

# A few of everything.
open; type ..; expect ".. does not list everything" has '"label":"api-refactor","mode":".."'
shot everything; type " cal"; expect "nothing found in everything" has '"label":"Calendar"'; shot everything-cal
input tap:enter; expect "an app did not start from there" last_command "calendar"

# Lists of fuzzel-utils, inside the launcher.
open; type ".v"; expect "the clipboard did not come" has '"count":3,"selected":0,"label":"npm run build","mode":".v"'; shot inline-v
type " old"; input tap:enter; expect "Enter did not copy" last_command $'copied decoded 1\toldest text'
expect "the launcher stayed" closed
open; type ".v old"; expect "the clipboard did not come" has '"label":"oldest text"'; input tap:super+x
expect "Super+X did not delete, so the keys are not read again" last_command $'cliphist delete 1\toldest text'
open; type ".t"; expect "no tasks" has '"count":2,"selected":0,"label":"buy milk","mode":".t"'; shot inline-t
type " call home"; input tap:ctrl+s; expect "Ctrl+S did not add" grep -q '"call home"' "$TASKS_FILE"
open; type ".t water"; input tap:enter; expect "Enter did not start it" bash -c "ipc focus state | grep -qF '\"name\":\"water the plants\"'"
mkdir -p "$TASKFORGE_VAULT/20-Inbox"
open; type ".p"; expect "no way to park" has '"mode":".p"'; input tap:enter; has '"open":true' || fail "nothing was parked, and it closed"
type " fix the door"; expect "the thought is not offered" has '"label":"Keep “fix the door” in the inbox","mode":".p"'; shot inline-p
input tap:enter; expect "Enter did not park it" grep -rqx 'fix the door' "$TASKFORGE_VAULT/20-Inbox"
expect "the launcher stayed" closed
# What is parked is listed, here and on Super+Shift+T. Enter alone chooses none of it.
open; type ".p"; expect "it is not listed" has '"count":1,"selected":-1'; input tap:esc; expect "Esc did not close it" closed
input tap:super+shift+t; expect "no panel of its own" menu_takes_keys park
expect "the panel does not list it" has '"count":1,"selected":-1'
input tap:enter; has '"open":true' || fail "Enter alone did something"
input tap:down; expect "Down chose nothing" has '"selected":0,"label":"fix the door"'; shot park-list
input tap:enter; expect "the parked note did not open" last_command "$SHELL_TASKS open $TASKFORGE_VAULT/20-Inbox/fix the door.md"
expect "the panel stayed" closed
input tap:super+shift+t; expect "no panel" menu_takes_keys park
expect "nothing to choose before typing" has '"count":1,"selected":-1'
input tap:down; expect "Down chose nothing" has '"selected":0,"label":"fix the door"'
type "the door"; expect "what was kept is not found" has '"count":2,"selected":0,"label":"Keep “the door” in the inbox"'; shot park-typed
input tap:enter; expect "Enter did not park it" grep -rqx 'the door' "$TASKFORGE_VAULT/20-Inbox"
expect "the panel stayed" closed
# What is asked after the choice is a menu of its own.
open; type ".x sleep"; expect "processes did not come" has '"count":1,"selected":0,"label":"99999002 sleep","mode":".x"'
input tap:enter; expect "it did not ask first" menu_takes_keys pkill
has '"count":2,"selected":0,"label":"Yes"' || fail "not the question"
input tap:enter; expect "Yes did not kill it" last_command "kill -9 99999002"
open; type ".b"; expect "no browser tabs" has '"count":3,"selected":0,"label":"Quickshell documentation (quickshell.example)","mode":".b"'
type " check"; input tap:enter; expect "Enter did not go to the tab" last_command "tab 2"
# Left before the answer came: it must not appear afterwards.
touch "$TMP/slow"
open; type ".v"; expect "not in the mode" has '"mode":".v"'
input tap:backspace; expect "Backspace did not leave it" has '"mode":"."'
sleep 1.5; has '"mode":"."' || fail "a list came that nobody waits for"
input tap:esc; expect "Esc did not close it" closed
sleep 0.3; has '"open":false' || fail "a list opened by itself"
rm "$TMP/slow"
grep -q "^fuzzel" "$COMMAND_LOG" && fail "the real fuzzel appeared"
echo "modes: tasks, and clipboard, processes and tabs of fuzzel-utils"

# The other look: the prefix becomes a label.
menus modes chips > /dev/null; expect "the choice did not arrive" has '"style":"chips"'
open; shot chips-0; type .a; expect "no sessions" has '"mode":".a"'; shot chips-1-a
input tap:space; expect "the prefix is still text" has '"text":"","count":3'; has '"locked":".a"' || fail "no label"; shot chips-2-label
type doc; expect "typing does not search in it" has '"text":"doc","count":1'; shot chips-3-doc
input tap:backspace tap:backspace tap:backspace; expect "the text is not empty" has '"text":""'
has '"locked":".a"' || fail "the label went with the last letter"
input tap:backspace; expect "Backspace did not take the label away" has '"mode":"","filter":"","locked":""'
type ".w"; input tap:tab; expect "Tab did not make the label" has '"locked":".w"'; shot chips-w
type ".v "; expect "not from one to the other" has '"locked":".v"'; input tap:esc; expect "Esc did not close it" closed
echo "modes: the same with labels"

# Everything else is as before, and off is off.
input tap:super+w; expect "Super+W does not work any more" menu_takes_keys switch
input tap:esc; expect "Esc did not close it" closed
menus modes off > /dev/null; expect "it cannot be switched off" has '"style":"off"'
open; type .a; expect "a prefix still works" has '"text":".a","count":0'; has '"mode":""' || fail "off is not off"
input tap:esc
no_qml_errors
echo "modes: PASS"
