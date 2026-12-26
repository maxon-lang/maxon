"""stress_read.py <count>: Python's zlib and Go read every stream of rand/ back."""
import subprocess
import sys
import zlib

S = "/tmp/fuzz-scratch/smallest/"
n = int(sys.argv[1])
totals = {}
for i in range(n):
    raw = open(S + "rand/%d" % i, "rb").read()
    for effort, level in (("quick", 1), ("normal", 6), ("smallest", 9)):
        packed = open(S + "rand/%d.%s" % (i, effort), "rb").read()
        d = zlib.decompressobj(-15)
        out = d.decompress(packed) + d.flush()
        assert d.eof and not d.unused_data and out == raw, (i, effort)
        c = zlib.compressobj(level, zlib.DEFLATED, -15)
        row = totals.setdefault(effort, [0, 0, 0])
        row[0] += len(raw)
        row[1] += len(packed)
        row[2] += len(c.compress(raw) + c.flush())
for effort in totals:
    names = [S + "rand/%d.%s" % (i, effort) for i in range(n)]
    out = subprocess.run(["/tmp/fuzz-scratch/matcher/go/flatebench", "inflate"] + names, capture_output=True, check=True).stdout
    assert out == b"".join(open(S + "rand/%d" % i, "rb").read() for i in range(n)), effort
print("zlib and Go read", n, "contents at each effort; raw, ours, zlib's at 1, 6, 9:", totals)
