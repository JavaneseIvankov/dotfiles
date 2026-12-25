#!/usr/bin/env bash
# Apps, windows, clipboard and the other menus of fuzzel-utils inside a nested niri,
# with real keys and clicks, and fuzzel as the fallback. The real fuzzel-utils runs,
# without network so that it cannot see or change tabs of a real browser.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export REPO_ROOT QS_BIN="${QS_BIN:-qs}"
NIRI_BIN="${NIRI_BIN:-niri}"
utils="$(command -v fuzzel-utils)" || { echo "FAIL: fuzzel-utils is not installed" >&2; exit 1; }
source "$REPO_ROOT/tests/lib/nested.sh"

fonts="$HOME/.local/share/fonts"
export HOME="$TMP/home" XDG_CACHE_HOME="$TMP/home/.cache" XDG_DATA_HOME="$TMP/data" XDG_DATA_DIRS="$TMP/none" XDG_CURRENT_DESKTOP=niri
mkdir -p "$XDG_CACHE_HOME" "$XDG_DATA_HOME/applications"
ln -s "$fonts" "$XDG_DATA_HOME/fonts" # the same letters as on the desktop
app() { printf '[Desktop Entry]\nType=Application\nName=%s\nGenericName=%s\nExec=%s\n%s\n' "$2" "$3" "$4" "${5:-}" > "$XDG_DATA_HOME/applications/$1.desktop"; }
app calendar Calendar Planner "calendar --new-window %U"
app calculator Calculator "" calculator
app top Top "System monitor" "top -d 1" Terminal=true
app files Files "" files "Path=$TMP"
app hidden "Calm hidden" "" hidden NoDisplay=true
printf 'calendar.desktop|1\ncalculator.desktop|5\ngone.desktop|3\n' > "$XDG_CACHE_HOME/fuzzel"

ln -s "$REPO_ROOT/tests/lib/stand-in.sh" "$TMP/bin/fuzzel"
ln -s "$REPO_ROOT/scripts" "$HOME/scripts" # where niri/config.kdl looks for them
# "slow" holds how long it takes, or that it finds nothing at all.
printf '#!/bin/sh\ncase "$(cat "%s" 2>/dev/null)" in "") ;; none) exit 1 ;; *) sleep "$(cat "%s")" ;; esac\nexec unshare -rn "%s" "$@"\n' "$TMP/slow" "$TMP/slow" "$utils" > "$TMP/bin/fuzzel-utils"
magick -size 160x90 gradient:orange-navy "$TMP/copied.png"
cat > "$TMP/bin/cliphist" <<'C'
#!/usr/bin/env bash
case "$1" in
  list) printf '3\tnewest text\n2\t[[ binary data 1 KiB png 160x90 ]]\n1\toldest (text)\n' ;;
  decode) read -r line; if [[ "$line" == 2* ]]; then cat "${0%/bin/*}/copied.png"; else echo "decoded $line"; fi ;;
  delete) echo "cliphist delete $(cat)" >> "$COMMAND_LOG" ;;
esac
C
rm "$TMP/bin/wl-copy"; printf '#!/bin/sh\necho "copied $(cat)" >> "$COMMAND_LOG"\n' > "$TMP/bin/wl-copy"
chmod +x "$TMP/bin/"{fuzzel-utils,cliphist,wl-copy}

