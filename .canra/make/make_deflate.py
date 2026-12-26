#!/usr/bin/python3.12
"""Writes specs/canra/deflate/deflate.spec.md: the prose of deflate_text.md and the test vectors.

Every stream is built here, bit by bit, from a list of blocks and symbols, and the content is
made from the same list. No decoder is asked for an answer.
"""
import hashlib
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))
SPEC = os.path.join(HERE, "..", "specs", "canra", "deflate", "deflate.spec.md")
TEXT = os.path.join(HERE, "deflate_text.md")

LINE = 10000
HEX_ANSWER = 4000       # the longest content that an expected answer states in hex
EOB = 256
MATCH_MAX = 258
WINDOW = 32768
STORED_MAX = 65535
ORDER = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15]

# 3.2.5: (symbol or distance code, first value, extra bits)
LENGTHS = [(257 + i, base, extra) for i, (base, extra) in enumerate(zip(
    (3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258),
    (0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0)))]
DISTANCES = [(i, base, extra) for i, (base, extra) in enumerate(zip(
    (1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145,
     8193, 12289, 16385, 24577),
    (0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13)))]


def canonical(lengths):
    """{symbol: (code, length)} by the two rules of 3.2.2."""
    out, code = {}, 0
    for n in range(1, 16):
        code <<= 1
        for symbol in sorted(s for s, m in lengths.items() if m == n):
            out[symbol] = (code, n)
            code += 1
    return out


FIXED_LITERALS = canonical({s: 8 if s < 144 else 9 if s < 256 else 7 if s < 280 else 8 for s in range(288)})
FIXED_DISTANCES = canonical({s: 5 for s in range(32)})


class Sym:
    """A literal/length code alone, without what would follow it."""

    def __init__(self, symbol):
        self.symbol = symbol


class Len:
    """A length code with the value of its extra bits."""

    def __init__(self, symbol, value=0):
        self.symbol, self.value = symbol, value


class Dist:
    """A distance code with the value of its extra bits."""

    def __init__(self, code, value=0):
        self.code, self.value = code, value


class Raw:
    """Bits as they stand in the stream, the first one first."""

    def __init__(self, bits):
        self.bits = bits


def split(table, value):
    """The symbol of a length or distance and the value of its extra bits."""
    symbol, base, _ = [row for row in table if row[1] <= value][-1]
    return symbol, value - base


def balanced(symbols):
    """A complete code over the symbols. One symbol alone gets a partner that the block does not use."""
    symbols = sorted(symbols)
    if len(symbols) == 1:
        symbols.append(0 if symbols[0] else 8)
    deep = (len(symbols) - 1).bit_length()
    short = (1 << deep) - len(symbols)
    return {s: deep - 1 if i < short else deep for i, s in enumerate(sorted(symbols))}


def encode_lengths(lengths):
    """Code-length symbols for a sequence of code lengths: plain lengths, and repeats where 3 or more are alike."""
    out, at = [], 0
    while at < len(lengths):
        n, run = lengths[at], 1
        while at + run < len(lengths) and lengths[at + run] == n:
            run += 1
        at += run
        if n:
            out.append(n)
            run -= 1
        while run >= 3:
            take = min(run, 6 if n else 138)
            out.append((16, take) if n else (18, take) if take > 10 else (17, take))
            run -= take
        out += [n] * run
    return out


def expand(cl):
    out = []
    for item in cl:
        if isinstance(item, int):
            out.append(item)
        else:
            symbol, times = item
            out += [out[-1] if symbol == 16 and out else 0] * times
    return out


