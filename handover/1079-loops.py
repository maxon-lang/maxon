"""Random programs of loops, writes and relations, compared between 1ee4c02521 (new) and its parent (old).

Diagnostics of each program are compared; then the lines in error are taken out until it compiles, comparing each time,
and for the first IR programs of a run the IR of both builds is compared too.
"""
import random, subprocess, sys, os, re
from concurrent.futures import ThreadPoolExecutor
from collections import Counter

S = "SCRATCH"
BIN = {"new": S + "/w1079r/maxon-bin/.maxon/maxon", "old": S + "/w1079s/maxon-bin/.maxon/maxon"}
OUT = S + "/w1079r/temp/1079/loops"

HEAD = """typealias Small = int(0 to 100)
typealias Nums = Array with Count

enum Mode
	one
	two
	three
end 'Mode'

type Inner
	export var v as Count
	export var list as Nums

	static function create(a Count) returns Self
		return Self{v: a, list: Nums.create(0)}
	end 'create'
end 'Inner'

type Box
	export var a as Count
	export var b as Count
	export var at as Count
	export var inner as Inner
	export var items as Nums

	static function create(a Count) returns Self
		return Self{a: a, b: a, at: 0, inner: Inner.create(a), items: Nums.create(0)}
	end 'create'

	export function add(mutates self)
		self.items.push(3)
	end 'add'
end 'Box'

typealias Boxes = Array with Box

typealias Thunk = function() returns Count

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

"""

NUMS = ["o.a", "o.b", "o.at", "o.inner.v", "p.a", "lo", "hi", "k", "i", "j"]
ELEMS = ["os.get(i).a", "os.get(j).a", "os.get(i).inner.v", "xs.get(i)", "o.items.get(i)"]
COLLS = ["o.items", "o.inner.list", "xs", "p.items", "os.get(i).items", "os"]
Q = "'"


