#!/usr/bin/env bash
# niri-sticky — keep a floating window (PiP, webcam, notes) visible on every
# workspace.
#
# niri has no native pinned/sticky windows yet (niri issue #932): every
# workspace owns its own floating layout, so a floating window stays behind
# when you switch workspace. This tool emulates it with the niri IPC: it marks
# a floating window and moves that window to whichever workspace gains focus.
#
#   niri-sticky.sh toggle    # $MOD+Shift+P on the focused window
#   niri-sticky.sh on|off    # explicit, still acts on the focused window
#   niri-sticky.sh status    # marks + daemon state
#   niri-sticky.sh clear     # drop every mark
#   niri-sticky.sh daemon    # follow the focused workspace (niri autostart)
#
# `toggle` also floats a tiled window first, so the same key works on any
# window. A mark only follows while the window stays floating, and only across
# workspaces on the same monitor (niri keeps the floating position relative to
# the monitor). Fullscreen windows still cover it: niri draws fullscreen above
# the floating layer, and no IPC action can change that.
#
# State is per compositor instance ($XDG_RUNTIME_DIR/niri-sticky.ids) and is
# reset when NIRI_SOCKET changes, so window ids can never leak into a new niri
# session. The daemon is single-instance via a runtime flock.
set -uo pipefail

NIRI="${NIRI_STICKY_NIRI:-niri}"
RUNTIME="${XDG_RUNTIME_DIR:-/tmp}"
STATE_FILE="$RUNTIME/niri-sticky.ids"
INSTANCE_FILE="$RUNTIME/niri-sticky.instance"
LOCK_FILE="$RUNTIME/niri-sticky.lock"
DAEMON_LOCK="$RUNTIME/niri-sticky.daemon.lock"
DEBUG="${NIRI_STICKY_DEBUG:-0}"

command -v jq >/dev/null 2>&1 || {
  printf 'niri-sticky: jq is required\n' >&2
  exit 1
}

log() {
  [ "$DEBUG" = 1 ] || return 0
  printf 'niri-sticky: %s\n' "$*" >&2
}

die() {
  printf 'niri-sticky: %s\n' "$*" >&2
  exit 1
}

niri_json() {
  "$NIRI" msg --json "$@"
}

notify() {
  command -v notify-send >/dev/null 2>&1 || return 0
  notify-send --transient --hint=boolean:swaync-bypass-dnd:true -a niri-sticky -t 1500 \
    -h string:x-canonical-private-synchronous:niri-sticky "$1" "${2:-}" >/dev/null 2>&1 || true
}

# --- state -----------------------------------------------------------------

with_lock() {
  local fd rc
  exec {fd}>"$LOCK_FILE" || { printf 'niri-sticky: cannot open lock file %s\n' "$LOCK_FILE" >&2; return 1; }
  if ! flock -w 2 "$fd"; then
    exec {fd}>&-
    printf 'niri-sticky: state is locked by another process\n' >&2
    return 1
  fi
  "$@"
  rc=$?
  flock -u "$fd"
  exec {fd}>&-
  return "$rc"
}

# Clear marks from a previous niri instance (window ids are only unique while
# one compositor instance lives).
ensure_instance() {
  local token="${NIRI_SOCKET:-unknown}"
  if [ "$(cat "$INSTANCE_FILE" 2>/dev/null)" != "$token" ]; then
    : >"$STATE_FILE"
    printf '%s\n' "$token" >"$INSTANCE_FILE"
  fi
  [ -e "$STATE_FILE" ] || : >"$STATE_FILE"
}

state_ids() {
  grep -E '^[0-9]+$' "$STATE_FILE" 2>/dev/null || true
}

ids_json() {
  local ids
  ids=$(state_ids | paste -sd, -)
  printf '[%s]' "$ids"
}

focused_window() {
  niri_json focused-window 2>/dev/null || die "cannot talk to niri (is NIRI_SOCKET set?)"
}

window_title() {
  jq -r '.title // ""' <<<"$1"
}

# --- commands --------------------------------------------------------------

_toggle() {
  local win id floating title
  ensure_instance
  win=$(focused_window)
  id=$(jq -r '.id // empty' <<<"$win")
  [ -n "$id" ] || die "no focused window"
  title=$(window_title "$win")
  floating=$(jq -r '.is_floating' <<<"$win")

  if grep -qx "$id" "$STATE_FILE"; then
    grep -vx "$id" "$STATE_FILE" >"$STATE_FILE.tmp.$$" || true
    mv "$STATE_FILE.tmp.$$" "$STATE_FILE"
    printf 'off %s\n' "$id"
    notify "Sticky OFF" "$title"
    return 0
  fi

  if [ "$floating" != true ]; then
    "$NIRI" msg action toggle-window-floating >/dev/null 2>&1 || true
  fi
  printf '%s\n' "$id" >>"$STATE_FILE"
  printf 'on %s\n' "$id"
  notify "Sticky ON" "$title"
}

_on() {
  local win id floating title
  ensure_instance
  win=$(focused_window)
  id=$(jq -r '.id // empty' <<<"$win")
  [ -n "$id" ] || die "no focused window"
  title=$(window_title "$win")
  floating=$(jq -r '.is_floating' <<<"$win")

  if grep -qx "$id" "$STATE_FILE"; then
    printf 'already on %s\n' "$id"
    return 0
  fi
  if [ "$floating" != true ]; then
    "$NIRI" msg action toggle-window-floating >/dev/null 2>&1 || true
  fi
  printf '%s\n' "$id" >>"$STATE_FILE"
  printf 'on %s\n' "$id"
  notify "Sticky ON" "$title"
}