class Stream:
    def __init__(self):
        self.bits = []              # in the order of the stream
        self.out = bytearray()      # the content the blocks describe
        self.marks = []             # (item, its first bit, the bit after its last)

    # ---- bits (3.1.1)
    def number(self, value, n):
        self.bits += [value >> i & 1 for i in range(n)]

    def code(self, value, n):
        self.bits += [value >> i & 1 for i in reversed(range(n))]

    def mark(self, name, start):
        self.marks.append((name, start, len(self.bits)))

    def data(self):
        return bytes(sum(b << i for i, b in enumerate(self.bits[at:at + 8])) for at in range(0, len(self.bits), 8))

    def header(self, kind, final):
        start = len(self.bits)
        self.number(final, 1)
        self.number(kind, 2)
        self.mark("header", start)

    # ---- blocks
    def stored(self, content=b"", final=False, *, pad=0, nlen=None):
        self.header(0, final)
        while len(self.bits) % 8:
            self.bits.append(pad)
        start = len(self.bits)
        self.number(len(content), 16)
        self.number(len(content) ^ 0xFFFF if nlen is None else nlen, 16)
        self.mark("len", start)
        for byte in content:
            start = len(self.bits)
            self.number(byte, 8)
            self.mark("byte", start)
        self.out += content
        return self

    def fixed(self, *symbols, final=False, end=True):
        self.header(1, final)
        self.symbols(FIXED_LITERALS, FIXED_DISTANCES, symbols, end)
        return self

    def dynamic(self, *symbols, lit=None, dist=None, cl=None, cl_lengths=None, hlit=None, hdist=None, final=False,
                end=True):
        """`lit` and `dist` are {symbol: code length}. `cl` states the code-length symbols, `(16, n)` and the
        like for repeats; the code lengths are then what they expand to."""
        self.header(2, final)
        if cl is None:
            dist = dist or {}
            hlit = hlit or max(257, max(lit) + 1)
            hdist = hdist or max([1] + [s + 1 for s in dist])
            sequence = [lit.get(s, 0) for s in range(hlit)] + [dist.get(s, 0) for s in range(hdist)]
            cl = encode_lengths(sequence)
            assert expand(cl) == sequence
        else:
            sequence = expand(cl)
            lit = {s: n for s, n in enumerate(sequence[:hlit]) if n}
            dist = {s: n for s, n in enumerate(sequence[hlit:hlit + hdist]) if n}
        if cl_lengths is None:
            cl_lengths = balanced({x if isinstance(x, int) else x[0] for x in cl})
        hclen = max([4] + [ORDER.index(s) + 1 for s, n in cl_lengths.items() if n])
        start = len(self.bits)
        self.number(hlit - 257, 5)
        self.number(hdist - 1, 5)
        self.number(hclen - 4, 4)
        self.mark("counts", start)
        start = len(self.bits)
        for s in ORDER[:hclen]:
            self.number(cl_lengths.get(s, 0), 3)
        self.mark("cl-lengths", start)
        codes = canonical(cl_lengths)
        for item in cl:
            start = len(self.bits)
            symbol = item if isinstance(item, int) else item[0]
            if symbol in codes:
                self.code(*codes[symbol])
            else:       # a table that no reader may follow this far
                assert not codes
                self.number(0, 1)
            self.mark("cl", start)
            if not isinstance(item, int):
                least, extra = {16: (3, 2), 17: (3, 3), 18: (11, 7)}[symbol]
                assert least <= item[1] < least + (1 << extra)
                middle = len(self.bits)
                self.number(item[1] - least, extra)
                self.marks.append(("cl%d-extra" % symbol, middle, len(self.bits)))
        self.symbols(canonical(lit), canonical(dist), symbols, end)
        return self

    def symbols(self, literals, distances, symbols, end):
        length = 0
        for x in symbols:
            if isinstance(x, int):
                self.literal(literals, x)
            elif isinstance(x, bytes):
                for byte in x:
                    self.literal(literals, byte)
            elif isinstance(x, tuple):
                length, distance = x
                self.length(literals, Len(*split(LENGTHS, length)))
                self.distance(distances, Dist(*split(DISTANCES, distance)))
                self.copy(length, distance)
            elif isinstance(x, Sym):
                self.emit("lit", literals[x.symbol])
            elif isinstance(x, Len):
                length = self.length(literals, x)
            elif isinstance(x, Dist):
                self.distance(distances, x)
                if x.code < 30:
                    self.copy(length, DISTANCES[x.code][1] + x.value)
            else:
                start = len(self.bits)
                self.bits += [int(b) for b in x.bits]
                self.mark("raw", start)
        if end:
            self.emit("end", literals[EOB])

    def emit(self, name, code):
        start = len(self.bits)
        self.code(*code)
        self.mark(name, start)

    def literal(self, literals, byte):
        self.emit("lit", literals[byte])
        self.out.append(byte)

    def length(self, literals, x):
        """Writes a length and returns it, or 0 for the two codes that no stream may hold."""
        self.emit("length", literals[x.symbol])
        if x.symbol > 285:
            return 0
        _, base, extra = LENGTHS[x.symbol - 257]
        start = len(self.bits)
        self.number(x.value, extra)
        self.mark("length-extra", start)
        return base + x.value

    def distance(self, distances, x):
        self.emit("distance", distances[x.code])
        if x.code < 30:
            start = len(self.bits)
            self.number(x.value, DISTANCES[x.code][2])
            self.mark("distance-extra", start)

    def copy(self, length, distance):
        if distance <= len(self.out):
            for _ in range(length):
                self.out.append(self.out[-distance])


# ---------------------------------------------------------------- vectors

class Runs:
    """Bytes that are written as a list of [hex, times]."""

    def __init__(self, *parts):
        self.parts = parts
        self.bytes = b"".join(part * times for part, times in parts)

    def json(self):
        return [[part.hex(), times] for part, times in self.parts]


VECTORS = []


def add(group, ident, function, args, expected, tags):
    vector = {"id": ident, "function": function, "input": {"args": args}, "expected": expected, "tags": tags}
    assert len(json.dumps(vector)) <= LINE, (ident, len(json.dumps(vector)))
    VECTORS.append((group, vector))


