"""The HTTP routes. Every data route checks
the bearer token first; a refusal says
nothing about why, and no response may be
cached. The token is read from the
Authorization header or, for the setup
page, the JSON body: never the URL, so
it can't reach request logs.

The setup page (site/link.html, on GitHub
Pages) calls the Plaid routes from
another origin, so their answers carry
CORS headers for that one origin
(LINK_ORIGIN). It sends no Authorization
header and posts its JSON as text/plain,
so Safari sends no preflight: on Flex
Consumption, Azure answers a preflight
itself, with no CORS headers, before the
code runs. Every Plaid route is a POST
with a JSON body: nothing about an
account ever goes in a URL."""
import json
import logging
import os
import threading
import time
from concurrent.futures import (
    ThreadPoolExecutor)
from datetime import datetime, timedelta
from datetime import timezone

import azure.functions as func

from . import auth, fake, feed, plaid
from . import vault

log = logging.getLogger(__name__)

PRIVATE = {"Cache-Control": "no-store"}
ORIGIN = "LINK_ORIGIN"
REDIRECT = "LINK_REDIRECT"
# The setup page's token, in the body.
TOKEN = "token"
# Per-Item sync errors the app acts on.
RECONNECT = "ITEM_LOGIN_REQUIRED"
RESTART = (
    "TRANSACTIONS_SYNC_MUTATION_DURING"
    "_PAGINATION")
# Plaid's answers when an Item is already
# gone: removing it again is done.
GONE = (
    "ITEM_NOT_FOUND",
    "INVALID_ACCESS_TOKEN",
)
# Seconds before the same Item's bank may
# be asked again (`refresh`). Plaid bills
# each ask on a paid plan.
REFRESH_WAIT = 300
# What `recent` gives: this many
# transactions, from this many days back.
RECENT = 16
RECENT_DAYS = 30
# Calls to Plaid `recent` makes at once:
# the widget gives the whole answer ten
# seconds.
RECENT_CALLS = 8
# Plaid's answer while it's still getting
# a new Item's transactions.
NOT_READY = "PRODUCT_NOT_READY"
# When each Item was last asked, by this
# instance's clock. Requests run on
# several threads.
_asked: dict[str, float] = {}
_asking = threading.Lock()


def cors(req: func.HttpRequest) -> dict:
    """CORS headers when the request
    comes from the setup page's origin."""
    origin = req.headers.get("Origin")
    allowed = os.environ.get(ORIGIN)
    if not allowed or origin != allowed:
        return {}
    return {
        "Access-Control-Allow-Origin":
            allowed,
        "Vary": "Origin",
    }


def respond(status: int,
            body: dict,
            headers: dict | None = None,
            ) -> func.HttpResponse:
    """JSON that no cache keeps."""
    return func.HttpResponse(
        json.dumps(body),
        status_code=status,
        mimetype="application/json",
        headers=PRIVATE | (headers or {}),
    )


def refused() -> func.HttpResponse:
    """The same 401 for a missing, malformed
    or wrong token."""
    return respond(
        401,
        {"error": "unauthorized"},
        {"WWW-Authenticate": "Bearer"},
    )


def signed_in(req: func.HttpRequest,
              ) -> bool:
    header = req.headers.get("Authorization")
    expected = os.environ.get(auth.SETTING)
    return auth.allowed(header, expected)


def accounts(
    req: func.HttpRequest,
) -> func.HttpResponse:
    """GET /api/accounts: the fake summary,
    for a request with the right token."""
    if not signed_in(req):
        return refused()
    return respond(200, fake.summary())


def route(handler):
    """Wraps a Plaid route: CORS, the
    token (header or body), a JSON object
    body, and refusals from Plaid or Key
    Vault as JSON errors."""
    def wrapped(
        req: func.HttpRequest,
    ) -> func.HttpResponse:
        head = cors(req)
        try:
            body = req.get_json()
        except ValueError:
            body = None
        token = None
        if isinstance(body, dict):
            token = body.pop(TOKEN, None)
        expected = os.environ.get(
            auth.SETTING)
        mine = auth.matches(token, expected)
        if not (signed_in(req) or mine):
            res = refused()
            res.headers.update(head)
            return res
        if not isinstance(body, dict):
            return respond(
                400, {"error": "json"}, head)
        try:
            status, out = handler(body)
        except plaid.PlaidError as err:
            status, out = 502, {
                "error": err.code}
        except vault.VaultError:
            status, out = 503, {
                "error": "vault"}
        return respond(status, out, head)
    wrapped.__name__ = handler.__name__
    return wrapped


def unknown() -> tuple:
    return 404, {"error": "unknown item"}


def linked() -> dict[str, dict]:
    """The Items in the environment the
    keys are for, ID to tags: after a
    switch to production, Sandbox's are
    neither listed, synced nor used."""
    env = plaid.env()
    return {
        item: tags for item, tags in
        vault.items().items()
        if tags.get(
            vault.ENV, plaid.SANDBOX) == env
    }


