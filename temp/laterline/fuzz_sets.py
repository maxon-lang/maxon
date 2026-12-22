import random, subprocess, sys, json, os, collections, re
from concurrent.futures import ThreadPoolExecutor

ROOT = '/tmp/maxon-fuzz'
HEAD = '''typealias Counts = Array with Count

export type Point
	export var x as Count
	export var y as Count

	export static function make(x Count, y Count) returns Self
		return Self{x: x, y: y}
	end 'make'
end 'Point'

export type Wrap
	export var p as Point
	export var k as Count

	export static function make(x Count, y Count, k Count) returns Self
		return Self{p: Point.make(x, y: y), k: k}
	end 'make'
end 'Wrap'

function bump(mutates p Point)
	print("K901\\n")
	p.x = try p.x + 1 otherwise 0
	print("K902\\n")
end 'bump'

function shift(mutates w Wrap)
	print("K903\\n")
	w.p.y = try w.p.y + 3 otherwise 0
	w.k = w.p.x
	print("K904\\n")
end 'shift'

function nudge(mutates n Count)
	print("K905\\n")
	n = try n + 5 otherwise 0
	print("K906\\n")
end 'nudge'

function twice(mutates m Count)
	nudge(m)
	print("K907\\n")
	nudge(m)
end 'twice'

function rounded(mutates q Count)
	if q mod 2 == 0 'even'
		q = try q + 1 otherwise 0
		print("K908\\n")
	end 'even'
	print("K909\\n")
end 'rounded'

function climbed(mutates h Count)
	for _ in 0 upto 2 as Count 'steps'
		h = try h + 3 otherwise 0
		print("K910\\n")
	end 'steps'
end 'climbed'

function parted(whole Count, sets tens Count, sets ones Count)
	print("K911\\n")
	tens = whole / 10
	print("K912\\n")
	ones = whole mod 10
	print("K913\\n")
end 'parted'

function moved(mutates g Point, on bool)
	if on 'on'
		g = Point.make(g.y, y: g.x)
		print("K914\\n")
	end 'on'
	print("K915\\n")
end 'moved'

function outer(mutates o Point)
	nudge(o.x)
	print("K916\\n")
	bump(o)
end 'outer'

function given(seed Count, sets d Count)
	print("K920\\n")
	if seed mod 2 == 0 'even'
		d = 1
		print("K921\\n")
	end 'even'
	print("K922\\n")
	d = try seed + 2 otherwise 0
	print("K923\\n")
end 'given'

function madeP(seed Count, sets pt Point)
	print("K924\\n")
	pt = Point.make(seed, y: 1)
	print("K925\\n")
end 'madeP'

function named(seed Count, sets nm String)
	print("K926\\n")
	if seed mod 3 == 0 'third'
		nm = "t{seed}"
		print("K937\\n")
	end 'third'
	print("K938\\n")
	nm = "n{seed}"
	print("K927\\n")
end 'named'

function passedOn(seed Count, sets g Count)
	print("K928\\n")
	given(seed, d: g)
	print("K929\\n")
end 'passedOn'

function looped(seed Count, sets lo Count)
	print("K930\\n")
	for j in 0 upto 3 as Count 'l'
		if j == 1 'one'
			lo = seed
			print("K931\\n")
		end 'one'
		print("K932\\n")
	end 'l'
	lo = try seed + 1 otherwise 0
	print("K933\\n")
end 'looped'

function far(seed Count, sets fd Count, depth Count)
	print("K934\\n")
	if depth > 0 'deeper'
		far(seed, fd: fd, depth: depth - 1)
		print("K935\\n")
		return
	end 'deeper'
	fd = try seed + 3 otherwise 0
	print("K936\\n")
end 'far'

function replaced(mutates r Count, fresh Count)
	print("K917\\n")
	r = fresh
	print("K918\\n")
end 'replaced'

function peek(p Point, depth Count) returns Count
	if depth > 0 then return peek(p, depth: depth - 1)
	return p.x
end 'peek'

function deep(w Wrap, depth Count) returns Count
	if depth > 0 then return deep(w, depth: depth - 1)
	return w.k
end 'deep'

'''


