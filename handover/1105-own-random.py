"""Random programs for the ownership pass, weighted to coroutines that borrow: `check` of the old compiler and of the new
one say the same, line for line and in the same order, and what both compile gives the same IR. args: lo hi irs

A copy of 1079-own-random.py with more kinds of lend: a field, a view's array, an array to be changed, several places at
once, the read of a lazy argument, one local to several coroutines, and writes of what may be lent."""
import os
import random
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

S = "SCRATCH"
TREE = S + "/w1105"
OLD = TREE + "/temp/1105/maxon-old"
NEW = TREE + "/temp/1105/maxon-new"
WORK = S + "/1105-work/rand"
ENV = dict(os.environ, TMPDIR="/private/tmp/claude-502", MAXON_RUN_CACHE_ROOT="off")

HEAD = """typealias Count = int(0 to 1000000)

typealias Names = Array with String

union Failure implements Error
	broke

	function message() returns String
		return "broke"
	end 'message'
end 'Failure'

union Shape
	dot
	named(name String)
end 'Shape'

type Pair
	export var left as String
	export var right as String

	static function make(consumes left String, consumes right String) returns Pair
		return Pair{left: left, right: right}
	end 'make'
end 'Pair'

type Txn
	var id as Count

	static function begin() returns Txn
		return Txn{id: 1}
	end 'begin'

	function commit(destructs self)
		print("commit{id}")
	end 'commit'

	function peek() returns Count
		return id
	end 'peek'
end 'Txn'

function anyIndex(x Count) returns ElementIndex\n	return x as ElementIndex\nend 'anyIndex'\n\nfunction take(consumes s String)
	print(s)
end 'take'

function work(s String) returns Count
	return 1 if s.isEmpty() else 2
end 'work'

function two(a String, b String) returns Count
	return work(a) if b.isEmpty() else work(b)
end 'two'

function three(a String, b String, c String) returns Count
	return two(a, b: b) if c.isEmpty() else work(c)
end 'three'

function grow(mutates list Names) returns Count
	list.push("grown")
	return 1
end 'grow'

function held(list Names) returns Count
	return 1 if list.isEmpty() else 2
end 'held'

function both(mutates list Names, s String) returns Count
	list.push(s.clone())
	return 1
end 'both'

function whole(p Pair) returns Count
	return work(p.left)
end 'whole'

function perhaps(flag Count, lazy s String) returns Count
	return work(s) if flag > 2 else 0
end 'perhaps'

function pick(list Names) returns borrowed String
	for x in list 'each'
		return x
	end 'each'
	panic("empty")
end 'pick'

typealias Thunk = function() returns String

function run(f Thunk) returns Count
	return work(f())
end 'run'

function risky(flag Count) returns Count throws Failure
	if flag > 2 'bad'
		throw Failure.broke
	end 'bad'
	return flag
end 'risky'
"""


