/// Platform: a technical runtime environment that products run on.
module uim.sme.domain.entities.platform;

import uim.sme.domain.types.annotations;

struct Platform
{
    enum entitySet = "Platforms";
    enum entityType = "Platform";

    mixin EntityBase;
    @Required @MaxLength(200) string name; /// unique
    @MaxLength(200) string vendor;
    @MaxLength(4000) string description;
}
