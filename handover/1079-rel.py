"""Random programs heavy in comparisons, compared between 69e174032e (new) and its parent (old).

Diagnostics of each program are compared; then the lines in error are taken out until it compiles, comparing each time,
and for the first IR programs of a run the IR of both builds is compared too.
"""
import random, subprocess, sys, os, re
from concurrent.futures import ThreadPoolExecutor
from collections import Counter

S = "SCRATCH"
BIN = {"new": S + "/w1079r/maxon-bin/.maxon/maxon", "old": S + "/w1079s/maxon-bin/.maxon/maxon"}
OUT = S + "/w1079r/temp/1079/rel"
Q = "'"

HEAD = """typealias Small = int(0 to 100)
typealias Pos = int(1 to u64.max)
typealias Nums = Array with Count
typealias Thunk = function() returns Count

type Box
	export var a as Count
	export var b as Count
	export var items as Nums

	static function create(a Count) returns Self
		return Self{a: a, b: a, items: Nums.create(0)}
	end 'create'
end 'Box'

typealias Boxes = Array with Box

function grow(mutates xs Nums)
	xs.push(1)
end 'grow'

function zero(mutates o Box) returns Count
	o.a = 0
	o.items.clear()
	return 0
end 'zero'

function step(mutates n Count) returns Count
	n = 7
	return 0
end 'step'

function hand(f Thunk) returns Count
	return f()
end 'hand'

"""

COLLS = ["xs", "ys", "o.items", "p.items"]


