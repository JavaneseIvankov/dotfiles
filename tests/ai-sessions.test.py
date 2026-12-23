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

    def test_only_reads_and_shows(self):
        with self.assertRaises(AssertionError):
            self.link.call("agentSession.respondToApproval", {})


class FakeOrca:
    """Behaves as Orca does: it says ok to a chat of a hidden workspace and does nothing."""
    def __init__(self, shown, tabs, reveals=True):
        self.shown, self.tabs, self.chat, self.late, self.reveals = shown, tabs, {}, 0, reveals

    def call(self, method, params):
        place = params.get("worktree", "").removeprefix("id:")
        if method == "worktree.ps":
            self.late -= 1
            return {"worktrees": [{"displayName": w, "worktreeId": w, "isActive": w == self.shown and self.late < 0,
                                   "agents": [agent("working", orcaSessionId=s) for s in ids]}
                                  for w, ids in (("a", ["a1", "a2"]), ("b", ["b1", "b2"]), ("folder:f", ["f1"]))]}
        if method == "worktree.activate":
            if place.startswith("folder:"):
                return None
            self.shown, self.late = place, 2
        if method == "terminal.reveal":
            if not self.reveals or "leafId" in params:  # an older Orca; an empty leafId is refused
                return None
            self.shown, self.late = params["worktreeId"], 2
            return {"reveal": {"navigated": True}}
        if method == "agentSession.reveal":
            self.tabs[params["sessionId"][0]].append(params["sessionId"])
        if method == "session.tabs.list":
            return {"tabs": [{"id": t, "type": "browser"} if t == "page" else
                             {"id": f"tab-{t}", "type": "agent-session", "sessionId": t}
                             for t in self.tabs[place[-1]]]}
        if method == "session.tabs.activate":
            if params["tabId"] == "page":
                self.shown = place
            elif place == self.shown and self.late < 0:
                self.chat[place] = params["tabId"]
        return {"ok": True}


class Show(unittest.TestCase):
    def check(self, wanted, place, reveals=True, **tabs):
        orca = FakeOrca("a", {"a": ["a1", "a2"], "b": ["b1", "b2"], "f": ["f1", "page"], **tabs}, reveals)
        shown = ai.show_in_orca(orca, f"orca:{wanted}", wait=0.5)
        if shown:
            self.assertEqual((orca.shown, orca.chat.get(place)), (place, f"tab-{wanted}"))
        return shown

    def test_another_chat_in_the_same_workspace(self):
        self.assertTrue(self.check("a2", "a"))

    def test_a_chat_in_another_workspace(self):
        self.assertTrue(self.check("b2", "b"))

    def test_a_chat_whose_tab_was_closed(self):
        self.assertTrue(self.check("b2", "b", b=["b1"]))

    def test_a_folder(self):
        self.assertTrue(self.check("f1", "folder:f"))
        self.assertTrue(self.check("f1", "folder:f", f=["f1"]), "with only this chat in it")
        self.assertTrue(self.check("f1", "folder:f", f=[]), "with its tab closed")
        self.assertTrue(self.check("f1", "folder:f", reveals=False), "an older Orca, by the page in it")

    def test_says_so_when_it_cannot(self):
        self.assertFalse(self.check("f1", "folder:f", reveals=False, f=["f1"]))
        self.assertFalse(self.check("gone", "a"))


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
