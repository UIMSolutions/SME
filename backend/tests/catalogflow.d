/// Integration tests of the master data rules: cardinalities, referential integrity,
/// uniqueness and authorization.
module catalogflow;

import std.exception : assertThrown, assertNotThrown;
import fixture;
import uim.sme.domain;

unittest
{
    auto f = Fixture.make();
    scope (exit) f.dispose();
    auto c = f.app.catalog;
    auto editor = Principal("e", "editor", Role.editor);
    auto viewer = Principal("v", "viewer", Role.viewer);

    Theme t;
    t.name = "Cloud";
    assertThrown!ForbiddenException(c.themes.create(viewer, t));
    t = c.themes.create(editor, t);
    Theme dup;
    dup.name = "cloud";
    assertThrown!ConflictException(c.themes.create(editor, dup));

    // every expert cares about one or more themes, which must exist
    Expert e;
    e.firstName = "Ada";
    e.lastName = "Lovelace";
    assertThrown!ValidationException(c.experts.create(editor, e));
    e.themeIds = ["does-not-exist"];
    assertThrown!ValidationException(c.experts.create(editor, e));
    e.themeIds = [t.id];
    e = c.experts.create(editor, e);
    assert(e.id.length && e.modifiedBy == "editor");

    // a theme still referenced by an expert cannot be deleted
    assertThrown!ConflictException(c.themes.remove(editor, t.id));

    // every product: exactly one product group, one or more platforms
    ProductGroup g;
    g.name = "Datenbanken";
    g = c.productGroups.create(editor, g);
    Platform pl;
    pl.name = "Linux";
    pl = c.platforms.create(editor, pl);
    Product p;
    p.name = "PostgreSQL";
    p.platformIds = [pl.id];
    assertThrown!ValidationException(c.products.create(editor, p)); // no group
    p.productGroupId = g.id;
    p.platformIds = null;
    assertThrown!ValidationException(c.products.create(editor, p)); // no platform
    p.platformIds = [pl.id, pl.id];
    p = c.products.create(editor, p);
    assert(p.platformIds == [pl.id]); // de-duplicated

    // every use case requires one or more products
    Usecase u;
    u.title = "Speichern";
    assertThrown!ValidationException(c.usecases.create(editor, u));
    u.productIds = [p.id];
    u = c.usecases.create(editor, u);
    assertThrown!ConflictException(c.products.remove(editor, p.id));
    assertThrown!ConflictException(c.platforms.remove(editor, pl.id));

    // update keeps identity, delete order respects references
    u.title = "Daten speichern";
    auto u2 = c.usecases.update(editor, u.id, u);
    assert(u2.id == u.id && u2.createdAt == u.createdAt);
    c.usecases.remove(editor, u.id);
    assertNotThrown(c.products.remove(editor, p.id));
    assertThrown!NotFoundException(c.products.get(viewer, p.id));

    // projects and measures
    Project pr;
    pr.name = "Migration";
    pr.startDate = "2026-01-01";
    pr.endDate = "2025-01-01";
    assertThrown!ValidationException(c.projects.create(editor, pr));
    pr.endDate = "";
    pr = c.projects.create(editor, pr);
    Massnahme m;
    m.title = "Lasttest";
    m.projectId = pr.id;
    c.massnahmen.create(editor, m);
    assertThrown!ConflictException(c.projects.remove(editor, pr.id));
}

unittest
{
    auto f = Fixture.make(true);
    scope (exit) f.dispose();
    auto who = Principal("v", "viewer", Role.viewer);
    assert(f.app.catalog.usecases.list(who).length == 3);
    assert(f.app.catalog.products.list(who).length == 5);
}

/// Global search over the demo data.
unittest
{
    auto f = Fixture.make(true);
    scope (exit) f.dispose();
    auto who = Principal("v", "viewer", Role.viewer);
    auto hits = f.app.search.search(who, "postgre", 10);
    assert(hits.length >= 1 && hits[0].entitySet == "Products" && hits[0].label == "PostgreSQL");
    auto cloud = f.app.search.search(who, "cloud", 50); // theme, platform, product, project ...
    bool[string] sets;
    foreach (h; cloud) sets[h.entitySet] = true;
    assert("Themes" in sets && "Platforms" in sets && "Projects" in sets);
    assert(f.app.search.search(who, "anna meier", 5)[0].entitySet == "Experts");
    assertThrown!ValidationException(f.app.search.search(who, "x", 5));
    assertThrown!UnauthorizedException(f.app.search.search(Principal.init, "cloud", 5));
}
