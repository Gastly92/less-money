"""The Plaid routes: who gets in, CORS for
the setup page, and what each sends back.
Plaid and Key Vault are faked."""
import datetime
import json
import os
import unittest
from unittest import mock

import azure.functions as func

from lessmoney import api, auth, plaid
from lessmoney import vault

TOKEN = "fake-token-for-tests"
PAGE = "https://owner.github.io"
GOOD = {
    "Authorization": f"Bearer {TOKEN}",
    "Origin": PAGE,
}
ENV = {
    auth.SETTING: auth.digest(TOKEN),
    api.ORIGIN: PAGE,
    api.REDIRECT: PAGE + "/x/link.html",
}


def call(handler, body=None,
         headers=None, method="POST",
         raw=None):
    if raw is None:
        raw = json.dumps(
            {} if body is None else body
        ).encode()
    res = handler(func.HttpRequest(
        method, "https://x.test/api/x",
        headers=GOOD if headers is None
        else headers,
        body=raw))
    out = res.get_body()
    return res, json.loads(out) \
        if out else None


class Base(unittest.TestCase):
    def setUp(self):
        env = mock.patch.dict(
            os.environ, ENV, clear=True)
        env.start()
        self.addCleanup(env.stop)
        self.tokens = {
            "A1": "access-a",
            "B2": "access-b",
        }
        self.tags = {
            "A1": {"institution": "Bank A"},
            "B2": {},
        }
        self.patch(
            "lessmoney.vault.item_token",
            side_effect=self.tokens.get)
        self.patch(
            "lessmoney.vault.items",
            side_effect=lambda: self.tags)
        self.env = "sandbox"
        self.patch(
            "lessmoney.plaid.env",
            side_effect=lambda: self.env)

    def patch(self, target, **kw):
        p = mock.patch(target, **kw)
        found = p.start()
        self.addCleanup(p.stop)
        return found


SEEN = []


@api.route
def echo(body):
    """A route that keeps what it got."""
    SEEN.append(body)
    return 200, {}


class Cors(Base):
    def test_token_in_the_body(self):
        # The setup page: no Authorization
        # header, so Safari sends no
        # preflight.
        SEEN.clear()
        res, _ = call(
            echo,
            body={"token": TOKEN, "a": 1},
            headers={"Origin": PAGE})
        self.assertEqual(
            res.status_code, 200)
        self.assertEqual(SEEN, [{"a": 1}])
        self.assertEqual(
            res.headers["Access-Control-"
                        "Allow-Origin"],
            PAGE)

    def test_wrong_body_token(self):
        for token in ("wrong", "", 7,
                      None):
            res, _ = call(
                api.items,
                body={"token": token},
                headers={"Origin": PAGE})
            self.assertEqual(
                res.status_code, 401)

    def test_unencodable_body_token(self):
        # A lone surrogate is valid JSON
        # but not UTF-8: the same 401.
        res, body = call(
            api.items,
            raw=b'{"token": "\\ud800"}',
            headers={"Origin": PAGE})
        self.assertEqual(
            res.status_code, 401)
        self.assertEqual(
            body, {"error": "unauthorized"})

    def test_other_origins_get_none(self):
        for headers in (
            {"Origin": "https://evil.test"},
            {},
        ):
            res, _ = call(
                echo,
                body={"token": TOKEN},
                headers=headers)
            self.assertEqual(
                res.status_code, 200)
            self.assertNotIn(
                "Access-Control-Allow-"
                "Origin", res.headers)

    def test_no_origin_configured(self):
        del os.environ[api.ORIGIN]
        res, _ = call(api.items)
        self.assertNotIn(
            "Access-Control-Allow-Origin",
            res.headers)

    def test_answers_carry_cors(self):
        res, _ = call(api.items)
        self.assertEqual(
            res.headers["Access-Control-"
                        "Allow-Origin"],
            PAGE)


