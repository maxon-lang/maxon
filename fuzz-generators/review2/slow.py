"""Contents that make a chain search long, timed at every effort and by Go's levels 1, 6 and 9."""
import random, struct, subprocess, sys
from drv import run, D
r = random.Random(9)
N = 2 << 20
M = 0x9E3779B97F4A7C15
def slot(w): return ((w * M) & (2**64 - 1)) >> 49
C = {}
words = [w for w in (r.getrandbits(32) for _ in range(3000000)) if slot(w) == 5][:90]
more = []
w = 0
by = {}
C["collide4"] = b"".join(struct.pack("<I", r.choice(words)) for _ in range(N // 4))
C["collide4+1"] = b"".join(struct.pack("<I", r.choice(words)) + r.randbytes(1) for _ in range(N // 5))
base = r.randbytes(300)
def mutated(p, k):
    b = r.randbytes(p); out = bytearray()
    while len(out) < N:
        c = bytearray(b)
        for _ in range(k): c[r.randrange(p)] = r.randrange(256)
        out += c
    return bytes(out)
for p, k in ((97, 1), (128, 1), (262, 1), (300, 2), (40, 1), (1000, 4)): C["mut%d/%d" % (p, k)] = mutated(p, k)
C["runs"] = b"".join(b"a" * r.randrange(1, 300) + bytes([r.randrange(98, 122)]) for _ in range(N // 150))
C["runs258"] = b"".join(b"a" * (257 - (i % 200)) + b"b" for i in range(N // 158))
C["runsup"] = b"".join(b"a" * (4 + (i % 250)) + b"b" for i in range(N // 128))
C["ab"] = bytes(r.choice(b"ab") for _ in range(N))
C["sparse"] = bytes(1 if r.randrange(200) == 0 else 0 for _ in range(N))
C["sparse20"] = bytes(1 if r.randrange(20) == 0 else 0 for _ in range(N))
a, b = b"a", b"ab"
while len(b) < N: a, b = b, b + a
C["fibword"] = b[:N]
C["thue"] = bytes(97 + (bin(i).count("1") & 1) for i in range(N))
C["grow"] = b"".join((b"x" + base[:i % 256 + 4])[::-1][:300] for i in range(N // 130))
# every suffix of a base after another: the match grows by one at each byte
C["lazy"] = b"".join(base[i % 250: i % 250 + 5 + (i * 7) % 60] for i in range(N // 35))
names = list(C)
run([C[n] for n in names], "slow", names, split=False)
print(subprocess.run([D + "slowgo", D + "slow.in"], capture_output=True, text=True).stdout)
for i, n in enumerate(names): print(i, n, len(C[n]))
