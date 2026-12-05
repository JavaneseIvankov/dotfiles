#!/usr/bin/env python3
"""Serve ub-proxy.pac on 127.0.0.1 for Chromium-based browsers.

Chromium ignores the GNOME/GSettings proxy config under niri (verified: both
manual SOCKS and automatic PAC via gsettings are skipped), and it rejects
file:// PAC URLs. Passing the PAC over localhost HTTP with --proxy-pac-url is
the only reliable path, so this tiny server keeps it available at all times.

Serves only /ub-proxy.pac from the directory this file lives in. Bound to
127.0.0.1, no caching, so a PAC edit takes effect on the browser's next fetch.
"""
import http.server
import os
import socketserver

PAC = os.path.join(os.path.dirname(os.path.abspath(__file__)), "ub-proxy.pac")
HOST = "127.0.0.1"
PORT = int(os.environ.get("UB_PAC_PORT", "8899"))


class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path.split("?", 1)[0] not in ("/ub-proxy.pac", "/"):
            self.send_error(404)
            return
        with open(PAC, "rb") as fh:
            body = fh.read()
        self.send_response(200)
        self.send_header("Content-Type", "application/x-ns-proxy-autoconfig")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


class Server(socketserver.TCPServer):
    allow_reuse_address = True


if __name__ == "__main__":
    with Server((HOST, PORT), Handler) as httpd:
        httpd.serve_forever()
