"""deep.py <build> <first seed> <count>: contents whose rarest codes are as long as the format has them, each at every
effort, written whole and in pieces, read back by the library and by zlib.

Shapes: "dist" (review2/deep_distance.py's), distances in the Fibonacci series, the rarest of them far with 12 and 13
extra bits; "lits", rare literals of 15 bits right before rare far matches; "lens", lengths in the series too, the
rarest with 5 extra bits; "all", all three at once."""
import random, sys
from tools import *

FIB = [1, 1]
while len(FIB) < 22:
    FIB.append(FIB[-1] + FIB[-2])
PERIODS = [2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129]


def dist(seed, extra=False):
    r = random.Random(seed)
    out = bytearray(r.randbytes(120))
    near, far = 0, 60
    jobs = []
    for p, n in zip(PERIODS, reversed(FIB[2:16])):
        jobs += [p] * n
    if extra:
        jobs += [r.choice((2, 3, 4, 5))]
    r.shuffle(jobs)
    todo = [(near, 16500 + r.randrange(7500)), (far, 24700 + r.randrange(5000))]
    seen = set()
    for p in jobs:
        while todo and len(out) - todo[0][0] >= todo[0][1]:
            s, _ = todo.pop(0)
            out += r.randbytes(r.randrange(3))
            out += out[s:s + r.randrange(35, 59)]
        while True:
            b = r.randbytes(p)
            g = [(b * 4)[k:k + 4] for k in range(p)]
            if len(set(b)) > 1 and not any(x in seen for x in g):
                break
        seen.update(g)
        n = 8 + r.randrange(3)
        out += b
        for _ in range(n):
            out.append(out[-p])
    return bytes(out)


def series(seed, literals, lengths):
    """One block or a few: literals in the series (the rare ones are bytes 200 on), matches whose lengths and distances
    are in it; rare literals are put before and between far matches of rare lengths."""
    r = random.Random(seed)
    # A stock whose pieces the far matches repeat, of the rare literals and of others.
    stock = bytearray(r.randbytes(400))
    out = bytearray(stock)
    symbols = list(range(1, 200))
    r.shuffle(symbols)
    common = symbols[:12]
    weights = [FIB[21 - i] for i in range(12)]
    rare = list(range(200, 256))
    r.shuffle(rare)
    lens = [8, 9, 10, 11, 13, 15, 17, 20, 25, 30, 40, 50, 60, 80, 110, 130, 180, 220, 250] if lengths else [8, 9, 10]
    ln_w = [FIB[20 - i] for i in range(len(lens))]
    # The distances that matches near by have, the commonest first.
    jobs = []
    for p, n in zip(PERIODS[2:], reversed(FIB[2:14])):
        jobs += [p] * n
    r.shuffle(jobs)
    count = r.choice((400, 600, 900))
    jobs = jobs[:count]
    marks = sorted(r.sample(range(count // 2, count), r.randrange(4, 14)))
    k = 0
    for j, p in enumerate(jobs):
        if literals:
            out += bytes(r.choices(common, weights, k=r.randrange(1, 60)))
        else:
            out += r.randbytes(p)
        if len(out) < 40000 and j > count // 2 - 20:
            out += bytes(r.choices(common, weights, k=1500))
        n = r.choices(lens, ln_w)[0]
        at = len(out) - p
        for i in range(n):
            out.append(out[at + i])
        while k < len(marks) and marks[k] <= j:
            k += 1
            # Up to three rare literals, then a match far back of a rare length, one after another.
            for _ in range(r.randrange(1, 4)):
                if literals:
                    out += bytes(r.choices(rare, k=r.randrange(0, 4)))
                back = r.choice((8193, 12289, 16385, 24577)) + r.randrange(4000)
                if back < len(out) - 300:
                    n = r.choice((131, 163, 195, 227, 256, 67, 99)) + r.randrange(2) if lengths else r.randrange(20, 40)
                    at = len(out) - back
                    for i in range(n):
                        out.append(out[at + i])
    out += r.randbytes(r.randrange(3))
    return bytes(out)


def whole(seed):
    """dist's distances among literals of 64 values, so that a literal used once has a code of 14 or 15 bits; one to
    three such stand right before each of the two far matches, whose lengths are rare and have 4 or 5 extra bits."""
    r = random.Random(seed)
    common = r.sample(range(200), 64)
    rare = r.sample(range(200, 256), 40)

    def noise(n):
        return bytes(r.choices(common, k=n))

    out = bytearray(noise(300))
    jobs = []
    for p, n in zip(PERIODS, reversed(FIB[2:16])):
        jobs += [p] * n
    if seed % 2:
        jobs += [r.choice((2, 3, 4, 5))]
    r.shuffle(jobs)
    pad = r.choice((0, 0, 4, 12))
    todo = [16500 + r.randrange(7500), 24700 + r.randrange(5000)]
    seen = set()
    for p in jobs:
        while todo and len(out) >= todo[0]:
            todo.pop(0)
            for _ in range(r.randrange(1, 4)):
                out.append(rare.pop())
            s = r.randrange(20)
            out += out[s:s + r.choice((67, 83, 99, 115, 131, 163, 195, 227)) + r.randrange(16)]
            if r.randrange(2):
                out.append(rare.pop())
        for _ in range(20):
            b = noise(p)
            g = [(b * 4)[k:k + 4] for k in range(p)]
            if len(set(b)) > 1 and not any(x in seen for x in g):
                break
        seen.update(g)
        out += b
        for _ in range(8 + r.randrange(3)):
            out.append(out[-p])
        out += noise(r.randrange(pad + 1))
    return bytes(out)


SHAPES = {
    "whole": whole,
    "dist": dist,
    "more": lambda s: dist(s, True),
    "lits": lambda s: series(s, True, False),
    "lens": lambda s: series(s, False, True),
    "all": lambda s: series(s, True, True),
}

if __name__ == "__main__":
    exe, first, count = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
    total = 0
    for shape in sys.argv[4:] or SHAPES:
        for part in range(first, first + count, 500):
            seeds = range(part, min(part + 500, first + count))
            cs = [SHAPES[shape](s) for s in seeds]
            name = "deep-%s-%d" % (shape, part)
            write(cs, name)
            total += check(exe, name, cs, pack(exe, name, split=1), [shape + str(s) for s in seeds])
    print("bad in all:", total)
