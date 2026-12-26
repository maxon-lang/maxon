"""Runs independent tar readers on every archive of the tar spec and compares them with the stated answers.

    /usr/bin/python3.12 readers_tar.py            writes readers-tar.md beside this file

Readers: Python tarfile, Go archive/tar, GNU tar, libarchive (the library behind bsdtar, called directly, so that
every field and the contents are seen exactly), BusyBox tar, 7-Zip. Nothing is extracted to disk: GNU tar and BusyBox
write contents to a pipe, in an empty directory that is checked to be empty afterwards.
"""
import ctypes, hashlib, io, json, os, re, subprocess, sys, tarfile, tempfile
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
SCRATCH = os.environ["S"]  # a work directory; readers-tar.md says what it holds
WORK = os.path.join(SCRATCH, "tar-work")
LIBARCHIVE = os.path.join(SCRATCH, "sources/plain-libarchive/x/usr/lib/x86_64-linux-gnu")
NAMES = ["python", "go", "gnutar", "libarchive", "busybox", "7zip"]

KIND = {b"0": "File", b"\0": "File", b"7": "File", b"1": "HardLink", b"2": "Symlink", b"3": "CharDevice",
        b"4": "BlockDevice", b"5": "Directory", b"6": "Fifo"}


def seconds(sec, nsec):
    """sec + nsec/1e9 (0 <= nsec) as canonical decimal text."""
    total = sec * 10**9 + nsec
    sign, total = ("-", -total) if total < 0 else ("", total)
    text = "%d.%09d" % divmod(total, 10**9)
    return sign + text.rstrip("0").rstrip(".")


# ---- Python ---------------------------------------------------------------------------------------------------------

def read_python(archive):
    """tarfile's own header reader, driven one header at a time: TarFile.next hides an error after the first entry."""
    entries, error, end = [], None, None
    tar = tarfile.TarFile.__new__(tarfile.TarFile)
    f = io.BytesIO(archive)
    tar.fileobj, tar.mode, tar.offset, tar.pax_headers = f, "r", 0, {}
    tar.encoding, tar.errors, tar.debug, tar.name = "utf-8", "surrogateescape", 0, None
    tar.dereference, tar.ignore_zeros, tar.tarinfo = False, False, tarfile.TarInfo
    raw = lambda s: s.encode("utf-8", "surrogateescape")
    while True:
        try:
            f.seek(tar.offset)
            t = tarfile.TarInfo.fromtarfile(tar)
        except tarfile.EOFHeaderError:
            end = "zero"
            break
        except tarfile.EmptyHeaderError:
            end = "none"
            break
        except Exception as e:
            error = "%s: %s" % (type(e).__name__, e)
            break
        if t.isreg() or t.type not in tarfile.SUPPORTED_TYPES:
            if t.issparse():
                content = b""
            else:
                f.seek(t.offset_data)
                content = f.read(min(max(t.size, 0), len(archive)))
                if len(content) != t.size or len(archive) < tar.offset:
                    error = "content: unexpected end of data"
                    break
        else:
            content = None
        e = {"name": raw(t.name), "kind": KIND.get(t.type, "File"), "mode": t.mode, "uid": t.uid,
             "gid": t.gid, "uname": raw(t.uname), "gname": raw(t.gname), "strips": True}
        if t.type in (b"1", b"2"):
            e["link"] = raw(t.linkname)
        if t.type in (b"3", b"4"):
            e["dev"] = (t.devmajor, t.devminor)
        if isinstance(t.mtime, int):
            e["mtime"] = str(t.mtime)
        else:
            e["mtime_float"] = t.mtime
        if content is not None:
            e["content"] = content
        entries.append(e)
    return {"entries": entries, "error": error, "end": end}


# ---- Go -------------------------------------------------------------------------------------------------------------

def go_answers(lines):
    exe = os.path.join(WORK, "readtar")
    env = dict(os.environ, GOCACHE=os.path.join(WORK, "gocache"), GO111MODULE="off", GOFLAGS="", GOTOOLCHAIN="local")
    subprocess.run(["/usr/local/go/bin/go", "build", "-o", exe, os.path.join(HERE, "readtar/main.go")], check=True, env=env)
    out = subprocess.run([exe], input="".join(l + "\n" for l in lines).encode(), stdout=subprocess.PIPE, check=True).stdout
    return [json.loads(line) for line in out.splitlines()]


