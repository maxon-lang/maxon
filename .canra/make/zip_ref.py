"""A plain implementation of the zip spec, written from its text, to check the vectors.

It imports nothing of make_zip.py, and uses no archive or compression library.
"""


class ZipError(Exception):
    pass


def fail(name):
    raise ZipError(name)


ONES16, ONES32 = 0xFFFF, 0xFFFFFFFF


def u(b, at, size):
    return int.from_bytes(b[at:at + size], "little")


# ---------------------------------------------------------------- crc32, dos_time

def crc32(data):
    c = 0xFFFFFFFF
    for b in data:
        c ^= b
        for _ in range(8):
            c = c >> 1 ^ 0xEDB88320 if c & 1 else c >> 1
    return c ^ 0xFFFFFFFF


def dos_time(date, time):
    year, month, day = 1980 + (date >> 9), date >> 5 & 15, date & 31
    hour, minute, second = time >> 11, time >> 5 & 63, 2 * (time & 31)
    leap = year % 4 == 0 and (year % 100 != 0 or year % 400 == 0)
    lengths = [0, 31, 29 if leap else 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
    if not 1 <= month <= 12 or not 1 <= day <= lengths[month] or hour > 23 or minute > 59 or second > 58:
        fail("InvalidTime")
    return dict(year=year, month=month, day=day, hour=hour, minute=minute, second=second)


# ---------------------------------------------------------------- DEFLATE (RFC 1951)

class Bits:
    def __init__(self, data):
        self.data, self.at = data, 0

    def bit(self):
        if self.at >= 8 * len(self.data):
            fail("BadDeflate")
        self.at += 1
        return self.data[self.at - 1 >> 3] >> (self.at - 1 & 7) & 1

    def bits(self, n):
        return sum(self.bit() << i for i in range(n))


def codes(lengths):
    """{(length, code): symbol}; an over-subscribed set is invalid."""
    out, code = {}, 0
    for n in range(1, 16):
        for symbol, m in enumerate(lengths):
            if m == n:
                out[n, code] = symbol
                code += 1
        if code > 1 << n:
            fail("BadDeflate")
        code <<= 1
    return out


def symbol(bits, table):
    code = 0
    for n in range(1, 16):
        code = code << 1 | bits.bit()
        if (n, code) in table:
            return table[n, code]
    fail("BadDeflate")


FIXED = codes([8] * 144 + [9] * 112 + [7] * 24 + [8] * 8), codes([5] * 30)
ORDER = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15]


def spans(first, extras):
    out = []
    for n in extras:
        out.append((first, n))
        first += 1 << n
    return out


LENGTHS = spans(3, [0] * 8 + [1] * 4 + [2] * 4 + [3] * 4 + [4] * 4 + [5] * 4) + [(258, 0)]
DISTANCES = spans(1, [0, 0] + [n for n in range(14) for _ in (0, 1)])


def inflate(data, size):
    out, bits, last = bytearray(), Bits(data), False

    def put(byte):
        if len(out) == size:
            fail("SizeMismatch")
        out.append(byte)

    while not last:
        last, kind = bits.bit(), bits.bits(2)
        if kind == 3:
            fail("BadDeflate")
        if kind == 0:
            bits.at = (bits.at + 7) // 8 * 8
            n, inverse = bits.bits(16), bits.bits(16)
            if n ^ inverse != 0xFFFF:
                fail("BadDeflate")
            for _ in range(n):
                put(bits.bits(8))
            continue
        literals, distances = FIXED
        if kind == 2:
            n, m, k = bits.bits(5) + 257, bits.bits(5) + 1, bits.bits(4) + 4
            small = [0] * 19
            for i in ORDER[:k]:
                small[i] = bits.bits(3)
            small, lengths = codes(small), []
            while len(lengths) < n + m:
                s = symbol(bits, small)
                if s < 16:
                    lengths.append(s)
                elif s == 16:
                    if not lengths:
                        fail("BadDeflate")
                    lengths += lengths[-1:] * (3 + bits.bits(2))
                else:
                    lengths += [0] * (3 + bits.bits(3) if s == 17 else 11 + bits.bits(7))
            if len(lengths) > n + m or lengths[256] == 0:
                fail("BadDeflate")
            literals, distances = codes(lengths[:n]), codes(lengths[n:])
        while (s := symbol(bits, literals)) != 256:
            if s < 256:
                put(s)
                continue
            if s > 285:
                fail("BadDeflate")
            base, extra = LENGTHS[s - 257]
            length = base + bits.bits(extra)
            base, extra = DISTANCES[symbol(bits, distances)]
            distance = base + bits.bits(extra)
            if distance > len(out):
                fail("BadDeflate")
            for _ in range(length):
                put(out[-distance])
    if (bits.at + 7) // 8 != len(data):
        fail("BadDeflate")
    if len(out) != size:
        fail("SizeMismatch")
    return bytes(out)


