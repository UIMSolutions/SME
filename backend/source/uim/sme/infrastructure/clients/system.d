/// System adapters for time and ids.
module uim.sme.infrastructure.clients.system;

import std.datetime.systime : Clock, SysTime;
import std.uuid : randomUUID;
import uim.sme.ports.services;

final class UtcClock : TimeSource
{
    SysTime now() { return Clock.currTime.toUTC(); }
}

final class UuidGenerator : IdGenerator
{
    string newId() { return randomUUID().toString(); }
}
