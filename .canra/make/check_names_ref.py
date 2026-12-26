"""check_names written from the spec text alone, to check the hand-written vectors.

Usage: check_names_ref.py   (checks names.vectors for both formats)
"""
import re
import sys

ORDER = ["Empty", "Absolute", "Parent", "Backslash", "Drive", "Nul", "DeviceName",
         "WindowsName", "LinkLeaves", "ThroughLink", "Duplicate"]

DEVICE = re.compile(rb"(CON|PRN|AUX|NUL|CONIN\$|CONOUT\$|(COM|LPT)([1-9]|\xc2\xb9|\xc2\xb2|\xc2\xb3))", re.I)
DRIVE = re.compile(rb"[A-Za-z]:")


def parts(path):
    return [p for p in path.split(b"/") if p not in (b"", b".")]


def check_names(fmt, entries):
    """entries: (kind, name, link_target or None)."""
    links, earlier, out = [], [], []
    for kind, name, target in entries:
        is_link = kind == "Symlink" or (fmt == "tar" and kind == "HardLink")
        target = (target or b"") if is_link else None
        both = name + (target or b"")
        comps = parts(name)
        low = [c.lower() for c in comps]  # bytes.lower folds ASCII only
        found = set()
        if not name or (is_link and not target) or (not comps and kind != "Directory"):
            found.add("Empty")
        if name[:1] == b"/":
            found.add("Absolute")
        if b".." in comps:
            found.add("Parent")
        if b"\\" in both:
            found.add("Backslash")
        if DRIVE.match(name):
            found.add("Drive")
        if b"\0" in both:
            found.add("Nul")
        for c in comps + (parts(target) if kind == "HardLink" else []):
            stem = re.split(rb"[.:]", c, maxsplit=1)[0].rstrip(b" ")
            if DEVICE.fullmatch(stem):
                found.add("DeviceName")
            if c != b".." and (any(1 <= b <= 0x1F or b in b'<>:"|?*' for b in c) or c[-1:] in (b".", b" ")):
                found.add("WindowsName")
        if is_link:
            tparts = parts(target)
            rooted = target[:1] == b"/" or DRIVE.match(target)
            if kind == "Symlink":
                ups = 0
                while ups < len(tparts) and tparts[ups] == b"..":
                    ups += 1
                seen_down, up_after_down = False, False
                for c in tparts:
                    if c != b"..":
                        seen_down = True
                    elif seen_down:
                        up_after_down = True
                if rooted or up_after_down or ups > max(len(comps) - 1, 0):
                    found.add("LinkLeaves")
            elif rooted or b".." in tparts:
                found.add("LinkLeaves")
        for link in links:
            n = len(link)
            if low[:n] == link and len(low) > n:
                found.add("ThroughLink")
            if low == link and kind != "Symlink":
                found.add("ThroughLink")
            if fmt == "tar" and kind == "HardLink" and [c.lower() for c in parts(target)][:n] == link:
                found.add("ThroughLink")
        if fmt == "zip" and any(c == comps and not (k == kind == "Directory") for k, c in earlier):
            found.add("Duplicate")
        earlier.append((kind, comps))
        if kind == "Symlink":
            links.append(low)
        out.append([f for f in ORDER if f in found])
    return out


def main():
    sys.dont_write_bytecode = True
    import names
    bad = 0
    for fmt in ("tar", "zip"):
        vectors = names.vectors(fmt)
        for v in vectors:
            entries = [(e["kind"], bytes.fromhex(e["name_hex"]),
                        bytes.fromhex(e["link_target_hex"]) if "link_target_hex" in e else None)
                       for e in v["input"]["args"]["entries"]]
            got = check_names(fmt, entries)
            if got != v["expected"]["result"]:
                bad += 1
                print(fmt, v["id"], entries, "got", got, "want", v["expected"]["result"])
        print(fmt, len(vectors), "vectors")
    print(bad, "mismatches")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
