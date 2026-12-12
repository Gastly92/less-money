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
    def test_only_get_accounts(self):
        self.assertEqual(list(triggers()), [(
            "accounts", ["GET"], "ANONYMOUS",
        )])


if __name__ == "__main__":
    unittest.main()
