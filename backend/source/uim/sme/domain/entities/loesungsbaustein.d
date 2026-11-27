/// Loesungsbaustein (solution building block): reusable part of solutions, may build on products.
module uim.sme.domain.entities.loesungsbaustein;

import uim.sme.domain.enumerations.status;
import uim.sme.domain.types.annotations;

struct Loesungsbaustein
{
    enum entitySet = "Loesungsbausteine";
    enum entityType = "Loesungsbaustein";

    mixin EntityBase;
    @Required @MaxLength(200) string name; /// unique
    @MaxLength(4000) string description;
    BausteinKind kind = BausteinKind.component;
    @MaxLength(50) string version_;
    @Ref("Experts") string responsibleId;  /// optional
    @Ref("Products") string[] productIds;  /// optional 0..n
}
