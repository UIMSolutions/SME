/// Product: part of exactly one product group, runs on one or more platforms.
module uim.sme.domain.entities.product;

import uim.sme.domain.types.annotations;

struct Product
{
    enum entitySet = "Products";
    enum entityType = "Product";

    mixin EntityBase;
    @Required @MaxLength(200) string name; /// unique
    @MaxLength(200) string vendor;
    @MaxLength(50) string version_;
    @MaxLength(4000) string description;
    @Required @Ref("ProductGroups") string productGroupId; /// n:1
    @Required @Ref("Platforms") string[] platformIds;      /// n:m, at least one
}
