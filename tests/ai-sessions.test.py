#!/usr/bin/env python3
"""The helper that collects AI sessions, against made-up Orca and Claude data."""
import importlib.util, json, os, pathlib, socket, tempfile, threading, unittest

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
        tree = {"displayName": "x", "agents": [agent("waiting", lastAssistantMessage="a\n b" * 200)]}
        detail = ai.orca_sessions({"worktrees": [tree]})[0]["detail"]
        self.assertTrue(len(detail) <= 160 and "\n" not in detail)


class Socket(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.path, self.runtime = f"{directory.name}/s", f"{directory.name}/runtime.json"
        pathlib.Path(self.runtime).write_text(json.dumps(
            {"authToken": "key", "transports": [{"kind": "unix", "endpoint": self.path}]}))
        self.link, self.got = ai.OrcaLink(self.runtime), []
        self.addCleanup(self.link.close)

    def serve(self, *connections):
        """Each connection is a list of replies; it is closed after the last one."""
        server = socket.socket(socket.AF_UNIX)
        server.bind(self.path)
        server.listen()

        def run():
            for replies in connections:
                peer = server.accept()[0]
                with peer, peer.makefile("rwb") as stream:
                    for reply in replies:
                        self.got.append(json.loads(stream.readline()))
                        stream.write(reply)
                        stream.flush()
            server.close()
        thread = threading.Thread(target=run)
        thread.start()
        self.addCleanup(thread.join)

    OK = b'{"id": "worktree.ps", "ok": true, "result": {"worktrees": []}}\n'

    def test_answer_after_unrelated_frames(self):
        self.serve([b'{"_keepalive": true}\n' + self.OK])
        self.assertEqual(self.link.call("worktree.ps", {}), {"worktrees": []})
        self.assertEqual((self.got[0]["authToken"], self.link.broken), ("key", False))

    def test_reconnects_when_orca_restarted(self):
        self.serve([self.OK], [self.OK])
        for _ in range(2):
            self.assertEqual(self.link.call("worktree.ps", {}), {"worktrees": []})

    def test_refusal_and_unknown_format_ask_for_the_command_line(self):
        for reply in (b'{"id": "worktree.ps", "ok": false, "error": {"code": "unauthorized"}}\n', b"hello\n"):
            with self.subTest(reply=reply):
                self.setUp()
                self.serve([reply])
                self.assertIsNone(self.link.call("worktree.ps", {}))
                self.assertTrue(self.link.broken)

    def test_not_running_is_not_broken(self):
        self.assertIsNone(self.link.call("worktree.ps", {}))
        self.assertFalse(self.link.broken)
        os.unlink(self.runtime)
        self.assertIsNone(self.link.call("worktree.ps", {}))
        self.assertFalse(self.link.broken)

    def test_only_reads_and_reveals(self):
        with self.assertRaises(AssertionError):
            self.link.call("agentSession.respondToApproval", {})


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
