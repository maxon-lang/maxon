"""A plain implementation of the deflate spec, written from its text, to check the vectors.

It imports nothing of make_deflate.py, and uses no compression library. It reads bit by bit.
"""


class InflateError(Exception):
    pass


def fail(name):
    raise InflateError(name)


ORDER = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15]


def spans(first, extras):
    """(base, extra bits) of each symbol: the ranges follow one another."""
    out = []
    for n in extras:
        out.append((first, n))
        first += 1 << n
    return out


LENGTHS = spans(3, [0] * 8 + [1] * 4 + [2] * 4 + [3] * 4 + [4] * 4 + [5] * 4) + [(258, 0)]     # 257..285
DISTANCES = spans(1, [0, 0] + [n for n in range(14) for _ in (0, 1)])                          # 0..29


# ---------------------------------------------------------------- reading

class Bits:
    def __init__(self, data):
        self.data, self.at = data, 0

    def bit(self):
        if self.at >= 8 * len(self.data):
            fail("Truncated")
        value = self.data[self.at // 8] >> self.at % 8 & 1
        self.at += 1
        return value

    def number(self, n):
        return sum(self.bit() << i for i in range(n))

    def align(self):
        self.at = (self.at + 7) // 8 * 8


class Code:
    """A code from its lengths (3.2.2). `left` is the share of the code space that no code takes, in units
    of a code of 15 bits: below 0 is over-full."""

    def __init__(self, lengths):
        self.left = 1 << 15
        self.symbols, self.starts = {}, {""}
        self.used = [n for n in lengths if n]
        code = 0
        for n in range(1, 16):
            code <<= 1
            for symbol, m in enumerate(lengths):
                if m != n:
                    continue
                self.left -= 1 << 15 - n
                if code < 1 << n:
                    text = format(code, "0%db" % n)
                    self.symbols[text] = symbol
                    self.starts.update(text[:i] for i in range(1, n))
                code += 1

    def complete(self):
        return self.left == 0

    def one_bit(self):
        return self.used == [1]

    def read(self, bits):
        text = ""
        if not self.symbols:
            fail("InvalidSymbol")
        while True:
            text += str(bits.bit())
            if text in self.symbols:
                return self.symbols[text]
            if text not in self.starts:
                fail("InvalidSymbol")


FIXED = Code([8] * 144 + [9] * 112 + [7] * 24 + [8] * 8), Code([5] * 32)


def dynamic_codes(bits):
    hlit, hdist, hclen = bits.number(5) + 257, bits.number(5) + 1, bits.number(4) + 4
    if hlit > 286 or hdist > 30:
        fail("InvalidCodeTable")
    of_lengths = [0] * 19
    values = [bits.number(3) for _ in range(hclen)]
    for symbol, n in zip(ORDER, values):
        of_lengths[symbol] = n
    of_lengths = Code(of_lengths)
    if not of_lengths.complete():
        fail("InvalidCodeTable")
    lengths = []
    while len(lengths) < hlit + hdist:
        symbol = of_lengths.read(bits)
        if symbol < 16:
            lengths.append(symbol)
            continue
        extra, least = {16: (2, 3), 17: (3, 3), 18: (7, 11)}[symbol]
        times = least + bits.number(extra)
        if symbol == 16 and not lengths:
            fail("InvalidCodeTable")
        if len(lengths) + times > hlit + hdist:
            fail("InvalidCodeTable")
        lengths += [lengths[-1] if symbol == 16 else 0] * times
    literal_lengths, distance_lengths = lengths[:hlit], lengths[hlit:]
    literals, distances = Code(literal_lengths), Code(distance_lengths)
    if not literal_lengths[256]:
        fail("InvalidCodeTable")
    if not (literals.complete() or literals.one_bit()):
        fail("InvalidCodeTable")
    if not (distances.complete() or distances.one_bit() or not distances.used):
        fail("InvalidCodeTable")
    return literals, distances


def inflate(data, limit):
    """(content, used), or InflateError."""
    bits, out = Bits(data), bytearray()

    def room(n):
        if limit is not None and len(out) + n > limit:
            fail("ContentTooLong")

    last = False
    while not last:
        header = bits.number(3)
        last, kind = header & 1, header >> 1
        if kind == 3:
            fail("InvalidBlockType")
        if kind == 0:
            bits.align()
            both = bits.number(32)
            size, inverse = both & 0xFFFF, both >> 16
            if size ^ inverse != 0xFFFF:
                fail("StoredLengthMismatch")
            for _ in range(size):
                byte = bits.number(8)
                room(1)
                out.append(byte)
            continue
        literals, distances = FIXED if kind == 1 else dynamic_codes(bits)
        while True:
            symbol = literals.read(bits)
            if symbol == 256:
                break
            if symbol < 256:
                room(1)
                out.append(symbol)
                continue
            if symbol > 285:
                fail("InvalidSymbol")
            base, extra = LENGTHS[symbol - 257]
            length = base + bits.number(extra)
            symbol = distances.read(bits)
            if symbol > 29:
                fail("InvalidSymbol")
            base, extra = DISTANCES[symbol]
            distance = base + bits.number(extra)
            if distance > len(out):
                fail("InvalidDistance")
            room(length)
            for _ in range(length):
                out.append(out[-distance])
    bits.align()
    return bytes(out), bits.at // 8


# ---------------------------------------------------------------- two writers for round_trip

def write_stored(content, size=40000):
    """Stored blocks only."""
    parts = [content[i:i + size] for i in range(0, len(content), size)] or [b""]
    out = bytearray()
    for k, part in enumerate(parts):
        out.append(1 if k == len(parts) - 1 else 0)
        out += len(part).to_bytes(2, "little") + (len(part) ^ 0xFFFF).to_bytes(2, "little") + part
    return bytes(out)


def fixed_code(symbol):
    """(code, length) of a literal/length symbol of the fixed code (3.2.6)."""
    if symbol < 144:
        return 0x30 + symbol, 8
    if symbol < 256:
        return 0x190 + symbol - 144, 9
    if symbol < 280:
        return symbol - 256, 7
    return 0xC0 + symbol - 280, 8


def slot(table, value):
    """The index, the extra bits and their value for a length or a distance."""
    index = max(i for i, (base, _) in enumerate(table) if base <= value)
    base, extra = table[index]
    return index, extra, value - base


def write_fixed(content):
    """One block of the fixed code, with the longest match among the places that begin with the same 3 bytes."""
    stream = []     # bits, in the order of the stream

    def number(value, n):
        stream.extend(value >> i & 1 for i in range(n))

    def code(value, n):
        stream.extend(value >> i & 1 for i in reversed(range(n)))

    number(1, 1)
    number(1, 2)
    at, places = 0, {}
    while at < len(content):
        best, back = 0, 0
        for start in reversed(places.get(content[at:at + 3], [])[-32:]):
            if at - start > 32768:
                break
            n = 0
            while n < 258 and at + n < len(content) and content[start + n] == content[at + n]:
                n += 1
            if n > best:
                best, back = n, at - start
        step = best if best >= 3 else 1
        if best >= 3:
            index, extra, value = slot(LENGTHS, best)
            code(*fixed_code(257 + index))
            number(value, extra)
            index, extra, value = slot(DISTANCES, back)
            code(index, 5)
            number(value, extra)
        else:
            code(*fixed_code(content[at]))
        for i in range(at, at + step):
            places.setdefault(content[i:i + 3], []).append(i)
        at += step
    code(*fixed_code(256))
    return bytes(sum(b << i for i, b in enumerate(stream[at:at + 8])) for at in range(0, len(stream), 8))


WRITERS = (write_stored, write_fixed)


def round_trip(content, writer):
    data = writer(content)
    out, used = inflate(data, len(content))
    if used != len(data):
        raise AssertionError("the writer's stream is not used to its end")
    return out
