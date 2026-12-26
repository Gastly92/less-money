"""What the Function app registers with
Azure: only the routes meant to exist."""
import json
import unittest

import function_app


def triggers():
    app = function_app.app
    for f in app.get_functions():
        raw = json.loads(
            f.get_function_json())
        for b in raw["bindings"]:
            if b["type"] == "httpTrigger":
                yield (
                    b["route"],
                    b["methods"],
                    b["authLevel"],
                )


class Routes(unittest.TestCase):
    def test_only_known_routes(self):
        plaid = [
            "link/token", "link/exchange",
            "items", "items/remove",
            "items/reset", "sync",
            "refresh", "recent",
        ]
        want = [(
            "accounts", ["GET"], "ANONYMOUS",
        )] + [
            (r, ["POST"],
             "ANONYMOUS")
            for r in plaid
        ]
        self.assertEqual(
            list(triggers()), want)


if __name__ == "__main__":
    unittest.main()
