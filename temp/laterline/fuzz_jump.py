"""Loops whose `break` and `continue` arms hand values round, so that the copies ahead of the jump write over registers
that names hold. A debugger session stops on every jump line and on some print lines and holds each local it shows to the
value an interpretation of the program has there. Builds each program without debug info too and compares."""
import collections
import json
import os
import random
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

ROOT = '/tmp/maxon-fuzz'


class Gen:
    def __init__(s, seed):
        s.r = random.Random(seed)
        s.n = 0

    def name(s, p):
        s.n += 1
        return '%s%d' % (p, s.n)

    def intexpr(s, ints):
        r = s.r
        c = r.random()
        if c < .55:
            return ('var', r.choice(ints))
        if c < .75:
            return ('mul', r.choice(ints), r.choice([2, 3, 5]), r.randint(1, 400))
        if c < .9:
            return ('sum', r.choice(ints), r.choice(ints))
        return ('int', r.randint(0, 500))

    def strexpr(s, strs, ints):
        r = s.r
        if strs and r.random() < .6:
            return ('var', r.choice(strs))
        return ('fmt', r.choice(ints))

    def mutate(s, sc):
        r = s.r
        out = []
        ints = [n for n, t, m in sc if t == 'i']
        strs = [n for n, t, m in sc if t == 's']
        muts = [(n, t) for n, t, m in sc if m]
        for _ in range(r.randint(1, 5)):
            n, t = r.choice(muts)
            if t == 'i':
                out.append(('set', n, s.intexpr(ints)))
            else:
                out.append(('set', n, s.strexpr(strs, ints)))
        imuts = [n for n, t in muts if t == 'i']
        if len(imuts) >= 2 and r.random() < .5:
            a, b = r.sample(imuts, 2)
            t = s.name('t')
            out += [('let', t, 'i', ('var', a)), ('set', a, ('var', b)), ('set', b, ('var', t))]
        return out

    def prints(s, sc):
        k = s.r.randint(0, min(5, len(sc)))
        return ('print', [(n, t) for n, t, m in s.r.sample(sc, k)])

    def arm(s, sc, depth):
        r = s.r
        out = s.mutate(sc)
        if r.random() < .5:
            out.append(s.prints(sc))
            out += s.mutate(sc)
        out.append((r.choice(['break', 'continue']), None))
        return out

    def loop(s, sc, depth):
        r = s.r
        turn = s.name('turn')
        label = s.name('lp')
        inner = list(sc) + [(turn, 'i', False)]
        body = []
        for _ in range(r.randint(1, 5)):
            a = s.name('a')
            ints = [n for n, t, m in inner if t == 'i']
            strs = [n for n, t, m in inner if t == 's']
            if r.random() < .75:
                body.append(('let', a, 'i', ('mul', turn, r.choice([1, 3, 5, 7, 11]), r.randint(1, 900))))
                inner.append((a, 'i', False))
            else:
                body.append(('let', a, 's', s.strexpr(strs, ints)))
                inner.append((a, 's', False))
        body.append(s.prints(inner))
        for i in range(r.randint(1, 4)):
            cond = ('eq', turn, r.randint(0, 6)) if r.random() < .5 else ('lim', turn, r.randint(0, 3))
            body.append(('if', cond, s.name('b'), s.arm(inner, depth)))
            if r.random() < .5:
                body += s.mutate(inner)
            if r.random() < .3:
                body.append(s.prints(inner))
        if depth < 2 and r.random() < .35:
            body.append(s.loop(inner, depth + 1))
        body += s.mutate(inner)
        if r.random() < .5:
            body.append(s.prints(inner))
        return ('loop', label, turn, r.randint(2, 7), body)

    def program(s):
        r = s.r
        sc = []
        head = []
        for _ in range(r.randint(2, 8)):
            v = s.name('v')
            if r.random() < .75 or not sc:
                head.append(('var', v, 'i', ('int', r.randint(1, 90))))
                sc.append((v, 'i', True))
            else:
                head.append(('var', v, 's', ('lit', 'start %s of a text long enough to be out of line' % v)))
                sc.append((v, 's', True))
        body = head + [s.loop(sc, 0)]
        body.append(('print', [(n, t) for n, t, m in sc]))
        return body, sc


def ex(e):
    k = e[0]
    if k == 'var':
        return e[1]
    if k == 'int':
        return '%d as Turn' % e[1]
    if k == 'mul':
        return '(%s mod 100) * %d + %d' % (e[1], e[2], e[3])
    if k == 'sum':
        return '(%s mod 1000) + (%s mod 1000)' % (e[1], e[2])
    if k == 'lit':
        return '"%s"' % e[1]
    return '"built {%s} text that is long enough to be out of line"' % e[1]


