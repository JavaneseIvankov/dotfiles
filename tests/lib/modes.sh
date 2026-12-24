# Sourced by tests/modes-nested.sh and docs/explorations/picker-modes/*.sh: a nested
# niri with made-up apps, sessions, folders, clipboard, tasks and browser tabs. Needs
# REPO_ROOT, NIRI_BIN and QS_BIN. The real fuzzel-utils runs, without network.

utils="$(command -v fuzzel-utils)" || { echo "FAIL: fuzzel-utils is not installed" >&2; exit 1; }
source "$REPO_ROOT/tests/lib/nested.sh"

fonts="$HOME/.local/share/fonts"
export HOME="$TMP/home" XDG_CACHE_HOME="$TMP/home/.cache" XDG_DATA_HOME="$TMP/data" XDG_DATA_DIRS="$TMP/none" XDG_CURRENT_DESKTOP=niri
export SHELL_MENUS="$REPO_ROOT/scripts/menus.sh"
mkdir -p "$XDG_CACHE_HOME" "$XDG_DATA_HOME/applications" "$HOME/code/web-shop"
ln -s "$fonts" "$XDG_DATA_HOME/fonts" # the same letters as on the desktop
for name in Calendar Calculator Files Mail Planner Music Notes Terminal Weather; do
  printf '[Desktop Entry]\nType=Application\nName=%s\nExec=%s\n' "$name" "${name,,}" > "$XDG_DATA_HOME/applications/${name,,}.desktop"
done
printf 'calendar.desktop|4\nnotes.desktop|2\n' > "$XDG_CACHE_HOME/fuzzel"
export SHELL_TASKS="$REPO_ROOT/scripts/tasks.sh" TASKFORGE_VAULT="$TMP/vault" TASKS_FILE="$TMP/tasks.json"
ln -s "$REPO_ROOT/tests/lib/fake-taskforge.py" "$TMP/bin/taskforge"
printf '[{"stable_id":"a","title":"buy milk","file_path":"a.md"},{"stable_id":"b","title":"water the plants","file_path":"b.md"}]' > "$TASKS_FILE"

ln -s "$REPO_ROOT/tests/lib/stand-in.sh" "$TMP/bin/fuzzel"
printf '#!/bin/sh\nexec unshare -rn "%s" "%s" "$@"\n' "$REPO_ROOT/tests/lib/fake-browser.py" "$utils" > "$TMP/bin/fuzzel-utils"
printf '#!/bin/sh\nprintf " 91.5 %%s\\n 40.0 %%s\\n  8.0 %%s\\n  2.0 /etc\\n" "$HOME/code/web-shop" "$HOME/code/api" "$HOME/notes"\n' > "$TMP/bin/zoxide"
cat > "$TMP/bin/cliphist" <<'C'
#!/usr/bin/env bash
[[ ! -e "${0%/bin/*}/slow" ]] || sleep 1
case "$1" in
  list) printf '3\tnpm run build\n2\thttps://example.org/docs\n1\toldest text\n' ;;
  decode) read -r line; echo "decoded $line" ;;
  delete) echo "cliphist delete $(cat)" >> "$COMMAND_LOG" ;;
esac
C
rm "$TMP/bin/wl-copy"; printf '#!/bin/sh\nif [ "$1" = -- ]; then echo "copied $2"; else echo "copied $(cat)"; fi >> "$COMMAND_LOG"\n' > "$TMP/bin/wl-copy"
# Never the real ones: a test that kills has to have made-up processes. Their numbers
# are above the largest one Linux gives out, so nothing could be hit by mistake either.
printf '#!/bin/sh\nprintf "99999001 web-server\\n99999002 sleep\\n99999003 old-build\\n"\n' > "$TMP/bin/ps"
printf '#!/bin/sh\necho "kill $*" >> "$COMMAND_LOG"\n' > "$TMP/bin/kill"
chmod +x "$TMP/bin/"{fuzzel-utils,cliphist,wl-copy,zoxide,ps,kill}

use_checkout_as_daily
if [[ -n "${TRY_ON_DESKTOP:-}" ]]; then # try.sh: a window instead of a hidden screen
  SCREEN_PID=none
  start_niri niri "$REPO_ROOT/tests/fixtures/modes-try.kdl"
  SCREEN_PID=""
else
  start_nested_pair "$REPO_ROOT/tests/fixtures/modes.kdl"
  width=${SCREEN_SIZE%x*}
fi
# Who shows the menus, in the private state folder of tests/lib/nested.sh.
mkdir -p "$TMP/state/dotfiles-shell"; echo quickshell > "$TMP/state/dotfiles-shell/menus"

menus() { "$REPO_ROOT/scripts/menus.sh" "$@"; }
has() { ipc menus state | grep -qF -- "$1"; }
last_command() { [[ "$(tail -n 1 "$COMMAND_LOG")" == "$1" ]]; }
closed() { has '"open":false' && ! layer shell-picker; }
focused() { "$NIRI_BIN" msg -j focused-window | grep -qF "\"app_id\":\"$1\""; }
expect() { local what="$1"; shift; for _ in $(seq 1 100); do "$@" && return; sleep 0.05; done; fail "$what (menus: $(ipc menus state), last command: $(tail -n 1 "$COMMAND_LOG"))"; }
open() { input tap:super+d; expect "Super+D did not open the launcher" has '"name":"apps","keyboard":true'; }
# shot <name> [height] [width]: only the picker, or also what stands beside it.
shot() { [[ -z "${SHOTS:-}" ]] || { sleep 0.4; grim -g "$((width / 2 - 376)),0 ${3:-752}x${2:-420}" "$SHOTS/$1.png"; }; }
window() { kitty --config NONE --class "$1" --title "$2" -o confirm_os_window_close=0 sh -c "exec cat" > /dev/null 2>&1 & NIRI_PIDS+=("$!"); expect "no window $1" focused "$1"; }
session() { printf '{"id":"%s","name":"%s","title":"%s","agent":"claude","state":"%s","detail":"%s","since":%s,"unread":true,"app":"orca-ide","active":false,"pids":[]}' \
  "$1" "$1" "$4" "$2" "${5:-}" "$(( ($(date +%s) - $3 * 60) * 1000 ))"; }
sessions() { local IFS=,; echo "[$*]" >> "$SESSIONS_FILE"; }
# keys <text>: taps for typing it
keys() {
  local i letter
  for ((i = 0; i < ${#1}; i++)); do
    letter="${1:i:1}"
    case "$letter" in
      ' ') printf 'tap:space ' ;; '.') printf 'tap:dot ' ;; '!') printf 'tap:shift+1 ' ;; '=') printf 'tap:equal ' ;; '*') printf 'tap:shift+8 ' ;;
      '+') printf 'tap:shift+equal ' ;; '%') printf 'tap:shift+5 ' ;; *) printf 'tap:%s ' "$letter" ;;
    esac
  done
}
type() { input $(keys "$1"); }
