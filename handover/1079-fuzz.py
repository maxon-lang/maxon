"""Random programs of field facts, checked by the compiler before and after dc68d0c1; any difference is printed."""
import random, subprocess, sys, os, re
from concurrent.futures import ThreadPoolExecutor

S = "SCRATCH"
OUT = S + "/w1079r/temp/1079/fuzz"
Q = "'"

HEAD = """typealias Num = int(0 to 1000)

typealias Nums = Array with Num

type Inner
	export var v as Num
	export var w as Num
	export var list as Nums

	static function create(a Num) returns Self
		return Self{v: a, w: a, list: Nums.create(0)}
	end 'create'
end 'Inner'

type Outer
	export var a as Num
	export var b as Num
	export var inner as Inner
	export var items as Nums

	static function create(a Num) returns Self
		return Self{a: a, b: a, inner: Inner.create(a), items: Nums.create(0)}
	end 'create'

	export function bump(mutates self)
		if self.a < 10 then self.a = self.a + 1
	end 'bump'

	export function peek() returns Num
		return self.a
	end 'peek'
end 'Outer'

typealias Outers = Array with Outer

function grow(mutates xs Nums)
	xs.push(1)
end 'grow'

function reset(mutates o Outer)
	o.a = 0
end 'reset'

""".replace("%s", Q)

PLACES = ["o.a", "o.b", "o.inner.v", "o.inner.w", "p.a", "p.inner.v", "os.get(i).a", "os.get(i).b", "os.get(j).a", "os.get(i).inner.v"]
COLLS = ["o.items", "o.inner.list", "xs", "p.items", "os.get(i).items", "os.get(i).inner.list"]


