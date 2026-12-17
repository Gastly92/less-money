"""The token check on its own."""
import hashlib
import unittest

from lessmoney import auth

TOKEN = "fake-token-for-tests"
DIGEST = hashlib.sha256(
    TOKEN.encode()).hexdigest()


class Allowed(unittest.TestCase):
    def test_digest_matches_sha256sum(self):
        # What `printf %s <TOKEN> |
        # sha256sum` prints.
        self.assertEqual(
            auth.digest(TOKEN),
            "2bfe081ff4e85e4e81fd43bef1f96499"
            "ef7290d4828605aaf5f8e9ca076d2f0b")

    def test_right_token(self):
        self.assertTrue(auth.allowed(
            f"Bearer {TOKEN}", DIGEST))

    def test_scheme_and_digest_case(self):
        self.assertTrue(auth.allowed(
            f"bearer {TOKEN}",
            DIGEST.upper()))

    def test_spaces_around_the_token(self):
        self.assertTrue(auth.allowed(
            f"Bearer  {TOKEN} ", DIGEST))

    def test_wrong_or_missing(self):
        for header in [
            None,
            "",
            "Bearer",
            "Bearer ",
            "Bearer wrong",
            TOKEN,
            f"Basic {TOKEN}",
            f"Bearer {DIGEST}",
        ]:
            with self.subTest(header=header):
                self.assertFalse(auth.allowed(
                    header, DIGEST))

    def test_nothing_configured(self):
        for want in [None, ""]:
            with self.subTest(want=want):
                self.assertFalse(auth.allowed(
                    f"Bearer {TOKEN}", want))

    def test_matches_only_strings(self):
        self.assertTrue(auth.matches(
            f" {TOKEN} ", DIGEST))
        for token in [None, 7, "", " ",
                      "wrong", "\ud800"]:
            with self.subTest(token=token):
                self.assertFalse(auth.matches(
                    token, DIGEST))
        self.assertFalse(auth.matches(
            TOKEN, None))


if __name__ == "__main__":
    unittest.main()
