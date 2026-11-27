/// The authenticated caller, as established from a verified token.
module uim.sme.domain.types.principal;

import uim.sme.domain.enumerations.role;

struct Principal
{
    string userId;
    string username;
    Role role = Role.viewer;
    string displayName;
}
