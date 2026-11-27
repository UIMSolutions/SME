/// Driving adapter for data export and import (users are never included):
///   GET  /odata/data/export                       all entity sets as one JSON document
///   GET  /odata/data/export/<Set>?format=csv|json one entity set
///   POST /odata/data/import[?dryRun=true]         JSON document as produced by the export
///   POST /odata/data/import/<Set>[?dryRun=true]   CSV (text/csv) or JSON array for one entity set
/// Import = upsert by ID; it is applied only if every row passes all rules (else nothing is written).
module uim.sme.presentation.http.datatransfercontroller;

import std.algorithm.searching : canFind, startsWith;
import std.datetime.systime : Clock;
import std.string : toLower;
import vibe.data.json;
import vibe.http.router : URLRouter;
import vibe.http.server;
import vibe.stream.operations : readAllUTF8;
import uim.sme.application.dtos;
import uim.sme.domain;
import uim.sme.infrastructure.serialization.csv;
import uim.sme.ports.usecases;
import uim.sme.presentation.http.security;
import uim.sme.presentation.odata.csvmapper;
import uim.sme.presentation.odata.mapper;

final class DataTransferController
{
    enum maxImportBytes = 32 * 1024 * 1024;

    private AuthUseCases auth;
    private DataTransferUseCases transfer;
    private string corsOrigin;

    this(AuthUseCases auth, DataTransferUseCases transfer, string corsOrigin)
    {
        this.auth = auth;
        this.transfer = transfer;
        this.corsOrigin = corsOrigin;
    }

    void register(URLRouter router)
    {
        router.any("/odata/data/*", (HTTPServerRequest req, HTTPServerResponse res) {
            if (applyCors(req, res, corsOrigin)) return;
            applySecurityHeaders(res);
        });
        router.get("/odata/data/export", &handle!exportAll);
        router.get("/odata/data/export/:set", &handle!exportSet);
        router.post("/odata/data/import", &handle!importAll);
        router.post("/odata/data/import/:set", &handle!importSet);
    }

    private void handle(alias fn)(HTTPServerRequest req, HTTPServerResponse res)
    {
        try fn(req, res);
        catch (DomainException e) writeDomainError(res, e);
        catch (JSONException e) writeError(res, 400, "Invalid JSON: " ~ e.msg);
    }

    private void exportAll(HTTPServerRequest req, HTTPServerResponse res)
    {
        auto data = transfer.exportData(authenticate(auth, req).principal);
        Json sets = Json.emptyObject;
        static foreach (i, T; CatalogEntities)
        {{
            Json[] rows;
            foreach (e; data[i]) rows ~= toOData(e);
            sets[T.entitySet] = Json(rows);
        }}
        Json doc = Json.emptyObject;
        doc["format"] = "sme-export";
        doc["version"] = 1;
        doc["exportedAt"] = Clock.currTime.toUTC().toISOExtString();
        doc["data"] = sets;
        download(res, "sme-export-" ~ stamp() ~ ".json", "application/json;charset=utf-8", doc.toPrettyString());
    }

    private void exportSet(HTTPServerRequest req, HTTPServerResponse res)
    {
        auto set = req.params["set"];
        auto csv = req.query.get("format", "csv").toLower == "csv";
        auto data = transfer.exportData(authenticate(auth, req).principal);
        static foreach (i, T; CatalogEntities)
            if (set == T.entitySet)
            {
                if (csv)
                {
                    string[][] rows;
                    foreach (e; data[i]) rows ~= csvRow(e);
                    return download(res, set ~ "-" ~ stamp() ~ ".csv", "text/csv;charset=utf-8", toCsv(csvHeader!T, rows));
                }
                Json[] rows;
                foreach (e; data[i]) rows ~= toOData(e);
                return download(res, set ~ "-" ~ stamp() ~ ".json", "application/json;charset=utf-8", Json(rows).toPrettyString());
            }
        throw new NotFoundException("Unknown entity set '" ~ set ~ "'");
    }

