/// Driving adapter for dashboards and analyses:
///   GET /odata/analytics/dashboard  (Bearer) -> KPIs, distributions, progress, workload, findings
module uim.sme.presentation.http.analyticscontroller;

import vibe.data.json;
import vibe.http.router : URLRouter;
import vibe.http.server;
import uim.sme.domain;
import uim.sme.ports.usecases;
import uim.sme.presentation.http.security;

final class AnalyticsController
{
    private AuthUseCases auth;
    private AnalyticsUseCases analytics;
    private string corsOrigin;

    this(AuthUseCases auth, AnalyticsUseCases analytics, string corsOrigin)
    {
        this.auth = auth;
        this.analytics = analytics;
        this.corsOrigin = corsOrigin;
    }

    void register(URLRouter router)
    {
        router.get("/odata/analytics/dashboard", (HTTPServerRequest req, HTTPServerResponse res) {
            applySecurityHeaders(res);
            applyCors(req, res, corsOrigin);
            try writeJson(res, 200, serializeToJson(analytics.dashboard(authenticate(auth, req).principal)));
            catch (DomainException e) writeDomainError(res, e);
        });
    }
}
