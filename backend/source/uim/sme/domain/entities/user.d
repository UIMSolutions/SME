/// User: a local account that can sign in (password login, JWT).
module uim.sme.domain.entities.user;

import uim.sme.domain.enumerations.role;
import uim.sme.domain.types.annotations;

struct User
{
    enum entitySet = "Users";
    enum entityType = "User";

    mixin EntityBase;
    @Required @MaxLength(64) string username; /// unique, case-insensitive
    @MaxLength(200) string displayName;
    @MaxLength(254) string email;
    Role role = Role.viewer;
    bool active = true;
    @Internal string passwordHash; /// pbkdf2-sha256$iter$salt$hash
}
