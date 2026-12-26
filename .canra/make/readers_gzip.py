#!/usr/bin/python3.12
"""Runs independent readers over the vectors of the gzip spec, compares, and writes readers-gzip.md.

usage: S=<work directory> readers_gzip.py
       readers_gzip.py big <file of 2^32 + 5 zero bytes, compressed>
Work files go under $S or the system's temporary directory. Nothing is ever extracted to disk.
"""
import ctypes as C
import gzip
import io
import json
import os
import shutil
import subprocess
import sys
import tempfile
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import gzip_ref  # noqa: E402
import make_gzip  # noqa: E402

ROOT = os.environ.get("S") or tempfile.gettempdir()
WORK = os.path.join(ROOT, "gzipwork", "readers")
GO = "/usr/local/go/bin/go"
ENV = {"PATH": "/usr/bin:/bin", "LC_ALL": "C.UTF-8", "TZ": "UTC"}
READERS = ["python", "python-decompress", "zlib", "java", "go", "gzip", "libdeflate"]
# Java, Python and zlib inflate with the same code, so they count as one reader.
FAMILY = {"python": "zlib", "python-decompress": "zlib", "java": "zlib"}
FIELDS = ["text", "mtime", "xfl", "os", "extra_hex", "name_hex", "comment_hex"]


# ---------------------------------------------------------------- zlib and libdeflate

class ZStream(C.Structure):
    _fields_ = [("next_in", C.c_void_p), ("avail_in", C.c_uint), ("total_in", C.c_ulong),
                ("next_out", C.c_void_p), ("avail_out", C.c_uint), ("total_out", C.c_ulong),
                ("msg", C.c_char_p), ("state", C.c_void_p), ("zalloc", C.c_void_p), ("zfree", C.c_void_p),
                ("opaque", C.c_void_p), ("data_type", C.c_int), ("adler", C.c_ulong), ("reserved", C.c_ulong)]


class GzHeader(C.Structure):
    _fields_ = [("text", C.c_int), ("time", C.c_ulong), ("xflags", C.c_int), ("os", C.c_int),
                ("extra", C.c_void_p), ("extra_len", C.c_uint), ("extra_max", C.c_uint),
                ("name", C.c_void_p), ("name_max", C.c_uint), ("comment", C.c_void_p), ("comm_max", C.c_uint),
                ("hcrc", C.c_int), ("done", C.c_int)]


LIBZ = C.CDLL("libz.so.1")
LIBZ.zlibVersion.restype = C.c_char_p
LIBD = C.CDLL("libdeflate.so.0")
LIBD.libdeflate_alloc_decompressor.restype = C.c_void_p
LIBD.libdeflate_alloc_compressor.restype = C.c_void_p
LIBD.libdeflate_crc32.restype = C.c_uint32
for _name in ("libdeflate_gzip_decompress_ex", "libdeflate_deflate_decompress_ex"):
    getattr(LIBD, _name).argtypes = [C.c_void_p, C.c_char_p, C.c_size_t, C.c_void_p, C.c_size_t,
                                     C.POINTER(C.c_size_t), C.POINTER(C.c_size_t)]
LIBD.libdeflate_gzip_compress.restype = C.c_size_t
LIBD.libdeflate_gzip_compress.argtypes = [C.c_void_p, C.c_char_p, C.c_size_t, C.c_void_p, C.c_size_t]