    private void importAll(HTTPServerRequest req, HTTPServerResponse res)
    {
        const who = authenticate(auth, req).principal;
        auto doc = parseJsonString(readBody(req));
        auto sets = doc["data"].type == Json.Type.object ? doc["data"] : doc;
        if (sets.type != Json.Type.object) throw new ValidationException("Expected an object with entity sets");
        foreach (string k, _; sets)
            if (!isKnownSet(k)) throw new ValidationException("Unknown entity set '" ~ k ~ "'", k);
        CatalogData data;
        ImportResult[] mappingErrors;
        static foreach (i, T; CatalogEntities)
            if (sets[T.entitySet].type == Json.Type.array)
                foreach (size_t n, Json row; sets[T.entitySet])
                    mapRow!T(row, n, data[i], mappingErrors);
        finish(res, who, data, mappingErrors, dryRun(req));
    }

    private void importSet(HTTPServerRequest req, HTTPServerResponse res)
    {
        const who = authenticate(auth, req).principal;
        auto set = req.params["set"];
        auto text = readBody(req);
        auto isCsv = req.query.get("format", "").toLower == "csv"
            || req.contentType.toLower.canFind("csv") || !text.length || (text[0] != '[' && text[0] != '{');
        CatalogData data;
        ImportResult[] mappingErrors;
        bool found;
        static foreach (i, T; CatalogEntities)
            if (set == T.entitySet)
            {
                found = true;
                if (isCsv)
                {
                    auto rows = parseCsv(text);
                    if (!rows.length) throw new ValidationException("The CSV file is empty");
                    foreach (n, cells; rows[1 .. $])
                    {
                        try mapRow!T(csvToOData!T(rows[0], cells), n, data[i], mappingErrors);
                        catch (ValidationException e)
                            mappingErrors ~= ImportResult(T.entitySet, n + 1, cells.length ? cells[0] : "", "", "error", e.msg, e.field);
                    }
                }
                else
                {
                    auto arr = parseJsonString(text);
                    if (arr.type != Json.Type.array) throw new ValidationException("Expected a JSON array");
                    foreach (size_t n, Json row; arr) mapRow!T(row, n, data[i], mappingErrors);
                }
            }
        if (!found) throw new NotFoundException("Unknown entity set '" ~ set ~ "'");
        finish(res, who, data, mappingErrors, dryRun(req));
    }

    /// OData JSON row -> entity (ID taken over; audit fields ignored).
    private static void mapRow(T)(Json row, size_t n, ref T[] into, ref ImportResult[] errors)
    {
        T e;
        try
        {
            if (row.type != Json.Type.object) throw new ValidationException("Row is not an object");
            applyOData(e, row);
            if (row["ID"].type == Json.Type.string) e.id = row["ID"].get!string;
            into ~= e;
        }
        catch (ValidationException ex)
            errors ~= ImportResult(T.entitySet, n + 1, row["ID"].type == Json.Type.string ? row["ID"].get!string : "",
                "", "error", ex.msg, ex.field);
    }

    private void finish(HTTPServerResponse res, Principal who, CatalogData data, ImportResult[] mappingErrors, bool dry)
    {
        ImportReport rep;
        if (mappingErrors.length)
        {
            rep.dryRun = dry;
            rep.results = mappingErrors;
            rep.failed = mappingErrors.length;
        }
        else rep = transfer.importData(who, data, dry);
        writeJson(res, rep.failed && !dry ? 422 : 200, serializeToJson(rep));
    }

    private static bool isKnownSet(string k)
    {
        if (k.startsWith("@") || k == "Users") return k != "Users";
        static foreach (T; CatalogEntities) if (k == T.entitySet) return true;
        return false;
    }

    private static bool dryRun(HTTPServerRequest req)
    {
        auto v = req.query.get("dryRun", "false").toLower;
        return v == "true" || v == "1";
    }

    private static string readBody(HTTPServerRequest req)
    {
        auto s = req.bodyReader.readAllUTF8(false, maxImportBytes);
        if (s.length >= 3 && s[0 .. 3] == utf8Bom) s = s[3 .. $];
        return s;
    }

    private static void download(HTTPServerResponse res, string file, string type, string content)
    {
        res.headers["Content-Disposition"] = `attachment; filename="` ~ file ~ `"`;
        res.headers["Cache-Control"] = "no-store";
        res.writeBody(content, 200, type);
    }

    private static string stamp()
    {
        import std.datetime.date : Date;
        return (cast(Date) Clock.currTime.toUTC()).toISOExtString();
    }
}
