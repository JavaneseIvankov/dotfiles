#!/usr/bin/env bash
# The battery runs out: said at 15% and at 5%, once each, also without a bar.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export REPO_ROOT QS_BIN="${QS_BIN:-qs}"
NIRI_BIN="${NIRI_BIN:-niri}"
source "$REPO_ROOT/tests/lib/nested.sh"

export DBUS_SYSTEM_BUS_ADDRESS="$DBUS_SESSION_BUS_ADDRESS"
"$REPO_ROOT/tests/lib/fake-upower.py" > "$TMP/upower.log" 2>&1 &
NIRI_PIDS+=("$!")
SHELL_PATH="$REPO_ROOT/quickshell"
start_niri niri "$REPO_ROOT/tests/fixtures/minimal.kdl"
use_bar waybar

power() { dbus-send --session --print-reply --type=method_call --dest=org.freedesktop.UPower /org/freedesktop/UPower "test.UPower.$1" "$2" > /dev/null; }
warned() { [[ "$(grep -c '^notify-send .*--app-name=Battery' "$COMMAND_LOG")" == "$1" ]]; }
says() { grep -qxF -- "notify-send --urgency=critical --app-name=Battery $1" "$COMMAND_LOG"; }

until_ok "the stand-in for UPower did not start" power Drain double:60
start_shell
power Drain double:16; sleep 0.5; warned 0 || fail "it warns too early"
power Drain double:15; until_ok "nothing is said at 15%" says "Battery 15% 25m left. Plug in the charger"
power Drain double:14; power Drain double:16; power Drain double:13; sleep 0.5; warned 1 || fail "it repeats itself"
power Drain double:4; until_ok "nothing is said below 5%" says "Battery 4% 25m left. Plug in the charger"
power Drain double:3; sleep 0.3; warned 2 || fail "it repeats itself"
power Plug boolean:true; sleep 0.3; power Plug boolean:false; sleep 0.3; warned 2 || fail "a loose charger makes it repeat itself"
# Charged while the laptop slept: nobody saw the charger.
power Drain double:90; sleep 0.3; power Drain double:5; until_ok "after charging it is not said again" says "Battery 5% 25m left. Plug in the charger"
warned 3 || fail "more than one at once"

no_qml_errors
echo "battery: PASS"