def by_zlib(data, limit):
    """inflate with windowBits 31, one member at a time, with the header fields."""
    out = {"error": "", "content": b"", "members": [], "over": False}
    at = 0
    source = C.create_string_buffer(data, len(data) + 1)
    while at < len(data) or not out["members"]:
        z, head = ZStream(), GzHeader()
        extra, name, comment = (C.create_string_buffer(70000) for _ in range(3))
        head.extra, head.extra_max = C.addressof(extra), 70000
        head.name, head.name_max = C.addressof(name), 70000
        head.comment, head.comm_max = C.addressof(comment), 70000
        assert LIBZ.inflateInit2_(C.byref(z), 31, LIBZ.zlibVersion(), C.sizeof(z)) == 0
        assert LIBZ.inflateGetHeader(C.byref(z), C.byref(head)) == 0
        z.next_in, z.avail_in = C.addressof(source) + at, len(data) - at
        content, chunk, code = b"", C.create_string_buffer(65536), 0
        while code == 0:
            z.next_out, z.avail_out = C.addressof(chunk), 65536
            code = LIBZ.inflate(C.byref(z), 0)
            content += chunk.raw[:65536 - z.avail_out]
            if limit is not None and len(out["content"]) + len(content) > limit:
                out["over"] = True
                break
        at = len(data) - z.avail_in
        out["content"] += content
        message = z.msg.decode() if z.msg else ""
        LIBZ.inflateEnd(C.byref(z))
        if out["over"]:
            break
        if code != 1:                                   # not Z_STREAM_END
            out["error"] = message or ("needs more input" if code == -5 else "code %d" % code)
            break
        out["members"].append({
            "text": bool(head.text), "mtime": head.time, "xfl": head.xflags, "os": head.os,
            "extra_hex": extra.raw[:head.extra_len].hex() if head.extra else None,
            "name_hex": name.value.hex() if head.name else None,
            "comment_hex": comment.value.hex() if head.comment else None, "content_hex": content.hex()})
    return out


def by_libdeflate(data, limit):
    """libdeflate_gzip_decompress_ex, one member at a time; the limit is the room it is given."""
    out = {"error": "", "content": b"", "members": [], "over": False}
    d = LIBD.libdeflate_alloc_decompressor()
    at = 0
    while at < len(data) or not out["members"]:
        room = 1 << 17 if limit is None or limit > 1 << 17 else limit - len(out["content"])
        buf, read, wrote = C.create_string_buffer(room + 1), C.c_size_t(), C.c_size_t()
        code = LIBD.libdeflate_gzip_decompress_ex(d, data[at:], len(data) - at, buf, room, C.byref(read), C.byref(wrote))
        if code:
            out["error"] = ["", "LIBDEFLATE_BAD_DATA", "LIBDEFLATE_SHORT_OUTPUT", "LIBDEFLATE_INSUFFICIENT_SPACE"][code]
            out["over"] = code == 3
            break
        at += read.value
        out["content"] += buf.raw[:wrote.value]
        out["members"].append({"content_hex": buf.raw[:wrote.value].hex()})
    LIBD.libdeflate_free_decompressor(C.c_void_p(d))
    return out


# ---------------------------------------------------------------- Python, gzip, Java, Go

def by_python(data, limit):
    out = {"error": "", "content": b"", "members": None, "over": False}
    try:
        with gzip.GzipFile(fileobj=io.BytesIO(data)) as f:
            while chunk := f.read1(65536):
                out["content"] += chunk
                if limit is not None and len(out["content"]) > limit:
                    out["over"] = True
                    break
            out["mtime"] = f.mtime
    except Exception as e:  # any failure is a refusal
        out["error"] = "%s: %s" % (type(e).__name__, e)
    return out


def by_python_decompress(data, limit):
    """gzip.decompress, another path through the same module. It gives all of the content or nothing."""
    out = {"error": "", "content": b"", "members": None, "over": False, "whole": True}
    try:
        out["content"] = gzip.decompress(data)
        out["over"] = limit is not None and len(out["content"]) > limit
    except Exception as e:
        out["error"] = "%s: %s" % (type(e).__name__, e)
    return out


def by_gzip(data, limit):
    r = subprocess.run(["/usr/bin/gzip", "-dc"], input=data, capture_output=True, timeout=60, env=ENV)
    message = " ".join(r.stderr.decode("utf-8", "replace").replace("gzip: ", "").replace("stdin: ", "").split())
    out = {"error": "", "warning": "", "content": r.stdout, "members": None,
           "over": limit is not None and len(r.stdout) > limit}
    if r.returncode == 1:
        out["error"] = "exit 1, %s" % message
    elif r.returncode:
        out["warning"] = "exit %d, %s" % (r.returncode, message)
    return out


