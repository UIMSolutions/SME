# SME – Architekturbeschreibung nach NAF v4

NATO Architecture Framework v4, angewandt auf das SME-System (Version 1.2). Die Sichten folgen dem NAF-v4-Raster
(Zeilen: Concepts **C**, Service Specifications **S**, Logical **L**, Physical Resource **P**, Architecture Meta-Data **A**).
Nicht genutzte Zellen sind am Ende aufgeführt. Detaillierte UML-Modelle: [uml.md](uml.md), Betrieb: [README.md](README.md).

---

## A – Architecture Meta-Data

### A1 Meta-Data Definitions
| Feld | Wert |
|---|---|
| Name | SME – Experten-, Produkt- und Projektkatalog |
| Version | 1.2.0 (Release 2026-11) |
| Gegenstand | Pflege von Experten, Themen, Referaten, Produkten, Produktgruppen, Plattformen, Usecases, Projekten, Maßnahmen, Arbeitspaketen, Ideen, Lösungen und Lösungsbausteinen; Dashboard, Analysen, Datenexport/-import; Anmeldung per JWT bzw. SAP XSUAA |
| Zweck der Beschreibung | Grundlage für Betrieb, Sicherheitsbewertung und Weiterentwicklung (weitere Entitäten, Datenbank-Adapter) |
| Architekturstil | Hexagonal / Clean Architecture, Composition Root, Ports & Adapter, annotationsgetriebene Generik |
| Notation | NAF v4 (Sichten), UML/Mermaid (Modelle), Markdown |

### A2 Architecture Products
| Produkt | Datei |
|---|---|
| Überblick, Betrieb, Konfiguration | `README.md` |
| UML-Modelle (Komponenten, ER, Klassen, Sequenzen, Zustände) | `uml.md` |
| NAF-v4-Sichten | `nafv4.md` (dieses Dokument) |
| Approuter / XSUAA | `approuter/readme.md`, `approuter/xs-security.json`, `approuter/xs-app.json` |
| Deployment | `mta.yaml` |
| Schnittstelle | OData-v4-`$metadata` (`/odata/v4/sme/$metadata`, Kopie in `frontend/localService/metadata.xml`) |

### A3 Architecture Correspondence
| Element hier | Entspricht |
|---|---|
| Fähigkeiten C1 | Use Cases `EntityUseCases!T`, `AuthUseCases` (L4/S4) |
| Dienste S1 | OData-Entity-Sets und Auth-Endpunkte (`presentation/`) |
| Logische Knoten L2 | Komponenten in `uml.md` §1/§2 |
| Ressourcen P2 | MTA-Module `sme-backend`, `sme-frontend`, `sme-approuter`, Ressource `sme-uaa` |

### A4 Methodology Used
Domänengetriebene Schichtung (Domain → Anwendungsfälle → Ports → Adapter), Abhängigkeiten nur nach innen.
Fachregeln werden deklarativ als D-Annotationen (`@Required`, `@MaxLength`, `@Ref`, `@ReadOnly`, `@Internal`) an den
Entitäten notiert und zur Compile-Zeit von Validierung, Integritätsprüfung, Mappern und `$metadata` ausgewertet.
Qualitätssicherung: D-`unittest`-Blöcke je Modul, Integrationstests (`backend/tests`), QUnit/OPA5 (`frontend/test`).

