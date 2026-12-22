"""Random programs whose branches mostly differ only in locals nothing reads; every local the debugger shows at a
breakpoint must hold what a simulation says it holds."""
import json, os, random, re, subprocess, sys, collections
from concurrent.futures import ThreadPoolExecutor

ROOT = '/tmp/maxon-fuzz'
BASE = '/tmp/maxon-fuzz/base/maxon'


class Gen:
    def __init__(s, seed):
        s.r = random.Random(seed)
        s.lab = 0
        s.mk = 0
        s.n = 0
        s.budget = s.r.randint(6, 30)
        s.live = s.r.choice([0.0, 0.1, 0.25, 0.5])

    def label(s):
        s.lab += 1
        return 'b%d' % s.lab

    def mark(s, sc):
        s.mk += 1
        used = [s.r.choice(sc)] if sc and s.r.random() < s.live else []
        return ('mark', s.mk, used)

    def expr(s, sc):
        c = s.r.random()
        if c < .4:
            return ('int', s.r.choice([1, 2, 3, 7, 9]))
        if c < .65 and sc:
            return ('var', s.r.choice(sc))
        if c < .75:
            return ('var', 'n')
        if c < .9 and sc:
            return ('add', s.r.choice(sc), s.r.choice([1, 2]))
        return ('int', s.r.choice([1, 2]))

    def cond(s, sc):
        v = 'n'
        if sc and s.r.random() < .2:
            v = s.r.choice(sc)
        return (s.r.choice(['>', '==', '<']), v, s.r.choice([0, 1, 2, 3, 7]))

    def block(s, sc, depth, loop):
        sc = list(sc)
        out = []
        for _ in range(s.r.randint(0 if depth else 2, 4)):
            if s.budget <= 0:
                break
            s.budget -= 1
            c = s.r.random()
            if c < .1:
                s.n += 1
                name = 'd%d' % s.n
                out.append(('var', name, s.expr(sc)))
                sc.append(name)
            elif c < .45 and sc:
                out.append(('set', s.r.choice(sc), s.expr(sc)))
            elif c < .55:
                out.append(s.mark(sc))
            elif c < .72 and depth < 4:
                a = s.block(sc, depth + 1, loop)
                b = s.block(sc, depth + 1, loop) if s.r.random() < .5 else None
                if loop and s.r.random() < .2:
                    a.append((s.r.choice(['break', 'continue']),))
                out.append(('if', s.cond(sc), s.label(), a, b))
            elif c < .78 and depth < 4:
                cc = s.cond(sc)
                second = s.cond(sc)
                a = s.block(sc, depth + 1, loop)
                b = s.block(sc, depth + 1, loop) if s.r.random() < .5 else None
                out.append(('ifop', cc, s.r.choice(['and', 'or']), second, s.label(), a, b))
            elif c < .88 and depth < 3:
                arms = []
                for _ in range(s.r.randint(2, 4)):
                    if loop and s.r.random() < .2 or not sc:
                        arms.append([(s.r.choice(['break', 'continue']),)] if loop else [s.mark(sc)])
                    else:
                        arms.append([('set', s.r.choice(sc), s.expr(sc))])
                out.append(('match', s.label(), arms))
            elif depth < 3:
                s.n += 1
                i = 'i%d' % s.n
                out.append(('for', s.label(), i, s.r.randint(1, 3), s.block(sc + [i], depth + 1, True)))
        if depth == 0 or not out or s.r.random() < .25:
            out.append(s.mark(sc))
        return out


def expr(e):
    if e[0] == 'int':
        return '%d as Count' % e[1]
    if e[0] == 'var':
        return e[1]
    return 'try %s + %d otherwise 0' % (e[1], e[2])


def cnd(c):
    return '%s %s %d' % (c[1], c[0], c[2])