class Gen:
    def __init__(s, seed):
        s.r = random.Random(seed)
        s.n = 0
        s.lab = 0
        s.mk = 0
        s.strings = []
        s.budget = s.r.randint(8, 24)

    def name(s, t):
        s.n += 1
        return t + 'v' + str(s.n)

    def label(s):
        s.lab += 1
        return 'b%d' % s.lab

    def pick(s, sc, t):
        c = [v for v in sc if v[1] == t]
        return s.r.choice(c)[0] if c else None

    def int_expr(s, sc):
        r = s.r
        c = r.random()
        iv = s.pick(sc, 'i')
        p = s.pick(sc, 'p')
        w = s.pick(sc, 'w')
        if c < .25 and iv:
            return ('var', iv)
        if c < .4 and iv:
            return ('add', ('var', iv), r.choice([1, 2, 7]))
        if c < .55 and p:
            return ('fld', p, r.choice(['x', 'y']))
        if c < .65 and p:
            return ('add', ('fld', p, r.choice(['x', 'y'])), r.choice([1, 2]))
        if c < .72 and w:
            return ('fld', w, r.choice(['p.x', 'p.y', 'k']))
        return ('int', r.choice([0, 1, 3, 7, 40]))

    def mark(s, sc):
        s.mk += 1
        k = s.r.choice([0, 0, 0, 1, 1, 2])
        vs = s.r.sample(sc, min(k, len(sc)))
        fields = {'i': [''], 'p': ['.x', '.y'], 'w': ['.p.x', '.p.y', '.k']}
        uses = []
        for v in vs:
            if v[1] != 'i' and s.r.random() < .2:
                uses.append(('call', v[0], v[1]))
            else:
                uses.append(('show', v[0] + s.r.choice(fields[v[1]])))
        return ('mark', s.mk, uses)

    def stmt(s, sc):
        r = s.r
        muts = [v for v in sc if v[2]]
        c = r.random()
        if c < .3 or not muts:
            t = r.choice('ippww')
            mut = r.random() < .65
            n = s.name(t)
            if t == 'i':
                st = ('let', n, mut, s.int_expr(sc))
            elif t == 'p':
                st = ('let', n, mut, ('point', s.int_expr(sc), s.int_expr(sc)))
            else:
                st = ('let', n, mut, ('wrap', s.int_expr(sc), s.int_expr(sc), s.int_expr(sc)))
            sc.append((n, t, mut))
            return st
        v = r.choice(muts)
        n, t = v[0], v[1]
        if r.random() < .5:
            place = n if t == 'i' else n + r.choice(['.x', '.y']) if t == 'p' else n + r.choice(['.p.x', '.p.y', '.k'])
            k = r.choice(['nudge', 'twice', 'rounded', 'climbed', 'replaced', 'parted', 'whole'])
            if k == 'replaced':
                return ('replaced', place, s.int_expr(sc))
            if k == 'parted':
                ints = [v[0] for v in muts if v[1] == 'i']
                if len(ints) > 1:
                    a, b = r.sample(ints, 2)
                    return ('parted', a, b, s.int_expr(sc))
                k = 'nudge'
            if k == 'whole':
                if t == 'i':
                    k = 'climbed'
                else:
                    at = n if t == 'p' else n + '.p'
                    if r.random() < .5:
                        return ('outer', at)
                    return ('moved', at, s.int_expr(sc))
            return (k, place)
        if t == 'i':
            return ('set', n, s.int_expr(sc))
        if t == 'p':
            k = r.random()
            if k < .5:
                return ('set', n + r.choice(['.x', '.y']), s.int_expr(sc))
            if k < .75:
                return ('bump', n)
            return ('set', n, ('point', s.int_expr(sc), s.int_expr(sc)))
        k = r.random()
        if k < .5:
            return ('set', n + r.choice(['.p.x', '.p.y', '.k']), s.int_expr(sc))
        if k < .65:
            return ('shift', n)
        if k < .8:
            return ('set', n + '.p', ('point', s.int_expr(sc), s.int_expr(sc)))
        return ('set', n, ('wrap', s.int_expr(sc), s.int_expr(sc), s.int_expr(sc)))

    def cond(s, sc):
        r = s.r
        iv = s.pick(sc, 'i')
        p = s.pick(sc, 'p')
        c = []
        if iv:
            c.append(('var', iv))
        if p:
            c.append(('fld', p, 'x'))
        if not c:
            return None
        return (r.choice(['gt', 'eq', 'even']), r.choice(c), r.choice([0, 1, 2, 10]))

    def unset(s, sc):
        r = s.r
        t = r.choice('iiips')
        n = s.name(t)
        out = [('unset', n, t)]
        if r.random() < .7:
            out.append(s.mark(sc))
        val = (lambda: ('text', s.int_expr(sc))) if t == 's' else (lambda: ('point', s.int_expr(sc), s.int_expr(sc))) if t == 'p' else (lambda: s.int_expr(sc))
        cond = s.cond(sc)
        if r.random() < .45 and cond:
            out.append(('if', cond, s.label(), [('set', n, val()), s.mark(sc)], None))
            out.append(s.mark(sc))
            out.append(('set', n, val()))
        else:
            k = {'i': ['given', 'passedOn', 'looped', 'far'], 'p': ['madeP'], 's': ['named']}[t]
            k = r.choice(k + ['set'])
            out.append(('set', n, val()) if k == 'set' else ('sets', k, n, s.int_expr(sc)))
        if t == 's':
            s.mk += 1
            out.append(('mark', s.mk, [('show', n)] if r.random() < .6 else []))
            s.strings.append(n)
        else:
            sc.append((n, t, True))
        out.append(s.mark(sc))
        return out

    def block(s, sc, depth, inloop, iters):
        r = s.r
        sc = list(sc)
        out = []
        if r.random() < .6:
            out.append(s.mark(sc))
        for _ in range(r.randint(2, 6)):
            if s.budget <= 0:
                break
            s.budget -= 1
            if r.random() < .3:
                out += s.unset(sc)
                continue
            c = r.random()
            if c < .65:
                out.append(s.stmt(sc))
                if r.random() < .6:
                    out.append(s.mark(sc))
            elif c < .78 and depth < 4:
                cond = s.cond(sc)
                l = s.label()
                a = s.block(sc, depth + 1, inloop, iters)
                b = s.block(sc, depth + 1, inloop, iters) if r.random() < .4 else None
                if inloop and r.random() < .35:
                    a.append((r.choice(['break', 'continue']),))
                out.append(('if', cond, l, a, b))
            elif depth < 3 and iters < 30:
                l = s.label()
                k = r.choice(['range', 'while', 'true', 'true'])
                n = r.randint(1, 5)
                i = s.name('i')
                if k == 'range':
                    out.append(('range', l, i, n, s.block(sc + [(i, 'i', False)], depth + 1, True, iters * 3)))
                elif k == 'while':
                    out.append(('let', i, True, ('int', 0)))
                    b = s.block(sc + [(i, 'i', False)], depth + 1, True, iters * 3)
                    out.append(('while', l, i, n, [('set', i, ('add', ('var', i), 1))] + b))
                    sc.append((i, 'i', False))
                else:
                    out.append(('let', i, True, ('int', 0)))
                    b = s.block(sc + [(i, 'i', False)], depth + 1, True, iters * 3)
                    brk = ('if', ('gt', ('var', i), n - 1), s.label(), [('break',)], None)
                    at = r.choice([1, len(b) + 1, r.randint(1, len(b) + 1)])
                    b = [('set', i, ('add', ('var', i), 1))] + b
                    # continue skips the test only after the counter moved
                    b.insert(min(at, len(b)), brk)
                    if has_continue(b[1:]):
                        b.remove(brk)
                        b.insert(1, brk)
                    out.append(('true', l, b))
                    sc.append((i, 'i', False))
        if r.random() < .6 or not out:
            out.append(s.mark(sc))
        return out