### A5 Architecture Status
| Bereich | Status |
|---|---|
| Stammdatenpflege der neun Entitäten inkl. Kardinalitäten und referenzieller Integrität | umgesetzt, getestet |
| Authentifizierung JWT (Login, Refresh, Logout, Sperrliste, Kennwortänderung, Benutzerverwaltung) | umgesetzt, getestet |
| XSUAA/Approuter (RS256, Rollensammlungen) | umgesetzt; Token-Prüfung aus dem ECM-Projekt übernommen, Ende-zu-Ende auf BTP noch nicht gemessen |
| Frontend (Login, Startseite, generische Listen/Dialoge, i18n en/de) | umgesetzt, im Headless-Browser geprüft |
| Dauerhafte Speicherung auf der Festplatte (Datei je Entität, fsync, Verdichtung) | umgesetzt, Neustart-Test bestanden |
| Umgekehrte Beziehungen (z. B. Produktgruppe → Produkte) in API und UI | umgesetzt, getestet |
| Globale Suche, Hilfe (allgemein, je Bereich, Kurzhilfe) | umgesetzt, getestet |
| Projekthierarchie Projekt → Maßnahme → Arbeitspaket mit Verantwortlichen, Maßnahme → Usecases | umgesetzt, getestet |
| Ideen, Lösungen, Lösungsbausteine | umgesetzt, getestet |
| Dashboard, Analysen (inkl. Datenqualität), CSV-Download | umgesetzt, im Browser geprüft |
| Datenexport (JSON/CSV) und zweiphasiger Import | umgesetzt, Round-Trip-Tests bestanden |
| Mehrere Backend-Instanzen | offen (Journal-Persistenz und Sperrliste je Prozess) |

### A6 Architecture Versions
| Version | Änderungen |
|---|---|
| 1.0 | Erstausgabe: Paketstruktur `uim.sme.*`, generischer `EntityService!T`, JWT HS256 mit Rotation, XSUAA, OData v4 mit Abfrageoptionen, OpenUI5-Frontend, MTA |
| 1.2 | Arbeitspakete; Verantwortliche (Projekt, Maßnahme, Arbeitspaket); Projekt 1..n Maßnahmen und Maßnahme 1..n Arbeitspakete exklusiv (`@Exclusive`), Maßnahme 1..n Usecases; Ideen, Lösungen, Lösungsbausteine; `AnalyticsService` + Dashboard/Analysen; `DataTransferService` (Export JSON/CSV, Import mit Prüflauf, alles oder nichts); Ganzzahlfelder (`Edm.Int32`) |
| 1.1 | Festplattenspeicher mit fsync und atomarer Verdichtung (`SME_SYNC_WRITES`); umgekehrte Navigation `<Set>('id')/<Related>` mit `NavigationProperty` im `$metadata`, Produktgruppe zeigt ihre Produkte; globale Suche (`SearchService`, OData-Funktion `Search`); Hilfeseite und Kurzhilfe |

### A7 Architecture Meta-Data Glossary
| Begriff | Bedeutung |
|---|---|
| Referat | Organisationseinheit (Fachreferat), verantwortet Projekte, beschäftigt Experten |
| Maßnahme | konkrete, terminierte Aktivität, optional einem Projekt zugeordnet |
| Usecase | fachliches Einsatzszenario, das ein oder mehrere Produkte benötigt |
| Plattform | technische Laufzeitumgebung (Betriebssystem, Cloud, Container) |
| JWT | JSON Web Token (RFC 7519) – signiertes, zeitlich begrenztes Zugriffstoken |
| XSUAA | SAP Authorization and Trust Management Service auf BTP |

### A8 Standards
| Bereich | Standard |
|---|---|
| Token | RFC 7519 (JWT), RFC 7515 (JWS, HS256/RS256), RFC 6750 (Bearer), RFC 4648 (base64url) |
| Kennwörter | PBKDF2-HMAC-SHA256 (RFC 8018), 210 000 Iterationen, 16-Byte-Salt |
| Schnittstelle | OASIS OData v4.0 (JSON-Format, `$metadata` CSDL XML) |
| Identität (BTP) | OAuth 2.0 / OpenID Connect über SAP XSUAA |
| Datumswerte | ISO 8601 (`Edm.Date`, `Edm.DateTimeOffset`, UTC) |
| UI | SAP Fiori 3 Design Guidelines, OpenUI5 1.136 |
| Betrieb | MTA 3.2, Cloud Foundry (binary buildpack, approuter.nodejs) |

