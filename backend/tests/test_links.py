"""links/check.sh against a local server:
it passes what a Universal Link needs
and fails a redirect, a wrong content
type, the placeholder team ID and a
missing return page. Also: the files in
links/ are what the deploy expects."""
import http.server
import json
import os
import pathlib
import subprocess
import threading
import unittest

LINKS = (pathlib.Path(__file__).parents[2]
         / "links")
FILE = "/.well-known/" \
    "apple-app-site-association"
TEMPLATE = LINKS / "aasa.json"
GOOD = "A1B2C3D4E5.com.gastly92.lessmoney"


def body(app_id):
    details = [{"appIDs": [app_id]}]
    return json.dumps(
        {"applinks": {"details": details}})


Server = http.server.ThreadingHTTPServer


class Handler(
        http.server.BaseHTTPRequestHandler):
    def do_GET(self):  # noqa: N802
        missing = (404, "text/html", "")
        status, kind, text = \
            self.server.pages.get(
                self.path, missing)
        self.send_response(status)
        self.send_header(
            "Content-Type", kind)
        self.send_header("Location", "/x")
        data = text.encode()
        self.send_header(
            "Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, *args):
        pass


def check(pages):
    server = Server(
        ("127.0.0.1", 0), Handler)
    server.daemon_threads = True
    server.pages = pages
    threading.Thread(
        target=server.serve_forever,
        daemon=True).start()
    host, port = server.server_address
    env = os.environ | {
        "CHECK_TRIES": "2",
        "CHECK_PAUSE": "0",
        "NO_PROXY": "127.0.0.1",
        "no_proxy": "127.0.0.1",
    }
    try:
        return subprocess.run(
            ["bash", str(LINKS / "check.sh"),
             f"http://{host}:{port}"],
            env=env, capture_output=True,
            text=True, timeout=60,
            check=False)
    finally:
        server.shutdown()
        server.server_close()


def pages(**changes):
    served = {
        FILE: (200, "application/json",
               body(GOOD)),
        "/oauth/": (200, "text/html", "hi"),
    }
    return served | changes


class Check(unittest.TestCase):
    def fails(self, served, why):
        run = check(served)
        self.assertEqual(
            run.returncode, 1, run.stdout)
        self.assertIn(why, run.stdout)
        self.assertIn("Waiting", run.stderr)

    def test_good_site_passes(self):
        run = check(pages())
        self.assertEqual(
            run.returncode, 0, run.stdout)
        self.assertEqual(run.stderr, "")

    def test_redirect_fails(self):
        self.fails(
            pages(**{FILE: (
                301, "application/json",
                body(GOOD))}),
            "the file: 301, not 200")

    def test_wrong_type_fails(self):
        self.fails(
            pages(**{FILE: (
                200, "text/plain",
                body(GOOD))}),
            "not JSON")

    def test_placeholder_fails(self):
        text = TEMPLATE.read_text()
        self.fails(
            pages(**{FILE: (
                200, "application/json",
                text)}),
            "not this app's ID")

    def test_not_json_fails(self):
        self.fails(
            pages(**{FILE: (
                200, "application/json",
                "<")}),
            "not this app's ID")

    def test_missing_page_fails(self):
        served = pages()
        del served["/oauth/"]
        self.fails(
            served, "the page: 404, not 200")


class Files(unittest.TestCase):
    def test_file_names_the_app(self):
        links = json.loads(
            TEMPLATE.read_text())["applinks"]
        detail = links["details"][0]
        self.assertEqual(
            detail["appIDs"],
            ["TEAM_ID.com.gastly92.lessmoney"])
        self.assertEqual(
            [part["/"] for part
             in detail["components"]],
            ["/oauth/*"])

    def test_config_serves_the_file(self):
        name = "staticwebapp.config.json"
        config = json.loads(
            (LINKS / name).read_text())
        self.assertEqual(config["routes"], [{
            "route": FILE,
            "rewrite": "/aasa.json",
            "headers": {
                "Content-Type":
                    "application/json"},
        }])

    def test_page_loads_nothing(self):
        page = (LINKS / "oauth"
                / "index.html").read_text()
        for word in ("<script", "src=",
                     "href=", "url("):
            self.assertNotIn(word, page)


if __name__ == "__main__":
    unittest.main()
