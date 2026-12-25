#!/usr/bin/env python3
"""The thumbs of kanata/kanata.kbd, with the real kanata and a keyboard that is made up.

What comes out is taken before the desktop sees it, and the real keyboard is not named in the
config used here, so nothing is typed anywhere. Skipped where kanata or /dev/uinput is missing.
"""
import os
import pathlib
import re
import select
import shutil
import subprocess
import tempfile
import time
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent
CONFIG = pathlib.Path(os.environ.get("KANATA_CONFIG", ROOT / "kanata/kanata.kbd"))
KANATA = os.environ.get("KANATA") or shutil.which("kanata") or os.path.expanduser("~/.local/bin/kanata")
try:
    import evdev
    from evdev import ecodes as e
    assert os.access(KANATA, os.X_OK) and os.access("/dev/uinput", os.W_OK)
except (ImportError, AssertionError):
    evdev = None

HELD = 0.26  # longer than the 200 ms in which two keys count as pressed together


@unittest.skipUnless(evdev, "needs kanata, python3-evdev and /dev/uinput")
class Thumbs(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        name = f"kanata test {os.getpid()}"
        keys = [code for code in e.keys if code < e.KEY_MICMUTE]
        cls.board = evdev.UInput({e.EV_KEY: keys}, name=f"{name} in")
        cls.addClassCleanup(cls.board.close)
        text, found = re.subn(r"linux-dev-names-include \([^)]*\)", f'linux-dev-names-include ("{name} in")\n  linux-output-device-name "{name} out"', CONFIG.read_text())
        assert found == 1
        file = tempfile.NamedTemporaryFile("w", suffix=".kbd")
        cls.addClassCleanup(file.close)
        file.write(text)
        file.flush()
        cls.kanata = subprocess.Popen([KANATA, "--nodelay", "-c", file.name], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        cls.addClassCleanup(cls.kanata.wait)
        cls.addClassCleanup(cls.kanata.kill)
        cls.out = cls.until(lambda: next((d for d in map(evdev.InputDevice, evdev.list_devices()) if d.name == f"{name} out"), None))
        cls.out.grab()
        cls.until(cls.taken)
        time.sleep(0.2)

    @staticmethod
    def until(ready):
        for _ in range(100):
            if found := ready():
                return found
            time.sleep(0.05)
        raise AssertionError("kanata did not start")

    @classmethod
    def taken(cls):
        try:
            cls.board.device.grab()
        except OSError:
            return True
        cls.board.device.ungrab()
        return False

    def key(self, name, down):
        self.assertIsNone(self.kanata.poll(), "kanata stopped")
        self.board.write(e.EV_KEY, e.ecodes[f"KEY_{name.upper()}"], down)
        self.board.syn()

    def types(self, steps):
        """ "+a" presses, "-a" lets go, "a" does both, "." waits. Returns each key with what is held."""
        for step in steps.split():
            if step == ".":
                time.sleep(HELD)
            elif step[0] in "+-":
                self.key(step[1:], step[0] == "+")
                time.sleep(0.03)
            else:
                self.key(step, 1)
                time.sleep(0.04)
                self.key(step, 0)
                time.sleep(0.03)
        time.sleep(HELD)
        held, said = [], []
        while select.select([self.out], [], [], 0)[0]:
            for event in self.out.read():
                if event.type != e.EV_KEY or event.value == 2:
                    continue
                name = e.keys[event.code]
                name = (name if isinstance(name, str) else name[0])[4:].lower()
                name = {"leftalt": "alt", "rightalt": "alt", "leftctrl": "ctrl", "leftmeta": "super", "leftshift": "shift", "rightshift": "shift"}.get(name, name)
                if name not in ("alt", "ctrl", "super", "shift"):
                    if event.value:
                        said.append("+".join(sorted(held) + [name]))
                elif event.value:
                    held.append(name)
                else:
                    held.remove(name)
        self.assertEqual(held, [], f"still held after {steps}")
        return " ".join(said)

    def check(self, *cases):
        for steps, expected in cases:
            with self.subTest(steps):
                self.assertEqual(self.types(steps), expected)

    # Left Alt is Shift, Right Alt is Super. Whichever comes first, both mean the same.
    def test_both(self):
        for press in ("+leftalt +rightalt .", "+rightalt +leftalt .", "+leftalt . +rightalt .", "+rightalt . +leftalt ."):
            for let_go in ("-leftalt -rightalt", "-rightalt -leftalt"):
                self.check((f"{press} d e x h 3 {let_go}", "alt+d alt+e alt+x alt+h alt+3"), (f"{press} u o p s a {let_go}", "ctrl+z backspace ctrl+backspace super+enter alt+ctrl+super+a"))

    def test_one(self):
        self.check(("+leftalt . e space -leftalt", "shift+e enter"), ("+rightalt . e j -rightalt", "super+e super+j"), ("+rightalt . o p -rightalt", "backspace ctrl+backspace"),
                   ("+leftshift +rightalt . o -rightalt -leftshift", "shift+super+o"), ("+leftmeta h -leftmeta", "alt+h"), ("a j capslock", "a j esc"))

    # A capital and then quickly $MOD + j: the thumbs overlap for a moment.
    def test_overlap(self):
        self.check(("+leftalt . e +rightalt -leftalt j 1 -rightalt", "shift+e super+j super+1"), ("+rightalt . j +leftalt -rightalt e -leftalt", "super+j shift+e"))

    # The way out that kanata has itself, on the keys as they are printed.
    def test_way_out(self):
        for name in ("leftctrl", "space", "esc"):
            self.key(name, 1)
        self.kanata.wait(3)
        for name in ("leftctrl", "space", "esc"):
            self.board.write(e.EV_KEY, e.ecodes[f"KEY_{name.upper()}"], 0)
        self.board.syn()
        self.assertTrue(self.board.device.grab() is None, "the keyboard is still taken")


if __name__ == "__main__":
    unittest.main()
