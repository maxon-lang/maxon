#!/usr/bin/python3.12
"""Runs independent readers over the vectors of the deflate spec, compares, and writes readers-deflate.md.

usage: S=<work directory> readers_deflate.py
Work files go under $S or the system's temporary directory. It needs Go, libdeflate (libdeflate.so.0)
and Node with fflate under $S/js (`npm install --prefix $S/js fflate@0.8.4`).
"""
import ctypes
import hashlib
import json
import os
import subprocess
import sys
import tempfile
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import check_deflate  # noqa: E402
import deflate_ref  # noqa: E402
import make_deflate  # noqa: E402

ROOT = os.environ.get("S") or tempfile.gettempdir()
WORK = os.path.join(ROOT, "deflatework")
GO = "/usr/local/go/bin/go"
NODE = "node"
FFLATE = os.path.join(ROOT, "js", "node_modules", "fflate")
OUT = os.path.join(HERE, "readers-deflate.md")
READERS = ["zlib", "go", "libdeflate", "fflate"]
ROOMY = 1 << 20     # an output buffer no vector fills

JS = r'''
const { inflateSync, deflateSync } = require(process.argv[2]);
const lines = require('fs').readFileSync(0, 'utf8').split('\n').slice(0, -1);
for (const line of lines) {
  const [hex, limit] = line.split(' ');
  const data = Uint8Array.from(Buffer.from(hex, 'hex'));
  if (process.argv[3] === 'write') {
    console.log([0, 1, 6, 9].map(level => Buffer.from(deflateSync(data, { level })).toString('hex')).join(' '));
    continue;
  }
  const answer = { error: '', content_hex: '' };
  const read = options => Buffer.from(inflateSync(data, options));
  try {
    const out = read();
    answer.content_hex = out.toString('hex');
    if (limit !== '-' && out.length > Number(limit)) {
      answer.error = 'ContentTooLong';
      let small;
      try { small = 'returns ' + read({ out: new Uint8Array(Number(limit)) }).length + ' bytes'; } catch (e) { small = 'throws'; }
      answer.small = small;
    }
  } catch (e) {
    answer.error = e.code === 0 ? 'Truncated' : 'code ' + e.code + ' ' + e.message;
  }
  console.log(JSON.stringify(answer));
}
'''

# zlib's messages and the names of the spec that they stand for.
ZLIB = {
    "invalid block type": "InvalidBlockType",
    "invalid stored block lengths": "StoredLengthMismatch",
    "too many length or distance symbols": "InvalidCodeTable",
    "invalid code lengths set": "InvalidCodeTable",
    "invalid bit length repeat": "InvalidCodeTable",
    "invalid code -- missing end-of-block": "InvalidCodeTable",
    "invalid literal/lengths set": "InvalidCodeTable",
    "invalid distances set": "InvalidCodeTable",
    "invalid literal/length code": "InvalidSymbol",
    "invalid distance code": "InvalidSymbol",
    "invalid distance too far back": "InvalidDistance",
}

DEFLATE = ctypes.CDLL("libdeflate.so.0")
DEFLATE.libdeflate_alloc_decompressor.restype = ctypes.c_void_p
DEFLATE.libdeflate_alloc_compressor.restype = ctypes.c_void_p
DEFLATE.libdeflate_alloc_compressor.argtypes = [ctypes.c_int]
DEFLATE.libdeflate_deflate_decompress_ex.argtypes = [
    ctypes.c_void_p, ctypes.c_char_p, ctypes.c_size_t, ctypes.c_void_p, ctypes.c_size_t,
    ctypes.POINTER(ctypes.c_size_t), ctypes.POINTER(ctypes.c_size_t)]
DEFLATE.libdeflate_deflate_compress_bound.restype = ctypes.c_size_t
DEFLATE.libdeflate_deflate_compress_bound.argtypes = [ctypes.c_void_p, ctypes.c_size_t]
DEFLATE.libdeflate_deflate_compress.restype = ctypes.c_size_t
DEFLATE.libdeflate_deflate_compress.argtypes = [
    ctypes.c_void_p, ctypes.c_char_p, ctypes.c_size_t, ctypes.c_void_p, ctypes.c_size_t]


