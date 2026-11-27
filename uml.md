# SME – UML-Modell

Diagramme in Mermaid (GitHub, GitLab und VS Code rendern sie direkt). Stand: Version 1.1 (Festplattenspeicher mit fsync, umgekehrte Beziehungen, globale Suche, Hilfe).

## 1. Komponentendiagramm (Einsatz auf SAP BTP)

```mermaid
flowchart LR
    user([Browser<br/>OpenUI5 / Fiori 3])
    subgraph BTP["SAP BTP – Cloud Foundry"]
        ar["sme-approuter<br/>@sap/approuter"]
        be["sme-backend<br/>D / vibe.d 0.10.5"]
        uaa[("XSUAA<br/>sme-uaa")]
    end
    store[("Festplatte<br/>eine *.jsonl-Datei je Entität")]

    user -- "HTTPS, Session-Cookie" --> ar
    ar -- "OAuth2 / OIDC Login" --> uaa
    ar -- "/odata/* + XSUAA-JWT (forwardAuthToken)" --> be
    ar -- "statische Ressourcen" --> user
    be -. "verificationkey (VCAP_SERVICES)" .-> uaa
    be --> store
```

Standalone: Browser → Backend (`SME_FRONTEND_DIR` liefert das Frontend aus) → Anmeldung über die Login-Seite mit eigenem JWT.

## 2. Schichten und Abhängigkeiten (hexagonal)

```mermaid
flowchart TB
    subgraph presentation["presentation (treibende Adapter)"]
        AC[AuthController<br/>/odata/auth/*]
        OC[ODataController<br/>/odata/v4/sme]
        HC[HealthController]
    end
    subgraph ports_in["ports/usecases"]
        EUC["EntityUseCases!T"]
        AUC[AuthUseCases]
        SUC[SearchUseCases]
    end
    subgraph application
        ES["EntityService!T"]
        SS[SearchService]
        AS[AuthService]
        RI[ReferenceIntegrity]
        AP[AccessPolicy]
    end
    subgraph domain
        ENT[entities]
        VAL[services/validation]
        ANN[types/annotations]
    end
    subgraph ports_out["ports (getrieben)"]
        REPO["Repository!T"]
        SVC[TokenService · PasswordHasher<br/>ExternalTokenValidator · TimeSource · IdGenerator]
        STO[TokenRevocationStore]
    end
    subgraph adapters["infrastructure / persistence (getriebene Adapter)"]
        JR["JournaledRepository!T"]
        JWT[JwtTokenService HS256]
        XS[XsuaaTokenValidator RS256]
        PB[Pbkdf2PasswordHasher]
        TR[InMemoryTokenRevocation]
    end
    CR{{composition.d}}

    AC --> AUC
    OC --> EUC & AUC & SUC
    EUC -.realisiert.- ES
    AUC -.realisiert.- AS
    SUC -.realisiert.- SS
    SS --> EUC
    ES --> RI & AP & VAL & REPO & SVC
    AS --> AP & VAL & REPO & SVC & STO
    VAL --> ENT --> ANN
    JR -.realisiert.- REPO
    JWT & XS & PB -.realisiert.- SVC
    TR -.realisiert.- STO
    CR --> presentation & application & adapters
```

Abhängigkeiten zeigen nur nach innen; nur `composition.d` kennt alle konkreten Klassen.

## 3. Fachliches Datenmodell (ER)

```mermaid
erDiagram
    EXPERT }o--|{ THEME : "kümmert sich um (1..n)"
    EXPERT }o--o| REFERAT : "gehört zu (0..1)"
    USECASE }o--|{ PRODUCT : "benötigt (1..n)"
    PRODUCT }o--|| PRODUCTGROUP : "ist Teil von (genau 1)"
    PRODUCT }o--|{ PLATFORM : "läuft auf (1..n)"
    PROJECT }o--o| REFERAT : "verantwortet von (0..1)"
    MASSNAHME }o--o| PROJECT : "gehört zu (0..1)"

    EXPERT {
        string ID PK
        string FirstName
        string LastName
        string Email
        string Phone
        string ReferatID FK
        string_list ThemeIDs FK
    }
    THEME {
        string ID PK
        string Name UK
        string Description
    }
    REFERAT {
        string ID PK
        string Code UK
        string Name
        string Head
        string Description
    }
    PRODUCT {
        string ID PK
        string Name UK
        string Vendor
        string Version
        string ProductGroupID FK
        string_list PlatformIDs FK
        string Description
    }
    PRODUCTGROUP {
        string ID PK
                   string Name UK
                   string Description
    }
    PLATFORM {
        string ID PK
               string Name UK
               string Vendor
               string Description
    }
    USECASE {
        string ID PK
        string Title UK
        enum Priority
        string_list ProductIDs FK
        string Description
    }
    PROJECT {
        string ID PK
        string Name UK
        enum Status
        date StartDate
        date EndDate
        string ReferatID FK
    }
    MASSNAHME {
        string ID PK
                string Title
                enum Status
                enum Priority
                date DueDate
                string ProjectID FK
    }
    USER {
        string ID PK
           string Username UK
           string DisplayName
           enum Role
           bool Active
           string PasswordHash
    }
```