_off() {
  local win id title
  ensure_instance
  win=$(focused_window)
  id=$(jq -r '.id // empty' <<<"$win")
  [ -n "$id" ] || die "no focused window"
  title=$(window_title "$win")
  if ! grep -qx "$id" "$STATE_FILE"; then
    printf 'not sticky %s\n' "$id"
    return 0
  fi
  grep -vx "$id" "$STATE_FILE" >"$STATE_FILE.tmp.$$" || true
  mv "$STATE_FILE.tmp.$$" "$STATE_FILE"
  printf 'off %s\n' "$id"
  notify "Sticky OFF" "$title"
}

_clear() {
  ensure_instance
  : >"$STATE_FILE"
  printf 'cleared\n'
  notify "Sticky cleared" "all marks removed"
}

_prune() {
  local id="$1"
  [ -e "$STATE_FILE" ] || return 0
  grep -qx "$id" "$STATE_FILE" || return 0
  grep -vx "$id" "$STATE_FILE" >"$STATE_FILE.tmp.$$" || true
  mv "$STATE_FILE.tmp.$$" "$STATE_FILE"
  log "pruned closed window $id"
}

prune() {
  with_lock _prune "$1"
}

daemon_running() {
  local fd
  exec {fd}>"$DAEMON_LOCK" || return 1
  if flock -n "$fd"; then
    flock -u "$fd"
    exec {fd}>&-
    return 1
  fi
  exec {fd}>&-
  return 0
}

status() {
  local ids
  with_lock ensure_instance
  if daemon_running; then
    printf 'daemon: running\n'
  else
    printf 'daemon: not running\n'
  fi

  ids=$(ids_json)
  if [ "$ids" = "[]" ]; then
    printf 'sticky windows: none\n'
    return 0
  fi
  niri_json windows 2>/dev/null | jq -r --argjson ids "$ids" '
    (map({key:(.id|tostring), value:.}) | from_entries) as $w
    | $ids[]
    | if $w[tostring] then
        "sticky: \($w[tostring].id)  ws=\($w[tostring].workspace_id)  float=\($w[tostring].is_floating)  \($w[tostring].title)"
      else
        "sticky: \(.)  (stale id, window is gone)"
      end
  '
}

# Move every marked floating window that sits on another workspace of the same
# monitor to `target` (a workspace id).
follow() {
  local target="$1" ids ws win moves
  ids=$(ids_json)
  [ "$ids" != "[]" ] || return 0

  ws=$(niri_json workspaces 2>/dev/null) || return 1
  win=$(niri_json windows 2>/dev/null) || return 1

  moves=$(jq -nr \
    --argjson ws "$ws" \
    --argjson win "$win" \
    --argjson ids "$ids" \
    --argjson target "$target" '
      ($ws | map({key:(.id|tostring), value:.}) | from_entries) as $m
      | $m[$target|tostring] as $t
      | select($t != null)
      | $win[]
      | select(.id as $id | $ids | index($id))
      | select(.is_floating)
      | select(.workspace_id != $target)
      | select(($m[.workspace_id|tostring].output? // "") == $t.output)
      | "\(.id) \($t.idx)"
    ') || return 1

  [ -n "$moves" ] || return 0
  while read -r id idx; do
    [ -n "${id:-}" ] || continue
    if "$NIRI" msg action move-window-to-workspace --window-id "$id" --focus false "$idx" >/dev/null 2>&1; then
      log "follow: window $id -> workspace $idx"
    else
      log "follow: failed to move window $id -> workspace $idx"
    fi
  done <<<"$moves"
}

daemon() {
  local line kind focused_ws
  # fd 9 is the daemon lock. Close it for the event-stream client, otherwise the
  # `niri` client inherits the lock and keeps it after the daemon is gone.
  exec 9>"$DAEMON_LOCK" || die "cannot open $DAEMON_LOCK"
  if ! flock -n 9; then
    exec 9>&-
    printf 'niri-sticky: daemon already running\n' >&2
    return 0
  fi

  with_lock ensure_instance
  log "daemon started"

  # Catch up after a daemon restart mid-session.
  focused_ws=$(niri_json workspaces 2>/dev/null | jq -r 'map(select(.is_focused))[0].id // empty')
  [ -n "$focused_ws" ] && follow "$focused_ws"

  "$NIRI" msg --json event-stream 9>&- 2>/dev/null | while IFS= read -r line; do
    kind=$(jq -r 'keys[0]' <<<"$line" 2>/dev/null) || continue
    case "$kind" in
      WorkspaceActivated)
        [ "$(jq -r '.WorkspaceActivated.focused' <<<"$line")" = true ] || continue
        follow "$(jq -r '.WorkspaceActivated.id' <<<"$line")"
        ;;
      WindowClosed)
        prune "$(jq -r '.WindowClosed.id' <<<"$line")"
        ;;
    esac
  done

  log "event stream ended"
}

usage() {
  sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'
}

case "${1:-toggle}" in
  toggle) with_lock _toggle ;;
  on) with_lock _on ;;
  off) with_lock _off ;;
  clear) with_lock _clear ;;
  status) status ;;
  daemon) daemon ;;
  -h|--help|help) usage ;;
  *) die "unknown command '$1' (toggle|on|off|status|clear|daemon)" ;;
esac
