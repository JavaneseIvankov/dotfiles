# Sourced by the nested-niri tests. Needs REPO_ROOT and NIRI_BIN; gives them a
# private TMP that is removed on exit, and start_niri. The caller sets SHELL_PID.

TMP="$(mktemp -d /tmp/qs-smoke-XXXXXX)"
chmod 700 "$TMP"
SHELL_PID=""
NIRI_PIDS=()
# Menus can reboot or power off this machine, so tests only ever record commands.
export COMMAND_LOG="$TMP/commands.log"
export SHELL_COMMAND_RUNNER="$REPO_ROOT/tests/lib/record-command.sh"
: > "$COMMAND_LOG"
export SHELL_AI_SESSIONS="$REPO_ROOT/tests/lib/fake-sessions.sh" SESSIONS_FILE="$TMP/sessions"
echo "[]" > "$SESSIONS_FILE"

# Drawing happens on the CPU here, and the tests run side by side.
export LP_NUM_THREADS=2
export SHELL_KEYS="$TMP/keys.json" # and not those of this machine
export SHELL_ACTIVITY="$REPO_ROOT/tests/lib/fake-activity.sh" ACTIVITY_FILE="$TMP/activity"
export SHELL_DICTATION="$REPO_ROOT/tests/lib/fake-dictation.sh" DICTATION_FILE="$TMP/dictation"
echo idle > "$DICTATION_FILE"
# This machine gets hot from the tests, and then the bar has one more button.
export SHELL_THERMAL="$TMP/temperature"
echo 45000 > "$SHELL_THERMAL"
# Nothing here may reach the real bar, screen, sound, players, tray or battery:
# stand-ins for the programs, a private session bus and no system bus.
export XDG_STATE_HOME="$TMP/state"
mkdir -p "$TMP/bin" "$TMP/running"
for name in waybar swaync swaync-client wl-copy pkill pgrep brightnessctl wpctl playerctl pavucontrol notify-send systemctl nm-connection-editor; do
  ln -s "$REPO_ROOT/tests/lib/stand-in.sh" "$TMP/bin/$name"
done
export PATH="$TMP/bin:$PATH" RUNNING="$TMP/running"
{ read -r DBUS_SESSION_BUS_ADDRESS; read -r BUS_PID; } < <(dbus-daemon --config-file="$REPO_ROOT/tests/lib/bus.conf" --fork --print-address=1 --print-pid=1)
export DBUS_SESSION_BUS_ADDRESS DBUS_SYSTEM_BUS_ADDRESS=unix:path=/nonexistent
use_bar() { mkdir -p "$XDG_STATE_HOME/dotfiles-shell"; echo "$1" > "$XDG_STATE_HOME/dotfiles-shell/bar"; }

