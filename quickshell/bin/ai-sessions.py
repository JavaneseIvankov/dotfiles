#!/usr/bin/env python3
"""AI sessions on this machine, from Orca and from ordinary terminals.

    ai-sessions.py           print all sessions as one JSON line, again on every change
    ai-sessions.py jump ID   show that session

Read-only: it never answers, approves or stops anything.
Every session: id, name, title, agent, state (needs | working | done), detail,
since (ms), unread, app, active, pids.
"""
import glob, json, os, shutil, signal, subprocess, sys, time

ORCA_APP = "orca-ide"
# One call costs Orca's command line about 0.6 s of CPU, so not too often.
ORCA_SECONDS = float(os.environ.get("AI_SESSIONS_ORCA_SECONDS", "20"))
CLAUDE_DIR = os.path.join(os.environ.get("CLAUDE_CONFIG_DIR") or os.path.expanduser("~/.claude"), "sessions")
ORCA_STATES = {"blocked": "needs", "waiting": "needs", "working": "working", "done": "done"}
CLAUDE_STATES = {"waiting": "needs", "busy": "working"}


def one_line(text, limit=160):
    return " ".join(str(text or "").split())[:limit]


def orca(*args):
    command = shutil.which("orca-ide") or "/opt/Orca/resources/bin/orca-ide"
    try:
        out = subprocess.run([command, *args, "--json"], capture_output=True, text=True, timeout=15).stdout
        answer = json.loads(out)
    except (OSError, ValueError, subprocess.TimeoutExpired):
        return None
    return answer.get("result") if answer.get("ok") else None


def orca_sessions(result):
    """What Orca itself still shows: finished chats it has cleared are left out."""
    sessions = []
    for tree in (result or {}).get("worktrees", []):
        name = tree.get("displayName") or ""
        if name in ("main", "master", "dev", "") and tree.get("repo"):
            name = tree["repo"]
        for agent in tree.get("agents", []):
            state = ORCA_STATES.get(agent.get("state"))
            activity = agent.get("activity") or {}
            if not state or (state == "done" and not activity.get("listed")):
                continue
            sessions.append({
                "id": f"orca:{agent.get('orcaSessionId') or agent['paneKey']}",
                "name": name,
                "title": one_line(activity.get("title") or agent.get("conversationName") or agent.get("prompt")),
                "agent": agent.get("agentType") or "",
                "state": state,
                "detail": one_line(agent.get("lastAssistantMessage")),
                "since": agent.get("stateStartedAt") or agent.get("updatedAt") or 0,
                "unread": bool(activity.get("unread")),
                "app": ORCA_APP,
                "active": bool(tree.get("isActive")),
                "pids": [],
                "worktree": tree.get("worktreeId"),
            })
    return sessions


def stat_fields(pid):
    with open(f"/proc/{pid}/stat") as file:
        return file.read().rpartition(")")[2].split()


def ancestors(pid):
    """Parents of a process, nearest first: one of them owns the window."""
    found = []
    try:
        while pid > 1:
            pid = int(stat_fields(pid)[1])
            found.append(pid)
    except (OSError, ValueError, IndexError):
        pass
    return found


def claude_records(directory=CLAUDE_DIR):
    """Claude Code keeps one small file per running session."""
    records = []
    for path in glob.glob(os.path.join(directory, "*.json")):
        try:
            with open(path) as file:
                record = json.load(file)
            # Pids are reused; the start time tells whether it is still that process.
            if stat_fields(record["pid"])[19] == str(record["procStart"]):
                records.append(record)
        except (OSError, ValueError, KeyError, IndexError, TypeError):
            continue
    return sorted(records, key=lambda record: record["pid"])


def claude_sessions(records):
    return [{
        "id": f"claude:{record['pid']}",
        "name": "~" if record.get("cwd") == os.path.expanduser("~") else os.path.basename(record.get("cwd") or "/"),
        "title": one_line(record.get("name")),
        "agent": "claude",
        "state": CLAUDE_STATES.get(record.get("status"), "done"),
        "detail": "",
        "since": record.get("statusUpdatedAt") or record.get("startedAt") or 0,
        "unread": False,
        "app": "",
        "active": False,
        "pids": ancestors(record["pid"]),
    } for record in records if record.get("entrypoint") != "orca"]


def windows():
    out = subprocess.run(["niri", "msg", "-j", "windows"], capture_output=True, text=True, timeout=5).stdout
    return json.loads(out or "[]")


def focus(window):
    subprocess.run(["niri", "msg", "action", "focus-window", "--id", str(window["id"])], timeout=5)


def jump(wanted):
    if wanted.startswith("orca:"):
        for window in windows():
            if window["app_id"] == ORCA_APP:
                focus(window)
                break
        for session in orca_sessions(orca("worktree", "ps")):
            if session["id"] == wanted and session["worktree"]:
                orca("worktree", "activate", "--worktree", f"id:{session['worktree']}")
        return
    for session in claude_sessions(claude_records()):
        if session["id"] == wanted:
            for window in windows():
                if window["pid"] in session["pids"]:
                    return focus(window)
            # No window of its own: it lives in the hidden drop-down terminal.
            subprocess.Popen(["kitten", "quick-access-terminal"], start_new_session=True)


def watch():
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    printed, orca_seen, marks, last, due = None, [], None, 0, 0
    while True:
        records = claude_records()
        # Orca's Claude chats also have a file, so a change there is worth asking about.
        now, seen = time.monotonic(), [(r["pid"], r.get("status")) for r in records if r.get("entrypoint") == "orca"]
        if seen != marks:
            marks, due = seen, min(due, max(now, last + 2))
        if now >= due:
            orca_seen = orca_sessions(orca("worktree", "ps"))
            last = time.monotonic()
            due = last + ORCA_SECONDS
        line = json.dumps(orca_seen + claude_sessions(records), ensure_ascii=False)
        if line != printed:
            print(line, flush=True)
            printed = line
        time.sleep(1)


if __name__ == "__main__":
    try:
        if len(sys.argv) == 3 and sys.argv[1] == "jump":
            jump(sys.argv[2])
        elif len(sys.argv) == 1:
            watch()
        else:
            sys.exit(__doc__)
    except (BrokenPipeError, KeyboardInterrupt):
        pass
