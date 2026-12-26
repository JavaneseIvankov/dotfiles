#!/usr/bin/env bash
# What Super does while the sidebar has the keyboard, and while it is only pinned beside the
# window that has it, inside a nested niri.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export REPO_ROOT QS_BIN="${QS_BIN:-qs}"
NIRI_BIN="${NIRI_BIN:-niri}"
source "$REPO_ROOT/tests/lib/nested.sh"
source "$REPO_ROOT/tests/lib/panels.sh"

# The sidebar, not pinned.
panel t focus
input tap:super+a
expect "Super+A did not go from the panel to the sidebar" sidebar_has_keyboard
expect "the panel stayed open" closed
input tap:super+q; expect "Super+Q did not close the sidebar" no_side
stay 3 "Super+Q in the sidebar closed a window"
focused right || fail "the keyboard did not go back"
input tap:super+a until:sidebar_has_keyboard tap:super+h
expect "Super+H did not go to the left" focused left
expect "the sidebar stayed" no_side
input tap:super+l; expect "Super+L" focused right
input tap:super+a until:sidebar_has_keyboard tap:super+tab
expect "Super+Tab did not go to the window before" focused left
input tap:super+l; expect "Super+L" focused right
input tap:super+a until:sidebar_has_keyboard tap:super+s
expect "Super+S did not open the drop-down terminal" logged "kitten quick-access-terminal"
expect "the sidebar stayed below the terminal" no_side
input tap:super+a until:sidebar_has_keyboard tap:super+t
expect "Super+T did not open the panel from the sidebar" menu_takes_keys focus
expect "the sidebar stayed below the panel" no_side
input tap:esc; expect "Esc" closed
# The same key again while the keyboard is only just on its way to the sidebar.
for wait in 40 55 70 55 70 85 55 70; do
  input tap:super+a "wait:$wait" tap:super+a
  expect "Super+A again after $wait ms was lost" no_side
done
echo "pinned: the sidebar closes, and lets go when you go elsewhere"

# Pinned.
extra spare
input tap:super+a until:sidebar_has_keyboard tap:p
expect "the window made no room" narrow spare
input tap:super+h
expect "Super+H did not go to the left" focused right
expect "Super+H did not give up the keyboard" side '"focused":false,"pinned":true'
input tap:super+l; expect "Super+L beside the pinned sidebar" focused spare
input tap:super+q
expect "Super+Q in the window beside it did not close that window" count_is 3
side '"open":true' || fail "and it closed the sidebar"
input tap:super+t; expect "no panel" menu_takes_keys focus
input tap:super+a
expect "Super+A did not give the pinned sidebar the keyboard" sidebar_has_keyboard
expect "the panel stayed open" closed
shot pinned
input tap:super+esc
expect "Esc with Super held did not give the keyboard back" side '"focused":false,"pinned":true'
input tap:super+a until:sidebar_has_keyboard tap:super+f
sleep 0.2; sidebar_has_keyboard || fail "Super was not the sidebar's again"
input tap:super+t; expect "Super+T from the pinned sidebar" menu_takes_keys focus
side '"open":true,"tab":"waiting","focused":false,"pinned":true' || fail "the pinned sidebar did not stay"
input tap:esc; expect "Esc" closed
expect "after the panel the keyboard is not in the window" focused right
side '"focused":false,"pinned":true' || fail "the keyboard went back to the sidebar"
input tap:super+a until:sidebar_has_keyboard tap:super+q
expect "Super+Q did not close the pinned sidebar" no_side
expect "the window did not get its width back" wide right
stay 3 "Super+Q in the pinned sidebar closed a window"
input tap:super+q
expect "the second Super+Q is for the window" count_is 2
echo "pinned: a pinned sidebar only has the keys while it has the keyboard"

no_qml_errors
echo "pinned: PASS"
