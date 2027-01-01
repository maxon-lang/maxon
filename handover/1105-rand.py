import importlib.util, os, random, sys
from concurrent.futures import ThreadPoolExecutor

S = "SCRATCH"
spec = importlib.util.spec_from_file_location("h", S + "/1079-own.py")
h = importlib.util.module_from_spec(spec)
spec.loader.exec_module(h)
h.BIN.update({"new": S + "/w1105r/maxon-bin/.maxon/maxon", "old": S + "/w1105o/maxon-bin/.maxon/maxon"})
h.ROOT.update({"new": S + "/w1105r/temp/own", "old": S + "/w1105o/temp/own"})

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

type R
	export var x as String
	export var y as String
	export var items as Names

	static function make(x String) returns R
		return R{x: x.clone(), y: "why and some more text", items: Names.create(0)}
	end 'make'
end 'R'

typealias Rs = Array with R

function one(a String) returns Num
	return 1 if a.isEmpty() else 2
end 'one'

function two(a String, b String) returns Num
	return 1 if a == b else 2
end 'two'

function three(a String, b String, c String) returns Num
	return 1 if a == b or b == c else 2
end 'three'

function rec(r R) returns Num
	return one(r.x)
end 'rec'

function count(n Names) returns Num
	return 1 if n.isEmpty() else 2
end 'count'

function grow(mutates n Names) returns Num
	n.push("g")
	return 2
end 'grow'

function rename(mutates r R, to String) returns Num
	r.x = to.clone()
	return 2
end 'rename'

function later(n Num) returns Num
	return n
end 'later'

function take(consumes s String)
	print(s)
end 'take'

function eat(consumes r R)
	print(r.x)
