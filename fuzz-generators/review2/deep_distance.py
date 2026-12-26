"""Distance frequencies in the Fibonacci series, so that a 15-bit code meets 13 extra bits after 36 held ones."""
import random, sys
from drv import run

FIB = [1, 1]
while len(FIB) < 16: FIB.append(FIB[-1] + FIB[-2])

def make(seed, prefix, extra=[]):
    r = random.Random(seed)
    out = bytearray(r.randbytes(prefix) + r.randbytes(120))
    near, far = prefix, prefix + 60
    periods = [2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129]
    jobs = []
    for p, n in zip(periods, reversed(FIB[2:])):
        jobs += [p] * n
    jobs += extra
    r.shuffle(jobs)
    todo = [(near, 16500 + r.randrange(7500)), (far, 24700 + r.randrange(5000))]
    seen = set()
    for p in jobs:
        while todo and len(out) - todo[0][0] >= todo[0][1]:
            s, _ = todo.pop(0)
            out += r.randbytes(r.randrange(3))
            out += out[s:s + r.randrange(35, 59)]
        if True:
            while True:
                b = r.randbytes(p)
                g = [(b * 4)[k:k + 4] for k in range(p)]
                if len(set(b)) > 1 and not any(x in seen for x in g): break
            seen.update(g)
            n = 8 + r.randrange(3)
            out += b
            for _ in range(n): out.append(out[-p])
    return bytes(out)

if __name__ == "__main__":
    cs, names = [], []
    for seed in range(int(sys.argv[1]), int(sys.argv[2])):
        for prefix in (0,):
            cs.append(make(seed, prefix)); names.append("seed%d/prefix%d" % (seed, prefix))
    run(cs, "deep" + sys.argv[1], names, split=True, quiet=False)
