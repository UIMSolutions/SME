/// Driven ports for low-level stores.
module uim.sme.ports.storages;

/// Revoked token ids (jti) until their natural expiry (logout, refresh).
interface TokenRevocationStore
{
    void revoke(string tokenId, long expiresAt);
    bool isRevoked(string tokenId);
}