class Gen:
    def __init__(self, r):
        self.r = r
        self.n = 0
        self.nv = r.choice([3, 4, 6, 8, 12, 20, 30, 40])
        self.locals = ["v%d" % i for i in range(self.nv)]
        self.fields = ["o.a", "o.b", "p.a", "p.b"]

    def label(self):
        self.n += 1
        return "%sl%d%s" % (Q, self.n, Q)

    def v(self):
        r = self.r
        k = r.randrange(10)
        if k < 7:
            # neighbours are picked often, so that chains form
            if r.randrange(2):
                return r.choice(self.locals[:min(4, self.nv)])
            return r.choice(self.locals)
        return r.choice(self.fields)

    def count(self):
        return "%s.count()" % self.r.choice(COLLS)

    def side(self):
        r = self.r
        k = r.randrange(12)
        if k == 0:
            return self.count()
        if k == 1:
            return str(r.choice([0, 1, 3, 10, 100, 1000]))
        if k == 2:
            return "%s + %d" % (self.v(), r.choice([1, 2, 5]))
        return self.v()

    def atom(self):
        r = self.r
        return "%s %s %s" % (self.v() if r.randrange(8) else self.count(), r.choice(["<", "<", "<=", "<=", ">", ">=", "==", "!="]), self.side())

    def cond(self):
        r = self.r
        k = r.randrange(8)
        if k < 4:
            return self.atom()
        if k < 7:
            return " and ".join(self.atom() for _ in range(r.randrange(2, 5)))
        return " or ".join(self.atom() for _ in range(2))

    def chain(self):
        r = self.r
        vs = r.sample(self.locals, min(r.randrange(3, 7), self.nv))
        op = r.choice(["<", "<="])
        parts = ["%s %s %s" % (a, r.choice(["<", "<="]), b) for a, b in zip(vs, vs[1:])]
        parts.append("%s %s %s" % (vs[-1], op, r.choice([self.count(), "1000", "100"])))
        return " and ".join(parts)

    def probe(self, ind):
        r = self.r
        k = r.randrange(9)
        a, b = self.v(), self.v()
        if k < 2:
            e = "%s - %s" % (a, b)
        elif k == 2:
            e = "(%s - %s) as %s" % (a, b, r.choice(["Small", "Pos"]))
        elif k == 3:
            e = "100 / (%s - %s)" % (a, b)
        elif k == 4:
            e = "%s.get(%s)" % (r.choice(COLLS), a if r.randrange(3) else "%s - %d" % (a, r.choice([1, 2])))
        elif k == 5:
            e = "%s.get(%s - %s)" % (r.choice(COLLS), a, b)
        elif k == 6:
            e = "%s %s %d" % (a, r.choice(["-", "+"]), r.choice([1, 2, 5]))
        elif k == 7:
            e = "%s as %s" % (a, r.choice(["Small", "Pos"]))
        else:
            e = "%s - %s" % (r.choice([self.count(), a]), r.choice([b, self.count()]))
        return "%sprint(\"{%s}\")\n" % (ind, e)

    def simple(self):
        r = self.r
        k = r.randrange(16)
        a, b = self.v(), self.v()
        c = r.choice([1, 1, 2, 3, 10])
        coll = r.choice(COLLS)
        if k == 0:
            return "if %s < 1000 then %s = %s + %d" % (b, a, b, c)
        if k == 1:
            return "if %s >= %d then %s = %s - %d" % (b, c, a, b, c)
        if k == 2:
            return "%s = %s" % (a, b)
        if k == 3:
            return "if %s < %s then %s = %s + 1" % (a, r.choice([b, self.count(), "100"]), a, a)
        if k == 4:
            return "if %s > %s then %s = %s - 1" % (a, r.choice([b, "0"]), a, a)
        if k == 5:
            return "%s = %s" % (a, r.choice(["raw", "raw2", "%d" % r.choice([0, 1, 7, 500]), "raw"]))
        if k == 6:
            return "if %s < 1000 and %s < 1000 then %s = %s + %s" % (a, b, a, a, b)
        if k == 7:
            return "%s = %s.count()" % (a, coll)
        if k == 8:
            return "if %s.count() > 0 then %s = %s.count() - 1" % (coll, a, coll)
        if k == 9:
            return r.choice(["%s.push(1)", "_ = try %s.pop() otherwise 0", "grow(%s)"]) % coll
        if k == 10 and r.randrange(3) == 0:
            return r.choice(["%s.clear()", "%s.resize(2)", "try %s.insert(0, value: 2) otherwise ignore", "_ = try %s.remove(0) otherwise 0"]) % coll
        if k == 11:
            m = self.v()
            return "if %s <= %s then %s = %s + (%s - %s) / 2" % (a, b, m, a, b, a)
        if k == 12 and r.randrange(3) == 0:
            return r.choice(["o = Box.create(raw)", "o = p.clone()", "xs = Nums.create(0)", "ys = xs.clone()", "print(\"{zero(o)}\")", "print(\"{step(%s)}\")" % r.choice(self.locals),
                             "print(\"{hand(function() gives zero(p))}\")", "print(\"{hand(function() gives step(%s))}\")" % r.choice(self.locals), "o.items = Nums.create(0)"])
        if k == 13:
            return "if %s < %s then %s = %s - %s" % (a, b, self.v(), b, a)
        return None

    def burst(self, ind):
        r = self.r
        out = ind + "print(\"\")\n"
        vs = r.sample(self.locals, min(self.nv, r.randrange(4, 36)))
        mode = r.randrange(4)
        src = r.choice(self.locals)
        for i, x in enumerate(vs):
            prev = vs[i - 1] if i else src
            if mode == 0:
                out += "%sif %s < 1000 then %s = %s + %d\n" % (ind, prev, x, prev, r.randrange(1, 4))
            elif mode == 1:
                out += "%sif %s < 1000 then %s = %s + %d\n" % (ind, src, x, src, i)
            elif mode == 2:
                out += "%s%s = %s\n" % (ind, x, r.choice(["raw", prev, src]))
            else:
                out += "%sif %s >= %s then return\n" % (ind, prev, x)
        return out

    def statement(self, ind, depth, loops):
        r = self.r
        k = r.randrange(20)
        if k in (0, 1, 2) and depth < 3:
            lab = self.label()
            out = "%sif %s %s\n%s" % (ind, self.cond() if r.randrange(4) else self.chain(), lab, self.block(ind + "\t", depth + 1, loops))
            if r.randrange(2) == 0:
                other = self.label()
                return out + "%send %s else %s\n%s%send %s\n" % (ind, lab, other, self.block(ind + "\t", depth + 1, loops), ind, other)
            return out + "%send %s\n" % (ind, lab)
        if k in (3, 4) and depth < 3:
            lab = self.label()
            body = self.block(ind + "\t", depth + 1, loops + [lab])
            shape = r.randrange(4)
            if shape == 0:
                head = "while %s" % self.cond()
            elif shape == 1:
                head = "while %s < %s" % (self.v(), r.choice([self.v(), self.count()]))
            elif shape == 2:
                it = "w%d" % self.n
                head = "for %s in %s upto %s" % (it, r.choice(["0", self.v()]), r.choice([self.v(), self.count()]))
                body = "%s\tprint(\"{%s}\")\n%s" % (ind, r.choice([it, "xs.get(%s)" % it, "%s - %s" % (self.v(), it)]), body)
            else:
                it = "w%d" % self.n
                head = "for %s in %s" % (it, r.choice(COLLS))
                body = "%s\tprint(\"{%s}\")\n%s" % (ind, it, body)
            return "%s%s %s\n%s%send %s\n" % (ind, head, lab, body, ind, lab)
        if k == 5 and loops:
            return "%sif %s then %s %s\n" % (ind, self.cond(), r.choice(["break", "continue"]), r.choice(loops))
        if k == 6:
            return "%sif %s then return\n" % (ind, self.atom())
        if k == 7:
            return "%sif not (%s) then return\n" % (ind, self.chain())
        if k == 8 and depth < 3 and r.randrange(2):
            lab, other = self.label(), self.label()
            return "%sif %s %s\n%s%send %s else %s\n%s%send %s\n" % (ind, self.atom(), lab, self.burst(ind + "\t"), ind, lab, other, self.burst(ind + "\t"), ind, other)
        if k == 9 and r.randrange(2):
            return self.burst(ind)
        if k < 14:
            s = self.simple()
            return ind + s + "\n" if s else self.probe(ind)
        return self.probe(ind)

    def block(self, ind, depth, loops):
        out = ind + "print(\"\")\n"
        for _ in range(self.r.randrange(1, 7)):
            out += self.statement(ind, depth, loops)
        return out

    def program(self):
        out = HEAD
        params = "mutates o Box, mutates p Box, mutates xs Nums, mutates ys Nums, raw Count, raw2 Count"
        for f in range(4):
            body = "".join("\tvar %s = %s\n" % (x, self.r.choice(["raw", "raw2", "0 as Count", "raw"])) for x in self.locals)
            for _ in range(self.r.randrange(2, 5)):
                body += self.block("\t", 0, [])
            body += "".join(self.probe("\t") for _ in range(4))
            body += "".join("\tprint(\"{%s}\")\n" % x for x in self.locals)
            out += "function f%d(%s)\n%send %sf%d%s\n\n" % (f, params, body, Q, f, Q)
        calls = "".join("\tf%d(o, p: p, xs: xs, ys: ys, raw: 3, raw2: 7)\n" % f for f in range(4))
        out += "function main() returns ExitCode\n\tvar o = Box.create(1)\n\tvar p = Box.create(2)\n\tvar xs = Nums.create(0)\n\tvar ys = Nums.create(0)\n%s\treturn 0\nend %smain%s\n" % (calls, Q, Q)
        return out


