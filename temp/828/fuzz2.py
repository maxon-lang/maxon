import random,subprocess,sys,json,os
from concurrent.futures import ThreadPoolExecutor
ROOT='/tmp/maxon-fuzz'
LONG=["alpha text that is long enough to be out of line at all","omega text that is long enough to be out of line at all","gamma text that is long enough to be out of line at all"]
SHORT=["one","omega",""]
ARRS={'one':[1,1],'two':[2,2,2],'few':[10,20,30],'ten':[5,6]}
SHAPES={'unit':('square',2),'disc':('circle',9),'titled':('named',"a title long enough that no word of it holds it inline"),'void':('empty',)}
NODES={'spot':('point',5,6),'nought':('nothing',)}
HEAD='''typealias Counts = Array with Count

union Shape
	empty
	circle(radius Count)
	square(side Count)
	named(title String)
end 'Shape'

export type Point
	export var x as Count
	export var y as Count

	export static function make(x Count, y Count) returns Self
		return Self{x: x, y: y}
	end 'make'
end 'Point'

union Node
	point(value Point)
	words(values Counts)
	nothing
end 'Node'

let one = [1, 1] as Counts

let two = [2, 2, 2] as Counts

let few = [10, 20, 30] as Counts

let ten = [5, 6] as Counts

let unit = Shape.square(2)

let disc = Shape.circle(9)

let titled = Shape.named("a title long enough that no word of it holds it inline")

let void = Shape.empty

let spot = Node.point(Point.make(5, y: 6))

let nought = Node.nothing

function lengthOf(s String, depth Count) returns Count
	if depth > 0 then return lengthOf(s, depth: depth - 1)
	return s.byteLength()
end 'lengthOf'

function counted(n Count, depth Count) returns Count
	if depth > 0 then return counted(n, depth: depth - 1)
	return n
end 'counted'

function sumOf(c Counts, depth Count) returns Count
	if depth > 0 then return sumOf(c, depth: depth - 1)
	return try c.get(0) otherwise 0
end 'sumOf'

function sideOf(s Shape, depth Count) returns Count
	if depth > 0 then return sideOf(s, depth: depth - 1)
	return match s 's'
		empty gives 0
		circle(r) gives r
		square(d) gives d
		named(t) gives t.byteLength()
	end 's'
end 'sideOf'

function acrossOf(n Node, depth Count) returns Count
	if depth > 0 then return acrossOf(n, depth: depth - 1)
	return match n 'n'
		point(p) gives p.x
		words(w) gives w.count()
		nothing gives 0
	end 'n'
end 'acrossOf'

'''
class Gen:
    def __init__(s,seed):
        s.r=random.Random(seed);s.n=0;s.lab=0;s.mk=0;s.budget=s.r.randint(8,22)
        s.types=s.r.choice(['i','is','isa','isaun','isaun','sau','ia'])
        s.leaves=[];s.wide=s.r.random()<.5
    def name(s,t):
        s.n+=1;return t+'v'+str(s.n)
    def label(s): s.lab+=1;return 'b%d'%s.lab
    def pick(s,sc,t): 
        c=[v for v in sc if v[1]==t]
        return s.r.choice(c)[0] if c else None
    def expr(s,sc,t,depth=0):
        r=s.r
        v=s.pick(sc,t)
        if v and r.random()<.55: return ('var',v)
        if t=='i':
            v2=s.pick(sc,'i')
            if v2 and r.random()<.5: return ('add',v2,r.choice([1,1,2,7]))
            return ('int',r.choice([0,1,3,7,12345678901]))
        if t=='s':
            v2=s.pick(sc,'i')
            if v2 and r.random()<.25: return ('fmt',v2)
            return ('str',r.choice(LONG+SHORT[:2]))
        if t=='a': return ('arr',r.choice(list(ARRS)))
        if t=='u':
            v2=s.pick(sc,'i')
            if v2 and r.random()<.2: return ('mk',v2)
            return ('shape',r.choice(list(SHAPES)))
        if t=='n': return ('node',r.choice(list(NODES)))
    def mark(s,sc):
        s.mk+=1
        k=s.r.choice([0,0,1,1,2,3])
        vs=s.r.sample(sc,min(k,len(sc)))
        return ('mark',s.mk,[(v[0],v[1]) for v in vs])
    def block(s,sc,depth,inloop,iters):
        r=s.r;sc=list(sc);out=[]
        if r.random()<.5: out.append(s.mark(sc))
        for _ in range(r.randint(2,5)):
            if s.budget<=0: break
            s.budget-=1
            c=r.random()
            muts=[v for v in sc if v[2]]
            if c<.3 or not muts:
                t=r.choice(s.types);mut=r.random()<.55
                e=s.expr(sc,t);n=s.name(t);out.append(('let',n,t,mut,e));sc.append((n,t,mut))
            elif c<.6:
                v=r.choice(muts);out.append(('set',v[0],s.expr(sc,v[1])))
            elif c<.66: out.append(s.mark(sc))
            elif c<.70 and s.leaves:
                iv=s.pick(sc,'i')
                out.append(('call',r.choice(s.leaves),('var',iv) if iv and r.random()<.7 else ('int',r.randint(0,4))))
            elif c<.74 and s.pick(muts,'i'):
                v=s.pick(muts,'i');out.append(('if',s.cond(sc),s.label(),[('set',v,('add',v,r.choice([1,2,7])))],None))
            elif c<.77 and s.pick(sc,'i') and depth<4:
                v=s.pick(sc,'i');e=s.block(sc,depth+1,inloop,iters)
                for q in range(r.randint(2,4)): e=[('if',('eq',v,q),s.label(),s.block(sc,depth+1,inloop,iters) or [s.mark(sc)],e)]
                out+=e
            elif c<.8 and depth<4:
                cond=s.cond(sc);l=s.label()
                a=s.block(sc,depth+1,inloop,iters);b=s.block(sc,depth+1,inloop,iters) if r.random()<.4 else None
                if inloop and r.random()<.35: a.append((r.choice(['break','continue']),))
                out.append(('if',cond,l,a,b))
            elif depth<3 and iters<30:
                l=s.label();k=r.choice(['for','enum','range','while','while','wt','wt'])
                if k=='for' or k=='enum':
                    a=r.choice(list(ARRS));av=s.pick(sc,'a')
                    src=('var',av) if av and r.random()<.3 else ('arr',a)
                    x=s.name('i');i=s.name('i')
                    vs=[(x,'i',False)] if k=='for' else [(i,'i',False),(x,'i',False)]
                    out.append((k,l,vs,src,s.block(sc+vs,depth+1,True,iters*3)))
                elif k=='range':
                    i=s.name('i');n=r.randint(1,4);vs=[(i,'i',False)]
                    out.append((k,l,vs,n,r.random()<.4,s.block(sc+vs,depth+1,True,iters*3)))
                elif k=='wt':
                    i=s.name('i');n=r.randint(1,4)
                    out.append(('let',i,'i',True,('int',0)))
                    pre=s.block(sc+[(i,'i',False)],depth+2,False,iters*3) if r.random()<.3 else []
                    b=pre+[('set',i,('add',i,1)),('if',('gt',i,n),s.label(),[('break',)],None)]+s.block(sc+[(i,'i',False)],depth+1,True,iters*3)
                    out.append(('wt',l,i,n,False,b));sc.append((i,'i',False))
                else:
                    i=s.name('i');n=r.randint(1,4)
                    out.append(('let',i,'i',True,('int',0)))
                    b=s.block(sc+[(i,'i',False)],depth+1,True,iters*3)
                    first=r.random()<.6 
                    b=[('set',i,('add',i,1))]+b
                    out.append(('while',l,i,n,r.random()<.4,b))
                    sc.append((i,'i',False))
        if r.random()<.6 or not out: out.append(s.mark(sc))
        return out
    def cond(s,sc):
        v=s.pick(sc,'i')
        if not v: return ('gt',None,0)
        return (s.r.choice(['gt','eq','even']),v,s.r.choice([0,1,2,10,20]))