end 'eat'
"""


class Gen:
	def __init__(self, r):
		self.r = r
		self.k = 0
		self.err = r.random() < 0.5

	def fresh(self, p):
		self.k += 1
		return f"{p}{self.k}"

	def bad(self, p=0.08):
		return self.err and self.r.random() < p

	def choose(self, env, kind):
		c = [n for n, k in env["vars"] if k == kind]
		return self.r.choice(c) if c else None

	def roots(self, e):
		return e.split(".")[0]

	def free(self, env, name):
		return not any(name in ls[0] or name in ls[1] for ls in env["lent"].values())

	def unchanged(self, env, name):
		return not any(name in ls[1] for ls in env["lent"].values())

	def string(self, env):
		r = self.r
		for _ in range(6):
			c = r.choice(["s", "s", "s", "f", "f", "el"])
			if c == "s":
				v = self.choose(env, "str")
				e = v
			elif c == "f":
				v = self.choose(env, "rec")
				e = v and f"{v}.{r.choice(['x', 'y'])}"
			else:
				v = self.choose(env, "rs")
				e = v and f"{self.elem(env, v)}.x"
			if v and (self.unchanged(env, v) or self.bad(0.2)):
				return e, v
		return "\"lit {flag}\"", None

	def elem(self, env, v):
		return f"(try {v}.get(flag as ElementIndex) otherwise panic(\"e\"))"

	def start(self, env):
		r = self.r
		c = r.choice(["one", "two", "two", "three", "three", "rec", "count", "grow", "rename", "later", "field", "elems"])
		reads, writes = set(), set()
		if c in ("one", "two", "three"):
			args = [self.string(env) for _ in range({"one": 1, "two": 2, "three": 3}[c])]
			reads |= {v for _, v in args if v}
			names = ["", "b: ", "c: "]
			call = f"{c}(" + ", ".join(names[i] + a for i, (a, _) in enumerate(args)) + ")"
		elif c == "rec":
			v = self.choose(env, "rec")
			if not v or not (self.unchanged(env, v) or self.bad()):
				return None
			reads.add(v)
			call = f"rec({v})"
		elif c in ("count", "field", "grow"):
			v = self.choose(env, "arr")
			fv = self.choose(env, "rec")
			if fv and (c == "field" or not v or r.random() < 0.4):
				v, e = fv, f"{fv}.items"
			elif v:
				e = v
			else:
				return None
			if c == "grow":
				if not (self.free(env, v) or self.bad()):
					return None
				writes.add(v)
				call = f"grow({e})"
			else:
				if not (self.unchanged(env, v) or self.bad()):
					return None
				reads.add(v)
				call = f"count({e})"
		elif c == "rename":
			v = self.choose(env, "rec")
			a, av = self.string(env)
			if not v or av == v or not (self.free(env, v) or self.bad()):
				return None
			writes.add(v)
			if av:
				reads.add(av)
			call = f"rename({v}, to: {a})"
		elif c == "elems":
			v = self.choose(env, "rs")
			if not v or not (self.unchanged(env, v) or self.bad()):
				return None
			reads.add(v)
			call = f"rec({self.elem(env, v)})"
		else:
			call = f"later({r.randrange(9)})"
		return call, (reads, writes)

	def awaits(self, env, p):
		env["lent"].pop(p, None)
		if r_ := (self.r.random() < 0.15):
			return f"{p}.cancel()"
		return f"print(\"{{await {p}}}\")"

	def stmt(self, env, depth, loop):
		r = self.r
		c = r.choice(["str", "rec", "arr", "rs", "start", "start", "start", "start", "start", "start", "await", "await", "await",
			"write", "write", "write", "write", "read", "movep", "now", "keep", "if", "if", "match", "while", "for", "forel", "exit"])
		if c in ("str", "rec", "arr", "rs"):
			n = self.fresh(c[0] if c != "rs" else "z")
			env["vars"].append((n, c))
			if c == "str":
				return [f"var {n} = \"item {{flag}} and more text\"", f"{n} = \"{{{n}}} again\""]
			if c == "rec":
				return [f"var {n} = R.make(\"rec {{flag}}\")", f"{n}.y = \"set {{flag}}\""]
			if c == "arr":
				return [f"var {n} = Names.create(0)", f"{n}.push(\"a {{flag}}\")"]
			return [f"var {n} = Rs.create(0)", f"{n}.push(R.make(\"el {{flag}}\"))"]
		if c == "start":
			got = self.start(env)
			if not got:
				return []
			p = self.fresh("p")
			env["lent"][p] = got[1]
			env["own"].append(p)
			return [f"let {p} = async {got[0]}"]
		if c == "now":
			got = self.start(env)
			if not got:
				return []
			n = self.fresh("m")
			return [f"let {n} = await async {got[0]}", f"print(\"{{{n}}}\")"]
		if c == "await":
			pool = [p for p in env["lent"] if (p in env["own"] and not (loop and p in loop["outer"])) or self.bad(0.1)]
			if not pool:
				if env["done"] and self.bad():
					return [f"print(\"{{await {r.choice(env['done'])}}}\")"]
				return []
			p = r.choice(pool)
			env["done"].append(p)
			return [self.awaits(env, p)]
		if c == "write":
			kind = r.choice(["str", "str", "rec", "rec", "arr", "rs"])
			v = self.choose(env, kind)
			if not v or not (self.free(env, v) or self.bad(0.6)):
				return []
			opts = {
				"str": [f"{v} = \"new {{flag}}\"", f"take({v})", f"let {self.fresh('m')} = {v}"],
				"rec": [f"{v}.x = \"nx {{flag}}\"", f"{v}.y = \"ny {{flag}}\"", f"{v}.items.push(\"q\")", f"{v} = R.make(\"z\")", f"eat({v})", f"{v}.x = \"t{{rename({v}, to: ra.y)}}\"", f"take({v}.x)"],
				"arr": [f"{v}.push(\"y\")", f"{v}.clear()", f"print(\"{{grow({v})}}\")", f"{v} = Names.create(0)"],
				"rs": [f"{v}.push(R.make(\"n\"))", f"{v}.clear()", f"try {v}.set(0, value: R.make(\"s\")) otherwise ignore"],
			}[kind]
			s = r.choice(opts)
			if s.startswith(("take(" + v + ")", "eat(", "let ")) and not self.bad(0.2):
				if loop:
					return []
				env["vars"].remove((v, kind))
			return [s]
		if c == "read":
			v = self.choose(env, "str") or self.choose(env, "rec")
			if not v or not (self.unchanged(env, v) or self.bad(0.6)):
				return []
			return [f"print({v})" if v.startswith("s") else f"print({v}.x)"]
		if c == "movep":
			pool = list(env["lent"])
			if not pool or not self.bad(0.6):
				return []
			p = r.choice(pool)
			n = self.fresh("n")
			env["lent"][n] = env["lent"].pop(p)
			env["own"].append(n)
			return [r.choice([f"let {n} = {p}", f"var {n} = {p}"])]
		if c == "keep":
			if not self.bad(0.3) or not env["lent"]:
				return []
			p = r.choice(list(env["lent"]))
			n = self.fresh("k")
			return [r.choice([f"var {n} = Array.create(0)", f"print(\"{{{p}}}\")", f"let {n} = function() gives await {p}"]) if r.random() < 0.6 else f"return await {p}"]
		if depth >= 3:
			return []
		if c == "exit":
			if depth == 0:
				return []
			e = self.copy(env)
			out = self.endall(e, list(e["lent"]) if not loop else [p for p in e["lent"] if p not in loop["outer"]])
			if loop and r.random() < 0.5:
				return out + [f"{r.choice(['break', 'continue'])} '{loop['label']}'", "STOP"]
			out = self.endall(e, list(e["lent"]))
			return out + [r.choice(["return 1", "throw Bad.failed"]), "STOP"]
		if c == "if":
			a, b = self.fresh("l"), self.fresh("l")
			one, two = self.copy(env), self.copy(env)
			x, dx = self.block(one, depth + 1, loop, 1 + r.randrange(4))
			y, dy = self.block(two, depth + 1, loop, r.randrange(4)) if r.random() < 0.6 else ([], False)
			if not dx:
				x += self.endall(one, [p for p in one["lent"] if p not in env["lent"]])
			if not dy:
				y += self.endall(two, [p for p in two["lent"] if p not in env["lent"]])
			if not dx and not dy:
				y += self.endall(two, [p for p in env["lent"] if p not in one["lent"]])
				x += self.endall(one, [p for p in env["lent"] if p not in two["lent"]])
			for p in list(env["lent"]):
				if (not dx and p not in one["lent"]) or (not dy and p not in two["lent"]):
					if not self.bad(0.4):
						env["lent"].pop(p)
						env["done"].append(p)
			if not self.bad():
				env["vars"] = [v for v in env["vars"] if (dx or v in one["vars"] or v not in env["vars"]) and (dy or not y or v in two["vars"])]
			out = [f"if flag > {r.randrange(9)} '{a}'"] + ["\t" + s for s in x or ["print(\"-\")"]]
			if y:
				out += [f"end '{a}' else '{b}'"] + ["\t" + s for s in y] + [f"end '{b}'"]
			else:
				out += [f"end '{a}'"]
			if dx and dy and y:
				out.append("STOP")
			return out
		if c == "match":
			lab = self.fresh("k")
			pool = [p for p in env["lent"] if p in env["own"] and not (loop and p in loop["outer"] and not self.bad())]
			arms = []
			if pool and r.random() < 0.6:
				p = r.choice(pool)
				for m in ("one", "two", "three"):
					arms.append(f"{m} then print(\"{{await {p}}}\")" if not self.bad(0.25) else f"{m} then print(\"{m}\")")
				env["lent"].pop(p)
				env["done"].append(p)
			else:
				v = self.choose(env, "str")
				for m in ("one", "two", "three"):
					ok = v and (self.free(env, v) or self.bad(0.4))
					arms.append(f"{m} then {v} = \"arm {{flag}}\"" if ok and r.random() < 0.5 else f"{m} then print(\"{m}\")")
			return [f"match mode '{lab}'"] + ["\t" + a for a in arms] + [f"end '{lab}'"]
		lab = self.fresh("w")
		inner = self.copy(env)
		sub = {"label": lab, "outer": set(env["lent"])}
		if c == "forel":
			v = self.choose(env, "rs") or self.choose(env, "arr")
			if not v:
				return []
			e = "e" + lab
			p = self.fresh("p")
			arg = f"{e}.x" if v.startswith("z") else e
			inner["lent"][p] = ({v}, set())
			inner["own"].append(p)
			first = [f"let {p} = async one({arg})"]
			head = f"for {e} in {v} '{lab}'"
		else:
			first = []
			head = f"while flag > {r.randrange(9)} '{lab}'" if c == "while" else f"for i{lab} in 0 upto {r.randrange(1, 4)} '{lab}'"
		body, dead = self.block(inner, depth + 1, sub, 1 + r.randrange(5))
		if not dead:
			body += self.endall(inner, [p for p in inner["lent"] if p not in env["lent"]])
		return [head] + ["\t" + s for s in first + body or ["print(\"-\")"]] + [f"end '{lab}'"]

	def copy(self, env):
		return {"vars": list(env["vars"]), "lent": dict(env["lent"]), "own": list(env["own"]), "done": list(env["done"])}

	def endall(self, env, ps):
		return [self.awaits(env, p) for p in ps if not self.bad(0.05)]

	def block(self, env, depth, loop, n):
		out = []
		for _ in range(n):
			l = self.stmt(env, depth, loop)
			if l and l[-1] == "STOP":
				return out + l[:-1], True
			out += l
		return out, False

	def function(self, name):
		env = {"vars": [], "lent": {}, "own": [], "done": []}
		pre = []
		for kind, n in (("str", "sa"), ("str", "sb"), ("rec", "ra"), ("arr", "aa"), ("rs", "za")):
			env["vars"].append((n, kind))
			pre += {"str": [f"var {n} = \"base {{flag}} and more text\"", f"{n} = \"{{{n}}}.\""], "rec": [f"var {n} = R.make(\"rr\")", f"{n}.y = \"s\""], "arr": [f"var {n} = Names.create(0)", f"{n}.push(\"a\")"], "rs": [f"var {n} = Rs.create(0)", f"{n}.push(R.make(\"b\"))"]}[kind]
		body, dead = self.block(env, 0, None, 6 + self.r.randrange(28))
		if not dead:
			body += self.endall(env, list(env["lent"])) + ["print(\"end\")", "return 0"]
		return [f"function {name}(flag Num, mode Mode) returns Num throws Bad"] + ["\t" + x for x in pre + body] + [f"end '{name}'", ""]

	def program(self):
		lines = HEAD.split("\n")
		names = [f"f{i}" for i in range(1 + self.r.randrange(3))]
		for n in names:
			lines += self.function(n)
		lines += ["function main() returns ExitCode"]
		for n in names:
			lines.append(f"\tprint(\"{{try {n}(2, mode: Mode.one) otherwise 7}}\")")
		lines += ["\treturn 0", "end 'main'", ""]
		return "\n".join(lines)


h.Gen = Gen

if __name__ == "__main__":
	lo, hi, irs = map(int, sys.argv[1:4])
	with ThreadPoolExecutor(8) as ex:
		got = list(ex.map(h.one, [(s, i < irs * 3) for i, s in enumerate(range(lo, hi))]))
	differ = [(g["seed"], g["differ"]) for g in got if g["differ"]]
	wrong = [(g["seed"], g["wrong"]) for g in got if g["wrong"]]
	codes = {}
	for g in got:
		for c in set(g["codes"]):
			codes[c] = codes.get(c, 0) + 1
	print("programs", len(got), "differ", len(differ), differ[:10], "panics", wrong[:5])
	print("with errors", sum(g["errorful"] for g in got), "clean after strip", sum(g["clean"] for g in got), "ir compared", sum(g["ir"] for g in got))
	print(sorted(codes.items(), key=lambda x: -x[1]))
