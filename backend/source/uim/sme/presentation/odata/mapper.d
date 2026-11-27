/// Maps entities to OData JSON (PascalCase property names, internal fields hidden) and applies
/// client payloads onto entities (read-only properties ignored, unknown properties rejected).
module uim.sme.presentation.odata.mapper;

import std.traits : hasUDA;
import vibe.data.json;
import uim.sme.domain;
import uim.sme.infrastructure.serialization.jsonfields;

/// true for fields whose OData type is Edm.Date / Edm.DateTimeOffset (empty -> null).
bool isTemporal(string field)() pure
{
    return (field.length > 4 && field[$ - 4 .. $] == "Date") || (field.length > 2 && field[$ - 2 .. $] == "At");
}

Json toOData(T)(const T e)
{
    Json j = Json.emptyObject;
    static foreach (i, F; typeof(T.tupleof))
        static if (!hasUDA!(T.tupleof[i], Internal))
        {{
            enum field = __traits(identifier, T.tupleof[i]);
            static if (is(F == string) && isTemporal!field())
                j[odataName(field)] = e.tupleof[i].length ? Json(e.tupleof[i]) : Json(null);
            else
                j[odataName(field)] = fieldToJson!F(e.tupleof[i]);
        }}
    return j;
}

/// Writes the writable properties present in `payload` onto `e`.
void applyOData(T)(ref T e, Json payload)
{
    if (payload.type != Json.Type.object) throw new ValidationException("A JSON object is expected");
    foreach (string key, v; payload)
    {
        if (key.length && key[0] == '@') continue; // annotations such as @odata.etag
        bool known;
        static foreach (i, F; typeof(T.tupleof))
            static if (!hasUDA!(T.tupleof[i], Internal))
            {{
                enum prop = odataName(__traits(identifier, T.tupleof[i]));
                if (key == prop)
                {
                    known = true;
                    static if (!hasUDA!(T.tupleof[i], ReadOnly))
                        e.tupleof[i] = jsonToField!F(v, prop);
                }
            }}
        if (!known) throw new ValidationException("Unknown property '" ~ key ~ "' for " ~ T.entityType, key);
    }
}

unittest
{
    Expert x;
    x.id = "1";
    x.lastName = "Hopper";
    x.themeIds = ["t"];
    auto j = toOData(x);
    assert(j["ID"].get!string == "1" && j["ThemeIDs"][0].get!string == "t" && j["CreatedAt"].type == Json.Type.null_);
    applyOData(x, parseJsonString(`{"ID":"ignored","FirstName":"Grace","@odata.etag":"x"}`));
    assert(x.id == "1" && x.firstName == "Grace");
    import std.exception : assertThrown;
    assertThrown!ValidationException(applyOData(x, parseJsonString(`{"Nope":1}`)));
    User u;
    u.passwordHash = "secret";
    assert(toOData(u)["PasswordHash"].type == Json.Type.undefined);
}
