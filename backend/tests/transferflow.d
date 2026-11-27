/// Integration tests: export -> import round trip, dry run, all-or-nothing, analytics.
module transferflow;

import std.algorithm.searching : canFind;
import std.exception : assertThrown;
import fixture;
import uim.sme.application.dtos;
import uim.sme.domain;

unittest
{
    auto src = Fixture.make(true);
    scope (exit) src.dispose();
    auto admin = Principal("a", "admin", Role.admin);
    auto viewer = Principal("v", "viewer", Role.viewer);
    auto data = src.app.transfer.exportData(viewer);
    assert(data[0].length == 2 && data[$ - 1].length == 1); // Referate ... Loesungen

    // import everything into an empty system
    auto dst = Fixture.make(false);
    scope (exit) dst.dispose();
    assertThrown!ForbiddenException(dst.app.transfer.importData(viewer, data, true));
    auto dry = dst.app.transfer.importData(admin, data, true);
    assert(dry.dryRun && !dry.applied && dry.failed == 0 && dry.created > 30);
    assert(dst.app.catalog.projects.list(viewer).length == 0, "dry run writes nothing");
    auto rep = dst.app.transfer.importData(admin, data, false);
    assert(rep.applied && rep.failed == 0);
    assert(dst.app.catalog.projects.list(viewer).length == 2);
    assert(dst.app.catalog.projects.list(viewer)[0].id.length);

    // re-import = updates only
    auto again = dst.app.transfer.importData(admin, src.app.transfer.exportData(viewer), false);
    assert(again.created == 0 && again.updated == rep.created);

    // one invalid row -> nothing is written
    CatalogData bad;
    Theme ok;
    ok.id = "t-new";
    ok.name = "Neues Thema";
    Expert broken;
    broken.firstName = "Ohne";
    broken.lastName = "Thema"; // themeIds missing
    bad[1] = [ok];
    bad[5] = [broken];
    auto r = dst.app.transfer.importData(admin, bad, false);
    assert(!r.applied && r.failed == 1 && r.results.canFind!(x => x.action == "error" && x.field == "ThemeIDs"));
    Theme t;
    assertThrown!NotFoundException(dst.app.catalog.themes.get(viewer, "t-new"));

    // rows may reference other rows of the same import
    Expert withNew;
    withNew.id = "x1";
    withNew.firstName = "Neu";
    withNew.lastName = "Person";
    withNew.themeIds = ["t-new"];
    bad[5] = [withNew];
    assert(dst.app.transfer.importData(admin, bad, false).applied);
    assert(dst.app.catalog.experts.get(viewer, "x1").themeIds == ["t-new"]);
}

unittest
{
    auto f = Fixture.make(true);
    scope (exit) f.dispose();
    auto d = f.app.analytics.dashboard(Principal("v", "viewer", Role.viewer));
    assert(d.counts.canFind!(c => c.key == "Arbeitspakete" && c.count == 6));
    assert(d.projects.length == 2);
    auto mig = d.projects[0].name == "Cloud-Migration Fachverfahren" ? d.projects[0] : d.projects[1];
    assert(mig.massnahmen == 2 && mig.arbeitspakete == 4 && mig.effortDays == 85 && mig.doneEffortDays == 15);
    assert(mig.percent == 17);
    assert(d.kpis.effortDays == 102 && d.workload.length == 3);
    assert(d.findings.canFind!(x => x.rule == "bausteinUnused")); // "Zentraler Identity Provider"
    assert(d.ideaStatus.length == 5 && d.projectStatus.canFind!(s => s.key == "active" && s.count == 1));
}
