/// Export and import of all master data. The import is a two-phase operation:
///  1. verify every row against all rules (references to rows of the same import count as valid),
///  2. only if no row failed and it is not a dry run: write all rows in dependency order
///     (create with the given ID, or update an existing entity with that ID).
/// Users are never exported or imported (passwords).
module uim.sme.application.usecases.datatransferservice;

import uim.sme.application.dtos;
import uim.sme.application.services.accesspolicy;
import uim.sme.domain;
import uim.sme.ports;

final class DataTransferService : DataTransferUseCases
{
    private Catalog catalog;
    private IdGenerator ids;

    this(Catalog catalog, IdGenerator ids)
    {
        this.catalog = catalog;
        this.ids = ids;
    }

    CatalogData exportData(Principal who)
    {
        AccessPolicy.requireRead(who);
        CatalogData d;
        static foreach (i, _; CatalogEntities)
            d[i] = catalog.tupleof[i].list(who);
        return d;
    }

    ImportReport importData(Principal who, CatalogData data, bool dryRun)
    {
        AccessPolicy.requireWrite(who);
        ImportReport rep;
        rep.dryRun = dryRun;

        // rows without ID get one now, so that the whole batch is addressable
        bool[string][string] pending;
        static foreach (i, T; CatalogEntities)
            foreach (ref e; data[i])
            {
                if (!e.id.length) e.id = ids.newId();
                pending[T.entitySet][e.id] = true;
            }

        // phase 1: verify
        static foreach (i, T; CatalogEntities)
        {{
            bool[string] keys; // natural keys within this import
            foreach (n, e; data[i])
            {
                ImportResult r = ImportResult(T.entitySet, n + 1, e.id, labelOf(e));
                try
                {
                    r.action = exists(catalog.tupleof[i], who, e.id) ? "update" : "create";
                    catalog.tupleof[i].verify(who, e, pending);
                    auto key = naturalKey(e);
                    if (key.length)
                    {
                        if (key in keys) throw new ConflictException(T.entityType ~ " '" ~ labelOf(e) ~ "' occurs twice in the import");
                        keys[key] = true;
                    }
                    if (r.action == "create") rep.created++; else rep.updated++;
                }
                catch (DomainException ex)
                {
                    r.action = "error";
                    r.message = ex.msg;
                    if (auto v = cast(ValidationException) ex) r.field = v.field;
                    rep.failed++;
                }
                rep.results ~= r;
            }
        }}
        if (dryRun || rep.failed) return rep;

        // phase 2: apply in dependency order
        size_t k;
        static foreach (i, T; CatalogEntities)
            foreach (e; data[i])
            {
                try catalog.tupleof[i].upsert(who, e);
                catch (DomainException ex)
                {
                    // only possible when a row conflicts with another row of the same import
                    rep.results[k].action = "error";
                    rep.results[k].message = ex.msg;
                    rep.failed++;
                }
                k++;
            }
        rep.applied = true;
        return rep;
    }

    private static bool exists(T)(EntityUseCases!T uc, Principal who, string id)
    {
        try { uc.get(who, id); return true; }
        catch (NotFoundException) return false;
    }
}
