#!/usr/bin/env python3
"""The helper that collects AI sessions, against made-up Orca and Claude data."""
import importlib.util, json, os, pathlib, tempfile, unittest

path = pathlib.Path(__file__).parent.parent / "quickshell/bin/ai-sessions.py"
spec = importlib.util.spec_from_file_location("ai_sessions", path)
ai = importlib.util.module_from_spec(spec)
spec.loader.exec_module(ai)


def agent(state, listed=True, **more):
    return {"orcaSessionId": state, "paneKey": "p", "agentType": "pi", "state": state, "stateStartedAt": 5,
            "conversationName": "chat", "activity": {"listed": listed, "unread": listed}, **more}


class Orca(unittest.TestCase):
    def test_states_and_cleared_chats(self):
        tree = {"displayName": "api", "repo": "r", "isActive": True, "worktreeId": "w",
                "agents": [agent("blocked"), agent("waiting"), agent("working"), agent("done"),
                           agent("done", listed=False), agent("something-new")]}
        got = ai.orca_sessions({"worktrees": [tree]})
        self.assertEqual([s["state"] for s in got], ["needs", "needs", "working", "done"])
        self.assertTrue(got[0]["active"] and got[3]["unread"])

    def test_generic_branch_names_show_the_repository(self):
        trees = [{"displayName": n, "repo": "dotfiles", "agents": [agent("working")]} for n in ("main", "fix-login")]
        self.assertEqual([s["name"] for s in ai.orca_sessions({"worktrees": trees})], ["dotfiles", "fix-login"])

    def test_orca_not_running(self):
        self.assertEqual(ai.orca_sessions(None), [])

    def test_long_messages_become_one_short_line(self):
        tree = {"displayName": "x", "agents": [agent("working", lastAssistantMessage="a\n b" * 200)]}
        detail = ai.orca_sessions({"worktrees": [tree]})[0]["detail"]
        self.assertTrue(len(detail) <= 160 and "\n" not in detail)


class Claude(unittest.TestCase):
    def test_only_living_terminal_sessions(self):
        me, start = os.getpid(), ai.stat_fields(os.getpid())[19]
        base = {"cwd": "/tmp/project", "name": "n", "statusUpdatedAt": 7, "entrypoint": "cli"}
        files = {
            "alive": {**base, "pid": me, "procStart": start, "status": "waiting"},
            "orca": {**base, "pid": me, "procStart": start, "status": "busy", "entrypoint": "orca"},
            "reused-pid": {**base, "pid": me, "procStart": "1", "status": "busy"},
            "gone": {**base, "pid": 2 ** 22 + 1, "procStart": "1", "status": "busy"},
        }
        with tempfile.TemporaryDirectory() as directory:
            for name, record in files.items():
                pathlib.Path(directory, f"{name}.json").write_text(json.dumps(record))
            pathlib.Path(directory, "half-written.json").write_text('{"pid": 1')
            got = ai.claude_sessions(ai.claude_records(directory))
        self.assertEqual([(s["name"], s["state"]) for s in got], [("project", "needs")])
        self.assertIn(os.getppid(), got[0]["pids"])


unittest.main()
