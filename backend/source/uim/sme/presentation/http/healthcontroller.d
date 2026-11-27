/// Liveness endpoint for Cloud Foundry / Kubernetes health checks.
module uim.sme.presentation.http.healthcontroller;

import vibe.http.router : URLRouter;
import vibe.http.server;

final class HealthController
{
    void register(URLRouter router)
    {
        router.get("/healthz", (HTTPServerRequest req, HTTPServerResponse res) {
            res.headers["Cache-Control"] = "no-store";
            res.writeBody("ok", "text/plain");
        });
    }
}