def read_go(archives):
    results = []
    for a in go_answers([a.hex() for a in archives]):
        entries = []
        for h in a["entries"]:
            t = bytes([h["type"]])
            if t == b"g":
                continue            # Go hands a global header to its caller and applies nothing of it
            kind = KIND.get(t, "File")
            e = {"name": bytes.fromhex(h["name_hex"]), "kind": kind, "mode": h["mode"], "uid": h["uid"], "gid": h["gid"],
                 "uname": bytes.fromhex(h["uname_hex"]), "gname": bytes.fromhex(h["gname_hex"]),
                 "mtime": seconds(h["sec"], h["nsec"])}
            if kind in ("HardLink", "Symlink"):
                e["link"] = bytes.fromhex(h["link_hex"])
            if kind in ("CharDevice", "BlockDevice"):
                e["dev"] = (h["major"], h["minor"])
            if kind == "File":
                e["content"] = bytes.fromhex(h["content_hex"])
            entries.append(e)
        results.append({"entries": entries, "error": a["error"] or None})
    return results


# ---- the programs ---------------------------------------------------------------------------------------------------

def run(args, stdin=None):
    with tempfile.TemporaryDirectory(dir=WORK) as cwd:
        p = subprocess.run(args, cwd=cwd, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                           env={"LC_ALL": "C", "TZ": "UTC", "PATH": "/usr/bin:/bin"}, timeout=60)
        if os.listdir(cwd):
            raise SystemExit("%s wrote to the disk" % args[0])
    return p.returncode, p.stdout, p.stderr.decode("latin-1").strip()


LETTER = {"-": "File", "h": "HardLink", "l": "Symlink", "c": "CharDevice", "b": "BlockDevice", "d": "Directory",
          "p": "Fifo", "C": "File"}
GNU_LINE = re.compile(rb'(.)(.{9})[+.@]? (.*?)/(.*?) +(\d+(?:,\d+)?) (-?\d+(?:\.\d+)?|\d{4,}-\d\d-\d\d \d\d:\d\d:\d\d(?:\.\d+)?) +'
                      rb'("(?:[^"\\]|\\.)*")(?: (->|link to|unknown file type) (.*))?$')


def unquote(b):
    """A name GNU tar wrote with --quoting-style=c."""
    simple = {97: 7, 98: 8, 116: 9, 110: 10, 118: 11, 102: 12, 114: 13}
    def one(m):
        s = m.group(1)
        return bytes([int(s, 8)]) if s[0] in b"01234567" else bytes([simple.get(s[0], s[0])])
    return re.sub(rb"\\([0-7]{3}|.)", one, b[1:-1])


def permissions(text):
    mode = 0
    for i, c in enumerate(text.decode()):
        bit = 0o400 >> i
        if c in "rwx" or c in "st":
            mode |= bit
        if c in "sStT":
            mode |= {2: 0o4000, 5: 0o2000, 8: 0o1000}[i]
    return mode


def clock(text):
    text = text.decode()
    if " " not in text:
        return text
    import calendar
    date, _, frac = text.partition(".")
    y, mo, d, h, mi, s = map(int, re.split("[- :]", date))
    return seconds(calendar.timegm((y, mo, d, h, mi, s)), int((frac + "0" * 9)[:9] or 0))


def read_gnutar(path):
    code, out, err = run(["/usr/bin/tar", "-tvvf", path, "--numeric-owner", "--full-time", "--quoting-style=c"])
    _, named, _ = run(["/usr/bin/tar", "-tvvf", path, "--full-time", "--quoting-style=c"])
    entries = []
    for line, line2 in zip(out.splitlines(), named.splitlines()):
        if line.startswith(b"V") and line.endswith(b"--Volume Header--"):
            continue            # it says itself that this is a volume label, not a file
        m, n = GNU_LINE.match(line), GNU_LINE.match(line2)
        if not m:
            entries.append({"line": line.decode("latin-1")})
            continue
        kind = "File" if m[8] == b"unknown file type" else LETTER.get(m[1].decode(), "type " + m[1].decode())
        e = {"name": unquote(m[7]), "kind": kind, "mode": permissions(m[2]), "uid": int(m[3]), "gid": int(m[4])}
        if not (b"." in m[6] and m[6] < b"1970"):       # its listing shows the wrong second for these
            e["mtime"] = clock(m[6])
        for key, text in (("uname", n and n[3]), ("gname", n and n[4])):
            if text and not text.isdigit():
                e[key] = text
        if m[8] in (b"->", b"link to"):
            e["link"] = unquote(m[9])
        if b"," in m[5]:
            e["dev"] = tuple(map(int, m[5].split(b",")))
        elif kind == "File":
            e["size"] = int(m[5])
        entries.append(e)
    code2, data, err2 = run(["/usr/bin/tar", "-xPOf", path])       # -O: to the pipe only
    error = err or err2 or "exit code %d" % (code or code2) if code or code2 else None
    result = {"entries": entries, "error": error, "contents": data}
    if err or err2:
        result["warning"] = err or err2
    return result


