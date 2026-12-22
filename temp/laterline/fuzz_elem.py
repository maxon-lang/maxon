"""Loops whose array elements the elements pass keeps in registers or slots, in the frame that owns the array ('owner') or in a
callee that changes it ('callee', 'deep'), some inside an outer loop, followed by writes of the array's memory.

Each statement line gets a debug session: at its k-th stop the array's elements and the scalar locals are compared with the
state before the k-th execution of the line, and in a callee's stop the caller's array too (`frame N`)."""
import random, subprocess, sys, json, os, collections, re
from concurrent.futures import ThreadPoolExecutor

ROOT = '/tmp/maxon-fuzz'
HEAD = ['typealias Counts = Array with Count', '']


class Gen:
    def __init__(s, seed):
        s.r = random.Random(seed)
        s.n = 0

    def operand(s, sc, gets):
        r = s.r
        c = r.random()
        if c < .4 and gets:
            return ('get', r.choice(s.idx))
        if c < .8 and sc:
            return ('var', r.choice(sc))
        return ('int', r.choice([1, 3, 5, 16, 64, 300]))

    def expr(s, sc, gets=True):
        if s.r.random() < .5:
            return ('xor', s.operand(sc, gets), s.operand(sc, gets))
        return s.operand(sc, gets)

    def stmts(s, sc, muts, depth, count):
        r = s.r
        out = []
        for _ in range(count):
            c = r.random()
            if c < .4 and depth == 0:
                out.append(('store', r.choice(s.stored), s.expr(sc)))
            elif c < .55:
                s.n += 1
                n = 'v%d' % s.n
                mut = r.random() < .5
                out.append(('let', n, mut, s.expr(sc, depth == 0)))
                sc.append(n)
                if mut:
                    muts.append(n)
            elif c < .75 and muts:
                out.append(('set', r.choice(muts), s.expr(sc, depth == 0)))
            elif depth < 2:
                v, k = r.choice(sc), r.choice([1, 2, 16])
                a = s.stmts(list(sc), list(muts), depth + 1, r.randint(1, 3))
                b = s.stmts(list(sc), list(muts), depth + 1, r.randint(1, 3)) if r.random() < .4 else []
                if r.random() < .25:
                    a.append(('break',))
                out.append(('if', v, k, a, b))
        return out

    def program(s):
        r = s.r
        p = {}
        p['len'] = r.choice([4, 4, 6, 9])
        p['idx'] = sorted(r.sample(range(p['len']), r.randint(2, min(p['len'], 5))))
        s.idx = p['idx']
        sc, muts, pre = [], [], []
        for _ in range(r.choice([1, 2, 3, 9, 14])):
            s.n += 1
            n = 'v%d' % s.n
            pre.append(('let', n, True, ('int', r.choice([1, 2, 7, 9]))))
            sc.append(n)
            muts.append(n)
        p['pre'] = pre
        p['mode'] = r.choice(['owner', 'callee', 'callee', 'deep', 'lib', 'lib'])
        p['calls'] = r.randint(1, 3) if p['mode'] == 'lib' else 1
        p['outer'] = r.choice([0, 0, 2, 3])
        inner, imuts = list(sc), list(muts)
        s.stored = r.sample(s.idx, r.randint(1, len(s.idx)))
        top = [('store', k, ('xor', ('get', k), s.operand(inner, True))) for k in s.stored]
        if r.random() < .3:
            top.append(('store', r.choice(s.stored), ('int', r.choice([5, 77]))))
        inner.append('i')
        p['body'] = top + s.stmts(inner, imuts, 0, r.randint(1, 5))
        p['n'] = r.randint(1, 4)
        after = []
        for _ in range(r.randint(1, 3)):
            after.append(('store', r.choice(s.idx), ('xor', ('get', r.choice(s.idx)), ('int', r.choice([2, 9, 128])))))
        p['after'] = after
        return p


def ex(e):
    k = e[0]
    if k == 'var':
        return e[1]
    if k == 'int':
        return '%d as Count' % e[1]
    if k == 'get':
        return 'a.get(%d)' % e[1]
    return '%s xor %s' % (ex(e[1]), ex(e[2]))


