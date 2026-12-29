#!/usr/bin/env bash
# niri-focus-guard — toggle automatic focus for newly opened windows.
#
#   niri-focus-guard.sh toggle
#   niri-focus-guard.sh on|off|status
#
# ON writes a catch-all window-rule with `open-focused false` into the file
# included by niri/config.kdl. OFF leaves that file empty. The rule only
# affects windows opened while it is active: it does not freeze current focus,
# and explicit xdg-activation requests can still focus a window.
#
# The script validates the candidate rule and the full niri config before
# asking niri to reload. If validation or reload fails, the previous file is
# restored and the old config is reloaded.
set -euo pipefail

SELF="$(readlink -f -- "${BASH_SOURCE[0]}")"
CONFIG="${NIRI_FOCUS_GUARD_CONFIG:-${NIRI_CONFIG:-$(dirname -- "$SELF")/../niri/config.kdl}}"
if [ -e "$CONFIG" ]; then
  CONFIG="$(readlink -f -- "$CONFIG")"
fi
GUARD="${NIRI_FOCUS_GUARD_FILE:-$(dirname -- "$CONFIG")/focus-guard.kdl}"
NIRI="${NIRI_FOCUS_GUARD_NIRI:-niri}"
RUNTIME="${XDG_RUNTIME_DIR:-/tmp}"
LOCK="$RUNTIME/niri-focus-guard.lock"
TMP_DIR=""
BACKUP=""
HAD_GUARD=0

die() {
  printf 'niri-focus-guard: %s\n' "$*" >&2
  exit 1
}

notify() {
  command -v notify-send >/dev/null 2>&1 || return 0
  notify-send --transient --hint=boolean:swaync-bypass-dnd:true -a niri-focus-guard -t 1500 \
    -h string:x-canonical-private-synchronous:niri-focus-guard "$1" "${2:-}" >/dev/null 2>&1 || true
}

cleanup() {
  [ -z "$TMP_DIR" ] || rm -rf -- "$TMP_DIR"
  [ -z "$BACKUP" ] || rm -f -- "$BACKUP"
}
trap cleanup EXIT

usage() {
  cat <<'EOF'
Usage: niri-focus-guard.sh [toggle|on|off|status]

  toggle   Flip automatic new-window focus (default)
  on       Prevent new windows from taking focus automatically
  off      Restore normal new-window focus
  status   Print "on" or "off"

Only open-focused is changed. Existing windows and explicit xdg-activation
requests are not affected.
EOF
}

is_on() {
  [ -f "$GUARD" ] && grep -Eq '^[[:space:]]*open-focused[[:space:]]+false([[:space:]]|$)' "$GUARD"
}

ensure_include() {
  [ -f "$CONFIG" ] || die "config not found: $CONFIG"
  grep -Eq '^[[:space:]]*include[[:space:]].*focus-guard\.kdl' "$CONFIG" \
    || die "config does not include focus-guard.kdl: $CONFIG"
}

validate_file() {
  local file=$1 out
  if ! out=$("$NIRI" validate -c "$file" 2>&1); then
    printf '%s\n' "$out" >&2
    return 1
  fi
}

validate_config() {
  validate_file "$CONFIG"
}

reload_config() {
  local out
  if ! out=$("$NIRI" msg action load-config-file --path "$CONFIG" 2>&1); then
    printf '%s\n' "$out" >&2
    return 1
  fi
}

prepare_guard() {
  local want=$1 candidate="$TMP_DIR/candidate.kdl"
  if [ "$want" = on ]; then
    cat >"$candidate" <<'EOF'
// Managed by niri-focus-guard.sh. Empty file = guard off.
window-rule {
    open-focused false
}
EOF
  else
    : >"$candidate"
  fi
  chmod 0644 "$candidate"
  validate_file "$candidate" || die "generated focus-guard rule is invalid; nothing changed"

  if [ -e "$GUARD" ]; then
    [ -f "$GUARD" ] || die "guard path is not a regular file: $GUARD"
    cp -a -- "$GUARD" "$BACKUP" || die "cannot back up $GUARD"
    HAD_GUARD=1
  else
    HAD_GUARD=0
  fi
  mv -f -- "$candidate" "$GUARD" || die "cannot replace $GUARD"
}

restore_guard() {
  if [ "$HAD_GUARD" = 1 ]; then
    mv -f -- "$BACKUP" "$GUARD" || die "cannot restore $GUARD"
    BACKUP=""
  else
    rm -f -- "$GUARD" || die "cannot remove $GUARD"
  fi
}

set_state() {
  local want=$1

  if [ "$want" = on ] && is_on; then
    printf 'on\n'
    return 0
  fi
  if [ "$want" = off ] && ! is_on && [ ! -s "$GUARD" ]; then
    printf 'off\n'
    return 0
  fi

  ensure_include
  validate_config || die "current niri config is invalid; nothing changed"

  TMP_DIR="$(mktemp -d "$(dirname -- "$GUARD")/.niri-focus-guard.XXXXXX")" \
    || die "cannot create a temporary directory next to $GUARD"
  BACKUP="$TMP_DIR/previous.kdl"
  prepare_guard "$want"

  if ! validate_config; then
    restore_guard
    reload_config >/dev/null 2>&1 || true
    die "niri rejected the updated config; focus guard restored"
  fi

  if ! reload_config; then
    restore_guard
    if ! reload_config; then
      printf 'niri-focus-guard: warning: restored the guard file but niri reload also failed\n' >&2
    fi
    die "niri could not reload config; focus guard restored"
  fi

  rm -rf -- "$TMP_DIR"
  TMP_DIR=""
  printf '%s\n' "$want"
  if [ "$want" = on ]; then
    notify "Focus Guard ON" "New windows stay in the background"
  else
    notify "Focus Guard OFF" "New windows focus normally"
  fi
}

with_lock() {
  local fd rc
  command -v flock >/dev/null 2>&1 || die "flock is required"
  exec {fd}>"$LOCK" || die "cannot open lock file: $LOCK"
  if ! flock -w 2 "$fd"; then
    exec {fd}>&-
    die "state is locked by another process"
  fi
  if "$@"; then
    rc=0
  else
    rc=$?
  fi
  flock -u "$fd"
  exec {fd}>&-
  return "$rc"
}

_toggle() {
  if is_on; then
    set_state off
  else
    set_state on
  fi
}

_on() { set_state on; }
_off() { set_state off; }

cmd="${1:-toggle}"
case "$cmd" in
  toggle) with_lock _toggle ;;
  on) with_lock _on ;;
  off) with_lock _off ;;
  status)
    if is_on; then printf 'on\n'; else printf 'off\n'; fi
    ;;
  -h|--help|help) usage ;;
  *) usage >&2; exit 2 ;;
 esac
