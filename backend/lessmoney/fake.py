"""Made-up accounts and transactions: the
only data this Function serves until real
sync (roadmap PR 5). Nothing here is, or
looks like, a real account."""

ACCOUNTS = [
    {
        "id": "fake-checking",
        "name": "Everyday Checking",
        "kind": "checking",
        "balance": "1250.40",
        "currency": "USD",
    },
    {
        "id": "fake-card",
        "name": "Travel Card",
        "kind": "credit",
        "balance": "-312.18",
        "currency": "USD",
    },
    {
        "id": "fake-savings",
        "name": "Rainy Day",
        "kind": "savings",
        "balance": "5000.00",
        "currency": "USD",
    },
    {
        "id": "fake-brokerage",
        "name": "Index Fund",
        "kind": "investment",
        "balance": "8421.77",
        "currency": "USD",
    },
]

TRANSACTIONS = [
    {
        "id": "fake-1",
        "account": "fake-card",
        "payee": "Corner Cafe",
        "amount": "-4.75",
        "currency": "USD",
        "date": "2026-12-10",
        "pending": True,
    },
    {
        "id": "fake-2",
        "account": "fake-checking",
        "payee": "Paycheck",
        "amount": "2100.00",
        "currency": "USD",
        "date": "2026-12-09",
        "pending": False,
    },
    {
        "id": "fake-3",
        "account": "fake-card",
        "payee": "Green Grocer",
        "amount": "-58.20",
        "currency": "USD",
        "date": "2026-12-08",
        "pending": False,
    },
]


def summary() -> dict:
    """What `GET /api/accounts` returns.
    `fake` says so, so no client mistakes it
    for synced data."""
    return {
        "fake": True,
        "accounts": ACCOUNTS,
        "transactions": TRANSACTIONS,
    }