---

## C – Concepts

### C1 Capability Taxonomy
```
SME-Katalog
├── C1.1 Kompetenzen verwalten
│   ├── Experten pflegen (≥ 1 Thema je Experte, optional Referat)
│   ├── Themen pflegen
│   └── Referate pflegen
├── C1.2 Produktportfolio verwalten
│   ├── Produkte pflegen (genau 1 Produktgruppe, ≥ 1 Plattform)
│   ├── Produktgruppen pflegen
│   ├── Plattformen pflegen
│   └── Usecases pflegen (≥ 1 Produkt)
├── C1.3 Vorhaben steuern
│   ├── Projekte pflegen (Status, Zeitraum, Verantwortlicher, Referat, ≥ 1 Maßnahme)
│   ├── Maßnahmen pflegen (Status, Priorität, Fälligkeit, Verantwortlicher, ≥ 1 Arbeitspaket, ≥ 1 Usecase)
│   └── Arbeitspakete pflegen (Status, Zeitraum, Aufwand in PT, Verantwortlicher)
├── C1.9 Innovation steuern
│   ├── Ideen erfassen und bewerten (Nutzen, Status, Einreicher, Themen)
│   ├── Lösungen beschreiben (≥ 1 Lösungsbaustein, Herkunftsideen, abgedeckte Usecases)
│   └── Lösungsbausteine pflegen (Art, Version, genutzte Produkte)
├── C1.10 Auswerten
│   ├── Dashboard: Kennzahlen, Statusverteilungen, Projektfortschritt, Auslastung, Überfälliges
│   └── Analysen: Tabellen je Thema, Datenqualitätsbefunde, CSV-Download
├── C1.11 Daten austauschen
│   ├── Export: alles (JSON) oder je Bereich (CSV/JSON)
│   └── Import: JSON/CSV, Prüflauf, alles oder nichts, Upsert über ID
├── C1.4 Datenqualität sichern
│   ├── Pflichtfelder, Längen, Datumsformate, E-Mail
│   ├── Kardinalitäten 1..n
│   ├── Eindeutigkeit fachlicher Schlüssel
│   └── Referenzielle Integrität (keine verwaisten Verweise, kein Löschen benutzter Einträge)
├── C1.5 Zusammenhänge erschließen
│   ├── Produktgruppe → ihre Produkte; Plattform → Produkte; Produkt → Usecases
│   ├── Thema → Experten; Referat → Experten, Projekte; Maßnahme → Projekt; Arbeitspaket → Maßnahme; Experte → Verantwortungen
│   └── Sprung zwischen verknüpften Einträgen
├── C1.6 Finden und Verstehen
│   ├── Globale Suche über alle Bereiche (alle Wörter, Wortteile, Ranking, Textausschnitt)
│   ├── Tabellenfilter je Liste
│   └── Hilfe: allgemeine Themen, je Bereich aus der Entitätsbeschreibung, Kurzhilfe, durchsuchbar
├── C1.7 Daten dauerhaft speichern
│   └── Festplatte, eine Datei je Entität, jede bestätigte Änderung per fsync gesichert
└── C1.8 Zugang absichern
    ├── Anmeldung (Kennwort → JWT; SSO über XSUAA)
    ├── Sitzung verlängern / beenden
    ├── Rollen viewer / editor / admin
    └── Benutzerverwaltung
```

### C2 Enterprise Vision
Ein zentraler, verlässlicher Katalog beantwortet Fragen wie „Wer kennt sich mit Thema X aus?“, „Welche Produkte
laufen auf Plattform Y?“, „Welche Usecases hängen von Produkt Z ab?“ und „Welche Maßnahmen sind in Projekt P offen?“ –
mit einer Oberfläche im SAP-Fiori-Standard und einem Betrieb wahlweise eigenständig oder auf SAP BTP.

