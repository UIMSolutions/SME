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

    /// Import: creates the entity with its given id, or updates it if the id exists (empty id = new).
    T upsert(Principal who, T entity);
    /// Import dry run: checks all rules without saving. `pending` holds ids (per entity set) that the
    /// same import will create, so references to them count as valid.
    void verify(Principal who, T entity, const bool[string][string] pending);
}

/// All master-data use cases, in the order of `CatalogEntities` (referenced types first).
struct Catalog
{
    EntityUseCases!Referat referate;
    EntityUseCases!Theme themes;
    EntityUseCases!Platform platforms;
    EntityUseCases!ProductGroup productGroups;
    EntityUseCases!Product products;
    EntityUseCases!Expert experts;
    EntityUseCases!Usecase usecases;
    EntityUseCases!Arbeitspaket arbeitspakete;
    EntityUseCases!Massnahme massnahmen;
    EntityUseCases!Project projects;
    EntityUseCases!Idee ideen;
    EntityUseCases!Loesungsbaustein loesungsbausteine;
    EntityUseCases!Loesung loesungen;
}

static foreach (i, T; CatalogEntities)
    static assert(is(typeof(Catalog.tupleof[i]) == EntityUseCases!T), "Catalog must follow CatalogEntities");

/// Dashboard figures and analyses, computed from the current data.
interface AnalyticsUseCases
{
    Dashboard dashboard(Principal who);
}

/// Export and import of all master data (users excluded).
interface DataTransferUseCases
{
    CatalogData exportData(Principal who);
    /// Checks every row first; applies only if all rows are valid and `dryRun` is false.
    ImportReport importData(Principal who, CatalogData data, bool dryRun);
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
