#!/usr/bin/python3.12
"""Writes specs/canra/gzip/gzip.spec.md: the prose of gzip_text.md and the test vectors.

Every file is built here, byte by byte, from a description of its members: the header fields, a
DEFLATE stream written down as hex with its content, and the trailer. The expected answer is made
from the same description: no reader and no implementation of the spec is asked.
"""
import json
import os
import struct
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
SPEC = os.path.join(HERE, "..", "specs", "canra", "gzip", "gzip.spec.md")
TEXT = os.path.join(HERE, "gzip_text.md")

HELLO = b"hello"
ABC = b"abcabcabcabcabcabcabcabc\n"
BASES = (b"cagattttcatattatgcagaaaatctacttcgcctgatacgagtcggttat"
         b"cttcggatactgtatagtcccacctggtgatcctatgc\n")

# DEFLATE streams, written down. (bytes, what they inflate to; None = no valid stream.)
STREAMS = {
    "hello": ("cb48cdc9c90700", HELLO),                             # fixed codes
    "hello-padded": ("cb48cdc9c907fc", HELLO),                      # the same, the 6 unused bits set
    "abc": ("4b4c4a4ec486b800", ABC),                                # fixed codes, one match
    "near": ("4b040200", b"aaaa"),                                   # "a", then 3 bytes from 1 back
    "bases": ("1d8cb10d00300cc2f67e893cf000ffab109604c70ab2d2a0742aa6a00911c586d41096db3ce7f8c1b87507d044cfedb23fef03",
              BASES),                                                # dynamic codes
    "stored": ("010500faff68656c6c6f", HELLO),                       # one stored block
    "flush": ("ca48cdc9c907000000ffff0300", HELLO),                  # a flush, then an empty last block
    "empty": ("0300", b""),
    "reserved": ("07", None),                                        # block type 3
    "length": ("010500fbff68656c6c6f", None),                        # a stored block, NLEN off by one
    "table": ("f50000", None),                                       # a dynamic block that states 287 codes
    "symbol": ("1b0300", None),                                      # the length symbol 286
    "far": ("4b044200", None),                                       # "a", then a match from 2 back
}

ALL_BYTES = bytes(range(256))


def le(fmt, *values):
    return struct.pack("<" + fmt, *values)


def stored(data):
    """`data` as one stored block that is the last one."""
    assert len(data) <= 0xFFFF
    return b"\x01" + le("HH", len(data), len(data) ^ 0xFFFF) + data


class Member:
    """One member. `flags` adds bits to the FLG byte. `header_crc` is False, True (the right value),
    "fixed" (the CRC of the first 10 bytes only) or a number to add to the right value. `crc` and
    `size` replace the trailer's fields. With `stream` None the content is put in a stored block."""

    def __init__(self, stream="hello", *, text=False, mtime=0, xfl=0, os=255, extra=None, name=None, comment=None,
                 header_crc=False, flags=0, magic=b"\x1f\x8b", method=8, crc=None, size=None, content=None):
        data, inflated = STREAMS[stream] if stream else (None, content)
        self.data = bytes.fromhex(data) if data is not None else stored(content)
        self.content = inflated if content is None else content
        self.text, self.mtime, self.xfl, self.os = text, mtime, xfl, os
        self.extra, self.name, self.comment = extra, name, comment
        self.header_crc, self.flags, self.magic, self.method = header_crc, flags, magic, method
        self.crc, self.size = crc, size

    def parts(self):
        """The member as a list of (name, bytes), in file order."""
        flg = self.flags | bool(self.text) | (2 if self.header_crc is not False else 0) | \
            (4 if self.extra is not None else 0) | (8 if self.name is not None else 0) | \
            (16 if self.comment is not None else 0)
        out = [("id1", self.magic[:1]), ("id2", self.magic[1:]), ("cm", bytes([self.method])), ("flg", bytes([flg])),
               ("fixed", le("IBB", self.mtime, self.xfl, self.os))]
        if self.extra is not None:
            out += [("xlen", le("H", len(self.extra))), ("extra", self.extra)]
        if self.name is not None:
            out += [("name", self.name), ("name0", b"\0")]
        if self.comment is not None:
            out += [("comment", self.comment), ("comment0", b"\0")]
        if self.header_crc is not False:
            head = b"".join(b for _, b in out)
            if self.header_crc == "fixed":
                value = zlib.crc32(head[:10])
            else:
                value = zlib.crc32(head) + (0 if self.header_crc is True else self.header_crc)
            out.append(("hcrc", le("H", value & 0xFFFF)))
        content = self.content or b""
        out += [("deflate", self.data),
                ("crc", le("I", zlib.crc32(content) if self.crc is None else self.crc)),
                ("size", le("I", len(content) if self.size is None else self.size))]
        return out

    def bytes(self):
        return b"".join(b for _, b in self.parts())

    def cut(self, part, keep=0):
        """The member's bytes up to `keep` bytes of the part with this name."""
        out = b""
        for name, b in self.parts():
            if name == part:
                assert keep == 0 or keep < len(b), (part, keep)
                return out + b[:keep]
            out += b
        raise KeyError(part)

    def result(self):
        assert self.content is not None
        out = {"text": self.text, "mtime": self.mtime, "xfl": self.xfl, "os": self.os}
        for key, value in (("extra", self.extra), ("name", self.name), ("comment", self.comment),
                           ("content", self.content)):
            out[key + "_hex"] = None if value is None else value.hex()
        return out