class Refusals(Base):
    def test_every_route_needs_token(self):
        routes = [
            api.link_token, api.exchange,
            api.items, api.remove,
            api.reset, api.sync,
            api.refresh,
        ]
        for route in routes:
            res, body = call(
                route,
                headers={"Origin": PAGE})
            self.assertEqual(
                res.status_code, 401)
            self.assertEqual(
                body,
                {"error": "unauthorized"})
            self.assertEqual(
                res.headers["Access-Control-"
                            "Allow-Origin"],
                PAGE)

    def test_body_must_be_an_object(self):
        for raw in (b"nope", b"[1]"):
            res, body = call(
                api.items, raw=raw)
            self.assertEqual(
                res.status_code, 400)
            self.assertEqual(
                body, {"error": "json"})

    def test_plaid_refusal(self):
        self.patch(
            "lessmoney.plaid.link_token",
            side_effect=plaid.PlaidError(
                "INVALID_FIELD"))
        res, body = call(
            api.link_token,
            {"env": "sandbox"})
        self.assertEqual(
            res.status_code, 502)
        self.assertEqual(
            body, {"error": "INVALID_FIELD"})

    def test_vault_refusal(self):
        self.patch(
            "lessmoney.vault.items",
            side_effect=vault.VaultError(
                "list: 403"))
        res, body = call(api.items)
        self.assertEqual(
            res.status_code, 503)
        self.assertEqual(
            body, {"error": "vault"})


class Linking(Base):
    def test_new_link_token(self):
        made = self.patch(
            "lessmoney.plaid.link_token",
            return_value="lt")
        res, body = call(
            api.link_token,
            {"env": "sandbox"})
        self.assertEqual(
            body, {"link_token": "lt"})
        made.assert_called_once_with(
            PAGE + "/x/link.html", None)

    def test_reconnect_link_token(self):
        made = self.patch(
            "lessmoney.plaid.link_token",
            return_value="lt")
        call(api.link_token, {
            "item": "A1", "env": "sandbox"})
        made.assert_called_once_with(
            PAGE + "/x/link.html",
            "access-a")

    def test_unknown_item(self):
        for route in (
            api.link_token, api.remove,
            api.reset,
        ):
            res, body = call(route, {
                "item": "Z9",
                "env": "sandbox"})
            self.assertEqual(
                res.status_code, 404)

    def test_exchange_stores_token(self):
        self.patch(
            "lessmoney.plaid.exchange",
            return_value=("C3", "secret"))
        saved = self.patch(
            "lessmoney.vault.save_item")
        res, body = call(api.exchange, {
            "public_token": "pub",
            "institution": "Bank C"})
        self.assertEqual(
            body, {"item": "C3"})
        self.assertNotIn(
            b"secret", res.get_body())
        saved.assert_called_once_with(
            "C3", "secret", "Bank C",
            "sandbox")

    def test_exchange_odd_institution(self):
        self.patch(
            "lessmoney.plaid.exchange",
            return_value=("C3", "s"))
        saved = self.patch(
            "lessmoney.vault.save_item")
        call(api.exchange, {
            "public_token": "pub",
            "institution": {"x": 1}})
        saved.assert_called_once_with(
            "C3", "s", None, "sandbox")

    def store_fails(self, stored):
        self.patch(
            "lessmoney.plaid.exchange",
            return_value=("C3", "secret"))
        self.patch(
            "lessmoney.vault.save_item",
            side_effect=vault.VaultError(
                "put: 500"))
        self.tokens["C3"] = stored

    def test_store_failed_but_took(self):
        self.store_fails("secret")
        gone = self.patch(
            "lessmoney.plaid.remove")
        res, body = call(api.exchange, {
            "public_token": "pub"})
        self.assertEqual(
            body, {"item": "C3"})
        gone.assert_not_called()

    def test_store_failed_ends_item(self):
        self.store_fails(None)
        gone = self.patch(
            "lessmoney.plaid.remove")
        forget = self.patch(
            "lessmoney.vault.forget_item")
        res, body = call(api.exchange, {
            "public_token": "pub"})
        self.assertEqual(
            res.status_code, 503)
        self.assertEqual(
            body, {"error": "vault"})
        gone.assert_called_once_with(
            "secret")
        forget.assert_called_once_with("C3")

    def test_store_and_cleanup_fail(self):
        self.store_fails(None)
        self.patch(
            "lessmoney.vault.item_token",
            side_effect=vault.VaultError(
                "get: 500"))
        self.patch(
            "lessmoney.plaid.remove",
            side_effect=plaid.PlaidError(
                "ITEM_NOT_FOUND"))
        self.patch(
            "lessmoney.vault.forget_item",
            side_effect=vault.VaultError(
                "delete: 500"))
        with self.assertLogs(
            "lessmoney.api",
        ) as logs:
            res, body = call(
                api.exchange,
                {"public_token": "pub"})
        self.assertEqual(
            res.status_code, 503)
        self.assertEqual(
            len(logs.output), 2)
        self.assertNotIn(
            "secret", "".join(logs.output))

    def test_live_item_keeps_token(self):
        # Key Vault took the write, then
        # couldn't be read; Plaid couldn't
        # end the Item. Key Vault's copy
        # stays even though deleting it
        # would work.
        self.store_fails("secret")
        self.patch(
            "lessmoney.vault.item_token",
            side_effect=vault.VaultError(
                "get: 500"))
        self.patch(
            "lessmoney.plaid.remove",
            side_effect=plaid.PlaidError(
                "UNREACHABLE"))
        forget = self.patch(
            "lessmoney.vault.forget_item")
        with self.assertLogs(
            "lessmoney.api",
        ) as logs:
            res, body = call(
                api.exchange,
                {"public_token": "pub"})
        self.assertEqual(
            res.status_code, 503)
        forget.assert_not_called()
        self.assertEqual(
            len(logs.output), 2)
        self.assertNotIn(
            "secret", "".join(logs.output))

    def test_exchange_needs_token(self):
        for body in ({}, {"public_token": 3},
                     {"public_token": ""}):
            res, out = call(
                api.exchange, body)
            self.assertEqual(
                res.status_code, 400)