### C3 Capability Dependencies
| Fähigkeit | hängt ab von |
|---|---|
| C1.1 Experten | Themen (Pflicht), Referate (optional) |
| C1.2 Produkte | Produktgruppen, Plattformen |
| C1.2 Usecases | Produkte |
| C1.3 Projekte (Referat) | Referate (optional) |
| C1.3 Projekte | Maßnahmen (≥ 1), Experten (Verantwortlicher) |
| C1.3 Maßnahmen | Arbeitspakete (≥ 1), Usecases (≥ 1), Experten |
| C1.3 Arbeitspakete | Experten (Verantwortlicher) |
| C1.9 Lösungen | Lösungsbausteine (≥ 1), Ideen, Usecases (optional) |
| C1.10 Auswerten | alle Bereiche (lesend) |
| C1.11 Import | alle Regeln aus C1.4, Rolle editor |
| C1.5 Zusammenhänge | `@Ref`-Annotationen (umgekehrt ausgewertet) |
| C1.6 Suche | Lesezugriff auf alle Bereiche (Rolle viewer) |
| alle | C1.4 Datenqualität, C1.7 Speicherung, C1.8 Zugang |

### C4 Standard Processes
1. **Anmelden:** Benutzername/Kennwort → JWT (8 h) → automatische Erneuerung bei Aktivität → Abmelden sperrt das Token.
2. **Stammdatum anlegen/ändern:** Dialog → Pflichtfeldprüfung im Client → Backend: Rechte → Normalisierung → Validierung →
   Eindeutigkeit → Referenzen → Speichern → Liste aktualisiert.
3. **Löschen:** Bestätigung → Backend prüft Verwendungen → 204 oder 409 mit Liste der verwendenden Einträge.
4. **Aufbau eines Bestands:** Referate, Themen, Plattformen, Produktgruppen → Produkte, Experten → Usecases →
   Arbeitspakete → Maßnahmen → Projekte; Ideen → Lösungsbausteine → Lösungen (Reihenfolge `CatalogEntities`).
5. **Suchen:** Lupe/Startseite → Suchbegriff → nach Bereich gruppierte Treffer → Eintrag öffnet sich in seiner Liste.
6. **Zusammenhänge prüfen:** Eintrag öffnen (z. B. Produktgruppe) → Abschnitt „Produkte (n)“ → Klick springt zum Produkt.
7. **Hilfe:** `?` in der Kopfzeile öffnet das Thema der aktuellen Seite; `?` über der Tabelle zeigt die Kurzhilfe.
8. **Sichern:** Datenverzeichnis kopieren (konsistent im Betrieb) oder Gesamtexport (JSON) auf der Seite Datenaustausch.
9. **Vorhaben planen:** Arbeitspakete mit Aufwand und Verantwortlichem → Maßnahme (Pakete, Usecases, Verantwortlicher) →
   Projekt (Maßnahmen, Verantwortlicher); Fortschritt im Dashboard.
10. **Importieren:** Datei wählen → *Prüfen* (Protokoll je Zeile) → *Importieren* (nur wenn fehlerfrei).
11. **Auswerten:** Dashboard → Kachel/Balken → Analyse-Tabelle → CSV oder Eintrag öffnen.

### C5 Effects
| Wirkung | Messgröße |
|---|---|
| Keine verwaisten Verweise | 0 Referenzen auf nicht existierende IDs (durch Konstruktion) |
| Vollständige Pflichtbeziehungen | jeder Experte ≥ 1 Thema, jedes Produkt 1 Gruppe und ≥ 1 Plattform, jeder Usecase ≥ 1 Produkt |
| Nachvollziehbarkeit | jede Änderung mit `ModifiedAt`/`ModifiedBy` |

