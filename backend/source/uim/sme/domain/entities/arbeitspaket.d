/// Arbeitspaket (work package): the smallest plannable unit of a measure.
module uim.sme.domain.entities.arbeitspaket;

import uim.sme.domain.enumerations.status;
import uim.sme.domain.types.annotations;

struct Arbeitspaket
{
    enum entitySet = "Arbeitspakete";
    enum entityType = "Arbeitspaket";

    mixin EntityBase;
    @Required @MaxLength(200) string title;
    @MaxLength(4000) string description;
    WorkStatus status = WorkStatus.open;
    string startDate; /// YYYY-MM-DD
    string dueDate;   /// YYYY-MM-DD, not before startDate
    int effortDays;   /// planned effort in person days (>= 0)
    @Required @Ref("Experts") string responsibleId; /// Verantwortlicher
}
