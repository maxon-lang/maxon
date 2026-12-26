"""A reference implementation of the tar spec, written from its text alone. check_tar.py runs every vector on it."""
import re

LOW, HIGH = -2**63, 2**63 - 1


class TarError(Exception):
    pass


def parse_number(field):
    if field[:1] in (b"\x80", b"\xff"):
        n = int.from_bytes(field[1:], "big")
        if field[0] == 0xFF:
            n -= 256 ** (len(field) - 1)
    else:
        used, _, rest = field.partition(b"\0")
        m = re.fullmatch(rb" *([0-7]*) *", used)
        if not m or not m[1] and rest.strip(b" \0"):
            raise TarError("BadNumber")
        n = int(m[1] or b"0", 8)
    if not LOW <= n <= HIGH:
        raise TarError("BadNumber")
    return n


def checksum(header):
    block = header[:148] + b" " * 8 + header[156:]
    return {"unsigned": sum(block), "signed": sum((x ^ 128) - 128 for x in block)}


def pax_record(key, value):
    if not key or b"=" in key:
        raise TarError("InvalidRecord")
    rest = len(key) + len(value) + 3
    digits = 1
    while len(str(rest + digits)) != digits:
        digits += 1
    return b"%d %s=%s\n" % (rest + digits, key, value)


def text(field):
    return field.split(b"\0", 1)[0]


def canonical(value):
    """An mtime value of a record as canonical text, or None when its form or range is wrong."""
    m = re.fullmatch(r"(-?)([0-9]+)(?:\.([0-9]*))?", value)
    if not m:
        return None
    whole, fraction = m[2].lstrip("0") or "0", (m[3] or "").rstrip("0")
    if len(whole) > 19:
        return None
    if m[1] and (whole != "0" or fraction):
        if int(whole) > 2**63 or int(whole) == 2**63 and fraction:
            return None
        whole = "-" + whole
    elif int(whole) > HIGH:
        return None
    return whole + ("." + fraction if fraction else "")


def records(content):
    found = {}
    at = 0
    while at < len(content):
        m = re.compile(rb"([0-9]+) ").match(content, at)
        if not m:
            raise TarError("BadExtendedHeader")
        digits = m[1].lstrip(b"0")
        if len(digits) > 18:
            raise TarError("BadExtendedHeader")
        end = at + int(digits or b"0")
        if end > len(content) or end <= m.end() or content[end - 1:end] != b"\n":
            raise TarError("BadExtendedHeader")
        key, equals, value = content[m.end():end - 1].partition(b"=")
        if not key or not equals:
            raise TarError("BadExtendedHeader")
        if key.startswith(b"GNU.sparse.") or key.startswith(b"GNU.volume.") and key != b"GNU.volume.label":
            raise TarError("Unsupported")
        if key in (b"size", b"uid", b"gid"):
            if not re.fullmatch(rb"[0-9]+" if key == b"size" else rb"-?[0-9]+", value):
                raise TarError("BadExtendedHeader")
            value = int(value) if len(value.lstrip(b"-0")) < 20 else 2**64
            if not LOW <= value <= HIGH:
                raise TarError("BadExtendedHeader")
        elif key == b"mtime":
            value = canonical(value.decode("latin-1"))
            if value is None:
                raise TarError("BadExtendedHeader")
        found[key] = value
        at = end
    return found


def read(archive):
    entries, position, shared = [], 0, {}
    pending = {}                    # "x", "L", "K" -> value

    def take(size):
        nonlocal position
        start = position + 512
        if size > len(archive) - start or -size % 512 > len(archive) - start - size:
            raise TarError("Truncated")
        position = start + size + -size % 512
        return archive[start:start + size]

    def finish(end):
        if pending:
            raise TarError("BadExtendedHeader")
        return {"entries": entries, "end": end}

    while True:
        left = len(archive) - position
        if left == 0:
            return finish("None")
        if left < 512:
            raise TarError("Truncated")
        h = archive[position:position + 512]
        if not any(h):
            if pending or left == 512:
                return finish("OneZeroBlock")
            if left < 1024:
                raise TarError("Truncated")
            if any(archive[position + 512:position + 1024]):
                raise TarError("LoneZeroBlock")
            return finish("TwoZeroBlocks")
        try:
            stated = None if h[148] & 128 else parse_number(h[148:156])
        except TarError:
            stated = None
        if stated is None or stated not in checksum(h).values():
            raise TarError("BadChecksum")
        flag = h[156:157]
        if flag in b"SMDNXAE" and flag:
            raise TarError("Unsupported")
        if flag == b"V":
            if pending:
                raise TarError("BadExtendedHeader")
            size = parse_number(h[124:136])
            if size:
                raise TarError("BadNumber" if size < 0 else "BadSize")
            position += 512
            continue
        if flag in (b"x", b"g", b"L", b"K"):
            kind = flag.decode()
            if kind in pending:
                raise TarError("BadExtendedHeader")
            size = parse_number(h[124:136])
            if size < 0:
                raise TarError("BadNumber")
            content = take(size)
            if kind == "g":
                shared.update(records(content))
            else:
                pending[kind] = records(content) if kind == "x" else text(content)
            continue
        entries.append(entry(h, flag, {**shared, **pending.get("x", {})}, pending, take))
        pending.clear()


