#!/usr/bin/env bash
# Stand-in for bin/ai-sessions.py: lists what a test writes to $SESSIONS_FILE and
# records jumps, so tests never read or move the real sessions.
set -eu
if [[ "${1:-}" == jump ]]; then echo "jump $2" >> "$COMMAND_LOG"; else exec tail -n 1 -f "$SESSIONS_FILE"; fi
