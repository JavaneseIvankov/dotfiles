#!/usr/bin/env bash
# Draws the mockups of report.md without a screen.
#   docs/explorations/picker-modes/mockups.sh <existing folder>
set -euo pipefail
out="$(realpath "${1:?a folder for the pictures}")"
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ln -sfn "$here/../../../quickshell" "$out/qs"
cp "$here/tst_mockups.qml" "$out/" # it saves beside itself
QML_IMPORT_PATH="$out" "${QMLTESTRUNNER:-/usr/lib64/qt6/bin/qmltestrunner}" -platform offscreen -input "$out/tst_mockups.qml"
