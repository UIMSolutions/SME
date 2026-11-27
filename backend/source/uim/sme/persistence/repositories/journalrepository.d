/// Disk repository: every entity type is stored in its own file `<dataDir>/<EntitySet>.jsonl`
/// on the hard disk. The file is an append-only journal (one line per change: `P<record>` = put,
/// `D<id>` = delete). A change is written and - with `sync` (default) - forced to the disk with
/// fsync before the call returns, so an acknowledged change survives a crash or power loss.
/// Reads are served from an in-memory copy that is rebuilt from the file at startup. The file is
/// compacted (one line per live entity, written to a temp file, fsynced, atomically renamed) at
/// startup when it has grown much larger than the live data, and on a clean shutdown.
module uim.sme.persistence.repositories.journalrepository;

import core.sync.mutex : Mutex;
import std.file : exists, mkdirRecurse, rename;
import std.path : buildPath;
import std.stdio : File;
import core.sys.posix.fcntl : open, O_RDONLY;
import core.sys.posix.unistd : close_ = close, fsync;
import std.string : toStringz;
import std.path : dirName;
import vibe.core.log : logWarn;
import vibe.data.json;
import uim.sme.persistence.mappers.recordmapper;
import uim.sme.ports.repositories;

final class JournaledRepository(T) : Repository!T
{
    private T[string] items;
    private string[] order; // insertion order of ids (stable listing)
    private Mutex lock;
    private string path;
    private File journal;
    private bool sync;
    private size_t lines; // lines in the journal file (for compaction)

    this(string dir, string name = T.entitySet, bool sync = true)
    {
        this.sync = sync;
        lock = new Mutex;
        mkdirRecurse(dir);
        path = buildPath(dir, name ~ ".jsonl");
        if (exists(path))
            foreach (line; File(path, "r").byLine)
            {
                lines++;
                if (line.length < 2) continue;
                try
                {
                    if (line[0] == 'P') putMem(fromRecord!T(parseJsonString(line[1 .. $].idup)));
                    else if (line[0] == 'D') dropMem(line[1 .. $].idup);
                }
                catch (Exception e) logWarn("%s: skipped unreadable journal line %s (%s)", path, lines, e.msg);
            }
        if (lines > items.length * 2 + 100) compact();
        journal = File(path, "ab");
        syncDir(dir); // make the (possibly new) file entry itself durable
    }

    T[] all()
    {
        lock.lock();
        scope (exit) lock.unlock();
        T[] r;
        r.reserve(items.length);
        foreach (id; order) r ~= items[id];
        return r;
    }

    size_t count()
    {
        lock.lock();
        scope (exit) lock.unlock();
        return items.length;
    }

    bool find(string id, out T entity)
    {
        lock.lock();
        scope (exit) lock.unlock();
        if (auto p = id in items) { entity = *p; return true; }
        return false;
    }

    void save(T entity)
    {
        auto line = "P" ~ toRecord(entity).toString();
        lock.lock();
        scope (exit) lock.unlock();
        append(line);
        putMem(entity);
    }

    bool remove(string id)
    {
        lock.lock();
        scope (exit) lock.unlock();
        if (id !in items) return false;
        append("D" ~ id);
        dropMem(id);
        return true;
    }

    /// Path of the file on disk.
    string file() const { return path; }

    /// Compacts the file and closes it (call on shutdown).
    void close()
    {
        lock.lock();
        scope (exit) lock.unlock();
        if (!journal.isOpen) return;
        journal.close();
        if (lines > items.length) compact();
    }

    private void append(string line)
    {
        journal.writeln(line);
        journal.flush();
        if (sync) fsync(journal.fileno);
        lines++;
    }

    private void putMem(T e)
    {
        if (e.id !in items) order ~= e.id;
        items[e.id] = e;
    }

    private void dropMem(string id)
    {
        if (id !in items) return;
        items.remove(id);
        foreach (i, x; order)
            if (x == id) { order = order[0 .. i] ~ order[i + 1 .. $]; break; }
    }

    private void compact()
    {
        auto tmp = path ~ ".tmp";
        {
            auto f = File(tmp, "w");
            foreach (id; order) f.writeln("P", toRecord(items[id]).toString());
            f.flush();
            fsync(f.fileno);
        }
        rename(tmp, path);
        syncDir(dirName(path));
        lines = items.length;
    }

    /// fsync on the directory so that a create/rename is durable as well (POSIX).
    private static void syncDir(string dir)
    {
        auto fd = open(dir.toStringz, O_RDONLY);
        if (fd < 0) return;
        fsync(fd);
        close_(fd);
    }
}

unittest
{
    import std.file : rmdirRecurse, tempDir;
    import std.uuid : randomUUID;
    import uim.sme.domain;
    auto dir = buildPath(tempDir, "sme-repo-" ~ randomUUID().toString());
    scope (exit) rmdirRecurse(dir);
    {
        auto r = new JournaledRepository!Theme(dir);
        Theme a, b;
        a.id = "a"; a.name = "Cloud";
        b.id = "b"; b.name = "AI";
        r.save(a); r.save(b);
        a.name = "Cloud Computing";
        r.save(a);
        assert(r.remove("b") && !r.remove("b"));
        r.close();
    }
    import std.file : readText;
    import std.algorithm.searching : count;
    auto again = new JournaledRepository!Theme(dir);
    Theme t;
    assert(again.count == 1 && again.find("a", t) && t.name == "Cloud Computing");
    again.close();
    assert(readText(buildPath(dir, "Themes.jsonl")).count('\n') == 1); // compacted on close
}