class Emit:
    def __init__(s, strs):
        s.lines = []
        s.jumps = {}
        s.marks = {}
        s.mk = 0
        s.strs = strs

    def add(s, ind, text):
        s.lines.append('\t' * ind + text)
        return len(s.lines)

    def block(s, b, ind, loop):
        for st in b:
            k = st[0]
            if k in ('var', 'let'):
                value = ex(st[3])
                if st[3][0] == 'var' and st[2] == 's':
                    value += '.clone()'
                s.add(ind, '%s %s = %s' % (k, st[1], value))
            elif k == 'set':
                value = ex(st[2])
                if st[2][0] == 'var' and st[1] in s.strs:
                    value += '.clone()'
                s.add(ind, '%s = %s' % (st[1], value))
            elif k == 'print':
                s.mk += 1
                uses = ' '.join('{%s}' % n for n, t in st[1])
                s.marks[id(st)] = (s.mk, s.add(ind, 'print("K%d %s\\n")' % (s.mk, uses)))
            elif k == 'if':
                c = st[1]
                cond = '%s == %d' % (c[1], c[2]) if c[0] == 'eq' else '%s == limit + %d' % (c[1], c[2])
                s.add(ind, "if %s '%s'" % (cond, st[2]))
                s.block(st[3], ind + 1, loop)
                s.add(ind, "end '%s'" % st[2])
            elif k in ('break', 'continue'):
                s.jumps[id(st)] = s.add(ind, "%s '%s'" % (k, loop))
            else:
                s.add(ind, "for %s in 0 upto %d as Turn '%s'" % (st[2], st[3], st[1]))
                s.block(st[4], ind + 1, st[1])
                s.add(ind, "end '%s'" % st[1])


class Brk(Exception):
    pass


class Cnt(Exception):
    pass


class Sim:
    def __init__(s, emit):
        s.emit = emit
        s.events = []
        s.steps = 0

    def e(s, env, e):
        k = e[0]
        if k == 'var':
            return env[e[1]]
        if k in ('int', 'lit'):
            return e[1]
        if k == 'mul':
            return (env[e[1]] % 100) * e[2] + e[3]
        if k == 'sum':
            return env[e[1]] % 1000 + env[e[2]] % 1000
        return 'built %d text that is long enough to be out of line' % env[e[1]]

    def run(s, b, env, limit):
        mine = []
        try:
            for st in b:
                s.steps += 1
                if s.steps > 3000:
                    raise OverflowError
                k = st[0]
                if k in ('var', 'let'):
                    env[st[1]] = s.e(env, st[3])
                    mine.append(st[1])
                elif k == 'set':
                    env[st[1]] = s.e(env, st[2])
                elif k == 'print':
                    mark, line = s.emit.marks[id(st)]
                    s.events.append(('print', line, dict(env)))
                elif k == 'if':
                    c = st[1]
                    want = c[2] if c[0] == 'eq' else limit + c[2]
                    if env[c[1]] == want:
                        s.run(st[3], env, limit)
                elif k in ('break', 'continue'):
                    s.events.append(('jump', s.emit.jumps[id(st)], dict(env)))
                    raise Brk if k == 'break' else Cnt
                else:
                    try:
                        for i in range(st[3]):
                            env[st[2]] = i
                            try:
                                s.run(st[4], env, limit)
                            except Cnt:
                                pass
                    except Brk:
                        pass
                    finally:
                        env.pop(st[2], None)
        finally:
            for v in mine:
                env.pop(v, None)


def shown(n):
    if n.get('unavailable'):
        return None
    d = str(n.get('display'))
    if n.get('kind') == 'String':
        return d.rsplit(' (len=', 1)[0][1:-1]
    try:
        return int(d)
    except ValueError:
        return '?' + d


def build(M, source, out, *flags):
    return subprocess.run([M, 'build', source, '--output=' + out, *flags], capture_output=True, text=True)


