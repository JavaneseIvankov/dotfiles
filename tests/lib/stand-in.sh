#!/usr/bin/env bash
# Takes the place of programs that would act on the real desktop. Pretends Waybar
# and swaync run while $RUNNING/<name> exists, and records everything else.
set -eu
name="${0##*/}"
case "$name" in
  waybar) touch "$RUNNING/waybar" ;;
  swaync) touch "$RUNNING/swaync"; exec "$REPO_ROOT/tests/lib/fake-swaync.py" ;;
  pgrep) [[ -e "$RUNNING/${*: -1}" ]] && echo 1 ;;
  pkill)
    rm -f "$RUNNING/${*: -1}"
    # The stand-in for swaync holds the D-Bus name while its file is there.
    ;;
  brightnessctl) if [[ "$*" == *" set "* ]]; then echo "brightness ${*: -1}" >> "$COMMAND_LOG"; else echo "screen,backlight,50,50%,100"; fi ;;
  *) echo "$name $*" >> "$COMMAND_LOG" ;;
esac