import threading,re
LV=threading.local()
TL=threading.local()
def ex(e):
    k=e[0]
    if k=='var': return e[1]+('.clone()' if e[1] in TL.cl else '')
    if k=='int': return '%d as Count'%e[1]
    if k=='add': return 'try %s + %d otherwise 0'%(e[1],e[2])
    if k=='str': return '"%s"'%e[1]
    if k=='fmt': return '"built {%s} text that is long enough to be out of line"'%e[1]
    if k=='mk': return 'Shape.circle(%s)'%e[1]
    return e[1]
USE={'i':'{%s}','s':'{lengthOf(%s, depth: 1)}','a':'{sumOf(%s, depth: 1)}','u':'{sideOf(%s, depth: 1)}','n':'{acrossOf(%s, depth: 1)}'}
def cnd(c):
    if c[1] is None: return 'loud'
    if c[0]=='gt': return '%s > %d'%(c[1],c[2])
    if c[0]=='eq': return '%s == %d'%(c[1],c[2])
    return '%s mod 2 == 0'%c[1]
def emit(b,ind,out,marks):
    T='\t'*ind
    for st in b:
        k=st[0]
        if k=='mark':
            use=' '.join((('{%s}' if st[1]%2 and t=='s' else USE[t])%v) for v,t in st[2])
            out.append(T+'print("K%d %s\\n")'%(st[1],use)); marks[st[1]]=len(out)
        elif k=='let': out.append(T+('var ' if st[3] else 'let ')+st[1]+' = '+ex(st[4]))
        elif k=='call': out.append(T+'_ = %s(%s)'%(st[1],ex(st[2])))
        elif k=='set': out.append(T+st[1]+' = '+ex(st[2]))
        elif k in('break','continue'): out.append(T+k)
        elif k=='if':
            out.append(T+'if %s \'%s\''%(cnd(st[1]),st[2]));emit(st[3],ind+1,out,marks)
            if st[4]: out.append(T+"end '%s' else '%se'"%(st[2],st[2]));emit(st[4],ind+1,out,marks);out.append(T+"end '%se'"%st[2])
            else: out.append(T+"end '%s'"%st[2])
        else:
            if k=='for': out.append(T+"for %s in %s '%s'"%(st[2][0][0],ex(st[3]),st[1]));body=st[4]
            elif k=='enum': out.append(T+"for (%s, %s) in %s.enumerated() '%s'"%(st[2][0][0],st[2][1][0],ex(st[3]),st[1]));body=st[4]
            elif k=='wt': out.append(T+"while true '%s'"%st[1]);body=st[5]
            elif k=='range': out.append(T+"for %s in 0 upto %s '%s'"%(st[2][0][0],'counted(%d, depth: 1)'%st[3] if st[4] else '%d as Count'%st[3],st[1]));body=st[5]
            else: out.append(T+"while %s < %s '%s'"%(st[2],'counted(%d, depth: 1)'%st[3] if st[4] else st[3],st[1]));body=st[5]
            emit(body,ind+1,out,marks);out.append(T+"end '%s'"%st[1])
