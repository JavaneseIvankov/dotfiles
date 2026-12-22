#!/usr/bin/env bash
# Takes the place of programs that would act on the real desktop. Pretends Waybar
# runs while $WAYBAR_RUNNING exists, and records everything else.
set -eu
case "${0##*/}" in
  waybar) touch "$WAYBAR_RUNNING" ;;
  pgrep) [[ -e "$WAYBAR_RUNNING" ]] && echo 1 ;;
  pkill) rm -f "$WAYBAR_RUNNING" ;;
  brightnessctl) if [[ "$*" == *" set "* ]]; then echo "brightness ${*: -1}" >> "$COMMAND_LOG"; else echo "screen,backlight,50,50%,100"; fi ;;
  *) echo "${0##*/} $*" >> "$COMMAND_LOG" ;;
esac