def token(item: object) -> str | None:
    """A linked Item's access token in
    this environment, or None."""
    if not isinstance(item, str) or \
            item not in linked():
        return None
    return vault.item_token(item)


@route
def link_token(body: dict) -> tuple:
    """POST /api/link/token: a Link token
    for a new Item, or {"item": id} to
    reconnect that one. `env` is the
    environment the setup page showed:
    if it isn't the one in use, no token
    is made, so a stale page can't open
    real banks without its warning."""
    now = plaid.env()
    if body.get("env") != now:
        return 409, {
            "error": "env", "env": now}
    redirect = os.environ.get(REDIRECT, "")
    item = body.get("item")
    access = None
    if item is not None:
        access = token(item)
        if not access:
            return unknown()
    link = plaid.link_token(
        redirect, access)
    return 200, {"link_token": link}


@route
def exchange(body: dict) -> tuple:
    """POST /api/link/exchange: stores the
    new Item's access token in Key Vault.
    The token never leaves the server."""
    public = body.get("public_token")
    if not isinstance(public, str) or \
            not public:
        return 400, {"error": "public_token"}
    name = body.get("institution")
    if not isinstance(name, str):
        name = None
    item, access = plaid.exchange(public)
    try:
        vault.save_item(
            item, access, name, plaid.env())
    except vault.VaultError:
        # Plaid has used up the public
        # token, so this is our only copy
        # of the access token. A write
        # Key Vault took but didn't
        # confirm still counts; otherwise
        # end the Item at Plaid, so none
        # is left that the page can't
        # list or remove.
        if saved(item, access):
            return 200, {"item": item}
        undo(item, access)
        raise
    return 200, {"item": item}


def saved(item: str,
          access: str) -> bool | None:
    """Whether Key Vault holds this exact
    token: None if it can't be read."""
    try:
        return vault.item_token(
            item) == access
    except vault.VaultError:
        log.warning(
            "Unsaved Item unreadable")
        return None


def ended(access: str) -> bool:
    """Ends the Item at Plaid: True once
    Plaid confirms it's gone."""
    try:
        plaid.remove(access)
    except plaid.PlaidError as err:
        return err.code in GONE
    return True


def undo(item: str, access: str) -> None:
    """Ends an Item that couldn't be
    stored: at Plaid, then any copy in
    Key Vault. The copy goes only once
    Plaid confirms the Item is gone, so
    a live Item never loses its only
    token. Best effort: the caller
    reports the first failure."""
    if not ended(access):
        log.warning(
            "Unsaved Item left at Plaid")
        return
    try:
        vault.forget_item(item)
    except vault.VaultError:
        log.warning(
            "Unsaved Item's copy kept")


@route
def items(body: dict) -> tuple:
    """POST /api/items: linked Items, and
    which need reconnecting."""
    out = []
    for item, tags in sorted(
            linked().items()):
        entry = {
            "item": item,
            "institution":
                tags.get("institution"),
        }
        try:
            code = plaid.item_error(
                vault.item_token(item))
            entry["reconnect"] = (
                code == RECONNECT)
        except plaid.PlaidError:
            entry["error"] = "unavailable"
        out.append(entry)
    return 200, {
        "items": out, "env": plaid.env()}


@route
def remove(body: dict) -> tuple:
    """POST /api/items/remove: ends the
    Item at Plaid and deletes its token."""
    item = body.get("item")
    access = token(item)
    if not access:
        return unknown()
    try:
        plaid.remove(access)
    except plaid.PlaidError as err:
        # Already gone at Plaid: still
        # delete our copy.
        if err.code not in GONE:
            raise
    vault.forget_item(item)
    return 200, {"removed": item}


@route
def reset(body: dict) -> tuple:
    """POST /api/items/reset: Sandbox's
    way to make an Item need
    reconnecting; refused outside it."""
    if plaid.env() != plaid.SANDBOX:
        return 400, {"error": "sandbox only"}
    item = body.get("item")
    access = token(item)
    if not access:
        return unknown()
    plaid.reset_login(access)
    return 200, {"reset": item}


def sync_one(item: str,
             cursor: str | None) -> dict:
    access = vault.item_token(item)
    if not access:
        return {"item": item,
                "error": "unavailable"}
    try:
        page = feed.page(
            plaid.sync(access, cursor))
        # Every open account, not just
        # those the sync page lists: the
        # app closes any it doesn't name.
        page["accounts"] = [
            feed.account(a) for a in
            plaid.accounts(access)]
    except plaid.PlaidError as err:
        page = {"error": {
            RECONNECT: "reconnect",
            RESTART: "restart",
        }.get(err.code, "unavailable")}
    return {"item": item} | page


