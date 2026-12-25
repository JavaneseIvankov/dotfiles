#!/usr/bin/env python3
"""Stands in for taskforge: the tasks are in $TASKS_FILE, never in a real vault.

Knows only what scripts/tasks.sh uses. "fail" in $TASKS_FILE.fail makes writing fail.
"""
import json
import os
import sys

path = os.environ["TASKS_FILE"]
with open(path) as file:
    tasks = json.load(file)
verb, vault_flag, vault, *given, dashes, words = sys.argv[1:]
assert (vault_flag, dashes) == ("--vault", "--"), sys.argv
if verb == "query":
    def told(task):
        """A day and its time are two things in what the real one answers."""
        split = {name: (task.get(name) or "").partition("T") for name in ("due", "scheduled")}
        return {"status": "todo", **task, **{name: day or None for name, (day, _, _) in split.items()}, **{name + "_time": time or None for name, (_, _, time) in split.items()}}

    json.dump({"ok": True, "tasks": [told(task) for task in tasks if task.get("status", "todo") in ("todo", "in_progress")]}, sys.stdout)
    sys.exit()
if os.path.exists(path + ".fail"):
    sys.exit("taskforge: could not write")

task = None
if verb == "add":
    assert given and given.pop(0) == "--assign-id", "a task without an id of its own"
    task = {"id": "long-id", "stable_id": f"new{len(tasks)}", "title": words, "priority": "none", "due": None, "scheduled": None, "projects": [],
            "file_path": f"TaskNotes/Tasks/{words}.md"}
    tasks.append(task)
else:
    task = next((one for one in tasks if one["stable_id"] == words), None)
    if task is None:
        sys.exit("taskforge: not found")
while given:
    flag, equals, value = given.pop(0).partition("=")
    if not equals and not flag.startswith("--clear-"):
        value = given.pop(0)
    match verb, flag:
        case "edit", "--set-title":
            task["title"] = value
            task["file_path"] = f"TaskNotes/Tasks/{value}.md"
        case "edit", "--clear-due" | "--clear-scheduled" | "--clear-recurrence" | "--clear-duration":
            task[{"duration": "duration_minutes"}.get(flag[8:], flag[8:])] = None
        case "edit", "--set-priority" | "--recurrence":
            task[flag.split("-")[-1]] = value
        case "edit", "--add-tag" | "--add-context" | "--add-project" | "--remove-tag" | "--remove-context" | "--remove-project":
            _, _, does, what = flag.split("-")
            kept = task.setdefault(what + "s", [])
            value = f"[[{value}]]" if what == "project" else value
            kept.append(value) if does == "add" else kept.remove(value)
        case "add", "--project":
            task["projects"].append(f"[[{value}]]")
        case "add", "--tag" | "--context":
            task.setdefault(flag[2:] + "s", []).append(value)
        case "add", "--due" | "--scheduled" | "--priority" | "--recurrence":
            task[flag[2:]] = value
        case "edit", "--due" | "--set-scheduled":
            name = flag.split("-")[-1]
            time = (task.get(name) or "").partition("T")[2]
            # A day alone keeps the time, "T" at its end takes it away.
            task[name] = value.rstrip("T") if "T" in value or not time else f"{value}T{time}"
        case "edit", "--duration":
            task["duration_minutes"] = int(value)
        case "status", "--set":
            assert value in ("cancelled", "todo"), value
            task["status"] = value
        case _:
            sys.exit(f"taskforge: {verb} does not know {flag}")
if verb == "done":
    task["status"] = "done"
with open(path + ".new", "w") as file:
    json.dump(tasks, file)
os.replace(path + ".new", path)
json.dump({"ok": True, "task": task}, sys.stdout)
