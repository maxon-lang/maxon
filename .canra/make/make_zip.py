#!/usr/bin/python3.12
"""Writes specs/canra/zip/zip.spec.md: the prose of zip_text.md, the shared parts of
names.py, and the test vectors.

Every archive is built here, byte by byte, from a description. The expected answer is made
from the same description: no reader and no implementation of the spec is asked.
"""
import json
import os
import struct
import sys
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import names  # noqa: E402

SPEC = os.path.join(HERE, "..", "specs", "canra", "zip", "zip.spec.md")
TEXT = os.path.join(HERE, "zip_text.md")

M16, M32, M64 = 0xFFFF, 0xFFFFFFFF, 0xFFFFFFFFFFFFFFFF
DATE = 41 << 9 | 3 << 5 | 4      # 2021-03-04
TIME = 5 << 11 | 6 << 5 | 4      # 05:06:08
FILE_ATTR = 0o100644 << 16
DIR_ATTR = 0o040755 << 16 | 0x10
LINK_ATTR = 0o120777 << 16
UNIX = 3 << 8 | 20

HELLO = b"hello"
ABC = b"abcabcabcabcabcabcabcabc\n"
BASES = (b"cagattttcatattatgcagaaaatctacttcgcctgatacgagtcggttat"
         b"cttcggatactgtatagtcccacctggtgatcctatgc\n")

# DEFLATE streams, written down. (bytes, what they inflate to; None = no valid stream.)
STREAMS = {
    "hello": ("cb48cdc9c90700", HELLO),                             # fixed codes
    "abc": ("4b4c4a4ec486b800", ABC),                                # fixed codes, one match
    "bases": ("1d8cb10d00300cc2f67e893cf000ffab109604c70ab2d2a0742aa6a00911c586d41096db3ce7f8c1b87507d044cfedb23fef03",
              BASES),                                                # dynamic codes
    "blocks": ("000200fdff6865010300fcff6c6c6f", HELLO),             # two stored blocks
    "sync": ("ca48cdc9c907000000ffff0300", HELLO),                   # a flush, then an empty last block
    "empty": ("0300", b""),
    "cut": ("cb48cdc9", None),                                       # "hello" without its end
    "reserved": ("07", None),                                        # block type 3
    "distance": ("4b04120000", None),                                # a match before the start of the output
    "length": ("010500fbff68656c6c6f", None),                        # a stored block, NLEN off by one
}


def le(fmt, *values):
    return struct.pack("<" + fmt, *values)


def extra_bytes(fields):
    return b"".join(le("HH", i, len(d)) + d for i, d in fields)


def z64(*values, disk=None):
    return (1, b"".join(le("Q", v) for v in values) + (b"" if disk is None else le("I", disk)))


def descriptor(form, crc, csize, usize):
    return (le("I", 0x08074B50) if form.startswith("sig") else b"") + le("I", crc) + \
        le("QQ" if form.endswith("64") else "II", csize, usize)


class Entry:
    """One entry. `local` and `central` replace header fields as written, `desc` is the form
    of a data descriptor, `skip` writes the directory entry only, at the place of `at`."""

    def __init__(self, name, content=b"", stream=None, *, utf8=False, date=DATE, time=TIME, made_by=UNIX,
                 attr=None, extra=(), comment=b"", kind=None, unicode_path=None, mtime=None, method=None,
                 data=None, local=None, central=None, desc=None, desc_bytes=None, gap=b"", pad=b"",
                 local_extra=b"", at=None, flags=0):
        self.name, self.content, self.utf8 = name, content, utf8
        self.date, self.time, self.made_by = date, time, made_by
        self.kind = kind or ("Directory" if name.endswith(b"/") else "File")
        self.attr = attr if attr is not None else {"Directory": DIR_ATTR, "Symlink": LINK_ATTR}.get(self.kind, FILE_ATTR)
        self.extra, self.comment = list(extra), comment
        self.unicode_path, self.mtime = unicode_path, mtime
        self.method = method if method is not None else (8 if stream else 0)
        self.data = data if data is not None else (bytes.fromhex(STREAMS[stream][0]) if stream else content)
        self.local, self.central = local or {}, central or {}
        self.desc, self.desc_bytes, self.gap, self.pad = desc, desc_bytes, gap, pad
        self.local_extra, self.at = local_extra, at
        self.crc = zlib.crc32(content)
        self.flags = flags | (0x800 if utf8 else 0) | (8 if desc or desc_bytes is not None else 0)

    def result(self):
        return {
            "name_hex": self.name.hex(), "utf8": self.utf8,
            "unicode_path_hex": None if self.unicode_path is None else self.unicode_path.hex(),
            "kind": self.kind, "method": self.method, "crc32": self.crc,
            "dos_date": self.date, "dos_time": self.time, "unix_mtime": self.mtime,
            "made_by": self.made_by, "external_attributes": self.attr,
            "extra": [{"id": i, "data_hex": d.hex()} for i, d in self.extra],
            "comment_hex": self.comment.hex(), "content_hex": self.content.hex(),
        }

    def local_bytes(self):
        f = dict(sig=0x04034B50, need=20, flags=self.flags, method=self.method, time=self.time, date=self.date,
                 crc=self.crc, csize=len(self.data), usize=len(self.content), name=self.name, extra=self.local_extra)
        if self.flags & 8:
            f.update(crc=0, csize=0, usize=0)
        f.update(self.local)
        out = le("IHHHHHIIIHH", f["sig"], f["need"], f["flags"], f["method"], f["time"], f["date"], f["crc"],
                 f["csize"], f["usize"], len(f["name"]), len(f["extra"])) + f["name"] + f["extra"] + self.data
        if self.desc_bytes is not None:
            out += self.desc_bytes
        elif self.desc:
            out += descriptor(self.desc, self.crc, len(self.data), len(self.content))
        return out

    def central_bytes(self, offset):
        f = dict(sig=0x02014B50, made_by=self.made_by, need=20, flags=self.flags, method=self.method,
                 time=self.time, date=self.date, crc=self.crc, csize=len(self.data), usize=len(self.content),
                 disk=0, internal=0, attr=self.attr, offset=offset, name=self.name,
                 extra=extra_bytes(self.extra) + self.pad, comment=self.comment)
        f.update(self.central)
        extra = f["extra"](offset) if callable(f["extra"]) else f["extra"]
        return le("IHHHHHHIIIHHHHHII", f["sig"], f["made_by"], f["need"], f["flags"], f["method"], f["time"],
                  f["date"], f["crc"], f["csize"], f["usize"], len(f["name"]), len(extra), len(f["comment"]),
                  f["disk"], f["internal"], f["attr"], f["offset"]) + f["name"] + extra + f["comment"]