def read_busybox(path):
    code, out, err = run(["/usr/bin/busybox", "tar", "-tvf", path])
    code2, data, err2 = run(["/usr/bin/busybox", "tar", "-xOf", path])
    entries = []
    for line in out.splitlines():
        m = re.match(rb"(.)(.{9}) (.*?)/(.*?) +(\d+(?:,\d+)?|-?\d+) (\S+ \S+) (.*?)(?: -> (.*))?$", line)
        if not m:
            entries.append({"line": line.decode("latin-1")})
            continue
        e = {"name": m[7], "kind": LETTER.get(m[1].decode(), "?" + m[1].decode()), "mode": permissions(m[2]), "text": True}
        if m[8] is not None:
            e["link"] = m[8]
            if e["kind"] == "File":
                e["kind"] = "HardLink"
        elif e["kind"] == "File":
            e["size"] = int(m[5])
        entries.append(e)
    error = err or err2 or "exit code %d" % (code or code2) if code or code2 else None
    return {"entries": entries, "error": error, "contents": data}


def read_7zip(path):
    code, out, err = run(["/usr/bin/7z", "l", "-slt", "-ttar", path])
    code2, data, err2 = run(["/usr/bin/7z", "x", "-so", "-ttar", path])
    text = out.decode("utf-8", "surrogateescape")
    _, _, body = text.partition("\n----------\n")
    entries = []
    for part in body.split("\n\n"):
        f = dict(l.split(" = ", 1) if " = " in l else (l.rstrip(" ="), "") for l in part.splitlines() if " =" in l)
        if "Path" not in f:
            continue
        e = {"name": f["Path"].encode("utf-8", "surrogateescape"), "text": True, "strips": True}
        mode = f.get("Mode", "")
        if len(mode) == 10:
            e["kind"], e["mode"] = LETTER.get(mode[0], "?" + mode[0]), permissions(mode[1:].encode())
        if f.get("Hard Link"):
            e["kind"], e["link"] = "HardLink", f["Hard Link"].encode("utf-8", "surrogateescape")
        elif f.get("Symbolic Link"):
            e["kind"], e["link"] = "Symlink", f["Symbolic Link"].encode("utf-8", "surrogateescape")
        elif e.get("kind") == "File" and f.get("Size", "").isdigit():
            e["size"] = int(f["Size"])
        entries.append(e)
    says = [l.strip() for l in text.splitlines()
            if re.match("error|unexpected|there are|is not archive|cannot open|headers", l.strip(), re.I)]
    error = " / ".join(says) or "exit code %d" % (code or code2) if code or code2 else None
    return {"entries": entries, "error": error, "warning": " / ".join(says)}


# ---- libarchive -----------------------------------------------------------------------------------------------------

def libarchive():
    import locale
    locale.setlocale(locale.LC_ALL, "C.UTF-8")
    lib = ctypes.CDLL(os.path.join(LIBARCHIVE, "libarchive.so.13"))
    P, I, L, S = ctypes.c_void_p, ctypes.c_int, ctypes.c_int64, ctypes.c_char_p
    for name, result, args in [
            ("archive_read_new", P, []), ("archive_read_support_format_tar", I, [P]), ("archive_read_support_format_empty", I, [P]),
            ("archive_read_open_memory", I, [P, S, ctypes.c_size_t]), ("archive_read_next_header", I, [P, P]),
            ("archive_read_data", ctypes.c_ssize_t, [P, P, ctypes.c_size_t]), ("archive_read_free", I, [P]),
            ("archive_error_string", S, [P]), ("archive_entry_pathname", S, [P]), ("archive_entry_hardlink", S, [P]),
            ("archive_entry_symlink", S, [P]), ("archive_entry_uname", S, [P]), ("archive_entry_gname", S, [P]),
            ("archive_entry_mode", ctypes.c_uint, [P]), ("archive_entry_filetype", ctypes.c_uint, [P]),
            ("archive_entry_uid", L, [P]), ("archive_entry_gid", L, [P]), ("archive_entry_size", L, [P]),
            ("archive_entry_mtime", L, [P]), ("archive_entry_mtime_nsec", ctypes.c_long, [P]),
            ("archive_entry_rdevmajor", ctypes.c_uint64, [P]), ("archive_entry_rdevminor", ctypes.c_uint64, [P])]:
        f = getattr(lib, name)
        f.restype, f.argtypes = result, args
    return lib