class Gen:
    def __init__(self, seed):
        self.r = random.Random(seed)
        self.n = 0
        # The chance of a statement that a correct program would not write.
        self.wild = self.r.choice([0.0, 0.0, 0.03, 0.1, 0.3])

    def name(self, k):
        self.n += 1
        return f"{k}{self.n}"

    def wilds(self):
        return self.r.random() < self.wild

    def cond(self):
        return f"flag {self.r.choice(['>', '<', '==', '!='])} {self.r.randint(0, 4)}"

    # env: name -> dict of kind, live, depth, var, lent, src
    def add(self, env, name, kind, depth, var=False, src=None):
        env[name] = {"kind": kind, "live": True, "depth": depth, "var": var, "lent": False, "src": src}

    def pick(self, env, kind, test=lambda v: True, live=True):
        names = [k for k, v in env.items()
                 if v["kind"] == kind and ((v["live"] == live and test(v)) or self.wilds())]
        return self.r.choice(names) if names else None

    # An async call that borrows from env, and what it borrows; None where env has nothing for the one drawn.
    def call(self, env):
        r = self.r
        k = r.choice(["work", "work", "work", "two", "three", "grow", "held", "both", "field", "whole", "view", "perhaps", "pick", "run"])
        kinds = {"work": ["str"], "two": ["str", "str"], "three": ["str", "str", "str"], "grow": ["arr"],
                 "held": ["arr"], "both": ["arr", "str"], "field": ["field"], "whole": ["pair"], "view": ["view"],
                 "perhaps": ["str"], "pick": ["arr"], "run": ["str"]}[k]
        given = [self.pick(env, kind) for kind in kinds]
        if None in given:
            return None
        for name in given:
            env[name]["lent"] = True
            if env[name]["src"]:
                env[env[name]["src"]]["lent"] = True
        if k in ("work", "field", "view"):
            return f"work({given[0]})"
        if k == "two":
            return f"two({given[0]}, b: {given[1]})"
        if k == "three":
            return f"three({given[0]}, b: {given[1]}, c: {given[2]})"
        if k == "both":
            return f"both({given[0]}, s: {given[1]})"
        if k == "run":
            return f"run(function() gives \"<{{{given[0]}}}>\")"
        if k == "perhaps":
            return f"perhaps(flag, s: {given[0]})"
        return f"{k}({given[0]})"

    def declare(self, env, ind, depth):
        r = self.r
        k = r.choice(["str", "str", "str", "pair", "txn", "shape", "arr", "arr", "view"] + ["promise"] * 6)
        v = self.name(k[0])
        pad = "\t" * ind
        if k == "str":
            word = r.choice(["let", "var"])
            self.add(env, v, "str", depth, word == "var")
            return f"{pad}{word} {v} = \"{v} {{flag}}\"\n"
        if k == "pair":
            self.add(env, v, "pair", depth, True)
            self.add(env, v + ".left", "field", depth, True)
            self.add(env, v + ".right", "field", depth, True)
            return f"{pad}var {v} = Pair.make(\"l{{flag}}\", right: \"r{{flag}}\")\n"
        if k == "txn":
            word = r.choice(["let", "var"])
            self.add(env, v, "txn", depth, word == "var")
            return f"{pad}{word} {v} = Txn.begin()\n"
        if k == "shape":
            self.add(env, v, "shape", depth)
            return f"{pad}let {v} = Shape.named(\"{v} {{flag}}\")\n"
        if k == "arr":
            self.add(env, v, "arr", depth, True)
            return f"{pad}var {v} = Names.create(0)\n{pad}{v}.push(\"{v} {{flag}}\")\n"
        if k == "view":
            src = self.pick(env, "arr")
            if src is None:
                return self.declare(env, ind, depth)
            self.add(env, v, "view", depth, True, src)
            env[src]["lent"] = True
            return f"{pad}var {v} = try {src}.get(anyIndex(flag)) otherwise \"none {{flag}}\"\n"
        call = self.call(env)
        if call is None:
            return self.declare(env, ind, depth)
        self.add(env, v, "promise", depth)
        return f"{pad}let {v} = async {call}\n"

    # What must be ended of env, from the depth from on, before an exit.
    def ends(self, env, pad, since):
        out = []
        for name, v in env.items():
            if v["live"] and v["depth"] >= since and not self.wilds():
                if v["kind"] == "txn":
                    out.append(f"{pad}{name}.commit()\n")
                elif v["kind"] == "promise":
                    out.append(f"{pad}print(\"{{await {name}}}\")\n")
        return "".join(out)

    def exit(self, env, pad, loop):
        r = self.r
        if loop and r.random() < 0.6:
            lab, since = r.choice(loop)
            return self.ends(env, pad, since) + f"{pad}{r.choice(['break', 'continue'])} '{lab}'\n"
        return self.ends(env, pad, 0) + r.choice([f"{pad}return 1\n", f"{pad}throw Failure.broke\n"])

    # A write, a move or a growth of something that may be lent: refused while it is.
    def change(self, env, pad):
        r = self.r
        kind = r.choice(["str", "arr", "field", "pair"])
        v = self.pick(env, kind, lambda v: v["lent"] and (v["var"] or kind == "str"))
        if v is None:
            return None
        if kind == "arr":
            return f"{pad}{v}.push(\"more {{flag}}\")\n"
        if kind == "field":
            return f"{pad}{v} = \"over {{flag}}\"\n"
        if kind == "pair":
            return f"{pad}{v} = Pair.make(\"n{{flag}}\", right: \"m{{flag}}\")\n"
        if env[v]["var"]:
            return f"{pad}{v} = \"over {{flag}}\"\n"
        env[v]["live"] = False
        return f"{pad}take({v})\n"

    def simple(self, env, ind, depth, loop):
        r = self.r
        pad = "\t" * ind
        k = r.choice(["decl", "decl", "take", "use", "use", "use", "end", "field", "closure", "assign", "drain", "await",
                      "await", "await", "view", "exit", "try", "change", "change", "inline", "start", "start"])
        free = lambda v: not v["lent"]
        here = lambda v: v["depth"] == depth
        if k == "change":
            s = self.change(env, pad)
            if s:
                return s
        if k == "inline":
            call = self.call(env)
            if call:
                return f"{pad}print(\"{{await async {call}}}\")\n"
        if k == "start":
            call = self.call(env)
            if call:
                p = self.name("p")
                self.add(env, p, "promise", depth)
                return f"{pad}let {p} = async {call}\n"
        if k == "take":
            v = self.pick(env, "str", free)
            if v:
                env[v]["live"] = False
                return f"{pad}take({v})\n"
        if k == "use":
            kind = r.choice(["str", "str", "pair", "txn", "shape", "arr", "view", "field"])
            v = self.pick(env, kind)
            if v:
                if kind in ("str", "field", "view"):
                    return f"{pad}print({v})\n"
                if kind == "txn":
                    return f"{pad}print(\"{{{v}.peek()}}\")\n"
                if kind == "arr":
                    return f"{pad}print(\"{{{v}.count()}}\")\n"
                if kind == "pair":
                    return f"{pad}print({v}.{r.choice(['left', 'right'])})\n"
                return f"{pad}print({v}.name)\n"
        if k == "end":
            v = self.pick(env, "txn", here)
            if v:
                env[v]["live"] = False
                return f"{pad}{v}.commit()\n"
        if k == "field":
            v = self.pick(env, "field")
            if v:
                if r.random() < 0.6:
                    env[v]["live"] = False
                    return f"{pad}take({v})\n"
                env[v]["live"] = True
                return f"{pad}{v} = \"again {{flag}}\"\n"
        if k == "closure":
            kind = r.choice(["str", "str", "txn", "arr"])
            v = self.pick(env, kind, lambda v: free(v) and (here(v) or v["kind"] == "str"))
            if v:
                c = self.name("c")
                body = {"str": f"\"<{{{v}}}>\"", "txn": f"\"{{{v}.peek()}}\"", "arr": f"\"{{{v}.count()}}\""}[kind]
                if kind != "str":
                    env[v]["live"] = False
                return f"{pad}let {c} = function() gives {body}\n{pad}print({c}())\n"
        if k == "assign":
            v = self.pick(env, "str", lambda v: v["var"] and free(v), live=r.random() < 0.5)
            if v:
                env[v]["live"] = True
                return f"{pad}{v} = \"new {{flag}}\"\n"
            v = self.pick(env, "txn", lambda v: v["var"], live=False)
            if v:
                env[v]["live"] = True
                return f"{pad}{v} = Txn.begin()\n"
        if k == "drain":
            v = self.pick(env, "arr", free)
            if v:
                w = self.name("w")
                return f"{pad}for {w} in {v}.drain() 'd{w}'\n{pad}\ttake({w})\n{pad}end 'd{w}'\n"
        if k == "await":
            v = self.pick(env, "promise", here)
            if v:
                env[v]["live"] = False
                return f"{pad}print(\"{{await {v}}}\")\n"
        if k == "view":
            v = self.pick(env, "view", lambda v: here(v) or self.r.random() < 0.5)
            if v:
                if not here(env[v]):
                    return f"{pad}{v} = try {env[v]['src']}.get(anyIndex(flag)) otherwise \"else\"\n"
                return f"{pad}{v} = try {env[v]['src']}.get(anyIndex(flag)) otherwise \"else {{flag}}\"\n"
        if k == "exit" and depth > 0 and r.random() < 0.6:
            return self.exit(env, pad, loop)
        if k == "try":
            v = self.pick(env, "str")
            if v:
                t = self.name("t")
                return (f"{pad}let {t} = try risky(flag) otherwise (e) 'h{t}'\n{pad}\tprint(e.message())\n"
                        f"{pad}\tprint({v})\n" + self.ends(env, pad + "\t", 0) +
                        f"{pad}\treturn 2\n{pad}end 'h{t}'\n{pad}print(\"{{{t}}}\")\n")
        return self.declare(env, ind, depth)

    # One statement of a match arm.
    def arm(self, env, depth, loop, bound):
        r = self.r
        k = r.choice(["take", "use", "bound", "bound", "exit"])
        if k == "take":
            v = self.pick(env, "str", lambda v: not v["lent"])
            if v:
                env[v]["live"] = False
                return f"take({v})"
        if k == "use":
            v = self.pick(env, "str")
            if v:
                return f"print({v})"
        if k == "exit" and loop and r.random() < 0.3:
            return f"{r.choice(['break', 'continue'])} '{r.choice(loop)[0]}'"
        if k == "exit" and r.random() < 0.3 and self.ends(env, "", 0) == "":
            return "return 3"
        return f"print({bound})"

    # A block of statements and the constructs that branch; what it declares ends with it.
    def block(self, env, ind, depth, budget, loop):
        r = self.r
        pad = "\t" * ind
        inner = {k: dict(v) for k, v in env.items()}
        out = []
        stopped = False
        for _ in range(r.randint(1, budget)):
            k = r.choice(["s"] * 7 + ["if", "if", "ifelse", "loop", "loop", "match", "iftry", "forin", "forin"])
            if k == "s" or depth >= 3:
                s = self.simple(inner, ind, depth, loop)
                out.append(s)
                last = s.rstrip("\n").split("\n")[-1]
                if last.startswith((f"{pad}return", f"{pad}throw", f"{pad}break", f"{pad}continue")):
                    stopped = True
                    break
                continue
            lab = self.name("b")
            if k in ("if", "ifelse") and r.random() < 0.4:
                p = self.pick(inner, "promise")
                if p:
                    other = self.name("e")
                    end = f"{pad}\t{p}.cancel()\n" if r.random() < 0.4 else f"{pad}\tprint(\"{{await {p}}}\")\n"
                    second = self.block(inner, ind + 1, depth + 1, 3, loop)
                    out.append(f"{pad}if {self.cond()} '{lab}'\n{end}{pad}end '{lab}' else '{other}'\n{second}"
                               f"{pad}\tprint(\"{{await {p}}}\")\n{pad}end '{other}'\n")
                    inner[p]["live"] = False
                    continue
            if k == "forin":
                v = self.pick(inner, "arr")
                if v is None:
                    out.append(self.declare(inner, ind, depth))
                    continue
                w = self.name("w")
                self.add(inner, w, "str", depth + 1)
                inner[w]["lent"] = True
                inner[v]["lent"] = True
                body = self.block(inner, ind + 1, depth + 1, 4, loop + [(lab, depth + 1)])
                out.append(f"{pad}for {w} in {v} '{lab}'\n{pad}\tprint({w})\n{body}{pad}end '{lab}'\n")
                del inner[w]
            elif k == "if":
                out.append(f"{pad}if {self.cond()} '{lab}'\n{self.block(inner, ind + 1, depth + 1, 4, loop)}{pad}end '{lab}'\n")
            elif k == "ifelse":
                other = self.name("e")
                out.append(f"{pad}if {self.cond()} '{lab}'\n{self.block(inner, ind + 1, depth + 1, 4, loop)}{pad}end '{lab}' else '{other}'\n"
                           f"{self.block(inner, ind + 1, depth + 1, 4, loop)}{pad}end '{other}'\n")
            elif k == "loop":
                i = self.name("i")
                out.append(f"{pad}for {i} in 0 upto flag '{lab}'\n{pad}\tprint(\"{{{i}}}\")\n"
                           f"{self.block(inner, ind + 1, depth + 1, 4, loop + [(lab, depth + 1)])}{pad}end '{lab}'\n")
            elif k == "match":
                v = self.pick(inner, "shape")
                if v is None:
                    out.append(self.declare(inner, ind, depth))
                    continue
                consumes = r.random() < 0.3
                bound = self.name("m")
                first = f"take({bound})" if consumes else self.arm(inner, depth, loop, bound)
                second = self.arm(inner, depth, loop, f"\"dot\"")
                out.append(f"{pad}match {'consumes ' if consumes else ''}{v} '{lab}'\n{pad}\tnamed({bound}) then {first}\n"
                           f"{pad}\tdot then {second}\n{pad}end '{lab}'\n")
                if consumes:
                    inner[v]["live"] = False
            else:
                t = self.name("t")
                out.append(f"{pad}if let {t} = try risky(flag) '{lab}'\n{pad}\tprint(\"{{{t}}}\")\n"
                           f"{self.block(inner, ind + 1, depth + 1, 3, loop)}{pad}end '{lab}'\n")
        ends = ""
        if not stopped:
            ends = self.ends(inner, pad, depth) if depth > 0 else ""
        # What the block moved of what was declared before it stays moved for the most part.
        for name, v in env.items():
            if not inner[name]["live"] and not self.wilds():
                v["live"] = False
            v["lent"] = v["lent"] or inner[name]["lent"]
        if depth == 0:
            env.clear()
            env.update(inner)
        self.stopped = stopped
        return "".join(out) + ends

    def program(self):
        funcs = []
        for f in range(self.r.randint(1, 2)):
            env = {}
            body = "".join(self.declare(env, 1, 0) for _ in range(self.r.randint(3, 10)))
            body += self.block(env, 1, 0, 14, [])
            if not self.stopped:
                body += self.ends(env, "\t", 0) + "\treturn 0\n"
            funcs.append(f"function f{f}(flag Count) returns Count throws Failure\n{body}end 'f{f}'\n")
        calls = "".join(f"\ttry f{i}(3) otherwise 'n{i}'\n\t\tprint(\"x\")\n\tend 'n{i}'\n" for i in range(len(funcs)))
        return HEAD + "\n" + "\n".join(funcs) + f"\nfunction main() returns ExitCode\n{calls}\treturn 0\nend 'main'\n"


