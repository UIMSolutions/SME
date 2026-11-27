/// Populates AppConfig from config/default.json, the environment (SME_*) and VCAP_SERVICES.
module uim.sme.infrastructure.configuration.configloader;

import std.algorithm.iteration : filter, map, splitter;
import std.array : array;
import std.conv : to;
import std.file : exists, readText;
import std.process : environment;
import std.string : strip;
import vibe.data.json;
import uim.sme.infrastructure.configuration.appconfig;

/// Loads the configuration. `env` defaults to the process environment (injectable for tests).
AppConfig loadConfig(string file = "", string[string] env = null)
{
    if (env is null) env = environment.toAA();
    AppConfig c;
    if (!file.length) file = env.get("SME_CONFIG", "config/default.json");
    if (exists(file)) applyJson(c, parseJsonString(readText(file)));
    applyEnv(c, env);
    if (auto vcap = "VCAP_SERVICES" in env)
        if ((*vcap).length) applyVcap(c, parseJsonString(*vcap));
    return c;
}

void applyJson(ref AppConfig c, Json j)
{
    if (j.type != Json.Type.object) return;
    auto s = j["server"];
    if (s.type == Json.Type.object)
    {
        num(s, "port", c.port);
        txt(s, "bind", c.bind);
        txt(s, "corsOrigin", c.corsOrigin);
        txt(s, "frontendDir", c.frontendDir);
    }
    auto st = j["storage"];
    if (st.type == Json.Type.object)
    {
        txt(st, "dataDir", c.dataDir);
        flag(st, "syncWrites", c.syncWrites);
    }
    auto l = j["logging"];
    if (l.type == Json.Type.object) txt(l, "level", c.logLevel);
    auto a = j["auth"];
    if (a.type == Json.Type.object)
    {
        txt(a, "mode", c.auth.mode);
        txt(a, "jwtSecret", c.auth.jwtSecret);
        txt(a, "issuer", c.auth.issuer);
        txt(a, "audience", c.auth.audience);
        num(a, "tokenTtlMinutes", c.auth.tokenTtlMinutes);
        num(a, "leewaySeconds", c.auth.leewaySeconds);
        num(a, "passwordIterations", c.auth.passwordIterations);
    }
    auto b = j["bootstrap"];
    if (b.type == Json.Type.object)
    {
        txt(b, "adminUser", c.bootstrap.adminUser);
        flag(b, "seedDemoData", c.bootstrap.seedDemoData);
    }
}

void applyEnv(ref AppConfig c, string[string] env)
{
    void s(string k, ref string v) { if (auto p = k in env) v = *p; }
    void n(T)(string k, ref T v) { if (auto p = k in env) if ((*p).strip.length) v = (*p).strip.to!T; }
    void b(string k, ref bool v) { if (auto p = k in env) v = *p == "true" || *p == "1" || *p == "yes"; }

    n("PORT", c.port); // Cloud Foundry / Kubernetes convention
    s("SME_BIND", c.bind);
    s("SME_CORS_ORIGIN", c.corsOrigin);
    s("SME_FRONTEND_DIR", c.frontendDir);
    s("SME_DATA_DIR", c.dataDir);
    b("SME_SYNC_WRITES", c.syncWrites);
    s("SME_LOG_LEVEL", c.logLevel);

    s("SME_AUTH_MODE", c.auth.mode);
    s("SME_JWT_SECRET", c.auth.jwtSecret);
    if (auto p = "SME_JWT_PREVIOUS_SECRETS" in env)
        c.auth.jwtPreviousSecrets = (*p).splitter(",").map!(x => x.strip).filter!(x => x.length > 0).array;
    s("SME_JWT_ISSUER", c.auth.issuer);
    s("SME_JWT_AUDIENCE", c.auth.audience);
    n("SME_JWT_TTL_MINUTES", c.auth.tokenTtlMinutes);
    n("SME_JWT_LEEWAY_SECONDS", c.auth.leewaySeconds);
    n("SME_PASSWORD_ITERATIONS", c.auth.passwordIterations);
    s("SME_XSUAA_XSAPPNAME", c.auth.xsappname);
    s("SME_XSUAA_VERIFICATION_KEY", c.auth.verificationKey);

    s("SME_ADMIN_USER", c.bootstrap.adminUser);
    s("SME_ADMIN_PASSWORD", c.bootstrap.adminPassword);
    b("SME_SEED_DEMO_DATA", c.bootstrap.seedDemoData);
}

/// Reads the xsuaa binding and user-provided services tagged "sme-config" (credentials = env names).
void applyVcap(ref AppConfig c, Json vcap)
{
    if (vcap.type != Json.Type.object) return;
    foreach (string label, instances; vcap)
    {
        if (instances.type != Json.Type.array) continue;
        foreach (inst; instances)
        {
            auto cred = inst["credentials"];
            if (cred.type != Json.Type.object) continue;
            if (label == "xsuaa")
            {
                txt(cred, "xsappname", c.auth.xsappname);
                txt(cred, "verificationkey", c.auth.verificationKey);
            }
            else if (hasTag(inst, "sme-config"))
            {
                string[string] env;
                foreach (string k, v; cred)
                    if (v.type == Json.Type.string) env[k] = v.get!string;
                applyEnv(c, env);
            }
        }
    }
}

private bool hasTag(Json inst, string tag)
{
    auto tags = inst["tags"];
    if (tags.type == Json.Type.array)
        foreach (t; tags)
            if (t.type == Json.Type.string && t.get!string == tag) return true;
    return false;
}

private void txt(Json o, string k, ref string v) { if (o[k].type == Json.Type.string) v = o[k].get!string; }
private void flag(Json o, string k, ref bool v) { if (o[k].type == Json.Type.bool_) v = o[k].get!bool; }
private void num(T)(Json o, string k, ref T v) { if (o[k].type == Json.Type.int_) v = o[k].get!long.to!T; }

unittest
{
    AppConfig c;
    applyJson(c, parseJsonString(`{"server":{"port":9000},"auth":{"tokenTtlMinutes":60}}`));
    assert(c.port == 9000 && c.auth.tokenTtlMinutes == 60);
    applyEnv(c, ["PORT": "8081", "SME_JWT_SECRET": "s", "SME_JWT_PREVIOUS_SECRETS": "a, b,"]);
    assert(c.port == 8081 && c.auth.jwtSecret == "s" && c.auth.jwtPreviousSecrets == ["a", "b"]);
    assert(c.effectiveAuthMode == "local" && c.localLoginEnabled && !c.xsuaaEnabled);
    applyVcap(c, parseJsonString(`{"xsuaa":[{"credentials":{"xsappname":"sme!t1","verificationkey":"K"}}],
        "user-provided":[{"tags":["sme-config"],"credentials":{"SME_JWT_SECRET":"from-vcap"}}]}`));
    assert(c.auth.xsappname == "sme!t1" && c.auth.jwtSecret == "from-vcap");
    assert(c.effectiveAuthMode == "hybrid" && c.xsuaaEnabled);
}
