#!/usr/bin/env bash
# Full verification gate for the quickshell shell.
#   1. generator unit tests + SSOT drift guard (node --test)
#   2. QML logic tests (qmltestrunner, offscreen)
#   3. qmllint over all QML
#   4. nested-niri smoke (optional: pass --smoke)
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# The /usr/bin wrapper is unreliable; use the Qt6 binary directly when present.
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

echo "== QML logic tests"
(cd "$REPO_ROOT/tests/qml" && "$QMLTESTRUNNER" -platform offscreen -input .)

echo "== qmllint"
find "$REPO_ROOT/quickshell" -name '*.qml' -print0 \
  | xargs -0 qmllint -I /usr/lib64/qt6/qml

if [[ "${1:-}" == "--smoke" ]]; then
  echo "== nested-niri smoke"
  "$REPO_ROOT/tests/smoke-nested.sh"
fi

echo "== all green"