### C7 Performers
| Rolle | Rechte |
|---|---|
| Leser (`viewer`, `SME_Viewer`) | alle Stammdaten lesen und suchen |
| Bearbeiter (`editor`, `SME_Editor`) | zusätzlich anlegen, ändern, löschen |
| Administrator (`admin`, `SME_Admin`) | zusätzlich lokale Benutzer verwalten |
| Betrieb | Deployment, Secrets (`SME_JWT_SECRET`, `SME_ADMIN_PASSWORD`), Rollensammlungen im BTP-Cockpit |

---

## S – Service Specifications

### S1 Service Taxonomy
```
SME-Dienste
├── S1.1 Authentifizierungsdienst  /odata/auth/{login, refresh, logout, me, password, config}
├── S1.2 Katalogdienst (OData v4)  /odata/v4/sme/
│   ├── Experts · Themes · Referate
│   ├── Products · ProductGroups · Platforms · Usecases
│   ├── Projects · Massnahmen
│   └── Users (nur admin)
│   └── Navigation <Set>('<id>')/<Related>, z. B. ProductGroups('<id>')/Products
├── S1.3 Metadatendienst           /odata/v4/sme/$metadata (öffentlich)
├── S1.5 Suchdienst                /odata/v4/sme/Search(Query='…') (Funktion, $top)
├── S1.6 Analysedienst             /odata/analytics/dashboard
├── S1.7 Datenaustauschdienst      /odata/data/export[/<Set>], /odata/data/import[/<Set>]
└── S1.4 Betriebsdienst            /healthz
```

### S2 Service Definitions
| Dienst | Operationen | Ein-/Ausgabe | Fehler |
|---|---|---|---|
| S1.1 | `POST login`, `POST refresh`, `POST logout`, `GET me`, `POST password`, `GET config` | JSON; Token-Antwort `access_token`, `token_type`, `expires_in`, `user`, `authMethod` | 400, 401 (+400 ms Verzögerung), 403 |
| S1.2 | je Entity Set: Liste (`$filter`, `$search`, `$orderby`, `$top`, `$skip`, `$count`, `$select`), `/$count`, Einzel, `POST`, `PATCH`, `PUT`, `DELETE` | OData-JSON, Eigenschaften in PascalCase, Beziehungen als `…ID`/`…IDs` | 400 (mit `target`), 401, 403, 404, 405, 409 |
| S1.2 Navigation | `GET <Set>('<id>')/<Related>` mit Abfrageoptionen | Collection der verweisenden Entitäten | 401, 404 (Eintrag/Navigation unbekannt) |
| S1.3 | `GET $metadata` | CSDL XML, zur Compile-Zeit aus den Entitäten erzeugt (inkl. `NavigationProperty`, `ComplexType SearchResult`, `Function Search`) | – |
| S1.5 | `GET Search(Query='…')` | `[{EntitySet, EntityType, ID, Label, Field, Snippet, Score}]`, beste zuerst | 400 (< 2 Zeichen), 401 |
| S1.6 | `GET /odata/analytics/dashboard` | JSON: `kpis`, `counts`, Statusverteilungen, `projects` (Fortschritt), `workload`, `overdue`, `productUsage`, `themeCoverage`, `findings` | 401 |
| S1.7 | `GET export`, `GET export/<Set>?format=csv\|json`, `POST import[/<Set>]?dryRun=` | JSON-Dokument bzw. CSV; Importprotokoll `{dryRun, applied, created, updated, failed, results[]}` | 400, 401, 403, 404, 422 (Zeilenfehler, nichts geschrieben) |
| S1.4 | `GET /healthz` | `ok` | – |

### S3 Service Interfaces
| Schnittstelle | Anbieter | Nutzer | Protokoll |
|---|---|---|---|
| Browser ↔ Approuter | sme-approuter | Benutzer | HTTPS, Session-Cookie, CSRF-Token |
| Approuter ↔ Backend | sme-backend | sme-approuter | HTTP(S), `Authorization: Bearer <XSUAA-JWT>` |
| Browser ↔ Backend (standalone) | sme-backend | OpenUI5 | HTTP(S), `Authorization: Bearer <SME-JWT>` |
| Backend ↔ XSUAA | XSUAA | sme-backend | nur Konfiguration (`verificationkey` aus `VCAP_SERVICES`), keine Laufzeitaufrufe |

