#!/usr/bin/env python3
"""notice.py FILE PORT HEALTH_PATH: serves one page on every path while the app isn't running.

A page about something only the owner can fix answers 200, so Railway's health check passes and
the service doesn't restart in a loop. While FILE.pending exists the start script is still at
work and the health path answers 503, so a deploy counts as healthy only once the app answers.
X-Railway-Notice carries the title: Kaui shows it when Kill Bill can't start."""
import os, socket, sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

page, port, health = sys.argv[1], int(sys.argv[2]), sys.argv[3]


class Handler(BaseHTTPRequestHandler):
    def answer(self):
        with open(page, "rb") as f:
            body = f.read()
        with open(page + ".title", encoding="utf-8") as f:
            title = f.read().strip()
        pending = os.path.exists(page + ".pending")
        self.send_response(503 if pending and self.path.split("?")[0] == health else 200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Railway-Notice", ("pending: " if pending else "") + title.encode("ascii", "replace").decode())
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(body)

    do_GET = do_HEAD = do_POST = do_PUT = do_DELETE = do_OPTIONS = do_PATCH = answer

    def log_message(self, *args):
        pass


class Server(ThreadingHTTPServer):
    address_family = socket.AF_INET6

    def server_bind(self):
        self.socket.setsockopt(socket.IPPROTO_IPV6, socket.IPV6_V6ONLY, 0)
        super().server_bind()


try:
    server = Server(("::", port), Handler)
except OSError:  # a host without IPv6
    server = ThreadingHTTPServer(("0.0.0.0", port), Handler)
server.serve_forever()