def read_libarchive(lib, archive):
    a = lib.archive_read_new()
    lib.archive_read_support_format_tar(a)
    lib.archive_read_support_format_empty(a)
    entries, error, warning = [], None, None
    said = lambda: (lib.archive_error_string(a) or b"").decode("latin-1")
    e = ctypes.c_void_p()
    code = lib.archive_read_open_memory(a, archive, len(archive))
    if code != 0:
        error = said() or "code %d" % code
    while code == 0:
        code = lib.archive_read_next_header(a, ctypes.byref(e))
        if code == 1:
            break
        if code == -20:
            warning, code = said() or "warning", 0
        if code != 0:
            error = said() or "code %d" % code
            break
        kind = {0o100000: "File", 0o120000: "Symlink", 0o020000: "CharDevice", 0o060000: "BlockDevice",
                0o040000: "Directory", 0o010000: "Fifo"}.get(lib.archive_entry_filetype(e), "File")
        hard = lib.archive_entry_hardlink(e)
        x = {"name": lib.archive_entry_pathname(e) or b"", "mode": lib.archive_entry_mode(e) & 0o7777,
             "uid": lib.archive_entry_uid(e), "gid": lib.archive_entry_gid(e), "uname": lib.archive_entry_uname(e) or b"",
             "gname": lib.archive_entry_gname(e) or b"", "text": True,
             "mtime": seconds(lib.archive_entry_mtime(e), lib.archive_entry_mtime_nsec(e))}
        if hard is not None:
            kind, x["link"] = "HardLink", hard
        elif kind == "Symlink":
            x["link"] = lib.archive_entry_symlink(e) or b""
        if kind in ("CharDevice", "BlockDevice"):
            x["dev"] = (lib.archive_entry_rdevmajor(e), lib.archive_entry_rdevminor(e))
        x["kind"] = kind
        data, buf = b"", ctypes.create_string_buffer(65536)
        while True:
            n = lib.archive_read_data(a, buf, 65536)
            if n <= 0:
                break
            data += buf.raw[:n]
        if n < 0:
            error = "content: " + said()
            break
        if kind == "File":
            x["content"] = data
        entries.append(x)
    lib.archive_read_free(a)
    return {"entries": entries, "error": error, "warning": warning}


def read_all(archives):
    """archives: list of bytes -> list of {reader: answer}."""
    os.makedirs(WORK, exist_ok=True)
    lib = libarchive()
    go = read_go(archives)
    with tempfile.TemporaryDirectory(dir=WORK) as where:
        paths = []
        for i, a in enumerate(archives):
            paths.append(os.path.join(where, "%04d.tar" % i))
            with open(paths[-1], "wb") as f:
                f.write(a)
        with ThreadPoolExecutor(8) as pool:
            gnu, box, seven = (list(pool.map(f, paths)) for f in (read_gnutar, read_busybox, read_7zip))
    return [dict(zip(NAMES, (read_python(a), go[i], gnu[i], read_libarchive(lib, a), box[i], seven[i])))
            for i, a in enumerate(archives)]


# ---- comparing ------------------------------------------------------------------------------------------------------

TITLE = {"python": "Python", "go": "Go", "gnutar": "GNU tar", "libarchive": "libarchive", "busybox": "BusyBox", "7zip": "7-Zip"}


def show(b):
    """A name for the table: short, and safe inside a cell."""
    if len(b) > 24:
        b = b[:10] + b"..." + b"(%d)" % len(b)
    return "`%s`" % repr(b)[2:-1].replace("|", "/").replace("`", "'") if b else "empty"


def nine_digits(text):
    whole, point, fraction = text.partition(".")
    return (whole + point + fraction[:9]).rstrip("0").rstrip(".") if point else text


def difference(got, want):
    """What a reader does otherwise than the stated answer, or None. Only what the reader states is compared."""
    if "error" in want:
        if got["error"]:
            return None
        return "reads " + (", ".join(show(e["name"]) if "name" in e else "an entry" for e in got["entries"]) or "no entries")
    if got["error"]:
        error = got["error"].replace("/usr/bin/tar: ", "").replace("archive/tar: ", "")
        error = error.replace(" / ", "\n").replace("ERRORS:\n", "")
        lines = [l for l in error.split("\n") if "Headers Size" not in l and "Exiting" not in l and "not recoverable" not in l and "does not look like" not in l]
        return "refuses: " + re.sub(r"[^ -~]|[|`]", "?", lines[0] if lines else error.split("\n")[0])[:90].strip()
    want = want["result"]["entries"]
    clear = not any(c < 32 for e in want for c in bytes.fromhex(e["name_hex"]))
    if any("text" in e and "uid" not in e for e in got["entries"]) and not clear:
        return "cannot be told from its listing"
    if len(got["entries"]) != len(want):
        return "reads %d entries, not %d" % (len(got["entries"]), len(want))
    for g, w in zip(got["entries"], want):
        name, at = bytes.fromhex(w["name_hex"]), ""
        if len(want) > 1:
            at = show(name) + ": "
        if "line" in g:
            raise SystemExit("a listing that was not understood: " + g["line"])
        shown = g["name"]
        if g.get("strips") and w["kind"] == "Directory":
            shown, name = shown.rstrip(b"/"), name.rstrip(b"/")
        elif g.get("strips") and "text" in g:
            shown, name = shown.rstrip(b"/"), name.rstrip(b"/")
        if shown != name and not (not name and "text" in g and re.fullmatch(rb"\d{4}", shown)):
            return at + "name " + show(shown)
        if "kind" in g and g["kind"] != w["kind"]:
            return at + g["kind"]
        for key in ("mode", "uid", "gid"):
            if key in g and g[key] != w[key]:
                return "%s%s %d" % (at, key, g[key])
        for key, field in (("uname", "uname_hex"), ("gname", "gname_hex"), ("link", "link_target_hex")):
            if key in g and g[key] != bytes.fromhex(w[field] or ""):
                return "%s%s %s" % (at, key, show(g[key]))
        if "mtime" in g and g["mtime"] != nine_digits(w["mtime"]) or "mtime_float" in g and g["mtime_float"] != float(w["mtime"]):
            return "%smtime %s" % (at, g.get("mtime", g.get("mtime_float")))
        if "dev" in g and g["dev"] != (w["dev_major"], w["dev_minor"]):
            return "%sdevice %d,%d" % ((at,) + g["dev"])
        if "size" in g and g["size"] != w["size"]:
            return "%ssize %d" % (at, g["size"])
        if "content" in g and g["content"] != bytes.fromhex(w["content_hex"] or ""):
            return "%scontent of %d bytes" % (at, len(g["content"]))
    if "contents" in got and got["contents"] != b"".join(bytes.fromhex(e["content_hex"] or "") for e in want):
        return "other contents"
    return None


