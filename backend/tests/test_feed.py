"""Plaid's data in the app's shape: signs,
kinds, currencies, and only the fields
the app shows."""
import unittest
from decimal import Decimal

from lessmoney import feed


def acct(group, sub=None, **more):
    return {"account_id": "a",
            "type": group,
            "subtype": sub} | more


class Kinds(unittest.TestCase):
    def test_kinds(self):
        cases = {
            ("depository", "checking"):
                "checking",
            ("depository", "paypal"):
                "checking",
            ("depository", "savings"):
                "savings",
            ("depository", "cd"): "savings",
            ("credit", "credit card"):
                "credit",
            ("loan", "student"): "loan",
            ("investment", "401k"):
                "investment",
            ("brokerage", None):
                "investment",
            ("other", None): "other",
        }
        for (group, sub), want in \
                cases.items():
            self.assertEqual(
                feed.kind(acct(group, sub)),
                want, (group, sub))


class Accounts(unittest.TestCase):
    def test_only_shown_fields(self):
        raw = acct(
            "credit", "credit card",
            name="Plaid Credit Card",
            mask="3333",
            official_name="Official",
            balances={
                "current": Decimal("410"),
                "available": Decimal("2"),
                "iso_currency_code": "USD",
            })
        self.assertEqual(feed.account(raw), {
            "id": "a",
            "name": "Plaid Credit Card",
            "kind": "credit",
            "balance": "410",
            "currency": "USD",
        })

    def test_missing_balance(self):
        out = feed.account(acct(
            "depository", "checking",
            balances={
                "current": None,
                "iso_currency_code": None,
                "unofficial_currency_code":
                    "BTC"}))
        self.assertIsNone(out["balance"])
        self.assertEqual(
            out["currency"], "BTC")
        self.assertEqual(out["name"], "")

    def test_no_balances(self):
        out = feed.account(acct("other"))
        self.assertIsNone(out["balance"])
        self.assertIsNone(out["currency"])


def txn(**more):
    return {
        "transaction_id": "t",
        "account_id": "a",
        "amount": Decimal("12.5"),
        "iso_currency_code": "USD",
        "date": "2026-12-10",
        "pending": False,
        "location": {"city": "X"},
    } | more


class Transactions(unittest.TestCase):
    def test_money_out_is_negative(self):
        out = feed.transaction(txn(
            merchant_name="Cafe",
            name="CAFE 123",
            authorized_date="2026-12-09",
            pending_transaction_id="p",
            personal_finance_category={
                "primary": "FOOD_AND_DRINK",
                "detailed":
                    "FOOD_AND_DRINK_COFFEE",
                "confidence_level": "LOW",
                "version": "v2"}))
        self.assertEqual(out, {
            "id": "t",
            "account": "a",
            "payee": "Cafe",
            "amount": "-12.5",
            "currency": "USD",
            "date": "2026-12-09",
            "pending": False,
            "replaces": "p",
            "category": "FOOD_AND_DRINK",
            "detail":
                "FOOD_AND_DRINK_COFFEE",
        })

    def test_no_category(self):
        for more in (
            {},
            {"personal_finance_category":
                None},
            {"personal_finance_category": {
                "primary": None,
                "detailed": None}},
        ):
            out = feed.transaction(
                txn(**more))
            self.assertIsNone(
                out["category"])
            self.assertIsNone(out["detail"])

    def test_widget_gets_no_category(self):
        self.assertEqual(
            set(feed.row(txn())), {
                "id", "payee", "amount",
                "currency", "date",
                "pending"})

    def test_money_in_and_zero(self):
        refund = feed.transaction(
            txn(amount=Decimal("-3.10")))
        self.assertEqual(
            refund["amount"], "3.10")
        zero = feed.transaction(
            txn(amount=0))
        self.assertEqual(
            zero["amount"], "0")

    def test_payee_falls_back(self):
        named = feed.transaction(
            txn(merchant_name=None,
                name="Transfer"))
        self.assertEqual(
            named["payee"], "Transfer")
        self.assertEqual(
            feed.transaction(txn())["payee"],
            "")
        self.assertEqual(
            feed.transaction(txn())["date"],
            "2026-12-10")
        self.assertIsNone(
            feed.transaction(
                txn())["replaces"])


class Pages(unittest.TestCase):
    def test_page(self):
        out = feed.page({
            "accounts": [acct("credit")],
            "added": [txn()],
            "modified": [txn(pending=True)],
            "removed": [{
                "transaction_id": "gone",
                "account_id": "a"}],
            "next_cursor": "c2",
            "has_more": True,
        })
        self.assertEqual(
            out["removed"], ["gone"])
        self.assertTrue(
            out["modified"][0]["pending"])
        self.assertEqual(out["cursor"], "c2")
        self.assertTrue(out["more"])
        self.assertEqual(
            len(out["accounts"]), 1)

    def test_empty_page(self):
        self.assertEqual(feed.page({}), {
            "accounts": [], "added": [],
            "modified": [], "removed": [],
            "cursor": "", "more": False,
            "preparing": False,
            "taxonomy": "v2",
            "complete": False,
        })

    def test_preparing(self):
        out = feed.page({
            "transactions_update_status":
                "NOT_READY"})
        self.assertTrue(out["preparing"])
        done = feed.page({
            "transactions_update_status":
                "INITIAL_UPDATE_COMPLETE"})
        self.assertFalse(done["preparing"])

    def test_complete(self):
        for status, whole in (
            ("HISTORICAL_UPDATE_COMPLETE",
                True),
            ("INITIAL_UPDATE_COMPLETE",
                False),
            ("TRANSACTIONS_UPDATE_STATUS"
                "_UNKNOWN", False),
            ("NOT_READY", False),
        ):
            out = feed.page({
                "transactions_update_status":
                    status})
            self.assertEqual(
                out["complete"], whole,
                status)


class NetCash(unittest.TestCase):
    def test_per_currency(self):
        def one(group, amount, code,
                sub="checking"):
            return {
                "account_id": "x",
                "type": group,
                "subtype": sub,
                "balances": {
                    "current": amount,
                    "iso_currency_code":
                        code}}
        self.assertEqual(feed.net_cash([
            one("depository", 10, "USD"),
            one("credit", 25.5, None),
            one("depository", 7, "EUR"),
            one("depository", 99, "USD",
                "savings"),
            one("loan", 99, "USD"),
        ]), [
            {"currency": "EUR",
             "amount": "7"},
            {"currency": "USD",
             "amount": "-15.5"},
        ])
        self.assertEqual(
            feed.net_cash([]), [])
        # A missing balance leaves it out,
        # unless it's in no sum anyway.
        held = one("depository", 100, "USD")
        self.assertIsNone(feed.net_cash([
            held, one("credit", None, "USD"),
        ]))
        self.assertEqual(feed.net_cash([
            held, one("loan", None, "USD"),
            one("credit", 0, "USD"),
        ]), [{"currency": "USD",
              "amount": "100"}])


if __name__ == "__main__":
    unittest.main()
