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