def emit(b, ind, out, marks):
    T = '\t' * ind
    for st in b:
        k = st[0]
        if k == 'mark':
            out.append(T + 'print("K%d%s\\n")' % (st[1], ''.join(' {%s}' % v for v in st[2])))
            marks[st[1]] = len(out)
        elif k == 'var':
            out.append(T + 'var %s = 0 as Count' % st[1])
            out.append(T + '%s = %s' % (st[1], expr(st[2])))
        elif k == 'set':
            out.append(T + '%s = %s' % (st[1], expr(st[2])))
        elif k in ('break', 'continue'):
            out.append(T + k)
        elif k in ('if', 'ifop'):
            if k == 'if':
                cond, l, a, b2 = cnd(st[1]), st[2], st[3], st[4]
            else:
                cond, l, a, b2 = '%s %s %s' % (cnd(st[1]), st[2], cnd(st[3])), st[4], st[5], st[6]
            out.append(T + "if %s '%s'" % (cond, l))
            emit(a, ind + 1, out, marks)
            if b2 is not None:
                out.append(T + "end '%s' else '%se'" % (l, l))
                emit(b2, ind + 1, out, marks)
                out.append(T + "end '%se'" % l)
            else:
                out.append(T + "end '%s'" % l)
        elif k == 'match':
            out.append(T + "match n '%s'" % st[1])
            for q, arm in enumerate(st[2]):
                last = q == len(st[2]) - 1
                one = []
                emit(arm, 0, one, marks)
                out.append(T + '\t' + ('default' if last else str(q)) + ' then ' + one[0])
                for a in arm:
                    if a[0] == 'mark':
                        marks[a[1]] = len(out)
            out.append(T + "end '%s'" % st[1])
        elif k == 'for':
            out.append(T + "for %s in 0 upto %d as Count '%s'" % (st[2], st[3], st[1]))
            emit(st[4], ind + 1, out, marks)
            out.append(T + "end '%s'" % st[1])


class Brk(Exception):
    pass


class Cnt(Exception):
    pass


def val(env, e):
    if e[0] == 'int':
        return e[1]
    if e[0] == 'var':
        return env[e[1]]
    return env[e[1]] + e[2]


def truth(env, c):
    v = env[c[1]]
    return v > c[2] if c[0] == '>' else v == c[2] if c[0] == '==' else v < c[2]


def run(b, env, ev):
    mine = []
    try:
        for st in b:
            k = st[0]
            if k == 'mark':
                ev.append((st[1], dict(env)))
            elif k == 'var':
                env[st[1]] = val(env, st[2])
                mine.append(st[1])
            elif k == 'set':
                env[st[1]] = val(env, st[2])
            elif k == 'break':
                raise Brk
            elif k == 'continue':
                raise Cnt
            elif k == 'if':
                run(st[3] if truth(env, st[1]) else (st[4] or []), env, ev)
            elif k == 'ifop':
                a, c = truth(env, st[1]), truth(env, st[3])
                run(st[5] if (a and c if st[2] == 'and' else a or c) else (st[6] or []), env, ev)
            elif k == 'match':
                n = env['n']
                try:
                    run(st[2][n] if n < len(st[2]) - 1 else st[2][-1], env, ev)
                except Brk:
                    pass
            elif k == 'for':
                try:
                    for i in range(st[3]):
                        env[st[2]] = i
                        try:
                            run(st[4], env, ev)
                        except Cnt:
                            pass
                        finally:
                            env.pop(st[2], None)
                except Brk:
                    pass
    finally:
        for v in mine:
            env.pop(v, None)


def one(seed, M, keep):
    plain = set()
    for _ in range(40):
        r = attempt(seed, M, keep, plain)
        if r[0] != 'nocompile':
            return r
        m = re.search(r"maxon:(\d+):\d+:.*this 'try'", r[1])
        if m and int(m[1]) not in plain:
            plain.add(int(m[1]))
            continue
        return r
    return r