JAVA = r'''
import java.io.*; import java.util.*; import java.util.zip.*;
public class R {
  public static void main(String[] a) throws Exception {
    BufferedReader in=new BufferedReader(new InputStreamReader(System.in)); String line;
    while((line=in.readLine())!=null){
      String[] p=line.split(" ",2); long limit=Long.parseLong(p[0]);
      ByteArrayOutputStream out=new ByteArrayOutputStream(); String err="";
      try(GZIPInputStream z=new GZIPInputStream(new FileInputStream(p[1]))){
        byte[] b=new byte[65536]; int n;
        while((limit<0 || out.size()<=limit) && (n=z.read(b))>=0) out.write(b,0,n);
      } catch(Throwable t){ err=(t.getClass().getSimpleName()+": "+t.getMessage()).replaceAll("[^ -~]|[\"\\\\]","?"); }
      System.out.println("{\"error\":\""+err+"\",\"content_hex\":\""+HexFormat.of().formatHex(out.toByteArray())+"\"}");
    }
  }
}
'''


def go_tool():
    os.makedirs(WORK, exist_ok=True)
    cache = {"GOCACHE": os.path.join(WORK, "gocache"), "GOTOOLCHAIN": "local", "GO111MODULE": "off",
             "HOME": WORK, "GOFLAGS": ""}
    goread = os.path.join(WORK, "goread")
    subprocess.run([GO, "build", "-o", goread, os.path.join(HERE, "readgzip/main.go")], check=True,
                   env={"PATH": "/usr/bin:/bin", **cache})
    with open(os.path.join(WORK, "R.java"), "w") as f:
        f.write(JAVA)
    return goread


def in_work(name, *files):
    """A fresh directory with these (name, bytes) files in it."""
    where = os.path.join(WORK, name)
    shutil.rmtree(where, ignore_errors=True)
    os.makedirs(where)
    paths = []
    for name, data in files:
        paths.append(os.path.join(where, name))
        with open(paths[-1], "wb") as f:
            f.write(data)
    return where, paths


def run_all(name, inputs):
    """{id: {reader: answer}} for (id, data, limit)."""
    goread = go_tool()
    _, paths = in_work(name, *[(i + ".gz", data) for i, data, _ in inputs])
    lines = "".join("%d %s\n" % (-1 if limit is None else limit, p) for (_, _, limit), p in zip(inputs, paths))
    p = subprocess.run(["java", os.path.join(WORK, "R.java")], input=lines, capture_output=True, text=True,
                       env={"PATH": "/usr/bin:/bin"}, check=True)
    javas = [json.loads(x) for x in p.stdout.splitlines()]
    args = [x for line in lines.splitlines() for x in line.split(" ", 1)]
    p = subprocess.run([goread, *args], capture_output=True, check=True)
    gos = [json.loads(x) for x in p.stdout.splitlines()]
    assert len(javas) == len(gos) == len(inputs)
    out = {}
    for (i, data, limit), java, go in zip(inputs, javas, gos):
        over = lambda content: limit is not None and len(content) > limit
        content = bytes.fromhex(java["content_hex"])
        a = out[i] = {"python": by_python(data, limit), "python-decompress": by_python_decompress(data, limit),
                      "zlib": by_zlib(data, limit), "gzip": by_gzip(data, limit), "libdeflate": by_libdeflate(data, limit),
                      "java": {"error": java["error"], "content": content, "members": None, "over": over(content)}}
        content = bytes.fromhex(go["content_hex"])
        a["go"] = {"error": go["error"], "content": content, "members": go["members"], "over": over(content),
                   "member_error": go["member_error"]}
        # Go's two ways of reading must tell the same story.
        both = b"".join(bytes.fromhex(m["content_hex"]) for m in go["members"])
        assert bool(go["error"]) == bool(go["member_error"]) and (go["error"] or both == content), (i, go)
    return out


# ---------------------------------------------------------------- comparing

def stated(name, member):
    """A member's fields as this reader can state them. Go has no "absent" for a name and a comment."""
    if name == "go":
        return {"mtime": member["mtime"], "os": member["os"], "extra_hex": member["extra_hex"],
                "name_hex": member["name_hex"] or None, "comment_hex": member["comment_hex"] or None,
                "content_hex": member["content_hex"]}
    return member


