"""Contents chosen against the block ends, the window's slide, the shortest and longest matches and the farthest distances."""
import random, sys
from drv import run
r = random.Random(763)
C, N = [], []
def add(name, c): N.append(name); C.append(bytes(c))
part = sys.argv[1]
if part == "small":
    noise = r.randbytes(700)
    for n in range(0, 420):
        add("noise%d" % n, noise[:n]); add("zeros%d" % n, bytes(n)); add("ab%d" % n, (b"ab" * n)[:n])
        add("abc%d" % n, bytes(97 + (i * i) % 7 for i in range(n)))
if part == "ends":
    noise = r.randbytes(400000)
    text = b" ".join(bytes(r.choice(b"etaoinshrdlu") for _ in range(r.randrange(2, 9))) for _ in range(90000))
    for base in (16384, 32768, 49152, 65535, 65536, 98303, 98304, 131070, 131071, 163840, 196605, 262144):
        for d in range(-6, 7):
            n = base + d
            add("noise%d" % n, noise[:n]); add("zeros%d" % n, bytes(n)); add("text%d" % n, text[:n])
if part == "across":
    for base in (65535, 131070, 98304, 16384, 32768):
        for dist in (1, 2, 3, 258, 32767, 32768, 32769):
            for ln in (3, 4, 5, 8, 257, 258, 259, 260, 516, 517, 70000):
                for before in (0, 1, 2, 3, 4, 5, 8, 10, 11, 12, ln):
                    if before > ln or (before == ln and ln == 70000): continue
                    pre = base - before
                    if pre < dist: continue
                    if r.random() > .28: continue
                    out = bytearray(r.randbytes(pre) if r.random() < .5 else bytes(r.choice(b"0123456789") for _ in range(pre)))
                    for _ in range(ln): out.append(out[-dist])
                    out += r.randbytes(r.choice((0, 1, 5, 40)))
                    add("base%d dist%d len%d before%d" % (base, dist, ln, before), out)
if part == "align":
    # a stored block after a coded one at every alignment, and coded ones after stored ones
    for k in range(120):
        out = bytearray()
        for _ in range(4):
            out += bytes(r.choice(b"abcd") for _ in range(65535 if r.random() < .5 else r.randrange(16000, 70000)))
            out += r.randbytes(65535 if r.random() < .5 else r.randrange(100, 80000))
        add("align%d" % k, out)
if part == "alphabet":
    add("one symbol", b"a"); add("one twice", b"aa")
    allb = bytes(range(256))
    for reps in (1, 2, 3, 40, 260):
        for step in (1, 7, 255): add("all%d/%d" % (reps, step), bytes((i * step) & 255 for i in range(256 * reps)))
    # literal frequencies in the Fibonacci series: too deep for 15 bits, no matches worth it
    for top in range(14, 25):
        f = [1, 1]
        while len(f) < top: f.append(f[-1] + f[-2])
        s = [i for i, n in enumerate(f) for _ in range(n)]
        r.shuffle(s); add("fib%d" % top, s)
        s2 = [(i * 11) & 255 for i in s]; r.shuffle(s2); add("fibs%d" % top, s2 * 2)
    # every length and every distance code
    for k in range(8):
        out = bytearray(r.randbytes(33000));
        DB=[1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073,4097,6145,8193,12289,16385,24577]
        jobs = [(l, r.choice(DB)) for l in range(4, 259)] + [(r.randrange(5, 258), d) for d in DB] * 3 + [(r.randrange(5, 258), 32768)] * 3
        r.shuffle(jobs); out = bytearray(r.randbytes(200) * 170) if k % 2 else out
        for l, d in jobs:
            out += r.randbytes(2)
            for _ in range(l): out.append(out[-d])
        out += bytes(range(256)); add("allcodes%d" % k, out)
    # exactly 31, 32 and 33 literal values, switching at block ends
    for v in (30, 31, 32, 33):
        out = bytearray()
        for w in (v, 200, v, 2, v + 1): out += bytes(r.randrange(w) for _ in range(66000))
        add("values%d" % v, out)
run(C, "edge-" + part, N)
