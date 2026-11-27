/// Compile-time reflection between D structs and JSON objects, shared by the persistence
/// mappers (D field names) and the OData mapper (OData property names). Tolerant on input:
/// missing properties keep their default, so stored records survive schema extensions.
module uim.sme.infrastructure.serialization.jsonfields;

import std.conv : to;
import std.traits : hasUDA, isSomeString, OriginalType;
import vibe.data.json;
import uim.sme.domain.exceptions.errors;

/// Json value of one field.
Json fieldToJson(F)(const F v)
{
    static if (is(F == enum)) return Json(cast(string) v);
    else static if (is(F == string)) return Json(v);
    else static if (is(F == string[]))
    {
        Json[] a;
        foreach (x; v) a ~= Json(x);
        return Json(a);
    }
    else static if (is(F == bool)) return Json(v);
    else static if (is(F : long)) return Json(cast(long) v);
    else static if (is(F : double)) return Json(cast(double) v);
    else static assert(false, "unsupported field type " ~ F.stringof);
}

/// Converts a Json value into a field value; throws ValidationException naming `prop` on a type mismatch.
F jsonToField(F)(Json j, string prop)
{
    void fail(string what) { throw new ValidationException(prop ~ " must be " ~ what, prop); }
    static if (is(F == enum))
    {
        if (j.type != Json.Type.string) fail("a string");
        foreach (m; __traits(allMembers, F))
            if (cast(OriginalType!F) __traits(getMember, F, m) == j.get!string) return __traits(getMember, F, m);
        fail("one of " ~ enumValues!F);
        assert(0);
    }
    else static if (is(F == string))
    {
        if (j.type == Json.Type.null_ || j.type == Json.Type.undefined) return "";
        if (j.type != Json.Type.string) fail("a string");
        return j.get!string;
    }
    else static if (is(F == string[]))
    {
        if (j.type == Json.Type.null_ || j.type == Json.Type.undefined) return null;
        if (j.type != Json.Type.array) fail("an array of strings");
        string[] r;
        foreach (x; j)
        {
            if (x.type != Json.Type.string) fail("an array of strings");
            r ~= x.get!string;
        }
        return r;
    }
    else static if (is(F == bool))
    {
        if (j.type != Json.Type.bool_) fail("true or false");
        return j.get!bool;
    }
    else static if (is(F : long))
    {
        if (j.type == Json.Type.null_ || j.type == Json.Type.undefined) return 0;
        if (j.type == Json.Type.float_ && j.get!double == cast(long) j.get!double) return (cast(long) j.get!double).to!F;
        if (j.type != Json.Type.int_) fail("an integer");
        try return j.get!long.to!F;
        catch (Exception) { fail("an integer in range"); assert(0); }
    }
    else static assert(false, "unsupported field type " ~ F.stringof);
}

string enumValues(E)()
{
    string s;
    foreach (m; __traits(allMembers, E)) s ~= (s.length ? ", " : "") ~ cast(string) __traits(getMember, E, m);
    return s;
}

unittest
{
    enum Color : string { red = "red", green = "green" }
    assert(fieldToJson(Color.green).get!string == "green");
    assert(jsonToField!Color(Json("red"), "C") == Color.red);
    import std.exception : assertThrown;
    assertThrown!ValidationException(jsonToField!Color(Json("blue"), "C"));
    assert(jsonToField!(string[])(parseJsonString(`["a","b"]`), "X") == ["a", "b"]);
    assertThrown!ValidationException(jsonToField!string(Json(1), "X"));
}