use_checkout_as_daily
start_nested_pair "$REPO_ROOT/tests/fixtures/menus.kdl"
width=${SCREEN_SIZE%x*} height=${SCREEN_SIZE#*x}
left=$((width / 2 - 300))

menus() { "$REPO_ROOT/scripts/menus.sh" "$@"; }
has() { ipc menus state | grep -qF -- "$1"; }
menu_has_keyboard() { has '"keyboard":true'; }
last_command() { [[ "$(tail -n 1 "$COMMAND_LOG")" == "$1" ]]; }
on_screen() { layer shell-picker; }
off_screen() { ! on_screen; }
closed() { has '"open":false' && off_screen; }
focused() { "$NIRI_BIN" msg -j focused-window | grep -qF "\"app_id\":\"$1\""; }
fail_menu() { fail "$1 (menus: $(ipc menus state), last command: $(tail -n 1 "$COMMAND_LOG"))"; }
expect() { local what="$1"; shift; for _ in $(seq 1 100); do "$@" && return; sleep 0.05; done; fail_menu "$what"; }
# open <key> <menu name>
open() { input "tap:super+$1"; expect "Super+$1 did not open $2" has "\"name\":\"$2\""; expect "$2 has no keyboard" menu_has_keyboard; }
row() { echo "$left,$((57 + 40 * $1 - 20))"; }
drawn() { expect "the menu is not drawn" shows "$((width / 2 + 200))" 15 100f0f; }
shot() { [[ -z "${SHOTS:-}" ]] || { sleep 0.4; grim "$SHOTS/$1.png"; }; }
window() { kitty --config NONE --class "$1" --title "$2" -o confirm_os_window_close=0 sh -c "exec cat" > /dev/null 2>&1 & NIRI_PIDS+=("$!"); }

# fuzzel is chosen until told otherwise, and cannot be left without a shell.
if menus use quickshell 2>/dev/null; then fail "switched to a shell that is not there"; fi
menus apps; last_command "fuzzel " || fail_menu "apps did not go to fuzzel"
start_shell
menus use quickshell > /dev/null
echo "menus: fuzzel stays until the shell can take over"

# Apps: most used first, one typing mistake forgiven, typed text as a command.
open d apps
has '"count":4,"selected":0,"label":"Calculator"' || fail_menu "wrong list"
shot apps
input tap:down tap:enter
expect "Enter did not start the second app" last_command "calendar --new-window"
expect "the launcher stayed" closed
grep -qx "calendar.desktop|2" "$XDG_CACHE_HOME/fuzzel" || fail "the start was not counted"
grep -qx "gone.desktop|3" "$XDG_CACHE_HOME/fuzzel" || fail "counts of other apps were lost"
open d apps
input tap:c tap:a tap:l tap:n tap:d tap:a tap:r
expect "a typing mistake finds nothing" has '"text":"calndar","count":1,"selected":0,"label":"Calendar"'
input tap:esc; expect "Esc did not close it" closed
open d apps; input tap:t tap:o tap:p tap:enter
expect "a terminal app did not get a terminal" last_command "kitty -e top -d 1"
open d apps; input tap:f tap:i tap:l tap:e tap:shift+enter
expect "Shift+Enter did not run the text" last_command "file"
open d apps; input tap:super+d
expect "the same key did not close it" closed
open d apps; drawn; input click:"$(row 1)"
expect "a click did not start the first app" last_command calculator
# The pointer only counts when it moves, not where it rests when the list opens.
input move:"$(row 3)"; open d apps; drawn; sleep 0.2; has '"selected":0' || fail_menu "a resting pointer chose a row"
input tap:esc; expect "Esc did not close it" closed
input move:"$(row 2)"; open d apps; drawn; sleep 0.2; has '"selected":0' || fail_menu "a pointer that moved in between chose a row"
input move:"$((left + 30)),$((57 + 40 * 3 - 22))"; expect "moving the pointer does not choose" has '"selected":2'
input tap:esc; expect "Esc did not close it" closed
open d apps; drawn; input click:"$left,$((height - 30))"
expect "a click outside did not close it" closed
count="$(wc -l < "$COMMAND_LOG")"
echo "menus: the app launcher works like fuzzel, with keys and mouse"

# Windows, with aliases.
window one "First window"; expect "no first window" focused one
window two "Second window"; expect "no second window" focused two
open w switch
has '"count":2' || fail_menu "wrong windows"
input tap:f tap:i tap:r tap:s tap:t; expect "typing did not filter" has '"count":1'
shot windows
input tap:enter; expect "Enter did not go to the window" focused one
open w switch; input tap:f tap:i tap:r tap:s tap:t tap:alt+e
expect "Alt+E does not ask for a name" has '"count":0'
expect "the question has no keyboard" menu_has_keyboard
input tap:z tap:e tap:d tap:enter; expect "the question stayed" closed
open w switch; input tap:z tap:e tap:d; expect "the new name is not found" has '"label":"zed (one)"'
input tap:super+d; expect "another key did not switch to apps" has '"name":"apps"'
expect "apps has no keyboard" menu_has_keyboard
input tap:super+e; expect "the leader menu did not replace it" leader_has_keyboard
has '"open":false' || fail_menu "two tools in the centre"
input tap:esc
echo "menus: windows, their names, and changing between tools"

# It opens on the key itself; what fuzzel-utils finds comes later. Long enough to look meanwhile, also
# when other tests run beside this one.
echo 2 > "$TMP/slow"
open w switch; has '"due":true' || fail_menu "it waits for the list before it opens"
input tap:z tap:e; expect "typing before the rows is lost" has '"due":true,"text":"ze"'
input tap:d tap:enter
expect "Enter before the rows did nothing with them" focused one; expect "it stayed" closed
open w switch; input tap:enter; expect "the rows did not come" has '"due":false,"text":"","count":2'
has '"open":true' || fail_menu "Enter without a word chose something nobody has seen"
input tap:esc; expect "the windows stayed" closed
open w switch; has '"due":true' || fail_menu "the second time it does not open at once"
input tap:super+w; expect "the same key did not close it while it waits" closed
open w switch; input tap:esc; expect "Esc did not close it while it waits" closed
open d apps; sleep 2.5; has '"name":"apps"' || fail_menu "a list nobody waits for came up after all"
input tap:esc; expect "apps stayed" closed
echo none > "$TMP/slow"; input tap:super+w; sleep 0.3; expect "an empty menu stayed when there is no list" closed
rm "$TMP/slow"
echo "menus: they open before their rows are there"

# Clipboard, with a picture; and a menu that takes new text.
open v cliphist
has '"count":3,"selected":0,"label":"newest text"' || fail_menu "wrong clipboard"
input tap:down; shot clipboard
input tap:down tap:enter
expect "Enter did not copy" last_command $'copied decoded 1\toldest (text)'
open v cliphist; input tap:down tap:down tap:alt+w
expect "Alt+W did not delete" last_command $'cliphist delete 1\toldest (text)'
open v cliphist; drawn; input click:"$((width / 2 + 60)),$((57 + 120 + 22))"
sleep 0.2; [[ "$(tail -n 1 "$COMMAND_LOG")" == *delete* ]] || fail_menu "clicking beside the buttons did something"
input tap:esc; expect "the clipboard stayed" closed
open t todo; input tap:m tap:i tap:l tap:k tap:ctrl+s
expect "Ctrl+S did not add" grep -qx milk "$HOME/.cache/todo.cache"
open t todo; has '"label":"milk"' || fail_menu "the new item is not listed"
shot todo
input tap:enter; expect "the list stayed" closed
if grep -qx milk "$HOME/.cache/todo.cache"; then fail "Enter did not finish it"; fi
echo "menus: clipboard and todo do what they did"

# The screen goes away and comes back, with a menu open and without one.
screen="$("$NIRI_BIN" msg -j outputs | python3 -c 'import json,sys; print(next(iter(json.load(sys.stdin))))')"
blink() { "$NIRI_BIN" msg output "$screen" off > /dev/null; sleep 0.5; "$NIRI_BIN" msg output "$screen" on > /dev/null; sleep 0.5; }
blink
open d apps; drawn; input tap:c tap:a tap:l tap:e; expect "typing does not arrive after the screen was gone" has '"text":"cale"'
blink; expect "the menu did not come back with the screen" menu_has_keyboard; drawn
input tap:esc; expect "Esc did not close it after the screen was gone" closed
input tap:super+e; expect "no leader menu after the screen was gone" leader_has_keyboard; expect "it is not drawn" layer shell-leader
input tap:esc
echo "menus: they survive a screen that was gone"

# Whoever asked goes away, the shell goes away, the shell is stuck.
printf 'a\nb\n' | MENU_NAME=test "$REPO_ROOT/scripts/menu-bin/fuzzel" --dmenu > "$TMP/out" & asker=$!
expect "a list from elsewhere did not open" has '"name":"test","keyboard":true'
kill "$asker"; expect "the list outlived the one who asked" closed
: > "$COMMAND_LOG"
kill -STOP "$SHELL_PID"
input tap:super+t; expect "a stuck shell does not give fuzzel" grep -q "^fuzzel --dmenu -p TODO" "$COMMAND_LOG"
kill -CONT "$SHELL_PID"; kill "$SHELL_PID"; wait "$SHELL_PID" 2>/dev/null || true
: > "$COMMAND_LOG"
input tap:super+d; expect "apps does not give fuzzel without the shell" last_command "fuzzel "
input tap:super+t; expect "todo does not give fuzzel without the shell" grep -q "^fuzzel --dmenu -p TODO" "$COMMAND_LOG"
start_shell; menus use fuzzel > /dev/null; : > "$COMMAND_LOG"
input tap:super+t; expect "going back to fuzzel does nothing" grep -q "^fuzzel --dmenu -p TODO" "$COMMAND_LOG"
echo "menus: fuzzel steps in whenever the shell cannot, and one command goes back"

if grep -nE '(^|[[:space:]])(ERROR|FATAL):|ReferenceError|TypeError|Unable to assign|Binding loop' "$TMP/qs.log"; then fail "QML errors in the log"; fi
echo "menus: PASS"