# ---------------------------------------------------------------- read

def is_utf8(b):
    try:
        b.decode("utf-8")
        return True
    except UnicodeDecodeError:
        return False


def items(b, broken=False):
    """The items of an extra field; when it is malformed, None, or the items before the broken one."""
    out, at = [], 0
    while len(b) - at >= 4:
        n = u(b, at + 2, 2)
        if at + 4 + n > len(b):
            return out if broken else None
        out.append((u(b, at, 2), b[at + 4:at + 4 + n]))
        at += 4 + n
    return out


def unicode_name(field, name):
    """The name a Unicode Path item holds, or None when it cannot be used."""
    if len(field) >= 6 and field[0] == 1 and u(field, 1, 4) == crc32(name) and is_utf8(field[5:]):
        return field[5:]
    return None


def end_records(a):
    t = len(a.rstrip(b"\0"))
    return [p for p in range(max(0, t - 65557), len(a) - 21)
            if a[p:p + 4] == b"PK\5\6" and t <= p + 22 + u(a, p + 20, 2) <= len(a)]


def read(a):
    # Step 1
    found = end_records(a)
    if not found:
        fail("NoEndRecord")
    if len(found) > 1:
        fail("BadStructure")
    p = found[0]
    disks = [u(a, p + 4, 2), u(a, p + 6, 2)]
    values = [(u(a, p + 8, 2), ONES16), (u(a, p + 10, 2), ONES16), (u(a, p + 12, 4), ONES32), (u(a, p + 16, 4), ONES32)]
    # Step 2
    L = p - 20
    z = r = None
    if L >= 0 and u(a, L, 4) == 0x07064B50:
        if u(a, L + 4, 4) != 0 or u(a, L + 16, 4) > 1:
            fail("SplitArchive")
        r = u(a, L + 8, 8)
        if r + 56 <= L and u(a, r, 4) == 0x06064B50:
            z = r
        elif L >= 56 and u(a, L - 56, 4) == 0x06064B50:
            z = L - 56
        else:
            fail("BadStructure")
        if z + 12 + u(a, z + 4, 8) != L:
            fail("BadStructure")
        if u(a, z + 16, 4) or u(a, z + 20, 4) or any(d not in (0, ONES16) for d in disks):
            fail("SplitArchive")
        numbers = []
        for i, (value, ones) in enumerate(values):
            wide = u(a, z + 24 + 8 * i, 8)
            if value != ones and value != wide:
                fail("BadStructure")
            numbers.append(wide)
        D = z
    else:
        if disks != [0, 0]:
            fail("SplitArchive")
        numbers, D = [v for v, _ in values], p
    # Step 3
    here, count, size, offset = numbers
    if here != count:
        fail("BadStructure")
    C = D - size
    if C < 0 or C < offset:
        fail("BadStructure")
    prefix = C - offset
    if z is not None and r + prefix != z:
        fail("BadStructure")
    # Step 4
    entries, at = [], C
    for _ in range(count):
        if at + 46 > D or u(a, at, 4) != 0x02014B50:
            fail("BadStructure")
        n, m, k = u(a, at + 28, 2), u(a, at + 30, 2), u(a, at + 32, 2)
        after = at + 46 + n + m + k
        if after > D:
            fail("BadStructure")
        name, extra, comment = a[at + 46:at + 46 + n], items(a[at + 46 + n:at + 46 + n + m]), a[after - k:after]
        if extra is None:
            fail("BadStructure")
        ids = [i for i, _ in extra]
        if any(ids.count(i) > 1 for i in (1, 0x5455, 0x7075)):
            fail("BadStructure")
        by_id = dict(extra)
        fields = [(u(a, at + 24, 4), ONES32, 8), (u(a, at + 20, 4), ONES32, 8), (u(a, at + 42, 4), ONES32, 8), (u(a, at + 34, 2), ONES16, 4)]
        needed = [v == ones for v, ones, _ in fields]
        real = [v for v, _, _ in fields]
        if any(needed):
            if 1 not in by_id:
                fail("BadStructure")
            data = by_id[1]
            for i, (_, _, width) in enumerate(fields):
                if needed[i]:
                    if len(data) < width:
                        fail("BadStructure")
                    real[i], data = u(data, 0, width), data[width:]
            if data and False in needed[:max(i for i in range(4) if needed[i])]:
                fail("BadStructure")
        usize, csize, local, disk = real
        if disk:
            fail("SplitArchive")
        flags, made_by, attributes = u(a, at + 8, 2), u(a, at + 4, 2), u(a, at + 38, 4)
        if flags & 0x800 and not (is_utf8(name) and is_utf8(comment)):
            fail("BadStructure")
        kind = "Directory" if name.endswith(b"/") else \
            "Symlink" if made_by >> 8 == 3 and attributes >> 16 & 0xF000 == 0xA000 else "File"
        if kind == "Directory" and usize:
            fail("BadStructure")
        path = unicode_name(by_id.get(0x7075, b""), name)
        mtime, ut = None, by_id.get(0x5455, b"")
        if len(ut) >= 5 and ut[0] & 1:
            mtime = int.from_bytes(ut[1:5], "little", signed=True)
        entries.append(dict(flags=flags, csize=csize, usize=usize, offset=local, result=dict(
            name_hex=name.hex(), utf8=bool(flags & 0x800), unicode_path_hex=None if path is None else path.hex(), kind=kind,
            method=u(a, at + 10, 2), crc32=u(a, at + 16, 4), dos_date=u(a, at + 14, 2), dos_time=u(a, at + 12, 2),
            unix_mtime=mtime, made_by=made_by, external_attributes=attributes,
            extra=[dict(id=i, data_hex=d.hex()) for i, d in extra], comment_hex=comment.hex())))
        at = after
    if at != D and not (D - at >= 6 and u(a, at, 4) == 0x05054B50 and at + 6 + u(a, at + 4, 2) == D):
        fail("BadStructure")
    # Step 5
    for e in entries:
        w = e["result"]
        h = e["offset"] + prefix
        if h + 30 > len(a):
            fail("Truncated")
        if u(a, h, 4) != 0x04034B50:
            fail("BadStructure")
        n, m = u(a, h + 26, 2), u(a, h + 28, 2)
        data = h + 30 + n + m
        if data > len(a):
            fail("Truncated")
        mask = 1 | 8 | 0x20 | 0x40 | 0x800
        if (u(a, h + 6, 2) ^ e["flags"]) & mask or u(a, h + 8, 2) != w["method"] or a[h + 30:h + 30 + n].hex() != w["name_hex"]:
            fail("HeaderMismatch")
        csize, usize = u(a, h + 18, 4), u(a, h + 22, 4)
        if ONES32 in (csize, usize):
            wide = [d for i, d in items(a[h + 30 + n:data]) or [] if i == 1]
            if len(wide) != 1 or len(wide[0]) < 16:
                fail("BadStructure")
            usize = u(wide[0], 0, 8) if usize == ONES32 else usize
            csize = u(wide[0], 8, 8) if csize == ONES32 else csize
        for mine, right in ((u(a, h + 14, 4), w["crc32"]), (csize, e["csize"]), (usize, e["usize"])):
            if mine != right and not (e["flags"] & 8 and mine == 0):
                fail("HeaderMismatch")
        name = bytes.fromhex(w["name_hex"])
        said = name if w["unicode_path_hex"] is None else bytes.fromhex(w["unicode_path_hex"])
        for i, d in items(a[h + 30 + n:data], broken=True):
            if i == 0x7075 and unicode_name(d, name) not in (None, said):
                fail("HeaderMismatch")
        end = data + e["csize"]
        if end > len(a):
            fail("Truncated")
        e["data"] = a[data:end]
        if e["flags"] & 8:
            for signature, width in ((True, 4), (True, 8), (False, 4), (False, 8)):
                if max(e["csize"], e["usize"]) >= 1 << 8 * width:
                    continue
                form = (b"PK\7\x08" if signature else b"") + w["crc32"].to_bytes(4, "little") + \
                    e["csize"].to_bytes(width, "little") + e["usize"].to_bytes(width, "little")
                if a[end:end + len(form)] == form:
                    end += len(form)
                    break
            else:
                fail("HeaderMismatch")
        e["extent"] = (h, end)
    # Step 6
    reached = 0
    for start, end in sorted(e["extent"] for e in entries):
        if start < reached or end > C:
            fail("Overlap")
        reached = end
    # Step 7
    for e in entries:
        w = e["result"]
        if e["flags"] & 0x41:
            fail("Encrypted")
        if w["method"] not in (0, 8) or e["flags"] & 0x20:
            fail("UnsupportedMethod")
        if w["method"] == 0:
            if e["csize"] != e["usize"]:
                fail("SizeMismatch")
            content = e["data"]
        elif e["csize"] == e["usize"] == 0:
            content = b""
        else:
            content = inflate(e["data"], e["usize"])
        if crc32(content) != w["crc32"]:
            fail("CrcMismatch")
        w["content_hex"] = content.hex()
    return dict(entries=[e["result"] for e in entries], comment_hex=a[p + 22:p + 22 + u(a, p + 20, 2)].hex())


