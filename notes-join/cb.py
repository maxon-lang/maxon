# fin against a375 for calls, against mid (1349206e) for arrays, maps and branches: code, place, text and type found
import sys,re,random,itertools,collections
import g; g.C.clear(); g.C.update(old="TREES/1132",a375="TREES/a375",mid="TREES/1131/temp/843/base",fin="TREES/back")
import diff,sys_
from extra import X
from marks_pre import MP
mode=sys.argv[1]; seed=sys.argv[2] if len(sys.argv)>2 else "0"
BY="function byt() returns Byte\n\treturn 200\nend 'byt'\n\nfunction sayz(consumes a T) uses T returns T where T implements Droppable\n\treturn a\nend 'sayz'\n\n"
P2=g.PRE+sys_.EX+X+MP+BY
def one(items,w,tag):
  src=P2; at=[]
  for i,e in enumerate(items):
    a=src.count("\n")+1
    used="".join("\t"+l.strip()+"\n" for l in (diff.SET+sys_.SET2).strip().split("\n") if re.search(r"\b%s\b"%l.split()[1],e))
    src+="function q%d()\n"%i+used+("\tlet vv = %s\n\tmarked(vv)\nend 'q%d'\n\n" if e[0]=="(" else "\tmarked(%s)\nend 'q%d'\n\n")%(e,i); at.append((a,a+used.count("\n"),src.count("\n"),i))
  src+="function main() returns ExitCode\n\treturn 0\nend 'main'\n"
  rc,o=g.run("cb-%s-%s"%(tag,w),src,"build",w); r=[[] for _ in items]
  if rc not in(0,1) or "panic" in o or "hidden" in o:
    if len(items)==1: return ["PANIC "+re.sub(r"main\.maxon:\d+:","",next((l for l in o.splitlines() if "panic" in l or "hidden" in l),o[:200]))[:200]]
    h=len(items)//2; return one(items[:h],w,tag)+one(items[h:],w,tag)
  for l in o.splitlines():
    m=re.match(r"error (E\d+): .*?main\.maxon:(\d+):(\d+): (.*)",l)
    if not m: continue
    for a,b,c,i in at:
      if a<=int(m[2])<=c: r[i].append("%s@%s %s"%(m[1],m[3],m[4])); break
  return [re.sub(r"^E3005@2 .*expected 'Marker', got ","TYPE ",x[0]) if len(x)==1 else " ;; ".join(x) or "NOERR" for x in r]
def forms(vs,R):
  m=len(vs); out=[]
  if m==2:
    x,y=vs
    out+=[("call","pick(%s, b: %s)"%(x,y)),("call","deep(%s, b: [%s])"%(x,y)),("call","deepo(%s, b: Option.some(%s))"%(x,y)),("call","deept(%s, b: (%s, 3), c: 4)"%(x,y)),("call","deepb(%s, b: Cell.make(%s))"%(x,y)),("call","Duo.both(%s, second: %s)"%(x,y)),("call",'Duo.fromName("both", first: %s, second: %s)'%(x,y)),("call","pick([%s], b: [%s])"%(x,y))]
  if m==3: out+=[("call","pick3(%s, b: %s, c: %s)"%tuple(vs)),("call","deep(%s, b: [%s, %s])"%tuple(vs))]
  out+=[("arr","["+", ".join(vs)+"]"),("map","["+", ".join('"%d": %s'%(i,v) for i,v in enumerate(vs))+"]")]
  if m==2: out+=[("arr","[[%s], [%s]]"%(x,y)),("branch","(%s if yes() else %s)"%(x,y)),("branch","(try [%s].get(0) otherwise %s)"%(x,y))]
  else: out+=[("branch","(%s if yes() else (%s if not yes() else %s))"%tuple(vs)),("arr","[[%s, %s], [%s]]"%tuple(vs))]
  return out
items=[]
if mode=="sys":
  for sh in sys.argv[3:]:
    P=[("900",0),("amt()",0),("neg()",0),("'c'",0),("col",0),("big()",0),("1.5",0),("\"s\"",0)]
    for it in sys_.progs(sh,P,sys_.NUM+[("true",1),("unknown(3)",1),("18446744073709551615",1)]): items.append(({"call":"call"}.get(it[0][4],it[0][4]),it[1]))
else:
  sys.argv=["x","0","0"]+(["h"] if mode=="calls" else [])
  import g3,rnd
  R=random.Random(int(seed)); G=g3.G(int(seed)); G.R=R; G.calls=mode=="calls"; rnd.R=R
  base=G.num
  if not G.calls:
    def num(d=0):
      while True:
        v=base(d)
        if not re.search(r"(pick|larger)\(|\]\.count",v[0]): return v
    G.num=num
  n=int(__import__("os").environ.get("N","300"))
  for i in range(n):
    m=R.choice([2,2,3])
    if R.random()<.5: t=R.choice(g3.SHAPES); vs=[G.val(t)[0] for _ in range(m)]
    else: t=R.choice(rnd.KIND); vs=[rnd.w(t) for _ in range(m)]
    if R.random()<.12: vs[R.randrange(m)]=R.choice(['"s"',"(3, 4)","5","(nobf(), unknown(3))","(Option.none, unknown(3))","(function(a) gives a, unknown(3))","unknown(4)","(Option.none, \"s\")","(Option.none, true)"])
    if len(set(vs))<m: continue
    ps=list(itertools.permutations(vs))
    for p in ps if m==2 else R.sample(ps,3): items+=forms(list(p),R)
st=collections.Counter()
for z in range(0,len(items),150):
  ch=items[z:z+150]; ex=[c[1] for c in ch]; tag=mode+seed
  A={w:one(ex,w,tag) for w in ("fin","a375","mid")}
  for i,(k,e) in enumerate(ch):
    f,a,m=(A[w][i] for w in("fin","a375","mid")); ref=a if k=="call" else m
    st[k]+=1
    if f.startswith("TYPE"): st[k+"-accepted"]+=1
    if a!=m: st[k+"-refs-differ"]+=1
    if f!=ref:
      other=m if k=="call" else a
      c="AS-OTHER" if f==other else "NEITHER"; st[k+"-"+c]+=1
      print("%s %s | %s\n    fin  %s\n    a375 %s\n    mid  %s"%(c,k,e,f[:400],a[:400],m[:400]))
print("STATS",mode,seed,len(items),dict(sorted(st.items())))
