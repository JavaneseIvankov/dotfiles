#!/usr/bin/env bash
# The screenshots of report.md: real keys in a nested niri, made-up data.
#   docs/explorations/picker-modes/shots.sh <existing folder>
set -euo pipefail
export SHOTS="$(realpath "${1:?a folder for the pictures}")"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
export REPO_ROOT QS_BIN="${QS_BIN:-qs}"
NIRI_BIN="${NIRI_BIN:-niri}"
source "$REPO_ROOT/tests/lib/modes.sh"

sessions "$(session api-refactor needs 6 "Split the API client" "Keep the old endpoints for one more release, or remove them now?")" \
  "$(session release-notes needs 2 "Write the release notes" "Which of these two headlines?")" \
  "$(session docs-cleanup working 11 "Tidy the docs")" "$(session search-index working 3 "Faster search index")" "$(session fix-login done 24 "Login fails on Safari")"
window planner "Shopping list"; window browser "Release notes"; window terminal "Build log"; window mail "Inbox"
"$NIRI_BIN" msg action focus-workspace-down; window notes "Ideas"; "$NIRI_BIN" msg action focus-workspace-down
start_shell
leave() { input tap:esc; expect "Esc did not close it" closed; }
# take <picture> <text> <what has to be there> <height> [width]
take() { open; type "$2"; expect "$1" has "$3"; shot "$1" "$4" "${5:-}"; leave; }

take before-apps "" '"count":9' 480
take before-dot-a .a '"count":0' 480
menus modes inline > /dev/null; expect "no modes" has '"style":"inline"'
# As the keys are pressed.
open; shot step-0 480
type .; expect "." has '"mode":"."'; shot step-1 480
type a; expect ".a" has '"mode":".a"'; shot step-2 480
type " fix"; expect ".a fix" has '"count":1'; shot step-3 480; leave
take inline-list . '"mode":"."' 545
take inline-agents .a '"count":5' 305 1016
take inline-waiting .a! '"count":2' 200 1016
take inline-windows .w '"count":5' 305
take inline-commands ".e s" '"mode":".e"' 480
open; type ".e reboot"; expect "reboot" has '"count":1'; input tap:enter; expect "armed" has '"armed":true'; shot inline-danger 140; leave
take inline-system ".s bright 40" '"50% → 40%"' 265
take inline-folders ".f" '"count":4' 265
take inline-sum "=80+10%" '"88"' 145
take inline-clipboard ".v" '"count":3' 225
take inline-tabs ".b" '"count":3' 225
take inline-todo ".t" '"count":2' 185
take inline-kill ".x" '"count":3' 225
take inline-config ".config" '"count":0' 145
take inline-everything .. '"mode":".."' 720 1016
take inline-everything-cal ".. cal" '"label":"Calendar"' 480
menus modes chips > /dev/null; expect "no labels" has '"style":"chips"'
open; shot chips-0 480; type .a; expect ".a" has '"mode":".a"'; shot chips-1 480; type " "; expect "label" has '"locked":".a"'; shot chips-2 480
type fix; expect "fix" has '"count":1'; shot chips-3 480
input tap:backspace tap:backspace tap:backspace tap:backspace; expect "out" has '"mode":""'; shot chips-4 480; leave
echo "pictures in $SHOTS"