def entry(h, flag, effect, pending, take):
    if "L" in pending and b"path" in effect or "K" in pending and b"linkpath" in effect:
        raise TarError("BadExtendedHeader")
    ustar, gnu = h[257:263] == b"ustar\0", h[257:265] == b"ustar  \0"
    number = {}
    for key, at, width in ((b"mode", 100, 8), (b"uid", 108, 8), (b"gid", 116, 8), (b"size", 124, 12), (b"mtime", 136, 12)):
        if key != b"mode" and key in effect:
            number[key] = effect[key]
        else:
            number[key] = parse_number(h[at:at + width])
            if key == b"size" and number[key] < 0:
                raise TarError("BadNumber")
    device = (None, None)
    if flag in (b"3", b"4"):
        device = (parse_number(h[329:337]), parse_number(h[337:345])) if ustar or gnu else (0, 0)
    name = text(h[:100])
    if ustar and text(h[345:500]):
        name = text(h[345:500]) + b"/" + name
    name = effect.get(b"path", pending.get("L", name))
    kind = {b"1": "HardLink", b"2": "Symlink", b"3": "CharDevice", b"4": "BlockDevice", b"5": "Directory", b"6": "Fifo"}.get(flag, "File")
    if flag in (b"0", b"\0") and name.endswith(b"/"):
        kind = "Directory"
    link = effect.get(b"linkpath", pending.get("K", text(h[157:257]))) if kind in ("HardLink", "Symlink") else None
    size = number[b"size"]
    if kind != "File":
        if size and (b"size" in effect or flag in (b"0", b"\0", b"1")):
            raise TarError("BadSize")
        size = 0
    content = take(size)
    uname, gname = (text(h[265:297]), text(h[297:329])) if ustar or gnu else (b"", b"")
    return {"name": name, "kind": kind, "link_target": link, "size": size, "mode": number[b"mode"] % 4096,
            "uid": number[b"uid"], "gid": number[b"gid"], "uname": effect.get(b"uname", uname), "gname": effect.get(b"gname", gname),
            "mtime": str(number[b"mtime"]), "dev_major": device[0], "dev_minor": device[1],
            "content": content if kind == "File" else None}


FLAG = {"File": b"0", "HardLink": b"1", "Symlink": b"2", "CharDevice": b"3", "BlockDevice": b"4", "Directory": b"5", "Fifo": b"6"}


def write(entries):
    out = []
    for e in entries:
        kind, name, link, content = e["kind"], e["name"], e["link_target"], e["content"]
        texts = [name, link or b"", e["uname"], e["gname"]]
        devices = [e["dev_major"], e["dev_minor"]]
        is_link, is_device = kind in ("HardLink", "Symlink"), kind in ("CharDevice", "BlockDevice")
        mtime = canonical(e["mtime"])
        if (not name or any(b"\0" in t for t in texts) or kind != "Directory" and name.endswith(b"/")
                or is_link != (link is not None) or link == b"" or (kind == "File") != (content is not None)
                or any(is_device != (d is not None) for d in devices) or is_device and not all(0 <= d < 2**56 for d in devices)
                or not 0 <= e["mode"] < 4096 or not all(LOW <= e[k] <= HIGH for k in ("uid", "gid")) or mtime is None):
            raise TarError("InvalidEntry")
        content = content or b""
        extra = {}

        def octal(key, value, width):
            if value < 8 ** (width - 1) and value >= 0:
                return b"%0*o\0" % (width - 1, value)
            extra[key] = b"%d" % value
            return b"0" * (width - 1) + b"\0"

        def fit(key, value, width):
            if len(value) > width:
                extra[key] = value
            return value[:width].ljust(100 if key in (b"path", b"linkpath") else 32, b"\0")

        prefix, short = b"", name
        if len(name) > 100:
            cuts = [i for i in range(1, min(len(name), 156)) if name[i:i + 1] == b"/" and 1 <= len(name) - i - 1 <= 100]
            if cuts:
                prefix, short = name[:cuts[0]], name[cuts[0] + 1:]
        # The order of the calls is the order of the records.
        head = fit(b"path", short, 100)
        if b"path" in extra:
            head = name[:100].rstrip(b"/").ljust(100, b"\0")
        head += octal(b"mode", e["mode"], 8) + octal(b"uid", e["uid"], 8) + octal(b"gid", e["gid"], 8) + octal(b"size", len(content), 12)
        if re.fullmatch("[0-9]+", mtime):
            head += octal(b"mtime", int(mtime), 12)
        else:
            extra[b"mtime"] = mtime.encode()
            head += b"0" * 11 + b"\0"
        tail = FLAG[kind] + fit(b"linkpath", link or b"", 100) + b"ustar\x0000" + fit(b"uname", e["uname"], 31) + fit(b"gname", e["gname"], 31)
        for d in devices:
            d = d or 0
            tail += b"%07o\0" % d if d < 8**7 else b"\x80" + d.to_bytes(7, "big")
        tail = (tail + prefix).ljust(356, b"\0")

        def seal(head, tail):
            return head + b"%06o\0 " % checksum(head + b" " * 8 + tail)["unsigned"] + tail

        if extra:
            data = b"".join(pax_record(k, v) for k, v in extra.items())
            own = b"PaxHeaders/x".ljust(100, b"\0") + b"0000644\0" + b"0000000\0" * 2 + b"%011o\0" % len(data) + b"0" * 11 + b"\0"
            out.append(seal(own, (b"x" + bytes(100) + b"ustar\x0000").ljust(356, b"\0")) + data + bytes(-len(data) % 512))
        out.append(seal(head, tail) + content + bytes(-len(content) % 512))
    return b"".join(out) + bytes(1024)


def round_trip(entries):
    return read(write(entries))