def byte_field(name, value):
    return {name + "_runs": value.json()} if isinstance(value, Runs) else {name + "_hex": value.hex()}


def answer(args, content, used=None):
    """The expected result: the content in hex, or, where it is too long for that, an assertion."""
    more = {} if used is None else {"used": used}
    result = {"result": dict(content_hex=content.hex(), **more)}
    if len(content) <= HEX_ANSWER and len(json.dumps([args, result])) <= LINE - 300:
        return result
    text = "length(result.content) == %d and hex(sha256(result.content)) == '%s'" % (
        len(content), hashlib.sha256(content).hexdigest())
    if used is not None:
        text += " and result.used == %d" % used
    return {"assertion": text}


def good(ident, stream, *tags, limit=None, after=b"", data=None):
    """`data` is the stream as Runs, where hex is too long."""
    whole = stream.data()
    if data is not None:
        assert data.bytes == whole + after
    args = dict(byte_field("data", data or whole + after), limit=limit)
    add("inflate", "inflate-" + ident, "inflate", args, answer(args, bytes(stream.out), len(whole)), list(tags))


def bad(ident, error, data, *tags, limit=None):
    data = data.data() if isinstance(data, Stream) else data
    add("inflate-err", "inflate-err-" + ident, "inflate", dict(byte_field("data", data), limit=limit), {"error": error},
        ["reject", *tags])


def S():
    return Stream()


def cut(ident, name, build, *tags, which=-1, where="inside", most=False, limit=None):
    """`build(shift)` gives a stream; `shift` literals of 9 bits, 0 to 7, move its items against the byte
    boundaries until a cut falls inside (or just before) the item `name`. `most` keeps as much of it as can be."""
    for shift in range(8):
        stream = build(shift)
        _, first, after = [m for m in stream.marks if m[0] == name][which]
        ends = [n for n in range(len(stream.data()) + 1)
                if (first < 8 * n < after if where == "inside" else 8 * n == first)]
        if ends:
            bad(ident, "Truncated", stream.data()[:ends[-1 if most else 0]], "truncated", *tags, limit=limit)
            return
    raise AssertionError("no cut: " + ident)


def shifted(shift):
    """A stream that begins with a block of `shift` literals of 9 bits."""
    return S().fixed(*[0x90] * shift) if shift else S()


def prefill(n):
    """Symbols that give n bytes with the period 251: 251 literals, then matches."""
    out = [bytes(range(min(n, 251)))]
    left = n - len(out[0])
    while left:
        take = left if left <= MATCH_MAX else MATCH_MAX if left - MATCH_MAX >= 3 else left - 3
        out.append((take, 251))
        left -= take
    return out


def noise(n):
    out, seed = b"", b"deflate"
    while len(out) < n:
        seed = hashlib.sha256(seed).digest()
        out += seed
    return out[:n]


HELLO = b"hello"
ABC = b"abcabcabcabcabcabcabcabc\n"
# A small literal/length code used by many blocks: A, B, the end and one length of 3.
AB = {65: 2, 66: 2, EOB: 2, 257: 2}
ONE_DIST = {0: 1}
# Code lengths for A and B of 2 bits, the end and one length, as code-length symbols.
AB_LENGTHS = [(18, 65), 2, 2, (18, 138), (18, 51), 2, 2, 0]
# A code of code lengths that reaches 7 bits, for the symbols 0 and 2.
SEVEN = {18: 1, 17: 2, 16: 3, 3: 4, 4: 5, 5: 6, 0: 7, 2: 7}


def make_stored():
    good("stored-empty", S().stored(final=True), "stored", "empty")
    good("stored-hello", S().stored(HELLO, True), "stored")
    good("stored-two", S().stored(b"he").stored(b"llo", True), "stored", "blocks")
    good("stored-padding-ones", S().stored(HELLO, True, pad=1), "stored", "padding", "edge")
    good("stored-after-fixed", S().fixed(b"he").stored(b"llo", True), "stored", "blocks")
    good("stored-after-fixed-padding-ones", S().fixed(0x90).stored(b"llo", True, pad=1), "stored", "padding", "edge")
    good("stored-header-ends-byte", S().fixed(0x90, 0x91, 0x92).stored(b"A", True), "stored", "padding", "edge")
    good("stored-all-bytes", S().stored(bytes(range(256)), True), "stored", "literal")
    good("stored-max", S().stored(b"a" * STORED_MAX, True), "stored", "limit",
         data=Runs((bytes.fromhex("01ffff0000"), 1), (b"a", STORED_MAX)))
    good("flush", S().fixed(HELLO).stored().fixed(final=True), "stored", "blocks", "empty")