@route
def sync(body: dict) -> tuple:
    """POST /api/sync: one page of changes
    for every linked Item.

    The app sends {"cursors": {item:
    cursor}} and keeps the cursors: it
    stores a page's changes before it
    sends that page's cursor back, so no
    change is skipped if it stops midway.
    An Item it doesn't name starts from
    the beginning. Per Item, `more` asks
    for another call; `error` is
    `reconnect` (link it again in
    Safari), `restart` (start this round
    again from the cursor it began with)
    or `unavailable` (try later)."""
    cursors = body.get("cursors") or {}
    if not isinstance(cursors, dict):
        return 400, {"error": "cursors"}
    out = []
    for item in sorted(linked()):
        cursor = cursors.get(item)
        if not isinstance(cursor, str):
            cursor = None
        out.append(sync_one(item, cursor))
    return 200, {"items": out}


def due(item: str) -> bool:
    """Whether the Item's bank may be
    asked now; if so, it counts as asked
    from this moment. Kept in memory: the
    one instance forgets on a restart,
    which at worst allows one ask early."""
    now = time.monotonic()
    with _asking:
        last = _asked.get(item)
        if last is not None and \
                now - last < REFRESH_WAIT:
            return False
        _asked[item] = now
        return True


def rejected(err: plaid.PlaidError) -> bool:
    """Whether Plaid turned the request
    down (a 4xx answer), rather than not
    being reached or failing on its side
    (5xx), where it may still act."""
    return err.status is not None \
        and 400 <= err.status < 500


def refresh_one(item: str) -> dict:
    access = vault.item_token(item)
    if not access:
        return {"item": item,
                "error": "unavailable"}
    if not due(item):
        return {"item": item,
                "asked": False}
    try:
        plaid.refresh(access)
    except plaid.PlaidError as err:
        # Plaid said no: the next try
        # needn't wait. With no answer
        # read, or an error on Plaid's
        # side, it may have taken the
        # request, so the wait stays.
        if rejected(err):
            with _asking:
                _asked.pop(item, None)
        return {"item": item, "error": (
            "reconnect"
            if err.code == RECONNECT
            else "unavailable")}
    return {"item": item, "asked": True}


@route
def refresh(body: dict) -> tuple:
    """POST /api/refresh: asks Plaid to
    fetch every linked Item's newest
    transactions from its bank now. Plaid
    fetches after it answers, so the app
    syncs again a little later. Per Item:
    `asked` is true, or false when it was
    asked in the last REFRESH_WAIT
    seconds; `error` is `reconnect` or
    `unavailable`, as for sync."""
    return 200, {"items": [
        refresh_one(item)
        for item in sorted(linked())]}


def today():
    """The day now, in UTC."""
    return datetime.now(timezone.utc).date()


def recent_one(item: str, start: str,
               end: str) -> tuple:
    """(the Item's status, its rows)."""
    access = vault.item_token(item)
    if not access:
        return {"item": item,
                "error": "unavailable"}, []
    try:
        found = plaid.recent(
            access, start, end, RECENT)
    except plaid.PlaidError as err:
        return {"item": item, "error": {
            RECONNECT: "reconnect",
            NOT_READY: "preparing",
        }.get(err.code, "unavailable")}, []
    return {"item": item}, [
        feed.row(t) for t in found]


def held(item: str) -> list | None:
    """The Item's accounts, or None if
    Plaid didn't give them."""
    access = vault.item_token(item)
    try:
        return plaid.accounts(
            access) if access else None
    except plaid.PlaidError:
        return None


@route
def recent(body: dict) -> tuple:
    """POST /api/recent: the newest
    RECENT transactions across every
    linked Item, newest first, for the
    widget, which keeps no cursors and
    stores nothing else. Only what it
    shows: no accounts, and of their
    balances only Net cash (`cash`, per
    currency; null if an Item's accounts
    couldn't be read, or one Net cash
    comes from has no balance).
    Per Item, `error` is `reconnect` or
    `unavailable`, as for sync, or
    `preparing` while Plaid is still
    getting its transactions: the rows
    then lack that Item's."""
    day = today()
    # A day ahead: the bank's day may be
    # past UTC's.
    start = (day - timedelta(
        days=RECENT_DAYS)).isoformat()
    end = (day + timedelta(
        days=1)).isoformat()
    names = sorted(linked())
    with ThreadPoolExecutor(
            RECENT_CALLS) as pool:
        # Both start before either waits.
        found = pool.map(
            lambda item: recent_one(
                item, start, end), names)
        kept = pool.map(held, names)
        parts, accounts = (
            list(found), list(kept))
    return 200, {
        "items": [part[0] for part in parts],
        "transactions": feed.newest(
            [row for part in parts
             for row in part[1]], RECENT),
        "cash": None if None in accounts
        else feed.net_cash(
            [a for some in accounts
             for a in some]),
    }
