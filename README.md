# SME – Experten-, Produkt- und Projektkatalog (vibe.d + SAP Fiori 3 / OpenUI5)

Stammdatenverwaltung für Experten, Themen, Referate, Produkte, Produktgruppen, Plattformen, Usecases,
Projekte und Maßnahmen. D-Backend (vibe.d 0.10.5, uim-framework 26.11.2, OData v4, hexagonale / Clean
Architecture), OpenUI5-Frontend im Fiori-3-Design mit Login-Seite und **JWT**-Sitzungen, SAP-Approuter für
BTP/Cloud Foundry (XSUAA).

Weitere Dokumentation: [uml.md](uml.md) (Komponenten-, Klassen-, ER- und Sequenzdiagramme) ·
[nafv4.md](nafv4.md) (Architekturbeschreibung nach NAF v4) · [approuter/readme.md](approuter/readme.md)

## Fachmodell

| Entität | Entity Set (OData) | Pflichtfelder | Beziehungen |
|---|---|---|---|
| Experte | `Experts` | Vorname, Nachname, ≥ 1 Thema | **n:m Themen (1..n)**, optional 1 Referat |
| Thema | `Themes` | Name (eindeutig) | – |
| Referat | `Referate` | Kürzel (eindeutig), Name | – |
| Produkt | `Products` | Name (eindeutig), Produktgruppe, ≥ 1 Plattform | **n:1 Produktgruppe (genau 1)**, **n:m Plattformen (1..n)** |
| Produktgruppe | `ProductGroups` | Name (eindeutig) | – |
| Plattform | `Platforms` | Name (eindeutig) | – |
| Usecase | `Usecases` | Titel (eindeutig), ≥ 1 Produkt | **n:m Produkte (1..n)** |
| Projekt | `Projects` | Name (eindeutig) | optional 1 Referat; Status, Beginn ≤ Ende |
| Maßnahme | `Massnahmen` | Titel | optional 1 Projekt; Status, Priorität, Fälligkeit |
| Benutzer | `Users` | Benutzername (eindeutig), Kennwort ≥ 10 Zeichen | Rolle viewer / editor / admin |

Regeln (Domäne, unabhängig vom Adapter):

* **Kardinalitäten** „ein oder mehrere“ sind als `@Required` auf `string[]`-Feldern annotiert und werden beim Anlegen
  und Ändern geprüft (HTTP 400 mit `target` = betroffene Eigenschaft).
* **Referenzielle Integrität** (`@Ref("…")`): Referenzen müssen existieren (400); ein noch referenzierter Eintrag kann
  nicht gelöscht werden (409, z. B. „'PostgreSQL' is still used by Usecase '…'“).
* **Eindeutigkeit** des fachlichen Schlüssels ohne Beachtung der Groß-/Kleinschreibung (409).
* Listen werden normalisiert (Leerzeichen entfernt, Duplikate entfernt); Audit-Felder `CreatedAt`, `ModifiedAt`,
  `ModifiedBy` setzt das System.
* **Umgekehrte Beziehungen** werden aus den `@Ref`-Annotationen abgeleitet: Eine **Produktgruppe zeigt ihre Produkte**
  (Spalte „Produkte“ in der Liste, Abschnitt im Dialog, OData `ProductGroups('<id>')/Products`). Ebenso Plattform → Produkte,
  Produkt → Usecases, Thema → Experten, Referat → Experten und Projekte, Projekt → Maßnahmen. Ein Klick auf einen
  verknüpften Eintrag öffnet ihn.

Die Annotationen steuern zugleich Validierung, Integritätsprüfung, Mapper und das generierte `$metadata` –
eine neue Entität braucht nur ein annotiertes Struct, einen Eintrag in `CatalogEntities`/`Catalog` und eine
Beschreibung in `frontend/model/entities.js`.

## Aufbau