# ---------------------------------------------------------------- write, round_trip

def deflate(data):
    """Fixed codes, literals only."""
    bits = "1" + "10"
    for b in data:
        bits += format(48 + b, "08b") if b < 144 else format(400 + b - 144, "09b")
    bits += "0000000"
    bits += "0" * (-len(bits) % 8)
    return bytes(int(bits[i:i + 8][::-1], 2) for i in range(0, len(bits), 8))


def write(entries, comment, stream=False):
    out, directory = b"", b""
    le = lambda *pairs: b"".join(v.to_bytes(n, "little") for v, n in pairs)
    if len(comment) > 65535:
        fail("InvalidEntry")
    for e in entries:
        name, content, note = (bytes.fromhex(e[k]) for k in ("name_hex", "content_hex", "comment_hex"))
        extra = [(x["id"], bytes.fromhex(x["data_hex"])) for x in e["extra"]]
        ids = [i for i, _ in extra]
        if (e["method"] not in (0, 8) or name.endswith(b"/") and content or name[:1] == b"/"
                or name[:1].isalpha() and name[1:2] == b":" or b"\\" in name
                or e["utf8"] and not (is_utf8(name) and is_utf8(note))
                or 1 in ids or ids.count(0x5455) > 1 or ids.count(0x7075) > 1
                or max(len(name), len(note), sum(4 + len(d) for _, d in extra)) > 65535
                or not all(0 <= v < 0x10000 for v in [e["dos_date"], e["dos_time"], e["made_by"], *ids])
                or not 0 <= e["external_attributes"] < 1 << 32):
            fail("InvalidEntry")
        data = deflate(content) if e["method"] else content
        flags = (0x800 if e["utf8"] else 0) | (8 if stream else 0)
        head = le((20, 2), (flags, 2), (e["method"], 2), (e["dos_time"], 2), (e["dos_date"], 2))
        sums = le((crc32(content), 4), (len(data), 4), (len(content), 4))
        listed = b"".join(le((i, 2), (len(d), 2)) + d for i, d in extra)
        directory += b"PK\1\2" + le((e["made_by"], 2)) + head + sums + \
            le((len(name), 2), (len(listed), 2), (len(note), 2), (0, 2), (0, 2), (e["external_attributes"], 4), (len(out), 4)) + \
            name + listed + note
        out += b"PK\3\4" + head + (bytes(12) if stream else sums) + le((len(name), 2), (0, 2)) + name + data
        if stream:
            out += b"PK\7\x08" + sums
    start = len(out)
    if directory[-20:-16] == b"PK\6\7":
        z = len(out) + len(directory)
        record = b"PK\6\6" + le((44, 8), (45, 2), (45, 2), (0, 4), (0, 4), (len(entries), 8), (len(entries), 8), (len(directory), 8), (len(out), 8))
        locator = b"PK\6\7" + le((0, 4), (z, 8), (1, 4))
    else:
        record = locator = b""
    out += directory + record + locator + b"PK\5\6" + le((0, 2), (0, 2), (len(entries), 2), (len(entries), 2), (len(directory), 4), (start, 4), (len(comment), 2)) + comment
    if len(end_records(out)) != 1:
        fail("InvalidEntry")
    return out


def round_trip(entries, comment, stream=False):
    return read(write(entries, comment, stream))
