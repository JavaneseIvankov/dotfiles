#!/usr/bin/env bash
# Clear window alias caches at compositor startup.
# Window ids restart from 1 each session, so aliases from the previous session
# must not survive (they would attach to unrelated new windows).
set -euo pipefail

CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}"
for f in "$CACHE_DIR/window-aliases" "$CACHE_DIR/hypr-window-aliases"; do
    [ -e "$f" ] && truncate -s 0 "$f"
done