### S4 Service Functions
| Funktion | Realisiert in |
|---|---|
| Token ausstellen / prüfen | `infrastructure/security/jwttokenservice.d` |
| XSUAA-Token prüfen, Scopes → Rolle | `xsuaavalidator.d`, `application/usecases/authservice.d` |
| Kennwort hashen | `infrastructure/security/passwordhasher.d` |
| CRUD + Regeln | `application/usecases/entityservice.d`, `domain/services/validation.d` |
| Integrität | `application/services/referenceintegrity.d` |
| OData-Abfragen | `presentation/odata/query.d` |
| Umgekehrte Navigation | `presentation/odata/controller.d` (`navs`, aus `@Ref` zur Compile-Zeit) |
| Globale Suche | `application/usecases/searchservice.d` |
| Kennzahlen, Analysen, Datenbefunde | `application/usecases/analyticsservice.d` |
| Export/Import (Prüflauf, Upsert) | `application/usecases/datatransferservice.d`, `presentation/http/datatransfercontroller.d`, `presentation/odata/csvmapper.d`, `infrastructure/serialization/csv.d` |
| Exklusivität (1:n-Komposition) | `EntityService!T.checkExclusive` (`@Exclusive`) |
| Dauerhafte Speicherung | `persistence/repositories/journalrepository.d` (fsync, Verdichtung) |

### S8 Service Policy
* Jeder Zugriff auf S1.2 verlangt ein gültiges, nicht gesperrtes Token eines aktiven Benutzers.
* Schreibende Operationen verlangen `editor`, Benutzerverwaltung `admin`; ein Administrator kann sich weder selbst
  löschen noch die eigene Admin-Rolle entziehen.
* Kennwörter: mindestens 10 Zeichen; gespeichert nur als PBKDF2-Hash; nie über die API ausgegeben (`@Internal`).
* Antworten tragen `Cache-Control: no-store`, `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`,
  `Referrer-Policy: no-referrer`.

---

## L – Logical

### L1 Node Types
| Knotentyp | Aufgabe |
|---|---|
| Client | Browser mit OpenUI5-Anwendung |
| Zugangsknoten | SAP Approuter (nur BTP) |
| Anwendungsknoten | SME-Backend (vibe.d) |
| Identitätsknoten | SAP XSUAA (nur BTP) |
| Datenknoten | Festplatte: Datenverzeichnis mit einer `.jsonl`-Datei je Entität |

### L2 Logical Scenario
```mermaid
flowchart LR
    C[Client<br/>OpenUI5] -->|Login, OData| Z[Zugangsknoten<br/>Approuter]
    Z -->|OIDC| I[Identität<br/>XSUAA]
    Z -->|Bearer XSUAA-JWT| A[Anwendung<br/>SME-Backend]
    C -.->|standalone: Bearer SME-JWT| A
    A --> D[(Daten<br/>Journale)]
```

### L3 Node Interactions
| Von → Nach | Informationsfluss | Auslöser |
|---|---|---|
| Client → Anwendung | Anmeldedaten → JWT | Login-Seite |
| Client → Anwendung | OData-Lese-/Schreibaufrufe mit Bearer-Token | Startseite (Zähler), Listen, Dialoge |
| Client → Anwendung | Token-Erneuerung | Timer 5 min vor `exp`, nur bei Aktivität |
| Anwendung → Daten | Journalzeile `P{record}` / `D{id}` je Änderung, fsync vor der Antwort | jede erfolgreiche Änderung |
| Client → Anwendung | `Search(Query=…)`, `<Set>('<id>')/<Related>` | Suchseite, Bearbeitungsdialog |
| Client → Anwendung | `analytics/dashboard` | Dashboard, Analysen |
| Client ↔ Anwendung | Export (Download), Import (Upload, Protokoll) | Datenaustausch |
| Zugangsknoten → Identität | Authorization-Code-Flow | erster Seitenaufruf ohne Sitzung |

