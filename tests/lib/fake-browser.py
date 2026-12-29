#!/usr/bin/env python3
"""Runs a command with a made-up browser on port 9222 of a network of its own, so that
fuzzel-utils finds tabs but never those of a real browser. Shown tabs are written to
$COMMAND_LOG.   unshare -rn fake-browser.py fuzzel-utils switch"""
import http.server, json, os, subprocess, sys, threading

TABS = [("1", "Quickshell documentation", "https://quickshell.example/docs"), ("2", "Release checklist", "https://wiki.example/release"),
        ("3", "Pull request 42: calmer picker", "https://git.example/pull/42")]


class Browser(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path.startswith("/json/activate/"):
            with open(os.environ["COMMAND_LOG"], "a") as file:
                file.write(f"tab {self.path.split('/')[-1]}\n")
        self.send_response(200)
        self.end_headers()
        self.wfile.write(json.dumps([{"id": i, "title": t, "url": u, "type": "page"} for i, t, u in TABS]).encode())

    def log_message(self, *args):
        pass


subprocess.run(["ip", "link", "set", "lo", "up"], check=True)
server = http.server.ThreadingHTTPServer(("127.0.0.1", 9222), Browser)
threading.Thread(target=server.serve_forever, daemon=True).start()
sys.exit(subprocess.run(sys.argv[1:]).returncode)
