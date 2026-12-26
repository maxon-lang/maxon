#!/usr/bin/python3.12
"""Runs independent readers over the vectors of the zip spec, compares, and writes readers-zip.md.

usage: S=<work directory> readers_zip.py
Work files go under $S or the system's temporary directory. Nothing is ever extracted to disk.
"""
import datetime
import io
import json
import os
import shutil
import struct
import subprocess
import sys
import tempfile
import warnings
import zipfile
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import make_zip  # noqa: E402
import zip_ref  # noqa: E402

ROOT = os.environ.get("S") or tempfile.gettempdir()
WORK = os.path.join(ROOT, "zipwork", "readers")
PLAIN = os.path.join(ROOT, "sources/plain-libarchive/x/usr/lib/x86_64-linux-gnu")
GO = "/usr/local/go/bin/go"
READERS = ["python", "go", "java", "java-stream", "unzip", "7z", "bsdtar", "bsdtar-pipe", "busybox"]
FAMILY = {"java-stream": "java", "bsdtar-pipe": "bsdtar"}

JAVA = r'''
import java.io.*; import java.util.*; import java.util.zip.*; import java.nio.charset.*;
public class R {
  static String hex(byte[] b){ if(b==null) return ""; return HexFormat.of().formatHex(b); }
  static String text(String s){ return s==null ? "" : hex(s.getBytes(StandardCharsets.UTF_8)); }
  static String line(ZipEntry e, byte[] body, boolean full){
    return "{\"name_text\":\""+text(e.getName())+"\",\"content_hex\":\""+hex(body)+"\""
      +(full ? ",\"method\":"+e.getMethod()+",\"crc32\":"+e.getCrc()+",\"extra_hex\":\""+hex(e.getExtra())+"\",\"comment_text\":\""+text(e.getComment())+"\"" : "")+"}"; }
  static String esc(Throwable t){ return (t.getClass().getSimpleName()+": "+t.getMessage()).replaceAll("[^ -~]|[\"\\\\]","?"); }
  public static void main(String[] a) throws Exception {
    BufferedReader in=new BufferedReader(new InputStreamReader(System.in)); String p;
    while((p=in.readLine())!=null){
      List<String> es=new ArrayList<>(); String err="";
      try(ZipFile z=new ZipFile(new File(p), StandardCharsets.ISO_8859_1)){
        for(var i=z.entries(); i.hasMoreElements();){ ZipEntry e=i.nextElement();
          InputStream s=z.getInputStream(e); es.add(line(e, s==null?new byte[0]:s.readAllBytes(), true)); }
      } catch(Throwable t){ err=esc(t); }
      System.out.println("{\"error\":\""+err+"\",\"entries\":["+String.join(",",es)+"]}");
      es.clear(); err="";
      try(ZipInputStream z=new ZipInputStream(new FileInputStream(p), StandardCharsets.ISO_8859_1)){
        ZipEntry e; while((e=z.getNextEntry())!=null){ byte[] b=z.readAllBytes(); es.add(line(e,b,false)); }
      } catch(Throwable t){ err=esc(t); }
      System.out.println("{\"error\":\""+err+"\",\"entries\":["+String.join(",",es)+"]}");
    }
  }
}
'''


