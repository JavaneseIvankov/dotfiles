#!/usr/bin/env bash
# Stands in for scripts/activity.sh, so that no test reads or writes the ActivityWatch of this
# machine. "presence" is what is in $ACTIVITY_FILE, and nobody knows without one; what is
# published is a line in $ACTIVITY_FILE.told.
set -euo pipefail
case "$1" in
  presence) cat "$ACTIVITY_FILE" ;;
  publish) echo "${*:2}" >> "$ACTIVITY_FILE.told" ;;
esac