cleanup() {
  set +e
  [[ -n "$SHELL_PID" ]] && kill "$SHELL_PID" 2>/dev/null
  local i
  for ((i = ${#NIRI_PIDS[@]} - 1; i >= 0; i--)); do kill "${NIRI_PIDS[i]}" 2>/dev/null; done
  [[ -n "${SCREEN_PID:-}" ]] && kill "$SCREEN_PID" 2>/dev/null
  [[ -n "${BUS_PID:-}" ]] && kill "$BUS_PID" 2>/dev/null
  wait 2>/dev/null
  rm -rf "$TMP"
}
trap cleanup EXIT

# start_niri <name> <config>: start a niri and point the environment at it. The first
# one draws on a screen that only exists in memory (Xvfb), a second one inside the
# first. A window on the real desktop would be in the way, and gets slowed down by the
# real niri whenever it is out of view. Each has its own XDG_RUNTIME_DIR, so sockets
# cannot collide; the parent's socket is linked in there because niri needs it.
start_niri() {
  local runtime="$TMP/$1" config="$2"
  mkdir -m 700 "$runtime"
  if [[ -z "${SCREEN_PID:-}" ]]; then
    Xvfb -displayfd 3 -screen 0 1280x800x24 -nolisten tcp 3> "$TMP/screen" > "$TMP/screen.log" 2>&1 &
    SCREEN_PID=$!
    for _ in $(seq 1 100); do [[ -s "$TMP/screen" ]] && break; sleep 0.05; done
    [[ -s "$TMP/screen" ]] || { echo "FAIL: no virtual screen (is Xvfb installed?)" >&2; cat "$TMP/screen.log" >&2; exit 1; }
    env -u WAYLAND_DISPLAY DISPLAY=":$(cat "$TMP/screen")" XDG_RUNTIME_DIR="$runtime" "$NIRI_BIN" -c "$config" > "$TMP/$1.log" 2>&1 &
    unset DISPLAY
  else
    ln -s "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" "$runtime/parent"
    XDG_RUNTIME_DIR="$runtime" WAYLAND_DISPLAY=parent "$NIRI_BIN" -c "$config" > "$TMP/$1.log" 2>&1 &
  fi
  NIRI_PIDS+=("$!")

  NIRI_SOCKET=""
  for _ in $(seq 1 100); do
    NIRI_SOCKET="$(ls "$runtime"/niri.wayland-*.sock 2>/dev/null | head -1 || true)"
    [[ -n "$NIRI_SOCKET" ]] && break
    sleep 0.1
  done
  if [[ -z "$NIRI_SOCKET" ]]; then
    echo "FAIL: nested niri ($1) did not start" >&2
    tail -20 "$TMP/$1.log" >&2 || true
    exit 1
  fi
  # Niri names its IPC socket niri.<wayland-display>.<pid>.sock
  WAYLAND_DISPLAY="$(basename "$NIRI_SOCKET" | sed -E 's/^niri\.(wayland-[0-9]+)\..*$/\1/')"
  export NIRI_SOCKET WAYLAND_DISPLAY XDG_RUNTIME_DIR="$runtime" QT_QPA_PLATFORM=wayland
}

# Input goes into an outer niri, so the one under test gets it like real input.
start_nested_pair() {
  start_niri outer "$REPO_ROOT/tests/fixtures/outer.kdl"
  OUTER_RUNTIME="$XDG_RUNTIME_DIR" OUTER_DISPLAY="$WAYLAND_DISPLAY"
  start_niri niri "$1"
  export SCREEN_SIZE="$("$NIRI_BIN" msg -j outputs | python3 -c 'import json,sys; o=list(json.load(sys.stdin).values())[0]["logical"]; print("%dx%d" % (o["width"], o["height"]))')"
}

# The wrappers in scripts/ then talk to this checkout instead of the daily version.
use_checkout_as_daily() {
  export SHELL_KEY="$REPO_ROOT/scripts/shell-key"
  export SHELL_RELEASE_DIR="$TMP/release"
  SHELL_PATH="$SHELL_RELEASE_DIR/current"
  mkdir "$SHELL_RELEASE_DIR"
  export SHELL_PATH QS_BIN
  ln -s "$REPO_ROOT/quickshell" "$SHELL_PATH"
}

start_shell() {
  "$QS_BIN" -p "$SHELL_PATH" >> "$TMP/qs.log" 2>&1 &
  SHELL_PID=$!
  until_ok "shell did not start" ipc shell ping >/dev/null
  python3 -I "$REPO_ROOT/tests/lib/settled.py" "$XDG_RUNTIME_DIR/dotfiles-menus.sock" || fail "the shell stays busy after its start"
}

input() { INNER_XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR" INNER_WAYLAND_DISPLAY="$WAYLAND_DISPLAY" XDG_RUNTIME_DIR="$OUTER_RUNTIME" WAYLAND_DISPLAY="$OUTER_DISPLAY" "$REPO_ROOT/tests/lib/input.py" "$@"; }
fail() { echo "FAIL: $*" >&2; tail -n 20 "$TMP/qs.log" >&2; exit 1; }
ipc() { timeout 5 "$QS_BIN" ipc -p "$SHELL_PATH" call "$@" 2>/dev/null; }
# Typing right after a panel appears would be faster than any hand.
sidebar_has_keyboard() { ipc sidebar state | grep -qF '"keyboard":true'; }
calendar_has_keyboard() { ipc menus state | grep -qF '"name":"calendar","keyboard":true'; }
leader_has_keyboard() { ipc leader state | grep -qF '"keyboard":true'; }
# While the leader menu is open no shortcut works, and for a moment after Esc neither.
leader_let_go() { ! "$NIRI_BIN" msg -j layers | jq -e 'any(.[]; (.namespace | startswith("shell-leader")) and .keyboard_interactivity != "None")' > /dev/null; }
last_command() { [[ "$(tail -n 1 "$COMMAND_LOG")" == "$1" ]]; }
focused() { "$NIRI_BIN" msg -j focused-window | grep -qF "\"app_id\":\"$1\""; }
# shot <name>: a picture to look at, only when SHOTS is a folder.
shot() { [[ -z "${SHOTS:-}" ]] || { sleep 0.4; grim "$SHOTS/$1.png"; }; }
# Nothing went wrong in the log of the shell.
no_qml_errors() {
  if grep -nE "(^|[[:space:]])(ERROR|FATAL):|ReferenceError|TypeError|Unable to assign|Binding loop" "$TMP/qs.log"; then fail "QML errors in the log"; fi
}
# menu_takes_keys [name]: it is open and what is typed goes there. When a window closes and
# opens again at once Qt can miss that it is active. The keys come all the same, so a second
# later being open is enough.
menu_takes_keys() {
  local wanted='"open":true,"name":"'"${1:+$1\"}" state
  state="$(ipc menus state)"
  [[ "$state" == *"$wanted"* ]] || return
  [[ "$state" == *'"keyboard":true'* ]] || { sleep 1; [[ "$(ipc menus state)" == *"$wanted"* ]]; }
}
# The whole answer first: grep -q hangs up at the first match, and with pipefail that
# makes "it is there" look like "it is not".
# Some windows are always there, as one clear pixel (quickshell/modules/WarmWindow.qml).
# Then it is the keyboard that tells, or for the leader menu and the sidebar, which can
# leave that to another window, the colour of the panel.
layer() {
  local all name="Namespace: \"$1\""
  if [[ "$1" == shell-leader ]]; then shows $((${SCREEN_SIZE%x*} / 2 + 150)) 50 100f0f; return; fi
  if [[ "$1" == shell-sidebar ]]; then shows $((${SCREEN_SIZE%x*} - 4)) $((${SCREEN_SIZE#*x} - 4)) 100f0f; return; fi
  all="$("$NIRI_BIN" msg layers)" || fail "niri does not answer"
  [[ "$1" != shell-picker ]] || name+=$'\n      Keyboard interactivity: exclusive'
  [[ "$all" == *"$name"* ]]
}
no_layer() { ! layer "$1"; }
# shows <x> <y> <rrggbb>: the colour on screen, for clicking only what is drawn.
shows() { [[ "$(grim -g "$1,$2 1x1" -t ppm - | tail -c 3 | od -An -tx1 | tr -d ' ')" == "$3" ]]; }
# Wait for a condition instead of guessing how long it takes.
until_ok() { local what="$1"; shift; for _ in $(seq 1 100); do "$@" && return; sleep 0.05; done; fail "$what (leader: $(ipc leader state | cut -c1-60), sidebar: $(ipc sidebar state), typed: $(tr "\n" "/" < "$TMP/typed" 2>/dev/null))"; }
export -f ipc sidebar_has_keyboard leader_has_keyboard