def build(entries, comment=b"", *, prefix=b"", adjusted=False, order=None, dir_tail=b"", between=b"", tail=b"",
          before_dir=b"", end=None, zip64=None, locator=True):
    """The archive. `order` lists the file order of the local headers. `end` replaces fields of the end
    record; a value that is a function gets the right value. `zip64` (a dict, may be empty) adds the
    ZIP64 records and replaces fields of them; its key `ext` is the extensible data sector
    and `gap` is bytes between the record and the locator."""
    base = len(prefix) if adjusted else 0
    out, places = b"", {}
    for i in order or range(len(entries)):
        e = entries[i]
        if e.at is None:
            out += e.gap
            places[i] = base + len(out)
            out += e.local_bytes()
    out += before_dir
    start = base + len(out)
    directory = b""
    for i, e in enumerate(entries):
        directory += e.central_bytes(places[i] if e.at is None else places[e.at])
    directory += dir_tail
    out += directory + between

    def fields(right, changes):
        for key, value in (changes or {}).items():
            right[key] = value(right[key]) if callable(value) else value
        return right

    right = dict(disk=0, dir_disk=0, here=len(entries), total=len(entries), size=len(directory), offset=start)
    if zip64 is not None:
        ext, hole = zip64.get("ext", b""), zip64.get("gap", b"")
        r = fields(dict(right, sig=0x06064B50, rsize=44 + len(ext), ldisk=0, disks=1, place=base + len(out)),
                   {k: v for k, v in zip64.items() if k not in ("ext", "gap")})
        out += le("IQHHIIQQQQ", r["sig"], r["rsize"], UNIX | 45, 45, r["disk"], r["dir_disk"], r["here"],
                  r["total"], r["size"], r["offset"]) + ext + hole
        if locator:
            out += le("IIQI", 0x07064B50, r["ldisk"], r["place"], r["disks"])
    r = fields(dict(right, length=len(comment)), end)
    out += le("IHHHHIIH", 0x06054B50, r["disk"], r["dir_disk"], r["here"], r["total"], r["size"], r["offset"],
              r["length"]) + comment
    return prefix + out + tail


def dumps(obj):
    return json.dumps(obj, ensure_ascii=True)


VECTORS = []


def add(group, ident, function, args, expected, tags):
    VECTORS.append((group, {"id": ident, "function": function, "input": {"args": args}, "expected": expected,
                            "tags": tags}))


def good(ident, entries, *tags, comment=b"", archive=None, **kw):
    data = archive if archive is not None else build(entries, comment, **kw)
    add("read", "read-" + ident, "read", {"archive_hex": data.hex()},
        {"result": {"entries": [e.result() for e in entries], "comment_hex": comment.hex()}}, list(tags))


def bad(ident, error, entries, *tags, comment=b"", archive=None, **kw):
    data = archive if archive is not None else build(entries, comment, **kw)
    add("read-err", "read-err-" + ident, "read", {"archive_hex": data.hex()}, {"error": error}, ["reject", *tags])


def f(name="a.txt", content=HELLO, stream=None, **kw):
    return Entry(name.encode("latin-1"), content, stream, **kw)


def deflated(name="a.txt", stream="hello", **kw):
    return f(name, STREAMS[stream][1], stream, **kw)


def upath(name, text, version=1, crc=None):
    return (0x7075, le("BI", version, zlib.crc32(name) if crc is None else crc) + text)


def utime(flags, *times):
    return (0x5455, le("B", flags) + b"".join(le("i", t) for t in times))


def all_ones(*keep):
    ones = dict(disk=M16, dir_disk=M16, here=M16, total=M16, size=M32, offset=M32)
    return {k: v for k, v in ones.items() if k not in keep}


def zip64_offset(size_content):
    """Directory fields of an entry whose sizes and offset are all in its ZIP64 field."""
    n = len(size_content)
    return dict(csize=M32, usize=M32, offset=M32, extra=lambda at: extra_bytes([z64(n, n, at)]))


