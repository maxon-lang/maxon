"""Writes ../specs/canra/tar/tar.spec.md from tar_text.md, the vectors below and names.py.

    /usr/bin/python3.12 make_tar.py

Every archive is built block by block from a description, and its answer is stated beside it by hand. Neither comes
from a tar library, and neither comes from tar_ref.py.
"""
import json, os, re

HERE = os.path.dirname(os.path.abspath(__file__))
SPEC = os.path.join(HERE, "../specs/canra/tar/tar.spec.md")

# ---- archives -------------------------------------------------------------------------------------------------------

BLOCK = 512
END = bytes(1024)


def octal(value, width):
    """The usual spelling: leading zeros, width - 1 digits, a NUL."""
    text = b"%0*o" % (width - 1, value)
    if len(text) != width - 1:
        raise ValueError("%d does not fit in %d octal digits" % (value, width - 1))
    return text + b"\0"


def base256(value, width):
    raw = bytearray((value % 256**width).to_bytes(width, "big"))
    raw[0] |= 0x80
    return bytes(raw)


FIELDS = [("name", 0, 100), ("mode", 100, 8), ("uid", 108, 8), ("gid", 116, 8), ("size", 124, 12), ("mtime", 136, 12),
          ("chksum", 148, 8), ("typeflag", 156, 1), ("linkname", 157, 100), ("magic", 257, 6), ("version", 263, 2),
          ("uname", 265, 32), ("gname", 297, 32), ("devmajor", 329, 8), ("devminor", 337, 8), ("prefix", 345, 155), ("pad", 500, 12)]
USTAR = dict(magic=b"ustar\0", version=b"00")
GNU = dict(magic=b"ustar ", version=b" \0")
V7 = dict(magic=b"", version=b"")


def sums(block):
    """The unsigned and the signed sum of a header, its checksum field counted as spaces."""
    b = block[:148] + b" " * 8 + block[156:]
    return sum(b), sum(x - 256 if x > 127 else x for x in b)


def header(name=b"a", typeflag=b"0", size=0, *, seal="unsigned", **given):
    """One header block. A number is written as octal(), bytes are the field itself, NUL-padded."""
    f = dict(USTAR, mode=0o644, uid=0, gid=0, mtime=0, name=name, typeflag=typeflag, size=size)
    if given.get("magic", b"ustar\0")[:5] == b"ustar":
        f.update(devmajor=b"0000000\0", devminor=b"0000000\0")
    f.update(given)
    block = bytearray(BLOCK)
    for key, at, width in FIELDS:
        v = f.pop(key, b"")
        v = octal(v, width) if isinstance(v, int) else v.ljust(width, b"\0")
        if len(v) != width:
            raise ValueError("%s is %d bytes" % (key, len(v)))
        block[at:at + width] = v
    if f:
        raise ValueError("no such field: %s" % list(f))
    if "chksum" not in given:
        block[148:156] = b"%06o\0 " % sums(block)[seal == "signed"]
    return bytes(block)


def pad(data):
    return data + bytes(-len(data) % BLOCK)


def record(key, value):
    """A PAX record; its length counts itself."""
    body = b" " + key + b"=" + value + b"\n"
    n = len(body) + 1
    while n != len(b"%d" % n) + len(body):
        n = len(b"%d" % n) + len(body)
    return b"%d" % n + body


def pax(records, typeflag=b"x", **given):
    """An extended header: records is a list of (key, value), or the bytes of the content."""
    data = records if isinstance(records, bytes) else b"".join(record(k, v) for k, v in records)
    return header(b"PaxHeader", typeflag, len(data), **given) + pad(data)


def long_name(text, typeflag=b"L", **given):
    return header(b"././@LongLink", typeflag, len(text), **dict(GNU, **given)) + pad(text)


def member(name=b"a", content=b"", **given):
    return header(name, given.pop("typeflag", b"0"), given.pop("size", len(content)), **given) + pad(content)

# ---- vectors --------------------------------------------------------------------------------------------------------

READ, ERRORS, NUMBERS, SUMS, RECORDS, TRIPS, REFUSED = ([] for _ in range(7))
ZERO = bytes(BLOCK)
KINDS = {b"1": "HardLink", b"2": "Symlink", b"3": "CharDevice", b"4": "BlockDevice", b"5": "Directory", b"6": "Fifo"}


def entry(name=b"a", content=b"", kind="File", *, link=None, mode=0o644, uid=0, gid=0, uname=b"", gname=b"", mtime="0",
          dev=(None, None), size=None):
    """The answer for one entry. The defaults are those of header()."""
    if kind != "File":
        content = None
    hexed = lambda b: None if b is None else b.hex()
    return {"name_hex": name.hex(), "kind": kind, "link_target_hex": hexed(link), "size": len(content or b""), "mode": mode,
            "uid": uid, "gid": gid, "uname_hex": uname.hex(), "gname_hex": gname.hex(), "mtime": mtime,
            "dev_major": dev[0], "dev_minor": dev[1], "content_hex": hexed(content)}


def read(key, archive, entries, tags, end="TwoZeroBlocks"):
    READ.append((key, "read", {"archive_hex": archive.hex()}, {"result": {"entries": entries, "end": end}}, tags))


def bad(key, archive, error, tags):
    ERRORS.append((key, "read", {"archive_hex": archive.hex()}, {"error": error}, tags + ["invalid"]))


def x(*records):
    return pax(list(records))


def g(*records):
    return pax(list(records), b"g")


# The archive's frame.
A, a = member(b"a", b"hello"), entry(b"a", b"hello")
B, b = member(b"b"), entry(b"b")
read("plain", member(b"dir/a.txt", b"hello\n", mode=0o640, uid=1000, gid=100, mtime=1234567890, uname=b"ann", gname=b"users") + END,
     [entry(b"dir/a.txt", b"hello\n", mode=0o640, uid=1000, gid=100, mtime="1234567890", uname=b"ann", gname=b"users")], ["ustar"])
read("empty", b"", [], ["end", "edge"], "None")
read("no-entries", END, [], ["end", "edge"])
read("only-one-zero", ZERO, [], ["end", "edge"], "OneZeroBlock")
read("end-none", A, [a], ["end"], "None")
read("end-one", A + ZERO, [a], ["end"], "OneZeroBlock")
read("after-end", A + END + b"any bytes", [a], ["end", "edge"])
read("entry-after-end", A + END + B + END, [a], ["end", "edge"])
read("size-512", member(b"f", b"x" * 512) + B + END, [entry(b"f", b"x" * 512), b], ["content"])
read("size-513", member(b"f", b"x" * 513) + B, [entry(b"f", b"x" * 513), b], ["content"], "None")
read("zero-content", member(b"f", bytes(600)) + B, [entry(b"f", bytes(600)), b], ["content", "edge"], "None")

