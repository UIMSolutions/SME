/// Usecase: a business scenario that requires one or more products.
module uim.sme.domain.entities.usecase;

import uim.sme.domain.enumerations.status;
import uim.sme.domain.types.annotations;

struct Usecase
{
    enum entitySet = "Usecases";
    enum entityType = "Usecase";

    mixin EntityBase;
    @Required @MaxLength(200) string title; /// unique
    @MaxLength(4000) string description;
    Priority priority = Priority.medium;
    @Required @Ref("Products") string[] productIds; /// n:m, at least one
}