### L4 Logical Activities
| Aktivität | Schicht | Baustein |
|---|---|---|
| Anfrage entgegennehmen, Token extrahieren, Fehler abbilden | presentation | `ODataController`, `AuthController`, `http/security.d` |
| Authentisieren | application | `AuthService.authenticate` |
| Autorisieren | application | `AccessPolicy` |
| Normalisieren, validieren | domain | `normalize!T`, `validate!T`, `validateRules` |
| Eindeutigkeit, Integrität | application | `EntityService!T.checkUnique`, `ReferenceIntegrity` |
| Suchen | application | `SearchService` |
| Persistieren (Festplatte, fsync) | persistence | `JournaledRepository!T`, `recordmapper.d` |

### L5 Logical States
Sitzungszustände (Prüfen → Angemeldet ↔ Abgemeldet) sowie Projekt- und Maßnahmenstatus: siehe `uml.md` §9.
Token-Lebenszyklus: ausgestellt → gültig → (erneuert ⇒ gesperrt) | (abgemeldet ⇒ gesperrt) | abgelaufen.

### L7 Logical Data Model
Entitäten, Attribute und Beziehungen mit Kardinalitäten: `uml.md` §3 (ER-Diagramm). Zusammengefasst:

| Beziehung | Kardinalität | Speicherung |
|---|---|---|
| Experte – Thema | n:m, je Experte 1..n | `Expert.ThemeIDs` |
| Experte – Referat | n:1, optional | `Expert.ReferatID` |
| Usecase – Produkt | n:m, je Usecase 1..n | `Usecase.ProductIDs` |
| Produkt – Produktgruppe | n:1, Pflicht | `Product.ProductGroupID` |
| Produkt – Plattform | n:m, je Produkt 1..n | `Product.PlatformIDs` |
| Projekt – Referat | n:1, optional | `Project.ReferatID` |
| Projekt – Maßnahme | 1:n, je Projekt 1..n, je Maßnahme genau 1 Projekt (exklusiv) | `Project.MassnahmeIDs` |
| Maßnahme – Arbeitspaket | 1:n, je Maßnahme 1..n, je Paket genau 1 Maßnahme (exklusiv) | `Massnahme.ArbeitspaketIDs` |
| Maßnahme – Usecase | n:m, je Maßnahme 1..n | `Massnahme.UsecaseIDs` |
| Projekt/Maßnahme/Arbeitspaket – Experte (Verantwortlicher) | n:1, Pflicht | `ResponsibleID` |
| Lösung – Lösungsbaustein | n:m, je Lösung 1..n | `Loesung.BausteinIDs` |
| Lösung – Idee / Usecase | n:m, optional | `Loesung.IdeeIDs`, `Loesung.UsecaseIDs` |
| Lösungsbaustein – Produkt | n:m, optional | `Loesungsbaustein.ProductIDs` |
| Idee – Experte / Thema | n:1 bzw. n:m, optional | `Idee.SubmitterID`, `Idee.ThemeIDs` |

### L8 Logical Constraints
* Referenzen nur auf existierende Einträge; Löschen nur ohne Verwendung.
* Fachliche Schlüssel eindeutig (Groß-/Kleinschreibung egal): Referat-Kürzel; Namen von Thema, Plattform, Produktgruppe,
  Produkt, Projekt; Usecase-Titel; Benutzername; Experten-E-Mail (wenn gesetzt).
* `Project.EndDate ≥ Project.StartDate`; Datumswerte `YYYY-MM-DD`.
* Maßnahmen und Arbeitspakete gehören jeweils zu genau einem übergeordneten Eintrag; dadurch wird von unten nach oben
  angelegt (Arbeitspakete → Maßnahme → Projekt), und Löschen geht von oben nach unten.