# Kinds.
read("links", A + member(b"h", typeflag=b"1", linkname=b"a") + member(b"s", typeflag=b"2", linkname=b"../x", mode=0o777)
     + member(b"d", typeflag=b"5", mode=0o755) + END,
     [a, entry(b"h", kind="HardLink", link=b"a"), entry(b"s", kind="Symlink", link=b"../x", mode=0o777),
      entry(b"d", kind="Directory", mode=0o755)], ["kinds"])
read("devices", member(b"c", typeflag=b"3", devmajor=1, devminor=3) + member(b"d", typeflag=b"4", devmajor=8, devminor=0)
     + member(b"p", typeflag=b"6") + END,
     [entry(b"c", kind="CharDevice", dev=(1, 3)), entry(b"d", kind="BlockDevice", dev=(8, 0)), entry(b"p", kind="Fifo")], ["kinds"])
read("file-types", member(b"n", b"1", typeflag=b"\0") + member(b"c", b"2", typeflag=b"7") + END,
     [entry(b"n", b"1"), entry(b"c", b"2")], ["kinds"])
read("unknown-types", member(b"e", b"hello", typeflag=b"8") + member(b"z", b"!", typeflag=b"Z") + B + END,
     [entry(b"e", b"hello"), entry(b"z", b"!"), b], ["kinds", "unknown-type"])
read("slash-0", member(b"d/") + B + END, [entry(b"d/", kind="Directory"), b], ["kinds", "trailing-slash"])
read("slash-nul", member(b"d/", typeflag=b"\0", **V7) + B + END, [entry(b"d/", kind="Directory"), b], ["kinds", "trailing-slash"])
read("slash-7", member(b"d/", b"hi", typeflag=b"7") + B + END, [entry(b"d/", b"hi"), b], ["kinds", "trailing-slash", "near-miss"])
read("slash-final-name", x((b"path", b"f")) + member(b"f/", b"hi") + x((b"path", b"d/")) + member(b"d", typeflag=b"\0"),
     [entry(b"f", b"hi"), entry(b"d/", kind="Directory")], ["kinds", "trailing-slash", "pax"], "None")
read("directory-size", header(b"d", b"5", 5) + B + END, [entry(b"d", kind="Directory"), b], ["size", "kinds"])
read("size-ignored", header(b"s", b"2", 5, linkname=b"t") + header(b"c", b"3", 5) + header(b"k", b"4", 5) + header(b"p", b"6", 5) + B + END,
     [entry(b"s", kind="Symlink", link=b"t"), entry(b"c", kind="CharDevice", dev=(0, 0)), entry(b"k", kind="BlockDevice", dev=(0, 0)),
      entry(b"p", kind="Fifo"), b], ["size", "kinds"])

# Text fields and magic.
read("full-fields", member(b"n" * 100, prefix=b"p" * 155, uname=b"u" * 32, gname=b"g" * 32)
     + member(b"s", typeflag=b"2", linkname=b"t" * 100) + END,
     [entry(b"p" * 155 + b"/" + b"n" * 100, uname=b"u" * 32, gname=b"g" * 32), entry(b"s", kind="Symlink", link=b"t" * 100)], ["names", "ustar"])
read("bytes-after-nul", member(b"n\0junk", prefix=b"p\0junk", uname=b"u\0junk", gname=b"\0junk", linkname=b"target") + END,
     [entry(b"p/n", uname=b"u")], ["names", "ustar"])
read("prefix-slash", member(b"n", prefix=b"p/") + END, [entry(b"p//n")], ["names", "ustar", "edge"])
read("empty-name", member(b"") + B + END, [entry(b""), b], ["names", "edge"])
read("name-bytes", member(b"\xff\xe9 \n") + member(b"../../C:\\x") + END, [entry(b"\xff\xe9 \n"), entry(b"../../C:\\x")], ["names"])
read("version", member(b"n", prefix=b"p", version=b"\0\0") + member(b"o", prefix=b"q", version=b"01") + END, [entry(b"p/n"), entry(b"q/o")], ["magic"])
read("gnu-magic", member(b"n", uname=b"u", gname=b"g", prefix=b"14523770742\x0014523770742\0", **GNU) + END,
     [entry(b"n", uname=b"u", gname=b"g")], ["magic", "gnu"])
read("old-format", member(b"n", uname=b"u", gname=b"g", prefix=b"p", **V7) + member(b"c", typeflag=b"3", devmajor=1, devminor=2, **V7) + END,
     [entry(b"n"), entry(b"c", kind="CharDevice", dev=(0, 0))], ["magic", "old-format"])
read("magic-near", member(b"n", prefix=b"p", magic=b"ustar0", version=b"0\0") + member(b"o", prefix=b"p", magic=b"ustar ", version=b"00") + END,
     [entry(b"n"), entry(b"o")], ["magic", "near-miss"])

# Numbers and checksums.
read("spaces", header(b"n", b"0", b"          5 ", mode=b"   640 \0", uid=b"  1750 \0", gid=b"   144 \0", mtime=b"11145401322 ", **V7) + pad(b"hello") + B + END,
     [entry(b"n", b"hello", mode=0o640, uid=1000, gid=100, mtime="1234567890"), b], ["numbers", "old-format"])
read("blank-numbers", header(b"n", b"0", b"", mode=b"", uid=b" " * 8, gid=b" \0", mtime=b"") + B + END, [entry(b"n", mode=0), b], ["numbers", "edge"])
read("base-256", header(b"n", b"0", base256(5, 12), uid=base256(3000000, 8), gid=base256(-2, 8), mtime=base256(-1, 12), **GNU) + pad(b"hello") + B + END,
     [entry(b"n", b"hello", uid=3000000, gid=-2, mtime="-1"), b], ["numbers", "base-256"])
read("base-256-limits", member(b"n", mtime=base256(2**63 - 1, 12)) + member(b"o", mtime=base256(-2**63, 12)) + END,
     [entry(b"n", mtime="9223372036854775807"), entry(b"o", mtime="-9223372036854775808")], ["numbers", "base-256", "limit"])