def emit(b, ind, out, lines):
    T = '\t' * ind
    for st in b:
        k = st[0]
        lines[id(st)] = len(out) + 1
        if k == 'store':
            out.append(T + 'a.set(%d, value: %s)' % (st[1], ex(st[2])))
        elif k == 'let':
            out.append(T + ('var ' if st[2] else 'let ') + st[1] + ' = ' + ex(st[3]))
        elif k == 'set':
            out.append(T + st[1] + ' = ' + ex(st[2]))
        elif k == 'break':
            out.append(T + "break 'spin'")
        else:
            label = 'c%d' % len(out)
            out.append(T + "if %s > %d '%s'" % (st[1], st[2], label))
            emit(st[3], ind + 1, out, lines)
            if st[4]:
                out.append(T + "end '%s' else '%se'" % (label, label))
                emit(st[4], ind + 1, out, lines)
                out.append(T + "end '%se'" % label)
            else:
                out.append(T + "end '%s'" % label)


class Brk(Exception):
    pass


def ev(env, a, e):
    k = e[0]
    if k == 'var':
        return env[e[1]]
    if k == 'int':
        return e[1]
    if k == 'get':
        return a[e[1]]
    return ev(env, a, e[1]) ^ ev(env, a, e[2])


def sim(b, env, a, lines, trace):
    mine = []
    try:
        for st in b:
            k = st[0]
            trace.append((lines[id(st)], dict(env), list(a)))
            if k == 'store':
                a[st[1]] = ev(env, a, st[2])
            elif k == 'let':
                env[st[1]] = ev(env, a, st[3])
                mine.append(st[1])
            elif k == 'set':
                env[st[1]] = ev(env, a, st[2])
            elif k == 'break':
                raise Brk
            else:
                sim(st[3] if env[st[1]] > st[2] else st[4], env, a, lines, trace)
    finally:
        for v in mine:
            env.pop(v, None)


def source(p):
    pre, body, n, outer, mode, after = p['pre'], p['body'], p['n'], p['outer'], p['mode'], p['after']
    init = list(range(1, p['len'] + 1))
    lines = {}
    out = list(HEAD)
    names = [st[1] for st in pre]
    if mode == 'owner':
        out += ['function main() returns ExitCode', '\tvar a = %s as Counts' % init]
    elif mode == 'callee':
        out += ['function work(mutates a Counts)']
    elif mode == 'lib':
        out = ['export typealias Counts = Array with Count', '', 'export function work(mutates a Counts)']
    else:
        out += ['function work(mutates a Counts, depth Count)', "\tif depth > 0 'down'", '\t\twork(a, depth: depth - 1)', '\t\treturn', "\tend 'down'"]
    out.append("\tif a.count() > %d 'sized'" % max(p['idx']))
    emit(pre, 2, out, lines)
    marks = {}
    if outer:
        out.append('\t\tvar j = 0 as Count')
        out.append("\t\twhile j < %d 'outer'" % outer)
    ind = 3 if outer else 2
    T = '\t' * ind
    out.append(T + 'var i = 0 as Count')
    out.append(T + "while i < %d 'spin'" % n)
    emit(body, ind + 1, out, lines)
    marks['inc'] = len(out) + 1
    out.append(T + '\ti = try i + 1 otherwise 0')
    out.append(T + "end 'spin'")
    if outer:
        marks['outerinc'] = len(out) + 1
        out.append('\t\t\tj = try j + 1 otherwise 0')
        out.append("\t\tend 'outer'")
    marks['printed'] = len(out) + 1
    out.append('\t\tprint("{a.get(0)} %s\\n")' % ' '.join('{%s}' % v for v in names))
    emit(after, 2, out, lines)
    marks['last'] = len(out) + 1
    out.append('\t\tprint("{a.get(%d)}\\n")' % p['idx'][-1])
    out.append("\tend 'sized'")
    if mode == 'owner':
        out += ['\treturn 0', "end 'main'", '']
    elif mode == 'lib':
        out += ["end 'work'", '']
    else:
        out += ["end 'work'", '', 'function main() returns ExitCode', '\tvar a = %s as Counts' % init,
                '\twork(a)' if mode == 'callee' else '\twork(a, depth: 2)', '\tprint("{a.count()}\\n")', '\treturn 0', "end 'main'", '']
    return out, lines, marks


