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
#   tasks.sh track ID [add START END | drop START]…
#                          when it was worked on, in the note: "timeEntries", as TaskNotes
#                          has them. Nothing else in the note changes, and twice is once
#   tasks.sh open PATH     show a note in Obsidian
#   tasks.sh park TEXT     keep a thought as a note in 20-Inbox, tagged "parked"
#   tasks.sh parked        those not dealt with yet, the newest first, one line of JSON
#
# What changes a task answers with the list again. Words after an ID are only for the
# message when it fails. "track" answers nothing and shows no message. With --projects first the answer is { tasks, projects }; an older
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

# The list as it should be, without indentation, from the note and the changes. Fails with 3
# when nothing would change, and 4 when it is written in a way this does not know.
entries() {
  python3 -I -c '
import re, sys

path, *words = sys.argv[1:]
add, drop = [], set()
while words:
    if words.pop(0) == "add":
        add.append((words.pop(0), words.pop(0)))
    else:
        drop.add(words.pop(0))
with open(path, encoding="utf-8", newline="") as note:
    lines = note.read().replace("\r\n", "\n").split("\n")
end = lines.index("---", 1) if lines[0] == "---" and "---" in lines[1:] else sys.exit(4)
at = next((i for i in range(1, end) if lines[i].startswith("timeEntries:")), None)
items = []
if at is not None:
    if lines[at].partition(":")[2].strip() not in ("", "[]", "null"):
        sys.exit(4)
    block = []
    for line in lines[at + 1:end]:
        if line.strip() and not line.startswith((" ", "-")):
            break
        block.append(line)
    while block and not block[-1].strip():
        block.pop()
    while block and not block[0].strip():
        block.pop(0)
    indent = len(block[0]) - len(block[0].lstrip()) if block else 0
    for line in block:
        if line[indent:].startswith("- "):
            items.append([])
        elif not items or line.strip() and line[:indent].strip():
            sys.exit(4)
        items[-1].append(line[indent:])
def start(item):
    found = re.search(r"^(?:- |  )startTime: *[\"\x27]?([^\"\x27\s]+)", "\n".join(item), re.M)
    return found and found[1]
kept = [item for item in items if start(item) not in drop]
known = {start(item) for item in kept}
kept += [[f"- startTime: {since}", f"  endTime: {until}", "  description: Now panel"] for since, until in add if since not in known]
if kept == items:
    sys.exit(3)
print("\n".join("\n".join(item) for item in kept))
' "$@"
}

track() {
  local id="$1" task path digest list code=0
  shift
  task="$(forge show "$id")" || code=$?
  ((code != 66)) || return 0 # a task that is gone has nowhere to keep it
  ((code == 0)) && path="$(jq -er '.task.file_path' <<< "$task")" || return 1
  for _ in 1 2 3; do
    # Read before the note is: what changes after this is not written over.
    digest="$(forge read-note "$path" | jq -er '[.. | objects | .content_digest // empty][0]')" || return 1
    code=0; list="$(entries "$vault/$path" "$@")" || code=$?
    case "$code" in 0) ;; 3) return 0 ;; *) echo "tasks: timeEntries of $id cannot be read" >&2; return 1 ;; esac
    if [[ -n "$list" ]]; then forge patch-note-frontmatter "$path" --key timeEntries --op set --raw-yaml "$list" --expected-digest "$digest" > /dev/null && return
    else forge patch-note-frontmatter "$path" --key timeEntries --op remove --expected-digest "$digest" > /dev/null && return; fi
  done
  return 1
}

# A thought is the first line of its note. One whose item_status is no longer "unprocessed"
# was dealt with; one from before the tag is known by its source.
parked() {
  python3 -I -c '
import json, os, re, sys

inbox, found = sys.argv[1], []
for entry in os.scandir(inbox) if os.path.isdir(inbox) else []:
    if not entry.name.endswith(".md") or not entry.is_file():
        continue
    try:
        with open(entry.path, encoding="utf-8", errors="replace") as note:
            parts = re.match(r"---\n(.*?)\n---(?:\n|$)(.*)", note.read(), re.S)
            modified = os.fstat(note.fileno()).st_mtime
    except (FileNotFoundError, PermissionError):
        continue
    if not parts:
        continue
    head, body = parts.groups()

    def value(key):
        line = re.search(r"^" + key + r":[ \t]*(.*)$", head, re.M)
        return line[1].strip().strip("\x27\"") if line else ""

    tags = value("tags").strip("[]").split(",")
    block = re.search(r"^tags:[ \t]*\n((?:[ \t]*-[ \t]+[^\n]+(?:\n|$))*)", head, re.M)
    if block:
        tags = re.findall(r"^[ \t]*-[ \t]+(.+)$", block[1], re.M)
    tagged = any(tag.strip().strip("\x27\"") == "parked" for tag in tags)
    if not tagged and value("source") != "Parked from the desktop":
        continue
    if value("item_status") not in ("", "unprocessed"):
        continue

    title = next((line.strip() for line in body.splitlines() if line.strip()), entry.name[:-3])
    day = value("date_captured")
    found.append((day, modified, {"title": title[:200], "path": entry.path, "day": day}))
found.sort(key=lambda one: one[:2], reverse=True)
print(json.dumps([one[2] for one in found]))
' "$vault/20-Inbox"
}

wide=0
if [[ "${1:-}" == --projects ]]; then wide=1; shift; fi
case "${1:-}" in
  list) list ;;
  parked) parked ;;
  add) add "${@:2}" || trouble "Not added to the vault" "$2"; list ;;
  done) forge done "$2" > /dev/null || trouble "Not finished in the vault" "${3:-$2}"; list ;;
  drop) forge status "$2" --set cancelled > /dev/null || trouble "Not cancelled in the vault" "${3:-$2}"; list ;;
  move) forge edit "$2" "$([[ "$4" == due ]] && echo --due || echo --set-scheduled)" "$3" > /dev/null || trouble "Not moved in the vault" "${5:-$2}"; list ;;
  edit) forge edit "$2" "${@:4}" > /dev/null || trouble "Not changed in the vault" "$3"; list ;;
  reset) forge status "$2" --set todo > /dev/null || trouble "Not opened again in the vault" "${3:-$2}"; list ;;
  track) track "${@:2}" ;;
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
      if (set -o noclobber; printf -- '---\ntype: inbox\nitem_status: unprocessed\ndate_captured: %s\nsource: "Parked from the desktop"\ntags:\n  - inbox\n  - parked\n---\n\n%s\n' "$(date +%F)" "$text" > "$file") 2>/dev/null; then break; fi
      [[ -e "$file" ]] || trouble "Not parked" "$text"
      file="$inbox/$name $n.md"
    done
    ;;
  *) sed -n '2,26p' "${BASH_SOURCE[0]}" >&2; exit 2 ;;
esac
