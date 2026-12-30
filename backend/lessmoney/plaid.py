"""Plaid's API. The keys and which of
Plaid's environments to use come from
Key Vault, where infra/plaid.sh puts
them: Sandbox (made-up banks, roadmap 5)
unless it says production (real banks,
roadmap 6). The two addresses are fixed
here, so no setting can point the app
anywhere else. Only error codes and
request IDs are ever logged: never
tokens, accounts, merchants or
amounts."""
import json
import logging
import threading
from typing import NamedTuple

from . import vault, web

SANDBOX = "sandbox"
HOSTS = {
    SANDBOX: "https://sandbox.plaid.com",
    "production":
        "https://production.plaid.com",
}
NAME = "Less Money"
# Fixed, and not personal: one owner.
USER = "owner"
# Of history, for a new Item: Plaid's most.
# It can't be changed on a linked one.
DAYS = 730
# Which list of categories Plaid sends.
# Pinned: a team's default depends on when
# it joined.
TAXONOMY = "v2"
PAGE = 250

log = logging.getLogger(__name__)

# The configuration, once read: one
# object, set once per instance. Requests
# run on several threads, so the first
# read happens under the lock and every
# request after it gets the same object.
_cache: dict = {}
_lock = threading.Lock()


class PlaidError(Exception):
    """Plaid refused, or couldn't be
    reached (code "UNREACHABLE"). `status`
    is Plaid's HTTP status, if it
    answered."""

    def __init__(self, code: str,
                 status: int | None = None):
        super().__init__(code)
        self.code = code
        self.status = status


class Config(NamedTuple):
    """Which environment, and its keys as
    the headers Plaid takes."""
    env: str
    headers: dict


def read() -> Config:
    """plaid.sh's `plaid-config`: the
    environment, client ID and secret as
    one JSON secret, so a switch changes
    all three at once or none. Before
    roadmap 6 there were only
    `plaid-client-id` and `plaid-secret`,
    for Sandbox: read those when it's
    missing."""
    raw = vault.get("plaid-config")
    if raw is None:
        found = {
            "env": SANDBOX,
            "client_id":
                vault.get("plaid-client-id"),
            "secret":
                vault.get("plaid-secret"),
        }
    else:
        try:
            found = json.loads(raw)
        except ValueError:
            found = None
    if not isinstance(found, dict):
        raise PlaidError("NOT_CONFIGURED")
    env = found.get("env")
    cid = found.get("client_id")
    secret = found.get("secret")
    if env not in HOSTS or not all(
        isinstance(v, str) and v
        for v in (cid, secret)
    ):
        raise PlaidError("NOT_CONFIGURED")
    return Config(env, {
        "PLAID-CLIENT-ID": cid,
        "PLAID-SECRET": secret,
    })


def config() -> Config:
    """The configuration, read once per
    instance and never replaced, so no
    request sees two environments;
    plaid.sh restarts the app after
    changing it."""
    with _lock:
        if "config" not in _cache:
            _cache["config"] = read()
        return _cache["config"]


def env() -> str:
    """Which environment the keys are for:
    "sandbox" or "production"."""
    return config().env


def call(path: str, body: dict) -> dict:
    now = config()
    try:
        reply = web.send(
            "POST", HOSTS[now.env] + path,
            body, now.headers)
    except OSError as err:
        log.warning(
            "Plaid %s unreachable: %s",
            path, type(err).__name__)
        raise PlaidError(
            "UNREACHABLE") from err
    if reply.ok:
        return reply.body
    code = str(reply.body.get(
        "error_code", reply.status))
    log.warning(
        "Plaid %s: %s (request %s)", path,
        code, reply.body.get("request_id"))
    raise PlaidError(code, reply.status)


def link_token(redirect: str,
               access: str | None = None,
               ) -> str:
    """A Link token: for a new Item, or
    with `access` to reconnect that one
    (update mode)."""
    body = {
        "client_name": NAME,
        "language": "en",
        "country_codes": ["US"],
        "user": {"client_user_id": USER},
        "redirect_uri": redirect,
    }
    if access:
        body["access_token"] = access
    else:
        body["products"] = ["transactions"]
        body["transactions"] = {
            "days_requested": DAYS}
    return call(
        "/link/token/create",
        body)["link_token"]


def exchange(public: str) -> tuple:
    """(item_id, access_token) for Link's
    public token."""
    res = call(
        "/item/public_token/exchange",
        {"public_token": public})
    return res["item_id"], \
        res["access_token"]


def sync(access: str,
         cursor: str | None) -> dict:
    """One page of changes after
    `cursor` (from the start if None)."""
    body = {
        "access_token": access,
        "count": PAGE,
        "options": {
            "personal_finance_category"
            "_version": TAXONOMY},
    }
    if cursor:
        body["cursor"] = cursor
    return call(
        "/transactions/sync", body)


def accounts(access: str) -> list:
    """Every account on the Item, with
    its balance. /transactions/sync lists
    only accounts with transactions in
    that reply, never investment ones."""
    return call(
        "/accounts/get",
        {"access_token": access},
    ).get("accounts", [])


def recent(access: str, start: str,
           end: str, count: int) -> list:
    """Up to `count` of the Item's
    transactions dated `start` to `end`
    (YYYY-MM-DD), pending ones too. Part
    of Transactions, which Plaid bills by
    the Item, not the request."""
    return call("/transactions/get", {
        "access_token": access,
        "start_date": start,
        "end_date": end,
        "options": {
            "count": count, "offset": 0},
    }).get("transactions", [])


def refresh(access: str) -> None:
    """Asks Plaid to fetch the Item's
    newest transactions from its bank
    now, not on Plaid's own schedule
    (the Transactions Refresh add-on:
    in the Trial, billed per request on
    paid plans). Plaid answers at once
    and fetches after; a later sync has
    what it found."""
    call("/transactions/refresh",
         {"access_token": access})


def item_error(access: str) -> str | None:
    """The Item's error code, if any, e.g.
    ITEM_LOGIN_REQUIRED."""
    item = call(
        "/item/get",
        {"access_token": access})["item"]
    error = item.get("error") or {}
    return error.get("error_code")


def remove(access: str) -> None:
    call("/item/remove",
         {"access_token": access})


def reset_login(access: str) -> None:
    """Sandbox only: makes the Item need
    reconnecting, to try that path."""
    call("/sandbox/item/reset_login",
         {"access_token": access})
