/// Pure domain rules: normalisation, field validation (driven by the annotations), entity
/// specific rules and the natural key used for uniqueness checks.
module uim.sme.domain.services.validation;

import std.algorithm.searching : canFind;
import std.conv : to;
import std.datetime.date : Date;
import std.string : strip, toLower;
import std.traits : hasUDA, getUDAs;
import uim.sme.domain.entities;
import uim.sme.domain.exceptions.errors;
import uim.sme.domain.types.annotations;

/// Trims strings; trims, de-duplicates and drops empty entries of string lists.
void normalize(T)(ref T e)
{
    static foreach (i, F; typeof(T.tupleof))
    {{
        static if (is(F == string))
            e.tupleof[i] = e.tupleof[i].strip;
        else static if (is(F == string[]))
        {
            string[] clean;
            foreach (v; e.tupleof[i])
            {
                auto s = v.strip;
                if (s.length && !clean.canFind(s)) clean ~= s;
            }
            e.tupleof[i] = clean;
        }
    }}
}

/// Throws ValidationException on the first violated rule.
void validate(T)(const ref T e)
{
    static foreach (i, F; typeof(T.tupleof))
    {{
        enum field = __traits(identifier, T.tupleof[i]);
        enum prop = odataName(field);
        static if (hasUDA!(T.tupleof[i], Required))
        {
            if (e.tupleof[i].length == 0)
                throw new ValidationException(is(F == string[])
                    ? prop ~ " requires at least one entry" : prop ~ " is required", prop);
        }
        static if (hasUDA!(T.tupleof[i], MaxLength))
        {
            enum max = getUDAs!(T.tupleof[i], MaxLength)[0].value;
            if (e.tupleof[i].length > max)
                throw new ValidationException(prop ~ " must not exceed " ~ max.to!string ~ " characters", prop);
        }
        static if (is(F == string) && field.length > 4 && field[$ - 4 .. $] == "Date")
        {
            if (e.tupleof[i].length && !isIsoDate(e.tupleof[i]))
                throw new ValidationException(prop ~ " must be a date in the form YYYY-MM-DD", prop);
        }
        static if (field == "email")
        {
            if (e.email.length && !isPlausibleEmail(e.email))
                throw new ValidationException("Email is not a valid e-mail address", "Email");
        }
    }}
    validateRules(e);
}

// ---- entity specific rules (overloads; the generic fallback has none)

void validateRules(T)(const ref T) {}

void validateRules(const ref Project p)
{
    if (p.startDate.length && p.endDate.length && p.endDate < p.startDate) // ISO dates compare lexically
        throw new ValidationException("EndDate must not be before StartDate", "EndDate");
}

void validateRules(const ref Arbeitspaket a)
{
    if (a.effortDays < 0) throw new ValidationException("EffortDays must not be negative", "EffortDays");
    if (a.effortDays > 100_000) throw new ValidationException("EffortDays is implausibly large", "EffortDays");
    if (a.startDate.length && a.dueDate.length && a.dueDate < a.startDate)
        throw new ValidationException("DueDate must not be before StartDate", "DueDate");
}

void validateRules(const ref User u)
{
    foreach (c; u.username)
        if (!((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '.' || c == '_' || c == '-' || c == '@'))
            throw new ValidationException("Username may only contain letters, digits and . _ - @", "Username");
}

/// Password policy for local accounts.
void validatePassword(string password)
{
    if (password.length < 10)
        throw new ValidationException("Password must have at least 10 characters", "Password");
    if (password.length > 256)
        throw new ValidationException("Password is too long", "Password");
}

/// Case-insensitive natural key that must be unique within the entity set ("" = no uniqueness rule).
string naturalKey(T)(const ref T e)
{
    static if (is(T == Referat)) return e.code.toLower;
    else static if (is(T == Usecase) || is(T == Idee)) return e.title.toLower;
    else static if (is(T == Massnahme) || is(T == Arbeitspaket)) return "";
    else static if (is(T == User)) return e.username.toLower;
    else static if (is(T == Expert)) return e.email.toLower; // optional; empty = not checked
    else static if (__traits(hasMember, T, "name")) return e.name.toLower;
    else return "";
}

/// Human readable label of an entity (used in messages).
string labelOf(T)(const ref T e)
{
    static if (is(T == Expert)) return e.firstName ~ " " ~ e.lastName;
    else static if (is(T == Referat)) return e.code;
    else static if (is(T == User)) return e.username;
    else static if (__traits(hasMember, T, "name")) return e.name;
    else static if (__traits(hasMember, T, "title")) return e.title;
    else return e.id;
}

private bool isIsoDate(string s)
{
    if (s.length != 10) return false;
    try { Date.fromISOExtString(s); return true; }
    catch (Exception) return false;
}

private bool isPlausibleEmail(string s)
{
    import std.string : indexOf, lastIndexOf;
    auto at = s.indexOf('@');
    return at > 0 && at == s.lastIndexOf('@') && s[at + 1 .. $].indexOf('.') > 0 && !s.canFind(' ');
}

unittest
{
    import std.exception : assertThrown, assertNotThrown;
    Expert x;
    x.firstName = " Ada ";
    x.lastName = "Lovelace";
    x.themeIds = ["t1", " t1", "", "t2"];
    normalize(x);
    assert(x.firstName == "Ada" && x.themeIds == ["t1", "t2"]);
    assertNotThrown(validate(x));
    x.themeIds = null;
    assertThrown!ValidationException(validate(x)); // one or more themes
    x.themeIds = ["t1"];
    x.email = "nope";
    assertThrown!ValidationException(validate(x));

    Product p;
    p.name = "DB";
    p.productGroupId = "g";
    assertThrown!ValidationException(validate(p)); // needs a platform
    p.platformIds = ["linux"];
    assertNotThrown(validate(p));

    Project pr;
    pr.name = "X";
    pr.responsibleId = "e";
    pr.massnahmeIds = ["m"];
    pr.startDate = "2026-05-01";
    pr.endDate = "2026-04-01";
    assertThrown!ValidationException(validate(pr));
    pr.endDate = "2026-13-01";
    assertThrown!ValidationException(validate(pr));
    pr.endDate = "2026-06-01";
    assertNotThrown(validate(pr));
    assert(naturalKey(pr) == "x");
}
