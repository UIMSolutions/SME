/// Expert: a person who cares about one or more themes.
module uim.sme.domain.entities.expert;

import uim.sme.domain.types.annotations;

struct Expert
{
    enum entitySet = "Experts";
    enum entityType = "Expert";

    mixin EntityBase;
    @Required @MaxLength(100) string firstName;
    @Required @MaxLength(100) string lastName;
    @MaxLength(254) string email;
    @MaxLength(50) string phone;
    @Ref("Referate") string referatId;           /// optional n:1
    @Required @Ref("Themes") string[] themeIds;  /// n:m, at least one
}
