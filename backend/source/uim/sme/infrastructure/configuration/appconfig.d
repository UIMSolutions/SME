/// Type-safe configuration. Precedence: config/default.json -> environment -> VCAP_SERVICES.
module uim.sme.infrastructure.configuration.appconfig;

struct AuthConfig
{
    /// "local" (password login + own JWT), "xsuaa" (approuter only) or "hybrid" (both).
    /// Empty: "hybrid" if an XSUAA binding is present, else "local".
    string mode;
    string jwtSecret;            /// HS256 key, >= 32 bytes; empty = random per process (dev only)
    string[] jwtPreviousSecrets; /// still accepted for verification (key rotation)
    string issuer = "sme";
    string audience = "sme-api";
    long tokenTtlMinutes = 480;
    long leewaySeconds = 30;
    uint passwordIterations = 210_000;
    string xsappname;            /// from the xsuaa binding
    string verificationKey;      /// PEM public key from the xsuaa binding
}

struct BootstrapConfig
{
    string adminUser = "admin";
    string adminPassword;        /// empty = generate one and log it once
    bool seedDemoData = true;    /// fill an empty database with sample data
}

struct AppConfig
{
    ushort port = 8080;
    string bind = "0.0.0.0";
    string corsOrigin;           /// e.g. http://localhost:8081 for `ui5 serve`; empty = no CORS
    string frontendDir;          /// serve the OpenUI5 app from here (standalone mode); empty = off
    string dataDir = "./data";   /// directory on disk with one <EntitySet>.jsonl file per entity type
    bool syncWrites = true;      /// fsync every change to the disk before acknowledging it
    string logLevel = "info";
    AuthConfig auth;
    BootstrapConfig bootstrap;

    string effectiveAuthMode() const
    {
        if (auth.mode.length) return auth.mode;
        return auth.verificationKey.length ? "hybrid" : "local";
    }

    bool localLoginEnabled() const { return effectiveAuthMode != "xsuaa"; }
    bool xsuaaEnabled() const { return effectiveAuthMode != "local" && auth.verificationKey.length > 0; }
}
