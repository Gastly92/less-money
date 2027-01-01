"""Plaid's accounts and transactions in the
shape the app reads (as the fake
`/api/accounts`, plus each transaction's
category), with only the fields it uses:
no account numbers or masks, no
locations.

Signs follow the app, not Plaid: a
transaction's amount is negative for money
out. A balance is what the source reports:
held for a bank account, owed for a card
or loan. Amounts are strings, so no
cents are lost to floats."""
from decimal import Decimal

from . import plaid

SAVINGS = {
    "savings", "money market", "cd",
    "hsa", "cash management",
}


def kind(account: dict) -> str:
    """checking, savings, credit,
    investment, loan or other."""
    group = account.get("type")
    sub = account.get("subtype")
    if group == "depository":
        return "savings" if sub in SAVINGS \
            else "checking"
    if group in ("credit", "loan"):
        return group
    if group in ("investment",
                 "brokerage"):
        return "investment"
    return "other"


def money(value) -> str | None:
    if value is None:
        return None
    return str(Decimal(str(value)))


def currency(entry: dict) -> str | None:
    return entry.get(
        "iso_currency_code") or entry.get(
        "unofficial_currency_code")


def account(raw: dict) -> dict:
    balances = raw.get("balances") or {}
    return {
        "id": raw["account_id"],
        "name": raw.get("name") or "",
        "kind": kind(raw),
        "balance": money(
            balances.get("current")),
        "currency": currency(balances),
    }


def transaction(raw: dict) -> dict:
    # 0 - x, not -x: no "-0".
    out = Decimal(0) - Decimal(
        str(raw["amount"]))
    # Plaid's guess, null when it has none.
    guess = raw.get(
        "personal_finance_category") or {}
    return {
        "id": raw["transaction_id"],
        "account": raw["account_id"],
        "payee": raw.get("merchant_name")
            or raw.get("name") or "",
        "amount": str(out),
        "currency": currency(raw),
        "date": raw.get("authorized_date")
            or raw["date"],
        "pending": bool(
            raw.get("pending")),
        # The pending transaction this
        # posted one replaces, if any.
        "replaces": raw.get(
            "pending_transaction_id"),
        # E.g. LOAN_PAYMENTS, and
        # LOAN_PAYMENTS_CREDIT_CARD_PAYMENT.
        "category": guess.get("primary"),
        "detail": guess.get("detailed"),
    }


def row(raw: dict) -> dict:
    """A transaction as the widget shows
    it: no account, no category, nothing it
    replaces."""
    full = transaction(raw)
    return {
        key: full[key] for key in (
            "id", "payee", "amount",
            "currency", "date", "pending")}


def newest(rows: list, count: int) -> list:
    """The `count` newest of `rows`. Ties
    (a source gives only the day) go by
    ID, as in the app, so the order is
    the same every time."""
    by_id = sorted(
        rows, key=lambda r: r["id"])
    return sorted(
        by_id, key=lambda r: r["date"],
        reverse=True)[:count]


def net_cash(accounts: list) -> list | None:
    """Checking minus what's owed on
    credit cards, per currency, A to Z, as
    the app's overview has it: no account
    on its own. None if one it comes from
    has no balance: the sum would pass for
    a whole one."""
    sums: dict[str, Decimal] = {}
    for entry in map(account, accounts):
        sign = {"checking": 1,
                "credit": -1}.get(
            entry["kind"])
        if sign and entry["balance"] is None:
            return None
        if sign:
            code = entry["currency"] \
                or "USD"
            sums[code] = sums.get(
                code, Decimal(0)
            ) + sign * Decimal(
                entry["balance"])
    return [
        {"currency": code,
         "amount": str(sums[code])}
        for code in sorted(sums)]


def page(raw: dict) -> dict:
    """One /transactions/sync page.
    `cursor` is empty while Plaid is
    still preparing the Item: send no
    cursor next time."""
    return {
        "accounts": [
            account(a) for a in
            raw.get("accounts", [])],
        "added": [
            transaction(t) for t in
            raw.get("added", [])],
        "modified": [
            transaction(t) for t in
            raw.get("modified", [])],
        "removed": [
            t["transaction_id"] for t in
            raw.get("removed", [])],
        "cursor": raw.get(
            "next_cursor", ""),
        "more": bool(
            raw.get("has_more")),
        # Plaid hasn't got the Item's
        # transactions yet.
        "preparing": raw.get(
            "transactions_update_status")
            == "NOT_READY",
        # Which of Plaid's lists of
        # categories these are from. An app
        # whose rows came without one reads
        # the history again for them.
        "taxonomy": plaid.TAXONOMY,
        # Plaid has the Item's whole
        # history. Any other status, or
        # none, doesn't say so.
        "complete": raw.get(
            "transactions_update_status")
            == "HISTORICAL_UPDATE_COMPLETE",
    }
