/// Massnahme: a measure / action item, optionally assigned to a project.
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
    MassnahmeStatus status = MassnahmeStatus.open;
    Priority priority = Priority.medium;
    string dueDate; /// YYYY-MM-DD
    @Ref("Projects") string projectId; /// optional n:1
}
