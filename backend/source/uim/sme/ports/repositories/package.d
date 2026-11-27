/// Driven ports for business data access.
module uim.sme.ports.repositories;

/// Persistence of one entity type. Implementations must be safe for use from several fibers.
interface Repository(T)
{
    T[] all();
    size_t count();
    bool find(string id, out T entity);
    void save(T entity);
    bool remove(string id);
}