class Gen:
    def __init__(self, r):
        self.r = r
        self.n = 0
        self.probes = 0

    def label(self):
        self.n += 1
        return "%sl%d%s" % (Q, self.n, Q)

    def guarded(self, place):
        return "os.get(" in place

    def cond(self):
        r = self.r
        k = r.randrange(6)
        if k < 3:
            p = r.choice(PLACES)
            c = "%s %s %d" % (p, r.choice([">", ">=", "<", "<=", "==", "!="]), r.choice([0, 0, 1, 3, 7, 1000]))
            if self.guarded(p):
                c = "%s < os.count() and %s" % (p[7], c)
            return c
        if k < 5:
            c = r.choice(COLLS)
            t = "%s.count() %s %d" % (c, r.choice([">", ">=", "!=", "==", "<"]), r.choice([0, 1, 2]))
            if "os.get(" in c:
                t = "i < os.count() and " + t
            return t
        return "%s %s %s" % (r.choice(PLACES[:6]), r.choice([">", ">=", "<", "=="]), r.choice(PLACES[:6]))

    def probe(self, ind):
        r = self.r
        self.probes += 1
        k = r.randrange(3)
        name = "q%d" % self.probes
        if k == 0:
            p = r.choice(PLACES)
            e = "%s - %d" % (p, r.choice([1, 2, 4, 8]))
        elif k == 1:
            p = r.choice(PLACES)
            e = "%s + %d" % (p, r.choice([1, 994, 999]))
            e = "(%s) as Num" % e
        else:
            p = r.choice(COLLS)
            e = "%s.%s" % (p, r.choice(["get(0)", "get(1)", "first()", "last()"]))
        out = "let %s = %s\n" % (name, e)
        out = ind + out + ind + "print(\"{%s}\")\n" % name
        if "os.get(" in p:
            i = p[p.index("os.get(") + 7]
            lab = self.label()
            body = "".join("\t" + l + "\n" for l in out.rstrip("\n").split("\n"))
            return "%sif %s < os.count() %s\n%s%send %s\n" % (ind, i, lab, body, ind, lab)
        return out

    def write(self, ind, loops):
        r = self.r
        k = r.randrange(16)
        if k < 3:
            p = r.choice(PLACES)
            v = r.choice(["0", "3", "900", "o.b", "p.a", "%s" % r.choice(PLACES[:6])])
            if self.guarded(p):
                return "%sif %s < os.count() then %s = %s\n" % (ind, p[7], p, v) if False else ind + self.inline_if(ind, p[7], "%s = %s" % (p, v))
            return "%s%s = %s\n" % (ind, p, v)
        if k == 3:
            return ind + r.choice(["o = Outer.create(3)", "o.inner = Inner.create(5)", "o = p.clone()", "p = Outer.create(o.a)", "o.items = Nums.create(0)", "o.inner.list = Nums.create(0)", "xs = Nums.create(0)", "os = Outers.create(0)", "os.push(Outer.create(4))", "os.push(o.clone())"]) + "\n"
        if k == 4:
            c = r.choice(COLLS)
            op = r.choice(["%s.push(1)" % c, "_ = try %s.pop() otherwise 0" % c, "%s.clear()" % c, "try %s.set(0, value: 2) otherwise ignore" % c, "grow(%s)" % c, "%s.resize(2)" % c, "try %s.insert(0, value: 2) otherwise ignore" % c])
            if "os.get(" in c:
                return ind + self.inline_if(ind, "i", op)
            return ind + op + "\n"
        if k == 5:
            return ind + r.choice(["i = 1", "j = i", "i = j", "i = 0"]) + "\n"
        if k == 6:
            return ind + r.choice(["o.bump()", "reset(o)", "p.bump()", "reset(p)"]) + "\n"
        if k == 7:
            p = r.choice(["o.a", "o.b", "o.inner.v", "p.a"])
            lab = self.label()
            return "%sif %s < 990 %s\n%s\t%s = %s + %d\n%send %s\n" % (ind, p, lab, ind, p, p, r.choice([1, 2]), ind, lab)
        if k == 8:
            p = r.choice(["o.a", "o.b", "o.inner.v", "p.a"])
            lab = self.label()
            return "%sif %s > 3 %s\n%s\t%s = %s - %d\n%send %s\n" % (ind, p, lab, ind, p, p, r.choice([1, 2]), ind, lab)
        if k == 9 and loops:
            return "%sif o.b > %d then %s %s\n" % (ind, r.randrange(9), r.choice(["break", "continue"]), r.choice(loops))
        if k == 10:
            return "%sif %s then return\n" % (ind, "o.a > %d" % r.randrange(9))
        return self.probe(ind)

    def inline_if(self, ind, index, stmt):
        lab = self.label()
        return "if %s < os.count() %s\n%s\t%s\n%send %s\n" % (index, lab, ind, stmt, ind, lab)

    def block(self, ind, depth, loops):
        r = self.r
        out = ""
        for _ in range(r.randrange(1, 5)):
            k = r.randrange(10)
            if k < 2 and depth < 3:
                lab = self.label()
                out += "%sif %s %s\n%s" % (ind, self.cond(), lab, self.block(ind + "\t", depth + 1, loops))
                if r.randrange(2):
                    other = self.label()
                    out += "%send %s else %s\n%s%send %s\n" % (ind, lab, other, self.block(ind + "\t", depth + 1, loops), ind, other)
                else:
                    out += "%send %s\n" % (ind, lab)
            elif k == 2 and depth < 3:
                lab = self.label()
                head = r.choice(["while %s" % self.cond(), "for k%d in 0 upto 3" % self.n])
                out += "%s%s %s\n%s" % (ind, head, lab, self.block(ind + "\t", depth + 1, loops + [lab]))
                if head.startswith("for"):
                    out += "%s\tprint(\"{k%s}\")\n" % (ind, head.split()[1][1:])
                out += "%send %s\n" % (ind, lab)
            else:
                out += self.write(ind, loops)
        return out

    def program(self):
        out = HEAD
        names = []
        for f in range(6):
            body = self.block("\t", 0, [])
            body += "".join(self.probe("\t") for _ in range(3))
            out += "function f%d(mutates o Outer, mutates p Outer, mutates os Outers, mutates xs Nums, mutates i Count, mutates j Count)\n%send %sf%d%s\n\n" % (f, body, Q, f, Q)
            names.append(f)
        calls = "".join("\tf%d(o, p: p, os: os, xs: xs, i: i, j: j)\n" % f for f in names)
        out += "function main() returns ExitCode\n\tvar o = Outer.create(1)\n\tvar p = Outer.create(2)\n\tvar os = Outers.create(0)\n\tvar xs = Nums.create(0)\n\tvar i = 0 as Count\n\tvar j = 1 as Count\n%s\treturn 0\nend %smain%s\n" % (calls, Q, Q)
        return out


def check(version, path):
    r = subprocess.run([S + "/w1079r/temp/1079/%s/maxon" % version, "check", path], capture_output=True, text=True, stdin=subprocess.DEVNULL, timeout=60)
    return r.returncode, sorted((r.stdout + r.stderr).split("\n"))


def one(seed):
    d = "%s/s%d" % (OUT, seed)
    os.makedirs(d, exist_ok=True)
    path = d + "/main.maxon"
    open(path, "w").write(Gen(random.Random(seed)).program())
    a, b = check("old", path), check("new", path)
    codes = re.findall(r"error (E\d+)", "\n".join(b[1]))
    if a == b:
        os.remove(path)
        os.rmdir(d)
    return seed, a != b, codes, b[1]


lo, hi = int(sys.argv[1]), int(sys.argv[2])
with ThreadPoolExecutor(6) as pool:
    results = list(pool.map(one, range(lo, hi)))
from collections import Counter
codes = Counter(c for r in results for c in r[2])
differ = [r[0] for r in results if r[1]]
print("programs", len(results), "differ", len(differ), differ[:10])
print(codes.most_common(8))
if "-show" in sys.argv:
    print("\n".join(results[0][3][:30]))
