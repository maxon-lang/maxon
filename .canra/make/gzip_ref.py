"""A plain implementation of the gzip spec, written from its text, to check the vectors.

It imports nothing of make_gzip.py, and uses no archive or compression library. The DEFLATE
decoder reads one bit at a time and keeps to the items of the deflate spec, so that a cut stream
has the answer that spec gives.
"""


class GzipError(Exception):
    pass


class DeflateError(Exception):
    pass


def bad(name):
    raise DeflateError(name)


def u(b, at, size):
    return int.from_bytes(b[at:at + size], "little")


def crc32(data):
    c = 0xFFFFFFFF
    for b in data:
        c ^= b
        for _ in range(8):
            c = c >> 1 ^ 0xEDB88320 if c & 1 else c >> 1
    return c ^ 0xFFFFFFFF


# ---------------------------------------------------------------- DEFLATE (RFC 1951)

class Bits:
    def __init__(self, data):
        self.data, self.at = data, 0

    def bit(self):
        if self.at >= 8 * len(self.data):
            bad("Truncated")
        self.at += 1
        return self.data[self.at - 1 >> 3] >> (self.at - 1 & 7) & 1

    def bits(self, n):
        """One item of n bits: all of them must be there."""
        if self.at + n > 8 * len(self.data):
            bad("Truncated")
        return sum(self.bit() << i for i in range(n))


def codes(lengths):
    """{(length, code): symbol}, for any lengths that are not over-full."""
    out, code = {}, 0
    for n in range(1, 16):
        for symbol, m in enumerate(lengths):
            if m == n:
                out[n, code] = symbol
                code += 1
        code <<= 1
    return out


def check_code(lengths, single, empty):
    """The code must be complete. `single` also allows one code of one bit, `empty` no code."""
    used = [n for n in lengths if n]
    space = sum(1 << 15 - n for n in used)
    if space == 1 << 15 or single and used == [1] or empty and not used:
        return codes(lengths)
    bad("InvalidCodeTable")


def symbol(bits, table):
    code = 0
    for n in range(1, 16):
        code = code << 1 | bits.bit()
        if (n, code) in table:
            return table[n, code]
        if not any(m > n and c >> (m - n) == code for m, c in table):
            bad("InvalidSymbol")
    bad("InvalidSymbol")


FIXED = codes([8] * 144 + [9] * 112 + [7] * 24 + [8] * 8), codes([5] * 32)
ORDER = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15]


def spans(first, extras):
    out = []
    for n in extras:
        out.append((first, n))
        first += 1 << n
    return out


LENGTHS = spans(3, [0] * 8 + [1] * 4 + [2] * 4 + [3] * 4 + [4] * 4 + [5] * 4) + [(258, 0)]
DISTANCES = spans(1, [0, 0] + [n for n in range(14) for _ in (0, 1)])


def dynamic(bits):
    head = bits.bits(14)
    n, m, k = (head & 31) + 257, (head >> 5 & 31) + 1, (head >> 10) + 4
    if n > 286 or m > 30:
        bad("InvalidCodeTable")
    all_of_them = bits.bits(3 * k)
    small = [0] * 19
    for i, at in enumerate(ORDER[:k]):
        small[at] = all_of_them >> 3 * i & 7
    small, lengths = check_code(small, False, False), []
    while len(lengths) < n + m:
        s = symbol(bits, small)
        if s < 16:
            lengths.append(s)
            continue
        if s == 16:
            times = 3 + bits.bits(2)
            if not lengths:
                bad("InvalidCodeTable")
            value = lengths[-1]
        else:
            times = 3 + bits.bits(3) if s == 17 else 11 + bits.bits(7)
            value = 0
        if len(lengths) + times > n + m:
            bad("InvalidCodeTable")
        lengths += [value] * times
    if lengths[256] == 0:
        bad("InvalidCodeTable")
    return check_code(lengths[:n], True, False), check_code(lengths[n:], True, True)


