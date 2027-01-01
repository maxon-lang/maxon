import os, random, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

S = "SCRATCH"
BIN = {"new": S + "/w1079o/maxon-bin/.maxon/maxon", "old": S + "/w1079p/maxon-bin/.maxon/maxon"}
ROOT = {"new": S + "/w1079o/temp/own", "old": S + "/w1079p/temp/own"}

HEAD = """typealias Num = int(0 to 1000000)
typealias Names = Array with String

enum Bad implements Error
	failed
end 'Bad'

enum Mode
	one
	two
	three
end 'Mode'

type Db is noncopyable
	export var n as Num

	static function make(n Num) returns Db
		return Db{n: n}
	end 'make'

	function abandon(destructs self)
		print("ended {n}\\n")
	end 'abandon'
end 'Db'

typealias Dbs = Array with Db

function sink(consumes d Db)
	d.abandon()
end 'sink'

function take(consumes s String)
	print(s)
end 'take'

function check(n Num) throws Bad
	if n == 3 then throw Bad.failed
end 'check'

function work(s String) returns Num
	return 1 if s.isEmpty() else 2
end 'work'

function later(n Num) returns Num
	return n
end 'later'
"""

LIN = ("db", "adb", "pdb", "prom")


class Gen:
	def __init__(self, r):
		self.r = r
		self.k = 0
		self.err = r.random() < 0.5

	def fresh(self, p):
		self.k += 1
		return f"{p}{self.k}"

	def bad(self, p=0.06):
		return self.err and self.r.random() < p

	def num(self):
		return self.r.choice(["flag", str(self.r.randrange(9))])

	def index(self):
		return self.r.choice(["flag as ElementIndex", "0", "1"])

	def cond(self):
		return f"flag {self.r.choice(['>', '<', '=='])} {self.r.randrange(9)}"

	def ender(self, v, kind):
		if kind == "db":
			return self.r.choice([[f"{v}.abandon()"], [f"sink({v})"]])
		if kind == "adb":
			lab = self.fresh("l")
			return [f"for e{lab} in {v}.drain() '{lab}'", f"\te{lab}.abandon()", f"end '{lab}'"]
		if kind == "prom":
			return [f"print(\"{{await {v}}}\")"]
		x = self.fresh("x")
		return [f"let {x} = await {v}", f"{x}.abandon()"]

	def endall(self, live, names):
		out = []
		for v in names:
			if v in live and live[v][0] in LIN and not self.bad(0.05):
				out += self.ender(v, live[v][0])
				del live[v]
		return out

	def pick(self, live, *kinds, free=False, here=None):
		c = [v for v, (k, _) in live.items() if k in kinds and not (free and v in self.lent and not self.bad(0.3))]
		if here is not None:
			c = [v for v in c if v in here or self.bad(0.1)]
		if self.bad(0.04):
			c = [v for v, k in self.made if k in kinds] or c
		return self.r.choice(c) if c else None

	# A value from outside a loop body is not moved in it, but by mistake.
	def movable(self, live, ctx, *kinds):
		here = None
		if ctx["loop"] is not None:
			here = set(live) - ctx["loop"]["outer"]
		return self.pick(live, *kinds, free=True, here=here)

	def declare(self, live, name, kind):
		live[name] = (kind, 0)
		self.made.append((name, kind))

	def stmt(self, live, depth, ctx):
		r = self.r
		c = r.choice(["db", "db", "str", "str", "adb", "astr", "prom", "pdb", "view", "clos", "end", "end", "take", "use", "use",
			"push", "drain", "sdrain", "await", "reassign", "move", "refused", "change", "if", "if", "if", "match", "while", "for",
			"ret", "throw", "brk", "cont", "try", "ownclos", "lazy", "order"])
		if c == "db":
			n = self.fresh("d")
			l = [f"{r.choice(['let', 'let', 'var'])} {n} = Db.make({self.num()})"]
			if l[0].startswith("var"):
				self.vars.add(n)
			if l[0].startswith("var"):
				l.append(f"{n}.n = {self.num()}")
			self.declare(live, n, "db")
			return l, False
		if c == "str":
			n = self.fresh("s")
			self.declare(live, n, "str")
			word = r.choice(["let", "var"])
			if word == "var":
				self.vars.add(n)
			return [f"{word} {n} = \"item {{flag}} and more text\""], False
		if c == "adb":
			n = self.fresh("a")
			self.declare(live, n, "adb")
			return [f"var {n} = Dbs.create(0)"], False
		if c == "astr":
			n = self.fresh("t")
			self.declare(live, n, "astr")
			return [f"var {n} = Names.create(0)", f"{n}.push(\"x {{flag}}\")"], False
		if c == "prom":
			s = self.pick(live, "str")
			if not s:
				return [], False
			n = self.fresh("p")
			self.declare(live, n, "prom")
			self.lent[s] = n
			return [f"let {n} = async work({s})"], False
		if c == "pdb":
			n = self.fresh("q")
			self.declare(live, n, "pdb")
			return [f"let {n} = async Db.make({self.num()})"], False
		if c == "view":
			n = self.pick(live, "view")
			src = self.pick(live, "astr")
			src = src if src and r.random() < 0.6 else "names"
			get = f"try {src}.get({self.index()}) otherwise \"first {{flag}}\""
			if n and r.random() < 0.5:
				return [f"{n} = {get}"], False
			n = self.fresh("r")
			self.declare(live, n, "view")
			return [f"var {n} = {get}"], False
		if c == "clos":
			s = self.pick(live, "str", "view", "db")
			if not s:
				return [], False
			n = self.fresh("c")
			self.declare(live, n, "clos")
			body = f"{s}.n" if live.get(s, ("", 0))[0] == "db" or s.startswith("d") else f"work({s})"
			if s in self.lent and not self.bad(0.3):
				return [], False
			if s.startswith("s") and not self.bad(0.1):
				live.pop(s, None)
			return [f"let {n} = function() gives {body}"], False
		if c == "ownclos":
			s = self.movable(live, ctx, "db")
			if not s or not self.bad(0.3):
				return [], False
			n = self.fresh("o")
			live.pop(s, None)
			self.declare(live, n, "clos")
			return [f"let {n} = function() gives {s}.n"], False
		if c == "end":
			v = self.movable(live, ctx, *LIN)
			if not v:
				return [], False
			k = live.get(v, (dict(self.made).get(v), 0))[0]
			if not self.bad(0.05):
				live.pop(v, None)
			return self.ender(v, k), False
		if c == "take":
			v = self.movable(live, ctx, "str")
			if not v:
				return [], False
			if not self.bad(0.1):
				live.pop(v, None)
			return [f"take({v})"], False
		if c == "use":
			v = self.pick(live, "db", "str", "view", "clos", "astr", "adb")
			if not v:
				return [], False
			k = live.get(v, (dict(self.made).get(v), 0))[0]
			e = {"db": f"{v}.n", "str": v, "view": v, "clos": f"{v}()", "astr": f"{v}.count()", "adb": f"{v}.count()"}[k]
			return [f"print(\"{{{e}}}\")"], False
		if c == "push":
			a = self.pick(live, "adb")
			d = self.movable(live, ctx, "db")
			if not a or not d:
				return [], False
			live.pop(d, None)
			return [f"{a}.push({d})"], False
		if c in ("drain", "sdrain"):
			a = self.pick(live, "adb" if c == "drain" else "astr")
			if not a:
				return [], False
			lab = self.fresh("l")
			e = "e" + lab
			outer = set(live)
			sub = {"loop": {"outer": outer, "label": lab}, "depth": ctx["depth"], "pinned": c == "drain" or ctx.get("pinned", False)}
			inner = dict(live)
			if not self.bad(0.1):
				inner.pop(a, None)
			if c == "drain":
				self.declare(inner, e, "db")
				first = []
			else:
				first = [f"print({e})"]
			body, dead = self.block(inner, depth + 1, sub, r.randrange(3))
			if not dead:
				body += self.endall(inner, [v for v in inner if v not in outer])
			return [f"for {e} in {a}.drain() '{lab}'"] + ["\t" + x for x in first + body] + [f"end '{lab}'"], False
		if c == "await":
			p = self.movable(live, ctx, "prom")
			if not p:
				return [], False
			if not self.bad(0.05):
				live.pop(p, None)
			if depth == 0:
				self.lent = {s: q for s, q in self.lent.items() if q != p}
			return [f"print(\"{{await {p}}}\")"], False
		if c == "reassign":
			v = self.pick(live, "str", "db", free=True)
			if not v or (v not in self.vars and not self.bad(0.3)):
				return [], False
			k = live.get(v, (dict(self.made).get(v), 0))[0]
			if k == "str":
				return [f"{v} = \"again {{flag}}\""], False
			return self.ender(v, "db") + [f"{v} = Db.make({self.num()})"], False
		if c == "move":
			v = self.movable(live, ctx, "db", "str", "adb", "astr")
			if not v:
				return [], False
			k = live.get(v, (dict(self.made).get(v), 0))[0]
			n = self.fresh("m")
			live.pop(v, None)
			self.declare(live, n, k)
			word = r.choice(["let", "var"]) if k in ("db", "str") else "var"
			if word == "var":
				self.vars.add(n)
			return [f"{word} {n} = {v}"], False
		if c == "refused":
			if not self.bad(0.5):
				return [], False
			v = self.pick(live, "view")
			return [r.choice(["sink(lent)", "take(given)", f"take({v})" if v else "take(given)", "let kept = lent", "lent.abandon()"])], False
		if c == "change":
			a = self.pick(live, "astr")
			if not a:
				return [], False
			return [r.choice([f"{a}.push(\"y\")", f"{a}.clear()", f"try {a}.insert(0, value: \"z\") otherwise ignore"])], False
		if c == "lazy":
			v = self.pick(live, "str", "view")
			if not v:
				return [], False
			return [f"let {self.fresh('z')} = flag > 2 and work({v}) > 1"], False
		if c == "order":
			v = self.movable(live, ctx, "str")
			if not v:
				return [], False
			if not self.bad(0.2):
				live.pop(v, None)
			return [f"print({v} if flag > 1 else \"other\")"], False
		if c in ("try", "ret", "throw", "brk", "cont", "match") and ctx.get("pinned") and not self.bad():
			return [], False
		if c == "try":
			if ctx["depth"] == "main" and not any(k in LIN for k, _ in live.values()) and r.random() < 0.5:
				return [f"try check({self.num()})"], False
			if r.random() < 0.25 or self.bad():
				return [r.choice([f"try check({self.num()})", f"try check({self.num()}) otherwise return 0"])], False
			if r.random() < 0.3:
				return [f"try check({self.num()}) otherwise ignore"], False
			lab = self.fresh("h")
			inner = dict(live)
			body, dead = self.block(inner, depth + 1, ctx, r.randrange(3))
			if not dead:
				body += self.endall(inner, list(inner)) + ["return 2"]
			return [f"try check({self.num()}) otherwise '{lab}'"] + ["\t" + x for x in body] + [f"end '{lab}'"], False
		if c in ("ret", "throw"):
			if depth == 0:
				return [], False
			t = dict(live)
			l = self.endall(t, list(t))
			return l + ["return 1" if c == "ret" else "throw Bad.failed"], True
		if c in ("brk", "cont"):
			lp = ctx["loop"]
			if not lp:
				return [], False
			t = dict(live)
			l = self.endall(t, [v for v in t if v not in lp["outer"]])
			return l + [f"{'break' if c == 'brk' else 'continue'} '{lp['label']}'"], True
		if depth >= 3:
			return [], False
		if c == "if":
			return self.branch(live, depth, ctx)
		if c == "match":
			v = self.pick(live, "db", "str", "adb")
			arms = []
			if v and r.random() < 0.6 and v in live and v not in self.lent:
				k = live[v][0]
				if k == "adb":
					return [], False
				act = f"sink({v})" if k == "db" else f"take({v})"
				if ctx["loop"] and v in ctx["loop"]["outer"] and not self.bad():
					return [], False
				for m in ("one", "two", "three"):
					arms.append(f"{m} then {act}" if not self.bad(0.15) else f"{m} then print(\"{m}\")")
				live.pop(v, None)
			else:
				for m in ("one", "two", "three"):
					opts = [f"print(\"{m}\")", "return 5" if not any(k in LIN for k, _ in live.values()) else "print(\"n\")", "throw Bad.failed" if not any(k in LIN for k, _ in live.values()) or self.bad() else "print(\"t\")"]
					s = self.pick(live, "view")
					if s:
						opts.append(f"{s} = try names.get(1) otherwise \"arm {{flag}}\"")
					arms.append(f"{m} then {r.choice(opts)}")
			lab = self.fresh("k")
			return [f"match mode '{lab}'"] + ["\t" + a for a in arms] + [f"end '{lab}'"], False
		lab = self.fresh("w")
		outer = set(live)
		sub = {"loop": {"outer": outer, "label": lab}, "depth": ctx["depth"], "pinned": ctx.get("pinned", False)}
		inner = dict(live)
		body, dead = self.block(inner, depth + 1, sub, 1 + r.randrange(4))
		if not dead:
			body += self.endall(inner, [v for v in inner if v not in outer])
		for v in outer:
			if v in live and v not in inner and not self.err:
				del live[v]
		head = f"while {self.cond()} '{lab}'" if c == "while" else f"for i{lab} in 0 upto {r.randrange(1, 4)} '{lab}'"
		return [head] + ["\t" + x for x in body] + [f"end '{lab}'"], False

	def branch(self, live, depth, ctx):
		r = self.r
		a, b = self.fresh("l"), self.fresh("l")
		one = dict(live)
		two = dict(live)
		x, dx = self.block(one, depth + 1, ctx, 1 + r.randrange(3))
		has_else = r.random() < 0.6
		y, dy = self.block(two, depth + 1, ctx, r.randrange(3)) if has_else else ([], False)
		if not dx:
			x += self.endall(one, [v for v in one if v not in live])
		if not dy:
			y += self.endall(two, [v for v in two if v not in live])
		# A value that must be ended and that one arm ended, the other ends too.
		if not dx and not dy:
			y += self.endall(two, [v for v in live if v not in one])
			x += self.endall(one, [v for v in live if v not in two])
		gone = set()
		if not dx:
			gone |= {v for v in live if v not in one}
		if not dy:
			gone |= {v for v in live if v not in two}
		for v in gone:
			if not self.bad(0.3):
				live.pop(v, None)
		if dx and dy:
			gone = set()
		out = [f"if {self.cond()} '{a}'"] + ["\t" + s for s in x]
		if y:
			out += [f"end '{a}' else '{b}'"] + ["\t" + s for s in y] + [f"end '{b}'"]
		else:
			out += [f"end '{a}'"]
		return out, dx and dy and bool(y)

	def block(self, live, depth, ctx, n):
		out = []
		for _ in range(n):
			l, dead = self.stmt(live, depth, ctx)
			out += l
			if dead:
				return out, True
		if not out and depth:
			out = ["print(\"-\")"]
		return out, False

	def function(self, name):
		self.lent = {}
		self.vars = set()
		self.made = []
		live = {}
		ctx = {"loop": None, "depth": "main"}
		body, dead = self.block(live, 0, ctx, 6 + self.r.randrange(30))
		if not dead:
			body += self.endall(live, list(live)) + ["return 0"]
		lines = [f"function {name}(flag Num, mode Mode, names Names, lent Db, given String) returns Num throws Bad"] + ["\t" + x for x in body] + [f"end '{name}'", ""]
		return lines

	def program(self):
		lines = HEAD.split("\n")
		names = []
		for i in range(1 + self.r.randrange(4)):
			names.append(f"f{i}")
			lines += self.function(f"f{i}")
		lines += ["function main() returns ExitCode", "\tvar names = Names.create(0)", "\tnames.push(\"a\")", "\tlet d = Db.make(1)"]
		for n in names:
			lines.append(f"\tprint(\"{{try {n}(2, mode: Mode.one, names: names, lent: d, given: \"g\") otherwise 7}}\")")
		lines += ["\td.abandon()", "\treturn 0", "end 'main'", ""]
		return "\n".join(lines)