def one(seed, M, keep):
    g = Gen(seed)
    body, sc = g.program()
    emit = Emit({n for n, t, m in sc if t == 's'})
    emit.add(0, 'typealias Turn = int(0 to 1000000)')
    emit.add(0, '')
    emit.add(0, 'function work(limit Turn) returns Turn')
    emit.block(body, 1, None)
    emit.add(1, 'return limit')
    emit.add(0, "end 'work'")
    emit.add(0, '')
    emit.add(0, 'function main() returns ExitCode')
    limits = [0, g.r.randint(1, 3), g.r.randint(3, 6)]
    for limit in limits:
        emit.add(1, '_ = work(%d)' % limit)
    emit.add(1, 'return 0')
    emit.add(0, "end 'main'")
    emit.add(0, '')
    name = 'j%d' % seed
    f = os.path.join(ROOT, name)
    open(f + '.maxon', 'w').write('\n'.join(emit.lines))
    sim = Sim(emit)
    try:
        for limit in limits:
            sim.run(body, {'limit': limit}, limit)
    except OverflowError:
        return ('big',)
    if len(sim.events) > 250:
        return ('big',)
    r = build(M, f + '.maxon', f)
    if r.returncode:
        return ('nocompile', (r.stdout + r.stderr).strip().split('\n')[0])
    r2 = build(M, f + '.maxon', f + '.nd', '--no-debug-info')
    differs = r2.returncode or open(f, 'rb').read() != open(f + '.nd', 'rb').read()
    os.path.exists(f + '.nd') and os.remove(f + '.nd')
    jump_lines = sorted(set(emit.jumps.values()))
    print_lines = sorted(line for mark, line in emit.marks.values())
    breaks = jump_lines + g.r.sample(print_lines, min(3, len(print_lines)))
    commands = ['break %s.maxon:%d' % (name, l) for l in breaks] + ['run'] + ['locals', 'continue'] * (len(sim.events) + 4)
    open(f + '.cmds', 'w').write('\n'.join(commands) + '\n')
    try:
        r = subprocess.run([M, 'debug', '--batch', '--commands=@' + f + '.cmds', f], capture_output=True, text=True, timeout=100)
    except subprocess.TimeoutExpired:
        return ('timeout',)
    mark_of = {line: mark for mark, line in emit.marks.values()}
    prints = [i for i, ev in enumerate(sim.events) if ev[0] == 'print']
    k = 0
    cur = None
    bad = []
    count = collections.Counter()
    stopped_jumps = set()
    for l in r.stdout.split('\n'):
        try:
            e = json.loads(l)
        except ValueError:
            continue
        if e['event'] == 'output':
            k += sum(1 for t in e['text'].split('\n') if t.startswith('K'))
        elif e['event'] == 'stop':
            cur = e.get('line')
        elif e['event'] == 'locals' and cur is not None:
            # The events the stop can be: those of its line between the last print that ran and the next.
            lo = prints[k - 1] + 1 if k else 0
            hi = prints[k] + 1 if k < len(prints) else len(sim.events)
            cands = [env for kind, line, env in sim.events[lo:hi] if line == cur]
            kind = 'jump' if cur in jump_lines else 'print'
            if not cands:
                # A `break` whose jump the layout leaves out stands on the drop ladder after it, which other exits run too.
                if cur in jump_lines:
                    count['stops on a ladder by another exit'] += 1
                else:
                    bad.append((cur, k, 'a stop the program did not make'))
                continue
            tries = []
            for env in cands:
                found = []
                known = 0
                for x in e['locals']:
                    v = shown(x)
                    n = x['name']
                    if v is None:
                        continue
                    if n not in env:
                        found.append((n, 'OUT OF SCOPE', v))
                    elif v != env[n]:
                        found.append((n, v, 'is', env[n]))
                    else:
                        known += 1
                tries.append((len(found), -known, found))
            tries.sort(key=lambda t: t[:2])
            if kind == 'jump':
                stopped_jumps.add(cur)
            count[kind + ' stops'] += 1
            count[kind + ' known'] -= tries[0][1]
            if tries[0][2]:
                bad.append((cur, k, kind, tries[0][2][:3]))
    count['jump lines'] = len(jump_lines)
    count['jump lines stopped on'] = len(stopped_jumps)
    if k != len(prints) and not bad:
        bad.append(('ran', k, len(prints), r.stdout[-300:] + r.stderr[-300:]))
    if differs:
        bad.append('BINARY DIFFERS')
    if not bad and not keep:
        for x in ('', '.maxon', '.mxdbg', '.cmds'):
            os.path.exists(f + x) and os.remove(f + x)
    return ('bad' if bad else 'ok', count, bad)


if __name__ == '__main__':
    M = sys.argv[1]
    lo, hi = int(sys.argv[2]), int(sys.argv[3])
    if len(sys.argv) > 4:
        ROOT = sys.argv[4]
    os.makedirs(ROOT, exist_ok=True)
    c = collections.Counter()
    total = collections.Counter()
    first = None
    with ThreadPoolExecutor(int(os.environ.get('J', '2'))) as p:
        for seed, r in zip(range(lo, hi), p.map(lambda s: one(s, M, hi - lo == 1), range(lo, hi))):
            c[r[0]] += 1
            if r[0] == 'nocompile':
                first = first or (seed, r[1])
            if r[0] in ('ok', 'bad'):
                total.update(r[1])
            if r[0] == 'bad':
                stray = [b for b in r[2] if "a stop the program did not make" in b]
                print(seed, len(r[2]), "stray", len(stray), "other", [b for b in r[2] if b not in stray][:4], flush=True)
    print(dict(c), dict(total))
    if first:
        print(first)