Alle Entitäten tragen zusätzlich `CreatedAt`, `ModifiedAt`, `ModifiedBy` (Mixin `EntityBase`).

**Umgekehrte Navigation** (aus `@Ref` abgeleitet, nicht gespeichert): `ProductGroup → Products`, `Platform → Products`,
`Product → Usecases`, `Theme → Experts`, `Referat → Experts`, `Referat → Projects`, `Project → Massnahmen` – im `$metadata`
als `NavigationProperty Name="<Set>" Type="Collection(SME.<Type>)"`, abgefragt über `<Set>('<id>')/<Navigation>`.
n:m-Beziehungen werden als ID-Listen am führenden Ende gespeichert (`Expert.ThemeIDs`, `Usecase.ProductIDs`,
`Product.PlatformIDs`).

## 4. Klassendiagramm – Kern

```mermaid
classDiagram
    direction LR
    class Repository~T~ {
        <<interface>>
        +all() T[]
        +count() size_t
        +find(id, out T) bool
        +save(T)
        +remove(id) bool
    }
    class EntityUseCases~T~ {
        <<interface>>
        +list(Principal) T[]
        +get(Principal, id) T
        +create(Principal, T) T
        +update(Principal, id, T) T
        +remove(Principal, id)
    }
    class EntityService~T~ {
        -Repository~T~ repo
        -ReferenceIntegrity integrity
        -IdGenerator ids
        -TimeSource clock
        -store(Principal, T) T
        -checkUnique(T)
    }
    class ReferenceIntegrity {
        -existsIn
        -usageFinders
        +register~T~(Repository~T~)
        +checkReferences~T~(T)
        +checkUnused(entitySet, id, label)
    }
    class AccessPolicy {
        <<static>>
        +requireRead(Principal)
        +requireWrite(Principal)
        +requireAdmin(Principal)
    }
    class JournaledRepository~T~ {
        -T[string] items
        -File journal
        -bool sync
        +file() string
        +close()
    }
    class SearchService {
        -Catalog catalog
        +search(Principal, query, top) SearchHit[]
    }
    class SearchHit {
        +entitySet
        +id
        +label
        +field
        +snippet
        +int score
    }
    SearchService ..> SearchHit
    class Principal {
        +string userId
        +string username
        +Role role
        +string displayName
    }
    class Role {
        <<enumeration>>
        viewer
        editor
        admin
    }
    EntityUseCases~T~ <|.. EntityService~T~
    Repository~T~ <|.. JournaledRepository~T~
    EntityService~T~ --> Repository~T~
    EntityService~T~ --> ReferenceIntegrity
    EntityService~T~ ..> AccessPolicy
    AccessPolicy ..> Principal
    Principal --> Role
```

### Annotationen (Domäne, ausgewertet zur Compile-Zeit)

```mermaid
flowchart LR
    subgraph UDA["domain/types/annotations"]
        RQ["@Required<br/>Pflicht; auf string[] = 1..n"]
        ML["@MaxLength(n)"]
        RF["@Ref(entitySet)"]
        RO["@ReadOnly"]
        IN["@Internal"]
    end
    V["validate!T<br/>(domain)"]
    RI["ReferenceIntegrity<br/>(application)"]
    MD["metadataXml<br/>(presentation/odata)"]
    MP["toOData / applyOData<br/>(presentation/odata)"]
    RQ & ML --> V
    RF --> RI
    RQ & ML & IN --> MD
    RO & IN --> MP
```

## 5. Klassendiagramm – Sicherheit

