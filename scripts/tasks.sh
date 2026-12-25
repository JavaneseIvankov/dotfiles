#!/usr/bin/env bash
# Tasks and loose thoughts in the Obsidian vault, for the shell's "Now" panel.
#
#   tasks.sh list          tasks that can be started, one line of JSON
#   tasks.sh add TITLE [--scheduled DAY] [--project NAME] …
#                          a new task, with details as taskforge has them
#   tasks.sh done ID       finish a task
#   tasks.sh drop ID       it will not be done: "cancelled", the note stays
#   tasks.sh move ID DAY due|scheduled
#                          another day for it
#   tasks.sh edit ID TITLE OPTION [VALUE]…
#                          change it, with the options of "taskforge edit"; TITLE is as it was
#   tasks.sh reset ID      open again, whatever it was
#   tasks.sh open PATH     show a note in Obsidian
#   tasks.sh park TEXT     keep a thought as a note in 20-Inbox
#
# What changes a task answers with the list again. Words after an ID are only for the
# message when it fails. With --projects first the answer is { tasks, projects }; an older
# shell, which does not ask for that, still gets the list alone.
#
# taskforge knows the rules of the vault (status, dates, ids, what is blocked), so tasks
# are only read and written through it. The vault is $TASKFORGE_VAULT.
set -euo pipefail

vault="${TASKFORGE_VAULT:-$HOME/Documents/Workspace/simple-vault}"
# Services do not get the PATH of a terminal.
export PATH="$PATH:$HOME/.local/share/pnpm/bin" TASKFORGE_NO_UPDATE_CHECK=1

# Says what went wrong, with what was typed, so that nothing is lost.
trouble() { notify-send --urgency=critical --app-name=Now "$1" "$2" || true; echo "tasks: $1: $2" >&2; exit 1; }
# forge VERB TEXT [OPTION VALUE]…
forge() { taskforge "$1" --vault "$vault" "${@:3}" -- "$2"; }

# Projects that are active, by the name of their note.
projects() {
  { grep -rlE '^type: *"?project"?' --include='*.md' "$vault/10-Projects" 2>/dev/null || true; } | while read -r note; do
    ! grep -qE '^item_status: *"?active"?' "$note" || basename "$note" .md
  done | sort -u
}

# Habits return every day and are ticked off elsewhere; blocked ones cannot be started.
# `day` is when it is due or planned, whichever comes first, and `by` which of the two;
# `minutes` is how long it should take. The rest is what can be changed: `due` and
# `scheduled` with their time, `tags` without the one that makes a note a task, and `every`
# in the words taskforge reads.
list() {
  forge query 'status:open blocked:false path:!^80-Archived/ NOT tag:habit source:tasknotes' |
    jq -c --arg vault "$vault" --argjson wide "$wide" --arg projects "$( ((!wide)) || projects)" '
      def name: gsub("^\\[\\[|\\]\\]$"; "") | split("|")[0] | split("/")[-1];
      def at($time): if . and $time then "\(.)T\($time)" else . // "" end;
      [.tasks[] | ([.due, .scheduled | values] | min // "") as $day | {
        id: (.stable_id // .id), title, priority, day: $day, by: (if $day != "" and .scheduled != $day then "due" else "scheduled" end),
        minutes: (.duration_minutes // 0), path: "\($vault)/\(.file_path)", status, every: (.recurrence // ""),
        due: (.due_time as $time | .due | at($time)), scheduled: (.scheduled_time as $time | .scheduled | at($time)),
        projects: [.projects[]? | name], tags: ((.tags // []) - ["task"]), contexts: (.contexts // [])
      }] as $tasks |
      if $wide == 0 then $tasks else {tasks: $tasks, projects:
        ([.tasks[].projects[]? | name] + ($projects | split("\n")) | map(select(. != "")) | unique)} end'
}

# taskforge only takes how long it takes once the task is there.
add() {
  local title="$1" minutes="" options=() id
  shift
  while (($#)); do
    if [[ "$1" == --duration ]]; then minutes="$2"; else options+=("$1" "$2"); fi
    shift 2
  done
  id="$(forge add "$title" --assign-id "${options[@]}" | jq -r '.task.stable_id')" && [[ -n "$id" ]] || return 1
  [[ -z "$minutes" ]] || forge edit "$id" --duration "$minutes" > /dev/null
}

wide=0
if [[ "${1:-}" == --projects ]]; then wide=1; shift; fi
case "${1:-}" in
  list) list ;;
  add) add "${@:2}" || trouble "Not added to the vault" "$2"; list ;;
  done) forge done "$2" > /dev/null || trouble "Not finished in the vault" "${3:-$2}"; list ;;
  drop) forge status "$2" --set cancelled > /dev/null || trouble "Not cancelled in the vault" "${3:-$2}"; list ;;
  move) forge edit "$2" "$([[ "$4" == due ]] && echo --due || echo --set-scheduled)" "$3" > /dev/null || trouble "Not moved in the vault" "${5:-$2}"; list ;;
  edit) forge edit "$2" "${@:4}" > /dev/null || trouble "Not changed in the vault" "$3"; list ;;
  reset) forge status "$2" --set todo > /dev/null || trouble "Not opened again in the vault" "${3:-$2}"; list ;;
  open)
    xdg-open "obsidian://open?path=$(jq -rn --arg path "$2" '$path | @uri')"
    # An Obsidian that runs already shows the note but stays where it is.
    exec "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/launch-or-focus.sh" md.obsidian.Obsidian true
    ;;
  park)
    text="$2"
    inbox="$vault/20-Inbox"
    [[ -d "$inbox" ]] || trouble "Not parked: no $inbox" "$text"
    # What neither a file name nor an Obsidian link can have.
    name="$(tr -s '\\/:*?"<>|#^[]\n\t ' ' ' <<< "$text")"
    name="${name:0:80}"; name="${name#"${name%%[! .-]*}"}"; name="${name%"${name##*[! .]}"}"
    file="$inbox/${name:=Parked}.md"
    for ((n = 2; ; n++)); do
      # Never over a note that is there: this fails when the file exists.
      if (set -o noclobber; printf -- '---\ntype: inbox\nitem_status: unprocessed\ndate_captured: %s\nsource: "Parked from the desktop"\ntags:\n  - inbox\n---\n\n%s\n' "$(date +%F)" "$text" > "$file") 2>/dev/null; then break; fi
      [[ -e "$file" ]] || trouble "Not parked" "$text"
      file="$inbox/$name $n.md"
    done
    ;;
  *) sed -n '2,22p' "${BASH_SOURCE[0]}" >&2; exit 2 ;;
esac
