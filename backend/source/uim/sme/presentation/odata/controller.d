/// Driving adapter: OData v4 (JSON) over HTTP at /odata/v4/sme. Talks only to the use-case
/// ports. Every entity set is described once (EntitySet) and served by one generic routine:
///   GET    /odata/v4/sme/                 service document
///   GET    /odata/v4/sme/$metadata        CSDL
///   GET    /odata/v4/sme/<Set>[?query]    collection ($filter, $search, $orderby, $top, $skip, $count, $select)
///   GET    /odata/v4/sme/<Set>/$count     number of entities
///   POST   /odata/v4/sme/<Set>            create
///   GET    /odata/v4/sme/<Set>('<id>')    read
///   PATCH  /odata/v4/sme/<Set>('<id>')    partial update (PUT: full replacement)
///   DELETE /odata/v4/sme/<Set>('<id>')    delete
///   GET    /odata/v4/sme/<Set>('<id>')/<Other>   entities of <Other> that reference this one
///                                             (inverse of the @Ref annotations, e.g.
///                                             ProductGroups('g')/Products, Themes('t')/Experts)
///   GET    /odata/v4/sme/Search(Query='<text>')  global search (function import), $top
module uim.sme.presentation.odata.controller;

import std.algorithm.iteration : map;
import std.array : array;
import std.conv : to;
import std.regex : ctRegex, matchFirst;
import std.uri : decodeComponent;
import vibe.data.json;
import vibe.http.common : HTTPMethod;
import vibe.http.router : URLRouter;
import vibe.http.server;
import vibe.stream.operations : readAllUTF8;
import std.typecons : Nullable, nullable;
import std.algorithm.searching : canFind;
import std.traits : getUDAs, hasUDA;
import uim.sme.application.dtos;
import uim.sme.domain;
import uim.sme.infrastructure.serialization.jsonfields : jsonToField;
import uim.sme.ports.usecases;
import uim.sme.presentation.http.security;
import uim.sme.presentation.odata.mapper;
import uim.sme.presentation.odata.metadata;
import uim.sme.presentation.odata.query;

final class ODataController
{
    enum prefix = "/odata/v4/sme";

    private struct EntitySet
    {
        Json[] delegate(Principal) list;
        Json delegate(Principal, string) get;
        Json delegate(Principal, Json) create;
        Json delegate(Principal, string, Json, bool replace) update;
        void delegate(Principal, string) remove;
    }

    private alias NavFn = Json[] delegate(Principal, string parentId);

    private AuthUseCases auth;
    private SearchUseCases searcher;
    private string corsOrigin;
    private EntitySet[string] sets;
    private string[] setNames;
    private NavFn[string][string] navs; // target set -> referencing set -> rows referencing an id

    this(AuthUseCases auth, SearchUseCases searcher, string corsOrigin)
    {
        this.auth = auth;
        this.searcher = searcher;
        this.corsOrigin = corsOrigin;
        addUsers();
    }

    /// Exposes one kind of master data as entity set T.entitySet.
    void addSet(T)(EntityUseCases!T uc)
    {
        setNames ~= T.entitySet;
        sets[T.entitySet] = EntitySet(
            (Principal w) => uc.list(w).map!(x => toOData(x)).array,
            (Principal w, string k) => toOData(uc.get(w, k)),
            (Principal w, Json b) { T e; applyOData(e, b); return toOData(uc.create(w, e)); },
            (Principal w, string k, Json b, bool replace) {
                T e = replace ? T.init : uc.get(w, k);
                applyOData(e, b);
                return toOData(uc.update(w, k, e));
            },
            (Principal w, string k) { uc.remove(w, k); });

        // inverse navigation for every @Ref field of T
        static foreach (i, F; typeof(T.tupleof))
            static if (hasUDA!(T.tupleof[i], Ref))
            {{
                enum target = getUDAs!(T.tupleof[i], Ref)[0].entitySet;
                navs[target][T.entitySet] = (Principal w, string parentId) {
                    Json[] rows;
                    foreach (e; uc.list(w))
                    {
                        static if (is(F == string[])) bool hit = e.tupleof[i].canFind(parentId);
                        else bool hit = e.tupleof[i] == parentId;
                        if (hit) rows ~= toOData(e);
                    }
                    return rows;
                };
            }}
    }

    void register(URLRouter router)
    {
        router.any(prefix, &dispatch);
        router.any(prefix ~ "/*", &dispatch);
    }