def make_fixed():
    good("fixed-empty", S().fixed(final=True), "fixed", "empty")
    good("fixed-hello", S().fixed(HELLO, final=True), "fixed")
    good("fixed-all-literals", S().fixed(bytes(range(256)), final=True), "fixed", "literal")
    good("fixed-match", S().fixed(b"abc", (21, 3), 10, final=True), "fixed", "match")
    good("empty-block-first", S().fixed().fixed(HELLO, final=True), "fixed", "blocks", "empty")
    good("overlap-1", S().fixed(b"a", (10, 1), final=True), "match", "overlap")
    good("overlap-2", S().fixed(b"ab", (9, 2), final=True), "match", "overlap")
    good("overlap-3", S().fixed(b"abc", (10, 3), final=True), "match", "overlap")
    good("overlap-by-one", S().fixed(b"abcd", (5, 4), final=True), "match", "overlap", "edge")
    good("distance-equals-length", S().fixed(b"abcd", (4, 4), final=True), "match", "edge")
    good("distance-at-start", S().fixed(HELLO, (3, 5), final=True), "match", "edge")
    good("distance-previous-block", S().fixed(HELLO).fixed((5, 5), final=True), "match", "blocks")
    good("distance-into-stored", S().stored(HELLO).fixed((5, 5), final=True), "match", "blocks", "stored")
    good("distance-across-stored", S().fixed(b"ab").stored(b"cd").fixed((8, 4), final=True), "match", "blocks",
         "stored", "overlap")
    for name, most in (("lengths-least", False), ("lengths-most", True)):
        parts = [b"a"]
        for symbol, base, extra in LENGTHS:
            value = (1 << extra) - 1 if most else 0
            if symbol == 284 and most:
                value -= 1      # 31 gives 258, which has its own vector
            parts.append((base + value, 1))
        good(name, S().fixed(*parts, final=True), "match", "length")
    good("length-284-extra-31", S().fixed(b"a", Len(284, 31), Dist(0), final=True), "match", "length", "edge")
    good("length-285", S().fixed(b"a", (MATCH_MAX, 1), final=True), "match", "length", "edge")

    def both_ends(rows):
        return [(3, base + more) for _, base, extra in rows for more in sorted({0, (1 << extra) - 1})]

    good("distances-to-256", S().fixed(bytes(range(256)), *both_ends(DISTANCES[:16]), final=True), "match", "distance")
    good("distances-to-4096", S().fixed(*prefill(4096), *both_ends(DISTANCES[16:24]), final=True), "match", "distance")
    good("distances-to-32768", S().fixed(*prefill(WINDOW), *both_ends(DISTANCES[24:]), final=True), "match",
         "distance", "limit")
    good("distance-32768", S().fixed(*prefill(40000), (MATCH_MAX, WINDOW), final=True), "match", "distance", "limit")
    good("distance-32768-at-start", S().fixed(*prefill(WINDOW), (3, WINDOW), final=True), "match", "distance", "edge")