def make_read():
    # ---- plain archives
    good("empty", [], "empty", "edge")
    good("archive-comment", [], "empty", "comment", comment=b"no files")
    good("stored", [f(comment=b"first", central=dict(internal=1))], "stored", "comment")
    good("deflate-fixed", [deflated(stream="abc")], "deflate")
    good("deflate-dynamic", [deflated("bases", "bases")], "deflate")
    good("deflate-blocks", [deflated(stream="blocks"), deflated("b.txt", "sync")], "deflate")
    good("directory-order", [f("b"), f("a", b"world")], "order", "edge", order=[1, 0])
    good("empty-files", [f("a", b""), deflated("b", "empty")], "empty", "deflate", "edge")
    good("deflate-no-data", [f("a.txt", b"", method=8, data=b"")], "empty", "deflate", "edge")
    good("directories", [f("d/", b""), deflated("e/", "empty"), f("d/x")], "directory")
    good("directory-by-attribute", [f("d", b"", attr=DIR_ATTR, kind="File")], "directory", "edge")
    good("symlink", [f("s", b"a.txt", kind="Symlink"), deflated("t", "hello", kind="Symlink")], "symlink")
    good("symlink-other-host", [f("s", b"a.txt", attr=LINK_ATTR, made_by=20), f("t", b"a.txt", attr=LINK_ATTR, made_by=19 << 8 | 20)],
         "symlink", "edge")
    good("utf8", [Entry(b"\xc3\xa9", HELLO, utf8=True, comment=b"\xe2\x82\xac")], "utf8")
    good("raw-name", [Entry(b"\x82", HELLO, comment=b"\xff"), Entry(b"\xc3\xa9", HELLO)], "utf8", "edge")
    good("name-unchanged", [f("../a\\b"), f("/c//./d"), f("e\0f")], "names", "edge")
    good("name-empty", [f("")], "names", "edge")
    good("duplicate-names", [f("a"), f("a", b"world")], "names", "edge")
    good("dates", [f("a", date=0, time=0), f("b", date=M16, time=M16)], "time", "edge")
    good("crc-zero", [f(content=bytes.fromhex("9d0ad96d"))], "crc", "near-miss")
    # ---- extra fields
    n = b"a.txt"
    up = upath(n, b"\xc3\xa9.txt")
    good("unicode-path", [f(extra=[up], unicode_path=b"\xc3\xa9.txt")], "unicode-path")
    good("unicode-path-ignored", [f(extra=[upath(n, b"b", crc=1)]), f("b", extra=[upath(b"b", b"c", version=2)]),
                                  f("c", extra=[upath(b"c", b"\xff")])], "unicode-path", "edge")
    good("unicode-path-short", [f(extra=[(0x7075, b"\1\0\0\0")]), f("b", extra=[upath(b"b", b"")])], "unicode-path", "edge")
    good("unicode-path-local", [f(extra=[up], unicode_path=b"\xc3\xa9.txt", local_extra=extra_bytes([up]))],
         "unicode-path", "local-header")
    good("unicode-path-local-only", [f(extra=[], local_extra=extra_bytes([upath(n, n)]))], "unicode-path", "local-header", "edge")
    stale = [upath(n, b"b", crc=1), upath(n, b"b", version=2), upath(n, b"\xff"), (0x7075, b"\1\0\0\0")]
    good("unicode-path-local-ignored", [f(local_extra=extra_bytes(stale))], "unicode-path", "local-header", "edge")
    good("unicode-path-local-broken", [f(local_extra=extra_bytes([upath(n, b"b")])[:-1])],
         "unicode-path", "local-header", "edge")
    good("mtime", [f(extra=[utime(1, 1614834368)], mtime=1614834368)], "time", "extra")
    good("mtime-negative", [f(extra=[utime(3, -1)], mtime=-1)], "time", "extra", "edge")
    good("mtime-absent", [f(extra=[utime(2, 5)]), f("b", extra=[(0x5455, b"\1\0\0\0")]), f("c", extra=[(0x5455, b"")])],
         "time", "extra", "edge")
    good("extra-order", [f(extra=[(0xCAFE, b""), (0x9999, b"\1\2"), (0xCAFE, b"\3")])], "extra")
    good("extra-padding", [f(extra=[(0x9999, b"\1")], pad=b"\0\0\0")], "extra", "edge")
    good("local-differs", [f(extra=[utime(1, 7)], mtime=7, local_extra=extra_bytes([utime(3, 9, 9)]),
                             local=dict(need=10, date=0, time=0))], "local-header")
    good("zip64-local-plain-differs", [f(local=dict(usize=M32), local_extra=extra_bytes([z64(5, 4)]))],
         "zip64", "local-header", "edge")
    good("zip64-local-more", [f(local=dict(csize=M32, usize=M32), local_extra=extra_bytes([(1, le("QQQ", 5, 5, 0))]))],
         "zip64", "local-header", "edge")
    good("zip64-local-csize", [f(local=dict(csize=M32), local_extra=extra_bytes([z64(5, 5)]))], "zip64", "local-header")
    good("zip64-entry-disk", [f(extra=[(1, le("I", 0))], central=dict(disk=M16))], "zip64", "edge")
    good("symlink-mode-bits", [f("s", b"a.txt", kind="Symlink", attr=0o120755 << 16)], "symlink", "edge")
    good("mode-not-link", [f(attr=0o160755 << 16)], "symlink", "near-miss")
    good("local-extra-broken", [f(local_extra=b"\x99\x99\xff\xff\0"), f("b")], "local-header", "edge")
    good("flag-hints", [deflated(local=dict(flags=6))], "flags", "edge")
    # ---- data descriptors
    for form in ("sig32", "raw32", "sig64", "raw64"):
        good("descriptor-" + form, [deflated(desc=form), f("b")], "descriptor")
    good("descriptor-stated", [deflated(desc="sig32", local=dict(crc=zlib.crc32(HELLO), csize=7, usize=5)), f("b")],
         "descriptor", "edge")
    good("descriptor-stated-partly", [deflated(desc="sig32", local=dict(usize=5)), f("b")], "descriptor", "edge")
    good("descriptor-stored", [f(desc="sig32"), f("b")], "descriptor", "stored")
    good("descriptor-zip64-local", [deflated(desc="sig64", local=dict(csize=M32, usize=M32), local_extra=extra_bytes([z64(0, 0)]))],
         "descriptor", "zip64")
    good("descriptor-empty-file", [f("a", b"", desc="raw64"), f("b", b"", desc="raw32"), f("c")], "descriptor", "edge")
    # ---- where things lie
    good("prefix", [f(), f("b")], "prefix", prefix=b"#!/bin/sh\n")
    good("prefix-counted", [f(), f("b")], "prefix", prefix=b"#!/bin/sh\n", adjusted=True)
    good("prefix-empty", [], "prefix", "empty", "edge", prefix=b"#!/bin/sh\n")
    good("gaps", [f(gap=b"PK00"), f("b", gap=b"deleted")], "gap", before_dir=b"signing block")
    good("comment-signature", [f()], "comment", "near-miss", comment=b"PK\5\6 is a signature")
    near = build([], b"!!")
    good("comment-near-end-record", [f()], "comment", "near-miss", comment=near[:-1])
    good("directory-signature", [f()], "digital-signature", "edge", dir_tail=le("IH", 0x05054B50, 3) + b"sig")
    good("zip64-disk-count-zero", [f()], "zip64", "edge", zip64=dict(disks=0), end=all_ones())
    good("padding", [f()], "padding", comment=b"\0c", tail=bytes(40))
    good("padding-empty", [], "padding", "empty", "edge", tail=bytes(10))
    # ---- ZIP64
    good("zip64-end", [f(), f("b")], "zip64", zip64={}, end=all_ones())
    good("zip64-end-one-field", [f()], "zip64", zip64={}, end=dict(offset=M32))
    good("zip64-end-not-needed", [f()], "zip64", "edge", zip64={})
    good("zip64-end-extensible", [f()], "zip64", "edge", zip64=dict(ext=le("HI", 1, 4) + b"data"), end=all_ones())
    good("zip64-prefix", [f()], "zip64", "prefix", prefix=b"#!/bin/sh\n", zip64={}, end=all_ones())
    e = f(central=zip64_offset(HELLO), local=dict(csize=M32, usize=M32), local_extra=extra_bytes([z64(5, 5)]))
    e.extra = [z64(5, 5, 0)]
    good("zip64-entry", [e], "zip64")
    e = f("b", central=dict(offset=M32, extra=lambda at: extra_bytes([z64(at)])))
    e.extra = [z64(len(f().local_bytes()))]
    good("zip64-entry-offset", [f(), e], "zip64")
    good("zip64-entry-size", [f(extra=[z64(5)], central=dict(usize=M32), local=dict(usize=M32), local_extra=extra_bytes([z64(5, 5)]))], "zip64", "edge")
    good("zip64-entry-more", [f(extra=[z64(5, 5, 0)], central=dict(csize=M32, usize=M32))], "zip64", "edge")
    good("zip64-entry-all", [f(extra=[z64(5, 5, 0, disk=0)], central=dict(csize=M32, usize=M32, offset=M32, disk=M16))], "zip64", "edge")
    good("zip64-entry-not-needed", [f(extra=[z64(4, 6)])], "zip64", "edge")
    good("version-needed", [f(central=dict(need=100), local=dict(need=100))], "flags", "edge")


