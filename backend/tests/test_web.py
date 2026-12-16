"""JSON over HTTP against a local server:
what goes out, and how replies and
refusals come back."""
import http.server
import json
import threading
import unittest
from decimal import Decimal

from lessmoney import web


class Handler(
        http.server.BaseHTTPRequestHandler):
    def reply(self, status, raw):
        self.send_response(status)
        self.send_header(
            "Content-Length", str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)

    def do_GET(self):  # noqa: N802
        if self.path == "/text":
            self.reply(200, b"not json")
        elif self.path == "/list":
            self.reply(200, b"[1, 2]")
        else:
            self.reply(404, b"")

    def do_POST(self):  # noqa: N802
        size = int(self.headers[
            "Content-Length"])
        sent = json.loads(
            self.rfile.read(size))
        echo = {
            "sent": sent,
            "type": self.headers[
                "Content-Type"],
            "key": self.headers["X-Key"],
            "amount": 12.34,
        }
        self.reply(
            200, json.dumps(echo).encode())

    def log_message(self, *args):
        pass


class Send(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.server = http.server.HTTPServer(
            ("127.0.0.1", 0), Handler)
        threading.Thread(
            target=cls.server.serve_forever,
            daemon=True).start()
        port = cls.server.server_port
        cls.base = f"http://127.0.0.1:{port}"

    @classmethod
    def tearDownClass(cls):
        cls.server.shutdown()
        cls.server.server_close()

    def test_posts_json_with_headers(self):
        res = web.send(
            "POST", self.base + "/x",
            {"n": Decimal("1.5")},
            {"X-Key": "k"})
        self.assertTrue(res.ok)
        self.assertEqual(
            res.body["sent"], {"n": "1.5"})
        self.assertEqual(
            res.body["type"],
            "application/json")
        self.assertEqual(
            res.body["key"], "k")
        self.assertEqual(
            res.body["amount"],
            Decimal("12.34"))

    def test_refusal_is_a_reply(self):
        res = web.send(
            "GET", self.base + "/missing")
        self.assertFalse(res.ok)
        self.assertEqual(res.status, 404)
        self.assertEqual(res.body, {})

    def test_non_objects_read_as_empty(self):
        for path in ("/text", "/list"):
            res = web.send(
                "GET", self.base + path)
            self.assertEqual(res.body, {})


if __name__ == "__main__":
    unittest.main()
