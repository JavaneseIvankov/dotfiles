#!/usr/bin/env bash
# Stand-in for bin/ai-sessions.py: lists what a test writes to $SESSIONS_FILE and
# records jumps, so tests never read or move the real sessions. "stop" ends it.
set -eu
if [[ "${1:-}" == jump ]]; then
  echo "jump $2" >> "$COMMAND_LOG"
  exit
fi
# Ends together with the shell that started it, also when that is killed.
coproc LINES_OF { exec tail -n 1 -f --pid="$PPID" "$SESSIONS_FILE"; }
while read -r line <&"${LINES_OF[0]}"; do
  [[ "$line" == stop ]] && exit
  echo "$line"
done