def make_dynamic():
    hello = {ord("h"): 2, ord("e"): 3, ord("l"): 2, ord("o"): 3, EOB: 2}
    good("dynamic-hello", S().dynamic(HELLO, lit=hello, final=True), "dynamic")
    good("dynamic-only-end", S().dynamic(lit={EOB: 1}, final=True), "dynamic", "empty", "single-code")
    good("dynamic-only-end-not-final", S().dynamic(lit={EOB: 1}).fixed(HELLO, final=True), "dynamic", "empty",
         "blocks", "single-code")
    good("dynamic-one-distance-code", S().dynamic(b"AB", (3, 1), lit=AB, dist=ONE_DIST, final=True), "dynamic",
         "single-code", "match")
    good("dynamic-one-distance-code-other", S().dynamic(b"ABABAB", (3, 5), lit=AB, dist={4: 1}, final=True),
         "dynamic", "single-code", "match")
    good("dynamic-one-distance-code-unused", S().dynamic(b"ABBA", lit=AB, dist={29: 1}, final=True), "dynamic",
         "single-code", "edge")
    good("dynamic-no-distance-code", S().dynamic(b"ABBA", lit=AB, final=True), "dynamic", "empty-code")
    good("dynamic-no-distance-codes-30", S().dynamic(b"ABBA", lit=AB, hdist=30, final=True), "dynamic", "empty-code",
         "edge")
    every = {s: 4 if s < 2 else 5 for s in range(30)}
    good("dynamic-30-distance-codes", S().dynamic(b"ABABABAB", (3, 1), (3, 8), lit=AB, dist=every, final=True),
         "dynamic", "distance", "limit")
    long = {s: 8 if s < 226 else 9 for s in range(286)}
    good("dynamic-286-codes", S().dynamic(b"a\xe2", (MATCH_MAX, 2), (3, 2), lit=long, dist={1: 1}, final=True),
         "dynamic", "limit")
    steps = dict(zip(list(range(65, 79)) + [EOB, 257], list(range(1, 15)) + [15, 15]))
    far = dict(enumerate(list(range(1, 15)) + [15, 15]))
    good("dynamic-15-bits", S().dynamic(b"A" * 200, b"N", (3, 129), (3, 193), 77, lit=steps, dist=far, final=True),
         "dynamic", "limit")
    good("dynamic-code-lengths-7-bits",
         S().dynamic(b"ABBA", cl=AB_LENGTHS, cl_lengths=SEVEN, hlit=258, hdist=1, final=True), "dynamic", "limit")
    eight = {s: 8 for s in range(257) if s != 255}
    good("dynamic-5-code-length-lengths", S().dynamic(HELLO, lit=eight, final=True), "dynamic", "limit")
    good("dynamic-repeats-least",
         S().dynamic(bytes([0, 1, 2, 3, 0]), cl=[3, (16, 3), (17, 3), (18, 11), (18, 138), (18, 100), 1, 0],
                     hlit=257, hdist=1, final=True), "dynamic", "repeat", "limit")
    good("dynamic-repeats-most",
         S().dynamic(bytes([0, 6, 17, 23]), cl=[4, (16, 6), (17, 10), 4, (16, 6), (18, 138), (18, 94), 3, 0],
                     hlit=257, hdist=1, final=True), "dynamic", "repeat", "limit")
    good("dynamic-repeat-into-distances",
         S().dynamic(b"ABAB", (3, 2), (3, 4), cl=[(18, 65), 2, 2, (18, 138), (18, 51), 2, (16, 5)], hlit=258, hdist=4,
                     final=True), "dynamic", "repeat", "edge")
    good("dynamic-repeat-first-distance",
         S().dynamic(b"ABAB", (3, 2), (3, 4), cl=[(18, 65), 2, 2, (18, 138), (18, 51), 2, 2, (16, 4)], hlit=258,
                     hdist=4, final=True), "dynamic", "repeat", "edge")
    good("dynamic-zeros-into-distances",
         S().dynamic(b"ABBA", cl=[(18, 65), 2, 2, (18, 138), (18, 51), 2, 2, (17, 10)], hlit=264, hdist=4,
                     final=True), "dynamic", "repeat", "empty-code")
    good("mixed-blocks",
         S().stored(b"one, ").fixed(b"two, ", (5, 10)).dynamic(b"AB", (3, 1), lit=AB, dist=ONE_DIST)
         .stored(b"", pad=1).fixed((9, 18), final=True), "blocks", "match")


def make_endings():
    good("bytes-after", S().fixed(HELLO, final=True), "trailing", after=b"\x00\xff\x07")
    good("bytes-after-stored", S().stored(HELLO, True), "trailing", "stored", after=b"\x00")
    good("second-stream-after", S().fixed(b"one", final=True), "trailing", "edge",
         after=S().fixed(b"two", final=True).data())
    ones = S().fixed(b"A", final=True)
    zeros = ones.data()
    while len(ones.bits) % 8:
        ones.bits.append(1)
    assert ones.data() != zeros
    good("last-bits-ones", ones, "padding", "edge")


def make_limits():
    good("limit-zero", S().fixed(final=True), "limit", "empty", limit=0)
    good("limit-zero-empty-blocks", S().stored().fixed().dynamic(lit={EOB: 1}, final=True), "limit", "empty", "blocks",
         limit=0)
    good("limit-exact-literal", S().fixed(HELLO, final=True), "limit", "edge", limit=5)
    good("limit-exact-match", S().fixed(b"a", (9, 1), final=True), "limit", "edge", "match", limit=10)
    good("limit-exact-stored", S().stored(HELLO, True), "limit", "edge", "stored", limit=5)
    good("limit-exact-then-empty", S().fixed(HELLO).stored().fixed().dynamic(lit={EOB: 1}, final=True), "limit",
         "edge", "blocks", limit=5)
    good("limit-larger", S().fixed(HELLO, final=True), "limit", limit=6)

    bad("limit-literal", "ContentTooLong", S().fixed(HELLO, final=True), "limit", limit=4)
    bad("limit-zero-literal", "ContentTooLong", S().fixed(b"a", final=True), "limit", "edge", limit=0)
    bad("limit-match", "ContentTooLong", S().fixed(b"a", (9, 1), final=True), "limit", "match", limit=9)
    bad("limit-match-first-byte", "ContentTooLong", S().fixed(b"a", (9, 1), final=True), "limit", "match", "edge",
        limit=1)
    bad("limit-stored", "ContentTooLong", S().stored(HELLO, True), "limit", "stored", limit=4)
    bad("limit-zero-stored", "ContentTooLong", S().stored(b"a", True), "limit", "stored", "edge", limit=0)
    bad("limit-second-block", "ContentTooLong", S().fixed(HELLO).stored(b"!", True), "limit", "blocks", limit=5)


