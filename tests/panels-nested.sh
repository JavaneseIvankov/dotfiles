#!/usr/bin/env bash
# What Super does while a panel has the keyboard, inside a nested niri, next to real windows.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export REPO_ROOT QS_BIN="${QS_BIN:-qs}"
NIRI_BIN="${NIRI_BIN:-niri}"
source "$REPO_ROOT/tests/lib/nested.sh"
echo "{}" > "$SHELL_KEYS"
source "$REPO_ROOT/tests/lib/panels.sh"

# Every panel: Super+Q closes it and not the window below.
for one in t:focus d:apps w:switch v:cliphist shift+t:park; do
  panel "${one%:*}" "${one#*:}"
  input tap:super+h tap:super+2 tap:super+comma
  sleep 0.2
  workspace_is 1 || fail "Super+2 went to another workspace below ${one#*:}"
  text_is "" || fail "Super typed into ${one#*:}"
  input tap:super+q
  expect "Super+Q did not close ${one#*:}" closed
  stay 3 "Super+Q in ${one#*:} closed a window"
  focused right || fail "Super+H below ${one#*:} moved the focus"
done
ipc menus calendar; expect "no calendar" calendar_has_keyboard
input tap:super+q
expect "Super+Q did not close the calendar" closed
stay 3 "Super+Q in the calendar closed a window"
echo "panels: Super+Q closes the panel, and nothing reaches the window below"

# The thumb that opened it is still on Super.
input down:super tap:t wait:150 tap:q tap:u tap:i tap:z up:super
expect "typing with Super held" text_is quiz
stay 3 "typing with Super held closed a window"
input tap:super+q; expect "it stayed" closed
input down:super tap:t wait:150 tap:t tap:e tap:s tap:t up:super
expect "the letter that opened it is a letter as well" text_is test
input tap:super+d
expect "Super+D did not take its place" menu_takes_keys apps
input tap:super+d
expect "the same key did not close it" closed
panel t focus
input down:super tap:e; expect "Super+E did not edit the task" has '"text":"Send the revised proposal due'
input tap:t tap:d up:super; expect "typing after Super+E with the thumb still down" has ' td","count"'
input tap:super+e; sleep 0.2; has '"open":true' || fail "Super+E while editing threw away what was typed"
input tap:super+q; expect "Super+Q did not close it while editing" closed
panel d apps
input tap:super+e
expect "Super+E did not open the leader menu" leader_has_keyboard
expect "the panel stayed below the leader menu" has '"open":false'
input tap:esc; expect "the leader menu keeps the keyboard" leader_let_go
echo "panels: typing with the thumb still down, and one panel after the other"

tasks_now() { jq -c 'map([.title, .status])' "$TASKS_FILE"; }
# The other choice: Super counts while it is still held, except where there is only writing.
echo '{ "held": "super" }' > "$SHELL_KEYS"; sleep 0.5
for one in t:focus d:apps w:switch; do
  input down:super "tap:${one%:*}"; expect "${one#*:} did not open" menu_takes_keys "${one#*:}"
  input "tap:${one%:*}" up:super; expect "the same key with Super held did not close ${one#*:}" closed
done
input down:super tap:t; expect "no panel" menu_takes_keys focus
input tap:x; expect "a task nobody chose was not asked about" has '"armed":true'
sleep 0.6; input tap:x; expect "Super+X with Super held did nothing" vault "Send the revised proposal" '.status == "cancelled"'
input tap:z; sleep 0.3; vault "Send the revised proposal" '.status == "cancelled"' || fail "one hold did a second thing"
input up:super down:super
text_is "" || fail "it was typed as well"
input tap:z; expect "Super+Z with Super held did nothing" vault "Send the revised proposal" '.status != "cancelled"'
input tap:e; expect "Super+E with Super held did not edit" has '"text":"Tidy the lecture notes due'
input tap:t tap:d; expect "what is written after Super+E is not text" has ' td","count"'
input tap:esc up:super; expect "Esc did not go back" has '"text":"","count"'
input tap:super+q; expect "Super+Q did not close it" closed
input down:super tap:t; expect "no panel" menu_takes_keys focus
before="$(tasks_now)"; input tap:f tap:i tap:x up:super; sleep 0.4
[[ "$(tasks_now)" == "$before" ]] || fail "a word did more than one thing: $(tasks_now)"
input tap:super+q; expect "Super+Q did not close it" closed
# Into a task and out again without letting go, and a word that begins that way does nothing.
input down:super tap:t; expect "no panel" menu_takes_keys focus
input tap:j tap:l; expect "Super+L is not more" has '"selected":0,"label":"Edit"'; input tap:x tap:j; expect "it does not move there" has '"selected":1,"label":"Go to note"'
input tap:h; expect "Super+H is not the way back" has '"label":"Tidy the lecture notes"'; input tap:l up:super; expect "not twice" has '"selected":0,"label":"Edit"'
[[ "$(tasks_now)" == "$before" ]] || fail "a word did something to a task: $(tasks_now)"; input tap:super+q; expect "Super+Q did not close it" closed
input down:super tap:shift+t; expect "no question" menu_takes_keys park
input tap:q tap:t up:super; expect "a thought is not text" text_is qt
input tap:super+q; expect "Super+Q did not close it" closed
stay 3 "a window closed with Super held"
echo "{}" > "$SHELL_KEYS"; sleep 0.5
echo "panels: Super can count while it is still held"

# Always niri's.
panel t focus
: > "$COMMAND_LOG"
input tap:volumeup tap:super+alt+d
expect "the volume key did nothing" logged "wpctl set-volume"
expect "dictation did nothing" logged "hyprwhspr record toggle"
input tap:esc wait:20 tap:super+h
expect "Super+H just after Esc was lost" focused left
input tap:super+l; expect "Super+L" focused right
echo "panels: sound and dictation go on, and Super is niri's again after Esc"

# Esc with the thumb still on Super is Super+Escape: niri takes it and ends the inhibitor.
# For the shell that is Esc, and the next time Super is its own again.
for one in e:leader t:focus d:apps; do
  is_there() { if [[ "$one" == e:* ]]; then leader_has_keyboard; else menu_takes_keys "${one#*:}"; fi; }
  is_gone() { if [[ "$one" == e:* ]]; then ipc leader state | grep -qF '"open":false' && leader_let_go; else closed; fi; }
  for again in 1 2; do
    input down:super "tap:${one%:*}"; expect "${one#*:} did not open" is_there
    input tap:esc up:super; expect "Esc with Super held did not close ${one#*:}" is_gone
  done
  input down:super "tap:${one%:*}"; expect "${one#*:} did not open again" is_there
  input tap:q up:super
  stay 3 "after Esc with Super held, q in ${one#*:} closed a window"
  is_gone || { input tap:esc; expect "${one#*:} stayed" is_gone; }
done
echo "panels: Esc with the thumb still down is Esc, also in the leader menu"

# A shell that hangs must not keep the keyboard.
extra spare
panel t focus
kill -STOP "$SHELL_PID"
input tap:super+q; stay 4 "a window closed although the panel has the keyboard"
input tap:super+esc tap:super+q
expect "Super+Escape did not give the keys back while the shell hangs" count_is 3
kill -CONT "$SHELL_PID"
expect "the first Super+Q was for the panel, and it did not get it later" closed
panel t focus
input tap:super+q; expect "Super+Q after the way out was used" closed
stay 3 "Super+Escape lasts longer than the panel it was for"
echo "panels: Super+Escape is the way out of a shell that hangs"

no_qml_errors
echo "panels: PASS"
