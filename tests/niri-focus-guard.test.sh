#!/usr/bin/env bash
# Regression tests for scripts/niri-focus-guard.sh.
# Uses a fake niri binary so the live compositor is never touched.
set -u

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
script="$script_dir/scripts/niri-focus-guard.sh"
tmp="$(mktemp -d /tmp/niri-focus-guard-test.XXXXXX)"
trap 'rm -rf -- "$tmp"' EXIT

pass=0
fail=0

ok() {
  pass=$((pass + 1))
  printf 'ok - %s\n' "$1"
}

bad() {
  fail=$((fail + 1))
  printf 'not ok - %s\n' "$1" >&2
}

check() {
  local desc=$1
  shift
  if "$@"; then ok "$desc"; else bad "$desc"; fi
}

if [ ! -x "$script" ]; then
  printf 'not ok - missing executable: %s\n' "$script" >&2
  exit 1
fi

mkdir -p "$tmp/bin" "$tmp/niri" "$tmp/run"
config="$tmp/niri/config.kdl"
guard="$tmp/niri/focus-guard.kdl"
fake_niri="$tmp/bin/niri"
log="$tmp/niri.log"

cat >"$config" <<'EOF'
include optional=true "focus-guard.kdl"
window-rule {
    match app-id="^test-window$"
    open-focused true
}
EOF
: >"$guard"

cat >"$fake_niri" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >>"${FAKE_NIRI_LOG:?}"
if [ "${1:-}" = validate ]; then
  if [ "${FAKE_FAIL_CONFIG_WHEN_GUARD_ON:-0}" = 1 ] \
    && [ "${3:-}" = "${FAKE_CONFIG_PATH:-}" ] \
    && [ -f "${FAKE_GUARD_PATH:-}" ] \
    && grep -q 'open-focused false' "${FAKE_GUARD_PATH}"; then
    printf 'fake niri: rejected config with guard on\n' >&2
    exit 1
  fi
  exit 0
fi
if [ "${1:-}" = msg ]; then
  exit "${FAKE_RELOAD_RC:-0}"
fi
exit 0
EOF
chmod +x "$fake_niri"

cat >"$tmp/bin/notify-send" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
chmod +x "$tmp/bin/notify-send"

run_guard() {
  env \
    NIRI_FOCUS_GUARD_CONFIG="$config" \
    NIRI_FOCUS_GUARD_FILE="$guard" \
    NIRI_FOCUS_GUARD_NIRI="$fake_niri" \
    XDG_RUNTIME_DIR="$tmp/run" \
    PATH="$tmp/bin:$PATH" \
    FAKE_NIRI_LOG="$log" \
    FAKE_CONFIG_PATH="$config" \
    FAKE_GUARD_PATH="$guard" \
    FAKE_RELOAD_RC="${FAKE_RELOAD_RC:-0}" \
    FAKE_FAIL_CONFIG_WHEN_GUARD_ON="${FAKE_FAIL_CONFIG_WHEN_GUARD_ON:-0}" \
    "$script" "$@"
}

reset_log() { : >"$log"; }

out="$(run_guard status 2>"$tmp/err")"
status_rc=$?
check 'status is off with an empty guard file' test "$out" = off
check 'status succeeds' test "$status_rc" = 0

reset_log
out="$(run_guard toggle 2>"$tmp/err")"
check 'toggle turns the guard on' test "$out" = on
check 'guard contains a catch-all window rule' grep -q 'window-rule' "$guard"
check 'guard disables automatic opening focus' grep -q 'open-focused false' "$guard"
check 'toggle validates the candidate rule' grep -q '^validate -c .*candidate\.kdl$' "$log"
check 'toggle validates the full config' grep -q "^validate -c $config$" "$log"
check 'toggle reloads the config through IPC' grep -q "^msg action load-config-file --path $config$" "$log"

out="$(run_guard toggle 2>"$tmp/err")"
check 'second toggle turns the guard off' test "$out" = off
check 'off leaves an empty guard file' test ! -s "$guard"

reset_log
out="$(run_guard on 2>"$tmp/err")"
check 'on is explicit' test "$out" = on
before="$(wc -l <"$log")"
out="$(run_guard on 2>"$tmp/err")"
after="$(wc -l <"$log")"
check 'on is idempotent' test "$out" = on
check 'idempotent on does not reload' test "$before" = "$after"

reset_log
out="$(run_guard off 2>"$tmp/err")"
check 'off is explicit' test "$out" = off
before="$(wc -l <"$log")"
out="$(run_guard off 2>"$tmp/err")"
after="$(wc -l <"$log")"
check 'off is idempotent' test "$out" = off
check 'idempotent off does not reload' test "$before" = "$after"

# A config without the include must fail without changing anything.
mkdir -p "$tmp/noinclude"
config="$tmp/noinclude/config.kdl"
guard="$tmp/noinclude/focus-guard.kdl"
cat >"$config" <<'EOF'
window-rule { open-focused true }
EOF
reset_log
if out="$(run_guard on 2>"$tmp/err")"; then
  bad 'missing include is rejected'
else
  ok 'missing include is rejected'
fi
check 'missing include leaves no guard file' test ! -e "$guard"
check 'missing include does not reload' test ! -s "$log"

# Restore the normal fixture for rollback tests.
config="$tmp/niri/config.kdl"
guard="$tmp/niri/focus-guard.kdl"
: >"$guard"
reset_log
FAKE_FAIL_CONFIG_WHEN_GUARD_ON=1
if out="$(run_guard on 2>"$tmp/err")"; then
  bad 'invalid full config fails the toggle'
else
  ok 'invalid full config fails the toggle'
fi
check 'invalid full config rolls the guard back to empty' test ! -s "$guard"
check 'invalid full config reports restoration' grep -q 'restored' "$tmp/err"
FAKE_FAIL_CONFIG_WHEN_GUARD_ON=0

reset_log
FAKE_RELOAD_RC=1
if out="$(run_guard on 2>"$tmp/err")"; then
  bad 'failed reload fails the toggle'
else
  ok 'failed reload fails the toggle'
fi
check 'failed reload rolls the guard back to empty' test ! -s "$guard"
FAKE_RELOAD_RC=0

# Failure while turning off must preserve the active rule.
run_guard on >/dev/null 2>&1
active="$(cat "$guard")"
FAKE_RELOAD_RC=1
if out="$(run_guard off 2>"$tmp/err")"; then
  bad 'failed off reload fails the toggle'
else
  ok 'failed off reload fails the toggle'
fi
check 'failed off reload restores the active rule' test "$(cat "$guard")" = "$active"
FAKE_RELOAD_RC=0
run_guard off >/dev/null 2>&1
check 'final status is off' test "$(run_guard status)" = off

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
