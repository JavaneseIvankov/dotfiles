#!/usr/bin/env python3
"""How long from starting what a shortcut starts until the shell has the message.

    key-latency.py                       every key of scripts/shell-key
    key-latency.py scripts/menus.sh apps any other command, to compare

A stand-in takes the place of the shell, on a socket in a folder of its own: nothing opens
on the desktop. It gives the answer that ends every command at once.
"""
import json
import os
import pathlib
import socket
import statistics
import subprocess
import sys
import tempfile
import time

ROUNDS = 25
KEYS = ["apps", "focus", "switch", "cliphist", "park", "leader", "sidebar", "waiting"]
repo = pathlib.Path(__file__).resolve().parents[4]
commands = [sys.argv[1:]] if len(sys.argv) > 1 else [[str(repo / "scripts/shell-key"), key] for key in KEYS]

with tempfile.TemporaryDirectory() as folder:
    state = pathlib.Path(folder, "state/dotfiles-shell")
    state.mkdir(parents=True)
    (state / "menus").write_text("quickshell\n")
    env = dict(os.environ, XDG_RUNTIME_DIR=folder, XDG_STATE_HOME=f"{folder}/state")
    shell = socket.socket(socket.AF_UNIX)
    shell.bind(f"{folder}/dotfiles-menus.sock")
    shell.listen(5)
    shell.settimeout(3)
    for command in commands:
        took = []
        for _ in range(ROUNDS):
            started = time.perf_counter()
            process = subprocess.Popen(command, env=env, stdin=subprocess.DEVNULL)
            try:
                connection, _address = shell.accept()
            except TimeoutError:
                process.kill()
                sys.exit(f"{' '.join(command)}: nothing arrived in 3 s")
            with connection, connection.makefile("rb") as lines:
                asked = json.loads(lines.readline())
                took.append((time.perf_counter() - started) * 1000)
                answer = {"ok": True, "closed": True, "focus": True, asked["op"]: True}
                connection.sendall(json.dumps(answer, separators=(",", ":")).encode() + b"\n")
            process.wait()
            time.sleep(0.02)
        name = " ".join([pathlib.Path(command[0]).name, *command[1:]])
        print(f"{name:24} median {statistics.median(took):5.1f} ms, worst {max(took):5.1f}")