def simulate(p, lines, marks):
    a = list(range(1, p['len'] + 1))
    trace = []
    for _ in range(p['calls']):
        called(p, lines, marks, a, trace)
    return trace


def called(p, lines, marks, a, trace):
    env = {}
    for st in p['pre']:
        trace.append((lines[id(st)], dict(env), list(a)))
        env[st[1]] = st[3][1]
    rounds = p['outer'] or 1
    for j in range(rounds):
        if p['outer']:
            env['j'] = j
        env['i'] = 0
        try:
            for it in range(p['n']):
                sim(p['body'], env, a, lines, trace)
                trace.append((marks['inc'], dict(env), list(a)))
                env['i'] += 1
        except Brk:
            pass
        env.pop('i')
        if p['outer']:
            trace.append((marks['outerinc'], dict(env), list(a)))
    env.pop('j', None)
    trace.append((marks['printed'], dict(env), list(a)))
    for st in p['after']:
        trace.append((lines[id(st)], dict(env), list(a)))
        a[st[1]] = ev(env, a, st[2])
    trace.append((marks['last'], dict(env), list(a)))


def elements(x):
    return [c.get('display') if not c.get('unavailable') else None for c in x.get('children', [])]


def one(seed, M, keep):
    p = Gen(seed).program()
    out, lines, marks = source(p)
    name = 'e%d' % seed
    f = ROOT + '/' + name
    if p['mode'] == 'lib':
        d = ROOT + '/d%d' % seed
        os.makedirs(d + '/lib', exist_ok=True)
        init = list(range(1, p['len'] + 1))
        main = ['function main() returns ExitCode', '\tvar a = %s as lib.Counts' % init, '\tvar c = 0 as Count',
                "\twhile c < %d 'calls'" % p['calls'], '\t\tlib.work(a)', '\t\tc = c + 1', "\tend 'calls'",
                '\tprint("{a.count()}\\n")', '\treturn 0', "end 'main'", '']
        open(d + '/main.maxon', 'w').write('\n'.join(main))
        srcfile, project, name = d + '/lib/%s.maxon' % name, d, name
    else:
        srcfile, project = f + '.maxon', f + '.maxon'
    for _ in range(40):
        open(srcfile, 'w').write('\n'.join(out))
        r = subprocess.run([M, 'build', project, '--output=' + f, '--emit-ir'] + (['--verify-ir']), capture_output=True, text=True)
        txt = r.stdout + r.stderr
        bad = [int(x) for x in re.findall(r'error E3944: \S+?maxon:(\d+):', txt)]
        unused = [int(x) for x in re.findall(r'error E3012: \S+?maxon:(\d+):', txt)]
        if bad:
            for k in bad:
                out[k - 1] = re.sub(r'try (.*?) otherwise 0', r'\1', out[k - 1])
            continue
        break
    if r.returncode:
        return (seed, 'nocompile', collections.Counter(), [txt.split('\n')[0:3]])
    ir = open(f + '.ir').read()
    os.remove(f + '.ir')
    fname = 'main' if p['mode'] == 'owner' else 'work'
    fn = re.search(r'\nfunction (?:lib\.)?%s .*?\n\n' % fname, ir, re.S)
    promoted = bool(fn) and 'elemaddrat' in fn[0]
    trace = simulate(p, lines, marks)
    want = collections.defaultdict(list)
    for l, e, a in trace:
        want[l].append((e, a))
    count = collections.Counter()
    found = []
    reasons = collections.Counter()
    for l, states in sorted(want.items()):
        cmds = ['break %s.maxon:%d' % (name, l), 'run']
        step = ['locals']
        if p['mode'] != 'owner':
            step += ['backtrace', 'frame %d' % (3 if p['mode'] == 'deep' else 1), 'locals']
        cmds += (step + ['continue']) * (len(states) + 2)
        open(f + '.cmds', 'w').write('\n'.join(cmds) + '\n')
        r = subprocess.run([M, 'debug', '--batch', '--commands=@' + f + '.cmds', f], capture_output=True, text=True, timeout=120)
        got = []
        nocode = False
        cur = None
        for line in r.stdout.split('\n'):
            try:
                e = json.loads(line)
            except Exception:
                continue
            if e['event'] == 'breakpoint' and e.get('action') == 'no-code':
                nocode = True
            if e['event'] == 'locals':
                if cur is None:
                    if not e['function'].split('::')[-1].endswith(fname):
                        continue
                    cur = [e['locals'], None]
                    if p['mode'] == 'owner':
                        got.append(cur)
                        cur = None
                else:
                    cur[1] = e['locals']
                    got.append(cur)
                    cur = None
        if nocode:
            count['nocode'] += 1
            continue
        if len(got) != len(states):
            # A line a stop does not reach at every execution: each stop is paired with the one state of its `i` and `j`.
            count['hitcount'] += 1
            paired = []
            for locs, outer_locs in got:
                at = {x['name']: x.get('display') for x in locs if x['name'] in ('i', 'j') and not x.get('unavailable')}
                same = [st for st in states if at and all(str(st[0].get(n)) == v for n, v in at.items()) and all(n in at for n in ('i', 'j') if n in st[0])]
                if len(same) == 1:
                    paired.append(((locs, outer_locs), same[0]))
                else:
                    count['unpaired'] += 1
            got = [q[0] for q in paired]
            states = [q[1] for q in paired]
        for k, ((locs, outer_locs), (env, a)) in enumerate(zip(got, states)):
            for x in locs:
                if x['name'] == 'a':
                    continue
                if x.get('unavailable'):
                    count['unavailable'] += 1
                elif x['name'] in env and str(env[x['name']]) != x.get('display'):
                    found.append((l, k, x['name'], x.get('display'), env[x['name']]))
                else:
                    count['known'] += 1
            frames = [('frame0', locs)] + ([('caller', outer_locs)] if outer_locs is not None else [])
            for where, ls in frames:
                if where == 'caller' and p['mode'] == 'deep':
                    pass
                arr = [x for x in ls if x['name'] == 'a']
                if not arr:
                    count['noarray'] += 1
                    continue
                x = arr[0]
                if x.get('unavailable'):
                    count['array-' + x['unavailable']] += 1
                    continue
                shown = elements(x)
                if len(shown) != p['len']:
                    found.append((l, k, where, 'LEN', shown))
                    continue
                for n, (s, v) in enumerate(zip(shown, a)):
                    if s is None:
                        count['elem-unavailable-' + where] += 1
                        reasons[x['children'][n]['unavailable']] += 1
                    elif s != str(v):
                        found.append((l, k, where, 'a[%d]' % n, s, v))
                    else:
                        count['elem-' + where] += 1
    held = subprocess.run([M, 'debug', '--dump-info', f, 'held'], capture_output=True, text=True).stdout
    count['held-records'] += max(0, held.count('\n') - 1)
    count['promoted'] = int(promoted)
    count['mode-' + p['mode']] += 1
    for key, v in reasons.items():
        count['why-' + key] += v
    if not found and not keep:
        for x in ('', '.maxon', '.mxdbg', '.cmds'):
            if os.path.exists(f + x):
                os.remove(f + x)
    return (seed, 'bad' if found else 'ok', count, found)


if __name__ == '__main__':
    M = sys.argv[1]
    lo, hi = int(sys.argv[2]), int(sys.argv[3])
    if len(sys.argv) > 4:
        ROOT = sys.argv[4]
    os.makedirs(ROOT, exist_ok=True)
    c = collections.Counter()
    total = collections.Counter()
    with ThreadPoolExecutor(2) as pool:
        for seed, verdict, count, found in pool.map(lambda s: one(s, M, hi - lo == 1), range(lo, hi)):
            c[verdict] += 1
            if verdict == 'nocompile':
                if c['nocompile'] < 4:
                    print(seed, found, flush=True)
                continue
            total.update(count)
            if verdict == 'bad':
                print(seed, len(found), found[:4], flush=True)
    print(dict(c), dict(total))