WRITER = "A rule for writers. No reader can state it; other writers were not asked."
TWO_LONG = "The readers disagree on which one counts (table below), so the archive has two readings."
SUM = "Python's own function gives both sums. No other reader shows its sums, but the vectors signed-checksum and all sound archives confirm both in two or more readers."
LENGTH = "A header has no number field of this length, so only Python's own function could be asked. The value is arithmetic."
NO_READER = {     # why a vector stays although fewer than two readers agree with it
    "pax-nul": "POSIX, pax Extended Header: NULs shall not delimit values, all characters are data. GNU tar and libarchive cut, Go refuses.",
    "pax-replaces-size": "POSIX, pax Extended Header: pax shall ignore the contents of an overridden field. For uid and gid 7-Zip agrees too.",
    "global-size": "POSIX, pax Header Block: a global value shall affect all subsequent files. Go, libarchive, BusyBox and 7-Zip ignore global records; Python takes the size for the content but not for the position. With an x header in between, Python agrees (global-size-own).",
    "lone-zero": "The archive has two readings: Python, GNU tar, libarchive and 7-Zip stop, BusyBox reads on.",
    "lone-zero-first": "As lone-zero.",
    "record-nul-padding": "Two readings: four readers use the records before the NULs, libarchive drops them all.",
    "value-uid-plus": "POSIX: a decimal number using digits. 7-Zip and libarchive do not take the value 5 either, but do not stop.",
    "value-mtime-empty": "POSIX does not say what time is left. Python and libarchive take 0, Go the header's time, GNU tar reports an error.",
    "value-mtime-below": "The limit of the signed 64-bit range. Go's result wraps around to a time in the far future.",
    "value-not-last": "Chosen: every record is judged. The other readers judge the last value only.",
    "pax-twice": TWO_LONG + " POSIX has one optional extended header for a file.",
    "long-name-twice": TWO_LONG,
    "long-name-and-path": TWO_LONG,
    "path-and-long-name": TWO_LONG,
    "global-path-and-long-name": TWO_LONG,
    "hard-link-size": "All readers assume that no content follows. POSIX (pax Header Block) allows content here, and nothing in the archive says which it is; with content, five of six readers lose their place (hard-link-content).",
    "pax-size-symlink": "Two readings: Python, Go and BusyBox find the entry b, GNU tar, libarchive and 7-Zip skip it.",
    "pax-size-fifo": "As pax-size-symlink, with a global record.",
    "slash-content": "Two readings: libarchive takes a directory without content and loses its place; the others skip the content.",
    "slash-nul-content": "Two readings: Python, Go and libarchive find the entry b, GNU tar and 7-Zip skip it. BusyBox refuses the old format.",
    "size-rule-before-cut": "The order of two errors, which no reader states.",
    "label-fields": "A label is no entry, so only its checksum and size are judged. Python, Go and BusyBox read it as a file and refuse its numbers; GNU tar and libarchive refuse too.",
    "label-global-size": "A record describes entries, and a label is none. libarchive ignores all global records. Python, Go and 7-Zip return the label as a file of 5 bytes; GNU tar skips five bytes that are not there.",
    "label-size": "Two readings: libarchive takes the content for the next header, the other readers skip it.",
    "label-after-pax": "BusyBox refuses only because this label has no magic. No reader refuses the order: each gives the header to the label, so the entry after it is read without it.",
    "label-after-long-name": "As label-after-pax.",
    "label-after-long-link": "As label-after-pax, except that libarchive carries the target over to the next entry, and BusyBox does so after a label with a magic value.",
    "type-d": "Refused by name: the content is a list of names. GNU tar and libarchive make it a directory, the others a file.",
    "symlink-size-record-over-bad-field": "POSIX, as pax-replaces-size: an overridden field is ignored. libarchive agrees; Python, Go, GNU tar and BusyBox still refuse the field, and 7-Zip skips the next header.",
    "label-keeps-global": "A label is no entry, so a global record still applies after it. GNU tar agrees; libarchive ignores all global records, and Python, Go and 7-Zip return the label as a file.",
    "volume-continued": "Chosen: refused by name. All six return the rest of a continued file as a whole file when they read this volume alone.",
    "volume-size": "As volume-continued: all six ignore the record.",
    "type-a": "Refused by name: the content is the access control list of the file the header names. libarchive takes it as data of the next entry, BusyBox refuses, the others return a file.",
    "type-e": "Refused by name: the content is attributes of a file. Only BusyBox refuses; the others return a file.",
    "dup-k": TWO_LONG,
    "k-global-linkpath": TWO_LONG,
    "global-bad-value": "A global record is judged like any record. GNU tar agrees; the others ignore the record or all global records.",
    "global-sparse": "A sparse record is refused in a global header too. No reader does.",
    "n-ff-alone": LENGTH,
    "type-n": "Refused by name: the content is a list of renamings. The others return a file.",
    "sparse-version-1": "The archive is a small, sound sparse file. Four readers rebuild it, 7-Zip and BusyBox return the map as content.",
    "n-no-bytes": "The rule for blank fields, for a field without bytes. Python's function needs one byte.",
    "n-octal-max": LENGTH, "n-octal-overflow": LENGTH, "n-binary-one-byte": LENGTH,
    "n-nul-first": "Two readings: Go and GNU tar give 420, Python and libarchive 0.",
    "n-tab": "POSIX: octal digits, filled with zeros. Spaces are old practice, tabs are not. Go refuses; the others skip a tab.",
    "c-zero": SUM, "c-ascii": SUM, "c-high-bytes": SUM, "c-field-ignored": SUM, "c-all-ff": SUM,
    "r-bytes": "Go writes the same bytes. Python adds a hdrcharset record for a value that is not UTF-8.",
    "r-no-key": "Go's writer refuses. Python's writer checks nothing.",
    "r-equals-in-key": "As r-no-key. POSIX: a keyword shall not include an equals sign.",
    "r-equals-last": "As r-equals-in-key.",
}