def run(argv, lines):
    """One answer line for each input line."""
    p = subprocess.run(argv, input="".join(x + "\n" for x in lines).encode(), capture_output=True, timeout=60)
    out = p.stdout.decode().splitlines()
    if p.returncode or len(out) != len(lines):
        raise SystemExit("%s: exit %d, %d answers for %d inputs: %s" % (
            argv[0], p.returncode, len(out), len(lines), p.stderr.decode()[-2000:]))
    return out


def by_zlib(data, limit):
    d = zlib.decompressobj(-15)
    try:
        out = d.decompress(data, 0 if limit is None else limit + 1)
    except zlib.error as e:
        message = str(e).partition(": ")[2]
        return {"error": ZLIB.get(message, message), "said": message}
    if limit is not None and len(out) > limit:
        return {"error": "ContentTooLong"}
    if not d.eof:
        return {"error": "Truncated"}
    return {"error": "", "content": out, "used": len(data) - len(d.unused_data)}


def by_libdeflate(data, limit):
    reader = DEFLATE.libdeflate_alloc_decompressor()
    size = ROOMY if limit is None else limit
    out = ctypes.create_string_buffer(max(size, 1))
    used, made = ctypes.c_size_t(), ctypes.c_size_t()
    status = DEFLATE.libdeflate_deflate_decompress_ex(reader, data, len(data), out, size, ctypes.byref(used),
                                                      ctypes.byref(made))
    DEFLATE.libdeflate_free_decompressor(ctypes.c_void_p(reader))
    if status:
        return {"error": {1: "BAD_DATA", 3: "ContentTooLong"}[status]}
    return {"error": "", "content": out.raw[:made.value], "used": used.value}


def libdeflate_write(content, level):
    writer = DEFLATE.libdeflate_alloc_compressor(level)
    out = ctypes.create_string_buffer(DEFLATE.libdeflate_deflate_compress_bound(writer, len(content)))
    n = DEFLATE.libdeflate_deflate_compress(writer, content, len(content), out, len(out))
    DEFLATE.libdeflate_free_compressor(ctypes.c_void_p(writer))
    assert n
    return out.raw[:n]


def zlib_write(content, level, strategy=zlib.Z_DEFAULT_STRATEGY):
    c = zlib.compressobj(level, zlib.DEFLATED, -15, 8, strategy)
    return c.compress(content) + c.flush()


def read_all(cases, goread, script):
    """{reader: [answer for each (data, limit)]}."""
    lines = ["%s %s" % (data.hex(), "-" if limit is None else limit) for data, limit in cases]
    out = {"zlib": [by_zlib(*c) for c in cases], "libdeflate": [by_libdeflate(*c) for c in cases]}
    for name, argv in (("go", [goread]), ("fflate", [NODE, script, FFLATE])):
        out[name] = [json.loads(line) for line in run(argv, lines)]
        for a in out[name]:
            a["content"] = bytes.fromhex(a.pop("content_hex"))
    return out


def differs(reader, answer, want, content, used):
    """None when the reader confirms the expected answer, else what it does. A reader is held to as much as
    it can say: Go, libdeflate and fflate have no names for the kinds of a bad stream."""
    error = answer["error"]
    if want is None:
        if error:
            return "refuses (%s)" % (answer.get("said") or error)
        if answer["content"] != content:
            return "gives other content (length %d)" % len(answer["content"])
        if "used" in answer and reader != "fflate" and answer["used"] != used:
            return "uses %d bytes, not %d" % (answer["used"], used)
        return None
    if not error:
        return "accepts it (content length %d)" % len(answer["content"])
    if reader == "zlib":
        fine = error == want
    elif want in ("ContentTooLong", "Truncated"):
        fine = error == want or want == "Truncated" and reader == "libdeflate" and error == "BAD_DATA"
    else:
        fine = error not in ("ContentTooLong", "Truncated")
    if fine:
        return None
    return {"ContentTooLong": "finds the output too long", "Truncated": "finds the stream cut short"}.get(
        error, "refuses (%s)" % (answer.get("said") or error))


# ---------------------------------------------------------------- what the differences are


def ids(names):
    return ["inflate-err-" + n for n in names.split()]


