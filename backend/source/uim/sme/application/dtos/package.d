/// Request / response models of the use cases.
module uim.sme.application.dtos;

import std.typecons : Nullable;
import uim.sme.domain;

/// A user as shown to clients (never contains the password hash).
struct UserView
{
    enum entitySet = "Users";
    enum entityType = "User";

    mixin EntityBase;
    @Required @MaxLength(64) string username;
    @MaxLength(200) string displayName;
    @MaxLength(254) string email;
    Role role = Role.viewer;
    bool active = true;
    @ReadOnly bool external; /// true for XSUAA identities (no local account)
}

UserView toView(const User u)
{
    UserView v;
    v.id = u.id;
    v.createdAt = u.createdAt;
    v.modifiedAt = u.modifiedAt;
    v.modifiedBy = u.modifiedBy;
    v.username = u.username;
    v.displayName = u.displayName;
    v.email = u.email;
    v.role = u.role;
    v.active = u.active;
    return v;
}

/// One hit of the global search.
struct SearchHit
{
    string entitySet;  /// e.g. "Products"
    string entityType; /// e.g. "Product"
    string id;
    string label;      /// display name of the entity
    string field;      /// OData property the snippet comes from ("" = label)
    string snippet;    /// text around the first match
    int score;         /// higher = better
}

struct NewUser
{
    string username;
    string displayName;
    string email;
    string password;
    Role role = Role.viewer;
    bool active = true;
}

struct UserPatch
{
    Nullable!string displayName;
    Nullable!string email;
    Nullable!string password;
    Nullable!Role role;
    Nullable!bool active;
}

struct PasswordChange
{
    string currentPassword;
    string newPassword;
}

/// Result of verifying a bearer token.
struct Authentication
{
    Principal principal;
    string method;   /// "local" (own JWT) or "xsuaa"
    string tokenId;  /// jti of a local token
    long issuedAt;
    long expiresAt;
    string email;    /// xsuaa only
}

struct SessionInfo
{
    UserView user;
    string authMethod;
    long expiresAt;
}

struct LoginResult
{
    string accessToken;
    string tokenType = "Bearer";
    long expiresIn;  /// seconds
    long expiresAt;  /// unix time
    SessionInfo session;
}