def cases():
    """(key, vector, archive or None, answer in the form of read). Vectors of the small functions are put in an archive."""
    import make_tar as m
    import tar_ref
    from check_tar import unhex
    for group, key, v in m.vectors():
        args, want = v["input"]["args"], v["expected"]
        archive = None
        if v["function"] == "read":
            archive = bytes.fromhex(args["archive_hex"])
        elif v["function"] == "parse_number":
            field = bytes.fromhex(args["field_hex"])
            place = {8: "uid", 12: "mtime"}.get(len(field))
            if place:
                archive = m.A + m.member(b"n", **{place: field}) + m.END
                if "result" in want:
                    number = want["result"] if place == "uid" else str(want["result"])
                    want = {"result": {"entries": [m.a, m.entry(b"n", **{place: number})]}}
        elif v["function"] == "round_trip" and "result" in want:
            archive = tar_ref.write(unhex(args["entries"]))
        yield group, key, v, archive, want


def main():
    rows = list(cases())
    answers = iter(read_all([r[3] for r in rows if r[3] is not None]))
    records = [r for r in rows if r[2]["function"] == "pax_record"]
    go_records = iter(go_answers(["record .%s .%s" % (r[2]["input"]["args"]["key_hex"], r[2]["input"]["args"]["value_hex"]) for r in records]))
    table, lonely, agreed, total = [], [], {}, {}
    for group, key, v, archive, want in rows:
        told = {}
        if archive is not None:
            got = next(answers)
            told = {name: difference(got[name], want) for name in NAMES}
            if v["function"] == "parse_number" and "result" in want:
                told = {n: d for n, d in told.items() if n not in ("busybox", "7zip")}       # they show no such number
        elif v["function"] == "parse_number":
            try:
                n = tarfile.nti(bytes.fromhex(v["input"]["args"]["field_hex"]))
                told["python"] = None if want == {"result": n} else "gives %d" % n
            except (tarfile.HeaderError, IndexError) as e:
                told["python"] = None if "error" in want else "refuses: %s" % e
        elif v["function"] == "checksum":
            u, s = tarfile.calc_chksums(bytes.fromhex(v["input"]["args"]["header_hex"]))
            told["python"] = None if want["result"] == {"unsigned": u, "signed": s} else "gives %d, %d" % (u, s)
        elif v["function"] == "pax_record":
            k, x = (bytes.fromhex(v["input"]["args"][f]) for f in ("key_hex", "value_hex"))
            made = next(go_records)
            told["go"] = None if made == want.get("result_hex", "refused") else "refuses" if made == "refused" else "writes it"
            made = tarfile.TarInfo._create_pax_generic_header({k.decode(): x.decode("utf-8", "surrogateescape")}, b"x", "utf-8")
            size = tarfile.nti(made[-1024 if len(made) == 1024 else 0:][124:136])
            made = made[512:512 + size].hex()
            told["python"] = None if made == want.get("result_hex", "") else "writes it" if "error" in want else "writes other bytes"
        yes = [n for n, d in told.items() if d is None]
        total[group] = total.get(group, 0) + 1
        if len(yes) >= 2:
            agreed[group] = agreed.get(group, 0) + 1
        else:
            lonely.append((key, v, yes))
        if any(told.values()):
            table.append((key, v, want, told))
    report(table, lonely, agreed, total)