def has_continue(b):
    for st in b:
        if st[0] == 'continue':
            return True
        if st[0] == 'if' and (has_continue(st[3]) or has_continue(st[4] or [])):
            return True
    return False


def ex(e):
    k = e[0]
    if k == 'var':
        return e[1]
    if k == 'int':
        return '%d as Count' % e[1]
    if k == 'add':
        return 'try %s + %d otherwise 0' % (ex(e[1]), e[2])
    if k == 'fld':
        return e[1] + '.' + e[2]
    if k == 'text':
        return '"s{%s}"' % ex(e[1]) if e[1][0] == 'var' else '"s7"'
    if k == 'point':
        return 'Point.make(%s, y: %s)' % (ex(e[1]), ex(e[2]))
    return 'Wrap.make(%s, y: %s, k: %s)' % (ex(e[1]), ex(e[2]), ex(e[3]))


def par(t):
    return '(' + t + ')'


def cnd(c):
    if c is None:
        return 'loud'
    op, v, n = c
    if op == 'gt':
        return '%s > %d' % (ex(v), n)
    if op == 'eq':
        return '%s == %d' % (ex(v), n)
    return '%s mod 2 == 0' % ex(v)


def use(u):
    if u[0] == 'show':
        return '{%s}' % u[1]
    return '{%s(%s, depth: 1)}' % ('peek' if u[2] == 'p' else 'deep', u[1])