    private void addUsers()
    {
        setNames ~= "Users";
        sets["Users"] = EntitySet(
            (Principal w) => auth.listUsers(w).map!(x => toOData(x)).array,
            (Principal w, string k) => toOData(auth.getUser(w, k)),
            (Principal w, Json b) {
                checkProps(b, ["Username", "DisplayName", "Email", "Role", "Active", "Password"]);
                NewUser n;
                n.username = opt!string(b, "Username");
                n.displayName = opt!string(b, "DisplayName");
                n.email = opt!string(b, "Email");
                n.password = opt!string(b, "Password");
                if (has(b, "Role")) n.role = jsonToField!Role(b["Role"], "Role");
                if (has(b, "Active")) n.active = jsonToField!bool(b["Active"], "Active");
                return toOData(auth.createUser(w, n));
            },
            (Principal w, string k, Json b, bool) {
                checkProps(b, ["Username", "DisplayName", "Email", "Role", "Active", "Password"]);
                UserPatch p;
                if (has(b, "DisplayName")) p.displayName = opt!string(b, "DisplayName");
                if (has(b, "Email")) p.email = opt!string(b, "Email");
                if (has(b, "Password")) p.password = opt!string(b, "Password");
                if (has(b, "Role")) p.role = jsonToField!Role(b["Role"], "Role");
                if (has(b, "Active")) p.active = jsonToField!bool(b["Active"], "Active");
                return toOData(auth.updateUser(w, k, p));
            },
            (Principal w, string k) { auth.deleteUser(w, k); });
    }

    private void dispatch(HTTPServerRequest req, HTTPServerResponse res)
    {
        if (applyCors(req, res, corsOrigin)) return;
        applySecurityHeaders(res);
        res.headers["OData-Version"] = "4.0";
        try route(req, res);
        catch (DomainException e) writeDomainError(res, e);
        catch (JSONException e) writeError(res, 400, "Invalid JSON body");
    }

    private void route(HTTPServerRequest req, HTTPServerResponse res)
    {
        auto path = req.requestPath.toString()[prefix.length .. $];
        if (path.length && path[0] == '/') path = path[1 .. $];
        path = decodeComponent(path);

        // CSRF token fetch (the approuter handles CSRF; standalone there is nothing to protect
        // against because the API only accepts bearer tokens, never cookies)
        if (req.headers.get("X-CSRF-Token", "") == "Fetch") res.headers["X-CSRF-Token"] = "unsafe";

        if (path == "" && (req.method == HTTPMethod.GET || req.method == HTTPMethod.HEAD))
        {
            if (req.method == HTTPMethod.HEAD) { res.writeVoidBody(); return; }
            return serviceDocument(res);
        }
        if (path == "$metadata")
        {
            res.headers["Cache-Control"] = "no-cache";
            res.writeBody(metadataXml, 200, "application/xml;charset=utf-8");
            return;
        }

        if (auto s = path.matchFirst(ctRegex!`^Search\(\s*Query\s*=\s*'((?:[^']|'')*)'\s*\)$`))
        {
            if (req.method != HTTPMethod.GET) return methodNotAllowed(res);
            return search(req, res, unquote(s[1]));
        }

        auto m = path.matchFirst(ctRegex!`^(\w+)(?:\((?:'((?:[^']|'')*)'|([\w-]+))\))?(?:/(\$count|\w+))?$`);
        if (m.empty) throw new NotFoundException("Unknown resource '" ~ path ~ "'");
        auto set = m[1] in sets;
        if (!set) throw new NotFoundException("Unknown entity set '" ~ m[1] ~ "'");
        string key = m[2].length ? unquote(m[2]) : m[3];
        bool hasKey = m[2].length || m[3].length;
        const who = authenticate(auth, req).principal;

        if (m[4].length && m[4] != "$count")
        {
            if (!hasKey) throw new NotFoundException("Navigation requires a key");
            auto nav = m[4] in navs.get(m[1], null);
            if (!nav) throw new NotFoundException("'" ~ m[1] ~ "' has no navigation property '" ~ m[4] ~ "'");
            if (req.method != HTTPMethod.GET) return methodNotAllowed(res);
            set.get(who, key); // 404 if the parent does not exist
            auto opts = parseQuery(queryMap(req));
            auto r = applyQuery((*nav)(who, key), opts);
            Json j = Json.emptyObject;
            j["@odata.context"] = "$metadata#" ~ m[4];
            if (opts.count) j["@odata.count"] = r.total;
            j["value"] = Json(r.rows);
            return writeJson(res, 200, j);
        }
        if (!hasKey)
        {
            if (m[4].length)
            {
                auto r = applyQuery(set.list(who), parseQuery(queryMap(req)));
                res.writeBody(r.total.to!string, 200, "text/plain");
                return;
            }
            switch (req.method)
            {
                case HTTPMethod.GET:
                    auto opts = parseQuery(queryMap(req));
                    auto r = applyQuery(set.list(who), opts);
                    Json j = Json.emptyObject;
                    j["@odata.context"] = "$metadata#" ~ m[1];
                    if (opts.count) j["@odata.count"] = r.total;
                    j["value"] = Json(r.rows);
                    return writeJson(res, 200, j);
                case HTTPMethod.POST:
                    auto created = set.create(who, readBody(req));
                    res.headers["Location"] = prefix ~ "/" ~ m[1] ~ "('" ~ created["ID"].get!string ~ "')";
                    return writeJson(res, 201, entity(m[1], created));
                default:
                    return methodNotAllowed(res);
            }
        }
        switch (req.method)
        {
            case HTTPMethod.GET:
                auto e = set.get(who, key);
                auto sel = req.query.get("$select", "");
                return writeJson(res, 200, entity(m[1], sel.length ? project(e, sel) : e));
            case HTTPMethod.PATCH:
            case HTTPMethod.PUT:
                return writeJson(res, 200, entity(m[1], set.update(who, key, readBody(req), req.method == HTTPMethod.PUT)));
            case HTTPMethod.DELETE:
                set.remove(who, key);
                res.statusCode = 204;
                res.writeVoidBody();
                return;
            default:
                return methodNotAllowed(res);
        }
    }

