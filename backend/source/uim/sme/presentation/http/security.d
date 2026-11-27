/// Bearer-token extraction, JSON responses, error mapping and security headers shared by the
/// HTTP and OData adapters. Authorization itself lives in the application layer.
module uim.sme.presentation.http.security;

import std.conv : to;
import std.string : strip, toLower;
import vibe.data.json;
import vibe.http.server;
import uim.sme.application.dtos;
import uim.sme.domain;
import uim.sme.ports.usecases;

/// The raw bearer token of the request, or "".
string bearerToken(HTTPServerRequest req)
{
    auto h = req.headers.get("Authorization", "");
    enum scheme = "bearer ";
    if (h.length <= scheme.length || h[0 .. scheme.length].toLower != scheme) return "";
    return h[scheme.length .. $].strip;
}

/// Verifies the bearer token (own JWT or XSUAA JWT forwarded by the approuter).
Authentication authenticate(AuthUseCases auth, HTTPServerRequest req)
{
    return auth.authenticate(bearerToken(req));
}

void writeJson(HTTPServerResponse res, int status, Json j)
{
    res.headers["Cache-Control"] = "no-store";
    res.writeBody(j.toString(), status, "application/json;charset=utf-8");
}

/// OData-style error body: {"error":{"code":"404","message":"...","target":"Name"}}
void writeError(HTTPServerResponse res, int status, string msg, string target = "")
{
    Json e = Json.emptyObject;
    e["code"] = status.to!string;
    e["message"] = msg;
    if (target.length) e["target"] = target;
    Json j = Json.emptyObject;
    j["error"] = e;
    if (status == 401) res.headers["WWW-Authenticate"] = `Bearer realm="sme"`;
    writeJson(res, status, j);
}

/// Maps business exceptions to HTTP status codes.
int statusOf(DomainException e)
{
    if (cast(UnauthorizedException) e) return 401;
    if (cast(ForbiddenException) e) return 403;
    if (cast(NotFoundException) e) return 404;
    if (cast(ConflictException) e) return 409;
    return 400;
}

void writeDomainError(HTTPServerResponse res, DomainException e)
{
    auto v = cast(ValidationException) e;
    writeError(res, statusOf(e), e.msg, v ? v.field : "");
}

/// Security headers for every API response.
void applySecurityHeaders(HTTPServerResponse res)
{
    res.headers["X-Content-Type-Options"] = "nosniff";
    res.headers["Referrer-Policy"] = "no-referrer";
    res.headers["X-Frame-Options"] = "DENY";
}

/// CORS for a configured origin (development with `ui5 serve`). Returns true for a preflight
/// that has been answered completely.
bool applyCors(HTTPServerRequest req, HTTPServerResponse res, string origin)
{
    if (!origin.length) return false;
    res.headers["Access-Control-Allow-Origin"] = origin;
    res.headers["Vary"] = "Origin";
    res.headers["Access-Control-Expose-Headers"] = "X-CSRF-Token, WWW-Authenticate";
    if (req.method != HTTPMethod.OPTIONS) return false;
    res.headers["Access-Control-Allow-Methods"] = "GET, POST, PATCH, PUT, DELETE, HEAD, OPTIONS";
    res.headers["Access-Control-Allow-Headers"] = "Authorization, Content-Type, Accept, X-CSRF-Token, OData-Version, OData-MaxVersion";
    res.headers["Access-Control-Max-Age"] = "600";
    res.writeVoidBody();
    return true;
}