def answer_text(want):
    if "error" in want:
        return "`%s`" % want["error"]
    if not isinstance(want.get("result"), dict) or "entries" not in want["result"]:
        return "a value"
    return ", ".join("%s %s" % (e["kind"], show(bytes.fromhex(e["name_hex"]))) for e in want["result"]["entries"]) or "no entries"


HEAD = """
# Readers against the tar spec

Written by `readers_tar.py`: the text before the counts is by hand, the rest is measured. Working paper, not published.

**Readers.** Python 3.12.3 `tarfile`; Go 1.27.5 `archive/tar` (`readtar/main.go`); GNU tar 1.35; libarchive 3.7.2, Ubuntu's unchanged library; BusyBox 1.36.1; 7-Zip 23.01.
No two share code.

**Work directory.** The script takes the environment variable `S`, a directory outside the tree. Before a run it must hold `sources/plain-libarchive`: a plain, unchanged build of libarchive, unpacked so that the library is `x/usr/lib/x86_64-linux-gnu/libarchive.so.13` below it. The script calls that library, and `bsdtar` run by hand uses it through `LD_LIBRARY_PATH`. The script writes its builds and temporary files to `tar-work` under `S`.

- Python is driven one header at a time, through `TarInfo.fromtarfile`. `TarFile.next` hides an error after the first entry.
- libarchive is called as a library (`archive_read_next_header`, `archive_read_data`), so all fields and contents are seen. It is what `bsdtar` uses. A warning is not a refusal.
- GNU tar and BusyBox are listed, and their contents go to a pipe (`-xO`). GNU tar's listing is wrong for a fraction of a time before 1970, so that is not compared.
- A line that GNU tar marks `--Volume Header--` is not counted as an entry.
- 7-Zip and BusyBox show few fields. An odd name can make their listing unreadable.
- For an error, a reader agrees when it refuses, whatever its reason. It agrees on a value only as far as it states it: Go, GNU tar and libarchive keep nine digits of a time, Python a floating-point number.
- `parse_number` vectors of 8 and 12 bytes are put in the fields `uid` and `mtime` of a second entry. `pax_record` vectors are compared with the bytes that Go and Python write.
- `round_trip` vectors: the archive that the writer of `tar_ref.py` makes is given to the readers.
- `check_names` has no reader; `check_tar.py` runs `check_names_ref.py` on its vectors.

## Rules of the design that were changed

1. **A NUL in a PAX value** was to be `BadExtendedHeader`. POSIX decides it: "NULs shall not delimit values; all characters within the value field shall be considered data". It is returned, `check_names` flags it, and a writer refuses it. `pax-nul`, `t-nul-in-name`.
2. **A header number that a PAX record replaces** was to be judged. POSIX: pax "shall ignore the contents of that header block field". It is not read. libarchive agrees, 7-Zip for uid and gid. `pax-replaces-junk`, `pax-replaces-size`.
3. **Other fields of an extension header** were to be judged. POSIX: they "are not meaningful". Only its size is. GNU tar and libarchive agree. `pax-header-fields`.
4. **What follows a number and a NUL** was to be `BadNumber`. The four readers that show the number (Python, Go, GNU tar, libarchive) ignore it and give the same one, and the other two do not refuse. (libarchive refuses it in the first header only; Go refuses it when a space comes before the NUL.) It is ignored. `n-digit-after-nul`, `n-junk-after-nul`. A NUL before the digits stays an error: 420 or 0.
5. **A global header with no entry after it** was to be `BadExtendedHeader`. `git archive` of an empty commit writes exactly that, and only Python refuses it. It is accepted. `global-only`. For `x`, `L` and `K` the rule stands.
6. **A size on a symbolic link, device or fifo** in the header is ignored: POSIX says that no data records follow, and five of six readers find the next header (`size-ignored`). `BadSize` is kept for a PAX size there, where three readers skip data and three do not, for a hard link, and for a directory by its trailing slash.
7. **A GNU volume label** (`V`) was to be `Unsupported`. It is no entry and says nothing about one, and `tar --format=gnu --label` writes it in ordinary archives. It is skipped. In such an archive made by GNU tar 1.35 the header has no magic: libarchive and GNU tar pass over it, Python, Go and 7-Zip return an empty file, BusyBox refuses. `tar --format=posix --label` writes a global record `GNU.volume.label` instead, which all six ignore. `label`, `label-global-keyword`.
8. **Extension headers before a label** do not carry over past it, so they are `BadExtendedHeader`. All six readers give an `x` or `L` header to the label; libarchive and BusyBox carry a `K` header over to the next entry. `label-after-pax`, `label-after-long-name`, `label-after-long-link`.
9. **Continued volumes in the pax format** were not named. GNU tar 1.35 (`--format=posix -M`) begins volume 2 with a `g` header of `GNU.volume.filename`, `size` and `offset`, then a File with the rest of the content, which read as a sound file. The `GNU.volume.` records other than `label` are `Unsupported`. `volume-continued`, `volume-size`.
10. **Types `A` and `E`** (Solaris access control lists and attributes) were unknown types, so File. Their content is not that of the file they name. `Unsupported`, like `X`. `type-a`, `type-e`. Other unknown types stay File.
11. **A writer** refused a name ending in `/` for a File only. It refuses it for every kind but Directory, and writes no `g` header. `t-symlink-slash`.

## Rules that were to be measured

- Version after `ustar` NUL: nobody checks it. Accepted.
- Base-256 first bytes other than 80 and ff: Python and GNU tar refuse. Go and libarchive read them, with the same value (libarchive not in the first header). `BadNumber`.
- A trailing slash: type 0 is a directory for GNU tar, libarchive and 7-Zip, a file for Python, Go and BusyBox; type NUL a directory for all but BusyBox; type 7 a file for all but libarchive. Directory for 0 and NUL.
- Unknown types: POSIX has a "shall" (read as a regular file), and five of six readers do it. File.
- An empty PAX value: POSIX has it delete the field. Empty for the four texts; an error for the four numbers, where nothing says what is left and three answers exist.
- `x` after `x`, `L` after `L`, `L` beside a `path` record: readers differ on the winner. `BadExtendedHeader`. `x`, `g`, entry: POSIX applies both, and Python, GNU tar and BusyBox do. Accepted.
- An empty `L` or `K`: four readers take the empty text. Accepted as empty.
- Leading zeros in a record's length, and an extended header with no records: all six accept them. Accepted.
"""


