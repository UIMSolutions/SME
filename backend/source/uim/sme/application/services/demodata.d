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
    ex("Anna", "Meier", "anna.meier@example.org", it3.id, [cloud.id, sec.id]);
    ex("Lukas", "Wagner", "lukas.wagner@example.org", it1.id, [data.id]);
    ex("Sofia", "Klein", "sofia.klein@example.org", it3.id, [cloud.id]);

    Project pj(string name, ProjectStatus st, string start, string end, string referat)
    {
        Project p; p.name = name; p.status = st; p.startDate = start; p.endDate = end; p.referatId = referat;
        return c.projects.create(sys, p);
    }
    auto mig = pj("Cloud-Migration Fachverfahren", ProjectStatus.active, "2026-01-15", "2027-06-30", it3.id);
    auto sso = pj("Einheitliches Single Sign-on", ProjectStatus.planned, "2027-01-01", "", it1.id);

    Massnahme ms(string title, MassnahmeStatus st, Priority prio, string due, string project)
    {
        Massnahme m; m.title = title; m.status = st; m.priority = prio; m.dueDate = due; m.projectId = project;
        return c.massnahmen.create(sys, m);
    }
    ms("Lastest der Zielplattform", MassnahmeStatus.inProgress, Priority.high, "2026-12-15", mig.id);
    ms("Datenschutz-Folgenabschätzung", MassnahmeStatus.open, Priority.medium, "2027-02-01", sso.id);

    Usecase uc(string title, string d, string[] products)
    {
        Usecase u; u.title = title; u.description = d; u.productIds = products;
        return c.usecases.create(sys, u);
    }
    uc("Fachdaten in der Cloud speichern", "Persistenz eines Fachverfahrens auf BTP", [hana.id, vibe.id]);
    uc("Anmeldung mit Unternehmenskonto", "SSO für Web-Anwendungen", [kc.id, xs.id]);
    uc("Auswertungen auf Bestandsdaten", "Analytische Abfragen", [pg16.id]);
    return true;
}