def make_read_errors():
    one = build([f()])
    bad("no-bytes", "NoEndRecord", None, "empty", archive=b"")
    bad("end-cut", "NoEndRecord", None, "truncated", archive=one[:-1])
    bad("end-cut-comment", "NoEndRecord", None, "truncated", "comment", archive=build([f()], b"comment")[:-1])
    bad("empty-directory-size", "BadStructure", [], "directory", "empty", "edge", end=dict(size=5))
    bad("trailing-byte", "NoEndRecord", None, "near-miss", archive=one + b"\n")
    # ---- structure
    bad("two-end-records", "BadStructure", [f()], "end-record", comment=build([]))
    bad("two-end-records-padding", "BadStructure", [f()], "end-record", "padding", comment=build([]) + bytes(3))
    bad("directory-too-early", "BadStructure", [f()], "directory", end=dict(offset=lambda v: v + 1))
    bad("empty-offset", "BadStructure", [], "directory", "empty", "near-miss", end=dict(offset=1))
    bad("directory-size-short", "BadStructure", [f()], "directory", end=dict(size=lambda v: v - 1))
    bad("directory-size-huge", "BadStructure", [f()], "directory", end=dict(size=0xFFFFFFFE))
    bad("count-low", "BadStructure", [f(), f("b")], "directory", end=dict(here=1, total=1))
    bad("count-high", "BadStructure", [f()], "directory", end=dict(here=2, total=2))
    bad("count-here", "BadStructure", [f()], "directory", end=dict(here=0))
    bad("directory-junk", "BadStructure", [f()], "directory", dir_tail=le("IH", 0x05054B51, 3) + b"sig")
    bad("directory-signature-size", "BadStructure", [f()], "digital-signature", dir_tail=le("IH", 0x05054B50, 2) + b"sig")
    bad("gap-after-directory", "BadStructure", [f()], "directory", between=b"junk")
    bad("central-signature", "BadStructure", [f(central=dict(sig=0x02014B51))], "directory")
    bad("local-signature", "BadStructure", [f(local=dict(sig=0x04034B51))], "local-header")
    bad("extra-overrun", "BadStructure", [f(central=dict(extra=le("HH", 0x9999, 3) + b"\1\2"))], "extra")
    bad("extra-repeated", "BadStructure", [f(extra=[upath(b"a.txt", b"b"), upath(b"a.txt", b"c")])], "extra")
    bad("extra-repeated-time", "BadStructure", [f(extra=[utime(1, 1), utime(1, 2)])], "extra")
    bad("name-not-utf8", "BadStructure", [Entry(b"\xe9", HELLO, utf8=True)], "utf8")
    bad("name-utf8-surrogate", "BadStructure", [Entry(b"\xed\xa0\x80", HELLO, utf8=True)], "utf8", "near-miss")
    bad("comment-not-utf8", "BadStructure", [Entry(b"a", HELLO, utf8=True, comment=b"\xe9")], "utf8")
    bad("directory-content", "BadStructure", [f("d/")], "directory-entry")
    # ---- ZIP64
    bad("zip64-no-locator", "BadStructure", [f()], "zip64", zip64={}, end=all_ones("disk", "dir_disk"), locator=False)
    bad("zip64-no-record", "BadStructure", [f()], "zip64", zip64=dict(sig=0x06064B51), end=all_ones())
    bad("zip64-place", "BadStructure", [f()], "zip64", zip64=dict(place=lambda v: v + 1), end=all_ones())
    bad("zip64-record-size", "BadStructure", [f()], "zip64", zip64=dict(rsize=45), end=all_ones())
    bad("zip64-disagree", "BadStructure", [f()], "zip64", zip64=dict(here=2, total=2))
    bad("zip64-disagree-end", "BadStructure", [f()], "zip64", zip64={}, end=dict(here=2, total=2))
    for side, change in (("", "end"), ("-record", "zip64")):
        for field, key, by in (("count-here", "here", 1), ("count", "total", 1), ("size", "size", -1), ("offset", "offset", -1)):
            if change == "end" or field.startswith("count"):
                ident = "zip64-disagree-" + field + side
            else:
                ident = "zip64-disagree-" + field + "-record"
            kw = dict(zip64={})
            kw[change] = {key: lambda v, by=by: v + by}
            bad(ident, "BadStructure", [f()], "zip64", **kw)
    bad("zip64-gap", "BadStructure", [f()], "zip64", zip64=dict(ext=b"", gap=bytes(4)), end=all_ones())
    bad("zip64-place-low", "BadStructure", [f()], "zip64", zip64=dict(place=lambda v: v - 1), end=all_ones())
    bad("zip64-place-huge", "BadStructure", [f()], "zip64", zip64=dict(place=M64), end=all_ones())
    bad("zip64-prefix-extensible", "BadStructure", [f()], "zip64", "prefix", prefix=b"#!/bin/sh\n",
        zip64=dict(ext=le("HI", 1, 4) + b"data"), end=all_ones())
    bad("zip64-local-repeated", "BadStructure", [f(local=dict(csize=M32, usize=M32), local_extra=extra_bytes([z64(5, 5), z64(5, 5)]))],
        "zip64", "local-header")
    bad("zip64-local-broken", "BadStructure", [f(local=dict(csize=M32, usize=M32), local_extra=extra_bytes([z64(5, 5)]) + le("HH", 0x9999, 0xFFFF))],
        "zip64", "local-header")
    bad("zip64-entry-no-field", "BadStructure", [f(central=dict(usize=M32))], "zip64")
    bad("zip64-entry-short", "BadStructure", [f(extra=[z64(5)], central=dict(usize=M32, csize=M32))], "zip64")
    bad("zip64-entry-ambiguous", "BadStructure", [deflated(extra=[z64(5, 7)], central=dict(csize=M32))], "zip64")
    bad("zip64-entry-repeated", "BadStructure", [f(extra=[z64(5, 5), z64(4, 4)], central=dict(csize=M32, usize=M32))], "zip64")
    bad("zip64-local-no-field", "BadStructure", [f(local=dict(csize=M32, usize=M32))], "zip64", "local-header")
    bad("zip64-local-short", "BadStructure", [f(local=dict(usize=M32), local_extra=extra_bytes([z64(5)]))], "zip64", "local-header")
    bad("zip64-false-locator", "BadStructure", [f(comment=le("IIQI", 0x07064B50, 0, 0, 1))], "zip64", "comment")
    # ---- split archives
    bad("split-disk", "SplitArchive", [f()], "split", end=dict(disk=1))
    bad("split-directory-disk", "SplitArchive", [f()], "split", end=dict(dir_disk=1))
    bad("split-entry", "SplitArchive", [f(central=dict(disk=1))], "split")
    bad("split-entry-zip64", "SplitArchive", [f(extra=[(1, le("I", 1))], central=dict(disk=M16))], "split", "zip64")
    bad("split-zip64-end-directory", "SplitArchive", [f()], "split", "zip64", zip64={}, end=dict(dir_disk=1))
    bad("split-zip64-disks", "SplitArchive", [f()], "split", "zip64", zip64=dict(disks=2), end=all_ones())
    bad("split-zip64-place", "SplitArchive", [f()], "split", "zip64", zip64=dict(ldisk=1), end=all_ones())
    bad("split-zip64-record", "SplitArchive", [f()], "split", "zip64", zip64=dict(disk=1), end=all_ones())
    bad("split-zip64-directory", "SplitArchive", [f()], "split", "zip64", zip64=dict(dir_disk=1), end=all_ones())
    bad("split-zip64-end", "SplitArchive", [f()], "split", "zip64", zip64={}, end=dict(disk=1))
    # ---- past the end
    size = len(build([f()]))
    bad("local-cut", "Truncated", [f(central=dict(offset=size - 29))], "truncated", "local-header")
    bad("local-name-cut", "Truncated", None, "truncated", "local-header", archive=one[:26] + le("H", M16) + one[28:])
    bad("data-past-end", "Truncated", [f(central=dict(csize=1000, usize=1000), local=dict(csize=1000, usize=1000))], "truncated")
    bad("offset-overflow", "Truncated", [f(extra=[z64(M64)], central=dict(offset=M32))], "truncated", "zip64", prefix=b"#")
    bad("size-overflow", "Truncated", [f(extra=[z64(M64, M64)], central=dict(csize=M32, usize=M32),
                                         local=dict(csize=M32, usize=M32), local_extra=extra_bytes([z64(M64, M64)]))],
        "truncated", "zip64")
    bad("local-at-directory", "BadStructure", [f(central=dict(offset=len(f().local_bytes())))], "local-header", "edge")
    bad("data-ends-at-end", "Overlap", [f(central=dict(csize=size - 35, usize=size - 35), local=dict(csize=size - 35, usize=size - 35))],
        "truncated", "overlap", "edge")
    # ---- local header against directory
    bad("local-name-into-directory", "HeaderMismatch", None, "local-header", "edge", archive=one[:26] + le("H", 40) + one[28:])
    bad("unicode-path-local", "HeaderMismatch", [f(extra=[upath(b"a.txt", b"\xc3\xa9.txt")], local_extra=extra_bytes([upath(b"a.txt", b"a.txt")]))],
        "local-header", "unicode-path")
    bad("unicode-path-local-before-broken", "HeaderMismatch", [f(local_extra=extra_bytes([upath(b"a.txt", b"b.txt")]) + le("HH", 0x9999, 9))],
        "local-header", "unicode-path")
    bad("unicode-path-local-only", "HeaderMismatch", [f(local_extra=extra_bytes([upath(b"a.txt", b"b.txt")]))], "local-header", "unicode-path")
    bad("descriptor-local-csize", "HeaderMismatch", [deflated(desc="sig32", local=dict(csize=4))], "descriptor")
    bad("local-name", "HeaderMismatch", [f(local=dict(name=b"b.txt"))], "local-header")
    bad("local-method", "HeaderMismatch", [deflated(local=dict(method=0))], "local-header")
    bad("local-encrypted", "HeaderMismatch", [f(local=dict(flags=1))], "local-header", "encryption")
    bad("central-encrypted", "HeaderMismatch", [f(central=dict(flags=1))], "local-header", "encryption")
    bad("local-bit-3", "HeaderMismatch", [f(local=dict(flags=8))], "local-header", "descriptor")
    bad("central-bit-3", "HeaderMismatch", [f(central=dict(flags=8))], "local-header", "descriptor")
    bad("local-bit-11", "HeaderMismatch", [f(local=dict(flags=0x800))], "local-header", "utf8")
    bad("local-bit-5", "HeaderMismatch", [f(local=dict(flags=0x20))], "local-header")
    bad("local-bit-6", "HeaderMismatch", [f(local=dict(flags=0x40))], "local-header", "encryption")
    bad("local-crc", "HeaderMismatch", [f(local=dict(crc=1))], "local-header", "crc")
    bad("local-csize", "HeaderMismatch", [f(local=dict(csize=4))], "local-header")
    bad("local-usize", "HeaderMismatch", [f(local=dict(usize=4))], "local-header")
    bad("local-zeros", "HeaderMismatch", [f(local=dict(crc=0, csize=0, usize=0))], "local-header")
    bad("local-zip64-size", "HeaderMismatch", [f(local=dict(csize=M32, usize=M32), local_extra=extra_bytes([z64(5, 4)]))], "local-header", "zip64")
    bad("descriptor-local-crc", "HeaderMismatch", [deflated(desc="sig32", local=dict(crc=1))], "descriptor", "crc")
    bad("descriptor-local-size", "HeaderMismatch", [deflated(desc="sig32", local=dict(usize=4))], "descriptor")
    bad("descriptor-crc", "HeaderMismatch", [deflated(desc_bytes=descriptor("sig32", 1, 7, 5))], "descriptor", "crc")
    bad("descriptor-csize", "HeaderMismatch", [deflated(desc_bytes=descriptor("sig32", zlib.crc32(HELLO), 6, 5))], "descriptor")
    bad("descriptor-usize", "HeaderMismatch", [deflated(desc_bytes=descriptor("raw32", zlib.crc32(HELLO), 7, 4))], "descriptor")
    bad("descriptor-missing", "HeaderMismatch", [deflated(desc_bytes=b""), f("b")], "descriptor")
    # ---- overlaps
    bad("overlap-same", "Overlap", [f(), f(at=0)], "overlap")
    inner = f("b")
    outer = f("a", inner.local_bytes())
    quoted = Entry(b"b", HELLO, at=0, central=dict(offset=30 + 1))
    bad("overlap-inside", "Overlap", [outer, quoted], "overlap")
    bad("overlap-by-one", "Overlap", [f("a", b"hello", data=b"hell", local=dict(csize=5), central=dict(csize=5)), f("b")], "overlap", "near-miss")
    bad("overlap-directory", "Overlap", [f(data=b"hell", local=dict(csize=5), central=dict(csize=5))], "overlap", "near-miss")
    # The content has the CRC-32 0x02014b50, so the directory entry begins as a descriptor of form 3 with
    # two sizes of 8: "made by" 8, "version needed" 0, flags 8, method 0.
    forged = bytes.fromhex("646573634ad12f67")
    assert zlib.crc32(forged) == 0x02014B50 and len(forged) == 8
    bad("overlap-descriptor", "Overlap", [f(content=forged, made_by=8, desc_bytes=b"", central=dict(need=0))], "overlap",
        "descriptor", "near-miss")
    # ---- what this spec does not read
    bad("encrypted", "Encrypted", [f(flags=1, data=bytes(12) + HELLO)], "encryption")
    bad("encrypted-strong", "Encrypted", [f(flags=0x40, data=bytes(12) + HELLO)], "encryption")
    bad("encrypted-method", "Encrypted", [f(flags=1, method=99, data=bytes(12) + HELLO)], "encryption", "precedence")
    bad("method-9", "UnsupportedMethod", [f(method=9)], "method")
    bad("patched", "UnsupportedMethod", [f(flags=0x20)], "method")
    # ---- contents
    bad("deflate-cut", "BadDeflate", [f(stream="cut")], "deflate", "truncated")
    bad("deflate-no-output-invalid", "BadDeflate", [f(content=b"", method=8, data=b"\xff\xff")], "deflate", "empty")
    bad("deflate-block-type", "BadDeflate", [f(stream="reserved")], "deflate")
    bad("deflate-distance", "BadDeflate", [f(stream="distance")], "deflate")
    bad("deflate-stored-length", "BadDeflate", [f(stream="length")], "deflate")
    bad("deflate-left-over", "BadDeflate", [f(method=8, data=bytes.fromhex(STREAMS["hello"][0]) + b"\0")], "deflate", "near-miss")
    bad("deflate-no-data", "BadDeflate", [f(method=8, data=b"")], "deflate", "empty")
    bad("stored-size", "SizeMismatch", [f(data=b"hello!")], "size", "stored")
    bad("deflate-longer", "SizeMismatch", [f(content=b"hell", stream="hello")], "size", "deflate")
    bad("deflate-shorter", "SizeMismatch", [f(content=b"hello!", stream="hello")], "size", "deflate")
    bad("deflate-size-huge", "SizeMismatch", [deflated(central=dict(usize=0xFFFFFFFE), local=dict(usize=0xFFFFFFFE))], "size", "deflate")
    bad("deflate-longer-then-cut", "SizeMismatch", [f(content=b"he", stream="cut")], "size", "deflate", "precedence")
    bad("deflate-shorter-left-over", "BadDeflate", [f(content=b"hello!", method=8, data=bytes.fromhex(STREAMS["hello"][0]) + b"\0")], "size", "deflate", "precedence")
    bad("crc", "CrcMismatch", [f(central=dict(crc=1), local=dict(crc=1))], "crc")
    bad("crc-stated-zero", "CrcMismatch", [f(central=dict(crc=0), local=dict(crc=0))], "crc", "edge")
    bad("crc-empty", "CrcMismatch", [f(content=b"", central=dict(crc=1), local=dict(crc=1))], "crc", "empty")
    # ---- which error wins
    crc1 = dict(crc=1)
    bad("order-structure-first", "HeaderMismatch", [f(central=crc1, local=crc1), f("b", local=dict(name=b"c"))], "precedence")
    bad("order-contents", "CrcMismatch", [f(central=crc1, local=crc1), f("b", method=9)], "precedence")
    bad("order-overlap-first", "Overlap", [f(method=9), f(method=9, at=0)], "precedence")
    bad("order-locals", "BadStructure", [f(local=dict(sig=1)), f("b", local=dict(name=b"c"))], "precedence")
    bad("order-disk", "BadStructure", [Entry(b"\xe9", utf8=True), f("b", central=dict(disk=1))], "precedence")


