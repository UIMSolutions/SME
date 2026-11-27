/// Maps entities to CSV rows and CSV rows to OData JSON objects, using the OData property names
/// as column headers. Collections are joined with "|"; empty date cells become null.
module uim.sme.presentation.odata.csvmapper;

import std.algorithm.iteration : filter, map, splitter;
import std.array : array, join;
import std.conv : to, ConvException;
import std.string : strip, toLower;
import std.traits : hasUDA;
import vibe.data.json;
import uim.sme.domain;
import uim.sme.presentation.odata.mapper : isTemporal, toOData;

enum listSeparator = "|";

string[] csvHeader(T)()
{
    string[] h;
    static foreach (i, F; typeof(T.tupleof))
        static if (!hasUDA!(T.tupleof[i], Internal))
            h ~= odataName(__traits(identifier, T.tupleof[i]));
    return h;
}

string[] csvRow(T)(const T e)
{
    string[] r;
    auto j = toOData(e);
    static foreach (i, F; typeof(T.tupleof))
        static if (!hasUDA!(T.tupleof[i], Internal))
        {{
            auto v = j[odataName(__traits(identifier, T.tupleof[i]))];
            static if (is(F == string[])) r ~= e.tupleof[i].join(listSeparator);
            else static if (is(F == bool)) r ~= e.tupleof[i] ? "true" : "false";
            else static if (is(F : long) && !is(F == enum) && !is(F == bool)) r ~= e.tupleof[i].to!string;
            else r ~= v.type == Json.Type.string ? v.get!string : "";
        }}
    return r;
}

/// One CSV data row as OData JSON object. Unknown columns are rejected; type errors throw
/// ValidationException naming the column.
Json csvToOData(T)(const string[] header, const string[] cells)
{
    Json o = Json.emptyObject;
    foreach (c, name; header)
    {
        auto raw = c < cells.length ? cells[c] : "";
        bool known;
        static foreach (i, F; typeof(T.tupleof))
            static if (!hasUDA!(T.tupleof[i], Internal))
            {{
                enum field = __traits(identifier, T.tupleof[i]);
                enum prop = odataName(field);
                if (name == prop)
                {
                    known = true;
                    static if (is(F == string[]))
                        o[prop] = Json(raw.splitter(listSeparator).map!(x => Json(x.strip)).filter!(x => x.get!string.length > 0).array);
                    else static if (is(F == bool))
                    {
                        auto l = raw.strip.toLower;
                        if (l != "true" && l != "false" && l != "1" && l != "0" && l != "")
                            throw new ValidationException(prop ~ " must be true or false", prop);
                        o[prop] = Json(l == "true" || l == "1" || (l == "" && F.init));
                    }
                    else static if (is(F : long) && !is(F == enum))
                    {
                        try o[prop] = raw.strip.length ? Json(raw.strip.to!long) : Json(null);
                        catch (ConvException) throw new ValidationException(prop ~ " must be an integer", prop);
                    }
                    else static if (is(F == enum))
                    {
                        if (raw.strip.length) o[prop] = Json(raw.strip);
                    }
                    else static if (isTemporal!field())
                        o[prop] = raw.strip.length ? Json(raw.strip) : Json(null);
                    else
                        o[prop] = Json(raw);
                }
            }}
        if (!known && name.length) throw new ValidationException("Unknown column '" ~ name ~ "' for " ~ T.entityType, name);
    }
    return o;
}

unittest
{
    Product p;
    p.id = "p1";
    p.name = "PostgreSQL";
    p.productGroupId = "g";
    p.platformIds = ["a", "b"];
    auto h = csvHeader!Product;
    auto o = csvToOData!Product(h, csvRow(p));
    assert(o["PlatformIDs"].length == 2 && o["Name"].get!string == "PostgreSQL" && o["CreatedAt"].type == Json.Type.null_);
    Arbeitspaket a;
    a.effortDays = 7;
    auto ah = csvHeader!Arbeitspaket;
    assert(csvToOData!Arbeitspaket(ah, csvRow(a))["EffortDays"].get!long == 7);
    import std.exception : assertThrown;
    assertThrown!ValidationException(csvToOData!Product(["Bogus"], ["x"]));
}
