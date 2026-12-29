#!/usr/bin/env bash
# The launcher with prefixes in a window of its own: a nested niri with made-up apps,
# sessions, windows, clipboard and tabs. The real desktop, its shell and its files are
# not touched, and commands are only written down. Closing the window ends everything.
#   docs/explorations/picker-modes/try.sh [inline|chips]
#
# Inside, Alt takes the place of Super (the real niri keeps Super for itself):
#   Alt+D launcher   Alt+A only AI sessions   Alt+W windows as today   Alt+M other look
set -euo pipefail
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
export REPO_ROOT QS_BIN="${QS_BIN:-qs}"
NIRI_BIN="${NIRI_BIN:-niri}"
[[ -n "${WAYLAND_DISPLAY:-}" ]] || { echo "try: run this in a terminal on the desktop" >&2; exit 1; }
# One nested niri instead of two: the desktop itself is the outer one.
export TRY_ON_DESKTOP=1
source "$REPO_ROOT/tests/lib/modes.sh"
sessions "$(session api-refactor needs 6 "Split the API client" "Keep the old endpoints for one more release, or remove them now?")" \
  "$(session release-notes needs 2 "Write the release notes" "Which of these two headlines?")" \
  "$(session docs-cleanup working 11 "Tidy the docs")" "$(session fix-login done 24 "Login fails on Safari")"
kitty --config NONE --class commands --title "Commands that would have run" -o confirm_os_window_close=0 tail -f "$COMMAND_LOG" > /dev/null 2>&1 & NIRI_PIDS+=("$!")
start_shell
menus modes "${1:-inline}"
echo "try: Alt+D, then a dot. Close the window to stop."
wait "${NIRI_PIDS[0]}" || true