```
mta.yaml                 MTA-Deskriptor: backend + frontend + approuter + XSUAA (mbt build -> cf deploy)
backend/                 D / vibe.d 0.10.5 / uim-framework 26.11.2
  config/default.json    Standardwerte (überschrieben durch ENV, dann VCAP_SERVICES)
  source/app.d           Einstieg: Konfiguration laden, Anwendung zusammensetzen, HTTP starten
  source/uim/sme/
    composition.d        Composition Root – einzige Stelle, die alle Adapter kennt
    domain/              entities (10 Structs), types (Annotationen, Principal), enumerations (Role, Status,
                         Priority), services (Normalisierung, Validierung, fachliche Schlüssel), exceptions
    application/         usecases (EntityService!T, SearchService, AuthService), services (AccessPolicy,
                         ReferenceIntegrity, Demo-Daten), dtos (UserView, LoginResult, Session …)
    ports/               usecases (EntityUseCases!T, AuthUseCases), repositories, storages, services
    infrastructure/      security (JWT HS256, XSUAA RS256, PBKDF2), configuration, logging, clients, serialization
    persistence/         repositories (Datei je Entität auf der Festplatte), mappers (Record <-> Entität),
                         storages (Token-Sperrliste)
    presentation/        http (Login/JWT, Health, CORS), odata (OData v4, $metadata zur Compile-Zeit, Query)
  tests/                 Integrationstests (Anmeldung/JWT/Benutzer, Kardinalitäten/Integrität/Rechte)
frontend/                OpenUI5 (sap_fiori_3): Component.js, manifest.json (Routing), view/, controller/,
                         model/ (session.js = JWT-Sitzung, entities.js = Entitätsbeschreibung inkl. Beziehungen
                         und Hilfetexten), Seiten Login, Start, Liste, Suche, Hilfe, i18n/ (en, de),
                         localService/metadata.xml, test/ (QUnit, OPA5)
approuter/               @sap/approuter: XSUAA-Login, CSRF, Routing /odata -> Backend, statisches Frontend
```

## Schnellstart (lokal, ohne Approuter)

Voraussetzungen: `dmd` oder `ldc2`, `dub`, OpenSSL-Bibliotheken (`libssl-dev`).

```bash
cd backend
SME_ADMIN_PASSWORD='admin-password-1' SME_JWT_SECRET="$(openssl rand -hex 32)" dub run
# -> http://localhost:8080  (das Backend liefert ../frontend selbst aus)
```

Anmeldung als `admin` mit dem gesetzten Kennwort. Ohne `SME_ADMIN_PASSWORD` wird beim ersten Start ein Kennwort
erzeugt und einmalig im Log ausgegeben. Eine leere Datenbank wird mit Beispieldaten gefüllt
(`SME_SEED_DEMO_DATA=false` schaltet das ab).

Frontend separat mit UI5 Tooling (Proxy auf das Backend, siehe `frontend/ui5.yaml`):

```bash
cd frontend && npm install && npm start      # http://localhost:8081
```

Tests:

```bash
cd backend && dub test                        # Unit- und Integrationstests (20 Module)
# Frontend: http://localhost:8080/test/testsuite.qunit.html (QUnit + OPA5) oder: cd frontend && npm test
```

## Datenspeicherung auf der Festplatte

Alle Daten werden dauerhaft auf der Festplatte gespeichert – je Entität eine Datei im Datenverzeichnis
(`SME_DATA_DIR`, Standard `backend/data/`; der absolute Pfad steht beim Start im Log):

```
data/Experts.jsonl  Themes.jsonl  Referate.jsonl  Products.jsonl  ProductGroups.jsonl  Platforms.jsonl
     Usecases.jsonl  Projects.jsonl  Massnahmen.jsonl  Users.jsonl
```

* Jede Datei ist ein Änderungsjournal im JSON-Lines-Format: `P{…}` = Datensatz angelegt/geändert, `D<id>` = gelöscht.
* Eine Änderung wird geschrieben und mit **fsync** auf den Datenträger gezwungen, **bevor** der Client die Bestätigung
  erhält – sie übersteht Absturz und Stromausfall (`SME_SYNC_WRITES=false` schaltet fsync für Tests/Massendaten ab).
* Beim Start wird jede Datei eingelesen; zum Lesen hält der Prozess eine Kopie im Arbeitsspeicher.
* Beim Beenden (und beim Start, wenn eine Datei stark gewachsen ist) wird sie **verdichtet**: eine Zeile je Datensatz,
  in eine temporäre Datei geschrieben, gesynct und atomar umbenannt – nie ein halb geschriebener Zustand.
* **Sicherung:** das Datenverzeichnis kopieren (im laufenden Betrieb konsistent, da nur angehängt wird) –
  z. B. `tar czf sme-backup-$(date +%F).tgz backend/data`. Wiederherstellen: Prozess stoppen, Verzeichnis zurückkopieren.
* **Cloud Foundry:** der lokale Datenträger einer CF-Instanz ist flüchtig (bei Restage/Neustart weg). Für Produktion auf
  BTP ein Volume-Service oder einen Datenbank-Adapter hinter dem Port `Repository!T` verwenden; in Docker/Kubernetes
  das Datenverzeichnis als Volume einhängen.