def make_small():
    for ident, data, crc, *tags in (
            ("empty", b"", 0, "empty", "edge"),
            ("check", b"123456789", 0xCBF43926, "check-value"),
            ("zero-byte", b"\0", 0xD202EF8D, "edge"),
            ("ones", b"\xff" * 4, 0xFFFFFFFF, "edge"),
            ("result-zero", bytes.fromhex("9d0ad96d"), 0, "edge"),
            ("all-bytes", bytes(range(256)), 0x29058C73, "long")):
        add("crc32", "crc32-" + ident, "crc32", {"data_hex": data.hex()}, {"result": crc}, tags)

    def when(ident, y, mo, d, h, mi, sec, *tags, sound=True):
        date, time = (y - 1980) << 9 | mo << 5 | d, h << 11 | mi << 5 | sec // 2
        want = {"result": dict(year=y, month=mo, day=d, hour=h, minute=mi, second=sec)} if sound else {"error": "InvalidTime"}
        add("dos-time", "dos-time-" + ident, "dos_time", {"date": date, "time": time}, want, list(tags) if sound else ["reject", *tags])

    when("plain", 2021, 3, 4, 5, 6, 8, "date")
    when("first", 1980, 1, 1, 0, 0, 0, "limit")
    when("last", 2107, 12, 31, 23, 59, 58, "limit")
    when("leap-2000", 2000, 2, 29, 12, 0, 0, "leap-year")
    when("err-zero", 1980, 0, 0, 0, 0, 0, "empty", sound=False)
    when("err-day-0", 2021, 3, 0, 5, 6, 8, "limit", sound=False)
    when("err-month-0", 2021, 0, 4, 5, 6, 8, "limit", sound=False)
    when("err-month-13", 2021, 13, 4, 5, 6, 8, "limit", sound=False)
    when("err-day-30", 2021, 2, 30, 5, 6, 8, "limit", sound=False)
    when("err-day-31", 2021, 4, 31, 5, 6, 8, "limit", sound=False)
    when("err-leap-2021", 2021, 2, 29, 5, 6, 8, "leap-year", sound=False)
    when("err-leap-2100", 2100, 2, 29, 5, 6, 8, "leap-year", sound=False)
    when("err-hour", 2021, 3, 4, 24, 0, 0, "limit", sound=False)
    when("err-minute", 2021, 3, 4, 5, 60, 0, "limit", sound=False)
    when("err-second", 2021, 3, 4, 5, 6, 60, "limit", sound=False)