def emptied(line):
    """A match arm with a statement that names nothing of the function."""
    head = line.split(" then ")[0]
    bound = re.match(r"\s*named\((\w+)\)", head)
    return head + (f" then print({bound.group(1)})" if bound else " then print(0)")


def run(compiler, args):
    p = subprocess.run([compiler] + args, env=ENV, stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=120)
    return p.returncode, (p.stdout + p.stderr).splitlines()


ERR = re.compile(r"^error E\d+: .*?:(\d+):\d+:")


def one(job):
    seed, want_ir = job
    d = f"{WORK}/p{seed}"
    os.makedirs(d, exist_ok=True)
    path = f"{d}/p.maxon"
    src = Gen(seed).program()
    borrows = "async " in src[len(HEAD):]
    rounds = []
    for _ in range(40):
        with open(path, "w") as f:
            f.write(src)
        old = run(OLD, ["check", path])
        new = run(NEW, ["check", path])
        if old != new:
            with open(f"{d}/differs.txt", "w") as f:
                f.write(f"OLD {old[0]}\n" + "\n".join(old[1]) + f"\nNEW {new[0]}\n" + "\n".join(new[1]) + "\n")
            return seed, "DIFFERS", rounds, borrows
        codes = [re.match(r"^error (E\d+)", line).group(1) for line in old[1] if ERR.match(line)]
        rounds.append((old[0], codes))
        if old[0] == 0:
            break
        if old[0] != 1:
            return seed, f"crash {old[0]}", rounds, borrows
        lines = src.split("\n")
        changed = False
        movable = lambda s: s and not s.endswith("'") and not s.startswith(("function", "return"))
        for line in old[1]:
            m = ERR.match(line)
            if not m or int(m.group(1)) > len(lines):
                continue
            at = int(m.group(1)) - 1
            if "E3082" in line and at > 0 and not lines[at - 1].strip():
                lines[at - 1] = "\t" * (len(lines[at]) - len(lines[at].lstrip("\t")) + 1) + "print(\"empty\")"
                changed = True
                continue
            s = lines[at].strip()
            if s.startswith(("named(", "dot then")) and lines[at] != emptied(lines[at]):
                lines[at] = emptied(lines[at])
                changed = True
                continue
            if s.startswith(("named(", "dot then")):
                head = next(i for i in range(at, -1, -1) if lines[i].strip().startswith("match "))
                plain = re.sub(r"match (consumes )?[\w.]+ '", "match Shape.dot '", lines[head])
                changed = changed or plain != lines[head]
                lines[head] = plain
                continue
            declared = re.match(r"(?:let|var) (\w+) =", s)
            said = re.search(r"'([a-z]\d+)'", line.split(": ", 2)[-1])
            # An exit, an end or a declaration is at fault for a name, so every line of that name goes.
            name = declared.group(1) if declared else None if movable(s) else said.group(1) if said else None
            if name:
                for i, other in enumerate(lines):
                    o = other.strip()
                    if re.search(rf"\b{name}\b", o):
                        if o.startswith(("named(", "dot then")):
                            lines[i] = emptied(other)
                            changed = changed or lines[i] != other
                            continue
                        if re.match(rf"match (consumes )?{name} ", o):
                            lines[i] = re.sub(rf"match (consumes )?{name} ", "match Shape.dot ", other)
                            changed = True
                            continue
                        if re.match(rf"for \w+ in {name}(\.drain\(\))? ", o):
                            lines[i] = re.sub(rf" in {name}(\.drain\(\))? ", " in 0 upto flag ", other)
                            changed = True
                            continue
                    if movable(o) and re.search(rf"\b{name}\b", o):
                        lines[i] = ""
                        changed = True
            elif movable(s):
                lines[int(m.group(1)) - 1] = ""
                changed = True
        if not changed:
            return seed, "unclean", rounds, borrows
        src = "\n".join(lines)
    else:
        return seed, "unclean", rounds, borrows
    if not want_ir:
        return seed, "clean", rounds, borrows
    irs = []
    for tag, compiler in (("old", OLD), ("new", NEW)):
        out = f"{d}/{tag}"
        p = subprocess.run([compiler, "build", "--emit-ir", "--no-debug-info", f"--output={out}", path], env=ENV,
                           stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=300)
        if p.returncode != 0 or not os.path.exists(out + ".ir"):
            return seed, f"build {tag} {p.returncode}", rounds, borrows
        with open(out + ".ir", "rb") as f:
            irs.append(f.read())
        os.remove(out)
    verdict = "same-ir" if irs[0] == irs[1] else "IR DIFFERS"
    if verdict == "same-ir" and "async " not in src[len(HEAD):]:
        verdict = "same-ir without async"
    return seed, verdict, rounds, borrows


def main():
    lo, hi, irs = (int(a) for a in sys.argv[1:4])
    jobs = [(seed, seed < lo + irs) for seed in range(lo, hi)]
    with ThreadPoolExecutor(6) as pool:
        results = list(pool.map(one, jobs))
    tally = {}
    wrong = 0
    borrowing = 0
    compared = 0
    codes = {}
    for seed, verdict, rounds, borrows in results:
        tally[verdict] = tally.get(verdict, 0) + 1
        borrowing += borrows
        compared += len(rounds)
        if rounds and rounds[0][0] != 0:
            wrong += 1
        for _, found in rounds:
            for c in found:
                codes[c] = codes.get(c, 0) + 1
        if verdict not in ("clean", "same-ir", "unclean", "same-ir without async"):
            print(seed, verdict)
    print("programs", len(results), "with async", borrowing, "sources compared", compared, "wrong at first", wrong, tally)
    print("codes", sorted(codes.items(), key=lambda kv: -kv[1]))


main()
