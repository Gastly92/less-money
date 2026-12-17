"""Who may read data: a request whose
bearer token hashes to the configured
SHA-256 digest. The token itself is never
stored server-side, only its digest, so
the app setting holding it isn't a secret.
"""
import hashlib
import hmac

SETTING = "TOKEN_SHA256"


def digest(token: str) -> str:
    """The hex SHA-256 of a token, as
    `printf %s "$token" | sha256sum` gives
    it in Cloud Shell."""
    data = token.encode()
    return hashlib.sha256(data).hexdigest()


def allowed(header: str | None,
            expected: str | None) -> bool:
    """True when `header` is
    `Bearer <token>` and the token hashes to
    `expected`."""
    if not header:
        return False
    scheme, _, token = header.partition(" ")
    if scheme.lower() != "bearer":
        return False
    return matches(token, expected)


def matches(token: object,
            expected: str | None) -> bool:
    """True when `token` is a string that
    hashes to `expected`. Text UTF-8
    can't encode never matches. False
    when nothing is configured, so a
    missing setting locks everyone out
    rather than letting them in."""
    if not expected or \
            not isinstance(token, str):
        return False
    token = token.strip()
    if not token:
        return False
    try:
        found = digest(token)
    except UnicodeEncodeError:
        # A JSON body can carry a lone
        # surrogate, which UTF-8 can't
        # encode: a wrong token, not a 500.
        return False
    return hmac.compare_digest(
        found, expected.lower())