# Each: the behaviour that differs from the spec, and for each reader that shows it the vectors on which it does.
DIFFERENCES = [
    ("NLEN is not compared with LEN (3.2.4). The fourth vector has no content, so it is taken as cut short; the fifth has "
     "a limit, and the output is found too long.",
     {"fflate": ids("stored-nlen stored-nlen-high-bit stored-nlen-equals-len stored-nlen-no-content "
                    "stored-length-before-limit")}),
    ("287 or 288 literal/length codes, and 31 or 32 distance codes, are accepted (3.2.7).",
     {r: ids("287-literal-codes 288-literal-codes 31-distance-codes 32-distance-codes")
      for r in ("libdeflate", "fflate")}),
    ("A code that leaves part of the code space unused is used as it is, also a single code of two bits.",
     {"fflate": ids("lengths-code-incomplete literal-code-incomplete literal-code-incomplete-15 end-code-alone-2-bits "
                    "distance-code-incomplete distance-code-single-2-bits")}),
    ("An over-full code is not refused as such. The second one is taken as cut short.",
     {"fflate": ids("literal-code-over-full lengths-code-over-full")}),
    ("A repeat with no length before it, or past the last length, is accepted.",
     {"fflate": ids("repeat-nothing-before repeat-16-past-end repeat-17-past-end repeat-18-past-end")}),
    ("An empty code of code lengths is read on: each length takes one bit and is 0, so the refusal waits for the missing "
     "end code, and data that ends before it is a cut stream.",
     {"zlib": ids("lengths-code-empty")}),
    ("A single one-bit code is accepted for the code of code lengths as for the others. No block can be sound with such "
     "a code, so the difference shows only when the data ends early.",
     {r: ids("lengths-code-single-then-end") for r in ("go", "fflate")}),
    ("A literal/length code without the symbol 256 is not refused; the block is read until the data ends.",
     {r: ids("no-end-code one-literal-and-no-end") for r in ("go", "fflate")}),
    ("The symbols 286 and 287 of the fixed code are read as lengths (3.2.6). In the third vector libdeflate then finds the "
     "output too long.",
     {"libdeflate": ids("literal-286 literal-287 symbol-before-limit"), "fflate": ids("literal-286 literal-287")}),
    ("The distance code 31 of the fixed code is read as a distance. The code 30 is refused.",
     {"fflate": ids("distance-31")}),
    ("Where a code has one symbol of one bit, the other bit is read as that symbol too.",
     {"libdeflate": ids("end-code-other-bit distance-code-other-bit")}),
    ("No bytes at all are empty content.", {"fflate": ids("no-bytes")}),
    ("The limit is compared with the whole length of a stored block or of a match as soon as the length is read, so the "
     "output is too long also when the block is cut short or the distance is bad.",
     {"libdeflate": ids("cut-at-limit-stored cut-at-limit-match distance-past-start-and-limit")}),
    ("Asked for one byte more than the limit, zlib reads on after that byte, without needing room, and meets the bad "
     "header of the next block.",
     {"zlib": ids("limit-before-block-type")}),
    ("Symbol 16 with no code length before it is refused as soon as its code is read, before its two extra bits.",
     {"go": ids("cut-repeat-nothing-before")}),
    ("The missing extra bits of a length are not noticed before the distance code, which is empty, is used.",
     {"fflate": ids("cut-length-extra-no-distance-code")}),
    ("There is no limit that stops the reading, so a fault after it is what is reported.",
     {"fflate": ids("limit-before-block-type limit-before-distance limit-before-cut limit-before-stored-cut")}),
]

# Why a vector that fewer than two unrelated readers confirm stays.
WHY = {
    "inflate-err-lengths-code-single-then-end":
        "RFC 1951 speaks of a single code of one bit for the distance alphabet only (3.2.7). No block can be sound with one as "
        "the code-length code, so it is refused where it stands: zlib does so. Go and fflate read on and report a cut "
        "stream. libdeflate says bad data for a cut stream too, so it confirms nothing here.",
}


