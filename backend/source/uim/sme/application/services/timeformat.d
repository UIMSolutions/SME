module uim.sme.application.services.timeformat;

import std.datetime.date : DateTime;
import uim.sme.ports.services : TimeSource;

/// "2026-11-27T10:15:00Z" (UTC, second precision).
string isoNow(TimeSource clock)
{
    return (cast(DateTime) clock.now().toUTC()).toISOExtString() ~ "Z";
}
