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

cleanup() {
  set +e
  [[ -n "$SHELL_PID" ]] && kill "$SHELL_PID" 2>/dev/null
  local i
  for ((i = ${#NIRI_PIDS[@]} - 1; i >= 0; i--)); do kill "${NIRI_PIDS[i]}" 2>/dev/null; done
  wait 2>/dev/null
  rm -rf "$TMP"
}
trap cleanup EXIT

# start_niri <name> <config>: open a niri as a window in the current compositor
# and point the environment at it. It gets its own XDG_RUNTIME_DIR, so its socket
# cannot collide with the live session's; the parent's socket is linked in there
# because niri needs it to open its window.
start_niri() {
  local runtime="$TMP/$1" config="$2"
  local parent="${XDG_RUNTIME_DIR:?XDG_RUNTIME_DIR must be set}/${WAYLAND_DISPLAY:?WAYLAND_DISPLAY must be set}"
  mkdir -m 700 "$runtime"
  ln -s "$parent" "$runtime/parent"
  XDG_RUNTIME_DIR="$runtime" WAYLAND_DISPLAY=parent "$NIRI_BIN" -c "$config" > "$TMP/$1.log" 2>&1 &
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
