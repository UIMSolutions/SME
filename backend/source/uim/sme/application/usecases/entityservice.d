/// Generic interactor for one kind of master data: authorization, normalisation, validation,
/// uniqueness, referential integrity and audit fields. Entity specific rules live in the
/// domain (validateRules / naturalKey overloads), not here.
module uim.sme.application.usecases.entityservice;

import std.algorithm.sorting : sort;
import std.string : toLower;
import std.traits : getUDAs, hasUDA;
import uim.sme.application.services.timeformat;
import uim.sme.application.services.accesspolicy;
import uim.sme.application.services.referenceintegrity;
import uim.sme.domain;
import uim.sme.ports;

final class EntityService(T) : EntityUseCases!T
{
    private Repository!T repo;
    private ReferenceIntegrity integrity;
    private IdGenerator ids;
    private TimeSource clock;

    this(Repository!T repo, ReferenceIntegrity integrity, IdGenerator ids, TimeSource clock)
    {
        this.repo = repo;
        this.integrity = integrity;
        this.ids = ids;
        this.clock = clock;
        integrity.register!T(repo);
    }

    T[] list(Principal who)
    {
        AccessPolicy.requireRead(who);
        auto items = repo.all();
        items.sort!((a, b) => labelOf(a).toLower < labelOf(b).toLower);
        return items;
    }

    T get(Principal who, string id)
    {
        AccessPolicy.requireRead(who);
        return load(id);
    }

    T create(Principal who, T e)
    {
        AccessPolicy.requireWrite(who);
        e.id = ids.newId();
        e.createdAt = now();
        return store(who, e);
    }

    T update(Principal who, string id, T e)
    {
        AccessPolicy.requireWrite(who);
        auto old = load(id);
        e.id = old.id;
        e.createdAt = old.createdAt;
        return store(who, e);
    }

    void remove(Principal who, string id)
    {
        AccessPolicy.requireWrite(who);
        auto old = load(id);
        integrity.checkUnused(T.entitySet, id, labelOf(old));
        repo.remove(id);
    }

    T upsert(Principal who, T e)
    {
        AccessPolicy.requireWrite(who);
        if (!e.id.length) return create(who, e);
        T old;
        if (repo.find(e.id, old)) return update(who, e.id, e);
        checkId(e.id);
        e.createdAt = now();
        return store(who, e);
    }

    void verify(Principal who, T e, const bool[string][string] pending)
    {
        AccessPolicy.requireWrite(who);
        if (e.id.length) checkId(e.id);
        normalize(e);
        validate(e);
        checkUnique(e);
        checkExclusive(e);
        integrity.checkReferences(e, pending);
    }

    private T store(Principal who, T e)
    {
        normalize(e);
        validate(e);
        checkUnique(e);
        checkExclusive(e);
        integrity.checkReferences(e);
        e.modifiedAt = now();
        e.modifiedBy = who.username;
        repo.save(e);
        return e;
    }

    private void checkUnique(const ref T e)
    {
        auto key = naturalKey(e);
        if (!key.length) return;
        foreach (other; repo.all())
            if (other.id != e.id && naturalKey(other) == key)
                throw new ConflictException(T.entityType ~ " '" ~ labelOf(e) ~ "' already exists");
    }

    /// @Exclusive references: a referenced entity may belong to only one parent.
    private void checkExclusive(const ref T e)
    {
        static foreach (i, F; typeof(T.tupleof))
            static if (hasUDA!(T.tupleof[i], Exclusive))
            {{
                enum set = getUDAs!(T.tupleof[i], Ref)[0].entitySet;
                enum prop = odataName(__traits(identifier, T.tupleof[i]));
                foreach (other; repo.all())
                {
                    if (other.id == e.id) continue;
                    foreach (id; e.tupleof[i])
                        foreach (o; other.tupleof[i])
                            if (o == id)
                                throw new ConflictException("'" ~ integrity.label(set, id) ~ "' already belongs to "
                                    ~ T.entityType ~ " '" ~ labelOf(other) ~ "'");
                }
            }}
    }

    /// Ids given by an import: 1..64 characters of [A-Za-z0-9._-].
    private static void checkId(string id)
    {
        if (id.length > 64) throw new ValidationException("ID is too long", "ID");
        foreach (c; id)
            if (!((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '-' || c == '_' || c == '.'))
                throw new ValidationException("ID may only contain letters, digits and . _ -", "ID");
    }

    private T load(string id)
    {
        T e;
        if (!repo.find(id, e)) throw new NotFoundException(T.entityType ~ " '" ~ id ~ "' not found");
        return e;
    }

    private string now() { return isoNow(clock); }
}
