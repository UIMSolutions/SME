/// Theme: a subject area that experts care about.
module uim.sme.domain.entities.theme;

import uim.sme.domain.types.annotations;

struct Theme
{
    enum entitySet = "Themes";
    enum entityType = "Theme";

    mixin EntityBase;
    @Required @MaxLength(200) string name; /// unique
    @MaxLength(4000) string description;
}