read("mode-bits", member(b"n", mode=0o104755) + member(b"o", mode=base256(-1, 8)) + END, [entry(b"n", mode=0o4755), entry(b"o", mode=0o7777)], ["numbers", "mode"])
read("device-numbers", member(b"c", typeflag=b"3", devmajor=base256(3000000, 8), devminor=0o7777777) + END,
     [entry(b"c", kind="CharDevice", dev=(3000000, 0o7777777))], ["numbers", "kinds"])
read("device-field-of-file", A + member(b"n", devmajor=b"junk", devminor=b"9") + END, [a, entry(b"n")], ["numbers", "edge"])
read("signed-checksum", header(b"\xe9\xff\x80", seal="signed") + B + END, [entry(b"\xe9\xff\x80"), b], ["checksum"])
read("checksum-spelling", header(b"a", chksum=b"%07o\0" % sums(header(b"a"))[0]) + header(b"b", chksum=b"%6o \0" % sums(header(b"b"))[0])
     + header(b"c", chksum=b"%08o" % sums(header(b"c"))[0]) + END, [entry(b"a"), b, entry(b"c")], ["checksum"])

# PAX records.
read("pax-all", x((b"path", b"long/n"), (b"linkpath", b"far/t"), (b"uname", b"ann lee"), (b"gname", b"staff"), (b"uid", b"3000000"),
                  (b"gid", b"4000000"), (b"mtime", b"1234567890.25"))
     + member(b"n", typeflag=b"2", linkname=b"t", uid=1, gid=2, mtime=3, uname=b"u", gname=b"g") + B + END,
     [entry(b"long/n", kind="Symlink", link=b"far/t", uid=3000000, gid=4000000, uname=b"ann lee", gname=b"staff", mtime="1234567890.25"), b], ["pax"])
read("pax-bytes", x((b"path", b"\xc3\xa9\xe4\xb8\xad")) + member(b"n") + x((b"hdrcharset", b"BINARY"), (b"path", b"\xff\xe9")) + member(b"n"),
     [entry(b"\xc3\xa9\xe4\xb8\xad"), entry(b"\xff\xe9")], ["pax", "names"], "None")
hidden = member(b"hidden", b"!")
read("pax-size-larger", x((b"size", b"1024")) + header(b"f") + hidden + B, [entry(b"f", hidden), b], ["pax", "size", "desync"], "None")
read("pax-size-smaller", x((b"size", b"1")) + header(b"f", b"0", 1030) + pad(b"x") + B + END, [entry(b"f", b"x"), b], ["pax", "size", "desync"])
read("pax-size-zero", x((b"size", b"0")) + header(b"f", b"0", 512) + B + END, [entry(b"f"), b], ["pax", "size", "desync"])
read("pax-last-wins", x((b"path", b"one"), (b"uid", b"1"), (b"path", b"two")) + member(b"n") + END, [entry(b"two", uid=1)], ["pax"])
read("pax-ignored", x((b"comment", b"no\0te"), (b"atime", b"zzz"), (b"VENDOR.path", b"v"), (b"Path", b"P")) + A + END, [a], ["pax", "unknown-key"])
read("pax-value", x((b"path", b"a=b\n9 c=d\n")) + member(b"n") + END, [entry(b"a=b\n9 c=d\n")], ["pax", "edge"])
read("pax-length-forms", pax(b"0014 path=one\n") + member(b"n") + pax(b"10 uid=12\n") + member(b"o"), [entry(b"one"), entry(b"o", uid=12)], ["pax", "edge"], "None")
read("pax-no-records", pax(b"") + A + END, [a], ["pax", "edge"])
read("pax-nul", x((b"path", b"a\0b"), (b"linkpath", b"t\0"), (b"uname", b"\0u")) + member(b"n", typeflag=b"2") + END,
     [entry(b"a\0b", kind="Symlink", link=b"t\0", uname=b"\0u")], ["pax", "names"])
read("pax-empty-values", x((b"path", b""), (b"uname", b""), (b"gname", b""), (b"linkpath", b"")) + member(b"n", typeflag=b"2", linkname=b"t", uname=b"u", gname=b"g") + END,
     [entry(b"", kind="Symlink", link=b"")], ["pax", "empty-value"])
read("pax-replaces-junk", x((b"uid", b"7"), (b"gid", b"8")) + member(b"n", uid=b"junk", gid=b"junk") + END,
     [entry(b"n", uid=7, gid=8)], ["pax", "numbers"])
read("pax-replaces-size", x((b"size", b"5"), (b"mtime", b"9")) + header(b"n", b"0", b"junk", mtime=b"8.5") + pad(b"hello") + B + END,
     [entry(b"n", b"hello", mtime="9"), b], ["pax", "size", "numbers"])
read("pax-header-fields", A + pax([(b"path", b"p")], mode=b"junk", uid=b"junk", mtime=b"junk") + member(b"n") + END, [a, entry(b"p")], ["pax", "numbers", "edge"])
read("pax-times", x((b"mtime", b"-1.5")) + member(b"n") + x((b"mtime", b"-0.250")) + member(b"o"),
     [entry(b"n", mtime="-1.5"), entry(b"o", mtime="-0.25")], ["pax", "time"], "None")
read("pax-time-forms", x((b"mtime", b"007.")) + member(b"n") + x((b"mtime", b"-0.0")) + member(b"o"),
     [entry(b"n", mtime="7"), entry(b"o")], ["pax", "time", "edge"], "None")
read("pax-time-digits", x((b"mtime", b"1.1234567890120")) + member(b"n") + END, [entry(b"n", mtime="1.123456789012")], ["pax", "time"])
read("pax-time-limits", x((b"mtime", b"9223372036854775807.5")) + member(b"n") + x((b"mtime", b"-9223372036854775808.0")) + member(b"o"),
     [entry(b"n", mtime="9223372036854775807.5"), entry(b"o", mtime="-9223372036854775808")], ["pax", "time", "limit"], "None")
read("pax-id-limits", x((b"uid", b"9223372036854775807"), (b"gid", b"-9223372036854775808")) + member(b"n") + END,
     [entry(b"n", uid=2**63 - 1, gid=-2**63)], ["pax", "numbers", "limit"])

# Global records.
read("global", g((b"uname", b"G"), (b"mtime", b"9")) + member(b"n", uname=b"u") + x((b"uname", b"L")) + member(b"o") + member(b"p"),
     [entry(b"n", uname=b"G", mtime="9"), entry(b"o", uname=b"L", mtime="9"), entry(b"p", uname=b"G", mtime="9")], ["pax", "global"], "None")