def make_block_errors():
    bad("block-type-3", "InvalidBlockType", bytes([0x07]), "header")
    bad("block-type-3-not-final", "InvalidBlockType", bytes([0x06]), "header")
    later = S().fixed(HELLO)
    later.number(7, 3)
    bad("block-type-3-second", "InvalidBlockType", later, "header", "blocks")
    bad("stored-nlen", "StoredLengthMismatch", S().stored(HELLO, True, nlen=0xFFFB), "stored")
    bad("stored-nlen-high-bit", "StoredLengthMismatch", S().stored(HELLO, True, nlen=0x7FFA), "stored", "edge")
    bad("stored-nlen-equals-len", "StoredLengthMismatch", S().stored(final=True, nlen=0), "stored", "empty")
    bad("stored-nlen-no-content", "StoredLengthMismatch", bytes.fromhex("010500faf0"), "stored")


def make_tables():
    def table(ident, stream, *tags):
        bad(ident, "InvalidCodeTable", stream, "code-table", *tags)

    # ---- the counts
    wide = {s: 8 if s < 226 else 9 for s in range(286)}
    table("287-literal-codes", S().dynamic(b"a", lit=wide, hlit=287, final=True), "limit")
    table("288-literal-codes", S().dynamic(b"a", lit=wide, hlit=288, final=True), "limit")
    table("31-distance-codes", S().dynamic(b"AB", (3, 1), lit=AB, dist=ONE_DIST, hdist=31, final=True), "limit")
    table("32-distance-codes", S().dynamic(b"AB", (3, 1), lit=AB, dist=ONE_DIST, hdist=32, final=True), "limit")
    # ---- the code of code lengths
    block = dict(cl=AB_LENGTHS, hlit=258, hdist=1, final=True)
    table("lengths-code-over-full", S().dynamic(b"AB", cl_lengths={0: 1, 2: 1, 18: 1}, **block))
    table("lengths-code-incomplete", S().dynamic(b"AB", cl_lengths={0: 2, 2: 2, 18: 2}, **block))
    table("lengths-code-empty", S().dynamic(cl=[0], cl_lengths={}, hlit=257, hdist=1, final=True, end=False),
          "empty-code")
    # One code-length symbol gives all lengths the same value, so no block that follows such a code is sound.
    one = dict(cl=[(18, 138), (18, 120)], cl_lengths={18: 1}, hlit=257, hdist=1, final=True, end=False)
    table("lengths-code-single", S().dynamic(**one), "single-code")
    alone = S().dynamic(**one)
    table("lengths-code-single-then-end", alone.data()[:(alone.marks[2][2] + 7) // 8], "single-code", "truncated")
    # ---- repeats
    table("repeat-nothing-before", S().dynamic(b"A", cl=[(16, 3), (18, 62), 2, 2, (18, 138), (18, 51), 2, 2, 0],
                                               hlit=258, hdist=1, final=True), "repeat")
    table("repeat-16-past-end", S().dynamic(b"AB", cl=[(18, 65), 2, 2, (18, 138), (18, 51), 2, (16, 6)], hlit=258,
                                            hdist=4, final=True), "repeat", "edge")
    table("repeat-17-past-end", S().dynamic(b"AB", cl=[(18, 65), 2, 2, (18, 138), (18, 51), 2, 2, (17, 3)], hlit=258,
                                            hdist=2, final=True), "repeat", "edge")
    table("repeat-18-past-end", S().dynamic(b"AB", cl=[(18, 65), 2, 2, (18, 138), (18, 51), 2, 2, (18, 11)], hlit=258,
                                            hdist=10, final=True), "repeat", "edge")
    # ---- the two codes
    table("no-end-code", S().dynamic(b"AB", lit={65: 1, 66: 1}, final=True, end=False))
    table("4-code-length-lengths", S().dynamic(cl=[(18, 138), (18, 120)], cl_lengths={0: 1, 18: 1}, hlit=257,
                                               hdist=1, final=True, end=False), "empty-code", "limit")
    table("literal-code-over-full", S().dynamic(b"AB", lit={65: 1, 66: 1, EOB: 1}, final=True))
    table("literal-code-incomplete", S().dynamic(b"AB", lit={65: 2, 66: 2, EOB: 2}, final=True))
    short = dict(zip(list(range(65, 79)) + [EOB], list(range(1, 15)) + [15]))
    table("literal-code-incomplete-15", S().dynamic(b"A", lit=short, final=True), "edge")
    table("end-code-alone-2-bits", S().dynamic(lit={EOB: 2}, final=True), "single-code", "edge")
    table("one-literal-and-no-end", S().dynamic(b"A", lit={65: 1}, final=True, end=False), "single-code")
    table("distance-code-over-full", S().dynamic(b"AB", (3, 1), lit=AB, dist={0: 1, 1: 1, 2: 1}, final=True))
    table("distance-code-incomplete", S().dynamic(b"AB", (3, 1), lit=AB, dist={0: 2, 1: 2}, final=True))
    table("distance-code-single-2-bits", S().dynamic(b"AB", (3, 1), lit=AB, dist={0: 2}, final=True), "single-code",
          "edge")


def make_symbols():
    def symbol(ident, stream, *tags):
        bad(ident, "InvalidSymbol", stream, "symbol", *tags)

    symbol("literal-286", S().fixed(b"a", Sym(286), final=True), "fixed")
    symbol("literal-287", S().fixed(b"a", Sym(287), final=True), "fixed")
    for code in (30, 31):
        symbol("distance-%d" % code, S().fixed(b"a", Len(257), Dist(code), final=True), "fixed", "distance")
    symbol("end-code-other-bit", S().dynamic(Raw("1"), lit={EOB: 1}, final=True, end=False), "single-code")
    symbol("distance-code-other-bit", S().dynamic(b"AB", Len(257), Raw("1"), lit=AB, dist=ONE_DIST, final=True),
           "single-code", "distance")
    symbol("match-without-distance-code", S().dynamic(b"AB", Len(257), lit=AB, final=True), "empty-code", "distance")
    with_extra = {65: 2, 66: 2, EOB: 2, 265: 2}
    symbol("match-without-distance-code-at-end",
           S().dynamic(b"AB", Len(265, 1), lit=with_extra, final=True, end=False), "empty-code", "distance", "edge")


def make_distances():
    def far(ident, stream, *tags, **kw):
        bad(ident, "InvalidDistance", stream, "distance", *tags, **kw)

    far("distance-no-content", S().fixed((3, 1), final=True), "empty")
    far("distance-past-start", S().fixed(HELLO, (3, 6), final=True), "edge")
    far("distance-past-start-blocks", S().stored(b"ab").fixed(b"c", (3, 4), final=True), "blocks", "edge")
    far("distance-32768-past-start", S().fixed(*prefill(WINDOW - 1), (3, WINDOW), final=True), "limit", "edge")
    far("distance-past-start-and-limit", S().fixed(HELLO, (3, 6), final=True), "precedence", limit=5)


def make_orders():
    def first(ident, error, stream, *tags, **kw):
        bad(ident, error, stream, "precedence", *tags, **kw)

    broken = S().fixed(HELLO)
    broken.number(7, 3)
    first("limit-before-block-type", "ContentTooLong", broken, "limit", limit=4)
    first("limit-before-distance", "ContentTooLong", S().fixed(HELLO, (3, 9), final=True), "limit", limit=4)
    first("limit-before-cut", "ContentTooLong", S().fixed(HELLO, final=True).data()[:-1], "limit", "truncated", limit=4)
    first("limit-before-stored-cut", "ContentTooLong", S().stored(HELLO, True).data()[:-1], "limit", "truncated",
          "stored", limit=3)
    first("block-type-after-limit-reached", "InvalidBlockType", broken, "limit", limit=5)
    first("stored-length-before-limit", "StoredLengthMismatch", S().stored(HELLO, True, nlen=0), "limit", "stored",
          limit=0)
    first("symbol-before-limit", "InvalidSymbol", S().fixed(HELLO, Sym(286), b"!", final=True), "limit", limit=5)
    cut("cut-at-limit-stored", "byte", lambda k: S().stored(HELLO, True), "limit", "stored", which=3, where="before",
        limit=3)
    cut("cut-at-limit-match", "distance", lambda k: shifted(k).fixed(b"a", (9, 1), final=True), "limit", "match",
        limit=9)
    short = {97: 1, EOB: 1}
    cut("cut-counts-too-many", "counts", lambda k: shifted(k).dynamic(b"a", lit=short, hlit=288, final=True),
        "precedence", "code-table")
    # Three codes of one bit are over-full before the list of code-length code lengths ends.
    cut("cut-lengths-code-bad", "cl-lengths",
        lambda k: shifted(k).dynamic(cl=[], cl_lengths={16: 1, 17: 1, 18: 1, 15: 1}, hlit=257, hdist=1, final=True,
                                     end=False), "precedence", "code-table", most=True)


def make_cuts():
    bad("no-bytes", "Truncated", b"", "truncated", "empty")
    cut("cut-stored-before-len", "len", lambda k: S().stored(HELLO, True), where="before")
    cut("cut-stored-in-len", "len", lambda k: S().stored(HELLO, True))
    whole = S().stored(HELLO, True).data()
    bad("cut-stored-in-nlen", "Truncated", whole[:4], "truncated", "stored")
    bad("cut-stored-no-content", "Truncated", whole[:5], "truncated", "stored")
    bad("cut-stored-content", "Truncated", whole[:-1], "truncated", "stored")
    bad("cut-after-block", "Truncated", S().stored(HELLO), "truncated", "blocks")
    bad("cut-after-empty-block", "Truncated", S().fixed(), "truncated", "blocks", "empty")
    cut("cut-in-header", "header", lambda k: shifted(k).fixed(b"A").fixed(final=True), "blocks")

    def dyn(k):
        return shifted(k).dynamic(b"AB", (3, 1), lit=AB, dist=ONE_DIST, final=True)

    cut("cut-counts", "counts", dyn, "dynamic")
    cut("cut-lengths-code", "cl-lengths", dyn, "dynamic")
    cut("cut-code-length", "cl",
        lambda k: shifted(k).dynamic(b"ABBA", cl=AB_LENGTHS, cl_lengths=SEVEN, hlit=258, hdist=1, final=True),
        "dynamic", which=1)

    def repeats(k):
        return shifted(k).dynamic(bytes([0]), cl=[4, (16, 6), (17, 10), 4, (16, 6), (18, 138), (18, 94), 3, 0],
                                  hlit=257, hdist=1, final=True)

    for n in (16, 17, 18):
        cut("cut-repeat-%d-bits" % n, "cl%d-extra" % n, repeats, "dynamic", "repeat")

    cut("cut-repeat-nothing-before", "cl16-extra",
        lambda k: shifted(k).dynamic(b"A", cl=[(16, 3), (18, 62), 2, 2, (18, 138), (18, 51), 2, 2, 0], hlit=258, hdist=1,
                                     final=True), "dynamic", "repeat", "precedence", where="before")
    cut("cut-distance-lengths-no-end-code", "cl",
        lambda k: shifted(k).dynamic(b"AB", lit={65: 1, 66: 1}, dist={0: 1, 29: 1}, final=True, end=False),
        "dynamic", "precedence", where="before")
    cut("cut-length-extra-no-distance-code", "length-extra",
        lambda k: shifted(k).dynamic(b"AB", Len(265, 1), lit={65: 2, 66: 2, EOB: 2, 265: 2}, final=True, end=False),
        "dynamic", "match", "empty-code", "precedence", where="before")

    def match(k):
        return shifted(k).fixed(*prefill(40), Len(281, 5), Dist(10, 9), final=True)

    cut("cut-literal", "lit", lambda k: shifted(k).fixed(b"ab", final=True), "symbol")
    cut("cut-before-end-code", "end", lambda k: shifted(k).fixed(b"ab", final=True), "symbol", where="before")
    cut("cut-end-code", "end", lambda k: shifted(k).fixed(b"ab", final=True), "symbol")
    cut("cut-length-code", "length", match, "match")
    cut("cut-length-extra", "length-extra", match, "match")
    cut("cut-before-distance", "distance", match, "match", where="before")
    cut("cut-distance-code", "distance", match, "match")
    cut("cut-distance-extra", "distance-extra", match, "match")
    cut("cut-distance-extra-too-far", "distance-extra",
        lambda k: shifted(k).fixed(Len(257), Dist(29, 100), final=True), "match", "precedence")
    cut("cut-before-symbols", "lit", dyn, "dynamic", "symbol", which=-2, where="before")


def make_round_trip():
    def trip(ident, data, *tags):
        content = data.bytes if isinstance(data, Runs) else data
        args = byte_field("data", data)
        add("round-trip", "round-trip-" + ident, "round_trip", args, answer(args, content), list(tags))

    trip("empty", b"", "empty", "edge")
    trip("one-byte", b"\xff", "edge")
    trip("hello", HELLO, "literal")
    trip("repeats", ABC * 40, "match")
    trip("all-bytes-twice", bytes(range(256)) * 2, "literal", "match")
    trip("one-byte-run", b"a" * 2000, "match", "overlap")
    trip("noise", noise(1024), "literal", "incompressible")
    trip("noise-twice", noise(1500) * 2, "match", "distance")
    trip("a-stream", S().stored(HELLO).fixed(HELLO, final=True).data(), "near-miss")
    # Repeats 32,768 and 32,769 bytes back, in more bytes than one stored block holds.
    parts = ((noise(64), 1), (b"a", WINDOW - 64), (noise(64), 1), (b"b", WINDOW - 63), (noise(64), 1))
    trip("over-65535", Runs(*parts), "long", "distance", "limit")


make_stored()
make_fixed()
make_dynamic()
make_endings()
make_limits()
make_block_errors()
make_tables()
make_symbols()
make_distances()
make_orders()
make_cuts()
make_round_trip()


def text():
    with open(TEXT) as fh:
        out = fh.read()
    for group in dict.fromkeys(g for g, _ in VECTORS):
        block = "```test-vectors\n" + "".join(json.dumps(v) + "\n" for g, v in VECTORS if g == group) + "```\n"
        slot = "{{vectors:%s}}\n" % group
        assert out.count(slot) == 1, slot
        out = out.replace(slot, block + "\n")
    assert "{{" not in out
    return out.replace("\n\n\n", "\n\n").rstrip("\n") + "\n"


if __name__ == "__main__":
    os.makedirs(os.path.dirname(SPEC), exist_ok=True)
    with open(SPEC, "w") as fh:
        fh.write(text())