ENV = dict(os.environ, TMPDIR="/private/tmp/claude-502", MAXON_RUN_CACHE_ROOT="off")


def run(version, args, cwd):
	try:
		p = subprocess.run([BIN[version]] + args, cwd=cwd, env=ENV, stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=60)
	except subprocess.TimeoutExpired:
		return 124, "TIMEOUT"
	return p.returncode, p.stdout + p.stderr


def check(seed, src):
	out = []
	for v in ("new", "old"):
		d = f"{ROOT[v]}/{seed}"
		os.makedirs(d, exist_ok=True)
		open(d + "/main.maxon", "w").write(src)
		code, text = run(v, ["check", "main.maxon"], d)
		out.append((code, sorted(text.replace(ROOT[v], "R").replace(S + "/w1079o", "W").replace(S + "/w1079p", "W").split("\n"))))
	return out


def one(a):
	seed, want_ir = a
	g = Gen(random.Random(seed))
	src = g.program()
	res = {"seed": seed, "differ": None, "codes": [], "clean": False, "ir": False, "errorful": False, "wrong": None}
	for attempt in range(40):
		n, o = check(seed, src)
		text = "\n".join(n[1] + o[1])
		if "PANIC" in text or "TIMEOUT" in text or "panic" in text:
			res["wrong"] = "panic/timeout"
		if n != o:
			res["differ"] = "check"
			return res
		found = re.findall(r"main\.maxon:(\d+):\d+: (.*)", "\n".join(n[1]))
		if attempt == 0:
			res["errorful"] = n[0] != 0
			res["codes"] = [m for line in n[1] for m in re.findall(r"E\d{4}", line)]
		if n[0] == 0:
			res["clean"] = True
			break
		if not found:
			break
		lines = src.split("\n")
		changed = False
		for ln, _ in found:
			i = int(ln) - 1
			s = lines[i].strip()
			if s and s != "print(\"-\")" and not re.match(r"(if|while|for|match|end|function|return|throw|try .*otherwise '|type|enum)\b", s) and " then " not in s:
				lines[i] = lines[i][:len(lines[i]) - len(lines[i].lstrip())] + "print(\"-\")"
				changed = True
		if not changed:
			break
		src = "\n".join(lines)
	if res["clean"] and want_ir:
		irs = []
		for v in ("new", "old"):
			d = f"{ROOT[v]}/{seed}"
			code, text = run(v, ["build", "main.maxon", "--emit-ir", "--no-debug-info", "--output=prog"], d)
			ir = open(d + "/prog.ir").read() if code == 0 and os.path.exists(d + "/prog.ir") else text
			irs.append((code, ir.replace(ROOT[v], "R")))
		if irs[0] != irs[1]:
			res["differ"] = "ir"
		elif irs[0][0] == 0:
			res["ir"] = True
	return res


if __name__ == "__main__":
	lo, hi, irs = map(int, sys.argv[1:4])
	with ThreadPoolExecutor(8) as ex:
		got = list(ex.map(one, [(s, i < irs * 3) for i, s in enumerate(range(lo, hi))]))
	differ = [(g["seed"], g["differ"]) for g in got if g["differ"]]
	wrong = [(g["seed"], g["wrong"]) for g in got if g["wrong"]]
	codes = {}
	for g in got:
		for c in set(g["codes"]):
			codes[c] = codes.get(c, 0) + 1
	print("programs", len(got), "differ", len(differ), differ[:10], "panics", wrong[:5])
	print("with errors", sum(g["errorful"] for g in got), "clean after strip", sum(g["clean"] for g in got), "ir compared", sum(g["ir"] for g in got))
	print(sorted(codes.items(), key=lambda x: -x[1]))
