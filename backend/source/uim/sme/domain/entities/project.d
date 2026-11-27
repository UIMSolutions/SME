/// Project: a time-boxed undertaking with one or more measures (Maßnahmen) and a responsible expert.
module uim.sme.domain.entities.project;

import uim.sme.domain.enumerations.status;
import uim.sme.domain.types.annotations;

struct Project
{
    enum entitySet = "Projects";
    enum entityType = "Project";

    mixin EntityBase;
    @Required @MaxLength(200) string name; /// unique
    @MaxLength(4000) string description;
    ProjectStatus status = ProjectStatus.planned;
    string startDate; /// YYYY-MM-DD
    string endDate;   /// YYYY-MM-DD, not before startDate
    @Required @Ref("Experts") string responsibleId;                    /// Verantwortlicher
    @Ref("Referate") string referatId;                                 /// optional n:1
    @Required @Exclusive @Ref("Massnahmen") string[] massnahmeIds;     /// 1..n, each measure in one project only
}