read("global-per-key", g((b"uname", b"G"), (b"gname", b"K")) + g((b"uname", b"H")) + member(b"n") + END, [entry(b"n", uname=b"H", gname=b"K")], ["pax", "global"])
read("global-empty", g((b"uname", b"G")) + x((b"uname", b"")) + member(b"n", uname=b"u") + member(b"o", uname=b"u") + END,
     [entry(b"n"), entry(b"o", uname=b"G")], ["pax", "global", "empty-value"])
read("global-size", g((b"size", b"5")) + header(b"n") + pad(b"hello") + header(b"o") + pad(b"world") + END,
     [entry(b"n", b"hello"), entry(b"o", b"world")], ["pax", "global", "size", "desync"])
read("global-size-own", g((b"size", b"5")) + x((b"path", b"longer")) + header(b"n") + pad(b"hello") + END, [entry(b"longer", b"hello")], ["pax", "global", "size", "desync"])
read("local-global-entry", x((b"path", b"p")) + g((b"uname", b"G")) + member(b"n") + B, [entry(b"p", uname=b"G"), entry(b"b", uname=b"G")], ["pax", "global", "order"], "None")
read("global-only", g((b"comment", b"c")) + END, [], ["pax", "global", "end", "edge"])

# GNU long names.
long = b"d/" + b"n" * 99
read("long-name", long_name(long + b"\0") + member(long[:100], b"hi", **GNU) + B + END, [entry(long, b"hi"), b], ["gnu", "names"])
read("long-both", long_name(b"far\0", b"K") + long_name(b"lng\0") + member(b"n", typeflag=b"2", linkname=b"t", **GNU) + END,
     [entry(b"lng", kind="Symlink", link=b"far")], ["gnu", "names"])
read("long-both-reversed", long_name(b"lng\0") + long_name(b"far\0", b"K") + member(b"n", typeflag=b"1", linkname=b"t", **GNU) + END,
     [entry(b"lng", kind="HardLink", link=b"far")], ["gnu", "names", "order"])
read("long-no-nul", long_name(b"lng") + member(b"n", prefix=b"p") + long_name(b"one\0two\0") + member(b"o"), [entry(b"lng"), entry(b"one")], ["gnu", "names"], "None")
read("long-empty", long_name(b"") + member(b"n") + long_name(b"\0", b"K") + member(b"s", typeflag=b"2", linkname=b"t"),
     [entry(b""), entry(b"s", kind="Symlink", link=b"")], ["gnu", "names", "edge"], "None")
read("long-link-of-file", long_name(b"far\0", b"K") + A + B + END, [a, b], ["gnu", "edge"])
read("long-and-pax", long_name(b"lng\0") + x((b"uname", b"U"), (b"size", b"5")) + header(b"n") + pad(b"hello") + B + END,
     [entry(b"lng", b"hello", uname=b"U"), b], ["gnu", "pax"])

# Errors: Truncated.
bad("cut-1", A + b"b", "Truncated", ["truncated"])
bad("cut-511", (A + B)[:-1], "Truncated", ["truncated", "limit"])
bad("cut-content", A[:516], "Truncated", ["truncated"])
bad("cut-padding", A[:-1], "Truncated", ["truncated"])
bad("cut-zero-block", A + ZERO + bytes(100), "Truncated", ["truncated", "end"])
bad("cut-huge-size", header(b"f", b"0", base256(2**63 - 1, 12)) + END, "Truncated", ["truncated", "size", "limit"])
bad("cut-pax-records", x((b"path", b"p"))[:516], "Truncated", ["truncated", "pax", "precedence"])
bad("cut-after-pax", x((b"path", b"p")) + B[:300], "Truncated", ["truncated", "pax", "precedence"])

# LoneZeroBlock.
bad("lone-zero", A + ZERO + B + END, "LoneZeroBlock", ["end"])
bad("lone-zero-first", ZERO + A + END, "LoneZeroBlock", ["end"])

# BadChecksum.
bad("sum-off-by-one", A + header(b"b", chksum=b"%06o\0 " % (sums(header(b"b"))[0] + 1)) + END, "BadChecksum", ["checksum", "tamper"])
bad("sum-blank", header(b"b", chksum=b" " * 8) + END, "BadChecksum", ["checksum"])
bad("sum-not-octal", header(b"b", chksum=b"00%04o8\0" % sums(header(b"b"))[0]) + END, "BadChecksum", ["checksum", "numbers"])
bad("sum-base-256", header(b"b", chksum=base256(sums(header(b"b"))[0], 8)) + END, "BadChecksum", ["checksum", "base-256"])
bad("nearly-zero", A + bytes(511) + b"\1" + END, "BadChecksum", ["checksum", "end", "near-miss"])
bad("sum-before-number", header(b"b", b"S", b"junk", chksum=b"1") + END, "BadChecksum", ["checksum", "precedence"])

# BadNumber.
bad("number-mode", member(b"n", mode=b"rw-r--r-") + END, "BadNumber", ["numbers"])
bad("number-sign", member(b"n", gid=b"-000001\0") + END, "BadNumber", ["numbers"])
bad("number-size", header(b"n", b"0", b"0000000000x\0") + END, "BadNumber", ["numbers", "size"])
bad("number-negative-size", header(b"n", b"0", base256(-1, 12)) + END, "BadNumber", ["numbers", "size", "limit"])
bad("number-mtime-overflow", member(b"n", mtime=base256(2**63, 12)) + END, "BadNumber", ["numbers", "base-256", "limit"])
bad("number-first-byte", member(b"n", uid=b"\x81" + bytes(7)) + END, "BadNumber", ["numbers", "base-256"])
bad("number-device", member(b"n", typeflag=b"4", devminor=b"0000008\0") + END, "BadNumber", ["numbers", "kinds"])
bad("number-pax-other", x((b"uid", b"7")) + member(b"n", uid=b"junk", gid=b"junk") + END, "BadNumber", ["numbers", "pax", "near-miss"])
bad("number-directory-size", header(b"d", b"5", b"junk") + END, "BadNumber", ["numbers", "size", "kinds"])
bad("number-pax-header", header(b"PaxHeader", b"x", b"junk") + A + END, "BadNumber", ["numbers", "pax"])
bad("number-long-name", header(b"././@LongLink", b"L", base256(-1, 12), **GNU) + A + END, "BadNumber", ["numbers", "gnu"])
bad("number-before-size-rule", header(b"h", b"1", 5, linkname=b"a", mtime=b"junk") + END, "BadNumber", ["numbers", "precedence"])

