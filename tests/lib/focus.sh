# Sourced by the focus tests after nested.sh: made-up tasks, an empty vault, a window that
# is typed into, and the shell.
fonts="$HOME/.local/share/fonts"
export HOME="$TMP/home" XDG_CACHE_HOME="$TMP/home/.cache" XDG_DATA_HOME="$TMP/data" XDG_DATA_DIRS="$TMP/none"
export SHELL_MENUS="$REPO_ROOT/scripts/menus.sh" SHELL_TASKS="$REPO_ROOT/scripts/tasks.sh"
export TASKFORGE_VAULT="$TMP/vault" TASKS_FILE="$TMP/tasks.json"
mkdir -p "$XDG_CACHE_HOME" "$XDG_DATA_HOME" "$TASKFORGE_VAULT/20-Inbox"
ln -s "$fonts" "$XDG_DATA_HOME/fonts" # the same letters as on the desktop
ln -s "$REPO_ROOT/tests/lib/fake-taskforge.py" "$TMP/bin/taskforge"
ln -s "$REPO_ROOT/tests/lib/stand-in.sh" "$TMP/bin/fuzzel"
printf '#!/bin/sh\necho "fuzzel-utils $*" >> "$COMMAND_LOG"\n' > "$TMP/bin/fuzzel-utils"; chmod +x "$TMP/bin/fuzzel-utils"
day() { date -d "$1 days" +%F; }
task() { printf '{"id":"x%s","stable_id":"%s","title":"%s","priority":"%s","due":%s,"scheduled":null,"file_path":"TaskNotes/Tasks/%s.md"}' "$1" "$1" "$2" "${4:-none}" "${3:-null}" "$2"; }
tasks() { local IFS=,; echo "[$*]" > "$TASKS_FILE"; }
tasks "$(task backup "Back up the old laptop")" "$(task mail "Answer the client" "\"$(day 3)\"")" "$(task notes "Tidy the lecture notes" "\"$(day 0)\"")" \
  "$(task proposal "Send the revised proposal" "\"$(day -2)\"")"

use_checkout_as_daily
start_nested_pair "$REPO_ROOT/tests/fixtures/focus.kdl"
width=${SCREEN_SIZE%x*} middle=$((${SCREEN_SIZE%x*} / 2))
mkdir -p "$XDG_STATE_HOME/dotfiles-shell"; echo quickshell | tee "$XDG_STATE_HOME/dotfiles-shell/menus" > "$XDG_STATE_HOME/dotfiles-shell/notifications"
kept="$XDG_STATE_HOME/dotfiles-shell/now.json"
use_bar "quickshell dock"
: > "$TMP/typed"

has() { ipc menus state | grep -qF -- "$1"; }
bar() { ipc focus state | grep -qF -- "$1"; }
bar_like() { ipc focus state | grep -qE -- "$1"; } # for a time that goes on
closed() { has '"open":false' && ! layer shell-picker; }
vault() { jq -e --arg title "$1" "[.[] | select(.title == \$title)] | last | ${2:-.}" "$TASKS_FILE" > /dev/null; } # vault <title> [jq condition]
listed() { vault "$1" '. != null and .status != "done"'; }
not_listed() { ! listed "$1"; }
focused() { "$NIRI_BIN" msg -j focused-window | grep -qF "\"app_id\":\"$1\""; }
last_command() { [[ "$(tail -n 1 "$COMMAND_LOG")" == "$1" ]]; }
expect() { local what="$1"; shift; for _ in $(seq 1 100); do "$@" && return; sleep 0.05; done; fail "$what (menus: $(ipc menus state), focus: $(ipc focus state), last command: $(tail -n 1 "$COMMAND_LOG"))"; }
open() { input tap:super+t; expect "Super+T did not open the panel" has '"name":"focus","keyboard":true'; }
keys() {
  local i letter
  for ((i = 0; i < ${#1}; i++)); do
    letter="${1:i:1}"
    case "$letter" in ' ') letter=space ;; '!') letter=shift+1 ;; '+') letter=shift+equal ;; ':') letter=shift+semicolon ;; '>') letter=shift+dot ;; '/') letter=slash ;; '-') letter=minus ;; esac
    printf 'tap:%s ' "$letter"
  done
}
type() { input $(keys "$1"); }
shot() { [[ -z "${SHOTS:-}" ]] || { sleep 0.4; grim "$SHOTS/$1.png"; }; }
# started <minutes ago> <limit> <name> [id]: as if the shell had kept it.
state_dir="$XDG_STATE_HOME/dotfiles-shell"
# started <minutes ago> <limit> <name> [id]: as if the shell had kept it, just now.
started() {
  rm -rf "$state_dir"/{now.seen,focus.json,days}
  printf '{"name":"%s","id":"%s","path":"%s","since":%s,"minutes":%s}' "$3" "${4:-}" "${4:+$TASKFORGE_VAULT/$4.md}" "$((($(date +%s) - $1 * 60) * 1000))" "$2" > "$kept"
}
nothing() { rm -rf "$kept" "$state_dir"/{now.seen,focus.json,days}; }
card() { bar "\"card\":\"$1\""; }
news() { ipc notifications state | grep -qF -- "$1"; }
session() { printf '[{"id":"a","name":"api-refactor","title":"Chat","agent":"claude","state":"%s","detail":"Which?","since":%s,"unread":true,"app":"orca-ide","active":false,"pids":[]}]\n' "$1" "$(($(date +%s) * 1000))" >> "$SESSIONS_FILE"; }
ai() { ipc sidebar state | grep -qF -- "$1"; }
restart() { kill "$SHELL_PID"; wait "$SHELL_PID" 2>/dev/null || true; start_shell; }

start_shell
kitty --config NONE --class editor -o confirm_os_window_close=0 sh -c "stty -echo; exec cat >> '$TMP/typed'" > /dev/null 2>&1 & NIRI_PIDS+=("$!")
expect "no window" focused editor
expect "the tasks were not read" bar '"name":"","spent":"","over":false,"tasks":"ok"'