```mermaid
classDiagram
    direction LR
    class AuthUseCases {
        <<interface>>
        +login(user, password) LoginResult
        +authenticate(token) Authentication
        +refresh(Authentication) LoginResult
        +logout(Authentication)
        +session(Authentication) SessionInfo
        +changePassword(Principal, PasswordChange)
        +listUsers/getUser/createUser/updateUser/deleteUser()
    }
    class AuthService {
        -AuthSettings settings
        +bootstrapAdmin(user, password) bool
    }
    class TokenService {
        <<interface>>
        +issue(Principal, iat, exp) IssuedToken
        +verify(token, out TokenClaims) bool
    }
    class JwtTokenService {
        -Key[] keys
        -issuer, audience, leeway
    }
    class ExternalTokenValidator {
        <<interface>>
        +validate(token) Nullable~ExternalIdentity~
    }
    class XsuaaTokenValidator {
        -xsappname
        -pem verificationKey
    }
    class PasswordHasher {
        <<interface>>
        +hash(pw) string
        +verify(pw, stored) bool
        +needsRehash(stored) bool
    }
    class Pbkdf2PasswordHasher
    class TokenRevocationStore {
        <<interface>>
        +revoke(jti, exp)
        +isRevoked(jti) bool
    }
    class InMemoryTokenRevocation
    AuthUseCases <|.. AuthService
    TokenService <|.. JwtTokenService
    ExternalTokenValidator <|.. XsuaaTokenValidator
    PasswordHasher <|.. Pbkdf2PasswordHasher
    TokenRevocationStore <|.. InMemoryTokenRevocation
    AuthService --> TokenService
    AuthService --> ExternalTokenValidator : optional
    AuthService --> PasswordHasher
    AuthService --> TokenRevocationStore
    AuthService --> "Repository~User~"
```

## 6. Sequenz – Anmeldung (lokal) und Datenzugriff

```mermaid
sequenceDiagram
    autonumber
    actor U as Benutzer
    participant UI as OpenUI5 (Login.controller, session.js)
    participant AC as AuthController
    participant AS as AuthService
    participant PH as Pbkdf2PasswordHasher
    participant TS as JwtTokenService
    participant OC as ODataController
    participant ES as EntityService!Product

    U->>UI: Benutzername + Kennwort
    UI->>AC: POST /odata/auth/login
    AC->>AS: login(user, pw)
    AS->>PH: verify(pw, hash)
    PH-->>AS: ok
    AS->>TS: issue(Principal, iat, exp)
    TS-->>AS: JWT (HS256, kid, jti)
    AS-->>AC: LoginResult
    AC-->>UI: 200 {access_token, expires_in, user}
    UI->>UI: sessionStorage["sme.token"], Refresh-Timer
    UI->>OC: GET /odata/v4/sme/Products (Authorization: Bearer JWT)
    OC->>AS: authenticate(token)
    AS->>TS: verify(token)
    AS->>AS: Sperrliste, Benutzer aktiv? Rolle aktualisieren
    AS-->>OC: Authentication(Principal)
    OC->>ES: list(Principal)
    ES-->>OC: Product[]
    OC-->>UI: 200 {value:[…]} ($filter/$orderby/$top angewandt)
```

## 7. Sequenz – Anlegen mit Regelprüfung

```mermaid
sequenceDiagram
    autonumber
    participant UI as List.controller (Dialog)
    participant OC as ODataController
    participant ES as EntityService!Usecase
    participant D as domain/validation
    participant RI as ReferenceIntegrity
    participant R as JournaledRepository!Usecase

    UI->>OC: POST /Usecases {Title, ProductIDs:[…]}
    OC->>OC: applyOData (unbekannte Eigenschaft → 400)
    OC->>ES: create(Principal, Usecase)
    ES->>ES: AccessPolicy.requireWrite (sonst 403)
    ES->>D: normalize + validate (ProductIDs leer → 400)
    ES->>ES: checkUnique (Titel doppelt → 409)
    ES->>RI: checkReferences (unbekanntes Produkt → 400)
    ES->>R: save (Journalzeile "P{…}" + flush)
    ES-->>OC: Usecase
    OC-->>UI: 201 + Location
    Note over UI,R: DELETE /Products('x') → RI.checkUnused → 409 „still used by Usecase …“
```

## 7a. Sequenz – Speichern auf der Festplatte

```mermaid
sequenceDiagram
    autonumber
    participant ES as EntityService!T
    participant R as JournaledRepository!T
    participant FS as Festplatte (dataDir, Set.jsonl)

    ES->>R: save(entity)
    R->>FS: append "P{record}\n" + flush
    R->>FS: fsync(fd)
    FS-->>R: auf Datenträger
    R->>R: In-Memory-Kopie aktualisieren
    R-->>ES: ok (erst jetzt Antwort an den Client)
    Note over R,FS: Start: Datei einlesen (P = put, D = delete), ggf. verdichten<br/>Ende: verdichten → .tmp schreiben, fsync, rename, fsync(Verzeichnis)
```

