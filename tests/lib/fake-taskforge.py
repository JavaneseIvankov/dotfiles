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
verb, vault_flag, vault, dashes, words = sys.argv[1:6]
assert (vault_flag, dashes) == ("--vault", "--"), sys.argv
if verb == "query":
    json.dump({"ok": True, "tasks": tasks}, sys.stdout)
    sys.exit()
if os.path.exists(path + ".fail"):
    sys.exit("taskforge: could not write")
if verb == "add":
    tasks.append({"id": "long-id", "stable_id": f"new{len(tasks)}", "title": words, "priority": "none", "due": None, "scheduled": None,
                  "file_path": f"TaskNotes/Tasks/{words}.md"})
elif verb == "done":
    left = [task for task in tasks if task["stable_id"] != words]
    if len(left) == len(tasks):
        sys.exit("taskforge: not found")
    tasks = left
with open(path + ".new", "w") as file:
    json.dump(tasks, file)
os.replace(path + ".new", path)
print('{"ok": true}')
