/// Entry point: load configuration, compose the application, start the HTTP listener.
module app;

import vibe.core.core : runApplication;
import vibe.core.log;
import vibe.http.server : listenHTTP;
import uim.sme.composition;
import uim.sme.infrastructure.configuration;
import uim.sme.infrastructure.logging.logging;

int main(string[] args)
{
    auto config = loadConfig();
    configureLogging(config.logLevel);
    auto app = new Application(config);
    scope (exit) app.shutdown();
    app.bootstrap();
    listenHTTP(app.serverSettings(), app.router());
    import std.path : absolutePath;
    logInfo("SME backend on http://%s:%s (auth mode %s)", config.bind, config.port, config.effectiveAuthMode);
    logInfo("Data stored on disk in %s (*.jsonl, fsync %s)", absolutePath(config.dataDir),
        config.syncWrites ? "on" : "off");
    return runApplication(&args);
}
