"""JSON over HTTPS with the standard
library: Plaid, Key Vault and the app's
managed identity all speak it. Tests
replace `send` with a fake."""
import json
import urllib.error
import urllib.request
from decimal import Decimal

# Seconds before a call gives up; Plaid
# answers in well under one.
TIMEOUT = 20


class Reply:
    """A status and the decoded body.
    Numbers decode as Decimal, so amounts
    keep their exact cents."""

    def __init__(self, status: int,
                 raw: bytes):
        self.status = status
        self.body = decode(raw)

    @property
    def ok(self) -> bool:
        return 200 <= self.status < 300


def decode(raw: bytes) -> dict:
    """The JSON object in `raw`, or {} for
    an empty or non-object body."""
    try:
        data = json.loads(
            raw or b"{}",
            parse_float=Decimal)
    except ValueError:
        return {}
    return data if isinstance(
        data, dict) else {}


def send(method: str, url: str,
         body: dict | None = None,
         headers: dict | None = None,
         ) -> Reply:
    """One request. A refusal (4xx, 5xx)
    is a Reply too; only a network failure
    raises (OSError)."""
    data = None
    head = dict(headers or {})
    if body is not None:
        data = json.dumps(
            body, default=str).encode()
        head["Content-Type"] = (
            "application/json")
    req = urllib.request.Request(
        url, data=data, headers=head,
        method=method)
    try:
        with urllib.request.urlopen(
            req, timeout=TIMEOUT,
        ) as res:
            return Reply(
                res.status, res.read())
    except urllib.error.HTTPError as err:
        return Reply(err.code, err.read())
