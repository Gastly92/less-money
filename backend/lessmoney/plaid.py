"""Plaid's API, Sandbox only (roadmap PR
5): the keys come from Key Vault, and
the base URL is fixed here, so no
setting can point this at live data.
Only error codes and request IDs are
ever logged: never tokens, accounts,
merchants or amounts."""
import logging

from . import vault, web

BASE = "https://sandbox.plaid.com"
NAME = "Less Money"
# Fixed, and not personal: one owner.
USER = "owner"
DAYS = 90
PAGE = 250

log = logging.getLogger(__name__)

_keys: dict = {}


class PlaidError(Exception):
    """Plaid refused, or couldn't be
    reached (code "UNREACHABLE")."""

    def __init__(self, code: str):
        super().__init__(code)
        self.code = code


def keys() -> dict:
    """The client ID and Sandbox secret,
    read once per instance; plaid.sh
    restarts the app after changing them.
    """
    if not _keys:
        cid = vault.get("plaid-client-id")
        secret = vault.get("plaid-secret")
        if not cid or not secret:
            raise PlaidError(
                "NOT_CONFIGURED")
        _keys.update({
            "PLAID-CLIENT-ID": cid,
            "PLAID-SECRET": secret,
        })
    return _keys


def call(path: str, body: dict) -> dict:
    try:
        reply = web.send(
            "POST", BASE + path, body,
            keys())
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
    raise PlaidError(code)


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
