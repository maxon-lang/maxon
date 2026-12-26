"""run(contents, tag, names) -> streams per effort, checked by zlib."""
import struct, subprocess, zlib, sys
D = "/home/user/maxon/temp/763-review/"
E = ["quick", "normal", "smallest"]

def raw_inflate(b):
    d = zlib.decompressobj(-15)
    out = d.decompress(b) + d.flush()
    if not d.eof or d.unused_data:
        raise ValueError("eof=%s unused=%d" % (d.eof, len(d.unused_data)))
    return out

def run(contents, tag, names=None, split=True, exe="drv/drv", quiet=False):
    names = names or [str(i) for i in range(len(contents))]
    inp, out = D + tag + ".in", D + tag + ".out"
    with open(inp, "wb") as f:
        for c in contents:
            f.write(struct.pack("<I", len(c))); f.write(c)
    p = subprocess.run([D + exe, inp, out] + (["s"] if split else []), capture_output=True, text=True)
    if p.returncode or p.stderr:
        print(tag, "EXIT", p.returncode, p.stderr[-1500:])
    if p.stdout and not quiet:
        print(p.stdout[-3000:])
    if p.returncode:
        return None
    b = open(out, "rb").read(); at = 0; res = []; bad = 0
    for i, c in enumerate(contents):
        row = []
        for e in E:
            n, = struct.unpack_from("<I", b, at); s = b[at+4:at+4+n]; at += 4+n
            row.append(s)
            try:
                ok = raw_inflate(s) == c; why = "other content"
            except Exception as x:
                ok, why = False, str(x)
            if not ok:
                bad += 1
                if bad < 12: print("BAD", names[i], e, "len", len(c), why)
            limit = len(c) + 5 * (len(c) // 16384 + 1)
            if len(s) > limit:
                print("GROWS", names[i], e, len(c), "->", len(s), "limit", limit)
        res.append(row)
    print(tag, "contents", len(contents), "bad", bad)
    return res