class Items(Base):
    def test_items_and_reconnect(self):
        codes = {
            "access-a": None,
            "access-b":
                "ITEM_LOGIN_REQUIRED",
        }
        self.patch(
            "lessmoney.plaid.item_error",
            side_effect=codes.get)
        _, body = call(api.items)
        self.assertEqual(body["items"], [
            {"item": "A1",
             "institution": "Bank A",
             "reconnect": False},
            {"item": "B2",
             "institution": None,
             "reconnect": True},
        ])
        self.assertEqual(
            body["env"], "sandbox")

    def test_item_status_unavailable(self):
        self.patch(
            "lessmoney.plaid.item_error",
            side_effect=plaid.PlaidError(
                "UNREACHABLE"))
        _, body = call(api.items)
        self.assertEqual(
            body["items"][0]["error"],
            "unavailable")

    def test_remove(self):
        gone = self.patch(
            "lessmoney.plaid.remove")
        forget = self.patch(
            "lessmoney.vault.forget_item")
        _, body = call(
            api.remove, {"item": "A1"})
        self.assertEqual(
            body, {"removed": "A1"})
        gone.assert_called_once_with(
            "access-a")
        forget.assert_called_once_with("A1")

    def test_remove_gone_at_plaid(self):
        self.patch(
            "lessmoney.plaid.remove",
            side_effect=plaid.PlaidError(
                "ITEM_NOT_FOUND"))
        forget = self.patch(
            "lessmoney.vault.forget_item")
        res, _ = call(
            api.remove, {"item": "A1"})
        self.assertEqual(
            res.status_code, 200)
        forget.assert_called_once_with("A1")

    def test_remove_keeps_on_failure(self):
        self.patch(
            "lessmoney.plaid.remove",
            side_effect=plaid.PlaidError(
                "UNREACHABLE"))
        forget = self.patch(
            "lessmoney.vault.forget_item")
        res, _ = call(
            api.remove, {"item": "A1"})
        self.assertEqual(
            res.status_code, 502)
        forget.assert_not_called()

    def test_reset(self):
        reset = self.patch(
            "lessmoney.plaid.reset_login")
        _, body = call(
            api.reset, {"item": "B2"})
        self.assertEqual(
            body, {"reset": "B2"})
        reset.assert_called_once_with(
            "access-b")

    def test_reset_sandbox_only(self):
        reset = self.patch(
            "lessmoney.plaid.reset_login")
        self.env = "production"
        self.tags["B2"] = {
            "env": "production"}
        res, body = call(
            api.reset, {"item": "B2"})
        self.assertEqual(
            res.status_code, 400)
        self.assertEqual(
            body, {"error": "sandbox only"})
        reset.assert_not_called()


