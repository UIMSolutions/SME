module uim.sme.domain.entities;

public import uim.sme.domain.entities.arbeitspaket;
public import uim.sme.domain.entities.expert;
public import uim.sme.domain.entities.idee;
public import uim.sme.domain.entities.loesung;
public import uim.sme.domain.entities.loesungsbaustein;
public import uim.sme.domain.entities.massnahme;
public import uim.sme.domain.entities.platform;
public import uim.sme.domain.entities.product;
public import uim.sme.domain.entities.productgroup;
public import uim.sme.domain.entities.project;
public import uim.sme.domain.entities.referat;
public import uim.sme.domain.entities.theme;
public import uim.sme.domain.entities.usecase;
public import uim.sme.domain.entities.user;

import std.meta : AliasSeq;

/// Every managed master-data entity, in dependency order: every type comes after all types it
/// references (used for demo data, import and export).
alias CatalogEntities = AliasSeq!(Referat, Theme, Platform, ProductGroup, Product, Expert, Usecase,
    Arbeitspaket, Massnahme, Project, Idee, Loesungsbaustein, Loesung);