# BadExtendedHeader: the shape of a record.
for key, data, tags in [
        ("record-no-newline", b"12 path=abcX", []), ("record-too-long", b"13 path=abc\n", ["limit"]), ("record-too-short", b"11 path=abc\n", ["limit"]),
        ("record-no-equals", b"8 pathb\n", []), ("record-no-space", b"11path=abc\n", []), ("record-empty-key", b"7 =abc\n", []),
        ("record-plus", b"+13 path=abc\n", []), ("record-leading-space", b" 13 path=abc\n", []),
        ("record-huge", b"18446744073709551628 path=abc\n", ["limit"]), ("record-nul-padding", b"12 path=abc\n\0\0\0\0", [])]:
    bad(key, pax(data) + A + END, "BadExtendedHeader", ["pax", "record"] + tags)
bad("record-global", pax(b"11 path=abc\n", b"g") + A + END, "BadExtendedHeader", ["pax", "record", "global"])
# Its value.
for key, k, value, tags in [
        ("value-size-empty", b"size", b"", ["size", "empty-value"]), ("value-size-negative", b"size", b"-1", ["size"]),
        ("value-size-overflow", b"size", b"9223372036854775808", ["size", "limit"]), ("value-size-decimal", b"size", b"5.0", ["size"]),
        ("value-uid-space", b"uid", b" 5", []), ("value-gid-overflow", b"gid", b"-9223372036854775809", ["limit"]),
        ("value-uid-plus", b"uid", b"+5", []),
        ("value-mtime-empty", b"mtime", b"", ["time", "empty-value"]), ("value-mtime-no-digit", b"mtime", b".5", ["time"]),
        ("value-mtime-exponent", b"mtime", b"1e3", ["time"]),
        ("value-mtime-overflow", b"mtime", b"9223372036854775808", ["time", "limit"]),
        ("value-mtime-below", b"mtime", b"-9223372036854775808.5", ["time", "limit"])]:
    bad(key, x((k, value)) + A + END, "BadExtendedHeader", ["pax", "value"] + tags)
bad("value-not-last", x((b"size", b"x"), (b"size", b"5")) + A + END, "BadExtendedHeader", ["pax", "value"])
# Its place.
bad("pax-then-end", A + x((b"path", b"p")) + END, "BadExtendedHeader", ["pax", "end"])
bad("pax-then-lone-zero", x((b"path", b"p")) + ZERO + A + END, "BadExtendedHeader", ["pax", "end", "precedence"])
bad("long-name-then-end", A + long_name(b"lng\0") + END, "BadExtendedHeader", ["gnu", "end"])
bad("long-link-then-nothing", A + long_name(b"lng\0", b"K"), "BadExtendedHeader", ["gnu", "end"])
bad("pax-twice", x((b"path", b"one")) + x((b"uname", b"U")) + A + END, "BadExtendedHeader", ["pax", "order"])
bad("long-name-twice", long_name(b"one\0") + long_name(b"two\0") + A + END, "BadExtendedHeader", ["gnu", "order"])
bad("long-name-and-path", long_name(b"lng\0") + x((b"path", b"p")) + A + END, "BadExtendedHeader", ["gnu", "pax", "order"])
bad("path-and-long-name", x((b"path", b"p")) + long_name(b"lng\0") + A + END, "BadExtendedHeader", ["gnu", "pax", "order"])
bad("global-path-and-long-name", g((b"path", b"p")) + long_name(b"lng\0") + A + END, "BadExtendedHeader", ["gnu", "pax", "global"])
bad("long-link-and-linkpath", long_name(b"far\0", b"K") + x((b"linkpath", b"p")) + member(b"s", typeflag=b"2", linkname=b"t", uid=b"junk") + END,
    "BadExtendedHeader", ["gnu", "pax", "precedence"])

# BadSize.
bad("hard-link-content", A + member(b"h", b"hello", typeflag=b"1", linkname=b"a") + B + END, "BadSize", ["size", "kinds"])
bad("hard-link-size", A + header(b"h", b"1", 5, linkname=b"a") + B + END, "BadSize", ["size", "kinds"])
bad("pax-size-symlink", x((b"size", b"5")) + member(b"s", typeflag=b"2", linkname=b"t") + B + END, "BadSize", ["size", "pax", "kinds"])
bad("pax-size-directory", x((b"size", b"512")) + member(b"d", typeflag=b"5") + hidden + END, "BadSize", ["size", "pax", "kinds", "desync"])
bad("pax-size-fifo", g((b"size", b"1")) + member(b"p", typeflag=b"6") + END, "BadSize", ["size", "pax", "global", "kinds"])
bad("slash-content", member(b"d/", b"hi") + B + END, "BadSize", ["size", "trailing-slash"])
bad("slash-nul-content", header(b"d/", b"\0", 5, **V7) + B + END, "BadSize", ["size", "trailing-slash"])
bad("size-rule-before-cut", header(b"h", b"1", 5, linkname=b"a"), "BadSize", ["size", "precedence"])

# Unsupported.
for t, tags in (("S", ["sparse"]), ("M", []), ("V", None), ("D", []), ("N", []), ("X", [])):
    if t == "V":        # a volume label is skipped, but not one that states content
        bad("label-size", member(b"VOL", b"hello", typeflag=b"V", **GNU) + A + END, "BadSize", ["size", "label"])
        continue
    bad("type-" + t.lower(), member(b"n", b"hello", typeflag=t.encode(), **(V7 if t == "X" else GNU)) + END, "Unsupported", ["unsupported"] + tags)
bad("type-before-number", header(b"n", b"S", b"junk", **GNU), "Unsupported", ["unsupported", "precedence"])
bad("sparse-map", x((b"GNU.sparse.map", b"10,5"), (b"GNU.sparse.size", b"20")) + A + END, "Unsupported", ["unsupported", "sparse", "pax"])
bad("sparse-version-1", x((b"path", b"p"), (b"GNU.sparse.major", b"1"), (b"GNU.sparse.minor", b"0"), (b"GNU.sparse.realsize", b"20"))
    + member(b"n", pad(b"1\n10\n5\n") + b"hello") + END, "Unsupported", ["unsupported", "sparse", "pax"])
bad("records-in-order", pax(record(b"GNU.sparse.major", b"1") + b"bad") + A + END, "Unsupported", ["unsupported", "pax", "precedence"])