class Environments(Base):
    """After the switch to production,
    Sandbox's Items (untagged, from
    roadmap 5, or tagged) are left out
    everywhere."""
    def setUp(self):
        super().setUp()
        self.env = "production"
        self.tags["C3"] = {
            "env": "sandbox"}
        self.tags["D4"] = {
            "env": "production",
            "institution": "Card D"}
        self.tokens["C3"] = "access-c"
        self.tokens["D4"] = "access-d"

    def test_items_lists_this_env(self):
        self.patch(
            "lessmoney.plaid.item_error",
            return_value=None)
        _, body = call(api.items)
        self.assertEqual(
            [i["item"] for i in
             body["items"]], ["D4"])
        self.assertEqual(
            body["env"], "production")

    def test_sync_this_env(self):
        got = self.patch(
            "lessmoney.api.sync_one",
            side_effect=lambda item, c: {
                "item": item})
        _, body = call(api.sync)
        self.assertEqual(
            body, {"items": [
                {"item": "D4"}]})
        self.assertEqual(
            got.call_count, 1)

    def test_other_env_is_unknown(self):
        for item in ("A1", "C3"):
            for route in (
                api.link_token, api.remove,
            ):
                res, _ = call(route, {
                    "item": item,
                    "env": "production"})
                self.assertEqual(
                    res.status_code, 404)

    def test_stale_page_gets_no_token(self):
        # A page showing Sandbox, or one
        # that hasn't heard yet.
        made = self.patch(
            "lessmoney.plaid.link_token")
        for body in (
            {"env": "sandbox"}, {},
            {"item": "D4", "env": "sandbox"},
        ):
            res, out = call(
                api.link_token, body)
            self.assertEqual(
                res.status_code, 409)
            self.assertEqual(out, {
                "error": "env",
                "env": "production"})
        made.assert_not_called()

    def test_odd_item_is_unknown(self):
        res, _ = call(
            api.remove, {"item": ["D4"]})
        self.assertEqual(
            res.status_code, 404)

    def test_reconnect_this_env(self):
        made = self.patch(
            "lessmoney.plaid.link_token",
            return_value="lt")
        call(api.link_token, {
            "item": "D4",
            "env": "production"})
        made.assert_called_once_with(
            PAGE + "/x/link.html",
            "access-d")

    def test_exchange_tags_env(self):
        self.patch(
            "lessmoney.plaid.exchange",
            return_value=("E5", "s"))
        saved = self.patch(
            "lessmoney.vault.save_item")
        call(api.exchange, {
            "public_token": "pub"})
        saved.assert_called_once_with(
            "E5", "s", None, "production")


PAGE_A = {
    "added": [{
        "transaction_id": "t1",
        "account_id": "acc",
        "amount": 4,
        "date": "2026-12-10",
    }],
    "next_cursor": "a2",
    "has_more": True,
}


IRA = {
    "account_id": "ira",
    "name": "Plaid IRA",
    "type": "investment",
    "balances": {"current": 320.76},
}


