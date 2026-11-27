/// Driving ports: what the presentation adapters may ask the application to do.
module uim.sme.ports.usecases;

import uim.sme.application.dtos;
import uim.sme.domain;

/// Create, read, update, delete one kind of master data. `update` receives the complete,
/// already merged entity; system fields (ID, audit) are ignored.
interface EntityUseCases(T)
{
    T[] list(Principal who);
    T get(Principal who, string id);
    T create(Principal who, T entity);
    T update(Principal who, string id, T entity);
    void remove(Principal who, string id);
}

/// All master-data use cases, in dependency order (referenced types first).
struct Catalog
{
    EntityUseCases!Referat referate;
    EntityUseCases!Theme themes;
    EntityUseCases!Platform platforms;
    EntityUseCases!ProductGroup productGroups;
    EntityUseCases!Product products;
    EntityUseCases!Expert experts;
    EntityUseCases!Project projects;
    EntityUseCases!Massnahme massnahmen;
    EntityUseCases!Usecase usecases;
}

/// Full-text search across all master data.
interface SearchUseCases
{
    /// All terms of `query` must occur (case-insensitive); best matches first.
    SearchHit[] search(Principal who, string query, size_t top);
}

interface AuthUseCases
{
    /// Password login; throws UnauthorizedException on bad credentials.
    LoginResult login(string username, string password);
    /// Verifies a bearer token (own JWT, or XSUAA JWT forwarded by the approuter).
    Authentication authenticate(string bearerToken);
    /// Issues a fresh token for a still valid local session and revokes the old one.
    LoginResult refresh(Authentication current);
    void logout(Authentication current);
    SessionInfo session(Authentication current);
    void changePassword(Principal who, PasswordChange change);

    // user administration (admin only)
    UserView[] listUsers(Principal who);
    UserView getUser(Principal who, string id);
    UserView createUser(Principal who, NewUser user);
    UserView updateUser(Principal who, string id, UserPatch patch);
    void deleteUser(Principal who, string id);
}
