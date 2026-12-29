#!/usr/bin/env python3
"""AI sessions on this machine, from Orca and from ordinary terminals.

    ai-sessions.py           print all sessions as one JSON line, again on every change
    ai-sessions.py jump ID   show that session

Read-only: it never answers, approves or stops anything.
Every session: id, name, title, agent, state (needs | working | done), detail,
since (ms), unread, app, active, pids.
"""
import glob, json, os, shutil, signal, socket, subprocess, sys, time

ORCA_APP = "orca-ide"
ORCA_RUNTIME = os.path.expanduser("~/.config/orca/orca-runtime.json")
ORCA_SECONDS = 2
# Without the socket: one call of Orca's command line takes about 0.6 s of CPU.
ORCA_COMMAND_SECONDS = 20
CLAUDE_DIR = os.path.join(os.environ.get("CLAUDE_CONFIG_DIR") or os.path.expanduser("~/.claude"), "sessions")
ORCA_STATES = {"blocked": "needs", "waiting": "needs", "working": "working", "done": "done"}
CLAUDE_STATES = {"waiting": "needs", "busy": "working"}


def one_line(text, limit=160):
    return " ".join(str(text or "").split())[:limit]


class OrcaLink:
    """Orca's local socket, the one its own command line uses.

    The key in orca-runtime.json opens everything in Orca. It is read on connecting,
    goes only to that socket, and only to list sessions and to show one (METHODS). The socket is not a
    documented interface: when an update changes it, `broken` is set and the caller
    uses the command line instead.
    """
    METHODS = ("worktree.ps", "worktree.activate", "agentSession.reveal", "terminal.reveal",
               "session.tabs.list", "session.tabs.activate")

    def __init__(self, runtime=ORCA_RUNTIME):
        self.runtime, self.connection, self.key, self.broken = runtime, None, None, False

    def connect(self):
        with open(self.runtime) as file:
            runtime = json.load(file)
        endpoint = next(t["endpoint"] for t in runtime["transports"] if t["kind"] == "unix")
        self.key = runtime["authToken"]
        with socket.socket(socket.AF_UNIX) as connection:
            connection.settimeout(5)
            connection.connect(endpoint)
            self.connection = connection.makefile("rwb")  # keeps it open

    def close(self):
        if self.connection:
            try:
                self.connection.close()
            except OSError:
                pass
        self.connection = None

    def call(self, method, params):
        """The result, or None when Orca is not running or refuses."""
        assert method in self.METHODS
        for fresh in (self.connection is None, True):
            try:
                if fresh:
                    self.close()
                    self.connect()
                self.connection.write(json.dumps(
                    {"id": method, "authToken": self.key, "method": method, "params": params}).encode() + b"\n")
                self.connection.flush()
                while line := self.connection.readline():
                    answer = json.loads(line)
                    if answer.get("id") == method:
                        self.broken = not answer.get("ok")
                        return answer.get("result") if answer.get("ok") else None
            except (FileNotFoundError, ConnectionRefusedError):
                self.close()
                self.broken = False
                return None  # not running
            except OSError:
                pass  # Orca restarted, or is stuck
            except (ValueError, KeyError, StopIteration, TypeError, AttributeError):
                break  # not the format we know
        self.close()
        self.broken = True
        return None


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
                # Only shown while waiting; otherwise it changes with every message.
                "detail": one_line(agent.get("lastAssistantMessage")) if state == "needs" else "",
                "since": agent.get("stateStartedAt") or agent.get("updatedAt") or 0,
                "unread": bool(activity.get("unread")),
                "app": ORCA_APP,
                "active": bool(tree.get("isActive")),
                "pids": [],
                "worktree": tree.get("worktreeId"),
                "pane": agent.get("paneKey"),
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


def show_in_orca(link, wanted, wait=3):
    """Whether Orca now shows this session.

    Orca answers "ok" but ignores a request for a chat in a workspace that is not on
    screen, so the workspace comes first, and the chat only once it is there.
    """
    def session():
        return next((s for s in orca_sessions(link.call("worktree.ps", {})) if s["id"] == wanted), None)

    def tabs():
        return (link.call("session.tabs.list", {"worktree": place}) or {}).get("tabs", [])

    found = session()
    if not found:
        return False
    place = f"id:{found['worktree']}"
    if not found["active"]:
        if found["worktree"].startswith("folder:"):
            # worktree.activate refuses folders. Despite its name, terminal.reveal brings
            # the workspace of any tab forward; a closed chat first needs its tab again.
            if not tabs():
                link.call("agentSession.reveal", {"sessionId": wanted.removeprefix("orca:")})
            there = tabs()
            answer = there and link.call("terminal.reveal", {"worktreeId": found["worktree"], "tabId": there[0]["id"]})
            if not (answer or {}).get("reveal", {}).get("navigated"):
                # Showing a file or page in it opens it too, when there is one.
                other = next((t for t in there if t["type"] not in ("agent-session", "terminal")), None)
                if not other:
                    return False
                link.call("session.tabs.activate", {"worktree": place, "tabId": other["id"]})
        else:
            link.call("worktree.activate", {"worktree": place})
        end = time.monotonic() + wait
        while not (session() or found)["active"]:
            if time.monotonic() > end:
                return False
            time.sleep(0.05)
    chat = wanted.removeprefix("orca:")
    for reopen in (False, True):
        if reopen:  # its tab was closed
            link.call("agentSession.reveal", {"sessionId": chat})
        for tab in tabs():
            if tab.get("sessionId") == chat or f"{tab.get('parentTabId')}:{tab.get('leafId')}" == found["pane"]:
                return bool(link.call("session.tabs.activate", {"worktree": place, "tabId": tab["id"]}))
    return False


def jump(wanted):
    if wanted.startswith("orca:"):
        for window in windows():
            if window["app_id"] == ORCA_APP:
                focus(window)
                break
        if show_in_orca(OrcaLink(), wanted):
            return
        # The socket changed, or it refuses: go as near as possible.
        for session in orca_sessions(orca("worktree", "ps")):
            if session["id"] == wanted and session["worktree"]:
                if not orca("worktree", "activate", "--worktree", f"id:{session['worktree']}"):
                    subprocess.run(["notify-send", "--transient", "--hint=boolean:swaync-bypass-dnd:true", "-a", "AI sessions", f"Orca cannot open {session['name']} from here",
                                    "Pick it in Orca's own sidebar."])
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
    link, printed, orca_seen, due = OrcaLink(), None, [], 0
    while True:
        records = claude_records()
        now = time.monotonic()
        if now >= due:
            found = link.call("worktree.ps", {})
            due = now + ORCA_SECONDS
            if link.broken:
                found = orca("worktree", "ps")
                due = now + ORCA_COMMAND_SECONDS
            orca_seen = orca_sessions(found)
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