class Sync(Base):
    def setUp(self):
        super().setUp()
        self.listed = self.patch(
            "lessmoney.plaid.accounts",
            return_value=[IRA])

    def test_every_account(self):
        self.patch(
            "lessmoney.plaid.sync",
            return_value={"accounts": [{
                "account_id": "acc"}]})
        _, body = call(api.sync, {})
        a = body["items"][0]["accounts"]
        self.assertEqual(
            [(x["id"], x["kind"]) for x
             in a],
            [("ira", "investment")])
        self.assertEqual(
            self.listed.call_args_list, [
                mock.call("access-a"),
                mock.call("access-b"),
            ])

    def test_account_list_fails(self):
        self.patch(
            "lessmoney.plaid.sync",
            return_value={})
        self.listed.side_effect = \
            plaid.PlaidError(
                "ITEM_LOGIN_REQUIRED")
        _, body = call(api.sync, {})
        self.assertEqual(
            body["items"][0]["error"],
            "reconnect")
    def test_one_page_per_item(self):
        pages = {
            "access-a": PAGE_A,
            "access-b": {"next_cursor": ""},
        }
        got = self.patch(
            "lessmoney.plaid.sync",
            side_effect=lambda a, c:
                pages[a])
        _, body = call(api.sync, {
            "cursors": {
                "A1": "a1", "B2": 7,
                "Old": "x"}})
        a, b = body["items"]
        self.assertEqual(a["item"], "A1")
        self.assertEqual(a["cursor"], "a2")
        self.assertTrue(a["more"])
        self.assertEqual(
            a["added"][0]["amount"], "-4")
        self.assertEqual(b["cursor"], "")
        self.assertEqual(
            got.call_args_list, [
                mock.call("access-a", "a1"),
                mock.call("access-b", None),
            ])

    def test_no_cursors_starts_all(self):
        got = self.patch(
            "lessmoney.plaid.sync",
            return_value={})
        call(api.sync, {})
        self.assertEqual(
            [c.args[1] for c in
             got.call_args_list],
            [None, None])

    def test_bad_cursors(self):
        res, body = call(
            api.sync, {"cursors": [1]})
        self.assertEqual(
            res.status_code, 400)

    def test_item_errors(self):
        errors = {
            "access-a":
                "ITEM_LOGIN_REQUIRED",
            "access-b":
                "TRANSACTIONS_SYNC_MUTATION"
                "_DURING_PAGINATION",
        }

        def fail(access, cursor):
            raise plaid.PlaidError(
                errors[access])
        self.patch(
            "lessmoney.plaid.sync",
            side_effect=fail)
        _, body = call(api.sync, {})
        self.assertEqual(body["items"], [
            {"item": "A1",
             "error": "reconnect"},
            {"item": "B2",
             "error": "restart"},
        ])

    def test_other_errors_unavailable(self):
        self.patch(
            "lessmoney.plaid.sync",
            side_effect=plaid.PlaidError(
                "UNREACHABLE"))
        del self.tokens["B2"]
        _, body = call(api.sync, {})
        self.assertEqual(
            [i["error"] for i in
             body["items"]],
            ["unavailable", "unavailable"])


