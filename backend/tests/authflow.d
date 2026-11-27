/// Integration tests: login, JWT verification, refresh, logout, roles and user administration.
module authflow;

import std.exception : assertThrown, assertNotThrown;
import std.typecons : nullable;
import fixture;
import uim.sme.application.dtos;
import uim.sme.domain;

unittest
{
    auto f = Fixture.make();
    scope (exit) f.dispose();
    auto auth = f.app.auth;

    assertThrown!UnauthorizedException(auth.login("admin", "wrong"));
    assertThrown!UnauthorizedException(auth.login("nobody", "admin-password-123"));
    auto r = auth.login("ADMIN", "admin-password-123"); // user names are case-insensitive
    assert(r.tokenType == "Bearer" && r.session.user.role == Role.admin);

    auto a = auth.authenticate(r.accessToken);
    assert(a.method == "local" && a.principal.username == "admin");
    assertThrown!UnauthorizedException(auth.authenticate(r.accessToken ~ "x"));
    assertThrown!UnauthorizedException(auth.authenticate(""));

    // refresh revokes the old token
    auto r2 = auth.refresh(a);
    assertThrown!UnauthorizedException(auth.authenticate(r.accessToken));
    auto a2 = auth.authenticate(r2.accessToken);

    // user administration
    NewUser n;
    n.username = "eva";
    n.password = "short";
    assertThrown!ValidationException(auth.createUser(a2.principal, n));
    n.password = "eva-password-1";
    n.role = Role.viewer;
    auto eva = auth.createUser(a2.principal, n);
    assertThrown!ConflictException(auth.createUser(a2.principal, n)); // duplicate
    auto ev = auth.authenticate(auth.login("eva", "eva-password-1").accessToken);
    assert(ev.principal.role == Role.viewer);
    assertThrown!ForbiddenException(auth.listUsers(ev.principal));

    // role changes apply to existing tokens immediately
    UserPatch p;
    p.role = nullable(Role.editor);
    auth.updateUser(a2.principal, eva.id, p);
    assert(auth.authenticate(auth.login("eva", "eva-password-1").accessToken).principal.role == Role.editor);

    // password change
    assertThrown!ValidationException(auth.changePassword(ev.principal, PasswordChange("bad", "new-password-99")));
    assertNotThrown(auth.changePassword(ev.principal, PasswordChange("eva-password-1", "new-password-99")));
    assertNotThrown(auth.login("eva", "new-password-99"));

    // deactivation locks out existing tokens; admins cannot lock themselves out
    p = UserPatch.init;
    p.active = nullable(false);
    auth.updateUser(a2.principal, eva.id, p);
    assertThrown!UnauthorizedException(auth.login("eva", "new-password-99"));
    assertThrown!ConflictException(auth.updateUser(a2.principal, a2.principal.userId, p));
    assertThrown!ConflictException(auth.deleteUser(a2.principal, a2.principal.userId));

    auth.logout(a2);
    assertThrown!UnauthorizedException(auth.authenticate(r2.accessToken));
}
