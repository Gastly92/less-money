"""A stand-in for web.send that records
each request and plays back replies."""
from lessmoney import web


class Web:
    def __init__(self, *replies):
        self.replies = list(replies)
        self.sent = []

    def __call__(self, method, url,
                 body=None, headers=None):
        self.sent.append(
            (method, url, body, headers))
        reply = self.replies.pop(0)
        if isinstance(reply, Exception):
            raise reply
        status, body = reply
        res = web.Reply(status, b"")
        res.body = body
        return res
