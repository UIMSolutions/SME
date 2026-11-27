/// Referat: an organisational unit (department) that owns projects and employs experts.
module uim.sme.domain.entities.referat;

import uim.sme.domain.types.annotations;

struct Referat
{
    enum entitySet = "Referate";
    enum entityType = "Referat";

    mixin EntityBase;
    @Required @MaxLength(20) string code; /// short code, unique (e.g. "IT 3")
    @Required @MaxLength(200) string name;
    @MaxLength(200) string head;          /// head of department
    @MaxLength(4000) string description;
}
