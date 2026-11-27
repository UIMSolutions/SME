/// Referential integrity across entity sets, driven by the @Ref annotations:
///  - on create/update every referenced id must exist,
///  - an entity that is still referenced cannot be deleted.
module uim.sme.application.services.referenceintegrity;

import std.array : join;
import std.traits : getUDAs, hasUDA;
import uim.sme.domain;
import uim.sme.ports.repositories;

final class ReferenceIntegrity
{
    private bool delegate(string id)[string] existsIn;
    private string delegate(string id)[string] labelIn;
    private string[] delegate(string entitySet, string id)[] usageFinders;

    /// Makes T known as reference target and as referencing type.
    void register(T)(Repository!T repo)
    {
        existsIn[T.entitySet] = (string id) { T x; return repo.find(id, x); };
        labelIn[T.entitySet] = (string id) { T x; return repo.find(id, x) ? labelOf(x) : id; };
        usageFinders ~= (string set, string id) {
            string[] hits;
            foreach (e; repo.all())
            {
                bool uses;
                static foreach (i, F; typeof(T.tupleof))
                    static if (hasUDA!(T.tupleof[i], Ref))
                        if (getUDAs!(T.tupleof[i], Ref)[0].entitySet == set)
                        {
                            static if (is(F == string[]))
                            {
                                foreach (v; e.tupleof[i]) if (v == id) uses = true;
                            }
                            else if (e.tupleof[i] == id) uses = true;
                        }
                if (uses) hits ~= T.entityType ~ " '" ~ labelOf(e) ~ "'";
            }
            return hits;
        };
    }

    /// Display label of an entity of any registered set (the id if unknown).
    string label(string entitySet, string id)
    {
        if (auto f = entitySet in labelIn) return (*f)(id);
        return id;
    }

    /// Throws ValidationException if a referenced entity does not exist (neither stored nor in `pending`).
    void checkReferences(T)(const ref T e, const bool[string][string] pending = null)
    {
        static foreach (i, F; typeof(T.tupleof))
            static if (hasUDA!(T.tupleof[i], Ref))
            {{
                enum set = getUDAs!(T.tupleof[i], Ref)[0].entitySet;
                enum prop = odataName(__traits(identifier, T.tupleof[i]));
                auto exists = set in existsIn;
                assert(exists, "entity set " ~ set ~ " is not registered");
                static if (is(F == string[])) auto ids = e.tupleof[i];
                else auto ids = e.tupleof[i].length ? [e.tupleof[i]] : null;
                auto batch = set in pending;
                foreach (id; ids)
                    if (!(*exists)(id) && !(batch && id in *batch))
                        throw new ValidationException(prop ~ " references an unknown entry of " ~ set ~ " ('" ~ id ~ "')", prop);
            }}
    }

    /// Throws ConflictException if the entity is still referenced.
    void checkUnused(string entitySet, string id, string label)
    {
        string[] hits;
        foreach (f; usageFinders) hits ~= f(entitySet, id);
        if (!hits.length) return;
        auto shown = hits.length > 5 ? hits[0 .. 5].join(", ") ~ " ..." : hits.join(", ");
        throw new ConflictException("'" ~ label ~ "' is still used by " ~ shown);
    }
}
