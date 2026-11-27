/// Converts domain entities to and from their stored record (a JSON object keyed by the D field
/// names, including internal fields such as password hashes).
module uim.sme.persistence.mappers.recordmapper;

import vibe.data.json;
import uim.sme.infrastructure.serialization.jsonfields;

Json toRecord(T)(const ref T e)
{
    Json j = Json.emptyObject;
    static foreach (i, F; typeof(T.tupleof))
        j[__traits(identifier, T.tupleof[i])] = fieldToJson!F(e.tupleof[i]);
    return j;
}

T fromRecord(T)(Json j)
{
    T e;
    static foreach (i, F; typeof(T.tupleof))
    {{
        enum name = __traits(identifier, T.tupleof[i]);
        auto v = j[name];
        if (v.type != Json.Type.undefined) e.tupleof[i] = jsonToField!F(v, name);
    }}
    return e;
}

unittest
{
    import uim.sme.domain;
    Product p;
    p.id = "1";
    p.name = "Postgres";
    p.platformIds = ["a", "b"];
    auto back = fromRecord!Product(toRecord(p));
    assert(back == p);
    // records written before a field existed still load
    auto old = fromRecord!Project(parseJsonString(`{"id":"x","name":"Old"}`));
    assert(old.name == "Old" && old.status == ProjectStatus.planned);
}