# Why a vector that no two readers confirm stays.
WHY = {
    "read-err-trailing-byte": "The plan: the end record ends the file. Every reader accepts it. The layout of 4.3.6 has nothing after the end record, and "
                              "with any bytes allowed the inner end record of a stored zip would count too. Zero bytes are now allowed (see above).",
    "read-err-two-end-records": "4.3.1 allows one only. Readers return different archives: no entry, or a.txt.",
    "read-err-two-end-records-padding": "The same with zeros after the inner record. Again some return no entry and some a.txt.",
    "read-err-count-here": "The two counts of a one-disk archive contradict each other (4.4.21, 4.4.22). The others look at one count.",
    "read-err-extra-repeated": "Two readings: Python and unzip show the name c, 7-Zip b, the rest a.txt.",
    "read-err-extra-repeated-time": "Go takes the last time. No reader was seen to take the first, so this rests on treating the three IDs alike.",
    "read-err-comment-not-utf8": "4.4.4 demands UTF-8 for the comment as for the name; the name's vector is confirmed.",
    "read-err-directory-content": "4.3.8. The readers either drop the content without a word or return it: two readings.",
    "read-err-zip64-entry-repeated": "Two readings: Go takes the last item and fails on the CRC-32, the others the first.",
    "read-err-split-directory-disk": "4.4.20: the directory is on another disk. No reader looks at this field.",
    "read-err-split-zip64-directory": "The same field in the ZIP64 end record.",
    "read-err-zip64-local-short": "4.5.3: the local item MUST hold both sizes. The others read the one that is there or do not look.",
    "read-err-descriptor-local-crc": "4.4.4 wants 0 there. A wrong value tells a reader of the stream another CRC-32 than the directory. Only libarchive compares.",
    "read-err-descriptor-local-size": "The same for a size.",
    "read-err-split-entry": "4.4.13: the entry is on another disk. Only 7-Zip looks at this field.",
    "read-err-local-name": "Two readings: a reader of the stream shows b.txt, a reader of the directory a.txt. unzip warns.",
    "read-err-local-bit-11": "The two headers give the name in two encodings. unzip warns.",
    "read-err-local-bit-5": "One header says the data is a patch, the other a file.",
    "read-err-local-bit-6": "One header says the data is encrypted, the other not. The same case for bit 0 is confirmed.",
    "read-err-local-zeros": "Two readings: unzip, BusyBox and the stream readers return an empty file, the others hello.",
    "read-err-patched": "4.4.4, bit 5: the content is a patch. Only Python looks at the bit.",
    "read-err-descriptor-local-csize": "The same for the compressed size.",
    "read-err-split-zip64-end-directory": "The second disk number of the end record, with ZIP64 records present.",
    "read-err-unicode-path-local": "Two names: a program that takes the name from the local header sees another than one that reads the directory.",
    "read-err-unicode-path-local-before-broken": "The same, with a broken item after the field. A program can read the field before it meets the broken item.",
    "read-err-unicode-path-local-only": "The same, where only the local header has the field.",
    "read-err-zip64-disagree-count-here-record": "4.4.21: the count of one disk in the ZIP64 record contradicts the end record. The others look at one count.",
    "read-err-zip64-local-broken": "An extra list with an item that runs past the end is malformed, and here its sizes are needed.",
    "read-err-zip64-local-repeated": "Two ZIP64 items: the same case as in the directory.",
}