# The GNU volume label. LABEL has the shape GNU tar writes: no magic, and only name, time, checksum and type.
LABEL = header(b"VOL", b"V", bytes(12), mode=b"", uid=b"", gid=b"", mtime=0o15313700771, **V7)
read("label", LABEL + A + END, [a], ["gnu", "label"])
read("label-alone", LABEL + END, [], ["gnu", "label", "edge"])
read("label-fields", header(b"d/", b"V", mode=b"junk", uid=b"junk", gid=b"junk", mtime=b"junk", linkname=b"t", **GNU) + A + END, [a], ["gnu", "label"])
read("label-global-size", g((b"size", b"5")) + LABEL + A + END, [a], ["gnu", "label", "pax", "global", "size"])
read("label-global-keyword", g((b"GNU.volume.label", b"VOL")) + A + END, [a], ["pax", "label", "global"])
bad("label-number-size", header(b"VOL", b"V", base256(-1, 12), **GNU) + A + END, "BadNumber", ["numbers", "size", "label"])
bad("label-after-pax", x((b"path", b"p")) + LABEL + A + END, "BadExtendedHeader", ["pax", "label", "order"])
bad("label-after-long-name", long_name(b"lng\0") + LABEL + A + END, "BadExtendedHeader", ["gnu", "label", "order"])
bad("label-after-long-link", long_name(b"far\0", b"K") + LABEL + member(b"s", typeflag=b"2", linkname=b"t") + END,
    "BadExtendedHeader", ["gnu", "label", "order"])
bad("label-after-pax-sized", x((b"path", b"p")) + header(b"VOL", b"V", 5, **GNU) + A + END, "BadExtendedHeader", ["pax", "label", "size", "precedence"])

# parse_number.
for key, field, value, tags in [
        ("octal", b"0000644\0", 0o644, []), ("leading-spaces", b"   755 \0", 0o755, []), ("space-end", b"0000755 ", 0o755, []), ("digit-after-nul", b"000\x00644\0", 0, ["after-nul"]), ("junk-after-nul", b" 0644\0-x", 0o644, ["after-nul"]),
        ("no-terminator", b"777777777777", 8**12 - 1, ["limit"]), ("all-spaces", b"        ", 0, ["blank"]),
        ("all-nul", bytes(12), 0, ["blank"]), ("space-nul", b"  \0  \0  ", 0, ["blank"]), ("no-bytes", b"", 0, ["blank", "edge"]),
        ("octal-max", b"0" + b"7" * 21, 2**63 - 1, ["limit"]),
        ("binary", b"\x80\0\0\0\0\0\x01\x02", 258, ["base-256"]), ("binary-negative", b"\xff" * 7 + b"\xfe", -2, ["base-256"]),
        ("binary-max", b"\x80\0\0\0\x7f" + b"\xff" * 7, 2**63 - 1, ["base-256", "limit"]),
        ("binary-min", b"\xff\xff\xff\xff\x80" + bytes(7), -2**63, ["base-256", "limit"]), ("binary-one-byte", b"\x80", 0, ["base-256", "edge"]),
        ("digit-8", b"0000648\0", None, []), ("minus", b"-000644\0", None, ["sign"]),
        ("digit-after-space", b"000 644\0", None, []), ("nul-first", b"\x00000644\0", None, []),
        ("tab", b"\t000644\0", None, []),
        ("octal-overflow", b"1" + b"0" * 21, None, ["limit"]), ("binary-81", b"\x81" + bytes(6) + b"\x05", None, ["base-256"]),
        ("binary-overflow", b"\x80\0\0\0\x80" + bytes(7), None, ["base-256", "limit"]),
        ("binary-underflow", b"\xff\xff\xff\xff\x7f" + b"\xff" * 7, None, ["base-256", "limit"])]:
    NUMBERS.append(("n-" + key, "parse_number", {"field_hex": field.hex()}, {"error": "BadNumber"} if value is None else {"result": value},
                    tags + (["invalid"] if value is None else []) or ["octal"]))

# checksum: the sums are worked out here by hand from the bytes that are not zero.
def checksum(key, block, unsigned, signed, tags):
    SUMS.append(("c-" + key, "checksum", {"header_hex": block.hex()}, {"result": {"unsigned": unsigned, "signed": signed}}, tags))


def sparse_block(*parts):
    block = bytearray(BLOCK)
    for at, data in parts:
        block[at:at + len(data)] = data
    return bytes(block)


checksum("zero", bytes(512), 256, 256, ["edge"])                                  # 8 * 32
checksum("ascii", sparse_block((0, b"abc"), (511, b"\x7f")), 677, 677, ["ascii"])            # 97 + 98 + 99 + 127 + 256
checksum("high-bytes", sparse_block((0, b"\x80\xff"), (500, b"\x7f")), 766, 254, ["signed"])  # 128 + 255 + 127 + 256; -128 - 1 + 127 + 256
checksum("field-ignored", sparse_block((147, b"A"), (148, b"\xff7777777"), (156, b"0")), 369, 369, ["checksum-field"])     # 65 + 48 + 256
checksum("all-ff", b"\xff" * 512, 128776, -248, ["signed", "limit"])              # 504 * 255 + 256; -504 + 256

# pax_record: the bytes are written out here, length included.
for key, k, v, expected, tags in [
        ("simple", b"path", b"a/b", b"12 path=a/b\n", []), ("empty-value", b"uname", b"", b"9 uname=\n", ["empty-value"]),
        ("shortest", b"k", b"", b"5 k=\n", ["edge"]), ("nine", b"ab", b"cde", b"9 ab=cde\n", ["limit"]), ("eleven", b"ab", b"cdef", b"11 ab=cdef\n", ["limit"]),
        ("99", b"path", b"x" * 90, b"99 path=" + b"x" * 90 + b"\n", ["limit"]), ("101", b"path", b"x" * 91, b"101 path=" + b"x" * 91 + b"\n", ["limit"]),
        ("999", b"path", b"x" * 989, b"999 path=" + b"x" * 989 + b"\n", ["limit"]), ("1001", b"path", b"x" * 990, b"1001 path=" + b"x" * 990 + b"\n", ["limit"]),
        ("special", b"a key", b"b=c\nd", b"15 a key=b=c\nd\n", ["edge"]), ("bytes", b"V.x", b"\xc3\xa9\xff\0", b"12 V.x=\xc3\xa9\xff\0\n", ["edge"]),
        ("no-key", b"", b"x", None, []), ("equals-in-key", b"a=b", b"c", None, []), ("equals-last", b"ab=", b"", None, [])]:
    RECORDS.append(("r-" + key, "pax_record", {"key_hex": k.hex(), "value_hex": v.hex()},
                    {"error": "InvalidRecord"} if expected is None else {"result_hex": expected.hex()}, tags + (["invalid"] if expected is None else []) or ["record"]))


