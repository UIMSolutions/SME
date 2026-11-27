/// Productgroup: groups related products. Every product belongs to exactly one group.
module uim.sme.domain.entities.productgroup;

import uim.sme.domain.types.annotations;

struct ProductGroup
{
    enum entitySet = "ProductGroups";
    enum entityType = "ProductGroup";

    mixin EntityBase;
    @Required @MaxLength(200) string name; /// unique
    @MaxLength(4000) string description;
}
