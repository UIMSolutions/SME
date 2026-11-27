/// Idee (idea): a proposal that may lead to a solution.
module uim.sme.domain.entities.idee;

import uim.sme.domain.enumerations.status;
import uim.sme.domain.types.annotations;

struct Idee
{
    enum entitySet = "Ideen";
    enum entityType = "Idee";

    mixin EntityBase;
    @Required @MaxLength(200) string title; /// unique
    @MaxLength(4000) string description;
    @MaxLength(2000) string benefit;        /// expected benefit (Nutzen)
    IdeaStatus status = IdeaStatus.submitted;
    Priority priority = Priority.medium;
    @Ref("Experts") string submitterId;     /// optional: who submitted it
    @Ref("Themes") string[] themeIds;       /// optional 0..n
}
