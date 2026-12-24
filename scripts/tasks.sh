#!/usr/bin/env bash
# Tasks and loose thoughts in the Obsidian vault, for the shell's "Now" panel.
#
#   tasks.sh list          tasks that can be started, one line of JSON
#   tasks.sh add TITLE     a new task, then the list again
#   tasks.sh done ID       finish a task, then the list again
#   tasks.sh open PATH     show a note in Obsidian
#   tasks.sh park TEXT     keep a thought as a note in 20-Inbox
#
# taskforge knows the rules of the vault (status, dates, ids, what is blocked), so tasks
# are only read and written through it. The vault is $TASKFORGE_VAULT.
set -euo pipefail

vault="${TASKFORGE_VAULT:-$HOME/Documents/Workspace/simple-vault}"
# Services do not get the PATH of a terminal.
export PATH="$PATH:$HOME/.local/share/pnpm/bin" TASKFORGE_NO_UPDATE_CHECK=1

# Says what went wrong, with what was typed, so that nothing is lost.
trouble() { notify-send --urgency=critical --app-name=Now "$1" "$2" || true; echo "tasks: $1: $2" >&2; exit 1; }
forge() { taskforge "$1" --vault "$vault" -- "$2"; }

# Habits return every day and are ticked off elsewhere; blocked ones cannot be started.
# `day` is when it is due or planned, whichever comes first.
list() {
  forge query 'status:open blocked:false path:!^80-Archived/ NOT tag:habit source:tasknotes' |
    jq -c --arg vault "$vault" '[.tasks[] | {id: (.stable_id // .id), title, priority, day: ([.due, .scheduled | values] | min // ""), path: "\($vault)/\(.file_path)"}]'
}

case "${1:-}" in
  list) list ;;
  add) forge add "$2" > /dev/null || trouble "Not added to the vault" "$2"; list ;;
  done) forge done "$2" > /dev/null || trouble "Not finished in the vault" "${3:-$2}"; list ;;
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
  *) sed -n '2,8p' "${BASH_SOURCE[0]}" >&2; exit 2 ;;
esac