class Brk(Exception):pass
class Cnt(Exception):pass
class Sim:
    def __init__(s): s.ev=[]
    def e(s,env,e):
        k=e[0]
        if k=='var': return env[e[1]]
        if k=='int': return e[1]
        if k=='add': return env[e[1]]+e[2]
        if k=='str': return ('S',e[1])
        if k=='fmt': return ('S','built %d text that is long enough to be out of line'%env[e[1]])
        if k=='mk': return ('U','circle',env[e[1]])
        if k=='arr': return ('A',)+tuple(ARRS[e[1]])
        if k=='shape': return ('U',)+SHAPES[e[1]]
        if k=='node': return ('U',)+NODES[e[1]]
    def mv(s,env,e):
        if e[0]=='var' and e[1][0]!='i' and e[1] not in TL.cl: env[e[1]]=None
    def c(s,env,c):
        if c[1] is None: return False
        v=env[c[1]];return v>c[2] if c[0]=='gt' else v==c[2] if c[0]=='eq' else v%2==0
    def run(s,b,env):
        mine=[]
        try:
            for st in b:
                k=st[0]
                if k=='mark': s.ev.append((st[1],dict(env)))
                elif k=='let': v=s.e(env,st[4]);s.mv(env,st[4]);env[st[1]]=v;mine.append(st[1])
                elif k=='call':
                    f,p=LV.d[st[1]];s.run(f,{p:s.e(env,st[2])})
                elif k=='set': v=s.e(env,st[2]);s.mv(env,st[2]);env[st[1]]=v
                elif k=='break': raise Brk
                elif k=='continue': raise Cnt
                elif k=='if': s.run(st[3] if s.c(env,st[1]) else (st[4] or []),env)
                else:
                    if k=='while':
                        def it():
                            while env[st[2]]<st[3]: yield {}
                        its=it();body=st[5]
                    elif k=='wt':
                        def it2():
                            while True: yield {}
                        its=it2();body=st[5]
                    elif k=='range': its=[{st[2][0][0]:i} for i in range(st[3])];body=st[5]
                    else:
                        arr=s.e(env,st[3])[1:]
                        its=[({st[2][0][0]:x} if k=='for' else {st[2][0][0]:i,st[2][1][0]:x}) for i,x in enumerate(arr)];body=st[4]
                    try:
                        for vs in its:
                            env.update(vs)
                            try: s.run(body,env)
                            except Cnt: pass
                            finally:
                                for v in vs: env.pop(v,None)
                    except Brk: pass
        finally:
            for v in mine: env.pop(v,None)
