#!/usr/bin/env python3
"""scripts/dictation-mouse with made-up instances: no mouse, no microphone."""
import importlib.machinery, importlib.util, os, pathlib, re, stat, sys, tempfile, unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent
TMP = tempfile.TemporaryDirectory()
os.environ["XDG_RUNTIME_DIR"] = TMP.name
try:
    import evdev
except ImportError:
    print("skipped: python3-evdev is not installed")
    raise SystemExit(0)
loader = importlib.machinery.SourceFileLoader("dictation_mouse", str(ROOT / "scripts/dictation-mouse"))
loader_spec = importlib.util.spec_from_loader("dictation_mouse", loader)
mouse = importlib.util.module_from_spec(loader_spec)
sys.dont_write_bytecode = True
loader.exec_module(mouse)
FORWARD, BACK = mouse.ecodes.BTN_EXTRA, mouse.ecodes.BTN_SIDE


class Buttons(unittest.TestCase):
    def setUp(self):
        self.sent, self.live = [], set()
        mouse.notify = lambda message: self.sent.append("notice")
        mouse.recording = lambda folder: os.path.basename(folder) in self.live
        mouse.send = self.send

    def send(self, folder, command):
        name = os.path.basename(folder)
        self.sent.append(f"{name} {command}")
        (self.live.add if command == "start" else self.live.discard)(name)

    def tap(self, button):
        button.press()
        button.release()

    def test_two_instances(self):
        buttons = mouse.make_buttons(False)
        self.tap(buttons[FORWARD])
        self.tap(buttons[BACK])  # refused: the other one records
        self.tap(buttons[FORWARD])
        self.tap(buttons[BACK])
        self.assertEqual(self.sent, ["hyprwhspr-id start", "notice", "hyprwhspr-id stop", "hyprwhspr start"])

    def test_one_instance_answers_to_both(self):
        buttons = mouse.make_buttons(True)
        self.tap(buttons[FORWARD])
        self.tap(buttons[BACK])
        self.assertEqual(self.sent, ["hyprwhspr start", "hyprwhspr stop"])

    def test_holding_is_push_to_talk(self):
        button = mouse.make_buttons(True)[FORWARD]
        button.press()
        button.down_at -= 1
        button.release()
        self.assertEqual(self.sent, ["hyprwhspr start", "hyprwhspr stop"])

    def test_only_a_clear_answer_means_one_instance(self):
        with tempfile.TemporaryDirectory() as folder:
            tool = pathlib.Path(folder, "systemctl")
            before = os.environ["PATH"]
            try:
                for answer, single in (("echo not-found", True), ("echo loaded", False), ("exit 1", False)):
                    tool.write_text(f"#!/bin/sh\n{answer}\n")
                    tool.chmod(tool.stat().st_mode | stat.S_IXUSR)
                    os.environ["PATH"] = f"{folder}:{before}"
                    self.assertIs(mouse.single_instance(), single, answer)
            finally:
                os.environ["PATH"] = before

    def test_the_chord_is_listened_to(self):
        name = re.search(r'linux-output-device-name "(.+)"', (ROOT / "kanata/mouse-chord.kbd").read_text())[1]
        self.assertNotIn(name, mouse.SKIP_NAMES)
        self.assertIn("kanata", mouse.SKIP_NAMES)


unittest.main()