class Refresh(Base):
    def setUp(self):
        super().setUp()
        api._asked.clear()
        self.addCleanup(api._asked.clear)
        self.clock = 1000.0
        self.patch(
            "lessmoney.api.time.monotonic",
            side_effect=lambda: self.clock)
        self.asks = self.patch(
            "lessmoney.plaid.refresh")

    def asked(self):
        _, body = call(api.refresh, {})
        return [
            (i["item"], i.get("asked"))
            for i in body["items"]]

    def test_asks_every_item(self):
        self.assertEqual(self.asked(), [
            ("A1", True), ("B2", True)])
        self.assertEqual(
            self.asks.call_args_list, [
                mock.call("access-a"),
                mock.call("access-b"),
            ])

    def test_waits_between_asks(self):
        self.asked()
        self.clock += api.REFRESH_WAIT - 1
        self.assertEqual(self.asked(), [
            ("A1", False), ("B2", False)])
        self.assertEqual(
            self.asks.call_count, 2)
        self.clock += 1
        self.assertEqual(self.asked(), [
            ("A1", True), ("B2", True)])
        self.assertEqual(
            self.asks.call_count, 4)

    def test_a_failed_ask_doesnt_wait(self):
        self.asks.side_effect = [
            plaid.PlaidError(
                "ITEM_LOGIN_REQUIRED", 400),
            plaid.PlaidError(
                "INVALID_PRODUCT", 400),
            None, None,
        ]
        _, body = call(api.refresh, {})
        self.assertEqual(body["items"], [
            {"item": "A1",
             "error": "reconnect"},
            {"item": "B2",
             "error": "unavailable"},
        ])
        self.assertEqual(self.asked(), [
            ("A1", True), ("B2", True)])

    def test_a_lost_answer_waits(self):
        # Plaid may have taken a request
        # whose answer never came, or that
        # it answered with an error of its
        # own side's.
        lost = [
            plaid.PlaidError("UNREACHABLE"),
            plaid.PlaidError("502", 502),
            plaid.PlaidError(
                "INTERNAL_SERVER_ERROR",
                500),
            plaid.PlaidError("UNREACHABLE"),
        ]
        for first in (0, 2):
            api._asked.clear()
            self.asks.reset_mock()
            self.asks.side_effect = lost[
                first:first + 2]
            _, body = call(api.refresh, {})
            self.assertEqual(body["items"], [
                {"item": "A1",
                 "error": "unavailable"},
                {"item": "B2",
                 "error": "unavailable"},
            ])
            self.assertEqual(self.asked(), [
                ("A1", False),
                ("B2", False)])
            self.assertEqual(
                self.asks.call_count, 2)
            self.clock += api.REFRESH_WAIT
            self.asks.side_effect = None
            self.assertEqual(self.asked(), [
                ("A1", True),
                ("B2", True)])

    def test_token_gone(self):
        self.tokens.pop("A1")
        _, body = call(api.refresh, {})
        self.assertEqual(body["items"], [
            {"item": "A1",
             "error": "unavailable"},
            {"item": "B2", "asked": True},
        ])
        self.asks.assert_called_once_with(
            "access-b")

    def test_this_env_only(self):
        self.tags["B2"] = {
            "env": "production"}
        self.assertEqual(
            self.asked(), [("A1", True)])
        self.env = "production"
        self.assertEqual(
            self.asked(), [("B2", True)])


def raw(ident, date, pending=False):
    """A transaction as Plaid sends it."""
    return {
        "transaction_id": ident,
        "account_id": "acct",
        "name": "Shop " + ident,
        "amount": 4.5,
        "iso_currency_code": "USD",
        "date": date,
        "pending": pending,
    }


def holds(group, balance):
    """An account as Plaid sends it."""
    return {
        "account_id": "acct",
        "type": group,
        "subtype": "checking",
        "balances": {
            "current": balance,
            "iso_currency_code": "USD",
        },
    }


