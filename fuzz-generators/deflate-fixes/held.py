"""held.py <build> <name of a deep set> <limit>: over the streams of a set, the longest codes met and the most bits the
writer held at its three places, for a limit before a distance."""
import importlib.util, sys
from tools import *

spec = importlib.util.spec_from_file_location("an", S + "review2/analyze.py")
an = importlib.util.module_from_spec(spec)
spec.loader.exec_module(an)


def walk(b, limit):
    """As review2's blocks, with the most bits held after the literals, after a length and after a distance."""
    text = b
    r = an.R(text)
    most = dict(lits=0, length=0, dist=0, lcode=0, dcode=0, lencode=0)
    while True:
        last, kind = r.bits(1), r.bits(2)
        if kind == 0:
            r.p = (r.p + 7) & ~7
            n = r.bits(16)
            r.bits(16)
            r.p += 8 * n
        else:
            if kind == 1:
                ll, dl = [8] * 144 + [9] * 112 + [7] * 24 + [8] * 8, [5] * 32
            else:
                a, d, c = r.bits(5) + 257, r.bits(5) + 1, r.bits(4) + 4
                cl = [0] * 19
                for i in range(c):
                    cl[an.OR[i]] = r.bits(3)
                t, L = an.table(cl), []
                while len(L) < a + d:
                    s = r.sym(t)
                    if s < 16:
                        L.append(s)
                    elif s == 16:
                        L += [L[-1]] * (3 + r.bits(2))
                    elif s == 17:
                        L += [0] * (3 + r.bits(3))
                    else:
                        L += [0] * (11 + r.bits(7))
                ll, dl = L[:a], L[a:]
            lt, dt = an.table(ll), an.table(dl)
            held, run = r.p & 7, []
            while True:
                s = r.sym(lt)
                if s < 256:
                    run.append(ll[s])
                    most["lcode"] = max(most["lcode"], ll[s])
                    continue
                h, i = held & 7, 0
                while len(run) - i >= 3:
                    h += sum(run[i:i + 3])
                    most["lits"] = max(most["lits"], h)
                    h &= 7
                    i += 3
                h += sum(run[i:])
                run = []
                if s == 256:
                    break
                h += ll[s] + an.LE[s - 257]
                most["lencode"] = max(most["lencode"], ll[s] + an.LE[s - 257])
                r.bits(an.LE[s - 257])
                most["length"] = max(most["length"], h)
                if h > limit:
                    h &= 7
                c = r.sym(dt)
                r.bits(an.DE[c])
                h += dl[c] + an.DE[c]
                most["dcode"] = max(most["dcode"], dl[c] + an.DE[c])
                most["dist"] = max(most["dist"], h)
                held = h
        if last:
            return most


if __name__ == "__main__":
    exe, name, limit = sys.argv[1], sys.argv[2], int(sys.argv[3])
    total = {}
    for s in streams(exe, name)[:int(sys.argv[4]) if len(sys.argv) > 4 else None]:
        try:
            for k, v in walk(s, limit).items():
                total[k] = max(total.get(k, 0), v)
        except Exception as x:
            total["unreadable"] = total.get("unreadable", 0) + 1
    print(name, total)
