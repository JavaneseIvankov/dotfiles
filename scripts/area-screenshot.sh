#!/usr/bin/env bash

slurp_result="$(slurp)"

if [[ $? -eq 1 ]]; then
  exit 1
fi

(grim -g "$slurp_result" - | wl-copy) && notify-send --transient --hint=boolean:swaync-bypass-dnd:true -t 2500 "Screenshot copied";
