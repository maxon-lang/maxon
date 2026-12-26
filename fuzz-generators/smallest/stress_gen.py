"""stress_gen.py <count> <seed>: contents of mixed structure in rand/, seeded, at sizes about the format's and the matcher's edges."""
import os
import random
import shutil
import sys

S = "/tmp/fuzz-scratch/"
R = S + "smallest/rand/"
shutil.rmtree(R, ignore_errors=True)
os.makedirs(R)
r = random.Random(int(sys.argv[2]))
text = open(S + "deflate/data/text.bin", "rb").read()
exe = open(S + "deflate/data/exe.bin", "rb").read()
edges = [0, 1, 2, 3, 4, 5, 8, 10, 11, 12, 13, 15, 16, 258, 259, 262, 1024, 32767, 32768, 32769, 65534, 65535, 65536, 65537, 65546, 98302, 98303, 98304, 98305, 131069, 131070, 131071, 131072, 163838, 196605, 196606, 262144]


def content(size):
    out = bytearray()
    kinds = r.sample(["run", "near", "far", "text", "random", "few", "exe", "period"], r.randrange(1, 9))
    most = r.choice([20, 300, 5000, 70000])
    while len(out) < size:
        kind = r.choice(kinds)
        n = r.randrange(1, most)
        if kind == "run":
            out += bytes([r.choice([0, 0, 32, r.randrange(256)])]) * n
        elif kind in ("near", "far") and out:
            back = min(len(out), r.randrange(1, 300) if kind == "near" else r.choice([r.randrange(1, 40000), r.randrange(32700, 32800), 32768, 32769]))
            at = len(out) - back
            for i in range(min(n, 3000)):
                out.append(out[at + i])
        elif kind == "text":
            at = r.randrange(len(text) - n)
            out += text[at:at + n]
        elif kind == "exe":
            at = r.randrange(len(exe) - n)
            out += exe[at:at + n]
        elif kind == "few":
            letters = r.choice([b"01", b"ACGT", b"0123456789", bytes(range(31)), bytes(range(40))])
            out += bytes(r.choice(letters) for _ in range(min(n, 3000)))
        elif kind == "period":
            piece = r.randbytes(r.randrange(1, 40))
            out += (piece * (n // len(piece) + 1))[:n]
        else:
            out += r.randbytes(n)
    return bytes(out[:size])


for i in range(int(sys.argv[1])):
    size = max(0, r.choice(edges) + r.choice([0, 0, 0, -1, 1, r.randrange(-20, 20)])) if i % 3 else r.randrange(300000)
    open(R + "%d" % i, "wb").write(content(size))
