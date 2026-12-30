"""Plaid calls: what each sends, and how
refusals come back. Key Vault and Plaid
are faked."""
import json
import threading
import time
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
        plaid._cache.clear()
        self.addCleanup(plaid._cache.clear)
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
        # plaid-config, then the two keys
        # from before roadmap 6.
        self.assertEqual(get.call_count, 3)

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

    def test_sandbox_before_config(self):
        # Roadmap 5's two keys, no
        # plaid-config: Sandbox.
        self.fake((200, {}))
        plaid.remove("a")
        self.assertEqual(
            plaid.env(), "sandbox")


def config(**kw) -> str:
    return json.dumps({
        "env": "production",
        "client_id": "pid",
        "secret": "psec"} | kw)


class Configs(Base):
    def test_production(self):
        self.keys["plaid-config"] = config()
        web = self.fake((200, {}))
        plaid.remove("a")
        method, url, body, head = \
            web.sent[0]
        self.assertEqual(
            url,
            "https://production.plaid.com"
            "/item/remove")
        # The config's keys, never the
        # old Sandbox pair beside it.
        self.assertEqual(head, {
            "PLAID-CLIENT-ID": "pid",
            "PLAID-SECRET": "psec",
        })
        self.assertEqual(
            plaid.env(), "production")

    def test_config_read_once(self):
        self.keys["plaid-config"] = config()
        self.fake((200, {}), (200, {}))
        with mock.patch(
            "lessmoney.vault.get",
            side_effect=self.keys.get,
        ) as get:
            plaid.remove("a")
            plaid.remove("b")
        get.assert_called_once_with(
            "plaid-config")

    def test_two_first_reads(self):
        # A cutover between two cold
        # requests' reads: the first read
        # wins for both, and nothing reads
        # again, so no request can pass
        # one environment's checks and
        # call the other.
        sides = [
            config(env="sandbox"), config()]
        reads = []

        def get(name):
            reads.append(name)
            side = sides[len(reads) - 1]
            time.sleep(0.2)
            return side

        seen = []
        with mock.patch(
            "lessmoney.vault.get",
            side_effect=get,
        ):
            runs = [threading.Thread(
                target=lambda: seen.append(
                    plaid.config()))
                for _ in range(2)]
            for run in runs:
                run.start()
            for run in runs:
                run.join()
        self.assertEqual(
            reads, ["plaid-config"])
        self.assertEqual(
            [c.env for c in seen],
            ["sandbox", "sandbox"])
        self.assertIs(seen[0], seen[1])

    def test_sandbox_config(self):
        self.keys["plaid-config"] = config(
            env="sandbox")
        web = self.fake((200, {}))
        plaid.remove("a")
        self.assertTrue(web.sent[0][1]
            .startswith(
                "https://sandbox.plaid.com/"))

    def test_bad_configs(self):
        for raw in (
            "not json",
            "[1]",
            config(env="https://x.test"),
            config(secret=""),
            config(client_id=None),
            json.dumps({"env": "sandbox"}),
        ):
            plaid._cache.clear()
            self.keys["plaid-config"] = raw
            web = self.fake()
            with self.subTest(raw=raw), \
                    self.assertRaises(
                        plaid.PlaidError
                    ) as err:
                plaid.remove("a")
            self.assertEqual(
                err.exception.code,
                "NOT_CONFIGURED")
            self.assertEqual(web.sent, [])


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
        self.assertEqual(
            err.exception.status, 400)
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
        self.assertEqual(
            err.exception.status, 500)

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
            body["transactions"],
            {"days_requested": 730})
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
        for call in web.sent:
            self.assertEqual(
                call[2]["options"], {
                    "personal_finance_"
                    "category_version":
                        "v2"})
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

    def test_refresh(self):
        web = self.fake((200, {}))
        plaid.refresh("acc")
        path, body = web.sent[0][1:3]
        self.assertTrue(path.endswith(
            "/transactions/refresh"))
        self.assertEqual(
            body, {"access_token": "acc"})

    def test_recent(self):
        web = self.fake((200, {
            "transactions": [{"x": 1}]}))
        found = plaid.recent(
            "acc", "2026-01-01",
            "2026-01-31", 16)
        self.assertEqual(found, [{"x": 1}])
        path, body = web.sent[0][1:3]
        self.assertTrue(path.endswith(
            "/transactions/get"))
        self.assertEqual(body, {
            "access_token": "acc",
            "start_date": "2026-01-01",
            "end_date": "2026-01-31",
            "options": {
                "count": 16, "offset": 0},
        })

    def test_reset_login(self):
        web = self.fake((200, {}))
        plaid.reset_login("a")
        self.assertTrue(web.sent[0][1]
                        .endswith(
            "/sandbox/item/reset_login"))


if __name__ == "__main__":
    unittest.main()
