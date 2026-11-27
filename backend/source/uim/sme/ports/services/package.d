/// Driven ports for technical services used by the application core.
module uim.sme.ports.services;

import std.datetime.systime : SysTime;
import std.typecons : Nullable;
import uim.sme.domain;

interface TimeSource { SysTime now(); }

interface IdGenerator { string newId(); }

interface PasswordHasher
{
    string hash(string password);
    bool verify(string password, string stored);
    bool needsRehash(string stored);
}

struct IssuedToken
{
    string token;
    string tokenId; /// jti
}

struct TokenClaims
{
    Principal principal;
    string tokenId;
    long issuedAt;
    long expiresAt;
}

/// The application's own access tokens (JWT).
interface TokenService
{
    IssuedToken issue(Principal p, long issuedAt, long expiresAt);
    bool verify(string token, out TokenClaims claims);
}

/// Identity extracted from a verified token of an external identity provider (SAP XSUAA).
struct ExternalIdentity
{
    string userName;
    string email;
    string givenName;
    string familyName;
    string zoneId;
    string subdomain;
    string[] scopes; /// local scope names without the xsappname prefix, e.g. "Editor"
    long expiresAt;
}

interface ExternalTokenValidator
{
    Nullable!ExternalIdentity validate(string token);
}
