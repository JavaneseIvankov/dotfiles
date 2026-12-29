#!/usr/bin/env bash
# Types into the shell's password window inside a nested niri. The shell's side is the
# real thing; polkit is a stand-in on a private bus, and a sandbox puts another
# stand-in where the program that checks passwords is. The real one counts wrong answers.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export REPO_ROOT QS_BIN="${QS_BIN:-qs}"
NIRI_BIN="${NIRI_BIN:-niri}"
source "$REPO_ROOT/tests/lib/nested.sh"
HELPER=/usr/lib/polkit-1/polkit-agent-helper-1
command -v bwrap >/dev/null || { echo "FAIL: bwrap (bubblewrap) is not installed" >&2; exit 1; }
[[ -e "$HELPER" ]] || { echo "FAIL: $HELPER is not where it is expected" >&2; exit 1; }

export DBUS_SYSTEM_BUS_ADDRESS="$DBUS_SESSION_BUS_ADDRESS"
use_checkout_as_daily
mkdir -p "$XDG_STATE_HOME/dotfiles-shell"; echo quickshell > "$XDG_STATE_HOME/dotfiles-shell/menus"
start_nested_pair "$REPO_ROOT/tests/fixtures/menus.kdl"
"$REPO_ROOT/tests/lib/fake-polkit.py" > "$TMP/polkit.log" 2>&1 &
NIRI_PIDS+=("$!")

# As start_shell, in the sandbox. It ends with the test, and the shell with it.
bwrap --die-with-parent --dev-bind / / --bind "$REPO_ROOT/tests/lib/fake-polkit-helper.sh" "$HELPER" \
  "$QS_BIN" -p "$SHELL_PATH" >> "$TMP/qs.log" 2>&1 &
SHELL_PID=$!
until_ok "shell did not start" ipc shell ping >/dev/null

polkit() { "$REPO_ROOT/scripts/polkit.sh" "$@"; }
state_has() { ipc password state | grep -qF -- "$1"; }
logged() { grep -qxF -- "$1" "$COMMAND_LOG"; }
ask() { dbus-send --session --type=method_call --dest=org.freedesktop.PolicyKit1 /org/freedesktop/PolicyKit1/Authority "test.Polkit.$1" ${2:+"string:$2"}; }
closed() { state_has '"open":false' && no_layer shell-password; }
opened() { state_has '"open":true,"keyboard":true,"waiting":true' && layer shell-password; }
want() { ask Ask "$1"; until_ok "no password window ($(ipc password state))" opened; }
type() { local keys=() i; for ((i = 0; i < ${#1}; i++)); do case "${1:i:1}" in ' ') keys+=(tap:space) ;; *) keys+=("tap:${1:i:1}") ;; esac; done; input "${keys[@]}"; }

state_has '"chosen":false,"registered":false' || fail "in use before it was chosen"
logged "polkit registered" && fail "registered before it was chosen"
polkit use quickshell > /dev/null || fail "could not be chosen"
logged "polkit registered" || fail "not registered"
echo "password: only used once it is chosen"

want "Authentication is required to change made-up things on this computer"
grim "$TMP/open.png"; shot open
type "wrong"; shot typed; input tap:enter
until_ok "it does not say that it is checking" state_has '"waiting":false'; shot checking
until_ok "a wrong password was not refused" state_has '"waiting":true,"failed":true'; shot wrong
logged "request 1 answered" && fail "a wrong password was enough"
[[ "$(grep '^helper' "$COMMAND_LOG" | tail -n 1)" == "helper $USER cookie-1" ]] || fail "asked for the password of someone else"
type "right horse"; input tap:enter
until_ok "the right password did not close it" closed
until_ok "polkit got no answer" logged "request 1 answered"
echo "password: a wrong one can be corrected, the right one is passed on"

want "Another one"
type "right"; input tap:esc
until_ok "Escape did not close it" closed
until_ok "Escape did not refuse" logged "request 2 refused"
want "Not this one either"
type "right"; input tap:super+t tap:super+q
until_ok "Super+Q did not close it" closed
until_ok "Super+Q did not refuse" logged "request 3 refused"
want "Taken back"
ask Withdraw
until_ok "it stayed when the program gave up" closed
echo "password: Escape refuses, and it leaves when the program gives up"

# The centre belongs to one tool, and to this one first.
input tap:super+d
until_ok "no launcher" layer shell-picker
want "While the launcher is open"
until_ok "the launcher stayed" no_layer shell-picker
input tap:esc
until_ok "Escape did not close it" closed

# Two programs at once: neither may be left without an answer.
want "First of two"
ask Ask "Second of two"; until_ok "the second did not come" grep -qxF "helper $USER cookie-7" "$COMMAND_LOG"
until_ok "no window for the second" opened
input tap:enter; type "right horse"; input tap:enter
until_ok "the second of two got no answer" logged "request 7 answered"
until_ok "the first of two did not come back" opened
input tap:enter; type "right horse"; input tap:enter
until_ok "one of two stayed" closed
until_ok "the first of two got no answer" logged "request 6 answered"
want "After that"; type "right horse"; input tap:enter
until_ok "the next request got no answer" logged "request 8 answered"
until_ok "it stayed" closed
echo "password: two requests are both answered"

# A second one comes while the first password is checked. Quickshell then loses the second:
# it has to be refused, and must not leave a window that nothing can close.
want "Being checked"
type "right horse"; input tap:enter
ask Ask "Meanwhile"
until_ok "the one being checked got no answer" logged "request 9 answered"
until_ok "the program that came meanwhile waits for ever" logged "request 10 refused"
until_ok "a window stayed" closed
want "Later"; type "right horse"; input tap:enter
until_ok "a later request got no answer" logged "request 11 answered"
until_ok "a dead window stayed" closed
echo "password: one that comes during the check is refused, not forgotten"

# Nothing may cover it: what is typed there would be sent as the password.
want "Not to be covered"
input tap:super+d; sleep 0.4
no_layer shell-picker || fail "the launcher covers it"
input tap:super+e; sleep 0.4
ipc leader state | grep -qF '"open":false' || fail "the leader menu covers it"
until_ok "it lost the keyboard" opened
# A second request in the middle of a word gets none of it.
type "right"; ask Ask "Taking over"; until_ok "the second did not come" grep -qxF "helper $USER cookie-13" "$COMMAND_LOG"; sleep 0.3
type " horse"; type "right horse"; input tap:enter; sleep 0.8
logged "request 13 answered" && fail "typing approved a request nobody has read"
input tap:esc; until_ok "Escape did not refuse the second" logged "request 13 refused"
until_ok "the first did not come back" opened
input tap:esc; until_ok "Escape did not refuse the first" logged "request 12 refused"
until_ok "it stayed" closed
echo "password: nothing covers it, and typing does not reach a request that was not read"

grep -rqF -e "right horse" -e "wrong" "$TMP/qs.log" "$COMMAND_LOG" && fail "a password is in a log"
polkit use other > /dev/null
until_ok "it did not give up its place" logged "polkit unregistered"
state_has '"registered":false' || fail "still registered"

ask Occupy; until_ok "nobody took the place" logged "polkit occupied"
polkit use quickshell > /dev/null 2>&1 && fail "it says it is used while another one is"
[[ "$(cat "$XDG_STATE_HOME/dotfiles-shell/polkit")" == other ]] || fail "the choice stayed on a window that cannot appear"
[[ "$(tail -n 1 "$COMMAND_LOG")" == "systemctl --user enable --now polkit-mate-agent.service" ]] || fail "the other one did not come back"
echo "password: gives way to another one"
no_qml_errors
echo "password: PASS"