NEW = ("name_hex", "utf8", "method", "dos_date", "dos_time", "made_by", "external_attributes", "extra", "comment_hex", "content_hex")


def trip(ident, entries, *tags, comment=b"", error=None):
    full = [e.result() for e in entries]
    args = {"entries": [{k: e[k] for k in NEW} for e in full], "comment_hex": comment.hex()}
    want = {"error": error} if error else {"result": {"entries": full, "comment_hex": comment.hex()}}
    add("round-trip-err" if error else "round-trip", "round-trip-" + ident, "round_trip", args, want, list(tags))


def make_round_trip():
    trip("empty", [], "empty", "edge")
    trip("stored", [f(comment=b"first")], "stored")
    trip("deflated", [f(content=ABC * 40, method=8)], "deflate")
    trip("deflated-short", [f(content=b"\xff", method=8)], "deflate", "edge")
    trip("no-content", [f("a", b""), f("b", b"", method=8)], "empty", "edge")
    trip("kinds", [f("d/", b""), f("d/f"), f("d/s", b"f", kind="Symlink"), f("e/", b"", method=8)], "directory", "symlink")
    trip("utf8", [Entry(b"\xc3\xa9", HELLO, utf8=True, comment=b"\xe2\x82\xac")], "utf8")
    trip("raw-names", [Entry(b"\x82", HELLO, comment=b"\xff"), Entry(b"\xc3\xa9", HELLO)], "utf8", "edge")
    trip("extra", [f(extra=[utime(1, 7), (0xCAFE, b""), (0xCAFE, b"\1\2\3")], mtime=7)], "extra", "time")
    trip("unicode-path", [f(extra=[upath(b"a.txt", b"\xc3\xa9.txt")], unicode_path=b"\xc3\xa9.txt")], "extra", "unicode-path")
    trip("numbers", [f("a", date=0, time=0, made_by=0, attr=0),
                     f("b", date=M16, time=M16, made_by=M16, attr=M32, extra=[(M16, b"")])], "limit")
    trip("same-name", [f("a"), f("a", b"world")], "names", "edge")
    trip("empty-name", [f("")], "names", "edge")
    trip("parent-name", [f("../x"), f("a/b:c"), f("1:a")], "names", "edge")
    trip("signatures-in-content", [f(content=build([f()])), f("b", b"PK\5\6")], "stored", "near-miss")
    trip("comment-locator", [f(comment=le("IIQI", 0x07064B50, 0, 0, 1))], "comment", "zip64", "edge")
    trip("comment-signature", [f()], "comment", "near-miss", comment=build([], b"!")[:-1])

    def refuse(ident, entries, *tags, **kw):
        trip("err-" + ident, entries, "reject", *tags, error="InvalidEntry", **kw)

    refuse("method", [f(method=12)], "method")
    refuse("directory-content", [f("d/")], "directory")
    refuse("absolute", [f("/a")], "names")
    refuse("drive", [f("c:a")], "names")
    refuse("backslash", [f("a\\b")], "names")
    refuse("name-not-utf8", [Entry(b"\xe9", utf8=True)], "utf8")
    refuse("comment-not-utf8", [Entry(b"a", utf8=True, comment=b"\xe9")], "utf8")
    refuse("extra-zip64", [f(extra=[z64(5, 5)])], "extra", "zip64")
    refuse("extra-repeated", [f(extra=[utime(1, 1), utime(1, 1)])], "extra")
    refuse("extra-repeated-path", [f(extra=[upath(b"a.txt", b"b"), upath(b"a.txt", b"b")])], "extra", "unicode-path")
    refuse("second-end-record", [f()], "comment", comment=build([], b"!"))
    refuse("date-range", [f(date=0x10000)], "limit")
    refuse("time-range", [f(time=0x10000)], "limit")
    refuse("made-by-range", [f(made_by=0x10000)], "limit")
    refuse("extra-id-range", [f(extra=[(0x10000, b"")])], "limit")
    refuse("attributes-range", [f(attr=0x100000000)], "limit")
    refuse("second-entry", [f("a"), f("b", method=12)], "method")


make_read()
make_read_errors()
make_small()
make_round_trip()


def text():
    with open(TEXT) as fh:
        out = fh.read()
    for key, value in names.sections("zip").items():
        slot = "{{names:%s}}\n" % key
        assert out.count(slot) == 1, slot
        out = out.replace(slot, value + ("" if key in ("notes", "choices", "test_vectors") else "\n"))
    for group in dict.fromkeys(g for g, _ in VECTORS):
        block = "```test-vectors\n" + "".join(dumps(v) + "\n" for g, v in VECTORS if g == group) + "```\n"
        slot = "{{vectors:%s}}\n" % group
        assert out.count(slot) == 1, slot
        out = out.replace(slot, block + "\n")
    assert "{{" not in out
    return out.replace("\n\n\n", "\n\n").rstrip("\n") + "\n"


if __name__ == "__main__":
    os.makedirs(os.path.dirname(SPEC), exist_ok=True)
    with open(SPEC, "w") as fh:
        fh.write(text())
