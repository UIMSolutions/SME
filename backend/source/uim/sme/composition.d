/// Composition root: the only place that knows every adapter and wires them to the ports.
module uim.sme.composition;

import std.algorithm.iteration : map;
import std.array : array;
import std.file : exists;
import vibe.core.log;
import vibe.http.fileserver : HTTPFileServerSettings, serveStaticFiles;
import vibe.http.router : URLRouter;
import vibe.http.server;
import uim.sme.application.services.demodata;
import uim.sme.application.services.referenceintegrity;
import uim.sme.application.usecases.authservice;
import uim.sme.application.usecases.entityservice;
import uim.sme.application.usecases.searchservice;
import uim.sme.application.usecases.analyticsservice;
import uim.sme.application.usecases.datatransferservice;
import uim.sme.domain;
import uim.sme.infrastructure.clients.system;
import uim.sme.infrastructure.configuration;
import uim.sme.infrastructure.security;
import uim.sme.persistence.repositories.journalrepository;
import uim.sme.persistence.storages.tokenrevocation;
import uim.sme.ports;
import uim.sme.presentation.http.authcontroller;
import uim.sme.presentation.http.healthcontroller;
import uim.sme.presentation.http.analyticscontroller;
import uim.sme.presentation.http.datatransfercontroller;
import uim.sme.presentation.odata.controller;

final class Application
{
    AppConfig config;
    AuthService auth;
    Catalog catalog;
    SearchService search;
    AnalyticsService analytics;
    DataTransferService transfer;
    private ODataController odata;
    private void delegate()[] closers;

    this(AppConfig config)
    {
        this.config = config;
        auto ids = new UuidGenerator;
        auto clock = new UtcClock;
        auto integrity = new ReferenceIntegrity;

        // one repository + generic interactor per entity type; registers it with the integrity guard
        EntityService!T wire(T)()
        {
            auto repo = new JournaledRepository!T(config.dataDir, T.entitySet, config.syncWrites);
            closers ~= &repo.close;
            return new EntityService!T(repo, integrity, ids, clock);
        }
        static foreach (i, T; CatalogEntities)
            catalog.tupleof[i] = wire!T;

        // --- security
        immutable(ubyte)[][] secrets;
        if (config.auth.jwtSecret.length)
        {
            if (config.auth.jwtSecret.length < 32) logWarn("SME_JWT_SECRET is shorter than 32 bytes");
            secrets ~= cast(immutable(ubyte)[]) config.auth.jwtSecret;
        }
        else
        {
            logWarn("No SME_JWT_SECRET configured: using a random key, tokens become invalid on restart");
            secrets ~= secureRandom(32).idup;
        }
        foreach (s; config.auth.jwtPreviousSecrets) secrets ~= cast(immutable(ubyte)[]) s;
        auto tokens = new JwtTokenService(secrets, config.auth.issuer, config.auth.audience, clock,
            config.auth.leewaySeconds);
        ExternalTokenValidator xsuaa = config.xsuaaEnabled
            ? new XsuaaTokenValidator(config.auth.xsappname, config.auth.verificationKey, clock) : null;
        auto users = new JournaledRepository!User(config.dataDir, User.entitySet, config.syncWrites);
        closers ~= &users.close;
        auth = new AuthService(users, new Pbkdf2PasswordHasher(config.auth.passwordIterations), tokens,
            new InMemoryTokenRevocation, xsuaa, ids, clock,
            AuthSettings(config.localLoginEnabled, config.auth.tokenTtlMinutes * 60));

        // --- OData adapter
        search = new SearchService(catalog);
        analytics = new AnalyticsService(catalog, clock);
        transfer = new DataTransferService(catalog, ids);
        odata = new ODataController(auth, search, config.corsOrigin);
        static foreach (i, _; Catalog.tupleof)
            odata.addSet(catalog.tupleof[i]);
    }

    /// Initial administrator and optional demo data.
    void bootstrap()
    {
        if (config.localLoginEnabled)
        {
            auto pw = config.bootstrap.adminPassword;
            bool generated = !pw.length;
            if (generated) pw = randomToken(12);
            if (auth.bootstrapAdmin(config.bootstrap.adminUser, pw) && generated)
                logInfo("*** Initial password for '%s': %s  (set SME_ADMIN_PASSWORD to choose one) ***",
                    config.bootstrap.adminUser, pw);
        }
        if (config.bootstrap.seedDemoData && seedDemoData(catalog)) logInfo("Demo data created");
    }

    URLRouter router()
    {
        auto r = new URLRouter;
        new HealthController().register(r);
        new AuthController(auth, config.localLoginEnabled, config.xsuaaEnabled, config.corsOrigin).register(r);
        odata.register(r);
        new AnalyticsController(auth, analytics, config.corsOrigin).register(r);
        new DataTransferController(auth, transfer, config.corsOrigin).register(r);
        if (config.frontendDir.length && exists(config.frontendDir))
        {
            auto fs = new HTTPFileServerSettings;
            fs.maxAge = 0.seconds;
            r.get("*", serveStaticFiles(config.frontendDir, fs));
            logInfo("Serving the Fiori app from %s", config.frontendDir);
        }
        return r;
    }

    HTTPServerSettings serverSettings()
    {
        auto s = new HTTPServerSettings;
        s.port = config.port;
        s.bindAddresses = [config.bind];
        s.maxRequestSize = DataTransferController.maxImportBytes + 1024 * 1024; // imports
        s.serverString = "sme";
        return s;
    }

    void shutdown()
    {
        foreach (c; closers) c();
    }
}

import core.time : seconds;
