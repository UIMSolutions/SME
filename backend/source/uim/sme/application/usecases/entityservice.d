/// Generic interactor for one kind of master data: authorization, normalisation, validation,
/// uniqueness, referential integrity and audit fields. Entity specific rules live in the
/// domain (validateRules / naturalKey overloads), not here.
module uim.sme.application.usecases.entityservice;

import std.algorithm.sorting : sort;
import std.string : toLower;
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

    private T store(Principal who, T e)
    {
        normalize(e);
        validate(e);
        checkUnique(e);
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

    private T load(string id)
    {
        T e;
        if (!repo.find(id, e)) throw new NotFoundException(T.entityType ~ " '" ~ id ~ "' not found");
        return e;
    }

    private string now() { return isoNow(clock); }
}