def attempt(seed, M, keep, plain):
    g = Gen(seed)
    k = g.r.randint(2, 6)
    heads = [('var', 'v%d' % i, ('int', i)) for i in range(k)]
    body = heads + g.block(['v%d' % i for i in range(k)], 0, False)
    out = ['function work(n Count, depth Count) returns Count',
           '\tif depth > 0 then return work(n, depth: depth - 1)']
    marks = {}
    emit(body, 1, out, marks)
    out += ['\treturn n', "end 'work'", '', 'function main() returns ExitCode']
    args = [0, 1, 3, 8]
    out += ['\t_ = work(%d, depth: 1)' % a for a in args]
    out += ['\treturn 0', "end 'main'", '']
    for line in plain:
        out[line - 1] = out[line - 1].replace('= try ', '= ').replace(' otherwise 0', '')
    name = 'p%d' % seed
    f = os.path.join(ROOT, name)
    with open(f + '.maxon', 'w') as h:
        h.write('\n'.join(out))
    r = subprocess.run([M, 'build', f + '.maxon', '--verify-ir', '--output=' + f], capture_output=True, text=True)
    if r.returncode:
        msg = (r.stdout + r.stderr).strip()
        clean(f, keep)
        return ('nocompile', msg.split('\n')[0] if 'panic' not in msg else 'PANIC ' + msg[:400])
    differs = False
    r2 = subprocess.run([BASE, 'build', f + '.maxon', '--output=' + f + '.base'], capture_output=True, text=True)
    if r2.returncode or open(f, 'rb').read() != open(f + '.base', 'rb').read():
        differs = True
    for x in ('.base', '.base.mxdbg'):
        if os.path.exists(f + x):
            os.remove(f + x)
    ev = []
    for a in args:
        run(body, {'n': a}, ev)
    if len(ev) > 300:
        clean(f, keep)
        return ('big',)
    cmds = ';'.join('break %s.maxon:%d' % (name, l) for l in marks.values()) + ';run' + ';locals;continue' * (len(ev) * 2 + 2)
    try:
        r = subprocess.run([M, 'debug', '--batch', '--commands=' + cmds, f], capture_output=True, text=True, timeout=120)
    except subprocess.TimeoutExpired:
        return ('timeout',)
    at = 0
    bad = []
    line = {l: m for m, l in marks.items()}
    cur = None
    known = unknown = 0
    for text in r.stdout.split('\n'):
        try:
            e = json.loads(text)
        except Exception:
            continue
        if e['event'] == 'output':
            at += sum(1 for t in e['text'].split('\n') if t.startswith('K'))
        elif e['event'] == 'stop':
            cur = line.get(e.get('line'))
        elif e['event'] == 'locals' and cur is not None and at < len(ev):
            m, env = ev[at]
            if m != cur:
                continue
            bad = [b for b in bad if b[1] != at]
            for x in e['locals']:
                n = x['name']
                if n == 'depth':
                    continue
                if x.get('unavailable') or x.get('display') is None:
                    unknown += 1
                elif n not in env:
                    bad.append((seed, at, m, n, 'OUT OF SCOPE', x.get('display')))
                elif int(x['display']) != env[n]:
                    bad.append((seed, at, m, n, x['display'], env[n]))
                else:
                    known += 1
    if at != len(ev) and not bad:
        bad.append((seed, 'ran', at, len(ev), r.stdout[-300:]))
    if not bad and not differs:
        clean(f, keep)
    return ('bad' if bad else 'ok', known, unknown, bad, differs)


def clean(f, keep):
    if keep:
        return
    for x in ('', '.maxon', '.mxdbg'):
        try:
            os.remove(f + x)
        except OSError:
            pass


if __name__ == '__main__':
    M = sys.argv[1]
    lo, hi = int(sys.argv[2]), int(sys.argv[3])
    os.makedirs(ROOT, exist_ok=True)
    c = collections.Counter()
    K = U = 0
    with ThreadPoolExecutor(2) as p:
        for seed, r in zip(range(lo, hi), p.map(lambda s: one(s, M, hi - lo == 1), range(lo, hi))):
            c[r[0]] += 1
            if r[0] == 'nocompile':
                c[re.sub("'.*", '', r[1].split(': ', 1)[-1])[:60]] += 1
                if r[1].startswith('PANIC'):
                    print(seed, r[1], flush=True)
            if r[0] in ('ok', 'bad'):
                K += r[1]
                U += r[2]
                if r[4]:
                    c['differs from base'] += 1
                    print(seed, 'DIFFERS FROM BASE', flush=True)
            if r[0] == 'bad':
                print(seed, len(r[3]), r[3][:3], flush=True)
    print(dict(c), 'known', K, 'unavailable', U)
