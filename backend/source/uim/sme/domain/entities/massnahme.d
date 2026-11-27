/// Massnahme (measure): part of exactly one project, consists of one or more work packages and
/// covers one or more use cases.
module uim.sme.domain.entities.massnahme;

import uim.sme.domain.enumerations.status;
import uim.sme.domain.types.annotations;

struct Massnahme
{
    enum entitySet = "Massnahmen";
    enum entityType = "Massnahme";

    mixin EntityBase;
    @Required @MaxLength(200) string title;
    @MaxLength(4000) string description;
    WorkStatus status = WorkStatus.open;
    Priority priority = Priority.medium;
    string dueDate; /// YYYY-MM-DD
    @Required @Ref("Experts") string responsibleId;                        /// Verantwortlicher
    @Required @Exclusive @Ref("Arbeitspakete") string[] arbeitspaketIds;   /// 1..n, each package in one measure only
    @Required @Ref("Usecases") string[] usecaseIds;                        /// n:m, at least one
}
