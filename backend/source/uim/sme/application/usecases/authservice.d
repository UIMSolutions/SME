/// Authentication and user administration.
///
/// Local login: username + password (PBKDF2) -> own JWT (HS256), refreshable, revocable.
/// SAP BTP: the approuter forwards the user's XSUAA JWT (RS256); its scopes Viewer / Editor /
/// Admin map to the roles. XSUAA users have no local account.
module uim.sme.application.usecases.authservice;

import std.algorithm.searching : canFind;
import std.algorithm.sorting : sort;
import std.string : strip, toLower;
import vibe.core.log : logInfo, logWarn;
import uim.sme.application.dtos;
import uim.sme.application.services.accesspolicy;
import uim.sme.application.services.timeformat;
import uim.sme.domain;
import uim.sme.ports;

struct AuthSettings
{
    bool localLogin = true;   /// accept username/password logins and own JWTs
    long tokenTtlSeconds = 8 * 3600;
}

final class AuthService : AuthUseCases
{
    private Repository!User users;
    private PasswordHasher hasher;
    private TokenService tokens;
    private TokenRevocationStore revoked;
    private ExternalTokenValidator xsuaa; /// null = XSUAA not configured
    private IdGenerator ids;
    private TimeSource clock;
    private AuthSettings settings;
    private string dummyHash; /// equalises timing for unknown users

    this(Repository!User users, PasswordHasher hasher, TokenService tokens, TokenRevocationStore revoked,
        ExternalTokenValidator xsuaa, IdGenerator ids, TimeSource clock, AuthSettings settings)
    {
        this.users = users;
        this.hasher = hasher;
        this.tokens = tokens;
        this.revoked = revoked;
        this.xsuaa = xsuaa;
        this.ids = ids;
        this.clock = clock;
        this.settings = settings;
        dummyHash = hasher.hash("dummy password for timing");
    }

    /// Creates the first administrator if there is no user at all. Returns true if created.
    bool bootstrapAdmin(string username, string password)
    {
        if (users.count() > 0) return false;
        User u;
        u.id = ids.newId();
        u.username = username;
        u.displayName = "Administrator";
        u.role = Role.admin;
        u.passwordHash = hasher.hash(password);
        u.createdAt = u.modifiedAt = isoNow(clock);
        u.modifiedBy = "system";
        users.save(u);
        logInfo("Created initial administrator '%s'", username);
        return true;
    }

    // ---------------------------------------------------------------- sessions

    LoginResult login(string username, string password)
    {
        if (!settings.localLogin) throw new ForbiddenException("Password login is disabled");
        User u;
        bool found = findByName(username.strip, u);
        // always verify a hash so that unknown users are not faster to reject
        bool ok = hasher.verify(password, found ? u.passwordHash : dummyHash) && found;
        if (!ok || !u.active)
        {
            logWarn("Failed login for '%s'", username);
            throw new UnauthorizedException("Invalid username or password");
        }
        if (hasher.needsRehash(u.passwordHash))
        {
            u.passwordHash = hasher.hash(password);
            users.save(u);
        }
        return issueFor(u);
    }

    Authentication authenticate(string token)
    {
        if (!token.length) throw new UnauthorizedException("Missing bearer token");
        TokenClaims c;
        if (settings.localLogin && tokens.verify(token, c))
        {
            if (revoked.isRevoked(c.tokenId)) throw new UnauthorizedException("Token has been revoked");
            User u; // the account may have been deactivated or changed since the token was issued
            if (!users.find(c.principal.userId, u) || !u.active)
                throw new UnauthorizedException("User is not active");
            c.principal.role = u.role;
            c.principal.displayName = u.displayName;
            return Authentication(c.principal, "local", c.tokenId, c.issuedAt, c.expiresAt);
        }
        if (xsuaa !is null)
        {
            auto ext = xsuaa.validate(token);
            if (!ext.isNull)
            {
                auto id = ext.get;
                Role role;
                if (id.scopes.canFind("Admin")) role = Role.admin;
                else if (id.scopes.canFind("Editor")) role = Role.editor;
                else if (id.scopes.canFind("Viewer")) role = Role.viewer;
                else throw new ForbiddenException("No SME role collection assigned");
                auto display = (id.givenName ~ " " ~ id.familyName).strip;
                auto p = Principal("xsuaa:" ~ id.userName, id.userName, role, display.length ? display : id.userName);
                return Authentication(p, "xsuaa", "", 0, id.expiresAt, id.email);
            }
        }
        throw new UnauthorizedException("Invalid or expired token");
    }

