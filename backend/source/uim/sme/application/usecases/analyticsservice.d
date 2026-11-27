/// Dashboard figures and analyses, computed on demand from the current master data:
/// status distributions, project progress (effort rolled up project -> measures -> work packages),
/// workload per responsible expert, overdue items, product usage, theme coverage and data
/// quality findings (unused or incomplete entries).
module uim.sme.application.usecases.analyticsservice;

import std.algorithm.searching : canFind;
import std.algorithm.sorting : sort;
import std.conv : to;
import std.datetime.date : Date;
import std.traits : EnumMembers;
import uim.sme.application.dtos;
import uim.sme.application.services.accesspolicy;
import uim.sme.domain;
import uim.sme.ports;

final class AnalyticsService : AnalyticsUseCases
{
    private Catalog c;
    private TimeSource clock;

    this(Catalog catalog, TimeSource clock)
    {
        this.c = catalog;
        this.clock = clock;
    }

    Dashboard dashboard(Principal who)
    {
        AccessPolicy.requireRead(who);
        auto today = (cast(Date) clock.now()).toISOExtString();
        Dashboard d;
        d.today = today;

        auto referate = c.referate.list(who);
        auto themes = c.themes.list(who);
        auto platforms = c.platforms.list(who);
        auto groups = c.productGroups.list(who);
        auto products = c.products.list(who);
        auto experts = c.experts.list(who);
        auto usecases = c.usecases.list(who);
        auto pakete = c.arbeitspakete.list(who);
        auto massnahmen = c.massnahmen.list(who);
        auto projects = c.projects.list(who);
        auto ideen = c.ideen.list(who);
        auto bausteine = c.loesungsbausteine.list(who);
        auto loesungen = c.loesungen.list(who);

        d.counts = [
            KeyCount("Experts", experts.length), KeyCount("Themes", themes.length), KeyCount("Referate", referate.length),
            KeyCount("Products", products.length), KeyCount("ProductGroups", groups.length),
            KeyCount("Platforms", platforms.length), KeyCount("Usecases", usecases.length),
            KeyCount("Projects", projects.length), KeyCount("Massnahmen", massnahmen.length),
            KeyCount("Arbeitspakete", pakete.length), KeyCount("Ideen", ideen.length),
            KeyCount("Loesungen", loesungen.length), KeyCount("Loesungsbausteine", bausteine.length)];

        d.projectStatus = distribution(projects);
        d.massnahmeStatus = distribution(massnahmen);
        d.arbeitspaketStatus = distribution(pakete);
        d.ideaStatus = distribution(ideen);
        d.solutionStatus = distribution(loesungen);

        // lookups
        string[string] expertName;
        foreach (e; experts) expertName[e.id] = labelOf(e);
        Arbeitspaket[string] paketById;
        foreach (p; pakete) paketById[p.id] = p;
        Massnahme[string] massById;
        foreach (m; massnahmen) massById[m.id] = m;
        string who_(string id) { return id in expertName ? expertName[id] : ""; }
        bool overdue(string due, bool closed) { return due.length && !closed && due < today; }

        // overdue items
        void addOverdue(string set, string id, string label, string due, string resp)
        {
            auto days = (Date.fromISOExtString(today) - Date.fromISOExtString(due)).total!"days";
            d.overdue ~= OverdueItem(set, id, label, due, days, who_(resp));
        }
        foreach (m; massnahmen) if (overdue(m.dueDate, m.status.isClosed)) addOverdue("Massnahmen", m.id, m.title, m.dueDate, m.responsibleId);
        foreach (p; pakete) if (overdue(p.dueDate, p.status.isClosed)) addOverdue("Arbeitspakete", p.id, p.title, p.dueDate, p.responsibleId);
        foreach (p; projects) if (overdue(p.endDate, p.status.isClosed)) addOverdue("Projects", p.id, p.name, p.endDate, p.responsibleId);
        d.overdue.sort!((a, b) => a.daysOverdue > b.daysOverdue);

        // project progress: effort rolled up over measures and work packages
        foreach (p; projects)
        {
            ProjectProgress g;
            g.id = p.id;
            g.name = p.name;
            g.status = cast(string) p.status;
            g.responsible = who_(p.responsibleId);
            long donePk;
            foreach (mid; p.massnahmeIds)
            {
                auto m = mid in massById;
                if (!m) continue;
                g.massnahmen++;
                if (overdue(m.dueDate, m.status.isClosed)) g.overdue++;
                foreach (aid; m.arbeitspaketIds)
                {
                    auto a = aid in paketById;
                    if (!a) continue;
                    g.arbeitspakete++;
                    g.effortDays += a.effortDays;
                    if (a.status == WorkStatus.done) { donePk++; g.doneEffortDays += a.effortDays; }
                    if (overdue(a.dueDate, a.status.isClosed)) g.overdue++;
                }
            }
            g.doneArbeitspakete = donePk;
            g.percent = g.effortDays > 0 ? g.doneEffortDays * 100 / g.effortDays
                : (g.arbeitspakete > 0 ? donePk * 100 / g.arbeitspakete : 0);
            d.projects ~= g;
        }
        d.projects.sort!((a, b) => a.name < b.name);

        // workload per responsible expert
        foreach (e; experts)
        {
            Workload w;
            w.expertId = e.id;
            w.name = labelOf(e);
            foreach (p; projects) if (p.responsibleId == e.id && !p.status.isClosed) w.projects++;
            foreach (m; massnahmen) if (m.responsibleId == e.id && !m.status.isClosed) w.massnahmen++;
            foreach (a; pakete)
                if (a.responsibleId == e.id)
                {
                    w.arbeitspakete++;
                    w.effortDays += a.effortDays;
                    if (!a.status.isClosed) { w.openArbeitspakete++; w.openEffortDays += a.effortDays; }
                }
            d.workload ~= w;
        }
        d.workload.sort!((a, b) => a.openEffortDays != b.openEffortDays ? a.openEffortDays > b.openEffortDays : a.name < b.name);

        // product usage
        string[string] groupName;
        foreach (g; groups) groupName[g.id] = g.name;
        foreach (p; products)
        {
            ProductUsage u;
            u.id = p.id;
            u.name = p.name;
            u.productGroup = groupName.get(p.productGroupId, "");
            u.platforms = p.platformIds.length;
            string[] ucIds;
            foreach (x; usecases) if (x.productIds.canFind(p.id)) { u.usecases++; ucIds ~= x.id; }
            foreach (m; massnahmen)
                foreach (uid; m.usecaseIds) if (ucIds.canFind(uid)) { u.massnahmen++; break; }
            string[] bIds;
            foreach (b; bausteine) if (b.productIds.canFind(p.id)) { u.loesungsbausteine++; bIds ~= b.id; }
            foreach (l; loesungen)
                foreach (bid; l.bausteinIds) if (bIds.canFind(bid)) { u.loesungen++; break; }
            d.productUsage ~= u;
        }
        d.productUsage.sort!((a, b) => a.usecases + a.loesungsbausteine > b.usecases + b.loesungsbausteine);

        // theme coverage
        foreach (t; themes)
        {
            long n;
            foreach (e; experts) if (e.themeIds.canFind(t.id)) n++;
            d.themeCoverage ~= KeyCount(t.name, n);
        }
        d.themeCoverage.sort!((a, b) => a.count > b.count);

        // data quality findings
        void finding(string sev, string set, string id, string label, string rule)
        {
            d.findings ~= Finding(sev, set, id, label, rule);
        }
        foreach (t; themes) if (!experts.canFind!(e => e.themeIds.canFind(t.id))) finding("warning", "Themes", t.id, t.name, "themeWithoutExpert");
        foreach (p; products)
            if (!usecases.canFind!(u => u.productIds.canFind(p.id)) && !bausteine.canFind!(b => b.productIds.canFind(p.id)))
                finding("info", "Products", p.id, p.name, "productUnused");
        foreach (u; usecases)
            if (!massnahmen.canFind!(m => m.usecaseIds.canFind(u.id)) && !loesungen.canFind!(l => l.usecaseIds.canFind(u.id)))
                finding("info", "Usecases", u.id, u.title, "usecaseUnused");
        foreach (m; massnahmen) if (!projects.canFind!(p => p.massnahmeIds.canFind(m.id))) finding("warning", "Massnahmen", m.id, m.title, "massnahmeWithoutProject");
        foreach (a; pakete) if (!massnahmen.canFind!(m => m.arbeitspaketIds.canFind(a.id))) finding("warning", "Arbeitspakete", a.id, a.title, "arbeitspaketWithoutMassnahme");
        foreach (a; pakete) if (a.effortDays == 0 && !a.status.isClosed) finding("info", "Arbeitspakete", a.id, a.title, "arbeitspaketWithoutEffort");
        foreach (b; bausteine) if (!loesungen.canFind!(l => l.bausteinIds.canFind(b.id))) finding("info", "Loesungsbausteine", b.id, b.name, "bausteinUnused");
        foreach (i; ideen)
            if (i.status == IdeaStatus.accepted && !loesungen.canFind!(l => l.ideeIds.canFind(i.id)))
                finding("info", "Ideen", i.id, i.title, "ideaWithoutSolution");
        foreach (p; platforms) if (!products.canFind!(x => x.platformIds.canFind(p.id))) finding("info", "Platforms", p.id, p.name, "platformUnused");
        foreach (g; groups) if (!products.canFind!(x => x.productGroupId == g.id)) finding("info", "ProductGroups", g.id, g.name, "groupEmpty");

        // KPIs
        foreach (p; projects) if (!p.status.isClosed) d.kpis.projectsOpen++;
        foreach (m; massnahmen) if (!m.status.isClosed) d.kpis.massnahmenOpen++;
        foreach (a; pakete)
        {
            d.kpis.effortDays += a.effortDays;
            if (!a.status.isClosed) { d.kpis.arbeitspaketeOpen++; d.kpis.openEffortDays += a.effortDays; }
        }
        foreach (i; ideen) if (i.status == IdeaStatus.submitted || i.status == IdeaStatus.evaluating) d.kpis.ideasOpen++;
        foreach (l; loesungen) if (l.status == SolutionStatus.inUse) d.kpis.solutionsInUse++;
        d.kpis.overdue = d.overdue.length;
        d.kpis.findings = d.findings.length;
        return d;
    }
}

/// Count per status value, in the declaration order of the enum (zeros included).
KeyCount[] distribution(T)(T[] items)
{
    alias E = typeof(T.init.status);
    KeyCount[] r;
    foreach (s; EnumMembers!E)
    {
        long n;
        foreach (x; items) if (x.status == s) n++;
        r ~= KeyCount(cast(string) s, n);
    }
    return r;
}