def real_writers(contents, goread, script):
    """{writer: [its stream for each content]}."""
    out = {}
    for level in (0, 1, 6, 9):
        out["zlib level %d" % level] = [zlib_write(c, level) for c in contents]
    out["zlib fixed codes"] = [zlib_write(c, 6, zlib.Z_FIXED) for c in contents]
    out["zlib Huffman only"] = [zlib_write(c, 6, zlib.Z_HUFFMAN_ONLY) for c in contents]
    out["zlib run lengths"] = [zlib_write(c, 6, zlib.Z_RLE) for c in contents]
    for level in (0, 1, 6, 12):
        out["libdeflate level %d" % level] = [libdeflate_write(c, level) for c in contents]
    for name, argv, levels in (("go", [goread, "write"], ("Huffman only", "0", "1", "default", "9")),
                               ("fflate", [NODE, script, FFLATE, "write"], ("0", "1", "6", "9"))):
        rows = [line.split(" ") for line in run(argv, [c.hex() for c in contents])]
        for k, level in enumerate(levels):
            out["%s level %s" % (name, level)] = [bytes.fromhex(row[k]) for row in rows]
    return out


def table(head, rows):
    return ["| " + " | ".join(head) + " |", "|" + "---|" * len(head), *["| " + " | ".join(r) + " |" for r in rows]]


def main():
    os.makedirs(WORK, exist_ok=True)
    if not os.path.isdir(FFLATE):
        raise SystemExit("no fflate: npm install --prefix %s/js fflate@0.8.4" % ROOT)
    goread = os.path.join(WORK, "goread")
    subprocess.run([GO, "build", "-o", goread, os.path.join(HERE, "readdeflate/main.go")], check=True, timeout=120,
                   env=dict(os.environ, GOCACHE=os.path.join(WORK, "gocache"), GO111MODULE="off"))
    script = os.path.join(WORK, "read.js")
    with open(script, "w") as f:
        f.write(JS)

    vectors = [v for _, v in make_deflate.VECTORS if v["function"] == "inflate"]
    cases = [(check_deflate.data_of(v), v["input"]["args"]["limit"]) for v in vectors]
    answers = read_all(cases, goread, script)

    found, weak, rows = set(), [], []
    for k, v in enumerate(vectors):
        want, content, used = v["expected"].get("error"), None, None
        if want is None:
            content, used = deflate_ref.inflate(*cases[k])
        notes = {r: differs(r, answers[r][k], want, content, used) for r in READERS}
        agree = [r for r in READERS if notes[r] is None]
        found |= {(v["id"], r) for r in READERS if notes[r] is not None}
        # libdeflate cannot say that data which ends early is bad rather than cut short.
        if "truncated" in v["tags"] and want not in (None, "Truncated", "ContentTooLong"):
            agree = [r for r in agree if r != "libdeflate"]
        if len(agree) < 2:
            weak.append((v["id"], agree))
        if len(agree) < len(READERS):
            groups = {}
            for r in READERS:
                if notes[r]:
                    groups.setdefault(notes[r], []).append(r)
            rows.append((v["id"], want or "%d bytes" % len(content), " ".join(agree) or "none",
                         "; ".join("**%s** %s" % (", ".join(n), t) for t, n in groups.items())))

    trips = [v for _, v in make_deflate.VECTORS if v["function"] == "round_trip"]
    contents = [check_deflate.data_of(v) for v in trips]
    ours = [(w(c), len(c), v["id"], w.__name__, c) for v, c in zip(trips, contents) for w in deflate_ref.WRITERS]
    got = read_all([(x[0], x[1]) for x in ours], goread, script)
    trip_bad = []
    for k, (stream, _, ident, writer, content) in enumerate(ours):
        for r in READERS:
            note = differs(r, got[r][k], None, content, len(stream))
            if note:
                trip_bad.append((ident, writer, r, note))
    theirs, theirs_bad = real_writers(contents, goread, script), []
    for name, streams in theirs.items():
        for v, content, stream in zip(trips, contents, streams):
            try:
                out, used = deflate_ref.inflate(stream, len(content))
                if out != content or used != len(stream):
                    theirs_bad.append((v["id"], name, "other content, or bytes not used"))
            except deflate_ref.InflateError as e:
                theirs_bad.append((v["id"], name, str(e)))

    explained = {(i, r) for _, per_reader in DIFFERENCES for r, ids in per_reader.items() for i in ids}
    wrong = []
    if found - explained:
        wrong.append("not explained: %s" % sorted(found - explained))
    if explained - found:
        wrong.append("explained but not seen: %s" % sorted(explained - found))
    if {i for i, _ in weak} != set(WHY):
        wrong.append("WHY is out of date: %s" % sorted({i for i, _ in weak} ^ set(WHY)))

    over = [(a, c) for a, c in zip(answers["fflate"], cases) if "small" in a]
    if any(a["small"] != "returns %d bytes" % c[1] for a, c in over):
        wrong.append("fflate's output buffer behaves in another way")
    if any(r[1].endswith(" bytes") for r in rows):
        wrong.append("a reader differs on a vector with a result")
    out = [HEAD % {"zlib": zlib.ZLIB_RUNTIME_VERSION, "small": "returns as many bytes as the buffer holds"}]
    out += ["## Differences", ""]
    for text, per_reader in DIFFERENCES:
        out.append("- %s" % text)
        for r, ids in per_reader.items():
            out.append("  - %s: %s" % (r, " ".join("`%s`" % i for i in ids)))
    out += ["", "## Vectors that fewer than two unrelated readers confirm", "",
            "%d of the %d `inflate` vectors are confirmed by two or more of the four readers. These are not:" % (
                len(vectors) - len(weak), len(vectors)), ""]
    out += table(("Vector", "Agrees", "Why it stays"), [(i, " ".join(a) or "none", WHY.get(i, "?")) for i, a in weak])
    out += ["", "## round_trip", "",
            "- The streams of both writers of deflate_ref.py (stored blocks; fixed codes with matches) for the %d vectors, "
            "%d streams, read by the four readers; differences: %s." % (len(trips), len(ours), trip_bad or "none"),
            "- The streams that other writers give for the same contents, %d writers and %d streams (%s), read by "
            "deflate_ref.py with the limit equal to the length; refused or different: %s." % (
                len(theirs), len(theirs) * len(trips), ", ".join(theirs), theirs_bad or "none"),
            ""]
    out += ["## Every `inflate` vector on which a reader differs", ""]
    out += table(("Vector", "Answer", "Agree", "Others"), rows)
    with open(OUT, "w") as f:
        f.write("\n".join(out) + "\n")
    print("confirmed by two or more: %d of %d" % (len(vectors) - len(weak), len(vectors)))
    for r in rows:
        print(" | ".join(r))
    print("weak:", " ".join("%s(%s)" % (i, ",".join(a)) for i, a in weak))
    print("round_trip:", trip_bad or "none", theirs_bad or "none")
    for w in wrong:
        print("WRONG", w)
    sys.exit(bool(wrong))