def compare(v, name, got):
    """None when the reader agrees in all it can state, else what it does instead."""
    want = v["expected"]
    said = got.get("warning") and ", with a warning (%s)" % got["warning"]
    if "error" in want:
        if want["error"] == "ContentTooLong" and got["over"] or want["error"] != "ContentTooLong" and got["error"]:
            return None
        if got["error"]:
            return "refuses (%s)" % got["error"]
        return "reads %d bytes%s" % (len(got["content"]), said or "")
    if got["error"]:
        return "refuses (%s)" % got["error"]
    members = want["result"]["members"]
    content = b"".join(bytes.fromhex(m["content_hex"]) for m in members)
    notes = []
    if got["content"] != content:
        notes.append("content of %d bytes, not %d" % (len(got["content"]), len(content)))
    if got["over"]:
        notes.append("more than the limit")
    if got.get("members") is not None:
        if len(got["members"]) != len(members):
            notes.append("%d members" % len(got["members"]))
        for w, g in zip(members, got["members"]):
            for key, value in stated(name, g).items():
                mine = w[key]
                if name == "go" and key in ("name_hex", "comment_hex"):
                    mine = mine or None
                if value != mine:
                    notes.append("%s %s" % (key, str(value)[:40]))
    elif "mtime" in got and got["mtime"] != members[-1]["mtime"]:
        notes.append("mtime %s" % got["mtime"])
    if said:
        notes.append(said[2:])
    return "; ".join(dict.fromkeys(notes)) or None


def cell(text):
    return "".join(c if " " <= c <= "~" else "?" for c in text.replace("|", "/")).replace(WORK, "")


def short(got):
    """What a reader does with an input, in a few words."""
    if got["error"]:
        return cell("refuses after %d bytes (%s)" % (len(got["content"]), got["error"]))
    warning = " and warns (%s)" % got["warning"] if got.get("warning") else ""
    return cell("accepts, %d bytes%s" % (len(got["content"]), warning))


# ---------------------------------------------------------------- other checks

def after_tables():
    """What each reader does with no bytes, and with bytes after a member: two tables, one row a reader."""
    one = make_gzip.Member().bytes()
    tables = [[("no bytes at all", b""), ("member, 1 zero byte", one + b"\0"), ("member, 512 zero bytes", one + bytes(512)),
               ("member, 1 zero byte, member", one + b"\0" + one)],
              [("member, newline", one + b"\n"), ("member, `garbage`", one + b"garbage"), ("member, `1f`", one + b"\x1f"),
               ("member, `1f 00`", one + b"\x1f\x00"), ("member, `1f 8b`", one + b"\x1f\x8b")]]
    out = []
    for t, cases in enumerate(tables):
        got = run_all("after%d" % t, [("case%d" % k, data, None) for k, (_, data) in enumerate(cases)])
        out += ["| Reader | " + " | ".join(label for label, _ in cases) + " |", "|---" * (1 + len(cases)) + "|"]
        out += ["| %s | %s |" % (n, " | ".join(short(got["case%d" % k][n]) for k in range(len(cases)))) for n in READERS]
        out.append("")
    return out