class Recent(Base):
    def setUp(self):
        super().setUp()
        self.patch(
            "lessmoney.api.today",
            return_value=datetime.date(
                2026, 1, 31))
        self.found = {
            "access-a": [
                raw("t2", "2026-01-30"),
                raw("t9", "2026-01-29"),
            ],
            "access-b": [
                raw("t1", "2026-01-30",
                    pending=True),
            ],
        }
        self.gets = self.patch(
            "lessmoney.plaid.recent",
            side_effect=self.get)
        self.held = {
            "access-a": [
                holds("depository", 100.1),
                holds("investment", 900),
            ],
            "access-b": [
                holds("credit", 40.2),
                holds("loan", None),
            ],
        }
        self.patch(
            "lessmoney.plaid.accounts",
            side_effect=self.accounts)

    def accounts(self, access):
        found = self.held[access]
        if isinstance(found, Exception):
            raise found
        return found

    def get(self, access, *_):
        found = self.found[access]
        if isinstance(found, Exception):
            raise found
        return found

    def test_newest_across_items(self):
        _, body = call(api.recent, {})
        self.assertEqual(body["items"], [
            {"item": "A1"}, {"item": "B2"}])
        rows = body["transactions"]
        # Newest first; the same day by ID.
        self.assertEqual(
            [r["id"] for r in rows],
            ["t1", "t2", "t9"])
        # Only what the widget shows.
        self.assertEqual(rows[0], {
            "id": "t1",
            "payee": "Shop t1",
            "amount": "-4.5",
            "currency": "USD",
            "date": "2026-01-30",
            "pending": True,
        })
        # Asked at once, so in any order.
        self.assertCountEqual(
            self.gets.call_args_list, [
                mock.call(
                    "access-a",
                    "2026-01-01",
                    "2026-02-01",
                    api.RECENT),
                mock.call(
                    "access-b",
                    "2026-01-01",
                    "2026-02-01",
                    api.RECENT),
            ])

    def test_net_cash(self):
        """Checking less cards, across
        Items, and no account on its
        own."""
        _, body = call(api.recent, {})
        self.assertEqual(body["cash"], [
            {"currency": "USD",
             "amount": "59.9"}])
        self.assertNotIn(
            "acct", json.dumps(body))

    def test_no_net_cash_without_all(self):
        self.held["access-b"] = \
            plaid.PlaidError("UNREACHABLE")
        _, body = call(api.recent, {})
        self.assertIsNone(body["cash"])
        # Nor with a card's balance missing.
        self.held["access-b"] = [
            holds("credit", None)]
        _, body = call(api.recent, {})
        self.assertIsNone(body["cash"])
        # The rows still come.
        self.assertEqual(
            len(body["transactions"]), 3)

    def test_keeps_the_newest_few(self):
        self.found["access-a"] = [
            raw(f"a{n:02}", "2026-01-20")
            for n in range(api.RECENT)]
        _, body = call(api.recent, {})
        rows = body["transactions"]
        self.assertEqual(
            len(rows), api.RECENT)
        self.assertEqual(rows[0]["id"], "t1")
        self.assertEqual(
            rows[-1]["id"], "a14")

    def test_item_errors(self):
        self.found["access-a"] = \
            plaid.PlaidError(
                "ITEM_LOGIN_REQUIRED", 400)
        self.found["access-b"] = \
            plaid.PlaidError(
                "PRODUCT_NOT_READY", 400)
        _, body = call(api.recent, {})
        self.assertEqual(body, {
            "items": [
                {"item": "A1",
                 "error": "reconnect"},
                {"item": "B2",
                 "error": "preparing"},
            ],
            "transactions": [],
            "cash": [
                {"currency": "USD",
                 "amount": "59.9"}],
        })
        self.found["access-b"] = \
            plaid.PlaidError("UNREACHABLE")
        _, body = call(api.recent, {})
        self.assertEqual(
            body["items"][1]["error"],
            "unavailable")

    def test_token_gone(self):
        del self.tokens["A1"]
        _, body = call(api.recent, {})
        self.assertEqual(body["items"], [
            {"item": "A1",
             "error": "unavailable"},
            {"item": "B2"},
        ])
        self.assertEqual(
            [r["id"] for r in
             body["transactions"]], ["t1"])
        self.assertIsNone(body["cash"])

    def test_needs_the_token(self):
        res, _ = call(
            api.recent, {}, headers={})
        self.assertEqual(
            res.status_code, 401)
        self.gets.assert_not_called()


class Today(unittest.TestCase):
    def test_is_utc(self):
        self.assertEqual(
            api.today(),
            datetime.datetime.now(
                datetime.timezone.utc).date())


if __name__ == "__main__":
    unittest.main()
