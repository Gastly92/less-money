"""Who gets data, and what every response
says about caching."""
import json
import os
import unittest
from unittest import mock

import azure.functions as func

from lessmoney import api, auth

TOKEN = "fake-token-for-tests"
GOOD = {"Authorization": f"Bearer {TOKEN}"}


def get(headers=None):
    return api.accounts(func.HttpRequest(
        "GET",
        "https://x.test/api/accounts",
        headers=headers or {},
        body=b"",
    ))


def configured():
    return mock.patch.dict(
        os.environ,
        {auth.SETTING: auth.digest(TOKEN)})


class Accounts(unittest.TestCase):
    def test_right_token_gets_fakes(self):
        with configured():
            res = get(GOOD)
        self.assertEqual(
            res.status_code, 200)
        self.assertEqual(
            res.mimetype, "application/json")
        body = json.loads(res.get_body())
        self.assertTrue(body["fake"])
        self.assertEqual(
            len(body["accounts"]), 4)

    def test_refusals_look_the_same(self):
        cases = [
            {},
            {"Authorization": "Bearer nope"},
            {"Authorization": TOKEN},
            {"Authorization": "Basic x"},
        ]
        with configured():
            res = [get(h) for h in cases]
        codes = {r.status_code for r in res}
        bodies = {r.get_body() for r in res}
        self.assertEqual(codes, {401})
        self.assertEqual(len(bodies), 1)
        self.assertNotIn(
            b"account", bodies.pop())

    def test_unconfigured_refuses_all(self):
        with mock.patch.dict(
            os.environ, clear=True,
        ):
            res = get(GOOD)
        self.assertEqual(
            res.status_code, 401)

    def test_nothing_is_cached(self):
        with configured():
            for res in (get(GOOD), get()):
                self.assertEqual(
                    res.headers["Cache-Control"],
                    "no-store")

    def test_refusal_names_the_scheme(self):
        with configured():
            res = get()
        self.assertEqual(
            res.headers["WWW-Authenticate"],
            "Bearer")


if __name__ == "__main__":
    unittest.main()
