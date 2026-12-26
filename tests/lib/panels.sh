# Sourced by the tests about Super (specs/keymaps.md 5.2.2) after nested.sh: the shortcuts of
# niri/config.kdl itself, three windows as wide as the screen, and the shell.
fixture="$TMP/panels.kdl"
{
  # A busy machine must not turn one key press into many.
  echo 'input { keyboard { repeat-delay 10000; repeat-rate 1; }; }; hotkey-overlay { skip-at-startup; }; animations { off; }'
  echo 'layout { default-column-width { proportion 1.0; }; }'
  sed -n '/^recent-windows {/,/^}/p; /^binds {/,/^}/p' "$REPO_ROOT/niri/config.kdl"
} > "$fixture"
[[ "$(wc -l < "$fixture")" -gt 150 ]] || fail "the shortcuts of niri/config.kdl were not found"
for name in kitten hyprwhspr hyprwhspr-id; do ln -s "$REPO_ROOT/tests/lib/stand-in.sh" "$TMP/bin/$name"; done
mkdir -p "$TMP/home"; ln -s "$REPO_ROOT/scripts" "$TMP/home/scripts" # where niri/config.kdl looks for them
FIXTURE="$fixture"
source "$REPO_ROOT/tests/lib/focus.sh"
printf '#!/bin/sh\nprintf "one\\ntwo\\n" | fuzzel --dmenu\n' > "$TMP/bin/fuzzel-utils" # a list for Super+W and Super+V

ask() { "$NIRI_BIN" msg -j "$@"; }
windows() { ask windows | jq length; }
count_is() { [[ "$(windows)" == "$1" ]]; }
workspace_is() { [[ "$(ask workspaces | jq '.[] | select(.is_focused) | .idx')" == "$1" ]]; }
text_is() { has "\"text\":\"$1\""; }
side() { ipc sidebar state | grep -qF -- "$1"; }
no_side() { side '"open":false' && no_layer shell-sidebar; }
logged() { grep -qF -- "$1" "$COMMAND_LOG"; }
width_of() { ask windows | jq --arg id "$1" '.[] | select(.app_id == $id) | .layout.tile_size[0] | floor'; }
narrow() { (( $(width_of "$1") <= full - 370 )); }
wide() { [[ "$(width_of "$1")" == "$full" ]]; }
extra() { kitty --config NONE --class "$1" -o confirm_os_window_close=0 sleep 600 > /dev/null 2>&1 & NIRI_PIDS+=("$!"); expect "no window $1" focused "$1"; }
panel() { input "tap:super+$1"; expect "Super+$1 did not open $2" menu_takes_keys "$2"; }
stay() { sleep 0.3; count_is "$1" || fail "$2"; } # nothing may happen, so there is nothing to wait for

extra left; extra right
count_is 3 || fail "three windows expected"
full="$(width_of right)"