def small_checks():
    """crc32, the DEFLATE streams and round_trip against independent code."""
    notes = []
    goread = go_tool()
    by = lambda function: [v for _, v in make_gzip.VECTORS if v["function"] == function]
    crcs = by("crc32")
    data = [v["input"]["args"]["data_hex"] for v in crcs]
    gos = subprocess.run([goread, "crc", *data], capture_output=True, check=True).stdout.split()
    bad = [v["id"] for v, d, g in zip(crcs, data, gos)
           if not v["expected"]["result"] == zlib.crc32(bytes.fromhex(d)) == int(g)
           == LIBD.libdeflate_crc32(0, bytes.fromhex(d), len(d) // 2)]
    notes.append("- `crc32`: Python's zlib, Go's hash/crc32 and libdeflate against %d vectors; differences: %s." %
                 (len(crcs), bad or "none"))

    streams = make_gzip.STREAMS
    lines = subprocess.run([goread, "flate", *[h for h, _ in streams.values()]], capture_output=True,
                           check=True).stdout.decode().splitlines()
    bad = []
    d = LIBD.libdeflate_alloc_decompressor()
    for (name, (h, want)), line in zip(streams.items(), lines):
        data = bytes.fromhex(h)
        out, error, left = line.split(" ")
        z = zlib.decompressobj(-15)
        try:
            got = z.decompress(data)
            python = got if z.eof and not z.unused_data else None
        except zlib.error:
            python = None
        go = bytes.fromhex(out) if error == "<nil>" and left == "0" else None
        buf, read, wrote = C.create_string_buffer(4096), C.c_size_t(), C.c_size_t()
        code = LIBD.libdeflate_deflate_decompress_ex(d, data, len(data), buf, 4096, C.byref(read), C.byref(wrote))
        fast = buf.raw[:wrote.value] if code == 0 and read.value == len(data) else None
        if not want == python == go == fast:
            bad.append("%s (zlib %r, Go %r, libdeflate %r)" % (name, python, go, fast))
    notes.append("- The DEFLATE streams of the script, each read alone by zlib, Go's compress/flate and libdeflate: %d streams; "
                 "differences: %s." % (len(streams), "; ".join(bad) or "none"))

    trips = by("round_trip")
    inputs = [(v["id"], gzip_ref.write(bytes.fromhex(v["input"]["args"]["data_hex"])), None) for v in trips]
    answers, bad = run_all("trips", inputs), []
    for v in trips:
        want = {"result": {"members": [{"text": False, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": None,
                                        "name_hex": None, "comment_hex": None,
                                        "content_hex": v["expected"]["result"]["content_hex"]}]}}
        for name in READERS:
            note = compare({"expected": want}, name, answers[v["id"]][name])
            if note:
                bad.append("%s, %s: %s" % (v["id"], name, note))
    notes.append("- `round_trip`: the files that gzip_ref.py writes (one member, stored blocks) for the %d vectors, read by every "
                 "reader; differences: %s." % (len(trips), "; ".join(bad) or "none"))
    return notes


def by_zlib_writer(content):
    """A member with every optional field, by zlib's deflateSetHeader."""
    z, head = ZStream(), GzHeader()
    extra, name, comment = (C.create_string_buffer(x) for x in (b"Zl\x02\x00ok", b"caf\xe9", b"by zlib"))
    head.text, head.time, head.os, head.hcrc = 1, 1614834368, 3, 1
    head.extra, head.extra_len = C.addressof(extra), 6
    head.name, head.comment = C.addressof(name), C.addressof(comment)
    assert LIBZ.deflateInit2_(C.byref(z), 9, 8, 31, 8, 0, LIBZ.zlibVersion(), C.sizeof(z)) == 0
    assert LIBZ.deflateSetHeader(C.byref(z), C.byref(head)) == 0
    source, out = C.create_string_buffer(content, len(content) + 1), C.create_string_buffer(65536)
    z.next_in, z.avail_in, z.next_out, z.avail_out = C.addressof(source), len(content), C.addressof(out), 65536
    assert LIBZ.deflate(C.byref(z), 4) == 1
    data = out.raw[:65536 - z.avail_out]
    LIBZ.deflateEnd(C.byref(z))
    return data


JAVA_WRITER = r"""
import java.io.*; import java.util.zip.*;
public class W { public static void main(String[] a) throws Exception {
  try(GZIPOutputStream z=new GZIPOutputStream(new FileOutputStream(a[0]))){
    z.write("hello hello hello\n".getBytes()); } } }
"""

HEL = b"hello hello hello\n"


def writers():
    """Files of ordinary writers. Returns table rows."""
    goread = go_tool()
    where, _ = in_work("writers", ("a.txt", HEL), ("W.java", JAVA_WRITER.encode()))
    os.utime(where + "/a.txt", (1614834368, 1614834368))
    made = {}

    def tool(label, argv, **kw):
        r = subprocess.run(argv, capture_output=True, check=True, env=ENV, cwd=where, **kw)
        made[label] = r.stdout

    tool("gzip -1, of a file", ["/usr/bin/gzip", "-1", "-c", "a.txt"])
    tool("gzip -9, of a file", ["/usr/bin/gzip", "-9", "-c", "a.txt"])
    tool("gzip -n, of a file", ["/usr/bin/gzip", "-n", "-c", "a.txt"])
    tool("gzip, from a pipe", ["/usr/bin/gzip", "-c"], input=HEL)
    made["two gzip outputs joined"] = made["gzip -1, of a file"] + made["gzip -9, of a file"]
    made["Python gzip.compress"] = gzip.compress(HEL, mtime=0)
    out = io.BytesIO()
    with gzip.GzipFile(filename="a.txt", mode="wb", fileobj=out, mtime=1614834368) as f:
        f.write(HEL)
    made["Python GzipFile with a name"] = out.getvalue()
    made["zlib, every optional field and the header CRC"] = by_zlib_writer(HEL)
    subprocess.run([goread, "write", where + "/go.gz"], check=True)
    with open(where + "/go.gz", "rb") as f:
        made["Go gzip.Writer, two members with fields"] = f.read()
    subprocess.run(["java", "W.java", "java.gz"], check=True, cwd=where, env={"PATH": "/usr/bin:/bin"}, capture_output=True)
    with open(where + "/java.gz", "rb") as f:
        made["Java GZIPOutputStream"] = f.read()
    c = LIBD.libdeflate_alloc_compressor(6)
    buf = C.create_string_buffer(4096)
    n = LIBD.libdeflate_gzip_compress(c, HEL, len(HEL), buf, 4096)
    made["libdeflate"] = buf.raw[:n]
    tool("GNU tar -z, to a pipe", ["/usr/bin/tar", "-czf", "-", "a.txt"])
    tool("libarchive bsdtar -z, to a pipe", ["/usr/bin/bsdtar", "-czf", "-", "a.txt"])
    tool("libarchive bsdtar -z, to a file", ["/usr/bin/bsdtar", "-czf", "t.tgz", "a.txt"])
    with open(where + "/t.tgz", "rb") as f:
        made["libarchive bsdtar -z, to a file"] = f.read()

    rows = []
    for label, data in made.items():
        try:
            members = gzip_ref.read(data, None)
        except gzip_ref.GzipError as e:
            z = zlib.decompressobj(31)
            z.decompress(data)
            tail = z.unused_data
            what = "%d zero bytes after the member" % len(tail) if tail and not tail.strip(b"\0") else "other"
            rows.append((label, "REFUSED: %s (%s)" % (e, what)))
            continue
        if "tar" not in label:
            assert all(bytes.fromhex(m["content_hex"]) in (HEL, b"") for m in members), label
        first = members[0]
        set_fields = [k.removesuffix("_hex") for k in FIELDS if first[k] not in (None, False, 0)]
        rows.append((label, "%d member%s; set: %s" % (len(members), "s"[:len(members) != 1], " ".join(set_fields))))
    return rows


# ---------------------------------------------------------------- the file of 2^32 + 5 bytes

def big(path):
    size = (1 << 32) + 5
    r = subprocess.run(["bash", "-c", 'set -o pipefail; /usr/bin/gzip -dc < "$1" | wc -c', "-", path],
                       capture_output=True, check=True)
    print("gzip", int(r.stdout))
    goread = go_tool()
    print("go", subprocess.run([goread, "count", path], capture_output=True, check=True).stdout.decode().strip())
    total, clean = 0, True
    with gzip.open(path) as f:
        while chunk := f.read(1 << 20):
            total += len(chunk)
            clean = clean and not chunk.strip(b"\0")
    print("python", total, clean)
    with open(path, "rb") as f:
        f.seek(-4, os.SEEK_END)
        print("isize", int.from_bytes(f.read(4), "little"), "of", size)


# ---------------------------------------------------------------- the table

# Why a vector that no two readers confirm stays.
WHY = {}

HEAD = """
# gzip: the spec against the readers

Written by readers_gzip.py, from the vectors of make_gzip.py. Expected answers come from the description each file is built from.

Readers: Python 3.12 `gzip` (`python`: GzipFile; `python-decompress`: gzip.decompress), zlib 1.3 with windowBits 31, one member at a time with
inflateGetHeader (`zlib`), Java 21 GZIPInputStream (`java`), Go 1.27 compress/gzip (`go`: as one stream, and member by member for the fields),
GNU gzip 1.12 `gzip -dc` (`gzip`), libdeflate 1.19, one member at a time (`libdeflate`).
`python`, `python-decompress`, `zlib` and `java` inflate with zlib, so they count as one reader. Go, gzip and libdeflate have their own code.
Node was left out: it reads through zlib's own gzip code.

A reader agrees with a result when everything it can state is the same: the content, the number of members and the header fields it gives.
It agrees with an error when it refuses the input, for whatever reason: the readers do not share our error names. No reader takes a limit
(only libdeflate is told the room it has), so a reader agrees with `ContentTooLong` when it gives more content than the limit allows.

## What was measured

- **No bytes.** Only Python accepts them, as empty content.
- **Zero bytes after a member.** gzip 1.12 and both of Python's paths accept any number of zeros; Java ignores whatever follows.
  zlib, Go and libdeflate refuse them. Between two members, Python skips zeros; gzip 1.12 warns and drops the second member.
- **A later member.** Java ends without a word at a later member whose header it cannot read, also one with a wrong method, a wrong CRC16 or a cut header.
- **Reserved flag bits.** zlib, gzip and libdeflate refuse them. Both of Python's paths, Java and Go read on.
- **The header CRC.** zlib, Java, gzip and Go check it, over the bytes of the member's own header. Python and libdeflate skip it.
- **A cut trailer.** zlib judges the CRC-32 as soon as its four bytes are there, before the size has come, so for `read-err-cut-after-wrong-crc` it
  says `incorrect data check` where the spec says `Truncated`: the spec reads the trailer of 8 bytes as one piece.
- **The limit.** `gzip.decompress` gives all of the content or none, and libdeflate, which takes a member whole, gives nothing of a cut one.
  So they show no content past the limit for `read-err-limit-before-crc` (the first) and `read-err-limit-before-cut` (both).
- **Long names.** Go refuses a name or a comment of 512 bytes or more; 511 is the most it takes. The others take a name of 512 bytes and a comment of 1000.
- **libarchive pads a .tar.gz** that it writes to a pipe with zeros, so this spec refuses that file (see the table of writers).
  A file written by libarchive to a file, or by GNU tar to a pipe, is not padded.

## The size field over 4 GiB

A file of 2^32 + 5 zero bytes, made with `gzip -1`, ends with the size field `05 00 00 00`; `gzip -dc`, Go and Python's `gzip` read all 4294967301 bytes of it as a stream and accept it.

## RFC 1952

The text of the RFC could not be fetched here (the network refuses the host): the section numbers and what they say are from knowledge.
"""


def main():
    vectors = [v for _, v in make_gzip.VECTORS if v["function"] == "read"]
    inputs = [(v["id"], bytes.fromhex(v["input"]["args"]["data_hex"]), v["input"]["args"]["limit"]) for v in vectors]
    answers = run_all("in", inputs)
    rows, weak, strong = [], [], 0
    messages, alone = {}, {key: [] for key in FIELDS}
    for v in vectors:
        notes = {name: compare(v, name, answers[v["id"]][name]) for name in READERS}
        families = sorted({FAMILY.get(n, n) for n, note in notes.items() if note is None})
        if len(families) < 2:
            weak.append((v["id"], families))
        else:
            strong += 1
        want = v["expected"].get("error") or "%d members" % len(v["expected"]["result"]["members"])
        groups = {}
        for name, note in notes.items():
            if note:
                groups.setdefault(cell(note), []).append(name)
        if groups:
            rows.append((v["id"], want, " ".join(n for n in notes if notes[n] is None) or "none",
                         "; ".join("**%s** %s" % (", ".join(n), t) for t, n in groups.items())))
        if v["expected"].get("error") == "ContentTooLong":
            pass
        elif "error" in v["expected"]:
            for name in ("zlib", "python", "java", "go", "gzip", "libdeflate"):
                said = answers[v["id"]][name]["error"]
                if said and notes[name] is None:
                    said = cell(said).split(", has flags")[0]
                    if name == "gzip" and "has flags 0x" in said:
                        said = "exit 1, has flags ... -- not supported"
                    if name == "gzip" and "unknown method" in said:
                        said = "exit 1, unknown method ... -- not supported"
                    messages.setdefault(v["expected"]["error"], {}).setdefault(name, {})[said] = 0
        else:
            # A field that is set, and how many unrelated readers give it as it is.
            for key in FIELDS:
                if any(m[key] not in (None, False, 0) for m in v["expected"]["result"]["members"]):
                    givers = set()
                    for name in ("zlib", "go", "python"):
                        a = answers[v["id"]][name]
                        if a["error"]:
                            continue
                        if name == "python":
                            if key == "mtime" and a.get("mtime") == v["expected"]["result"]["members"][-1]["mtime"]:
                                givers.add("zlib")
                        elif a["members"] is not None and len(a["members"]) == len(v["expected"]["result"]["members"]):
                            pairs = zip(v["expected"]["result"]["members"], a["members"])
                            if all(key in stated(name, g) and (stated(name, g)[key] or None) == (w[key] or None) for w, g in pairs):
                                givers.add(FAMILY.get(name, name))
                    if len(givers) < 2:
                        alone[key].append(v["id"])

    missing = sorted({i for i, _ in weak} ^ set(WHY))
    if missing:
        raise SystemExit("WHY is out of date: %s" % missing)
    small = small_checks()
    out = [HEAD.strip("\n"), ""]
    out += ["## Bytes after the last member, and no bytes", "",
            "What each reader does; \"bytes\" counts the content it gave. A member here is the file of the vector `read-minimal`,",
            "with 5 bytes of content.", "", *after_tables()]
    out += ["## Vectors that no two readers confirm", "",
            "%d of the %d `read` vectors are confirmed by two or more readers that share no code. %s" %
            (strong, len(vectors), "These are not:" if weak else "There is no other one.")]
    if weak:
        out += ["", "| Vector | Agrees | Why it stays |", "|---|---|---|"]
        out += ["| %s | %s | %s |" % (i, " ".join(f) or "none", WHY[i]) for i, f in weak]
    out += ["", "## Header fields that one reader alone states", "",
            "Only zlib and Go give the header fields (Python gives the time). Go gives neither FTEXT nor XFL, and no other reader",
            "does, so these rest on zlib alone for the field, while the rest of each vector has more readers behind it. They stay: FTEXT and XFL",
            "are plain bytes of the header at a fixed place (2.3.1). The `os`, `name` and `comment` rows are the two long fields that Go refuses.", "",
            "| Field | Vectors where it is set and fewer than two unrelated readers give it |", "|---|---|"]
    out += ["| %s | %s |" % (k.removesuffix("_hex"), ", ".join(v) or "none") for k, v in alone.items()]
    out += ["", "## What the readers call each error", "",
            "All messages of the vectors of an error on which the reader refuses. A reader that skips a check, or judges a header only",
            "when more bytes are there, can refuse for another reason than the spec names. No reader has an error for `ContentTooLong`;",
            "libdeflate alone says `LIBDEFLATE_INSUFFICIENT_SPACE` when the room it was given is too small.", "",
            "| Error | Reader | Messages |", "|---|---|---|"]
    out += ["| %s | %s | %s |" % (e, n, "; ".join(sorted(m))) for e, readers in messages.items() for n, m in readers.items()]
    out += ["", "## Other functions", "", *small]
    out += ["", "## Files of ordinary writers", "", "Each was read with gzip_ref.py, the implementation of the spec.", "",
            "| Writer | Result |", "|---|---|", *["| %s | %s |" % r for r in writers()]]
    out += ["", "## Every `read` vector on which a reader differs", "", "| Vector | Answer | Agree | Others |", "|---|---|---|---|"]
    out += ["| %s | %s | %s | %s |" % r for r in rows]
    with open(os.path.join(HERE, "readers-gzip.md"), "w") as f:
        f.write("\n".join(out) + "\n")
    print("confirmed %d of %d; not: %s" % (strong, len(vectors), " ".join(i for i, _ in weak)))
    print("\n".join(small))
    print("fields one reader alone states:", {k: len(v) for k, v in alone.items()})


if __name__ == "__main__":
    if sys.argv[1:2] == ["big"]:
        big(sys.argv[2])
    else:
        main()
