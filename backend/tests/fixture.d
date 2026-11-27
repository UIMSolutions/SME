/// Wires the real application on a temporary data directory (fast password hashing).
module fixture;

import std.file : rmdirRecurse, tempDir, exists;
import std.path : buildPath;
import std.uuid : randomUUID;
import uim.sme.composition;
import uim.sme.infrastructure.configuration;

struct Fixture
{
    string dir;
    Application app;

    static Fixture make(bool demo = false)
    {
        Fixture f;
        f.dir = buildPath(tempDir, "sme-test-" ~ randomUUID().toString());
        AppConfig c;
        c.dataDir = f.dir;
        c.auth.jwtSecret = "test-secret-test-secret-test-secret!";
        c.auth.passwordIterations = 1000;
        c.bootstrap.adminPassword = "admin-password-123";
        c.bootstrap.seedDemoData = demo;
        f.app = new Application(c);
        f.app.bootstrap();
        return f;
    }

    void dispose()
    {
        app.shutdown();
        if (exists(dir)) rmdirRecurse(dir);
    }
}