class Gen:
    def __init__(self, r):
        self.r = r
        self.n = 0

    def label(self):
        self.n += 1
        return "%sl%d%s" % (Q, self.n, Q)

    def cond(self):
        r = self.r
        k = r.randrange(8)
        if k < 2:
            return "%s %s %d" % (r.choice(NUMS), r.choice([">", ">=", "<", "<=", "==", "!="]), r.choice([0, 1, 3, 7, 100]))
        if k < 4:
            return "%s %s %s" % (r.choice(NUMS), r.choice([">", ">=", "<", "<=", "=="]), r.choice(NUMS))
        if k < 6:
            c = r.choice(["o.items", "o.inner.list", "xs", "p.items", "os"])
            return "%s %s %s.count()" % (r.choice(NUMS), r.choice(["<", "<", "<="]), c)
        if k == 6:
            return "%s.count() %s %d" % (r.choice(["o.items", "xs", "os", "o.inner.list"]), r.choice([">", "!=", ">="]), r.choice([0, 1, 2]))
        return "i < os.count() and os.get(i).%s > %d" % (r.choice(["a", "inner.v"]), r.randrange(4))

    def probe(self, ind):
        r = self.r
        k = r.randrange(8)
        if k == 0:
            e = "%s - %d" % (r.choice(NUMS), r.choice([1, 2, 5]))
        elif k == 1:
            e = "%s - %s" % (r.choice(NUMS), r.choice(NUMS))
        elif k == 2:
            e = "%s as Small" % r.choice(NUMS)
        elif k == 3:
            e = "100 / %s" % r.choice(NUMS)
        elif k == 4:
            e = "%s.get(%s)" % (r.choice(["xs", "o.items", "o.inner.list", "p.items"]), r.choice(["i", "j", "k", "lo", "0", "1", "o.at"]))
        elif k == 5:
            e = "%s.%s" % (r.choice(COLLS[:4]), r.choice(["first()", "last()"]))
        elif k == 6:
            e = "os.get(%s).a" % r.choice(["i", "j", "k", "0"])
        else:
            e = "%s - %d" % (r.choice(ELEMS), r.choice([1, 2]))
        return "%sprint(\"{%s}\")\n" % (ind, e)

    def simple(self):
        r = self.r
        k = r.randrange(20)
        n = r.choice(NUMS)
        if k == 0:
            return "%s = %d" % (n, r.choice([0, 1, 3, 50, 200]))
        if k == 1:
            return "%s = %s" % (n, r.choice(NUMS))
        if k == 2:
            return "if %s < 100 then %s = %s + 1" % (n, n, n)
        if k == 3:
            return "if %s > 0 then %s = %s - 1" % (n, n, n)
        if k == 4:
            return "%s.push(%d)" % (r.choice(COLLS[:4]), r.randrange(3))
        if k == 5:
            return "_ = try %s.pop() otherwise 0" % r.choice(COLLS[:4])
        if k == 6:
            return r.choice(["%s.clear()", "%s.resize(2)", "try %s.insert(0, value: 2) otherwise ignore", "grow(%s)", "try %s.set(0, value: 5) otherwise ignore", "_ = try %s.remove(0) otherwise 0"]) % r.choice(COLLS[:4])
        if k == 7:
            return r.choice(["o = Box.create(3)", "o.inner = Inner.create(5)", "o = p.clone()", "p = Box.create(o.a)", "o.items = Nums.create(0)", "xs = Nums.create(0)", "os = Boxes.create(0)", "os.push(Box.create(4))", "os.push(o.clone())", "_ = try os.pop() otherwise Box.create(0)", "o.add()", "p.add()", "xs = o.items.clone()"])
        if k == 8:
            return r.choice(["if i < os.count() then os.get(i).a = 0", "if j < os.count() then os.get(j).a = 9", "if i < os.count() then os.get(i).items.clear()", "if i < os.count() then os.get(i).add()", "if i < os.count() then os.get(i).inner = Inner.create(0)", "if k < os.count() then os.get(k).items.push(1)", "try os.set(0, value: Box.create(0)) otherwise ignore", "try o.items.set(i, value: 0) otherwise ignore", "try xs.set(i, value: 9) otherwise ignore"])
        if k == 9:
            return "print(\"{zero(%s)}\")" % r.choice(["o", "p"])
        if k == 10:
            return "print(\"{step(%s)}\")" % r.choice(["lo", "hi", "k", "i", "j", "o.a", "o.inner.v"])
        if k == 11:
            return "print(\"{%s}\")" % r.choice(["hand(function() gives zero(o))", "hand(function() gives step(i))", "hand(function() gives step(lo))", "fs.count()"])
        if k == 12:
            return "%s = lo + (hi - lo) / 2" % r.choice(["k", "i", "o.at"]) if r.randrange(3) == 0 else "if %s < 50 then %s = %s + %d" % (n, r.choice(NUMS), n, r.randrange(3))
        if k == 13:
            return "%s = %s.count()" % (n, r.choice(["xs", "o.items", "os"]))
        return None

    def statement(self, ind, depth, loops):
        r = self.r
        k = r.randrange(16)
        if k == 0 and depth < 3:
            lab = self.label()
            out = "%sif %s %s\n%s" % (ind, self.cond(), lab, self.block(ind + "\t", depth + 1, loops))
            if r.randrange(3) == 0:
                other = self.label()
                return out + "%send %s else %s\n%s%send %s\n" % (ind, lab, other, self.block(ind + "\t", depth + 1, loops), ind, other)
            return out + "%send %s\n" % (ind, lab)
        if k in (1, 2) and depth < 3:
            lab = self.label()
            shape = r.randrange(6)
            v = "v%d" % self.n
            body = self.block(ind + "\t", depth + 1, loops + [lab])
            if shape == 0:
                head = "while %s" % self.cond()
                first = ""
            elif shape == 1:
                head = "for %s in %d upto %s" % (v, r.randrange(2), r.choice(["3", "hi", "xs.count()", "o.items.count()", "os.count()"]))
                first = "print(\"{%s}\")" % r.choice([v, "xs.get(%s)" % v, "o.items.get(%s)" % v, "os.get(%s).a" % v, "%s - 1" % v])
            elif shape == 2:
                head = "for %s in %s" % (v, r.choice(["xs", "o.items", "p.items", "o.inner.list"]))
                first = "print(\"{%s}\")" % v
            elif shape == 3:
                head = "for mutates %s in os" % v
                first = r.choice(["%s.a = 0", "%s.add()", "%s.items.clear()", "%s.inner.v = 1"]) % v
            elif shape == 4:
                head = "while %s < %s.count()" % (r.choice(["k", "i", "lo"]), r.choice(["xs", "o.items", "os"]))
                first = ""
            else:
                head = "while %s < %s" % (r.choice(NUMS), r.choice(NUMS))
                first = ""
            if first:
                body = "%s\t%s\n%s" % (ind, first, body)
            return "%s%s %s\n%s%send %s\n" % (ind, head, lab, body, ind, lab)
        if k == 3 and loops:
            return "%sif %s then %s %s\n" % (ind, self.cond(), r.choice(["break", "continue"]), r.choice(loops))
        if k == 4:
            lab = self.label()
            arms = ""
            for name in ["one", "two", "three"]:
                x = self.simple()
                arms += "%s\t%s then %s\n" % (ind, name, x if x and not x.startswith("if ") else "print(\"\")")
            return "%smatch mode %s\n%s%send %s\n" % (ind, lab, arms, ind, lab)
        if k == 5:
            return "%sif %s then return\n" % (ind, self.cond())
        if k < 11:
            s = self.simple()
            return ind + s + "\n" if s else self.probe(ind)
        return self.probe(ind)

    def block(self, ind, depth, loops):
        out = ind + "print(\"\")\n"
        for _ in range(self.r.randrange(1, 6)):
            out += self.statement(ind, depth, loops)
        return out

    def program(self):
        out = HEAD + "function hand(f Thunk) returns Count\n\treturn f()\nend 'hand'\n\n"
        params = "mutates o Box, mutates p Box, mutates os Boxes, mutates xs Nums, mutates i Count, mutates j Count, mutates k Count, mutates lo Count, mutates hi Count, mode Mode, fs Nums"
        for f in range(5):
            body = self.block("\t", 0, [])
            body += self.statement("\t", 0, [])
            body += "".join(self.probe("\t") for _ in range(3))
            out += "function f%d(%s)\n%send %sf%d%s\n\n" % (f, params, body, Q, f, Q)
        calls = "".join("\tf%d(o, p: p, os: os, xs: xs, i: i, j: j, k: k, lo: lo, hi: hi, mode: Mode.two, fs: fs)\n" % f for f in range(5))
        inits = "".join("\tvar %s = %d as Count\n" % (n, v) for n, v in [("i", 0), ("j", 1), ("k", 0), ("lo", 0), ("hi", 2)])
        out += "function main() returns ExitCode\n\tvar o = Box.create(1)\n\tvar p = Box.create(2)\n\tvar os = Boxes.create(0)\n\tvar xs = Nums.create(0)\n\tlet fs = Nums.create(0)\n%s%s\treturn 0\nend %smain%s\n" % (inits, calls, Q, Q)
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
    for _ in range(25):
        open(path, "w").write(text)
        a, b = run("old", ["check", path], d), run("new", ["check", path], d)
        stats["checks"] += 1
        if a != b:
            return seed, "DIAG", stats, path
        if b[0] == 0:
            break
        lines = text.split("\n")
        bad = set()
        for m in re.finditer(r"main\.maxon:(\d+):\d+: (.*)", "\n".join(b[1])):
            stats[m.group(0).split("error ")[-1][:0] or "diagnostics"] += 1
            bad.add(int(m.group(1)) - 1)
        if not bad:
            return seed, None, stats, "\n".join(b[1][:5])
        for n in bad:
            s = lines[n].strip()
            if s.startswith(("function", "end ", "while ", "for ", "match ")) or re.search(r"'l\d+'$", s) :
                stats["unclean"] += 1
                return seed, None, stats, "%s | %s" % (s, b[1][1][:250])
            arm = re.match(r"(\s*(?:one|two|three) then )", lines[n])
            lines[n] = arm.group(1) + "print(\"\")" if arm else ""
        text = "\n".join(l for l in lines if l != "" or True)
    else:
        return seed, None, stats, "never clean"
    stats["clean"] += 1
    if want_ir:
        irs = []
        for v in ("old", "new"):
            os.makedirs("%s/%s" % (d, v), exist_ok=True)
            code, out = run(v, ["build", path, "--emit-ir", "--no-debug-info", "--output=%s/%s/prog" % (d, v)], d)
            if code != 0:
                return seed, "BUILD-" + v, stats, path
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
with ThreadPoolExecutor(6) as pool:
    results = list(pool.map(one, [(s, s - lo < irs) for s in range(lo, hi)]))
total = Counter()
for r in results:
    total.update(r[2])
bad = [(r[0], r[1], r[3]) for r in results if r[1]]
print("programs", len(results), "differ", len(bad), bad[:6])
print(dict(total))
notes = Counter(r[3] for r in results if not r[1] and r[3])
for n, c in notes.most_common(4):
    print(c, n[:300])
