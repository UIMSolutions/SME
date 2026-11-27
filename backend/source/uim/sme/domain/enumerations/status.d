/// Business status and priority values (enum value == member name, so they round-trip as strings).
module uim.sme.domain.enumerations.status;

enum ProjectStatus : string
{
    planned = "planned",
    active = "active",
    onHold = "onHold",
    completed = "completed",
    cancelled = "cancelled"
}

enum MassnahmeStatus : string
{
    open = "open",
    inProgress = "inProgress",
    done = "done",
    cancelled = "cancelled"
}

enum Priority : string
{
    low = "low",
    medium = "medium",
    high = "high"
}
