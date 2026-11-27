/// The OData v4 system query options this service supports, evaluated on mapped JSON rows:
///   $filter   Prop eq 'v' | Prop ne 'v' | contains(Prop,'v') | Coll/any(x:x eq 'v'), joined with "and"
///   $search   case-insensitive substring over all string properties
///   $orderby  Prop [asc|desc][, ...]
///   $top, $skip, $count=true, $select=A,B
module uim.sme.presentation.odata.query;

import std.algorithm.iteration : filter, map, splitter;
import std.algorithm.searching : canFind, startsWith;
import std.algorithm.sorting : sort;
import std.array : array, split;
import std.conv : to, ConvException;
import std.regex : ctRegex, matchFirst;
import std.string : strip, toLower, indexOf;
import std.uni : icmp;
import vibe.data.json;
import uim.sme.domain.exceptions.errors;

struct QueryOptions
{
    string filter, search, orderby, select;
    size_t top = size_t.max, skip;
    bool count;
}

struct QueryResult
{
    Json[] rows;
    size_t total; /// before $top/$skip
}

QueryOptions parseQuery(string[string] q)
{
    QueryOptions o;
    o.filter = q.get("$filter", "").strip;
    o.search = q.get("$search", "").strip;
    o.orderby = q.get("$orderby", "").strip;
    o.select = q.get("$select", "").strip;
    o.count = q.get("$count", "") == "true";
    try
    {
        if (auto t = "$top" in q) o.top = (*t).strip.to!size_t;
        if (auto s = "$skip" in q) o.skip = (*s).strip.to!size_t;
    }
    catch (ConvException) throw new ValidationException("$top and $skip must be non-negative integers");
    if (o.search.length > 1 && o.search[0] == '"' && o.search[$ - 1] == '"') o.search = o.search[1 .. $ - 1];
    return o;
}

QueryResult applyQuery(Json[] rows, QueryOptions o)
{
    if (o.filter.length)
    {
        auto preds = parseFilter(o.filter);
        rows = rows.filter!(r => matchesAll(r, preds)).array;
    }
    if (o.search.length)
    {
        auto needle = o.search.toLower;
        rows = rows.filter!(r => containsText(r, needle)).array;
    }
    if (o.orderby.length) rows = orderBy(rows, o.orderby);
    QueryResult res;
    res.total = rows.length;
    auto from = o.skip < rows.length ? o.skip : rows.length;
    auto to_ = o.top == size_t.max || from + o.top > rows.length ? rows.length : from + o.top;
    rows = rows[from .. to_];
    if (o.select.length) rows = rows.map!(r => project(r, o.select)).array;
    res.rows = rows;
    return res;
}

Json project(Json row, string select)
{
    Json p = Json.emptyObject;
    p["ID"] = row["ID"];
    foreach (f; select.splitter(",").map!(s => s.strip))
        if (f.length && row[f].type != Json.Type.undefined) p[f] = row[f];
    return p;
}

private struct Pred
{
    enum Op { eq, ne, contains, any }
    Op op;
    string prop;
    string value;
}

private Pred[] parseFilter(string f)
{
    Pred[] r;
    foreach (part; splitAnd(f))
    {
        auto p = part.strip;
        if (auto m = p.matchFirst(ctRegex!`^(\w+)\s+(eq|ne)\s+(?:'((?:[^']|'')*)'|(null|true|false|-?\d+))$`))
            r ~= Pred(m[2] == "eq" ? Pred.Op.eq : Pred.Op.ne, m[1], m[3].length || !m[4].length ? unquote(m[3]) : m[4]);
        else if (auto m2 = p.matchFirst(ctRegex!`^contains\(\s*(\w+)\s*,\s*'((?:[^']|'')*)'\s*\)$`))
            r ~= Pred(Pred.Op.contains, m2[1], unquote(m2[2]).toLower);
        else if (auto m3 = p.matchFirst(ctRegex!`^(\w+)/any\(\s*(\w+)\s*:\s*(\w+)\s+eq\s+'((?:[^']|'')*)'\s*\)$`))
        {
            if (m3[2] != m3[3]) throw new ValidationException("Unsupported lambda in $filter");
            r ~= Pred(Pred.Op.any, m3[1], unquote(m3[4]));
        }
        else throw new ValidationException("Unsupported $filter expression: " ~ p);
    }
    return r;
}

