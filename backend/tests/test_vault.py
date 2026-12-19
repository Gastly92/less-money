"""Key Vault calls, with the identity's
token and Key Vault's replies faked."""
import os
import time
import unittest
from unittest import mock

from lessmoney import vault
from tests.fakes import Web

ENV = {
    "IDENTITY_ENDPOINT": "https://id.test/t",
    "IDENTITY_HEADER": "h",
    "KEY_VAULT_URL": "https://kv.test/",
}
LATER = str(int(time.time()) + 3600)
TOKEN = (200, {
    "access_token": "mi",
    "expires_on": LATER,
})


class Base(unittest.TestCase):
    def setUp(self):
        vault._token.clear()
        env = mock.patch.dict(
            os.environ, ENV, clear=True)
        env.start()
        self.addCleanup(env.stop)

    def fake(self, *replies):
        web = Web(TOKEN, *replies)
        patch = mock.patch(
            "lessmoney.web.send", web)
        patch.start()
        self.addCleanup(patch.stop)
        return web


class Identity(Base):
    def test_token_is_reused(self):
        web = self.fake(
            (200, {"value": "a"}),
            (200, {"value": "b"}))
        vault.get("x")
        vault.get("y")
        urls = [s[1] for s in web.sent]
        self.assertEqual(len(urls), 3)
        self.assertIn(
            "resource=https%3A%2F%2Fvault",
            urls[0])
        self.assertEqual(
            web.sent[0][3],
            {"X-IDENTITY-HEADER": "h"})
        self.assertEqual(
            web.sent[1][3],
            {"Authorization": "Bearer mi"})

    def test_no_identity(self):
        del os.environ["IDENTITY_HEADER"]
        with self.assertRaises(
                vault.VaultError):
            vault.access()

    def test_identity_refuses(self):
        with mock.patch(
            "lessmoney.web.send",
            Web((500, {})),
        ), self.assertRaises(
                vault.VaultError):
            vault.access()

    def test_no_vault(self):
        del os.environ["KEY_VAULT_URL"]
        with self.assertRaises(
                vault.VaultError):
            vault.get("x")


class Secrets(Base):
    def test_get(self):
        web = self.fake(
            (200, {"value": "v"}))
        self.assertEqual(
            vault.get("plaid-secret"), "v")
        self.assertEqual(
            web.sent[1][1],
            "https://kv.test/secrets/"
            "plaid-secret?api-version=7.4")

    def test_get_missing(self):
        self.fake((404, {}))
        self.assertIsNone(vault.get("x"))

    def test_get_refused(self):
        self.fake((403, {}))
        with self.assertRaises(
                vault.VaultError):
            vault.get("x")

    def test_put(self):
        web = self.fake((200, {}))
        vault.put("n", "v", {"a": "b"})
        self.assertEqual(
            web.sent[1][0], "PUT")
        self.assertEqual(
            web.sent[1][2],
            {"value": "v",
             "tags": {"a": "b"}})

    def test_put_refused(self):
        self.fake((403, {}))
        with self.assertRaises(
                vault.VaultError):
            vault.put("n", "v", {})

    def test_delete(self):
        for status in (200, 404):
            vault._token.clear()
            web = self.fake((status, {}))
            vault.delete("n")
            self.assertEqual(
                web.sent[1][0], "DELETE")

    def test_delete_refused(self):
        self.fake((403, {}))
        with self.assertRaises(
                vault.VaultError):
            vault.delete("n")

    def test_names_follow_pages(self):
        nxt = ("https://kv.test/secrets"
               "?api-version=7.4&page=2")
        web = self.fake(
            (200, {
                "value": [{
                    "id": "https://kv.test"
                          "/secrets/item-A1",
                    "tags": {"institution":
                             "Bank"},
                }, {
                    "id": "https://kv.test"
                          "/secrets/plaid-secret",
                }],
                "nextLink": nxt,
            }),
            (200, {"value": [{
                "id": "https://kv.test"
                      "/secrets/item-B2",
                "tags": None,
            }]}))
        self.assertEqual(vault.items(), {
            "A1": {"institution": "Bank"},
            "B2": {},
        })
        self.assertEqual(
            web.sent[2][1], nxt)

    def test_names_refused(self):
        self.fake((403, {}))
        with self.assertRaises(
                vault.VaultError):
            vault.names()


class Items(Base):
    def test_valid_ids(self):
        self.assertTrue(vault.valid("aB3"))
        for bad in ("", "a/b", "a-b",
                    "x" * 101, None, 5):
            self.assertFalse(
                vault.valid(bad), bad)

    def test_token_of_bad_id(self):
        web = self.fake()
        self.assertIsNone(
            vault.item_token("../x"))
        self.assertEqual(web.sent, [])

    def test_token(self):
        web = self.fake(
            (200, {"value": "access"}))
        self.assertEqual(
            vault.item_token("A1"),
            "access")
        self.assertIn(
            "/secrets/item-A1?",
            web.sent[1][1])

    def test_save_tags_institution(self):
        web = self.fake((200, {}), (200, {}))
        vault.save_item(
            "A1", "t", "B" * 150, "sandbox")
        vault.save_item(
            "B2", "t", None, "production")
        self.assertEqual(
            web.sent[1][2]["tags"], {
                "env": "sandbox",
                "institution": "B" * 100})
        self.assertEqual(
            web.sent[2][2]["tags"],
            {"env": "production"})

    def test_save_bad_id(self):
        with self.assertRaises(
                vault.VaultError):
            vault.save_item(
                "a/b", "t", None, "sandbox")

    def test_forget(self):
        web = self.fake((200, {}))
        vault.forget_item("A1")
        self.assertIn(
            "/secrets/item-A1?",
            web.sent[1][1])


if __name__ == "__main__":
    unittest.main()
