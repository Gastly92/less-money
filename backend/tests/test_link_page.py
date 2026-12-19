"""The setup page's calls to the app
(site/link.js), read as text: nothing
runs its JavaScript in CI."""
import pathlib
import re
import unittest

PAGE = pathlib.Path(__file__).parents[2] \
    / "site" / "link.js"


def calls() -> list[str]:
    """Each fetch call's options, up to
    its closing brace."""
    text = PAGE.read_text()
    return re.findall(
        r"fetch\([^{]*\{(.*?)\n\s*\}\)",
        text, re.S)


class LinkPage(unittest.TestCase):
    def test_one_call_to_the_app(self):
        self.assertEqual(len(calls()), 1)

    def test_no_redirects(self):
        # The token is in the body, which
        # a 307 or 308 would carry on.
        for found in calls():
            self.assertIn(
                'redirect: "error"', found)

    def test_simple_request(self):
        # No preflight: Azure answers one
        # itself, without CORS headers.
        for found in calls():
            self.assertNotIn(
                "Authorization", found)
            self.assertIn(
                '"Content-Type": '
                '"text/plain"', found)

    def test_address_is_the_origin(self):
        # "https://x.net/" and
        # "https://x.net/api" both become
        # "https://x.net": a trailing slash
        # would make "//api/" calls.
        text = PAGE.read_text()
        found = re.search(
            r"function address\(text\) "
            r"\{(.*?)\n\}", text, re.S)
        self.assertIn(
            "url.origin", found.group(1))

    def test_sandbox_only_reset(self):
        # Plaid has no Test reconnecting
        # for real banks.
        text = PAGE.read_text()
        self.assertIn(
            'res.env === "production"', text)
        self.assertIn(
            "} else if (!live) {", text)

    def test_link_names_the_env(self):
        # No Link before the page knows
        # which environment it warns for,
        # and the app checks what it saw.
        text = PAGE.read_text()
        self.assertIn("if (!shown) {", text)
        self.assertIn("env: shown", text)
        self.assertIn(
            'if (err.code === "env") '
            "await list();", text)


if __name__ == "__main__":
    unittest.main()