/// Splits on " and " outside of string literals.
private string[] splitAnd(string f)
{
    string[] parts;
    bool inStr;
    size_t start;
    for (size_t i = 0; i < f.length; i++)
    {
        if (f[i] == '\'') inStr = !inStr;
        else if (!inStr && i + 5 <= f.length && f[i .. i + 5].toLower == " and ")
        {
            parts ~= f[start .. i];
            start = i + 5;
            i += 4;
        }
    }
    return parts ~ f[start .. $];
}

private string unquote(string s)
{
    import std.array : replace;
    return s.replace("''", "'");
}

private string scalar(Json v)
{
    switch (v.type)
    {
        case Json.Type.string: return v.get!string;
        case Json.Type.null_: return "null";
        case Json.Type.bool_: return v.get!bool ? "true" : "false";
        case Json.Type.int_: return v.get!long.to!string;
        default: return v.toString();
    }
}

private bool matchesAll(Json row, Pred[] preds)
{
    foreach (p; preds)
    {
        auto v = row[p.prop];
        if (v.type == Json.Type.undefined) throw new ValidationException("Unknown property in $filter: " ~ p.prop);
        final switch (p.op)
        {
            case Pred.Op.eq: if (scalar(v) != p.value) return false; break;
            case Pred.Op.ne: if (scalar(v) == p.value) return false; break;
            case Pred.Op.contains:
                if (v.type != Json.Type.string || !v.get!string.toLower.canFind(p.value)) return false;
                break;
            case Pred.Op.any:
                if (v.type != Json.Type.array) throw new ValidationException(p.prop ~ " is not a collection");
                bool hit;
                foreach (x; v) if (x.type == Json.Type.string && x.get!string == p.value) hit = true;
                if (!hit) return false;
                break;
        }
    }
    return true;
}

private bool containsText(Json row, string needle)
{
    foreach (string k, v; row)
        if (k != "ID" && !k.startsWith("Modified") && v.type == Json.Type.string && v.get!string.toLower.canFind(needle))
            return true;
    return false;
}

private Json[] orderBy(Json[] rows, string spec)
{
    struct Key { string prop; bool desc; }
    Key[] keys;
    foreach (part; spec.splitter(","))
    {
        auto bits = part.strip.split;
        if (!bits.length) continue;
        keys ~= Key(bits[0], bits.length > 1 && bits[1].toLower == "desc");
    }
    rows.sort!((a, b) {
        foreach (k; keys)
        {
            auto c = icmp(scalar(a[k.prop]), scalar(b[k.prop]));
            if (c != 0) return k.desc ? c > 0 : c < 0;
        }
        return false;
    });
    return rows;
}

unittest
{
    Json[] rows = [
        parseJsonString(`{"ID":"1","Name":"Linux","Tags":["a"],"Active":true}`),
        parseJsonString(`{"ID":"2","Name":"Windows","Tags":["a","b"],"Active":false}`),
        parseJsonString(`{"ID":"3","Name":"macOS","Tags":[],"Active":true}`)
    ];
    QueryOptions o;
    o.filter = "Tags/any(t:t eq 'a') and Active eq true";
    assert(applyQuery(rows, o).rows.length == 1);
    o = QueryOptions.init;
    o.filter = "contains(Name,'WIN')";
    assert(applyQuery(rows, o).rows[0]["ID"].get!string == "2");
    o = QueryOptions.init;
    o.orderby = "Name desc";
    o.top = 2;
    o.count = true;
    auto r = applyQuery(rows, o);
    assert(r.total == 3 && r.rows.length == 2 && r.rows[0]["Name"].get!string == "Windows");
    o = QueryOptions.init;
    o.search = "mac";
    assert(applyQuery(rows, o).rows.length == 1);
    o = QueryOptions.init;
    o.filter = "Name eq 'O''Brien'";
    assert(applyQuery(rows, o).rows.length == 0);
    import std.exception : assertThrown;
    o.filter = "Name gt 'x'";
    assertThrown!ValidationException(applyQuery(rows, o));
}