def report(table, lonely, agreed, total):
    for key, v, _ in lonely:
        if key.startswith("t-"):
            NO_READER[key] = WRITER
    missing = [key for key, _, _ in lonely if key not in NO_READER]
    stale = [key for key in NO_READER if key not in [k for k, _, _ in lonely]]
    if missing or stale:
        print("no reason for:", missing, "\nno need of a reason:", stale)
    out = [HEAD.strip("\n"), ""]
    out += ["## Counts", "", "| Group | Vectors | Two or more readers agree |", "|---|---|---|"]
    out += ["| %s | %d | %d |" % (g, n, agreed.get(g, 0)) for g, n in total.items()]
    out += ["", "## Vectors that no two readers confirm", ""]
    out += ["- `%s` (`%s`); agrees: %s. %s" % (v["id"], key, ", ".join(TITLE[n] for n in yes) or "none", NO_READER.get(key, "?")) for key, v, yes in lonely]
    out += ["", "## Where a reader differs from the answer", "",
            "`=` agrees, `-` was not asked or states nothing about it. A cell says the first thing that differs.", "",
            "| Vector | Answer | " + " | ".join(TITLE[n] for n in NAMES) + " |", "|---" * (len(NAMES) + 2) + "|"]
    out += ["| `%s` %s | %s | " % (v["id"], key, answer_text(want)) + " | ".join((told[n] or "=") if n in told else "-" for n in NAMES) + " |"
            for key, v, want, told in table]
    with open(os.path.join(HERE, "readers-tar.md"), "w") as f:
        f.write("\n".join(out) + "\n")
    print("%d vectors, %d confirmed, %d not" % (sum(total.values()), sum(agreed.values()), len(lonely)))


if __name__ == "__main__":
    sys.dont_write_bytecode = True
    main()