    private void search(HTTPServerRequest req, HTTPServerResponse res, string query)
    {
        const who = authenticate(auth, req).principal;
        auto opts = parseQuery(queryMap(req));
        auto hits = searcher.search(who, query, opts.top == size_t.max ? 50 : opts.top);
        Json[] rows;
        foreach (h; hits)
        {
            Json r = Json.emptyObject;
            r["EntitySet"] = h.entitySet;
            r["EntityType"] = h.entityType;
            r["ID"] = h.id;
            r["Label"] = h.label;
            r["Field"] = h.field;
            r["Snippet"] = h.snippet;
            r["Score"] = h.score;
            rows ~= r;
        }
        Json j = Json.emptyObject;
        j["@odata.context"] = "$metadata#Collection(" ~ odataNamespace ~ ".SearchResult)";
        j["value"] = Json(rows);
        writeJson(res, 200, j);
    }

    private void serviceDocument(HTTPServerResponse res)
    {
        Json[] v;
        foreach (n; setNames)
        {
            Json s = Json.emptyObject;
            s["name"] = n;
            s["kind"] = "EntitySet";
            s["url"] = n;
            v ~= s;
        }
        Json j = Json.emptyObject;
        j["@odata.context"] = "$metadata";
        j["value"] = Json(v);
        writeJson(res, 200, j);
    }

    private static Json entity(string set, Json e)
    {
        e["@odata.context"] = "$metadata#" ~ set ~ "/$entity";
        return e;
    }

    private static void methodNotAllowed(HTTPServerResponse res)
    {
        writeError(res, 405, "Method not allowed");
    }

    private static string[string] queryMap(HTTPServerRequest req)
    {
        string[string] q;
        foreach (k, v; req.query.byKeyValue) q[k] = v;
        return q;
    }

    private static Json readBody(HTTPServerRequest req)
    {
        auto s = req.bodyReader.readAllUTF8(false, 256 * 1024);
        return s.length ? parseJsonString(s) : Json.emptyObject;
    }

    private static string unquote(string s)
    {
        import std.array : replace;
        return s.replace("''", "'");
    }

    private static bool has(Json o, string k) { return o[k].type != Json.Type.undefined; }

    private static T opt(T)(Json o, string k) { return has(o, k) ? jsonToField!T(o[k], k) : T.init; }

    private static void checkProps(Json b, string[] allowed)
    {
        import std.algorithm.searching : canFind;
        if (b.type != Json.Type.object) throw new ValidationException("A JSON object is expected");
        foreach (string k, _; b)
            if (k.length && k[0] != '@' && k != "ID" && !allowed.canFind(k))
                throw new ValidationException("Unknown or read-only property '" ~ k ~ "'", k);
    }
}
