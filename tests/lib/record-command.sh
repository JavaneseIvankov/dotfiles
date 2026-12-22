#!/usr/bin/env bash
# Stand-in for the shell that runs menu commands: write it down, run nothing.
set -eu
if [[ -n "${SHOT_ON_COMMAND:-}" ]]; then grim "$SHOT_ON_COMMAND"; fi
printf '%s\n' "$1" >> "${COMMAND_LOG:?}"