HEAD = """
# zip: the spec against the readers

Written by readers_zip.py, from the vectors of make_zip.py. Expected answers come from the description each archive is built from.

Readers: Python 3.12 zipfile, Go 1.27 archive/zip, Java 21 java.util.zip (`java`: ZipFile; `java-stream`: ZipInputStream), Info-ZIP unzip 6.00,
7-Zip 23.01, libarchive 3.7.2 as Ubuntu builds it (`bsdtar`: from a file; `bsdtar-pipe`: from a pipe), BusyBox 1.36.1.
The two forms of Java and of libarchive count as one reader each. The stream forms do not see the directory, or see it last.

A reader agrees with a result when everything it can state is the same: names, contents, and for Python, Go and Java the other fields.
It agrees with an error when it refuses the archive, for whatever reason: the readers do not share our error names.
A refusal that has nothing to do with the vector is not counted: BusyBox knows no ZIP64, and ZipInputStream takes no stored entry with a descriptor.
Java's ZipFile does not check the CRC-32. `bsdtar -xO` prints zeros for the content of a link, so its listing is compared instead.

## Rules of the plan that were changed, and why

- **Bytes after the end record.** The plan: the comment ends exactly at the end of the file. Now zero bytes may follow. libarchive's writer pads
  its output to 10,240 bytes with zeros when it writes to a pipe, and every reader accepts the padding. Other bytes stay `NoEndRecord`.
- **ZIP64 item where no ordinary field is all ones.** The plan: values that disagree are `BadStructure`. No reader consults the item there
  (`read-zip64-entry-not-needed` holds wrong values and all agree), so there is one reading, and it is ignored. For the end records the rule stays:
  Python takes the ZIP64 values and Go the ordinary ones.
- **ZIP64 locator with 0 disks.** The plan: 1 in the total. 0 is accepted too: only Go and BusyBox refuse it.
- **Digital signature record (4.3.13).** The plan: the directory's size must fit exactly. The format itself puts this record inside the directory, so one
  that fills the rest exactly is accepted. Go and unzip accept it.
- **Unicode Path in a local header.** The plan: the local extra field is not judged. A usable Unicode Path there must now name what the directory
  names: it is a second name of the file. Info-ZIP's zip writes the same field in both places, and its archives with non-ASCII names are accepted
  (tried with names of two bytes a letter, also to a pipe and copied).
- **Method 8 with no data at all** for empty content is accepted: 4.3.8 forbids data for empty files. Python and libarchive accept it, the others do not.
- **round_trip has a second parameter**, the archive comment: otherwise the refusal of a comment that makes a second end record could not be tested.
- **A writer refuses** names with a leading slash, a drive letter or a backslash: 4.4.17.1 is a "MUST NOT" for them.

## Rules that were to be measured

- ZIP64 end records that no ordinary field needs: accepted by all but BusyBox when they agree; refused when they disagree.
- A non-zero value in the local header beside flag bit 3: accepted by all when right; when wrong, only libarchive refuses it.
  It must agree. Info-ZIP (to a pipe) and libarchive leave right sizes there; no writer below leaves a wrong one.
- An extra item that runs past the end: Python, Java and libarchive refuse it, Go, unzip, 7-Zip and BusyBox do not. Refused.
- The other flag bits: 0, 3, 5, 6 and 11 must agree in the two headers, because they change what is read. No writer below lets them differ.

## APPNOTE sections

Every cited section was compared word by word in 6.3.4 and 6.3.9: all exist in both. They differ only in 4.4.4 (what bit 14 is reserved for),
4.4.6 (a remark on the MS-DOS time) and in "should"/"MUST" of 4.5.1. No section that is only in 6.3.9 is cited.
For orientation: 4.4.5.1, 4.5.17 to 4.5.19 and 4.6.11 are only in 6.3.9.
"""


def run(argv, stdin=subprocess.DEVNULL, env=None, **kw):
    return subprocess.run(argv, stdin=stdin, capture_output=True, timeout=60,
                          env=dict({"PATH": "/usr/bin:/bin", "LC_ALL": "C.UTF-8", "TZ": "UTC"}, **(env or {})), **kw)


def by_python(path):
    out = {"error": "", "entries": []}
    try:
        with warnings.catch_warnings():
            warnings.simplefilter("ignore")
            with zipfile.ZipFile(path) as z:
                out["comment_hex"] = z.comment.hex()
                for i in z.infolist():
                    body = z.read(i)
                    out["entries"].append({
                        "name_text": i.orig_filename.encode().hex(), "shown": i.filename.encode().hex(), "flags": i.flag_bits,
                        "method": i.compress_type, "crc32": i.CRC, "made_by": i.create_system << 8 | i.create_version,
                        "dos_date": i.date_time[0] - 1980 << 9 | i.date_time[1] << 5 | i.date_time[2],
                        "dos_time": i._raw_time, "external_attributes": i.external_attr, "extra_hex": i.extra.hex(),
                        "comment_hex": i.comment.hex(), "content_hex": body.hex()})
    except Exception as e:  # any failure is a refusal
        out["error"] = "%s: %s" % (type(e).__name__, e)
    return out


