/// Business status, priority and kind values (enum value == member name, so they round-trip as strings).
module uim.sme.domain.enumerations.status;

enum ProjectStatus : string
{
    planned = "planned",
    active = "active",
    onHold = "onHold",
    completed = "completed",
    cancelled = "cancelled"
}

/// Status of measures (Maßnahmen) and work packages (Arbeitspakete).
enum WorkStatus : string
{
    open = "open",
    inProgress = "inProgress",
    done = "done",
    cancelled = "cancelled"
}

alias MassnahmeStatus = WorkStatus;

enum Priority : string
{
    low = "low",
    medium = "medium",
    high = "high"
}

/// Lifecycle of an idea.
enum IdeaStatus : string
{
    submitted = "submitted",
    evaluating = "evaluating",
    accepted = "accepted",
    rejected = "rejected",
    implemented = "implemented"
}

/// Lifecycle of a solution.
enum SolutionStatus : string
{
    draft = "draft",
    approved = "approved",
    inUse = "inUse",
    retired = "retired"
}

/// Kind of a solution building block.
enum BausteinKind : string
{
    component = "component",
    service = "service",
    integration = "integration",
    data = "data",
    process = "process"
}

/// true for states that need no further work.
bool isClosed(E)(E s)
{
    static if (is(E == WorkStatus)) return s == WorkStatus.done || s == WorkStatus.cancelled;
    else static if (is(E == ProjectStatus)) return s == ProjectStatus.completed || s == ProjectStatus.cancelled;
    else return false;
}
