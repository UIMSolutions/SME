/// In-memory revocation list of token ids. Entries are dropped once the token would have expired
/// anyway. A restart clears it, which is acceptable because tokens are short-lived; for several
/// backend instances use a shared store (e.g. Redis) behind the same port.
module uim.sme.persistence.storages.tokenrevocation;

import core.sync.mutex : Mutex;
import std.datetime.systime : Clock;
import uim.sme.ports.storages;

final class InMemoryTokenRevocation : TokenRevocationStore
{
    private long[string] revoked; // jti -> exp
    private Mutex lock;
    private long lastSweep;

    this() { lock = new Mutex; }

    void revoke(string tokenId, long expiresAt)
    {
        if (!tokenId.length) return;
        lock.lock();
        scope (exit) lock.unlock();
        revoked[tokenId] = expiresAt;
        sweep();
    }

    bool isRevoked(string tokenId)
    {
        lock.lock();
        scope (exit) lock.unlock();
        return (tokenId in revoked) !is null;
    }

    private void sweep()
    {
        const now = Clock.currTime.toUnixTime();
        if (now - lastSweep < 60) return;
        lastSweep = now;
        string[] gone;
        foreach (id, exp; revoked) if (exp + 120 < now) gone ~= id;
        foreach (id; gone) revoked.remove(id);
    }
}

unittest
{
    auto r = new InMemoryTokenRevocation;
    r.revoke("a", long.max / 2);
    assert(r.isRevoked("a") && !r.isRevoked("b"));
}
