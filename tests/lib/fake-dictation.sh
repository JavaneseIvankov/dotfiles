#!/usr/bin/env bash
# Stand-in for scripts/dictation-ctl: state comes from $DICTATION_FILE, requests are recorded.
set -eu
if [[ "$1" == waybar ]]; then
  # Ends together with the shell that started it.
  tail -n 1 -f --pid="$PPID" "$DICTATION_FILE" | while read -r state; do echo "{\"alt\":\"$state\"}"; done
else
  echo "dictation $*" >> "$COMMAND_LOG"
fi