def shown(n):
    if n.get('unavailable'): return None
    d=str(n.get('display',n.get('value')));c=n.get('children') or n.get('fields') or []
    if n.get('kind')=='String': return ('S',d.rsplit(' (len=',1)[0][1:-1])
    if n.get('kind')=='Array': return ('A',)+tuple(int(x['display']) if x.get('display') else None for x in c)
    try: return int(d)
    except ValueError: return ('?',json.dumps(n))
def same(v,t):
    if isinstance(v,tuple) and v[0]=='?':
        if not isinstance(t,tuple) or t[0]!='U': return False
        return t[1] in v[1] and all(str(x) in v[1] for x in t[2:])
    return v==t
def one(seed,M,keep=False,verbose=False):
    TL.cl=set();TL.plain=set();TL.cast=set()
    for _ in range(25):
        r=attempt(seed,M,keep)
        if r[0]!='nocompile': return r
        m=re.search(r"use of moved value '(\w+)'",r[1])
        if m and m[1] not in TL.cl: TL.cl.add(m[1]);continue
        m=re.search(r"maxon:(\d+):\d+:.*this 'try'",r[1])
        if m and int(m[1]) not in TL.plain: TL.plain.add(int(m[1]));continue
        m=re.search(r"use '(\w+)\.clone\(\)'",r[1])
        if m and m[1] not in TL.cl: TL.cl.add(m[1]);continue
        m=re.search(r"maxon:(\d+):\d+:.*(?:as Type'|'as Count')",r[1])
        if m and int(m[1]) not in TL.cast: TL.cast.add(int(m[1]));continue
        return r
    return r
