"""Plaid calls: what each sends, and how
refusals come back. Key Vault and Plaid
are faked."""
import unittest
from unittest import mock

from lessmoney import plaid
from tests.fakes import Web

KEYS = {
    "plaid-client-id": "cid",
    "plaid-secret": "sec",
}


class Base(unittest.TestCase):
    def setUp(self):
        plaid._keys.clear()
        self.addCleanup(plaid._keys.clear)
        self.keys = dict(KEYS)
        patch = mock.patch(
            "lessmoney.vault.get",
            side_effect=lambda n:
                self.keys.get(n))
        patch.start()
        self.addCleanup(patch.stop)

    def fake(self, *replies):
        web = Web(*replies)
        patch = mock.patch(
            "lessmoney.web.send", web)
        patch.start()
        self.addCleanup(patch.stop)
        return web


class Keys(Base):
    def test_keys_go_in_headers(self):
        web = self.fake((200, {}))
        plaid.remove("access")
        method, url, body, head = \
            web.sent[0]
        self.assertEqual(method, "POST")
        self.assertEqual(
            url,
            "https://sandbox.plaid.com"
            "/item/remove")
        self.assertEqual(
            body, {"access_token": "access"})
        self.assertEqual(head, {
            "PLAID-CLIENT-ID": "cid",
            "PLAID-SECRET": "sec",
        })

    def test_keys_read_once(self):
        self.fake((200, {}), (200, {}))
        with mock.patch(
            "lessmoney.vault.get",
            side_effect=KEYS.get,
        ) as get:
            plaid.remove("a")
            plaid.remove("b")
        # Client ID, secret, environment.
        self.assertEqual(get.call_count, 3)

    def test_sandbox_by_default(self):
        self.fake((200, {}))
        plaid.remove("a")
        self.assertEqual(
            plaid.env(), "sandbox")

    def test_production(self):
        self.keys["plaid-env"] = "production"
        web = self.fake((200, {}))
        plaid.remove("a")
        self.assertEqual(
            web.sent[0][1],
            "https://production.plaid.com"
            "/item/remove")
        self.assertEqual(
            plaid.env(), "production")

    def test_unknown_env(self):
        self.keys["plaid-env"] = \
            "https://elsewhere.test"
        web = self.fake()
        with self.assertRaises(
                plaid.PlaidError) as err:
            plaid.remove("a")
        self.assertEqual(
            err.exception.code,
            "NOT_CONFIGURED")
        self.assertEqual(web.sent, [])

    def test_missing_keys(self):
        with mock.patch(
            "lessmoney.vault.get",
            return_value=None,
        ), self.assertRaises(
                plaid.PlaidError) as err:
            plaid.remove("a")
        self.assertEqual(
            err.exception.code,
            "NOT_CONFIGURED")


class Errors(Base):
    def test_error_code(self):
        self.fake((400, {
            "error_code":
                "ITEM_LOGIN_REQUIRED",
            "request_id": "r"}))
        with self.assertLogs(
            "lessmoney.plaid",
        ) as logs, self.assertRaises(
                plaid.PlaidError) as err:
            plaid.remove("secret-access")
        self.assertEqual(
            err.exception.code,
            "ITEM_LOGIN_REQUIRED")
        self.assertNotIn(
            "secret-access",
            "".join(logs.output))

    def test_status_when_no_code(self):
        self.fake((500, {}))
        with self.assertLogs(
            "lessmoney.plaid",
        ), self.assertRaises(
                plaid.PlaidError) as err:
            plaid.remove("a")
        self.assertEqual(
            err.exception.code, "500")

    def test_unreachable(self):
        self.fake(TimeoutError())
        with self.assertLogs(
            "lessmoney.plaid",
        ), self.assertRaises(
                plaid.PlaidError) as err:
            plaid.remove("a")
        self.assertEqual(
            err.exception.code,
            "UNREACHABLE")


class Calls(Base):
    def test_new_link_token(self):
        web = self.fake(
            (200, {"link_token": "lt"}))
        self.assertEqual(
            plaid.link_token("https://r"),
            "lt")
        body = web.sent[0][2]
        self.assertEqual(
            body["products"],
            ["transactions"])
        self.assertEqual(
            body["redirect_uri"],
            "https://r")
        self.assertEqual(
            body["user"],
            {"client_user_id": "owner"})
        self.assertNotIn(
            "access_token", body)

    def test_update_link_token(self):
        web = self.fake(
            (200, {"link_token": "lt"}))
        plaid.link_token("https://r", "acc")
        body = web.sent[0][2]
        self.assertEqual(
            body["access_token"], "acc")
        self.assertNotIn("products", body)

    def test_exchange(self):
        self.fake((200, {
            "item_id": "I",
            "access_token": "A"}))
        self.assertEqual(
            plaid.exchange("pub"),
            ("I", "A"))

    def test_sync(self):
        web = self.fake(
            (200, {"has_more": False}),
            (200, {}))
        plaid.sync("acc", None)
        plaid.sync("acc", "c1")
        first = web.sent[0][2]
        self.assertNotIn("cursor", first)
        self.assertEqual(
            first["count"], 250)
        self.assertEqual(
            web.sent[1][2]["cursor"], "c1")

    def test_accounts(self):
        web = self.fake(
            (200, {"accounts": [{
                "account_id": "x"}]}),
            (200, {}))
        self.assertEqual(
            plaid.accounts("acc"),
            [{"account_id": "x"}])
        self.assertEqual(
            plaid.accounts("acc"), [])
        path, body = web.sent[0][1:3]
        self.assertTrue(path.endswith(
            "/accounts/get"))
        self.assertEqual(
            body, {"access_token": "acc"})

    def test_item_error(self):
        self.fake(
            (200, {"item": {"error": {
                "error_code":
                    "ITEM_LOGIN_REQUIRED"}}}),
            (200, {"item": {
                "error": None}}))
        self.assertEqual(
            plaid.item_error("a"),
            "ITEM_LOGIN_REQUIRED")
        self.assertIsNone(
            plaid.item_error("a"))

    def test_reset_login(self):
        web = self.fake((200, {}))
        plaid.reset_login("a")
        self.assertTrue(web.sent[0][1]
                        .endswith(
            "/sandbox/item/reset_login"))


if __name__ == "__main__":
    unittest.main()