# round_trip.
def given(e):
    return {k: v for k, v in e.items() if k != "size"}


def trip(key, entries, tags, result=None):
    TRIPS.append(("t-" + key, "round_trip", {"entries": [given(e) for e in entries]},
                  {"result": {"entries": result or entries, "end": "TwoZeroBlocks"}}, tags))


def refuse(key, e, tags, **change):
    REFUSED.append(("t-" + key, "round_trip", {"entries": [dict(given(e), **change)]}, {"error": "InvalidEntry"}, tags + ["invalid"]))


sym, hard, folder = entry(b"s", kind="Symlink", link=b"a"), entry(b"h", kind="HardLink", link=b"a"), entry(b"d/", kind="Directory", mode=0o755)
device = entry(b"c", kind="CharDevice", dev=(1, 3))
trip("plain", [entry(b"dir/a.txt", b"hello\n", mode=0o640, uid=1000, gid=100, mtime="1234567890", uname=b"ann", gname=b"users")], ["ustar"])
trip("no-entries", [], ["edge"])
trip("kinds", [a, hard, sym, folder, device, entry(b"b", kind="BlockDevice", dev=(8, 0)), entry(b"p", kind="Fifo")], ["kinds"])
trip("directory-no-slash", [entry(b"d", kind="Directory")], ["kinds", "trailing-slash"])
trip("name-100", [entry(b"n" * 100)], ["names", "limit"])
trip("name-101", [entry(b"n" * 101), entry(b"n")], ["names", "limit"])
trip("name-300", [entry(b"d/" * 100 + b"n" * 100, kind="Directory")], ["names"])
trip("target-100", [entry(b"s", kind="Symlink", link=b"t" * 100), entry(b"h", kind="HardLink", link=b"t" * 101)], ["names", "limit"])
trip("owner-names", [entry(b"a", uname=b"u" * 32, gname=b"g" * 33), entry(b"b", uname=b"\xc3\xa9")], ["names", "limit"])
trip("name-bytes", [entry(b"\xff\xe9\n =b" + b"\x80" * 100), entry(b"/../a\\b//c")], ["names"])
trip("ids", [entry(b"a", uid=2097151, gid=2097152), entry(b"b", uid=2**63 - 1, gid=-2)], ["numbers", "limit"])
trip("mtime", [entry(b"a", mtime="8589934591"), entry(b"b", mtime="8589934592"), entry(b"c", mtime="-1")], ["time", "limit"])
trip("mtime-fraction", [entry(b"a", mtime="1234567890.123456789"), entry(b"b", mtime="-0.75")], ["time"])
trip("mtime-canonical", [entry(b"a", mtime="01.50"), entry(b"b", mtime="-0")], ["time", "edge"], [entry(b"a", mtime="1.5"), entry(b"b", mtime="0")])
trip("device-limits", [entry(b"c", kind="CharDevice", dev=(2097151, 2097152)), entry(b"d", kind="BlockDevice", dev=(2**56 - 1, 0))], ["numbers", "limit"])
trip("tar-in-tar", [entry(b"in.tar", member(b"x")), entry(b"z", b"x" * 511), b], ["content"])
refuse("empty-name", entry(b""), ["names"])
refuse("nul-in-name", entry(b"a\0b"), ["names"])
refuse("nul-in-target", entry(b"s", kind="Symlink", link=b"a\0"), ["names"])
refuse("nul-in-uname", entry(b"a", uname=b"u\0"), ["names"])
refuse("file-slash", entry(b"a/", b"x"), ["names", "trailing-slash"])
refuse("no-target", hard, ["kinds"], link_target_hex=None)
refuse("empty-target", sym, ["kinds"], link_target_hex="")
refuse("target-of-file", a, ["kinds"], link_target_hex="62")
refuse("no-content", a, ["content"], content_hex=None)
refuse("content-of-directory", folder, ["content"], content_hex="")
refuse("mode-4096", a, ["numbers", "limit"], mode=4096)
refuse("uid-overflow", a, ["numbers", "limit"], uid=2**63)
refuse("mtime-text", a, ["time"], mtime="1e3")
refuse("mtime-overflow", a, ["time", "limit"], mtime="9223372036854775808")
refuse("device-of-file", a, ["kinds"], dev_major=1, dev_minor=3)
refuse("no-device", device, ["kinds"], dev_minor=None)
refuse("device-overflow", device, ["numbers", "limit"], dev_major=2**56)

# Added after a review. They stand at the end of their lists, so that the ids above do not move.

# Continued volumes of the pax format, and the Solaris types.
bad("volume-continued", g((b"GNU.volume.filename", b"big"), (b"GNU.volume.size", b"11056"), (b"GNU.volume.offset", b"9184"))
    + member(b"src/GNUFileParts/big.2", b"tail") + END, "Unsupported", ["unsupported", "volume", "pax", "global"])
bad("volume-size", g((b"GNU.volume.size", b"11056")) + A + END, "Unsupported", ["unsupported", "volume", "pax", "global"])
bad("type-a", member(b"n", b"0000000\0user::rw-\0", typeflag=b"A") + A + END, "Unsupported", ["unsupported", "solaris"])
bad("type-e", member(b"n", b"attributes", typeflag=b"E") + A + END, "Unsupported", ["unsupported", "solaris"])

# A field that is ignored for its value, and the fields that no record replaces.
NEGATIVE = base256(-1, 12)
bad("symlink-negative-field-size", header(b"s", b"2", NEGATIVE, linkname=b"t") + END, "BadNumber", ["numbers", "size", "kinds"])
read("symlink-size-record-over-bad-field", x((b"size", b"0")) + header(b"s", b"2", b"x" * 12, linkname=b"t") + B + END,
     [entry(b"s", kind="Symlink", link=b"t"), b], ["pax", "size", "numbers"])
bad("mode-record-ignored", x((b"mode", b"7"), (b"devmajor", b"9")) + member(b"n", mode=b"000064x\0") + END, "BadNumber", ["pax", "numbers", "unknown-key"])

# Records, extensions and labels.
bad("dup-k", long_name(b"one\0", b"K") + long_name(b"two\0", b"K") + member(b"s", typeflag=b"2", linkname=b"t") + END,
    "BadExtendedHeader", ["gnu", "order"])
