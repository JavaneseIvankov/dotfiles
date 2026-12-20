#!/usr/bin/env bash
# Full verification gate for the quickshell shell.
#   1. generator unit tests + SSOT drift guard (node --test)
#   2. QML logic tests (qmltestrunner, offscreen)
#   3. qmllint over all QML
#   4. nested-niri smoke (optional: pass --smoke)
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# The /usr/bin wrapper is unreliable; use the Qt6 binaries directly when present.
QMLTESTRUNNER="${QMLTESTRUNNER:-}"
if [[ -z "$QMLTESTRUNNER" ]]; then
  if [[ -x /usr/lib64/qt6/bin/qmltestrunner ]]; then
    QMLTESTRUNNER=/usr/lib64/qt6/bin/qmltestrunner
  else
    QMLTESTRUNNER=qmltestrunner
  fi
fi

echo "== generator tests + drift guard"
node --test "$REPO_ROOT"/tests/*.test.mjs

QS_IMPORT_ROOT="$(mktemp -d)"
trap 'rm -rf "$QS_IMPORT_ROOT"' EXIT
ln -s "$REPO_ROOT/quickshell" "$QS_IMPORT_ROOT/qs"
export QML_IMPORT_PATH="$QS_IMPORT_ROOT${QML_IMPORT_PATH:+:$QML_IMPORT_PATH}"

echo "== QML logic tests"
(cd "$REPO_ROOT/tests/qml" && "$QMLTESTRUNNER" -platform offscreen -input .)

QMLLINT="${QMLLINT:-}"
if [[ -z "$QMLLINT" ]]; then
  if [[ -x /usr/lib64/qt6/bin/qmllint ]]; then
    QMLLINT=/usr/lib64/qt6/bin/qmllint
  else
    QMLLINT=qmllint
  fi
fi

echo "== qmllint"
(
  cd "$REPO_ROOT/quickshell"
  find . -name '*.qml' -print0 | xargs -0 "$QMLLINT" -E
)

if [[ "${1:-}" == "--smoke" ]]; then
  echo "== nested-niri smoke"
  "$REPO_ROOT/tests/smoke-nested.sh"
fi

echo "== all green"
