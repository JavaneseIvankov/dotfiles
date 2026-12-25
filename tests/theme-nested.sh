#!/usr/bin/env bash
# Changing the look while the shell runs: by command, by saving the file, from the menu,
# with a broken file, and after a restart.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export REPO_ROOT QS_BIN="${QS_BIN:-qs}"
NIRI_BIN="${NIRI_BIN:-niri}"
source "$REPO_ROOT/tests/lib/nested.sh"
source "$REPO_ROOT/tests/lib/bar.sh"

export SHELL_THEMES_DIR="$TMP/themes"
cp -r "$REPO_ROOT/themes" "$SHELL_THEMES_DIR"
theme() { "$REPO_ROOT/scripts/theme.sh" "$@"; }
save() { echo "$2" > "$TMP/new.json"; mv "$TMP/new.json" "$SHELL_THEMES_DIR/$1.json"; } # as an editor does
bar_is() { shows 25 6 "$1"; }

window kitty; until_ok "the window did not open" windows 1
use_bar "quickshell dock"
start_shell
until_ok "the bar is not drawn" bar_is 100f0f
[[ "$(theme status)" == "theme: flexoki-dark" ]] || fail "not the own look at first: $(theme status)"
[[ "$(theme use flexoki-light)" == "theme: flexoki-light" ]] || fail "it finds something wrong with a theme of its own"
until_ok "the bar did not change" bar_is fffcf0
ipc leader open; until_ok "no menu" leader_has_keyboard; sleep 0.2; shot theme-light-menu
input tap:esc
input tap:super+a; until_ok "no sidebar" sidebar_has_keyboard; shot theme-light
input tap:esc
echo "theme: another one shows at once"

save mine '{"bg": "#203040", "accent": "purple", "radius": 12, "fontSize": 18}'
theme use mine > /dev/null; until_ok "a new file is not used" bar_is 203040
"$NIRI_BIN" msg -j windows > /dev/null
save mine '{"bg": "#302010", "radius": 500}'
until_ok "saving the file did not show" bar_is 302010
theme status | grep -q "radius is not a number from 0 to 16" || fail "nobody says what is wrong: $(theme status)"
save mine '{"bg": '
until_ok "a broken file does not give the own look" bar_is 100f0f
theme status | grep -q "not JSON" || fail "nobody says that it is broken: $(theme status)"
save mine '{"bg": "#203040"}'
until_ok "the repaired file is not used" bar_is 203040
if theme use nothing 2> "$TMP/no"; then fail "a theme that does not exist was accepted"; fi
grep -q "flexoki-light" "$TMP/no" || fail "it does not say which there are"
bar_is 203040 || fail "a theme that does not exist changed something"
echo "theme: saving shows at once, and mistakes are named and harmless"

# From the menu, with the keyboard.
mkdir -p "$XDG_STATE_HOME/dotfiles-shell"; echo quickshell > "$XDG_STATE_HOME/dotfiles-shell/menus"
theme pick & PICK=$!
until_ok "no menu with themes" bash -c '"$0" ipc -p "$1" call menus state | grep -q "\"name\":\"theme\",\"keyboard\":true"' "$QS_BIN" "$SHELL_PATH"
shot theme-pick
input tap:g tap:r tap:u tap:v tap:enter
until_ok "the chosen one does not show" bar_is 282828
wait "$PICK"
theme pick & PICK=$!
until_ok "no menu with themes" bash -c '"$0" ipc -p "$1" call menus state | grep -q "\"name\":\"theme\",\"keyboard\":true"' "$QS_BIN" "$SHELL_PATH"
input tap:esc; wait "$PICK" || fail "leaving the menu is an error"
[[ "$(theme status)" == "theme: gruvbox-dark" ]] || fail "leaving the menu changed the theme"
kill "$SHELL_PID"; wait "$SHELL_PID" 2>/dev/null || true
start_shell
until_ok "it is forgotten after a restart" bar_is 282828
echo "theme: chosen from the menu, and kept"

# Dots: levels are counted in them, and a picture fills the place where nothing is listed.
magick -size 400x400 xc:black -fill white -draw "circle 200,200 200,60" "$TMP/ball.png"
save dotted "{\"texture\": \"dots\", \"picture\": \"$TMP/ball.png\"}"
lit() { grim -g "$((width - 300)),$((height - 370)) 220x140" -t ppm - | python3 -c 'import sys; d = sys.stdin.buffer.read().split(b"\n", 3)[3]; print(sum(v > 110 for v in d[1::3]))'; }
picture() { (( $(lit) > 2000 )); }
no_picture() { (( $(lit) == 0 )); }
theme use flexoki-dark > /dev/null; until_ok "not the own look" bar_is 100f0f
input tap:super+a; until_ok "no sidebar" sidebar_has_keyboard; sleep 0.3
no_picture || fail "something is drawn where nothing is listed"
[[ "$(theme use dotted)" == "theme: dotted" ]] || fail "it finds something wrong: $(theme status)"
until_ok "the picture is not drawn" picture; shot theme-dots
sessions=""; for i in $(seq 4); do sessions+="$(session "s$i" needs),"; done
long="Which of the two should it be, the one from the plan or the one that we have talked about since, or do you want both of them"
echo "[${sessions%,}]" | sed "s/Which?/$long/g" >> "$SESSIONS_FILE"
until_ok "the sessions did not arrive" bash -c '"$0" ipc -p "$1" call sidebar state | grep -q "\"needs\":4"' "$QS_BIN" "$SHELL_PATH"
sleep 0.5; shot theme-dots-full
if picture; then fail "the picture stays although the list needs the place"; fi
echo "[]" >> "$SESSIONS_FILE"; until_ok "the picture did not come back" picture
input tap:esc
# Closed just when the picture is ready: what answers then is gone.
save dotted "{\"texture\": \"dots\", \"picture\": \"$TMP/ball.png\", \"tx2\": \"#878581\"}"
for i in $(seq 1 14); do
  ipc sidebar key; sleep "0.$((280 + i * 25))"; ipc sidebar key; sleep 0.1
  ! grep -q "has crashed" "$TMP/qs.log" || fail "closing the sidebar while its picture is painted crashes the shell"
done
echo "theme: dots, and a picture only where there is room"

for name in flexoki-soft gruvbox-dark halftone; do
  theme use "$name" > /dev/null
  ipc leader open; until_ok "no menu" leader_has_keyboard; sleep 0.3; shot "$name-menu"; input tap:esc
  input tap:super+a; until_ok "no sidebar" sidebar_has_keyboard; shot "$name"; input tap:esc
  ipc menus calendar; until_ok "no calendar" calendar_has_keyboard; sleep 0.2; shot "$name-calendar"; input tap:esc
done
if grep -nE '(^|[[:space:]])(ERROR|FATAL):|ReferenceError|TypeError|Unable to assign|Binding loop' "$TMP/qs.log"; then fail "QML errors in the log"; fi
echo "theme: PASS"