HEAD = """# deflate: the spec against the readers

Written by readers_deflate.py, from the vectors of make_deflate.py. Expected answers come from the description each stream is built from.

## Readers

Four readers that share no code:

| Reader | What | Bytes used | Output limit | Errors it names |
|---|---|---|---|---|
| zlib | zlib %(zlib)s through Python, raw (wbits -15) | yes (`unused_data`) | `max_length`, asked for one byte more than the limit | yes, by its message |
| go | Go 1.27 compress/flate | yes (what is left in the source) | none of its own: the caller reads one byte more | cut short, or corrupt |
| libdeflate | libdeflate 1.19 | yes | the size of the output buffer | too long, or bad data |
| fflate | fflate 0.8.4 (JavaScript) | no | none that stops it (see below) | by number |

fflate takes an output buffer, but with one of the limit's size it gives no error: it %(small)s for content one byte longer. The limit
is therefore applied to what it returns. Java's Inflater and Node's zlib are zlib and are not counted again.

A reader confirms a result when its content is the same and, where it says it, so is the count of bytes used. It confirms an error when it refuses
and says nothing against the name: zlib's message must stand for the same name; Go, libdeflate and fflate must call a stream cut short, or too long,
exactly when the spec does, as far as they can tell the two from a bad stream. libdeflate says "bad data" for a stream that is cut short.

## What was measured for the choices of the spec

- All four accept, and give the expected content: symbol 284 with extra 31 as 258; a literal/length code or a distance code of a single bit;
  an empty distance code; bits of any value after the last block in its byte and before LEN; bytes after the stream.
- 31 or 32 distance codes, which 3.2.7 permits by the letter, are refused by zlib and Go and accepted by libdeflate and fflate.
- Every reader accepts every vector that the spec accepts: no difference below is on a vector with a result.

"""
if __name__ == "__main__":
    main()
