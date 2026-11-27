/// Fills an empty database with a small, consistent sample (through the use cases, so every
/// business rule applies).
module uim.sme.application.services.demodata;

import uim.sme.domain;
import uim.sme.ports.usecases;

/// Returns false if there was already data.
bool seedDemoData(Catalog c)
{
    auto sys = Principal("system", "system", Role.admin, "System");
    if (c.themes.list(sys).length || c.products.list(sys).length) return false;

    Referat mk(string code, string name, string head)
    {
        Referat r; r.code = code; r.name = name; r.head = head;
        return c.referate.create(sys, r);
    }
    auto it1 = mk("IT 1", "Grundsatzfragen der IT", "Dr. Petra Schulz");
    auto it3 = mk("IT 3", "Plattformen und Betrieb", "Jan Becker");

    Theme th(string name, string d)
    {
        Theme t; t.name = name; t.description = d;
        return c.themes.create(sys, t);
    }
    auto cloud = th("Cloud", "Cloud-native Architekturen und Betrieb");
    auto sec = th("IT-Sicherheit", "Informationssicherheit, Identitäten, Kryptografie");
    auto data = th("Daten & KI", "Datenplattformen, Analytik, künstliche Intelligenz");

    Platform pf(string name, string vendor)
    {
        Platform p; p.name = name; p.vendor = vendor;
        return c.platforms.create(sys, p);
    }
    auto linux = pf("Linux", "diverse");
    auto win = pf("Windows Server", "Microsoft");
    auto btp = pf("SAP BTP Cloud Foundry", "SAP");
    auto k8s = pf("Kubernetes", "CNCF");

    ProductGroup pg(string name, string d)
    {
        ProductGroup g; g.name = name; g.description = d;
        return c.productGroups.create(sys, g);
    }
    auto db = pg("Datenbanken", "Relationale und dokumentorientierte Datenbanken");
    auto iam = pg("Identity & Access", "Authentifizierung und Autorisierung");
    auto dev = pg("Entwicklung", "Laufzeiten und Frameworks");

    Product pr(string name, string vendor, string ver, string group, string[] platforms)
    {
        Product p; p.name = name; p.vendor = vendor; p.version_ = ver; p.productGroupId = group; p.platformIds = platforms;
        return c.products.create(sys, p);
    }
    auto pg16 = pr("PostgreSQL", "PostgreSQL Global Development Group", "16", db.id, [linux.id, win.id, k8s.id]);
    auto hana = pr("SAP HANA Cloud", "SAP", "2026.1", db.id, [btp.id]);
    auto kc = pr("Keycloak", "Red Hat", "26", iam.id, [linux.id, k8s.id]);
    auto xs = pr("SAP XSUAA", "SAP", "", iam.id, [btp.id]);
    auto vibe = pr("vibe.d", "vibe.d community", "0.10.5", dev.id, [linux.id, win.id, btp.id]);

    Expert ex(string first, string last, string mail, string referat, string[] themes)
    {
        Expert e; e.firstName = first; e.lastName = last; e.email = mail; e.referatId = referat; e.themeIds = themes;
        return c.experts.create(sys, e);
    }
    auto anna = ex("Anna", "Meier", "anna.meier@example.org", it3.id, [cloud.id, sec.id]);
    auto lukas = ex("Lukas", "Wagner", "lukas.wagner@example.org", it1.id, [data.id]);
    auto sofia = ex("Sofia", "Klein", "sofia.klein@example.org", it3.id, [cloud.id]);

    Usecase uc(string title, string d, string[] products)
    {
        Usecase u; u.title = title; u.description = d; u.productIds = products;
        return c.usecases.create(sys, u);
    }
    auto ucStore = uc("Fachdaten in der Cloud speichern", "Persistenz eines Fachverfahrens auf BTP", [hana.id, vibe.id]);
    auto ucSso = uc("Anmeldung mit Unternehmenskonto", "SSO für Web-Anwendungen", [kc.id, xs.id]);
    auto ucReport = uc("Auswertungen auf Bestandsdaten", "Analytische Abfragen", [pg16.id]);

    Arbeitspaket ap(string title, WorkStatus st, string start, string due, int effort, string resp)
    {
        Arbeitspaket a; a.title = title; a.status = st; a.startDate = start; a.dueDate = due; a.effortDays = effort; a.responsibleId = resp;
        return c.arbeitspakete.create(sys, a);
    }
    auto ap1 = ap("Zielarchitektur dokumentieren", WorkStatus.done, "2026-01-15", "2026-03-31", 15, anna.id);
    auto ap2 = ap("Datenmigration HANA", WorkStatus.inProgress, "2026-04-01", "2026-11-15", 40, sofia.id);
    auto ap3 = ap("Lasttest durchführen", WorkStatus.open, "2026-11-01", "2026-12-15", 10, sofia.id);
    auto ap4 = ap("Berichte migrieren", WorkStatus.open, "2027-01-01", "2027-03-31", 20, lukas.id);
    auto ap5 = ap("IdP-Anbindung konzipieren", WorkStatus.open, "2027-01-01", "2027-02-28", 12, anna.id);
    auto ap6 = ap("Datenschutz-Folgenabschätzung", WorkStatus.open, "2027-01-15", "2027-02-01", 5, lukas.id);

    Massnahme ms(string title, WorkStatus st, Priority prio, string due, string resp, string[] pakete, string[] ucs)
    {
        Massnahme m; m.title = title; m.status = st; m.priority = prio; m.dueDate = due; m.responsibleId = resp;
        m.arbeitspaketIds = pakete; m.usecaseIds = ucs;
        return c.massnahmen.create(sys, m);
    }
    auto m1 = ms("Plattform bereitstellen", WorkStatus.inProgress, Priority.high, "2026-12-15", sofia.id, [ap1.id, ap2.id, ap3.id], [ucStore.id]);
    auto m2 = ms("Berichtswesen umstellen", WorkStatus.open, Priority.medium, "2027-03-31", lukas.id, [ap4.id], [ucReport.id]);
    auto m3 = ms("Single Sign-on einführen", WorkStatus.open, Priority.high, "2027-06-30", anna.id, [ap5.id, ap6.id], [ucSso.id]);

    Project pj(string name, ProjectStatus st, string start, string end, string referat, string resp, string[] ms_)
    {
        Project p; p.name = name; p.status = st; p.startDate = start; p.endDate = end; p.referatId = referat;
        p.responsibleId = resp; p.massnahmeIds = ms_;
        return c.projects.create(sys, p);
    }
    pj("Cloud-Migration Fachverfahren", ProjectStatus.active, "2026-01-15", "2027-06-30", it3.id, anna.id, [m1.id, m2.id]);
    pj("Einheitliches Single Sign-on", ProjectStatus.planned, "2027-01-01", "", it1.id, anna.id, [m3.id]);

    Idee idea(string title, string benefit, IdeaStatus st, string submitter, string[] themes_)
    {
        Idee i; i.title = title; i.benefit = benefit; i.status = st; i.submitterId = submitter; i.themeIds = themes_;
        return c.ideen.create(sys, i);
    }
    auto i1 = idea("Self-Service-Datenbanken", "Schnellere Bereitstellung für Fachverfahren", IdeaStatus.accepted, sofia.id, [cloud.id, data.id]);
    idea("KI-gestützte Suche im Katalog", "Experten schneller finden", IdeaStatus.evaluating, lukas.id, [data.id]);
    idea("Passwortlose Anmeldung", "Weniger Kennwort-Rücksetzungen", IdeaStatus.submitted, anna.id, [sec.id]);

    Loesungsbaustein lb(string name, BausteinKind kind, string[] products_)
    {
        Loesungsbaustein b; b.name = name; b.kind = kind; b.productIds = products_;
        return c.loesungsbausteine.create(sys, b);
    }
    auto b1 = lb("Managed PostgreSQL", BausteinKind.service, [pg16.id]);
    auto b2 = lb("Provisionierungs-API", BausteinKind.integration, [vibe.id]);
    lb("Zentraler Identity Provider", BausteinKind.service, [kc.id]);

    Loesung l; l.name = "Datenbank-Self-Service"; l.status = SolutionStatus.approved; l.responsibleId = sofia.id;
    l.bausteinIds = [b1.id, b2.id]; l.ideeIds = [i1.id]; l.usecaseIds = [ucStore.id];
    c.loesungen.create(sys, l);
    return true;
}