VECTORS = []


def add(group, vector_id, function, args, expected, tags):
    VECTORS.append((group, {"id": vector_id, "function": function, "input": {"args": args}, "expected": expected,
                            "tags": tags}))


def ok(name, members, *tags, limit=None):
    args = {"data_hex": b"".join(m.bytes() for m in members).hex(), "limit": limit}
    add("read", "read-" + name, "read", args, {"result": {"members": [m.result() for m in members]}}, list(tags))


def bad(name, data, error, *tags, limit=None):
    add("read-err", "read-err-" + name, "read", {"data_hex": data.hex(), "limit": limit}, {"error": error},
        ["error", *tags])


def make_read():
    M = Member

    # one member: the fixed fields
    ok("minimal", [M()], "header")
    ok("content-empty", [M("empty")], "header")
    ok("text-flag", [M(None, text=True, content=b"a\r\nb\n\x00\xff")], "header", "flags")
    ok("mtime", [M(mtime=1609459200)], "header", "mtime")
    ok("mtime-high-bit", [M(mtime=0x80000000)], "header", "mtime")
    ok("mtime-max", [M(mtime=0xFFFFFFFF)], "header", "mtime")
    ok("xfl-slowest-unix", [M(xfl=2, os=3)], "header")
    ok("xfl-fastest-fat", [M(xfl=4, os=0)], "header")
    ok("xfl-os-unassigned", [M(xfl=255, os=200)], "header")

    # the optional fields
    sub = b"Ap" + le("H", 3) + b"abc"
    ok("extra", [M(extra=sub)], "header", "extra")
    ok("extra-empty", [M(extra=b"")], "header", "extra")
    ok("extra-300", [M(extra=b"Lg" + le("H", 296) + bytes(i % 251 for i in range(296)))], "header", "extra")
    ok("extra-broken-subfield", [M(extra=b"Ap" + le("H", 200) + b"abc")], "header", "extra")
    ok("name", [M(name=b"hello.txt")], "header", "name")
    ok("name-empty", [M(name=b"")], "header", "name")
    ok("name-latin1", [M(name=b"caf\xe9 \x80\xff.txt")], "header", "name", "latin-1")
    ok("name-path", [M(name=b"../a/b\\c")], "header", "name")
    ok("name-511", [M(name=b"n" * 511)], "header", "name", "long")
    ok("name-512", [M(name=b"n" * 512)], "header", "name", "long")
    ok("comment", [M(comment=b"a comment")], "header", "comment")
    ok("comment-empty", [M(comment=b"")], "header", "comment")
    ok("comment-latin1-lines", [M(comment=b"line one\nzw\xf6lf \xb5\r\n")], "header", "comment", "latin-1")
    ok("comment-long", [M(comment=b"long " * 200)], "header", "comment", "long")

    # the header CRC
    everything = dict(text=True, mtime=1609459200, xfl=2, os=3, extra=sub, name=b"a.txt", comment=b"about a")
    ok("header-crc", [M(header_crc=True)], "header", "header-crc")
    ok("all-flags", [M(header_crc=True, **everything)], "header", "flags", "header-crc")
    ok("empty-fields-header-crc", [M(extra=b"", name=b"", comment=b"", header_crc=True)], "header", "flags",
       "header-crc")

    # the data
    ok("stored", [M("stored")], "deflate")
    ok("flush", [M("flush")], "deflate")
    ok("dynamic", [M("bases")], "deflate")
    ok("padding-bits", [M("hello-padded")], "deflate")
    ok("content-is-gzip", [M(None, content=M().bytes())], "deflate", "members")

    # several members
    ok("members-two", [M(), M("abc")], "members")
    ok("members-three-headers", [M(name=b"a", mtime=1, os=3), M("abc", comment=b"second", text=True),
                                 M("bases", extra=sub, xfl=2)], "members")
    ok("members-header-crc", [M(name=b"a", header_crc=True), M(name=b"b", header_crc=True)], "members", "header-crc")
    ok("members-first-empty", [M("empty", name=b"e"), M()], "members")
    ok("members-middle-empty", [M(), M("empty"), M("abc")], "members")
    ok("members-last-empty", [M(), M("empty")], "members")
    ok("members-both-empty", [M("empty"), M("empty")], "members")

    # the limit
    ok("limit-exact", [M()], "limit", limit=5)
    ok("limit-zero-empty", [M("empty")], "limit", limit=0)
    ok("limit-members-exact", [M(), M("abc"), M("empty")], "limit", "members", limit=30)


