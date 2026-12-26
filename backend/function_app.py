"""Less Money's Azure Function app. Routes
are anonymous to Azure: each checks the
app's own bearer token (lessmoney.auth),
so there are no Azure function keys to
manage."""
import azure.functions as func

from lessmoney import api

app = func.FunctionApp(
    http_auth_level=func.AuthLevel.ANONYMOUS)

app.route(
    route="accounts", methods=["GET"],
)(api.accounts)

# Plaid (docs/BACKEND.md): POST
# only. The setup page sends no
# preflight (lessmoney/api.py).
PLAID = {
    "link/token": api.link_token,
    "link/exchange": api.exchange,
    "items": api.items,
    "items/remove": api.remove,
    "items/reset": api.reset,
    "sync": api.sync,
    "refresh": api.refresh,
    "recent": api.recent,
}
for path, handler in PLAID.items():
    app.route(
        route=path,
        methods=["POST"],
    )(handler)