def by_tool(name, path):
    """Names (one a line) and the contents run together: what a command line tool can state."""
    env = None
    if name == "unzip":
        names, body = ["/usr/bin/unzip", "-Z1", path], ["/usr/bin/unzip", "-P", "x", "-p", path]
    elif name == "7z":
        names, body = ["/usr/bin/7z", "l", "-slt", "-px", path], ["/usr/bin/7z", "x", "-so", "-px", "-tzip", path]
    elif name == "busybox":
        names, body = ["/usr/bin/busybox", "unzip", "-l", path], ["/usr/bin/busybox", "unzip", "-p", path]
    else:
        env = {"LD_LIBRARY_PATH": PLAIN}
        src = "-" if name == "bsdtar-pipe" else path
        names, body = ["/usr/bin/bsdtar", "-tvf", src], ["/usr/bin/bsdtar", "-xOf", src]
    if name == "bsdtar-pipe":
        data = open(path, "rb").read()
        n, b = (subprocess.run(c, input=data, capture_output=True, timeout=60,
                               env={"LC_ALL": "C.UTF-8", "TZ": "UTC", **env}) for c in (names, body))
    else:
        n, b = run(names, env=env), run(body, env=env)
    fine = (0, 1) if name in ("unzip", "7z") else (0,)
    error = ""
    message = lambda r: " ".join((r.stderr or r.stdout).decode("utf-8", "replace").replace(path, "FILE").split())
    if n.returncode not in fine or b.returncode not in fine:
        error = "exit %d/%d %s" % (n.returncode, b.returncode, message(b)[-300:])
    text = n.stdout.decode("utf-8", "replace")
    if name == "7z":
        shown = [x[7:] for x in text.partition("----------\n")[2].split("\n") if x.startswith("Path = ")]
    elif name == "busybox":
        shown = [x[30:] for x in text.split("\n")[3:-3]]
    elif name.startswith("bsdtar"):
        shown = [x for x in text.split("\n") if x]
    else:
        shown = text.split("\n")[:-1]
    if name == "unzip" and "zipfile is empty" in b.stderr.decode("utf-8", "replace") + b.stdout.decode("utf-8", "replace"):
        error, shown, b.stdout = "", [], b""      # it says so and leaves with an error code
    return {"error": error, "count": len(shown), "shown": shown, "bytes": b.stdout.hex(),
            "warning": message(b) if b.returncode == 1 and name in ("unzip", "7z") else ""}


def run_all(paths):
    """{path: {reader: answer}}"""
    os.makedirs(WORK, exist_ok=True)
    cache = {"GOCACHE": os.path.join(WORK, "gocache"), "GOTOOLCHAIN": "local", "GO111MODULE": "off",
             "HOME": WORK, "GOFLAGS": ""}
    goread = os.path.join(WORK, "goread")
    subprocess.run([GO, "build", "-o", goread, os.path.join(HERE, "readzip/main.go")], check=True,
                   env={"PATH": "/usr/bin:/bin", **cache})
    with open(os.path.join(WORK, "R.java"), "w") as f:
        f.write(JAVA)
    javas = []
    if shutil.which("java"):
        p = subprocess.run(["java", os.path.join(WORK, "R.java")], input="\n".join(paths) + "\n", capture_output=True,
                           text=True, env={"PATH": "/usr/bin:/bin"})
        javas = [json.loads(x) for x in p.stdout.splitlines()]
        assert len(javas) == 2 * len(paths), p.stderr
    gos = []
    for i in range(0, len(paths), 100):
        p = subprocess.run([goread, *paths[i:i + 100]], capture_output=True, check=True)
        gos += [json.loads(x) for x in p.stdout.splitlines()]
    out = {}
    for k, path in enumerate(paths):
        a = out[path] = {"python": by_python(path), "go": gos[k]}
        if javas:
            a["java"], a["java-stream"] = javas[2 * k], javas[2 * k + 1]
        for name in ("unzip", "7z", "bsdtar", "bsdtar-pipe", "busybox"):
            a[name] = by_tool(name, path)
    return out


