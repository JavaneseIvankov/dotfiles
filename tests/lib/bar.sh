# Sourced by the bar tests after nested.sh: a nested niri with the bar's fixture.
use_checkout_as_daily
: > "$TMP/typed"
start_nested_pair "$REPO_ROOT/tests/fixtures/bar.kdl"
width=${SCREEN_SIZE%x*} height=${SCREEN_SIZE#*x}

has() { ipc sidebar state | grep -qF -- "$1"; }
bar() { "$REPO_ROOT/scripts/bar.sh" "$@"; }
layer() { "$NIRI_BIN" msg layers | grep -qF "Namespace: \"$1\""; }
no_layer() { ! layer "$1"; }
waybar_runs() { [[ -e "$RUNNING/waybar" ]]; }
no_waybar() { ! waybar_runs; }
last_command() { [[ "$(tail -n 1 "$COMMAND_LOG")" == "$1" ]]; }
focused() { "$NIRI_BIN" msg -j focused-window | grep -qF "\"app_id\":\"$1\""; }
workspace() { "$NIRI_BIN" msg -j workspaces | python3 -c 'import json,sys; sys.exit(not any(w["is_focused"] and w["idx"] == int(sys.argv[1]) for w in json.load(sys.stdin)))' "$1"; }
windows() { [[ "$("$NIRI_BIN" msg -j windows | python3 -c 'import json,sys; print(len(json.load(sys.stdin)))')" == "$1" ]]; }
window_height() { "$NIRI_BIN" msg -j windows | python3 -c 'import json,sys; print(int(json.load(sys.stdin)[0]["layout"]["tile_size"][1]))'; }
shorter_by() { (( before - $(window_height) == $1 )); }
shot() { [[ -z "${SHOTS:-}" ]] || { sleep 0.4; grim "$SHOTS/$1.png"; }; }
session() { printf '{"id":"%s","name":"%s","title":"Chat","agent":"claude","state":"%s","detail":"Which?","since":%s,"unread":true,"app":"orca-ide","active":false,"pids":[]}' "$1" "$1" "$2" "$(($(date +%s) * 1000))"; }

# window <class> [title]: with "title" it takes the name written to $TMP/title.
window() { kitty --config NONE --class "$1" -o confirm_os_window_close=0 sh -c "stty -echo; [ -z '${2:-}' ] || (until [ -s '$TMP/title' ]; do sleep 0.1; done; printf '\\033]2;%s\\007' \"\$(cat '$TMP/title')\" > /dev/tty) & exec cat >> '$TMP/typed'" > /dev/null 2>&1 & NIRI_PIDS+=("$!"); }
