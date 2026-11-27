/// Authorization roles. Higher roles include the rights of lower ones.
module uim.sme.domain.enumerations.role;

import uim.sme.domain.exceptions.errors;

enum Role : string
{
    viewer = "viewer", /// read all master data
    editor = "editor", /// create, change and delete master data
    admin = "admin"    /// additionally manage users
}

Role parseRole(string s)
{
    switch (s)
    {
        case "viewer": return Role.viewer;
        case "editor": return Role.editor;
        case "admin": return Role.admin;
        default: throw new ValidationException("Unknown role '" ~ s ~ "'", "Role");
    }
}

int rank(Role r) pure nothrow @safe
{
    final switch (r)
    {
        case Role.viewer: return 1;
        case Role.editor: return 2;
        case Role.admin: return 3;
    }
}

bool includes(Role have, Role need) pure nothrow @safe { return rank(have) >= rank(need); }

unittest
{
    assert(parseRole("editor") == Role.editor);
    assert(Role.admin.includes(Role.editor) && !Role.viewer.includes(Role.editor));
    import std.exception : assertThrown;
    assertThrown!ValidationException(parseRole("root"));
}