def emit(b, ind, out, marks):
    T = '\t' * ind
    for st in b:
        k = st[0]
        if k == 'mark':
            out.append(T + 'print("K%d %s\\n")' % (st[1], ' '.join(use(u) for u in st[2])))
            marks[st[1]] = len(out)
        elif k == 'let':
            out.append(T + ('var ' if st[2] else 'let ') + st[1] + ' = ' + ex(st[3]))
        elif k == 'set':
            out.append(T + st[1] + ' = ' + ex(st[2]))
        elif k in ('bump', 'shift', 'nudge', 'twice', 'rounded', 'climbed', 'outer'):
            out.append(T + '%s(%s)' % (k, st[1]))
        elif k == 'unset':
            out.append(T + 'var %s as %s' % (st[1], {'i': 'Count', 'p': 'Point', 's': 'String'}[st[2]]))
        elif k == 'sets':
            par1, extra = {'given': ('d', ''), 'passedOn': ('g', ''), 'looped': ('lo', ''), 'far': ('fd', ', depth: 1'), 'madeP': ('pt', ''), 'named': ('nm', '')}[st[1]]
            out.append(T + '%s(%s, %s: %s%s)' % (st[1], ex(st[3]), par1, st[2], extra))
        elif k == 'replaced':
            out.append(T + 'replaced(%s, fresh: %s)' % (st[1], ex(st[2])))
        elif k == 'moved':
            out.append(T + 'moved(%s, on: %s mod 2 == 0)' % (st[1], par(ex(st[2]))))
        elif k == 'parted':
            out.append(T + 'parted(%s, tens: %s, ones: %s)' % (ex(st[3]), st[1], st[2]))
        elif k in ('break', 'continue'):
            out.append(T + k)
        elif k == 'if':
            out.append(T + "if %s '%s'" % (cnd(st[1]), st[2]))
            emit(st[3], ind + 1, out, marks)
            if st[4]:
                out.append(T + "end '%s' else '%se'" % (st[2], st[2]))
                emit(st[4], ind + 1, out, marks)
                out.append(T + "end '%se'" % st[2])
            else:
                out.append(T + "end '%s'" % st[2])
        else:
            if k == 'range':
                out.append(T + "for %s in 0 upto %d as Count '%s'" % (st[2], st[3], st[1]))
                body = st[4]
            elif k == 'while':
                out.append(T + "while %s < %d '%s'" % (st[2], st[3], st[1]))
                body = st[4]
            else:
                out.append(T + "while true '%s'" % st[1])
                body = st[2]
            emit(body, ind + 1, out, marks)
            out.append(T + "end '%s'" % st[1])


def shown(t):
    return '"%s" (len=%d)' % (t, len(t))


class Brk(Exception):
    pass


class Cnt(Exception):
    pass


