"""The HTTP routes. Every data route checks
the bearer token first; a refusal says
nothing about why, and no response may be
cached. The token is read only from the
Authorization header, never the URL, so
it can't reach request logs."""
import json
import os

import azure.functions as func

from . import auth, fake

PRIVATE = {"Cache-Control": "no-store"}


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


def accounts(
    req: func.HttpRequest,
) -> func.HttpResponse:
    """GET /api/accounts: the fake summary,
    for a request with the right token."""
    header = req.headers.get("Authorization")
    expected = os.environ.get(auth.SETTING)
    if not auth.allowed(header, expected):
        return refused()
    return respond(200, fake.summary())
