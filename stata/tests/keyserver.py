"""A local stand-in for services that want a key, for tests/stata/test_gleanly_keys.do.
Usage: keyserver.py <port file>; answers on 127.0.0.1 until no request has come for a while."""
import json
import sys
from http.server import BaseHTTPRequestHandler, HTTPServer


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def answer(self, status, body):
        data = json.dumps(body).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        if body == {"identifier": "ann.example", "password": "fake-app-password"}:
            self.answer(200, {"accessJwt": "fake-session"})
        else:
            self.answer(401, {"error": "AuthenticationRequired"})

    def do_GET(self):
        auth = self.headers.get("Authorization", "")
        if "/refused" in self.path:
            self.answer(403, {"error": {"message": "quota used up"}})
        else:
            self.answer(200, {"path": self.path, "auth": auth})


server = HTTPServer(("127.0.0.1", 0), Handler)
with open(sys.argv[1], "w") as f:
    f.write(str(server.server_port))
server.timeout = 30
idle = []
server.handle_timeout = lambda: idle.append(1)
while not idle:
    server.handle_request()