class Sim:
    def __init__(s):
        s.ev = []
        s.steps = 0

    def e(s, env, e):
        k = e[0]
        if k == 'var':
            return env[e[1]]
        if k == 'int':
            return e[1]
        if k == 'add':
            return s.e(env, e[1]) + e[2]
        if k == 'fld':
            v = env[e[1]]
            for f in e[2].split('.'):
                v = v[f]
            return v
        if k == 'text':
            return shown('s%d' % (s.e(env, e[1]) if e[1][0] == 'var' else 7))
        if k == 'point':
            return {'x': s.e(env, e[1]), 'y': s.e(env, e[2])}
        return {'p': {'x': s.e(env, e[1]), 'y': s.e(env, e[2])}, 'k': s.e(env, e[3])}

    def put(s, env, path, v):
        parts = path.split('.')
        if len(parts) == 1:
            env[path] = v
            return
        o = env[parts[0]]
        for f in parts[1:-1]:
            o = o[f]
        o[parts[-1]] = v

    def c(s, env, c):
        if c is None:
            return False
        v = s.e(env, c[1])
        return v > c[2] if c[0] == 'gt' else v == c[2] if c[0] == 'eq' else v % 2 == 0

    def at(self, mk, **env):
        env = json.loads(json.dumps(env))
        env['.'] = self.field
        self.ev.append((mk, env))

    def get(s, env, path):
        v = env
        for f in path.split('.'):
            v = v[f]
        return v

    def bumped(s, p):
        s.at(901, p=p)
        p['x'] += 1
        s.at(902, p=p)

    def nudged(s, v):
        s.at(905, n=v)
        s.at(906, n=v + 5)
        return v + 5

    def mutate(s, env, st):
        k, at = st[0], st[1]
        s.field = 'field' if '.' in at else 'variable'
        if k == 'outer': s.field = 'outer'
        v = s.get(env, at)
        if k == 'bump':
            s.bumped(v)
        elif k == 'shift':
            s.at(903, w=v)
            v['p']['y'] += 3
            v['k'] = v['p']['x']
            s.at(904, w=v)
        elif k == 'nudge':
            s.put(env, at, s.nudged(v))
        elif k == 'twice':
            v = s.nudged(v)
            s.at(907, m=v)
            s.put(env, at, s.nudged(v))
        elif k == 'rounded':
            if v % 2 == 0:
                v += 1
                s.at(908, q=v)
            s.at(909, q=v)
            s.put(env, at, v)
        elif k == 'climbed':
            for _ in range(2):
                v += 3
                s.at(910, h=v)
            s.put(env, at, v)
        elif k == 'outer':
            v['x'] = s.nudged(v['x'])
            s.at(916, o=v)
            s.bumped(v)
        elif k == 'moved':
            if s.e(env, st[2]) % 2 == 0:
                v['x'], v['y'] = v['y'], v['x']
                s.at(914, g=v)
            s.at(915, g=v)
        elif k == 'replaced':
            f = s.e(env, st[2])
            s.at(917, r=v)
            s.at(918, r=f)
            s.put(env, at, f)
        else:
            w = s.e(env, st[3])
            s.at(911)
            s.at(912, tens=w // 10)
            s.at(913, tens=w // 10, ones=w % 10)
            env[st[1]], env[st[2]] = w // 10, w % 10

    def f_given(s, v):
        s.at(920)
        a = {}
        if v % 2 == 0:
            a = {'d': 1}
            s.at(921, d=1)
        s.at(922, **a)
        s.at(923, d=v + 2)
        return v + 2

    def f_madeP(s, v):
        s.at(924)
        s.at(925, pt={'x': v, 'y': 1})
        return {'x': v, 'y': 1}

    def f_named(s, v):
        s.at(926)
        a = {}
        if v % 3 == 0:
            a = {'nm': shown('t%d' % v)}
            s.at(937, **a)
        s.at(938, **a)
        s.at(927, nm=shown('n%d' % v))
        return shown('n%d' % v)

    def f_passedOn(s, v):
        s.at(928)
        w = s.f_given(v)
        s.at(929, g=w)
        return w

    def f_looped(s, v):
        s.at(930)
        a = {}
        for j in range(3):
            if j == 1:
                a = {'lo': v}
                s.at(931, **a)
            s.at(932, **a)
        s.at(933, lo=v + 1)
        return v + 1

    def f_far(s, v):
        s.at(934)
        s.at(934)
        s.at(936, fd=v + 3)
        s.at(935, fd=v + 3)
        return v + 3

    def run(s, b, env):
        mine = []
        try:
            for st in b:
                k = st[0]
                s.steps += 1
                if s.steps > 4000:
                    raise OverflowError
                if k == 'mark':
                    s.ev.append((st[1], json.loads(json.dumps(env))))
                elif k == 'let':
                    env[st[1]] = s.e(env, st[3])
                    mine.append(st[1])
                elif k == 'set':
                    s.put(env, st[1], s.e(env, st[2]))
                elif k == 'unset':
                    mine.append(st[1])
                elif k == 'sets':
                    s.field = 'sets'
                    env[st[2]] = getattr(s, 'f_' + st[1])(s.e(env, st[3]))
                elif k in ('bump', 'shift', 'nudge', 'twice', 'rounded', 'climbed', 'outer', 'moved', 'replaced', 'parted'):
                    s.mutate(env, st)
                elif k == 'break':
                    raise Brk
                elif k == 'continue':
                    raise Cnt
                elif k == 'if':
                    s.run(st[3] if s.c(env, st[1]) else (st[4] or []), env)
                else:
                    try:
                        n = 0
                        while True:
                            if k == 'range':
                                if n >= st[3]:
                                    break
                                env[st[2]] = n
                                body = st[4]
                            elif k == 'while':
                                if not env[st[2]] < st[3]:
                                    break
                                body = st[4]
                            else:
                                body = st[2]
                            n += 1
                            try:
                                s.run(body, env)
                            except Cnt:
                                pass
                    except Brk:
                        pass
                    finally:
                        if k == 'range':
                            env.pop(st[2], None)
        finally:
            for v in mine:
                env.pop(v, None)


def mismatches(x, t, path, bad, count):
    if x.get('unavailable'):
        count['unavailable'] += 1
        return
    if isinstance(t, dict):
        kids = {c['name']: c for c in x.get('children', [])}
        if not kids:
            count['childless'] += 1
            return
        for f, tv in t.items():
            if f in kids:
                mismatches(kids[f], tv, path + '.' + f, bad, count)
            else:
                count['missing'] += 1
    else:
        if str(t) != x.get('display'):
            bad.append((path, x.get('display'), t))
        else:
            count['known'] += 1


def one(seed, M, keep):
    g = Gen(seed)
    inner = g.r.random() < .4
    ps = [('ip', 'i', False)] if inner else []
    b = g.block(ps, 0, False, 1)
    b.append(g.mark(ps))
    out = (HEAD + 'let loud = false\n').split('\n')
    marks = {int(m.group(1)): i + 1 for i, l in enumerate(out) for m in [re.search(r'"K(9\d\d)', l)] if m}
    if inner:
        out.append('function work(ip Count) returns Count')
        emit(b, 1, out, marks)
        out += ['\treturn ip', "end 'work'", '', 'function main() returns ExitCode', '\t_ = work(1)', '\t_ = work(4)', '\treturn 0', "end 'main'", '']
    else:
        out.append('function main() returns ExitCode')
        emit(b, 1, out, marks)
        out += ['\treturn 0', "end 'main'", '']
    name = 'r%d' % seed
    f = ROOT + '/' + name
    open(f + '.maxon', 'w').write('\n'.join(out))
    s = Sim()
    try:
        if inner:
            s.run(b, {'ip': 1})
            s.run(b, {'ip': 4})
        else:
            s.run(b, {})
    except OverflowError:
        return clean(f, keep) or ('big',)
    if len(s.ev) > 400:
        return clean(f, keep) or ('big',)
    for _ in range(30):
        r = subprocess.run([M, 'build', f + '.maxon', '--output=' + f], capture_output=True, text=True)
        lines = [int(x) for x in re.findall(r'error E3944: \S+?maxon:(\d+):', r.stdout + r.stderr)]
        casts = [int(x) for x in re.findall(r'error E2004: \S+?maxon:(\d+):', r.stdout + r.stderr)]
        if not lines and not casts:
            break
        for n in lines:
            out[n - 1] = re.sub(r'try (.*?) otherwise 0', r'\1', out[n - 1])
        for n in casts:
            out[n - 1] = re.sub(r' = (.*)$', r' = (\1) as Count', out[n - 1])
        open(f + '.maxon', 'w').write('\n'.join(out))
    if r.returncode:
        msg = (r.stdout + r.stderr).strip().split('\n')[0]
        clean(f, keep)
        return ('nocompile', msg)
    cmds = ['break %s.maxon:%d' % (name, l) for l in marks.values()] + ['run'] + ['locals', 'continue'] * (4 * len(s.ev) + 2)
    open(f + '.cmds', 'w').write('\n'.join(cmds) + '\n')
    try:
        r = subprocess.run([M, 'debug', '--batch', '--commands=@' + f + '.cmds', f], capture_output=True, text=True, timeout=120)
    except subprocess.TimeoutExpired:
        return ('timeout',)
    k = 0
    bad = {}
    line = {l: m for m, l in marks.items()}
    cur = None
    count = collections.Counter()
    early = count
    seen = set()
    for l in r.stdout.split('\n'):
        try:
            e = json.loads(l)
        except Exception:
            continue
        if e['event'] == 'output':
            k += sum(1 for t in e['text'].split('\n') if t.startswith('K'))
        elif e['event'] == 'stop':
            cur = line.get(e.get('line'))
        elif e['event'] == 'locals' and cur is not None:
            if k >= len(s.ev):
                bad[k] = ['stop past the end']
                break
            m, env = s.ev[k]
            if m != cur:
                continue
            seen.add(k)
            found = []
            mine = collections.Counter()
            for x in e['locals']:
                n = x['name']
                if n not in env:
                    if not x.get('unavailable') and (n[1:2] == 'v' or n in ('d', 'g', 'lo', 'fd', 'pt', 'nm', 'tens', 'ones')):
                        found.append((n, 'OUT OF SCOPE', x.get('display')))
                    elif not x.get('unavailable') and n in ('tens', 'ones'):
                        early[n, x.get('display') if x.get('display') == '0' else 'other'] += 1
                else:
                    before = mine['known'], mine['unavailable']
                    mismatches(x, env[n], n, found, mine)
                    if m > 900:
                        mine['param known'] += mine['known'] - before[0]
                        mine['param unavailable'] += mine['unavailable'] - before[1]
                        if mine['unavailable'] > before[1]:
                            mine['no value: %d %s %s %s' % (m, n, x.get('unavailable') or 'in part', env['.'])] += 1
                            if os.environ.get('SHOW') and os.environ['SHOW'] in ('%d %s' % (m, env['.'])): print(name, m, e.get('function'), len([1]), flush=True)
            count.update(mine)
            bad.pop(k, None)
            if found:
                bad[k] = [(m, marks[m]) + q for q in found]
    if k != len(s.ev) and not bad:
        bad[-1] = ['ran %d of %d' % (k, len(s.ev)), r.stdout[-300:] + r.stderr[-300:]]
    if not bad:
        clean(f, keep)
        return ('ok', count, len(seen) != len(s.ev))
    return ('bad', count, len(seen) != len(s.ev), bad)


def clean(f, keep):
    if keep:
        return
    for x in ('', '.maxon', '.mxdbg', '.cmds'):
        try:
            os.remove(f + x)
        except OSError:
            pass


if __name__ == '__main__':
    M = sys.argv[1]
    lo, hi = int(sys.argv[2]), int(sys.argv[3])
    if len(sys.argv) > 4:
        ROOT = sys.argv[4]
    os.makedirs(ROOT, exist_ok=True)
    c = collections.Counter()
    total = collections.Counter()
    with ThreadPoolExecutor(int(os.environ.get('J', '2'))) as p:
        for seed, r in zip(range(lo, hi), p.map(lambda s: one(s, M, hi - lo == 1), range(lo, hi))):
            c[r[0]] += 1
            if r[0] == 'nocompile':
                c[re.sub("'.*", '', r[1].split(': ', 1)[-1])[:60]] += 1
                c.setdefault('first ' + r[1][:120], 0)
            if r[0] in ('ok', 'bad'):
                total.update(r[1])
                c['unstopped marks'] += r[2]
            if r[0] == 'bad':
                first = min(r[3])
                print(seed, len(r[3]), first, r[3][first][:3], flush=True)
    print({k: v for k, v in c.items() if not k.startswith('first')}, dict(total))
    for k in [k for k in c if k.startswith('first')][:4]:
        print(k)
