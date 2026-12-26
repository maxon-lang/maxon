"""Shared by the drivers: files of contents, a run of a build of pack, and zlib's check of its streams."""
import struct, subprocess, zlib

S = "/tmp/fuzz-scratch/"
D = S + "deflate-fixes/"
E = ["quick", "normal", "smallest"]


def write(contents, name):
    with open(D + "in/" + name, "wb") as f:
        for c in contents:
            f.write(struct.pack("<I", len(c)))
            f.write(c)


def raw_inflate(b):
    d = zlib.decompressobj(-15)
    out = d.decompress(b) + d.flush()
    if not d.eof or d.unused_data:
        raise ValueError("eof=%s unused=%d" % (d.eof, len(d.unused_data)))
    return out


def pack(exe, name, efforts=7, rounds=1, split=0):
    """Rows of (index, effort, bytes, compressed, microseconds), and what else it printed."""
    p = subprocess.run([D + "bin-" + exe, D + "in/" + name, D + "out/" + name + "." + exe, str(efforts), str(rounds), str(split)], capture_output=True, text=True)
    rows, other = [], []
    for line in p.stdout.splitlines():
        w = line.split()
        if w and w[0].isdigit():
            rows.append((int(w[0]), w[1], int(w[2]), int(w[3]), int(w[4])))
        else:
            other.append(line)
    if p.returncode or p.stderr or other:
        print(exe, name, "EXIT", p.returncode, p.stderr[-800:], other[:20])
    return rows


def streams(exe, name):
    b = open(D + "out/" + name + "." + exe, "rb").read()
    at = 0
    out = []
    while at < len(b):
        n, = struct.unpack_from("<I", b, at)
        out.append(b[at + 4:at + 4 + n])
        at += 4 + n
    return out


def check(exe, name, contents, rows, names=None, quiet=False):
    bad = 0
    per = {e: [0, 0] for e in E}
    for row, s in zip(rows, streams(exe, name)):
        c = contents[row[0]]
        per[row[1]][0] += 1
        try:
            ok, why = raw_inflate(s) == c, "other content"
        except Exception as x:
            ok, why = False, str(x)
        if not ok:
            bad += 1
            per[row[1]][1] += 1
            if bad < 8 and not quiet:
                print("BAD", names[row[0]] if names else row[0], row[1], len(c), why)
        limit = len(c) + 5 * (len(c) // 16384 + 1)
        if len(s) > limit:
            print("GROWS", names[row[0]] if names else row[0], row[1], len(c), "->", len(s))
    print(exe, name, "streams (checked, bad):", {e: tuple(v) for e, v in per.items()})
    return bad
