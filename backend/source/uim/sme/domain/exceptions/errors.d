/// Business exceptions. Adapters map them to protocol status codes (see presentation.http.security).
module uim.sme.domain.exceptions.errors;

class DomainException : Exception
{
    this(string msg, string file = __FILE__, size_t line = __LINE__) { super(msg, file, line); }
}

/// Input violates a business rule (HTTP 400).
class ValidationException : DomainException
{
    string field; /// OData property name, "" if not field-specific
    this(string msg, string field = "", string file = __FILE__, size_t line = __LINE__)
    {
        super(msg, file, line);
        this.field = field;
    }
}

/// Missing, invalid or expired credentials (HTTP 401).
class UnauthorizedException : DomainException
{
    this(string msg, string file = __FILE__, size_t line = __LINE__) { super(msg, file, line); }
}

/// Authenticated but not allowed (HTTP 403).
class ForbiddenException : DomainException
{
    this(string msg, string file = __FILE__, size_t line = __LINE__) { super(msg, file, line); }
}

/// The addressed entity does not exist (HTTP 404).
class NotFoundException : DomainException
{
    this(string msg, string file = __FILE__, size_t line = __LINE__) { super(msg, file, line); }
}

/// The change conflicts with existing data, e.g. a duplicate or a still referenced entity (HTTP 409).
class ConflictException : DomainException
{
    this(string msg, string file = __FILE__, size_t line = __LINE__) { super(msg, file, line); }
}