def compare(v, name, got):
    """None when the reader agrees in all it can state, else what it does instead."""
    error = got.get("error")
    if "error" in v["expected"]:
        if name == "busybox" and "zip64" in v["tags"]:
            return "refuses every ZIP64 end record or entry" if error else "reads it"
        if "only DEFLATED entries can have EXT descriptor" in (error or ""):
            return "refuses every stored entry with a descriptor"
        if error:
            return None
        if "bytes" in got:
            return "reads %d, content %s%s" % (got["count"], got["bytes"][:40] or "empty",
                                               ", with a warning" if got["warning"] else "")
        return "reads " + (", ".join("%s: %s" % (shown_name(e), e["content_hex"][:24] or "empty") for e in got["entries"][:3])
                           or "no entries")
    if error:
        return "refuses (%s)" % error[:110]
    want = v["expected"]["result"]["entries"]
    notes = []
    if "entries" in got:
        if len(got["entries"]) != len(want):
            return "reads %d entries" % len(got["entries"])
        for w, g in zip(want, got["entries"]):
            raw = bytes.fromhex(w["name_hex"])
            text = raw.decode("utf-8" if w["utf8"] else "cp437" if name == "python" else "latin-1")
            if "name_hex" in g and g["name_hex"] != w["name_hex"] or "name_text" in g and g["name_text"] != text.encode().hex():
                notes.append("name %s" % shown_name(g))
            if "shown" in g:
                shown = w["unicode_path_hex"] or text.partition("\0")[0].encode().hex()
                if g["shown"] != shown:
                    notes.append("shows the name %s" % g["shown"])
            for key in ("method", "crc32", "made_by", "dos_date", "dos_time", "external_attributes", "comment_hex", "content_hex"):
                if key in g and g[key] != w[key]:
                    notes.append("%s %s" % (key, g[key]))
            if "flags" in g and bool(g["flags"] & 0x800) != w["utf8"]:
                notes.append("utf8 flag")
            extra = b"".join(struct.pack("<HH", x["id"], len(x["data_hex"]) // 2) + bytes.fromhex(x["data_hex"]) for x in w["extra"])
            if "flags" in g and not (g["extra_hex"].startswith(extra.hex()) and len(g["extra_hex"]) - 2 * len(extra) < 8):
                notes.append("extra %s" % g["extra_hex"])
            if name == "go":
                link = g["mode"].startswith("L")
                kind = "Directory" if g["mode"].startswith("d") else "Symlink" if link else "File"
                if kind != w["kind"]:
                    notes.append("%s is a %s" % (shown_name(g), kind))
                if w["unix_mtime"] is not None and g["unix"] != w["unix_mtime"]:
                    notes.append("time %d" % g["unix"])
        if "comment_hex" in got and got["comment_hex"] != v["expected"]["result"]["comment_hex"]:
            notes.append("comment %s" % got["comment_hex"])
        return "; ".join(notes) or None
    if got["count"] != len(want):
        return "reads %d entries" % got["count"]
    links = [w for w in want if w["kind"] == "Symlink"]
    body = "".join(w["content_hex"] for w in want if name in ("unzip", "7z", "bsdtar-pipe") or w["kind"] != "Symlink")
    got_body = got["bytes"][len("".join(w["content_hex"] for w in links)):] if name == "bsdtar" else got["bytes"]
    if got_body != body:
        notes.append("content %s" % (got["bytes"][:60] or "empty"))
    for w, line in zip(want, got["shown"]):
        text = bytes.fromhex(w["name_hex"])
        if w["unicode_path_hex"] is None and text.isascii() and text.isalnum() and name != "busybox":
            if name.startswith("bsdtar"):
                kind = {"d": "Directory", "l": "Symlink", "-": "File"}[line[0]]
                if kind != w["kind"]:
                    notes.append("%s is a %s" % (text.decode(), kind))
            elif line != text.decode():
                notes.append("name %s" % line)
    return "; ".join(notes) or None


def shown_name(e):
    return repr(bytes.fromhex(e.get("name_hex") or e.get("name_text") or "").decode("utf-8", "replace"))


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


HEL = b"hello hello hello\n"


class Pipe(io.RawIOBase):
    """An output that cannot seek, for the writers that then use data descriptors."""

    def __init__(self):
        self.data = b""

    def writable(self):
        return True

    def write(self, b):
        self.data += bytes(b)
        return len(b)


def by_python_writer(out, stream, zip64):
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr("d/", b"")
        for name, how in (("d/a", zipfile.ZIP_STORED), ("d/\u00e9", zipfile.ZIP_DEFLATED), ("d/none", zipfile.ZIP_DEFLATED)):
            i = zipfile.ZipInfo(name, (2021, 3, 4, 5, 6, 8))
            i.compress_type = how
            with z.open(i, "w", force_zip64=zip64) as f:
                f.write(b"" if name == "d/none" else HEL)
        z.comment = b"by Python"


JAVA_WRITER = r"""
import java.io.*; import java.util.zip.*; import java.nio.file.attribute.*;
public class W { public static void main(String[] a) throws Exception {
  try(ZipOutputStream z=new ZipOutputStream(new FileOutputStream(a[0]))){
    z.putNextEntry(new ZipEntry("d/")); z.closeEntry();
    ZipEntry e=new ZipEntry("d/\u00e9"); e.setLastModifiedTime(FileTime.fromMillis(1614834368000L)); e.setComment("c");
    z.putNextEntry(e); z.write("hello hello hello\n".getBytes()); z.closeEntry();
    ZipEntry s=new ZipEntry("d/s"); s.setMethod(ZipEntry.STORED); s.setSize(0); s.setCrc(0); z.putNextEntry(s); z.closeEntry();
    z.setComment("by Java"); } } }
"""


def writers():
    """Archives of ordinary writers must be accepted. Returns table rows."""
    where, _ = in_work("tree", ("a.txt", HEL), ("\u00e9", HEL * 50), ("none", b""), ("W.java", JAVA_WRITER.encode()))
    os.makedirs(where + "/t/d")
    for name in ("a.txt", "\u00e9", "none"):
        os.rename(where + "/" + name, where + "/t/d/" + name)
    os.symlink("a.txt", where + "/t/d/link")
    made = {}

    def tool(label, argv, piped=False, env=None, stdin=subprocess.DEVNULL):
        out = os.path.join(where, "w%02d.zip" % len(made))
        r = run([a.replace("OUT", out) for a in argv], cwd=where + "/t", env=env, stdin=stdin)
        if r.returncode:
            raise SystemExit("%s: %s" % (label, repr(r.stderr + r.stdout[:200])))
        if piped:
            with open(out, "wb") as f:
                f.write(r.stdout)
        made[label] = open(out, "rb").read()
        return out

    for stream in (False, True):
        for zip64 in (False, True):
            out = Pipe() if stream else io.BytesIO()
            by_python_writer(out, stream, zip64)
            made["Python zipfile%s%s" % (", to a pipe" if stream else "", ", force_zip64" if zip64 else "")] = \
                out.data if stream else out.getvalue()
    tool("Go archive/zip", [os.path.join(WORK, "goread"), "write", "OUT"])
    if shutil.which("java"):
        tool("Java ZipOutputStream", ["java", where + "/W.java", "OUT"])
        tool("jar", ["/usr/bin/jar", "cf", "OUT", "d"])
        tool("jar, stored", ["/usr/bin/jar", "cf0", "OUT", "d"])
    if os.path.exists("/usr/bin/zip"):
        tool("Info-ZIP zip", ["/usr/bin/zip", "-r", "OUT", "d"])
        tool("Info-ZIP zip -y -0", ["/usr/bin/zip", "-r", "-y", "-0", "OUT", "d"])
        tool("Info-ZIP zip -fd", ["/usr/bin/zip", "-r", "-fd", "OUT", "d"])
        tool("Info-ZIP zip -fz", ["/usr/bin/zip", "-r", "-fz", "OUT", "d"])
        tool("Info-ZIP zip, to a pipe", ["/usr/bin/zip", "-r", "-", "d"], piped=True)
        tool("Info-ZIP zip -fz, to a pipe", ["/usr/bin/zip", "-r", "-fz", "-", "d"], piped=True)
        with open(where + "/t/d/a.txt", "rb") as f:
            tool("Info-ZIP zip, from a pipe", ["/usr/bin/zip", "OUT", "-"], stdin=f)
        first = made["Info-ZIP zip"]
        made["Info-ZIP zip behind a stub"] = b"#!/bin/sh\n" + first
        _, (stub,) = in_work("sfx", ("w.zip", b"#!/bin/sh\n" + first))
        r = run(["/usr/bin/zip", "-A", stub])
        made["Info-ZIP zip -A"] = open(stub, "rb").read()
        assert r.returncode == 0 and made["Info-ZIP zip -A"] != b"#!/bin/sh\n" + first
        out = tool("Info-ZIP zip -z", ["/usr/bin/zip", "-r", "OUT", "d"])
        subprocess.run(["/usr/bin/zip", "-d", out, "d/a.txt"], capture_output=True, check=True)
        made["Info-ZIP zip -d"] = open(out, "rb").read()
    tool("7-Zip", ["/usr/bin/7z", "a", "-tzip", "OUT", "d"])
    tool("7-Zip -mcu -snl", ["/usr/bin/7z", "a", "-tzip", "-mcu=on", "-snl", "OUT", "d"])
    lib = {"LD_LIBRARY_PATH": PLAIN}
    tool("libarchive", ["/usr/bin/bsdtar", "--format", "zip", "-cf", "OUT", "d"], env=lib)
    tool("libarchive, stored", ["/usr/bin/bsdtar", "--format", "zip", "--options", "zip:compression=store", "-cf", "OUT", "d"], env=lib)
    tool("libarchive, to a pipe", ["/usr/bin/bsdtar", "--format", "zip", "-cf", "-", "d"], piped=True, env=lib)
    rows = []
    for label, data in made.items():
        try:
            got = zip_ref.read(data)
        except zip_ref.ZipError as e:
            rows.append((label, "REFUSED: %s" % e))
            continue
        fine = all(e["content_hex"] in ("", HEL.hex(), (HEL * 50).hex(), b"a.txt".hex(), b"Manifest-Version: 1.0".hex())
                   or e["name_hex"].startswith(b"META-INF".hex()) for e in got["entries"])
        rows.append((label, "%d entries%s" % (len(got["entries"]), "" if fine else ", WRONG CONTENT")))
    return rows


def small_checks():
    """crc32, dos_time, the DEFLATE streams and round_trip against independent code."""
    notes = []
    goread = os.path.join(WORK, "goread")
    by = lambda function: [v for _, v in make_zip.VECTORS if v["function"] == function]
    crcs = by("crc32")
    data = [v["input"]["args"]["data_hex"] for v in crcs]
    gos = run([goread, "crc", *data]).stdout.split()
    bad = [v["id"] for v, d, g in zip(crcs, data, gos) if not v["expected"]["result"] == zlib.crc32(bytes.fromhex(d)) == int(g)]
    notes.append("- `crc32`: Python's zlib and Go's hash/crc32 against %d vectors; differences: %s." % (len(crcs), bad or "none"))

    times = by("dos_time")
    files = [(v["id"], make_zip.build([make_zip.f(date=v["input"]["args"]["date"], time=v["input"]["args"]["time"])])) for v in times]
    _, paths = in_work("times", *files)
    bad = []
    for v, path in zip(times, paths):
        with zipfile.ZipFile(path) as z:
            t = z.infolist()[0].date_time
        try:
            python = "%d-%02d-%02d %02d:%02d:%02d" % t if datetime.datetime(*t) else ""
        except ValueError:
            python = "InvalidTime"
        civil = json.loads(run([goread, path]).stdout)["entries"][0]["civil"]
        go = civil if civil == "%d-%02d-%02d %02d:%02d:%02d" % t else "InvalidTime"     # Go carries over
        r = v["expected"].get("result")
        want = "%(year)d-%(month)02d-%(day)02d %(hour)02d:%(minute)02d:%(second)02d" % r if r else "InvalidTime"
        if not want == python == go:
            bad.append((v["id"], python, go))
    notes.append("- `dos_time`: the fields as Python's zipfile and Go's archive/zip read them; a time is invalid when Python's datetime "
                 "refuses it, and when Go's time.Date moves it to another one. %d vectors; differences: %s." % (len(times), bad or "none"))

    streams = make_zip.STREAMS
    lines = run([goread, "flate", *[h for h, _ in streams.values()]]).stdout.decode().splitlines()
    bad = []
    for (name, (h, want)), line in zip(streams.items(), lines):
        out, error, left = line.split(" ")
        d = zlib.decompressobj(-15)
        try:
            got = d.decompress(bytes.fromhex(h))
            python = got if d.eof and not d.unused_data else None
        except zlib.error:
            python = None
        go = bytes.fromhex(out) if error == "<nil>" and left == "0" else None
        if not want == python == go:
            bad.append((name, python, line))
    notes.append("- DEFLATE streams: Python's zlib and Go's compress/flate against the %d streams of the script; differences: %s." % (len(streams), bad or "none"))

    trips = [v for v in by("round_trip") if "result" in v["expected"]]
    files = []
    for v in trips:
        a = v["input"]["args"]
        for how in (False, True):
            files.append((v["id"] + ("-stream" if how else "") + ".zip", zip_ref.write(a["entries"], bytes.fromhex(a["comment_hex"]), how)))
    _, paths = in_work("trips", *files)
    answers, rows = run_all(paths), []
    for k, path in enumerate(paths):
        v = trips[k // 2]
        for name in READERS:
            if name in answers[path]:
                note = compare(v, name, answers[path][name])
                if note:
                    rows.append((os.path.basename(path)[:-4], name, note))
    notes.append("- `round_trip`: the archives that zip_ref.py writes for the %d vectors with a result, with sizes in the local header and with "
                 "data descriptors, read by every reader and compared with the expected answer. The `InvalidEntry` vectors are rules for "
                 "a writer; no reader can speak on them." % len(trips))
    return notes, rows


def cell(text):
    text = "".join(c if " " <= c <= "~" else "?" for c in text.replace("|", "/"))
    return text.replace(WORK, "")


def main():
    vectors = [v for _, v in make_zip.VECTORS if v["function"] == "read"]
    _, paths = in_work("in", *[(v["id"] + ".zip", bytes.fromhex(v["input"]["args"]["archive_hex"])) for v in vectors])
    answers = run_all(paths)
    rows, weak, strong = [], [], 0
    for v, path in zip(vectors, paths):
        notes = {name: compare(v, name, answers[path][name]) for name in READERS if name in answers[path]}
        families = sorted({FAMILY.get(n, n) for n, note in notes.items() if note is None})
        if len(families) < 2:
            weak.append((v["id"], families))
        else:
            strong += 1
        want = v["expected"].get("error") or "%d entries" % len(v["expected"]["result"]["entries"])
        groups = {}
        for name, note in notes.items():
            if note:
                groups.setdefault(cell(note), []).append(name)
        if groups:
            rows.append((v["id"], want, " ".join(n for n in notes if notes[n] is None) or "none",
                         "; ".join("**%s** %s" % (", ".join(n), t) for t, n in groups.items())))
    small, trips = small_checks()
    made = writers()
    out = [HEAD.strip("\n"), ""]
    out += ["## Vectors that no two readers confirm", "",
            "%d of the %d `read` vectors are confirmed by two or more readers that share no code. These are not:" % (strong, len(vectors)), ""]
    missing = sorted({i for i, _ in weak} ^ set(WHY))
    if missing:
        raise SystemExit("WHY is out of date: %s" % missing)
    out += ["| Vector | Agrees | Why it stays |", "|---|---|---|"]
    out += ["| %s | %s | %s |" % (i, " ".join(f) or "none", WHY[i]) for i, f in weak]
    out += ["", "## Other functions", "", *small, ""]
    out += ["Readers that do otherwise on the archives of `round_trip`:", "", "| Archive | Reader | What it does |", "|---|---|---|"]
    out += ["| %s | %s | %s |" % (a, b, cell(c)) for a, b, c in trips]
    out += ["", "## Archives of ordinary writers", "", "Each was read with zip_ref.py, the implementation of the spec. The refused one is broken: its end record says that a",
            "ZIP64 end record exists, and there is none. Python, Go, Java, unzip, 7-Zip and BusyBox refuse it too.", "",
            "| Writer | Result |", "|---|---|", *["| %s | %s |" % r for r in made]]
    out += ["", "## Every `read` vector on which a reader differs", "", "| Vector | Answer | Agree | Others |", "|---|---|---|---|"]
    out += ["| %s | %s | %s | %s |" % r for r in rows]
    with open(os.path.join(HERE, "readers-zip.md"), "w") as f:
        f.write("\n".join(out) + "\n")
    print("confirmed %d of %d; not: %s" % (strong, len(vectors), " ".join(i for i, _ in weak)))
    print("\n".join(small))
    print("\n".join("%s: %s" % r for r in made))


if __name__ == "__main__":
    main()