## Suche und Hilfe

* **Globale Suche** (Lupe in der Kopfzeile oder Suchfeld auf der Startseite): durchsucht alle Textfelder aller
  Bereiche; alle Wörter müssen vorkommen, Groß-/Kleinschreibung egal, Wortteile genügen. Treffer im Namen zuerst,
  sonst mit Feld und Textausschnitt; gruppiert nach Bereich; ein Treffer öffnet den Eintrag (Deep Link
  `#manage/<Set>?id=<id>`). Backend: OData-Funktion `Search(Query='…')`.
* **Tabellenfilter:** das Suchfeld über jeder Liste filtert sofort, auch nach Namen verknüpfter Einträge.
* **Hilfe** (`?` in der Kopfzeile): allgemeine Themen (Überblick, Navigation, Bearbeiten, Suche, Datenregeln, Rollen,
  Sitzung) und je Bereich eine Seite, die aus der Entitätsbeschreibung erzeugt wird (Zweck, Pflichtangaben,
  Kardinalitäten, Beziehungen). Die Hilfe ist durchsuchbar und öffnet sich beim Thema der aktuellen Seite;
  zusätzlich zeigt der `?`-Knopf über jeder Tabelle eine Kurzhilfe.

## Anmeldung und JWT

| Endpunkt | Zweck |
|---|---|
| `POST /odata/auth/login` `{Username, Password}` | Anmeldung → `access_token` (JWT), `expires_in`, Sitzung |
| `POST /odata/auth/refresh` (Bearer) | neues Token, altes wird gesperrt |
| `POST /odata/auth/logout` (Bearer) | Token sperren |
| `GET /odata/auth/me` (Bearer) | aktuelle Sitzung (Benutzer, Rolle, Verfahren, Ablauf) |
| `POST /odata/auth/password` (Bearer) `{CurrentPassword, NewPassword}` | Kennwort ändern |
| `GET /odata/auth/config` | angebotene Anmeldeverfahren (lokal / XSUAA) |

* **Eigene Tokens:** JWT nach RFC 7519, signiert mit HMAC-SHA256 (`HS256`). Claims `iss`, `aud`, `sub`,
  `preferred_username`, `name`, `role`, `iat`, `nbf`, `exp`, `jti`; Header `kid` für Schlüsselrotation.
  Die Prüfung ist strikt: nur `HS256` (kein `none`, keine Algorithmus-Verwechslung), Aussteller, Zielgruppe und
  Zeitfenster (mit Toleranz) müssen stimmen. Rolle und Aktiv-Status werden bei jeder Anfrage aus dem
  Benutzerbestand gelesen – Rechteentzug wirkt sofort.
* **Kennwörter:** PBKDF2-HMAC-SHA256 (OpenSSL), 210 000 Iterationen, 16-Byte-Salt; Login-Fehler verzögern um 400 ms,
  unbekannte Benutzer kosten dieselbe Rechenzeit wie bekannte.
* **Frontend:** Token in `sessionStorage` (pro Tab), Versand als `Authorization: Bearer …`, automatische Erneuerung
  5 Minuten vor Ablauf, aber nur bei Aktivität; ein 401 führt zurück zur Login-Seite.
* **SAP BTP:** Der Approuter meldet über XSUAA an und reicht dessen JWT (RS256) weiter. Das Backend prüft es mit dem
  `verificationkey` der XSUAA-Bindung; die Rollensammlungen `SME_Viewer`, `SME_Editor`, `SME_Admin` ergeben die Rolle.
* **Rollen:** `viewer` liest alles, `editor` legt an/ändert/löscht Stammdaten, `admin` verwaltet zusätzlich Benutzer.

## OData-v4-Schnittstelle

Basis `/odata/v4/sme/`, alle Entity Sets mit `GET` (Liste/Einzel), `POST`, `PATCH`, `PUT`, `DELETE`, `/$count`.
Zusätzlich:

* **Navigation** auf verweisende Einträge: `ProductGroups('<id>')/Products`, `Platforms('<id>')/Products`,
  `Products('<id>')/Usecases`, `Themes('<id>')/Experts`, `Referate('<id>')/Experts`, `Referate('<id>')/Projects`,
  `Projects('<id>')/Massnahmen` (im `$metadata` als `NavigationProperty` mit `NavigationPropertyBinding`).
* **Suche:** `GET Search(Query='cloud linux')?$top=20` → `[{EntitySet, EntityType, ID, Label, Field, Snippet, Score}]`.