def make_read_errors():
    M = Member
    plain = M().bytes()

    # the fixed start of a member
    bad("not-gzip-first-byte", zlib.compress(HELLO), "NotGzip", "magic")
    bad("not-gzip-second-byte", M(magic=b"\x1f\x9d").bytes(), "NotGzip", "magic")
    bad("not-gzip-zero", b"\0", "NotGzip", "magic")
    bad("method-7", M(method=7).bytes(), "UnsupportedMethod", "method")
    bad("method-9", M(method=9).bytes(), "UnsupportedMethod", "method")
    bad("method-before-end", b"\x1f\x8b\x00", "UnsupportedMethod", "method", "order")
    bad("method-before-flags", M(method=0, flags=0xE0).bytes(), "UnsupportedMethod", "method", "order")
    for bit in (5, 6, 7):
        bad("reserved-bit-%d" % bit, M(flags=1 << bit).bytes(), "ReservedFlag", "flags")
    bad("reserved-before-end", M(flags=0x20).cut("fixed"), "ReservedFlag", "flags", "order")

    # the header CRC
    fields = dict(name=b"a.txt", comment=b"about a")
    bad("header-crc-wrong", M(header_crc=1, **fields).bytes(), "HeaderCrcMismatch", "header-crc")
    bad("header-crc-fixed-part-only", M(header_crc="fixed", **fields).bytes(), "HeaderCrcMismatch", "header-crc")
    second = M(header_crc=True, name=b"b")
    head = second.cut("hcrc")
    over_file = plain + head + le("H", zlib.crc32(plain + head) & 0xFFFF) + second.bytes()[len(head) + 2:]
    assert over_file != plain + second.bytes()
    bad("header-crc-over-earlier-member", over_file, "HeaderCrcMismatch", "header-crc", "members")
    bad("header-crc-before-data", M("reserved", header_crc=1).bytes(), "HeaderCrcMismatch", "header-crc", "order")

    # the data
    bad("deflate-block-type", M("reserved").bytes(), "BadDeflate", "deflate")
    bad("deflate-stored-length", M("length").bytes(), "BadDeflate", "deflate")
    bad("deflate-code-table", M("table").bytes(), "BadDeflate", "deflate")
    bad("deflate-symbol", M("symbol").bytes(), "BadDeflate", "deflate")
    bad("deflate-distance", M("far", content=b"aaaa").bytes(), "BadDeflate", "deflate")
    bad("deflate-distance-into-earlier-member", plain + M("far", content=b"aaaa").bytes(), "BadDeflate", "deflate",
        "members")

    # the trailer
    crc = zlib.crc32(HELLO)
    bad("crc-wrong", M(crc=crc ^ 1).bytes(), "CrcMismatch", "trailer")
    bad("crc-and-size-wrong", M(crc=crc ^ 0x80000000, size=6).bytes(), "CrcMismatch", "trailer", "order")
    bad("size-one-more", M(size=6).bytes(), "SizeMismatch", "trailer")
    bad("size-one-less", M(size=4).bytes(), "SizeMismatch", "trailer")
    bad("size-over-limit", M(size=9999).bytes(), "SizeMismatch", "trailer", "limit", "order", limit=5)
    bad("crc-of-empty", M("empty", crc=1).bytes(), "CrcMismatch", "trailer")
    bad("size-of-empty", M("empty", size=1).bytes(), "SizeMismatch", "trailer")

    # after a member
    bad("trailing-zero", plain + b"\0", "TrailingData", "trailing")
    bad("trailing-zeros-512", plain + bytes(512), "TrailingData", "trailing")
    bad("trailing-newline", plain + b"\n", "TrailingData", "trailing")
    bad("trailing-wrong-second-byte", plain + b"\x1f\x00", "TrailingData", "trailing")
    bad("trailing-zero-before-member", plain + b"\0" + plain, "TrailingData", "trailing", "members")
    bad("trailing-after-two-members", plain + plain + b"garbage", "TrailingData", "trailing", "members")
    bad("second-member-method", plain + M(method=7).bytes(), "UnsupportedMethod", "method", "members")
    bad("second-member-reserved", plain + M(flags=0x80).bytes(), "ReservedFlag", "flags", "members")

    # the end of the data
    full = M(header_crc=True, extra=b"Ap" + le("H", 0), **fields)
    bad("empty-input", b"", "Truncated", "truncated")
    bad("cut-after-id1", full.cut("id2"), "Truncated", "truncated")
    bad("cut-after-id2", full.cut("cm"), "Truncated", "truncated")
    bad("cut-after-method", full.cut("flg"), "Truncated", "truncated")
    bad("cut-after-flags", full.cut("fixed"), "Truncated", "truncated")
    bad("cut-in-fixed-fields", full.cut("fixed", 5), "Truncated", "truncated")
    bad("cut-before-data", M().cut("deflate"), "Truncated", "truncated")
    bad("cut-in-extra-length", full.cut("xlen", 1), "Truncated", "truncated", "extra")
    bad("cut-in-extra-longest", M(extra=bytes(0xFFFF)).cut("extra", 2), "Truncated", "truncated", "extra", "edge")
    bad("cut-in-extra", full.cut("extra", 3), "Truncated", "truncated", "extra")
    bad("cut-in-name", full.cut("name0"), "Truncated", "truncated", "name")
    bad("cut-in-comment", full.cut("comment0"), "Truncated", "truncated", "comment")
    bad("cut-in-header-crc", full.cut("hcrc", 1), "Truncated", "truncated", "header-crc")
    bad("cut-in-codes", M().cut("deflate", 3), "Truncated", "truncated", "deflate")
    bad("cut-in-stored-block", M("stored").cut("deflate", 7), "Truncated", "truncated", "deflate")
    bad("cut-before-trailer", M().cut("crc"), "Truncated", "truncated", "trailer")
    bad("cut-in-crc", M().cut("crc", 3), "Truncated", "truncated", "trailer")
    bad("cut-in-size", M().cut("size", 3), "Truncated", "truncated", "trailer")
    bad("cut-after-wrong-crc", M(crc=0).cut("size"), "Truncated", "truncated", "trailer", "order")
    bad("cut-second-member-after-id1", plain + b"\x1f", "Truncated", "truncated", "members", "trailing")
    bad("cut-second-member-after-id2", plain + b"\x1f\x8b", "Truncated", "truncated", "members", "trailing")
    bad("cut-second-member-in-trailer", plain + M("abc").cut("size", 1), "Truncated", "truncated", "members")

    # the limit
    bad("limit-one-less", plain, "ContentTooLong", "limit", limit=4)
    bad("limit-zero", plain, "ContentTooLong", "limit", limit=0)
    bad("limit-second-member", plain + M("abc").bytes(), "ContentTooLong", "limit", "members", limit=29)
    bad("limit-used-up", plain + M("near").bytes(), "ContentTooLong", "limit", "members", limit=5)
    bad("limit-before-crc", M(crc=0).bytes(), "ContentTooLong", "limit", "order", limit=4)
    bad("limit-before-cut", M().cut("crc"), "ContentTooLong", "limit", "order", limit=4)
    bad("crc-before-limit", M(crc=0).bytes() + plain, "CrcMismatch", "limit", "order", "members", limit=7)


