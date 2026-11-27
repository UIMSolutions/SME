/// Declarative field rules, read at compile time by the domain validator, the reference
/// integrity service, the OData $metadata generator and the mappers.
module uim.sme.domain.types.annotations;

/// Field must be set. On a `string[]` it means "one or more" (cardinality 1..n).
struct Required {}

/// Maximum length of a string field.
struct MaxLength { size_t value; }

/// Field holds the id (or ids, for `string[]`) of an entity of the named entity set.
struct Ref { string entitySet; }

/// On a `string[]` reference: an id may appear in this field of only one entity, i.e. the
/// referenced entity belongs to exactly one parent (composition, 1:n).
struct Exclusive {}

/// Field is maintained by the system and cannot be written by clients.
struct ReadOnly {}

/// Field is never exposed through an API (e.g. password hashes).
struct Internal {}

/// Common identity and audit fields of every entity.
mixin template EntityBase()
{
    @ReadOnly string id;
    @ReadOnly string createdAt;  /// ISO 8601 UTC
    @ReadOnly string modifiedAt; /// ISO 8601 UTC
    @ReadOnly string modifiedBy; /// user name
}

/// OData property name of a D field: first letter upper case, "Id"/"Ids" suffix as "ID"/"IDs".
string odataName(string field) pure @safe
{
    import std.ascii : toUpper;
    if (field == "id") return "ID";
    string s = field;
    if (s[$ - 1] == '_') s = s[0 .. $ - 1]; // D keyword workaround, e.g. version_
    if (s.length > 3 && s[$ - 3 .. $] == "Ids") s = s[0 .. $ - 3] ~ "IDs";
    else if (s.length > 2 && s[$ - 2 .. $] == "Id") s = s[0 .. $ - 2] ~ "ID";
    return [cast(immutable char) toUpper(s[0])] ~ s[1 .. $];
}

unittest
{
    static assert(odataName("id") == "ID");
    static assert(odataName("themeIds") == "ThemeIDs");
    static assert(odataName("productGroupId") == "ProductGroupID");
    static assert(odataName("lastName") == "LastName");
    static assert(odataName("version_") == "Version");
}
