"""Secrets in the app's Key Vault: the
Plaid keys the maintainer stores with
infra/plaid.sh, and each linked Item's
access token, which only this app ever
reads. The app signs in as its own
managed identity; there is no key.

Item tokens are secrets named
`item-<item_id>`, tagged with the
institution's name for the setup page
and the Plaid environment the Item is
in (`env`; none on Items linked before
roadmap 6, all in Sandbox).
"""
import os
import re
import time
import urllib.parse

from . import web

SETTING = "KEY_VAULT_URL"
API = "api-version=7.4"
SCOPE = "https://vault.azure.net"
PREFIX = "item-"
ENV = "env"
# Plaid's IDs are letters and digits;
# anything else never reaches a URL.
ITEM = re.compile(r"[A-Za-z0-9]{1,100}")


class VaultError(Exception):
    """Key Vault or the identity refused,
    or the vault isn't configured."""


_token: dict = {}


def access() -> str:
    """A bearer token for Key Vault from
    the app's managed identity, reused
    until five minutes before it ends."""
    if _token.get("until", 0) > time.time():
        return _token["value"]
    endpoint = os.environ.get(
        "IDENTITY_ENDPOINT")
    secret = os.environ.get(
        "IDENTITY_HEADER")
    if not endpoint or not secret:
        raise VaultError("no identity")
    query = urllib.parse.urlencode({
        "resource": SCOPE,
        "api-version": "2019-08-01",
    })
    reply = web.send(
        "GET", f"{endpoint}?{query}",
        headers={
            "X-IDENTITY-HEADER": secret})
    token = reply.body.get("access_token")
    if not reply.ok or not token:
        raise VaultError(
            f"identity: {reply.status}")
    ends = int(reply.body.get(
        "expires_on", 0))
    _token.update(
        value=token, until=ends - 300)
    return token


def call(method: str, path: str,
         body: dict | None = None,
         ) -> web.Reply:
    base = os.environ.get(SETTING)
    if not base:
        raise VaultError("no vault")
    url = path if path.startswith(
        "https://") else (
        f"{base.rstrip('/')}/{path}?{API}")
    return web.send(
        method, url, body, {
            "Authorization":
                f"Bearer {access()}"})


def get(name: str) -> str | None:
    """A secret's value, or None if it
    doesn't exist."""
    reply = call("GET", f"secrets/{name}")
    if reply.status == 404:
        return None
    if not reply.ok:
        raise VaultError(
            f"get: {reply.status}")
    return reply.body.get("value")


def put(name: str, value: str,
        tags: dict) -> None:
    reply = call(
        "PUT", f"secrets/{name}",
        {"value": value, "tags": tags})
    if not reply.ok:
        raise VaultError(
            f"put: {reply.status}")


def delete(name: str) -> None:
    """Deletes a secret; one already gone
    is fine."""
    reply = call(
        "DELETE", f"secrets/{name}")
    if not reply.ok and \
            reply.status != 404:
        raise VaultError(
            f"delete: {reply.status}")


def names() -> dict[str, dict]:
    """Every secret's name and tags,
    following Key Vault's pages."""
    found = {}
    path = "secrets"
    while path:
        reply = call("GET", path)
        if not reply.ok:
            raise VaultError(
                f"list: {reply.status}")
        for item in reply.body.get(
                "value", []):
            name = item["id"].rsplit(
                "/", 1)[-1]
            found[name] = item.get(
                "tags") or {}
        path = reply.body.get("nextLink")
    return found


def valid(item: object) -> bool:
    return isinstance(item, str) and \
        ITEM.fullmatch(item) is not None


def items() -> dict[str, dict]:
    """Linked Items: ID to tags."""
    return {
        n[len(PREFIX):]: tags
        for n, tags in names().items()
        if n.startswith(PREFIX)
    }


def item_token(item: str) -> str | None:
    """The Item's access token, or None
    for an unknown or malformed ID."""
    if not valid(item):
        return None
    return get(PREFIX + item)


def save_item(item: str, token: str,
              institution: str | None,
              env: str) -> None:
    if not valid(item):
        raise VaultError("bad item id")
    tags = {ENV: env}
    if institution:
        tags["institution"] = (
            institution[:100])
    put(PREFIX + item, token, tags)


def forget_item(item: str) -> None:
    delete(PREFIX + item)
