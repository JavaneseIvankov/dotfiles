#!/usr/bin/env bash
# Full verification gate for the quickshell shell.
#   1. generator unit tests + SSOT drift guard (node --test)
#   2. QML logic tests (qmltestrunner, offscreen)
#   3. qmllint over all QML
#   4. nested-niri smoke (optional: pass --smoke)
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
qt6_tool_candidates() {
  local tool="$1" candidate
  case "$tool" in
    qmltestrunner)
      printf '%s\n' /usr/lib64/qt6/bin/qmltestrunner /usr/lib/qt6/bin/qmltestrunner /usr/lib/x86_64-linux-gnu/qt6/bin/qmltestrunner
      ;;
    qmllint)
      printf '%s\n' /usr/lib64/qt6/bin/qmllint /usr/lib/qt6/bin/qmllint /usr/lib/x86_64-linux-gnu/qt6/bin/qmllint
      ;;
  esac
  for candidate in "${tool}6" "$tool"; do
    command -v "$candidate" 2>/dev/null || true
  done
}

find_qt6_tool() {
  local tool="$1" candidate version
  shift
  for candidate in "$@"; do
    [[ -x "$candidate" ]] || continue
    if [[ "$tool" == qmllint ]]; then
      version="$("$candidate" --version 2>&1 || true)"
    else
      version="$("$candidate" -input "$REPO_ROOT/tests/qml/tst_format.qml" -platform offscreen 2>&1 || true)"
    fi
    if [[ "$version" == *"6."* || "$version" == *"Qt 6"* ]]; then
      printf '%s\n' "$candidate"
      return 0
    fi
  done
  return 1
}

QMLTESTRUNNER="${QMLTESTRUNNER:-}"
if [[ -z "$QMLTESTRUNNER" ]]; then
  mapfile -t QMLTESTRUNNER_CANDIDATES < <(qt6_tool_candidates qmltestrunner)
  QMLTESTRUNNER="$(find_qt6_tool qmltestrunner "${QMLTESTRUNNER_CANDIDATES[@]}")" || {
    echo "ERROR: Qt 6 qmltestrunner not found; install Qt 6 tooling or set QMLTESTRUNNER" >&2
    exit 2
  }
else
  QMLTESTRUNNER="$(find_qt6_tool qmltestrunner "$QMLTESTRUNNER")" || {
    echo "ERROR: Qt 6 qmltestrunner required; got $QMLTESTRUNNER" >&2
    exit 2
  }
fi

if [[ "${1:-}" == "--check-runner-tool" ]]; then
  exit 0
fi

QMLLINT="${QMLLINT:-}"
if [[ -z "$QMLLINT" ]]; then
  mapfile -t QMLLINT_CANDIDATES < <(qt6_tool_candidates qmllint)
  QMLLINT="$(find_qt6_tool qmllint "${QMLLINT_CANDIDATES[@]}")" || {
    echo "ERROR: Qt 6 qmllint not found; set QMLLINT to a Qt 6 binary" >&2
    exit 2
  }
else
  QMLLINT="$(find_qt6_tool qmllint "$QMLLINT")" || {
    echo "ERROR: Qt 6 qmllint required; got $QMLLINT" >&2
    exit 2
  }
fi

if [[ "${1:-}" == "--check-lint-tool" ]]; then
  exit 0
fi

echo "== generator tests + drift guard"
node --test "$REPO_ROOT"/tests/*.test.mjs

QS_IMPORT_ROOT="$(mktemp -d)"
trap 'rm -rf "$QS_IMPORT_ROOT"' EXIT
ln -s "$REPO_ROOT/quickshell" "$QS_IMPORT_ROOT/qs"
export QML_IMPORT_PATH="$QS_IMPORT_ROOT${QML_IMPORT_PATH:+:$QML_IMPORT_PATH}"

echo "== AI session helper"
python3 "$REPO_ROOT/tests/ai-sessions.test.py"

echo "== dictation from the mouse"
python3 "$REPO_ROOT/tests/dictation-mouse.test.py"

echo "== thumbs of the keyboard"
python3 "$REPO_ROOT/tests/kanata.test.py"

echo "== focus guard of niri"
bash "$REPO_ROOT/tests/niri-focus-guard.test.sh"

echo "== QML logic tests"
(cd "$REPO_ROOT/tests/qml" && "$QMLTESTRUNNER" -platform offscreen -input .)

echo "== qmllint"
(
  cd "$REPO_ROOT/quickshell"
  find . -name '*.qml' -print0 | xargs -0 "$QMLLINT" -E
)

if [[ "${1:-}" == "--smoke" ]]; then
  echo "== nested-niri smoke"
  # Each has its own screen, so they can run side by side; more than three at a time
  # only wait for each other's drawing. The leader test types against the clock, so it
  # runs alone, after the others.
  failed=0
  printf '%s\n' menus panels pinned modes focus change reminders time password notifications system bar sidebar theme smoke idle battery |
    xargs -P 3 -I{} sh -c '"$1/tests/$3-nested.sh" > "$2/$3.log" 2>&1' sh "$REPO_ROOT" "$QS_IMPORT_ROOT" {} || failed=1
  "$REPO_ROOT/tests/leader-nested.sh" > "$QS_IMPORT_ROOT/leader.log" 2>&1 || failed=1
  cat "$QS_IMPORT_ROOT"/*.log
  [[ "$failed" == 0 ]] || { echo "== nested tests FAILED" >&2; grep -H "FAIL" "$QS_IMPORT_ROOT"/*.log >&2; exit 1; }
fi

echo "== all green"
