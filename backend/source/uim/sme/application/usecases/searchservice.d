/// Global search over all master data: every search term must occur in one of the entity's
/// text fields. Ranking: label equals the query > label starts with it > label contains it >
/// other fields. Pure application logic on top of the entity use cases.
module uim.sme.application.usecases.searchservice;

import std.algorithm.iteration : filter, map, splitter;
import std.algorithm.searching : canFind, startsWith;
import std.algorithm.sorting : sort;
import std.array : array;
import std.string : indexOf, strip, toLower;
import std.traits : hasUDA;
import std.uni : asLowerCase;
import uim.sme.application.dtos;
import uim.sme.application.services.accesspolicy;
import uim.sme.domain;
import uim.sme.ports.usecases;

final class SearchService : SearchUseCases
{
    private Catalog catalog;

    this(Catalog catalog) { this.catalog = catalog; }

    SearchHit[] search(Principal who, string query, size_t top)
    {
        AccessPolicy.requireRead(who);
        auto q = query.strip.toLower;
        if (q.length < 2) throw new ValidationException("Please enter at least 2 characters", "Query");
        if (q.length > 200) throw new ValidationException("The search query is too long", "Query");
        auto terms = q.splitter(' ').filter!(t => t.length > 0).array;

        SearchHit[] hits;
        static foreach (i, _; Catalog.tupleof)
            foreach (e; catalog.tupleof[i].list(who))
            {
                SearchHit h;
                if (matchEntity(e, q, terms, h)) hits ~= h;
            }
        hits.sort!((a, b) => a.score != b.score ? a.score > b.score : a.label.toLower < b.label.toLower);
        return hits.length > top ? hits[0 .. top] : hits;
    }
}

/// Builds a hit if every term occurs in a text field of `e`.
bool matchEntity(T)(const ref T e, string q, string[] terms, out SearchHit h)
{
    auto label = labelOf(e);
    auto lowLabel = label.toLower;
    string[] texts = [lowLabel];
    string[] props = [""];
    string[] originals = [label];
    static foreach (i, F; typeof(T.tupleof))
        static if (is(F == string) && !hasUDA!(T.tupleof[i], Ref) && !hasUDA!(T.tupleof[i], ReadOnly)
                && !hasUDA!(T.tupleof[i], Internal))
        {
            if (e.tupleof[i].length && e.tupleof[i] != label) // the label is matched separately
            {
                texts ~= e.tupleof[i].toLower;
                props ~= odataName(__traits(identifier, T.tupleof[i]));
                originals ~= e.tupleof[i];
            }
        }
    foreach (t; terms)
        if (!texts.canFind!(x => x.canFind(t))) return false;

    h.entitySet = T.entitySet;
    h.entityType = T.entityType;
    h.id = e.id;
    h.label = label;
    h.score = lowLabel == q ? 100 : lowLabel.startsWith(q) ? 60 : lowLabel.canFind(q) ? 40 : 0;
    foreach (t; terms) if (lowLabel.canFind(t)) h.score += 5;
    // snippet: first non-label field that contains the first term
    foreach (k; 1 .. texts.length)
    {
        auto pos = texts[k].indexOf(terms[0]);
        if (pos < 0) continue;
        if (!h.score) h.score = 10;
        h.field = props[k];
        h.snippet = excerpt(originals[k], pos, terms[0].length);
        break;
    }
    return true;
}

/// ±50 characters around a match, cut at word boundaries where possible.
string excerpt(string text, size_t pos, size_t len)
{
    enum radius = 50;
    size_t from = pos > radius ? pos - radius : 0;
    size_t to = pos + len + radius < text.length ? pos + len + radius : text.length;
    while (from > 0 && text[from] != ' ' && pos - from < radius + 15) from--;
    while (to < text.length && text[to] != ' ' && to - pos < radius + len + 15) to++;
    // keep UTF-8 sequences intact
    while (from > 0 && (text[from] & 0xC0) == 0x80) from--;
    while (to < text.length && (text[to] & 0xC0) == 0x80) to++;
    import std.string : strip;
    return (from > 0 ? "…" : "") ~ text[from .. to].strip ~ (to < text.length ? "…" : "");
}

unittest
{
    Product p;
    p.id = "1";
    p.name = "PostgreSQL";
    p.description = "Relationale Open-Source-Datenbank mit sehr guter Unterstützung für JSON und Volltextsuche";
    SearchHit h;
    assert(matchEntity(p, "postgres", ["postgres"], h) && h.score >= 60 && h.field == "");
    assert(matchEntity(p, "json datenbank", ["json", "datenbank"], h) && h.field == "Description");
    assert(h.snippet.canFind("JSON"));
    assert(!matchEntity(p, "oracle", ["oracle"], h));
    Expert x;
    x.firstName = "Ada";
    x.lastName = "Lovelace";
    x.themeIds = ["t"];
    assert(matchEntity(x, "ada love", ["ada", "love"], h) && h.label == "Ada Lovelace");
}