bad("k-global-linkpath", g((b"linkpath", b"p")) + long_name(b"far\0", b"K") + member(b"s", typeflag=b"2", linkname=b"t") + END,
    "BadExtendedHeader", ["gnu", "pax", "global"])
bad("empty-x-then-end", pax(b"") + END, "BadExtendedHeader", ["pax", "end", "edge"])
bad("length-0", pax(b"0 path=abc\n") + A + END, "BadExtendedHeader", ["pax", "record", "limit"])
bad("length-only-digits", pax(b"12") + A + END, "BadExtendedHeader", ["pax", "record"])
bad("mtime-low", x((b"mtime", b"-9223372036854775809")) + A + END, "BadExtendedHeader", ["pax", "value", "time", "limit"])
bad("mtime-two-points", x((b"mtime", b"1.2.3")) + A + END, "BadExtendedHeader", ["pax", "value", "time"])
bad("mtime-letter", x((b"mtime", b"1.5x")) + A + END, "BadExtendedHeader", ["pax", "value", "time"])
bad("global-bad-value", g((b"size", b"x")) + A + END, "BadExtendedHeader", ["pax", "value", "global"])
bad("global-sparse", g((b"GNU.sparse.major", b"1")) + A + END, "Unsupported", ["unsupported", "sparse", "pax", "global"])
read("old-format-pax-uname", x((b"uname", b"U"), (b"gname", b"G")) + member(b"n", **V7) + END, [entry(b"n", uname=b"U", gname=b"G")], ["pax", "old-format"])
read("label-keeps-global", g((b"uname", b"G")) + LABEL + member(b"n") + END, [entry(b"n", uname=b"G")], ["pax", "label", "global"])
bad("label-size-bad", header(b"VOL", b"V", b"0000000000x\0", **GNU) + A + END, "BadNumber", ["numbers", "size", "label"])

# Numbers, checksum and sizes.
bad("devmajor-bad", member(b"c", typeflag=b"3", devmajor=b"000000x\0") + END, "BadNumber", ["numbers", "kinds"])
bad("checksum-then-junk", header(b"b", chksum=b"%06ox\0" % sums(header(b"b"))[0]) + END, "BadChecksum", ["checksum", "near-miss"])
for key, block, tags in [("hardlink", header(b"h", b"1", linkname=b"a"), ["kinds"]), ("dirname", header(b"d/"), ["trailing-slash"]),
                         ("char", header(b"c", b"3"), ["kinds"])]:
    bad(key + "-size-record", x((b"size", b"5")) + block + pad(b"hello") + END, "BadSize", ["size", "pax"] + tags)
read("hardlink-record-0", x((b"size", b"0")) + header(b"h", b"1", 5, linkname=b"a") + B + END,
     [entry(b"h", kind="HardLink", link=b"a"), b], ["pax", "size", "kinds"])
read("dirname-record-0", x((b"size", b"0")) + header(b"d/", b"0", 5) + B + END, [entry(b"d/", kind="Directory"), b], ["pax", "size", "trailing-slash"])
read("unknown-type-slash", member(b"d/", b"hi", typeflag=b"Z") + B + END, [entry(b"d/", b"hi"), b], ["kinds", "unknown-type", "trailing-slash"])
NUMBERS.append(("n-ff-alone", "parse_number", {"field_hex": "ff"}, {"result": -1}, ["base-256", "edge"]))

# What a writer refuses.
refuse("symlink-slash", sym, ["names", "trailing-slash"], name_hex=b"s/".hex())
refuse("nul-in-gname", entry(b"a", gname=b"g\0"), ["names"])
refuse("symlink-null", sym, ["kinds"], link_target_hex=None)
refuse("gid-overflow", a, ["numbers", "limit"], gid=2**63)
refuse("mode-negative", a, ["numbers", "limit"], mode=-1)
refuse("no-major", device, ["kinds"], dev_major=None)
refuse("major-of-file", a, ["kinds"], dev_major=0)
refuse("minor-of-file", a, ["kinds"], dev_minor=0)
refuse("major-negative", device, ["numbers", "limit"], dev_major=-1)
refuse("minor-negative", device, ["numbers", "limit"], dev_minor=-1)
refuse("minor-overflow", device, ["numbers", "limit"], dev_minor=2**56)

GROUPS = [("read", "read-%03d", READ), ("read errors", "read-err-%03d", ERRORS), ("parse_number", "parse-number-%03d", NUMBERS),
          ("checksum", "checksum-%03d", SUMS), ("pax_record", "pax-record-%03d", RECORDS), ("round_trip", "round-trip-%03d", TRIPS),
          ("round_trip errors", "round-trip-err-%03d", REFUSED)]


def vectors():
    """[(group, key, vector)] in the order of the file, without check_names."""
    out, seen = [], set()
    for group, pattern, rows in GROUPS:
        for i, (key, function, args, expected, tags) in enumerate(rows):
            if key in seen:
                raise SystemExit("two vectors named " + key)
            seen.add(key)
            out.append((group, key, {"id": pattern % (i + 1), "function": function, "input": {"args": args}, "expected": expected,
                                     "tags": list(dict.fromkeys(tags))}))
    return out


def main():
    import names
    rows = vectors()
    ids = {key: v["id"] for _, key, v in rows}
    used = set()

    def one(m):
        used.add(m[1])
        return "`%s`" % ids[m[1]]

    with open(os.path.join(HERE, "tar_text.md")) as f:
        text = f.read()
    text = re.sub(r"\[\[([a-z0-9-]+)\]\]", one, text)
    for group, _, _ in GROUPS:
        lines = "\n".join(json.dumps(v) for g, _, v in rows if g == group)
        mark = "{{vectors %s}}" % group
        if text.count(mark) != 1:
            raise SystemExit("no place for " + mark)
        text = text.replace(mark, "```test-vectors\n%s\n```" % lines)
    for key, part in names.sections("tar").items():
        mark = "{{names %s}}" % key
        if text.count(mark) != 1:
            raise SystemExit("no place for " + mark)
        text = text.replace(mark, part.strip("\n"))
    if "{{" in text or "[[" in text.split("## Test Vectors")[0].replace("[[NameFlag]]", ""):
        raise SystemExit("a mark is left over")
    os.makedirs(os.path.dirname(SPEC), exist_ok=True)
    with open(SPEC, "w") as f:
        f.write(text)
    print("%d vectors, %d of them check_names" % (len(rows) + len(names.vectors("tar")), len(names.vectors("tar"))))


if __name__ == "__main__":
    main()
