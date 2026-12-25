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
    json.dump({"ok": True, "tasks": [task for task in tasks if task.get("status", "todo") == "todo"]}, sys.stdout)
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
for flag, value in zip(given[::2], given[1::2], strict=True):
    match verb, flag:
        case "add", "--project":
            task["projects"].append(f"[[{value}]]")
        case ("add", "--due" | "--scheduled" | "--priority" | "--recurrence" | "--tag" | "--context") | ("edit", "--due"):
            task[flag[2:]] = value
        case "edit", "--set-scheduled":
            task["scheduled"] = value
        case "edit", "--duration":
            task["duration_minutes"] = int(value)
        case "status", "--set":
            assert value == "cancelled", value
            task["status"] = value
        case _:
            sys.exit(f"taskforge: {verb} does not know {flag}")
if verb == "done":
    tasks.remove(task)
with open(path + ".new", "w") as file:
    json.dump(tasks, file)
os.replace(path + ".new", path)
json.dump({"ok": True, "task": task}, sys.stdout)