Unterstützte Abfrageoptionen: `$filter` (`eq`, `ne`, `contains()`, `Coll/any(x:x eq '…')`, verknüpft mit `and`),
`$search`, `$orderby`, `$top`, `$skip`, `$count=true`, `$select`. `$metadata` ist öffentlich, alles andere
verlangt einen Bearer-Token.

```bash
T=$(curl -s -X POST localhost:8080/odata/auth/login -H 'Content-Type: application/json' \
      -d '{"Username":"admin","Password":"admin-password-1"}' | jq -r .access_token)
curl -s "localhost:8080/odata/v4/sme/Products?\$filter=PlatformIDs/any(p:p eq '<id>')&\$count=true" \
      -H "Authorization: Bearer $T"
```

## Konfiguration

Reihenfolge: `backend/config/default.json` → Umgebungsvariablen → `VCAP_SERVICES` (höchste Priorität; Bindung
`xsuaa` sowie User-Provided-Services mit Tag `sme-config`, deren Credentials als Umgebungsvariablen gelten).

| Variable | Standard | Bedeutung |
|---|---|---|
| `PORT` / `SME_BIND` | 8080 / 0.0.0.0 | HTTP-Listener |
| `SME_DATA_DIR` | `./data` | Verzeichnis auf der Festplatte (eine `.jsonl`-Datei je Entität) |
| `SME_SYNC_WRITES` | true | jede Änderung per fsync dauerhaft schreiben, bevor sie bestätigt wird |
| `SME_FRONTEND_DIR` | `../frontend` | Frontend direkt ausliefern (leer = aus) |
| `SME_CORS_ORIGIN` | – | erlaubte Origin für Entwicklung |
| `SME_LOG_LEVEL` | info | trace, debug, info, warn, error |
| `SME_AUTH_MODE` | auto | `local`, `xsuaa`, `hybrid` (auto: hybrid bei XSUAA-Bindung, sonst local) |
| `SME_JWT_SECRET` | zufällig | HS256-Schlüssel (≥ 32 Byte); ohne Wert werden Tokens beim Neustart ungültig |
| `SME_JWT_PREVIOUS_SECRETS` | – | kommagetrennt, weiterhin akzeptiert (Rotation) |
| `SME_JWT_TTL_MINUTES` | 480 | Gültigkeit eines Tokens |
| `SME_JWT_ISSUER` / `SME_JWT_AUDIENCE` | sme / sme-api | Claims `iss` / `aud` |
| `SME_PASSWORD_ITERATIONS` | 210000 | PBKDF2-Iterationen |
| `SME_XSUAA_XSAPPNAME` / `SME_XSUAA_VERIFICATION_KEY` | aus VCAP | XSUAA-Prüfung |
| `SME_ADMIN_USER` / `SME_ADMIN_PASSWORD` | admin / generiert | erster Administrator (nur bei leerem Benutzerbestand) |
| `SME_SEED_DEMO_DATA` | true | Beispieldaten in leere Datenbank |

## Deployment auf SAP BTP

```bash
mbt build                                  # erzeugt mta_archives/uim-sme_1.0.0.mtar
cf deploy mta_archives/uim-sme_1.0.0.mtar
cf set-env sme-backend SME_JWT_SECRET "$(openssl rand -hex 32)"   # oder User-Provided-Service "sme-config"
cf restage sme-backend
```

Danach im BTP-Cockpit die Rollensammlungen `SME_Viewer` / `SME_Editor` / `SME_Admin` zuweisen.

## Grenzen und nächste Schritte

* Dateispeicher je Entität: ausgelegt für **eine** Instanz je Datenverzeichnis und Datenmengen im
  Zehntausender-Bereich (alle Datensätze werden zusätzlich im Arbeitsspeicher gehalten). Für mehrere Instanzen ein
  Repository-Adapter für PostgreSQL/HANA hinter demselben Port.
* Suche als Volltext-Durchlauf über alle Datensätze (kein Index) – für die genannte Größenordnung ausreichend.
* Die Token-Sperrliste liegt im Speicher (nach Neustart leer; Tokens laufen ohnehin ab).
* OData: kein `$batch`, kein `$expand`; Beziehungen sind als ID-Eigenschaften (`ThemeIDs` …) modelliert.
* PBKDF2 läuft im Event-Loop (≈ 0,1 s je Anmeldung); bei vielen gleichzeitigen Anmeldungen in einen Worker auslagern.