* `Arbeitspaket.EffortDays ≥ 0`, `DueDate ≥ StartDate`.
* Annahmen (nicht explizit gefordert): Experte und Projekt optional einem Referat zugeordnet; der Verantwortliche ist ein
  Experte; Lösung → Lösungsbausteine (1..n), Lösung → Ideen/Usecases und Lösungsbaustein → Produkte optional (0..n);
  Lösungsbausteine sind wiederverwendbar (n:m).

---

## P – Physical Resource

### P1 Resource Types
| Ressource | Technologie |
|---|---|
| Backend | D (dmd/ldc2), vibe.d 0.10.5, uim-framework 26.11.2, OpenSSL (libcrypto) |
| Frontend | OpenUI5 1.136 (CDN `sdk.openui5.org`), Theme `sap_fiori_3` |
| Approuter | Node.js ≥ 20, `@sap/approuter` 20 |
| Identität | SAP XSUAA, Plan `application` |
| Speicher | Festplatte / persistentes Volume (`SME_DATA_DIR`), POSIX-fsync |

### P2 Resource Structure
```
uim-sme (MTA)
├── sme-backend     custom, binary_buildpack, ./build/sme-backend, 512 MB, Health-Check /healthz
├── sme-frontend    statische Dateien → in sme-approuter/resources kopiert
├── sme-approuter   approuter.nodejs, 256 MB, Destination sme-backend (forwardAuthToken)
└── sme-uaa         xsuaa/application, xs-security.json (Scopes Viewer/Editor/Admin)
```
Standalone: ein Prozess `sme-backend`, der `../frontend` mit ausliefert.

### P3 Resource Connectivity
| Verbindung | Protokoll / Port |
|---|---|
| Browser → Approuter | HTTPS 443 (CF-Router) |
| Approuter → Backend | HTTPS über CF-Route der Destination |
| Browser → Backend (standalone) | HTTP 8080 (TLS über vorgeschalteten Proxy empfohlen) |

### P4 Resource Configuration
Siehe Konfigurationstabelle in `README.md`. Secrets ausschließlich über Umgebungsvariablen oder User-Provided-Service
`sme-config`; `approuter/default-env.json` und `backend/config/local.*` sind in `.gitignore`.

### P5 Resource States
| Zustand | Bedingung |
|---|---|
| Starten | Konfiguration laden, Dateien von der Festplatte einlesen (ggf. verdichten), ersten Admin und Demo-Daten nur bei leerem Bestand anlegen |
| Bereit | `/healthz` = ok |
| Beenden | Dateien verdichten und schließen (jede bestätigte Änderung ist bereits per fsync gesichert) |

### P8 Resource Constraints
* Eine Backend-Instanz je Datenverzeichnis (Dateien ohne verteiltes Locking).
* Cloud Foundry: Instanz-Datenträger ist flüchtig – für dauerhafte Daten auf BTP Volume-Service oder Datenbank-Adapter.
* Suche und Analysen ohne Index (linearer Durchlauf) – ausreichend bis in den Zehntausender-Bereich.
* Import bis 32 MB je Datei; Prüf- und Schreibphase laufen nacheinander im selben Prozess (kein verteiltes Transaktionsprotokoll).
* Speicherbedarf ≈ Größe aller Datensätze im Arbeitsspeicher.
* PBKDF2 (~0,1 s) läuft im Event-Loop; hohe Anmeldelast blockiert kurzzeitig andere Anfragen.

---

## Nicht genutzte Zellen

C6 (Capability Roadmap), C8 (Performer Interactions über C7 hinaus), S5–S7 (Service-Zustände, -Interaktionen,
-Roadmap), L6 (Logical Sequence – siehe stattdessen `uml.md` §6–§8), P6/P7 (Resource Sequence/Roadmap): für den
Umfang dieser Version nicht erforderlich.