## 7b. Sequenz – Globale Suche und umgekehrte Navigation

```mermaid
sequenceDiagram
    autonumber
    actor U as Benutzer
    participant SV as Search.controller
    participant OC as ODataController
    participant SS as SearchService
    participant LC as List.controller

    U->>SV: „cloud linux“ (Lupe in der ShellBar)
    SV->>OC: GET Search(Query='cloud linux')?$top=100
    OC->>SS: search(Principal, query, 100)
    SS->>SS: alle EntityUseCases.list(); jedes Wort in einem Textfeld?<br/>Score: Name = Suchtext > beginnt mit > enthält > anderes Feld
    SS-->>OC: SearchHit[] (sortiert)
    OC-->>SV: [{EntitySet, ID, Label, Field, Snippet, Score}]
    U->>SV: Treffer „Datenbanken“ wählen
    SV->>LC: navTo manage/ProductGroups?id=…
    LC->>OC: GET ProductGroups('…')/Products
    OC-->>LC: Produkte der Gruppe → Abschnitt „Produkte (2)“ im Dialog
```

## 8. Sequenz – SAP BTP (XSUAA über Approuter)

```mermaid
sequenceDiagram
    autonumber
    actor U as Benutzer
    participant AR as Approuter
    participant UAA as XSUAA
    participant UI as OpenUI5
    participant AS as AuthService
    participant XV as XsuaaTokenValidator

    U->>AR: GET /
    AR->>UAA: OAuth2 Authorization Code
    UAA-->>AR: XSUAA-JWT (RS256, scopes)
    AR-->>UI: index.html (Session-Cookie)
    UI->>AR: GET /odata/auth/me (ohne eigenes Token)
    AR->>AS: + Authorization: Bearer XSUAA-JWT
    AS->>AS: eigenes HS256? nein
    AS->>XV: validate(token)
    XV-->>AS: ExternalIdentity(scopes: Editor)
    AS-->>UI: Sitzung (authMethod xsuaa, Rolle editor)
```

## 9. Zustände

### Sitzung im Frontend

```mermaid
stateDiagram-v2
    [*] --> Prüfen: Start (restore)
    Prüfen --> Angemeldet: gespeichertes JWT gültig / Approuter-Sitzung
    Prüfen --> Abgemeldet: kein gültiges Token
    Abgemeldet --> Angemeldet: login()
    Angemeldet --> Angemeldet: refresh() (aktiv, 5 min vor exp)
    Angemeldet --> Abgemeldet: logout() / 401 / Leerlauf bis exp
```

### Projekt und Maßnahme

```mermaid
stateDiagram-v2
    state Projekt {
        [*] --> planned
        planned --> active
        active --> onHold
        onHold --> active
        active --> completed
        planned --> cancelled
        active --> cancelled
    }
    state Maßnahme {
        [*] --> open
        open --> inProgress
        inProgress --> done
        open --> cancelled
        inProgress --> cancelled
    }
```

Die Übergänge sind fachlich empfohlen; das Backend erzwingt derzeit nur gültige Werte, keine Übergangsreihenfolge.

## 10. Frontend-Struktur

```mermaid
flowchart LR
    C[Component.js] --> S[model/session.js<br/>JWT, Refresh, 401]
    C --> R[Router: login · home · manage/:entity?id,q · search?q · help?topic]
    R --> LV[Login.view] --> LC[Login.controller]
    R --> HV[Home.view<br/>Kacheln + $count] --> HC[Home.controller]
    R --> TV[List.view] --> TC[List.controller<br/>Tabelle + Dialog generisch,<br/>verknüpfte Einträge, Kurzhilfe]
    R --> SV[Search.view] --> SC[Search.controller<br/>Search Query, gruppiert]
    R --> PV[Help.view] --> PC[Help.controller<br/>Themen + je Entität, filterbar]
    TC & PC --> E[model/entities.js<br/>Felder, Spalten, Lookups,<br/>related, helpHtml]
    AV[App.view<br/>ShellBar: Suche, Hilfe, Benutzer-Menü] --> AC[App.controller<br/>Abmelden, Kennwort ändern]
    LC & HC & TC & SC & AC --> B[BaseController.api] --> S
```
