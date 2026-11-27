/// Loesung (solution): consists of one or more solution building blocks, may originate from ideas
/// and cover use cases.
module uim.sme.domain.entities.loesung;

import uim.sme.domain.enumerations.status;
import uim.sme.domain.types.annotations;

struct Loesung
{
    enum entitySet = "Loesungen";
    enum entityType = "Loesung";

    mixin EntityBase;
    @Required @MaxLength(200) string name; /// unique
    @MaxLength(4000) string description;
    SolutionStatus status = SolutionStatus.draft;
    @Ref("Experts") string responsibleId;                       /// optional
    @Required @Ref("Loesungsbausteine") string[] bausteinIds;   /// n:m, at least one
    @Ref("Ideen") string[] ideeIds;                             /// optional: originating ideas
    @Ref("Usecases") string[] usecaseIds;                       /// optional: covered use cases
}
