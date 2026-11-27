/// CSV (RFC 4180) reading and writing. Output uses ";" (Excel in German locales) and a UTF-8 BOM;
/// input detects ";" or "," from the header line and accepts a BOM, CRLF and quoted fields with
/// embedded separators, quotes and line breaks.
module uim.sme.infrastructure.serialization.csv;

import std.array : appender, replace;
import std.algorithm.searching : canFind, count;

enum string utf8Bom = "\xEF\xBB\xBF";

string toCsv(const string[] header, const string[][] rows, char sep = ';')
{
    auto o = appender!string;
    o ~= utf8Bom;
    void line(const string[] cells)
    {
        foreach (i, c; cells)
        {
            if (i) o ~= sep;
            o ~= quote(c, sep);
        }
        o ~= "\r\n";
    }
    line(header);
    foreach (r; rows) line(r);
    return o[];
}

string quote(string s, char sep)
{
    // leading = + - @ would be evaluated as formula by spreadsheets: neutralise (CSV injection)
    if (s.length && (s[0] == '=' || s[0] == '+' || s[0] == '-' || s[0] == '@') && !isNumber(s)) s = "'" ~ s;
    if (s.canFind(sep) || s.canFind('"') || s.canFind('\n') || s.canFind('\r'))
        return `"` ~ s.replace(`"`, `""`) ~ `"`;
    return s;
}

private bool isNumber(string s)
{
    import std.conv : to;
    try { s.to!double; return true; }
    catch (Exception) return false;
}

/// Parses CSV text into rows of cells (first row = header).
string[][] parseCsv(string text)
{
    if (text.length >= 3 && text[0 .. 3] == utf8Bom) text = text[3 .. $];
    // separator: whichever of ; and , occurs more often in the first line
    size_t eol = 0;
    while (eol < text.length && text[eol] != '\n') eol++;
    auto first = text[0 .. eol];
    char sep = first.count(';') >= first.count(',') ? ';' : ',';

    string[][] rows;
    string[] row;
    auto cell = appender!string;
    bool inQuotes, any;
    for (size_t i = 0; i < text.length; i++)
    {
        char ch = text[i];
        if (inQuotes)
        {
            if (ch == '"')
            {
                if (i + 1 < text.length && text[i + 1] == '"') { cell ~= '"'; i++; }
                else inQuotes = false;
            }
            else cell ~= ch;
            continue;
        }
        if (ch == '"') { inQuotes = true; any = true; }
        else if (ch == sep) { row ~= cell[].idup; cell = appender!string; any = true; }
        else if (ch == '\r') {}
        else if (ch == '\n')
        {
            row ~= cell[].idup;
            cell = appender!string;
            if (row.length > 1 || row[0].length) rows ~= row;
            row = null;
            any = false;
        }
        else { cell ~= ch; any = true; }
    }
    if (any || cell[].length) { row ~= cell[].idup; rows ~= row; }
    return rows;
}

unittest
{
    auto s = toCsv(["ID", "Name"], [["1", "A;B"], ["2", `Say "hi"`], ["3", "line\nbreak"], ["4", "=1+1"]]);
    auto rows = parseCsv(s);
    assert(rows.length == 5);
    assert(rows[1] == ["1", "A;B"] && rows[2] == ["2", `Say "hi"`] && rows[3] == ["3", "line\nbreak"]);
    assert(rows[4][1] == "'=1+1");
    assert(parseCsv("a,b\r\n1,2\r\n") == [["a", "b"], ["1", "2"]]);
    assert(parseCsv("a;b\n1;\n") == [["a", "b"], ["1", ""]]);
}