def make_small():
    for name, data in (("empty", b""), ("zero-byte", b"\0"), ("letter", b"a"), ("check-value", b"123456789"),
                       ("zeros-4", bytes(4)), ("ones-32", b"\xff" * 32), ("all-bytes", ALL_BYTES),
                       ("sentence", b"The quick brown fox jumps over the lazy dog")):
        add("crc32", "crc32-" + name, "crc32", {"data_hex": data.hex()}, {"result": zlib.crc32(data)}, ["crc32"])


def make_round_trip():
    for name, data in (("empty", b""), ("one-byte", b"\0"), ("hello", HELLO), ("all-bytes", ALL_BYTES),
                       ("repeats", b"abc" * 300), ("gzip-file", Member().bytes()),
                       ("trailing-zeros", b"tail" + bytes(8))):
        add("round-trip", "round-trip-" + name, "round_trip", {"data_hex": data.hex()},
            {"result": {"content_hex": data.hex()}}, ["round-trip"])


make_read()
make_read_errors()
make_small()
make_round_trip()


def text():
    with open(TEXT) as fh:
        out = fh.read()
    for group in dict.fromkeys(g for g, _ in VECTORS):
        block = "```test-vectors\n" + "".join(json.dumps(v) + "\n" for g, v in VECTORS if g == group) + "```\n"
        slot = "{{vectors:%s}}\n" % group
        assert out.count(slot) == 1, slot
        out = out.replace(slot, block)
    assert "{{" not in out
    return out.rstrip("\n") + "\n"


if __name__ == "__main__":
    os.makedirs(os.path.dirname(SPEC), exist_ok=True)
    with open(SPEC, "w") as fh:
        fh.write(text())