def run(version, args, cwd):
    r = subprocess.run([BIN[version]] + args, capture_output=True, text=True, stdin=subprocess.DEVNULL, timeout=120, cwd=cwd)
    return r.returncode, sorted((r.stdout + r.stderr).split("\n"))


def one(job):
    seed, want_ir = job
    d = "%s/s%d" % (OUT, seed)
    os.makedirs(d, exist_ok=True)
    path = d + "/main.maxon"
    text = Gen(random.Random(seed)).program()
    stats = Counter()
    for _ in range(30):
        open(path, "w").write(text)
        try:
            a, b = run("old", ["check", path], d), run("new", ["check", path], d)
        except subprocess.TimeoutExpired:
            return seed, "TIMEOUT", stats, path
        stats["checks"] += 1
        if a != b:
            return seed, "DIAG", stats, path
        if b[0] < 0 or any("panic" in x for x in b[1]):
            return seed, "PANIC", stats, path
        if b[0] == 0:
            break
        lines = text.split("\n")
        bad = set()
        for m in re.finditer(r"main\.maxon:(\d+):\d+: (.*)", "\n".join(b[1])):
            code = re.search(r"E\d{4}", m.group(0))
            stats[code.group(0) if code else "other"] += 1
            bad.add(int(m.group(1)) - 1)
        if not bad:
            return seed, None, stats, "\n".join(b[1][:5])
        for n in bad:
            s = lines[n].strip()
            if s.startswith(("function", "end ", "while ", "for ", "match ")) or (re.search(r"'l\d+'$", s) and " then " not in s):
                if s.startswith("if "):
                    # an unprovable condition: compare something that always may be
                    lines[n] = re.sub(r"\bif .* ('l\d+')$", r"if raw < raw2 \1", lines[n])
                    continue
                if s.startswith(("while ", "for ")):
                    lines[n] = re.sub(r"\b(while|for) .* ('l\d+')$", r"while raw < raw2 \2", lines[n])
                    continue
                stats["unclean"] += 1
                return seed, None, stats, "%s | %s" % (s, b[1][1][:250])
            if s.startswith("var "):
                stats["unclean"] += 1
                return seed, None, stats, "%s | %s" % (s, b[1][1][:250])
            lines[n] = ""
        text = "\n".join(lines)
    else:
        return seed, None, stats, "never clean"
    stats["clean"] += 1
    if want_ir:
        irs = []
        built = {}
        for v in ("old", "new"):
            os.makedirs("%s/%s" % (d, v), exist_ok=True)
            built[v] = run(v, ["build", path, "--emit-ir", "--no-debug-info", "--output=%s/%s/prog" % (d, v)], d)
        if built["old"][0] != 0 or built["new"][0] != 0:
            if built["old"] == built["new"] and "E5001" in "".join(built["new"][1]):
                stats["too-many-registers"] += 1
                return seed, None, stats, None
            return seed, "BUILD", stats, path
        for v in ("old", "new"):
            irs.append(open("%s/%s/prog.ir" % (d, v)).read())
        stats["ir"] += 1
        stats["irlines"] += irs[0].count("\n")
        if irs[0] != irs[1]:
            return seed, "IR", stats, path
        for v in ("old", "new"):
            os.remove("%s/%s/prog" % (d, v))
            os.remove("%s/%s/prog.ir" % (d, v))
    return seed, None, stats, None


lo, hi, irs = int(sys.argv[1]), int(sys.argv[2]), int(sys.argv[3])
with ThreadPoolExecutor(8) as pool:
    results = list(pool.map(one, [(s, s - lo < irs) for s in range(lo, hi)]))
total = Counter()
for r in results:
    total.update(r[2])
bad = [(r[0], r[1], r[3]) for r in results if r[1]]
print("programs", len(results), "differ", len(bad), bad[:8])
print(dict(total))
notes = Counter(r[3] for r in results if not r[1] and r[3])
for n, c in notes.most_common(4):
    print(c, n[:300])
