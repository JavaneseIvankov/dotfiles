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

for name in flexoki-soft gruvbox-dark; do
  theme use "$name" > /dev/null
  ipc leader open; until_ok "no menu" leader_has_keyboard; sleep 0.3; shot "$name-menu"; input tap:esc
  input tap:super+a; until_ok "no sidebar" sidebar_has_keyboard; shot "$name"; input tap:esc
  ipc menus calendar; until_ok "no calendar" calendar_has_keyboard; sleep 0.2; shot "$name-calendar"; input tap:esc
done
if grep -nE '(^|[[:space:]])(ERROR|FATAL):|ReferenceError|TypeError|Unable to assign|Binding loop' "$TMP/qs.log"; then fail "QML errors in the log"; fi
echo "theme: PASS"
