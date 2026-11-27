/// Project: a time-boxed undertaking, optionally owned by a Referat.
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
    @Ref("Referate") string referatId; /// optional n:1
}
