/// Role based authorization rules, applied by every use case before it touches data.
module uim.sme.application.services.accesspolicy;

import uim.sme.domain;

struct AccessPolicy
{
static:
    void requireRead(const Principal who)
    {
        if (!who.userId.length) throw new UnauthorizedException("Authentication required");
    }

    void requireWrite(const Principal who)
    {
        requireRead(who);
        if (!who.role.includes(Role.editor)) throw new ForbiddenException("The editor role is required for changes");
    }

    void requireAdmin(const Principal who)
    {
        requireRead(who);
        if (!who.role.includes(Role.admin)) throw new ForbiddenException("The admin role is required");
    }
}

unittest
{
    import std.exception : assertThrown, assertNotThrown;
    assertThrown!UnauthorizedException(AccessPolicy.requireRead(Principal.init));
    assertThrown!ForbiddenException(AccessPolicy.requireWrite(Principal("u", "v", Role.viewer)));
    assertNotThrown(AccessPolicy.requireWrite(Principal("u", "e", Role.editor)));
    assertThrown!ForbiddenException(AccessPolicy.requireAdmin(Principal("u", "e", Role.editor)));
}
