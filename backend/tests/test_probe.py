"""infra/probe.sh against a local server:
it passes a quick app and fails one that
stalls after it has answered, also when
the status and headers arrive and the
body never does."""
import http.server
import os
import pathlib
import subprocess
import threading
import time
import unittest

PROBE = (pathlib.Path(__file__).parents[1]
         / "infra" / "probe.sh")


Base = http.server.ThreadingHTTPServer


class Server(Base):
    daemon_threads = True
    # Which request (counting from 1)
    # sends its status and headers, then
    # stalls instead of sending the body.
    stall_at = 0
    count = 0


class Handler(
        http.server.BaseHTTPRequestHandler):
    def do_GET(self):  # noqa: N802
        self.server.count += 1
        body = b'{"error": "unauthorized"}'
        self.send_response(401)
        self.send_header(
            "Cache-Control", "no-store")
        self.send_header(
            "Content-Length", str(len(body)))
        self.end_headers()
        if self.server.count == \
                self.server.stall_at:
            self.wfile.flush()
            time.sleep(3)
            return
        self.wfile.write(body)

    def log_message(self, *args):
        pass


def probe(stall_at):
    server = Server(
        ("127.0.0.1", 0), Handler)
    server.stall_at = stall_at
    threading.Thread(
        target=server.serve_forever,
        daemon=True).start()
    host, port = server.server_address
    env = os.environ | {
        "PROBE_LIMIT": "1",
        "PROBE_PAUSE": "0",
        "NO_PROXY": "127.0.0.1",
        "no_proxy": "127.0.0.1",
    }
    env.pop("TOKEN_FILE", None)
    try:
        return subprocess.run(
            ["bash", str(PROBE),
             f"http://{host}:{port}"],
            env=env, capture_output=True,
            text=True, timeout=60,
            check=False)
    finally:
        server.shutdown()
        server.server_close()


class Probe(unittest.TestCase):
    def test_quick_app_passes(self):
        run = probe(stall_at=0)
        self.assertEqual(
            run.returncode, 0, run.stdout)
        self.assertNotIn(
            "waiting", run.stderr)

    def test_stalled_body_fails(self):
        # The second request gets its 401
        # and no-store, then no body.
        run = probe(stall_at=2)
        self.assertEqual(
            run.returncode, 1, run.stdout)
        self.assertIn(
            "Got 401, curl exit 28",
            run.stderr)
        self.assertIn(
            "1 request(s) stalled",
            run.stdout)


if __name__ == "__main__":
    unittest.main()