    LoginResult refresh(Authentication current)
    {
        if (current.method != "local") throw new ForbiddenException("Only local sessions can be refreshed");
        User u;
        if (!users.find(current.principal.userId, u) || !u.active) throw new UnauthorizedException("User is not active");
        revoked.revoke(current.tokenId, current.expiresAt);
        return issueFor(u);
    }

    void logout(Authentication current)
    {
        if (current.method == "local") revoked.revoke(current.tokenId, current.expiresAt);
    }

    SessionInfo session(Authentication current)
    {
        SessionInfo s;
        s.authMethod = current.method;
        s.expiresAt = current.expiresAt;
        User u;
        if (current.method == "local" && users.find(current.principal.userId, u))
            s.user = toView(u);
        else
        {
            s.user.id = current.principal.userId;
            s.user.username = current.principal.username;
            s.user.displayName = current.principal.displayName;
            s.user.email = current.email;
            s.user.role = current.principal.role;
            s.user.external = true;
        }
        return s;
    }

    void changePassword(Principal who, PasswordChange change)
    {
        AccessPolicy.requireRead(who);
        User u;
        if (!users.find(who.userId, u)) throw new ForbiddenException("Only local accounts have a password");
        if (!hasher.verify(change.currentPassword, u.passwordHash))
            throw new ValidationException("The current password is wrong", "CurrentPassword");
        validatePassword(change.newPassword);
        u.passwordHash = hasher.hash(change.newPassword);
        touch(u, who);
        users.save(u);
    }

    // ---------------------------------------------------------------- user administration

    UserView[] listUsers(Principal who)
    {
        AccessPolicy.requireAdmin(who);
        UserView[] r;
        foreach (u; users.all()) r ~= toView(u);
        r.sort!((a, b) => a.username.toLower < b.username.toLower);
        return r;
    }

    UserView getUser(Principal who, string id)
    {
        AccessPolicy.requireAdmin(who);
        return toView(load(id));
    }

    UserView createUser(Principal who, NewUser n)
    {
        AccessPolicy.requireAdmin(who);
        User u;
        u.id = ids.newId();
        u.username = n.username;
        u.displayName = n.displayName;
        u.email = n.email;
        u.role = n.role;
        u.active = n.active;
        validatePassword(n.password);
        u.passwordHash = hasher.hash(n.password);
        u.createdAt = isoNow(clock);
        store(who, u);
        return toView(u);
    }

    UserView updateUser(Principal who, string id, UserPatch p)
    {
        AccessPolicy.requireAdmin(who);
        auto u = load(id);
        if (!p.displayName.isNull) u.displayName = p.displayName.get;
        if (!p.email.isNull) u.email = p.email.get;
        if (!p.role.isNull) u.role = p.role.get;
        if (!p.active.isNull) u.active = p.active.get;
        if (u.id == who.userId && (u.role != Role.admin || !u.active))
            throw new ConflictException("You cannot remove your own administrator rights");
        if (!p.password.isNull && p.password.get.length)
        {
            validatePassword(p.password.get);
            u.passwordHash = hasher.hash(p.password.get);
        }
        store(who, u);
        return toView(u);
    }

    void deleteUser(Principal who, string id)
    {
        AccessPolicy.requireAdmin(who);
        load(id);
        if (id == who.userId) throw new ConflictException("You cannot delete your own account");
        users.remove(id);
    }

    // ---------------------------------------------------------------- internals

    private LoginResult issueFor(const ref User u)
    {
        const now = clock.now().toUnixTime();
        const exp = now + settings.tokenTtlSeconds;
        auto t = tokens.issue(Principal(u.id, u.username, u.role, u.displayName), now, exp);
        LoginResult r;
        r.accessToken = t.token;
        r.expiresIn = settings.tokenTtlSeconds;
        r.expiresAt = exp;
        r.session = SessionInfo(toView(u), "local", exp);
        return r;
    }

    private void store(Principal who, ref User u)
    {
        normalize(u);
        validate(u);
        auto key = naturalKey(u);
        foreach (o; users.all())
            if (o.id != u.id && naturalKey(o) == key)
                throw new ConflictException("User '" ~ u.username ~ "' already exists");
        touch(u, who);
        users.save(u);
    }

    private void touch(ref User u, Principal who)
    {
        u.modifiedAt = isoNow(clock);
        u.modifiedBy = who.username;
    }

    private bool findByName(string username, out User u)
    {
        auto key = username.toLower;
        foreach (x; users.all())
            if (x.username.toLower == key) { u = x; return true; }
        return false;
    }

    private User load(string id)
    {
        User u;
        if (!users.find(id, u)) throw new NotFoundException("User '" ~ id ~ "' not found");
        return u;
    }
}
