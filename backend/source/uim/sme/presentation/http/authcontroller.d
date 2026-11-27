/// Driving adapter for authentication (JSON over HTTP):
///   POST /odata/auth/login     {Username, Password} -> JWT + session
///   POST /odata/auth/refresh   (Bearer) -> new JWT, old one revoked
///   POST /odata/auth/logout    (Bearer) -> token revoked
///   GET  /odata/auth/me        (Bearer) -> session (user, auth method, expiry)
///   POST /odata/auth/password  (Bearer) {CurrentPassword, NewPassword}
///   GET  /odata/auth/config    -> which sign-in methods the UI should offer
module uim.sme.presentation.http.authcontroller;

import core.time : msecs;
import vibe.core.core : sleep;
import vibe.data.json;
import vibe.http.router : URLRouter;
import vibe.http.server;
import vibe.stream.operations : readAllUTF8;
import uim.sme.application.dtos;
import uim.sme.domain;
import uim.sme.ports.usecases;
import uim.sme.presentation.http.security;
import uim.sme.presentation.odata.mapper;

final class AuthController
{
    private enum prefix = "/odata/auth";
    private AuthUseCases auth;
    private bool localLogin, xsuaaLogin;
    private string corsOrigin;

    this(AuthUseCases auth, bool localLogin, bool xsuaaLogin, string corsOrigin)
    {
        this.auth = auth;
        this.localLogin = localLogin;
        this.xsuaaLogin = xsuaaLogin;
        this.corsOrigin = corsOrigin;
    }

    void register(URLRouter router)
    {
        router.any(prefix ~ "/*", (HTTPServerRequest req, HTTPServerResponse res) {
            if (applyCors(req, res, corsOrigin)) return;
            applySecurityHeaders(res);
        });
        router.post(prefix ~ "/login", &login);
        router.post(prefix ~ "/refresh", &refresh);
        router.post(prefix ~ "/logout", &logout);
        router.get(prefix ~ "/me", &me);
        router.post(prefix ~ "/password", &password);
        router.get(prefix ~ "/config", &config);
    }

    private void login(HTTPServerRequest req, HTTPServerResponse res)
    {
        try
        {
            auto b = readBody(req);
            writeJson(res, 200, tokenJson(auth.login(str(b, "Username"), str(b, "Password"))));
        }
        catch (UnauthorizedException e)
        {
            sleep(400.msecs); // slows down password guessing without blocking other requests
            writeError(res, 401, e.msg);
        }
        catch (DomainException e) writeDomainError(res, e);
        catch (JSONException e) writeError(res, 400, "Invalid JSON body");
    }

    private void refresh(HTTPServerRequest req, HTTPServerResponse res)
    {
        handle(res, { writeJson(res, 200, tokenJson(auth.refresh(authenticate(auth, req)))); });
    }

    private void logout(HTTPServerRequest req, HTTPServerResponse res)
    {
        handle(res, {
            auth.logout(authenticate(auth, req));
            res.statusCode = 204;
            res.writeVoidBody();
        });
    }

    private void me(HTTPServerRequest req, HTTPServerResponse res)
    {
        handle(res, { writeJson(res, 200, sessionJson(auth.session(authenticate(auth, req)))); });
    }

    private void password(HTTPServerRequest req, HTTPServerResponse res)
    {
        handle(res, {
            auto who = authenticate(auth, req).principal;
            auto b = readBody(req);
            auth.changePassword(who, PasswordChange(str(b, "CurrentPassword"), str(b, "NewPassword")));
            res.statusCode = 204;
            res.writeVoidBody();
        });
    }

    private void config(HTTPServerRequest req, HTTPServerResponse res)
    {
        Json j = Json.emptyObject;
        j["localLogin"] = localLogin;
        j["xsuaaLogin"] = xsuaaLogin;
        j["tokenType"] = "JWT";
        writeJson(res, 200, j);
    }

    private void handle(HTTPServerResponse res, scope void delegate() action)
    {
        try action();
        catch (DomainException e) writeDomainError(res, e);
        catch (JSONException e) writeError(res, 400, "Invalid JSON body");
    }

    private static Json readBody(HTTPServerRequest req)
    {
        auto s = req.bodyReader.readAllUTF8(false, 16 * 1024);
        auto j = s.length ? parseJsonString(s) : Json.emptyObject;
        if (j.type != Json.Type.object) throw new JSONException("object expected");
        return j;
    }

    private static string str(Json o, string k)
    {
        return o[k].type == Json.Type.string ? o[k].get!string : "";
    }

    static Json sessionJson(SessionInfo s)
    {
        Json j = Json.emptyObject;
        j["user"] = toOData(s.user);
        j["authMethod"] = s.authMethod;
        j["expiresAt"] = s.expiresAt;
        return j;
    }

    /// OAuth2-style token response plus the session.
    static Json tokenJson(LoginResult r)
    {
        auto j = sessionJson(r.session);
        j["access_token"] = r.accessToken;
        j["token_type"] = r.tokenType;
        j["expires_in"] = r.expiresIn;
        return j;
    }
}