def inflate(data, limit):
    """(content, used)"""
    out, bits, last = bytearray(), Bits(data), False

    def put(byte):
        if limit is not None and len(out) >= limit:
            bad("ContentTooLong")
        out.append(byte)

    while not last:
        head = bits.bits(3)
        last, kind = head & 1, head >> 1
        if kind == 3:
            bad("InvalidBlockType")
        if kind == 0:
            bits.at = (bits.at + 7) // 8 * 8
            both = bits.bits(32)
            n = both & 0xFFFF
            if n ^ both >> 16 != 0xFFFF:
                bad("StoredLengthMismatch")
            for _ in range(n):
                put(bits.bits(8))
            continue
        literals, distances = FIXED if kind == 1 else dynamic(bits)
        while (s := symbol(bits, literals)) != 256:
            if s < 256:
                put(s)
                continue
            if s > 285:
                bad("InvalidSymbol")
            base, extra = LENGTHS[s - 257]
            length = base + bits.bits(extra)
            if not distances:
                bad("InvalidSymbol")
            d = symbol(bits, distances)
            if d > 29:
                bad("InvalidSymbol")
            base, extra = DISTANCES[d]
            distance = base + bits.bits(extra)
            if distance > len(out):
                bad("InvalidDistance")
            if limit is not None and len(out) + length > limit:
                bad("ContentTooLong")
            for _ in range(length):
                out.append(out[-distance])
    return bytes(out), (bits.at + 7) // 8


# ---------------------------------------------------------------- read

def read(data, limit):
    members, at, total = [], 0, 0

    def fail(name):
        raise GzipError(name)

    def take(n):
        nonlocal at
        if n > len(data) - at:
            fail("Truncated")
        at += n
        return data[at - n:at]

    def text_field():
        end = data.find(b"\0", at)
        if end < 0:
            fail("Truncated")
        return take(end - at + 1)[:-1]

    while True:
        start = at
        other = "TrailingData" if members else "NotGzip"
        if at == len(data) and members:
            return members
        if take(1) != b"\x1f":
            fail(other)
        if take(1) != b"\x8b":
            fail(other)
        if take(1) != b"\x08":
            fail("UnsupportedMethod")
        flags = take(1)[0]
        if flags & 0xE0:
            fail("ReservedFlag")
        fixed = take(6)
        extra = name = comment = None
        if flags & 4:
            extra = take(u(take(2), 0, 2))
        if flags & 8:
            name = text_field()
        if flags & 16:
            comment = text_field()
        if flags & 2:
            header = data[start:at]
            if u(take(2), 0, 2) != crc32(header) & 0xFFFF:
                fail("HeaderCrcMismatch")
        try:
            content, used = inflate(data[at:], None if limit is None else limit - total)
        except DeflateError as e:
            fail(str(e) if str(e) in ("Truncated", "ContentTooLong") else "BadDeflate")
        at += used
        total += len(content)
        trailer = take(8)
        if u(trailer, 0, 4) != crc32(content):
            fail("CrcMismatch")
        if u(trailer, 4, 4) != len(content) % (1 << 32):
            fail("SizeMismatch")
        members.append(dict(
            text=bool(flags & 1), mtime=u(fixed, 0, 4), xfl=fixed[4], os=fixed[5],
            extra_hex=None if extra is None else extra.hex(), name_hex=None if name is None else name.hex(),
            comment_hex=None if comment is None else comment.hex(), content_hex=content.hex()))


# ---------------------------------------------------------------- write, round_trip

def write(data):
    """One member with no optional field, and stored blocks."""
    out = b"\x1f\x8b\x08\x00" + bytes(4) + b"\x00\xff"
    blocks = [data[i:i + 0xFFFF] for i in range(0, len(data), 0xFFFF)] or [b""]
    for i, block in enumerate(blocks):
        n = len(block)
        out += bytes([i == len(blocks) - 1]) + n.to_bytes(2, "little") + (n ^ 0xFFFF).to_bytes(2, "little") + block
    return out + crc32(data).to_bytes(4, "little") + (len(data) % (1 << 32)).to_bytes(4, "little")


def round_trip(data):
    members = read(write(data), len(data))
    assert len(members) == 1
    return dict(content_hex=members[0]["content_hex"])