def attempt(seed,M,keep):
    g=Gen(seed);inner=g.r.random()<.5
    LV.d={};saved=g.budget
    for q in range(g.r.choice([0,1,1,2])):
        p='i_%d'%q;g.budget=g.r.randint(3,6);LV.d['leaf%d'%q]=(g.block([(p,'i',False)],2 if g.r.random()<.4 else 1,False,9),p);g.leaves=list(LV.d)
    g.budget=saved
    ps=[('ip','i',False),('sp','s',False)] if inner else []
    if inner and g.r.random()<.5: g.types+='s'
    b=g.block(ps,0,False,1)
    if not any(x[0]=='mark' for x in b[-1:]): b.append(g.mark(ps))
    out=(HEAD+'let loud = false\n').split('\n')
    marks={}
    for q,(lb,p) in LV.d.items():
        out.append('function %s(%s Count) returns Count'%(q,p));emit(lb,1,out,marks);out+=['\treturn %s'%p,"end '%s'"%q,'']
    if inner:
        rec=g.r.random()<.5
        out.append('function work(ip Count, sp String) returns Count');emit(b,1,out,marks);out+=['\treturn ip','end \'work\'','']
        out+=['function main() returns ExitCode','\t_ = work(1, sp: "%s")'%LONG[0],'\t_ = work(4, sp: "one")','\treturn 0',"end 'main'",'']
    else:
        out.append('function main() returns ExitCode');emit(b,1,out,marks);out+=['\treturn 0',"end 'main'",'']
    name='p%d'%seed; f=ROOT+'/'+name
    for l in TL.plain: out[l-1]=out[l-1].replace('= try ','= ').replace(' otherwise 0','')
    for l in TL.cast: out[l-1]=re.sub(r' = (.*)$',lambda m:' = '+m[1].replace(' otherwise',' as Count otherwise') if ' otherwise' in m[1] else ' = ('+m[1]+') as Count',out[l-1])
    open(f+'.maxon','w').write('\n'.join(out))
    r=subprocess.run([M,'build',f+'.maxon','--output='+f],capture_output=True,text=True)
    if r.returncode: 
        msg=(r.stdout+r.stderr).strip().split('\n')[0]; clean(f,keep); return ('nocompile',msg)
    r2=subprocess.run([M,'build',f+'.maxon','--no-debug-info','--output='+f+'.nd'],capture_output=True,text=True)
    if r2.returncode or open(f,'rb').read()!=open(f+'.nd','rb').read(): print(seed,'BINARY DIFFERS',r2.returncode,r2.stderr[:200])
    os.path.exists(f+'.nd') and os.remove(f+'.nd')
    s=Sim()
    if inner:
        s.run(b,{'ip':1,'sp':('S',LONG[0])});s.run(b,{'ip':4,'sp':('S','one')})
    else: s.run(b,{})
    if len(s.ev)>400: return clean(f,keep) or ('big',)
    cmds=';'.join('break %s.maxon:%d'%(name,l) for l in marks.values())+';run'+';locals;continue'*(4*len(s.ev)+2)
    open(f+'.cmds','w').write(cmds.replace(';','\n')+'\n')
    try: r=subprocess.run([M,'debug','--batch','--commands='+cmds,f],capture_output=True,text=True,timeout=120)
    except subprocess.TimeoutExpired: return ('timeout',)
    k=0;bad=[];line={l:m for m,l in marks.items()};cur=None;known=unk=0;seen=set()
    for l in r.stdout.split('\n'):
        try: e=json.loads(l)
        except Exception: continue
        if e['event']=='output':
            for t in e['text'].split('\n'):
                if t.startswith('K'): k+=1
        elif e['event']=='stop': cur=line.get(e.get('line'))
        elif e['event']=='locals' and cur is not None:
            if k>=len(s.ev): bad.append((seed,'stop past the end'));break
            m,env=s.ev[k]
            if m!=cur: continue
            seen.add(k);bad=[b for b in bad if b[1]!=k]
            for x in e['locals']:
                v=shown(x);n=x['name']
                if n not in env:
                    if v is not None and n.find('v')==1: bad.append((seed,k,m,n,'OUT OF SCOPE',v))
                elif env[n] is None: pass
                elif v is None: unk+=1
                elif not same(v,env[n]): bad.append((seed,k,m,n,v,env[n]))
                else: known+=1
    if k!=len(s.ev) and not bad: bad.append((seed,'ran',k,len(s.ev),r.stdout[-300:]+r.stderr[-300:]))
    if not bad: clean(f,keep)
    return ('bad' if bad else 'ok',known,unk,bad,len(seen),len(s.ev))
def clean(f,keep):
    if keep: return
    for x in('','.maxon','.mxdbg','.cmds'):
        try: os.remove(f+x)
        except OSError: pass
if __name__=='__main__':
    M=sys.argv[1];lo,hi=int(sys.argv[2]),int(sys.argv[3])
    import collections
    c=collections.Counter();K=U=0
    with ThreadPoolExecutor(int(os.environ.get('J','4'))) as p:
        for seed,r in zip(range(lo,hi),p.map(lambda s:one(s,M,keep=hi-lo==1),range(lo,hi))):
            c[r[0]]+=1
            if r[0]=='nocompile': c[re.sub(chr(39)+'.*','',r[1].split(': ',1)[-1])]+=1
            if r[0] in('ok','bad'): K+=r[1];U+=r[2];
            if r[0] in('ok','bad') and r[4]!=r[5]: c['unstopped marks']+=1
            if r[0]=='bad': print(seed,len(r[3]),r[3][:4])
    print({k:v for k,v in c.items() if len(k)<20},'known',K,'unavailable',U)
