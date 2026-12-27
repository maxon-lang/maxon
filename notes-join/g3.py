# random arguments with the value each must have: verdicts and types against 6e7bf6ee and 1349206e, types against values, runs against values, orders, call against array
import random,sys,itertools,pickle,collections
from diff import *
from extra import X
from marks_pre import MP
P2=PRE+EX+X+MP+'''function byt() returns Byte
	return 200
end 'byt'

'''
M=2**64-1
AL.update({"Amount":(0,100),"FullRangeInt":(-2**63,2**63-1),"Count":(0,M)})
AF={"Price","FullRangeFloat"}
class G:
  def __init__(s,seed,calls=True): s.R=random.Random(seed); s.calls=calls; s.heavy=len(sys.argv)>3
  def num(s,d=0):
    R=s.R
    base=[("3",3),("900",900),("-5",-5),("18446744073709551615",M),("'c'",99),("amt()",40),("word()",400),("big()",M-5),("neg()",-20),("k",77),("Colour.green",700),("col",700),("cold",-5),("Cold.plus",60),
      ("1.5",1.5),("price()",2.5),("amt() + 1",41),("tp.1",60),("(try xs.get(1) otherwise 0)",800),("(try [5, 900].get(1) otherwise 4)",900),("rec().get()",33),("(-neg())",20),("hi",M),("by",200),("900 as Other",900),
      ("0",0),("7",7),("ks",33),("larger(3, b: 1200)",1200),("larger(amt(), b: 9)",40),("(word() and 15)",0),("[4, 5].count()",2),("trunc(price())",2)]
    base+=[("200 as Byte",200),("by",200),("byt()",200),("400 as Word",400),("20 as Neg",20),("40 as Amount",40),("8 as Big",8),("900 as Other",900),("(col if yes() else byt())",700),("(col if yes() else amt())",700),("(cold if yes() else neg())",-5),("(byt() if yes() else 900)",200)]*2
    ints=[b for b in base if b[0] not in("1.5","price()")]
    r=R.random()
    if r<(.35 if s.heavy else .62) or d>2: return R.choice(ints if R.random()<.93 else base)
    if r<.72:
      a,b=s.num(d+1),s.num(d+1); y=R.random()<.5
      return ("(%s if %s else %s)"%(a[0],"yes()" if y else "not yes()",b[0]),(a if y else b)[1])
    if r<.8: return R.choice([("[(Option.none, 3), (nobf(), 900)].count()",2),("larger([(Option.none, 3), (nobf(), 5)].count(), b: 1)",2),("[function(a) gives a, wideF].count()",2)])
    if r<(.95 if s.heavy else .86) and s.calls and d<3:
      sh=R.choice(["(on","(fn","([on","C(on","S(on"] if s.heavy else ["(on","(fn","o","So"]); a,b=s.val(sh,2),s.val(sh,2); return ((R.choice(["pick(%s, b: %s).count()","[%s, %s].count()"]) if s.heavy else "pick(%s, b: %s).count()")%(a[0],b[0]),2)
    if r<.92: return ("wideF(5)",5)
    return R.choice(ints)
  def val(s,t,d=0):
    R=s.R; k=t[0]
    if d and R.random()<.09:
      a,b=s.val(t,d+1),s.val(t,d+1); y=R.random()<.5
      return ("(%s if %s else %s)"%(a[0],"yes()" if y else "not yes()",b[0]),(a if y else b)[1])
    if k=="n": return s.num(d)
    if k=="f": return R.choice([("wideF",35),("function(a) gives a mod 101",35),("function(a) gives 1",1),("(function(a) gives (a mod 7))",0),("function(a Other) gives a mod 101",35)])
    if k=="o":
      r=R.random()
      if r<.6: return ("Option.none",None)
      if r<.85: return ("nobf()",[1])
      return R.choice([("Option.some(true)",[1]),("(Option.none if yes() else nobf())",None)])
    if k=="S":
      if R.random()<.25: return ("Option.none",None)
      a=s.val(t[1:],d+1); return ("Option.some(%s)"%a[0],[a[1]])
    if k=="[":
      r=R.random()
      if r<.22: return ("Array.create(0)",("L",))
      n=1 if r<.7 else 2; v=[s.val(t[1:],d+1) for _ in range(n)]
      return ("[%s]"%", ".join(x[0] for x in v),("L",)+tuple(x[1] for x in v))
    if k=="C":
      a=s.val(t[1:],d+1); return ("Cell.make(%s)"%a[0],a[1])
    if k in"(D":
      (l,rr)=split(t[1:]); a,b=s.val(l,d+1),s.val(rr,d+1)
      if k=="(": return ("(%s, %s)"%(a[0],b[0]),(a[1],b[1]))
      f=R.random()
      if f<.6: return ("Duo.both(%s, second: %s)"%(a[0],b[0]),(a[1],b[1]))
      return ('Duo.fromName("both", first: %s, second: %s)'%(a[0],b[0]),(a[1],b[1]))
def ln(t):
  if t[0] in "nfo": return 1
  if t[0] in "S[C": return 1+ln(t[1:])
  a=ln(t[1:]); return 1+a+ln(t[1+a:])
def split(t): a=ln(t); return t[:a],t[a:]
cnt=itertools.count()
def emit(t,e,ind):
  i="\t"*ind; k=t[0]; u=next(cnt)
  if k=="n": return i+'print("{%s},")\n'%e
  if k=="f": return i+'show(%s)\n'%e
  if k=="o": return i+'print("{%s.isSome()},")\n'%e
  if k=="[": return i+'print("L")\n'+i+"for v%d in %s 'l%d'\n"%(u,e,u)+emit(t[1:],"v%d"%u,ind+1)+i+"end 'l%d'\n"%u
  if k=="C": return emit(t[1:],e+".item",ind)
  if k=="(": a,b=split(t[1:]); return emit(a,e+".0",ind)+emit(b,e+".1",ind)
  if k=="S": return i+"if %s.isSome() 's%d'\n"%(e,u)+i+"\tlet v%d = %s.clone().unwrap()\n"%(u,e)+emit(t[1:],"v%d"%u,ind+1)+i+"end 's%d' else 't%d'\n"%(u,u)+i+'\tprint("N,")\n'+i+"end 't%d'\n"%u
  if k=="D":
    a,b=split(t[1:]); return i+"let v%d = halves(%s.clone())\n"%(u,e)+emit(a,"v%d.0"%u,ind)+emit(b,"v%d.1"%u,ind)
def flat(t,v):
  k=t[0]
  if k in"nf": return [float(v)]
  if k=="o": return [v is not None]
  if k=="[": return ["L"]+[y for x in v[1:] for y in flat(t[1:],x)]
  if k=="C": return flat(t[1:],v)
  if k=="S": return ["N"] if v is None else flat(t[1:],v[0])
  a,b=split(t[1:]); return flat(a,v[0])+flat(b,v[1])
def outflat(o):
  r=[]
  for x in o.replace("L","L,").split(","):
    if x=="": continue
    x={"a":"97","c":"99","red":"5","green":"700","minus":"-5","plus":"60","three":"2"}.get(x,x)
    r.append(True if x=="true" else False if x=="false" else x if x in"LNX" else float(x))
  return r
def fits(t,v,ty):
  # is v a value of the type text ty; returns rest check
  ty=ty.strip()
  if ty[:1]=="(" and match(ty)==len(ty)-1 and len(parts(ty))==1: return fits(t,v,ty[1:-1])
  k=t[0]
  if k=="f": return True
  if k=="o": return ty.startswith("Option with")
  if k=="n":
    m=re.match(r"int\((-?\d+) to (-?\d+|u64\.max)\)$",ty)
    if m: return int(m[1])<=v<=(M if m[2]=="u64.max" else int(m[2])) and not isinstance(v,float)
    if ty in AF: return ty!="Price" or 0<=v<=10
    if ty=="Character": return v==99
    if ty in AL: return AL[ty][0]<=v<=AL[ty][1] and not isinstance(v,float)
    return None
  if k=="[": return ty.startswith("Array with ") and all(fits(t[1:],x,ty[11:]) for x in v[1:])
  if k=="C": return ty.startswith("Cell with ") and fits(t[1:],v,ty[10:])
  if k=="S": return ty.startswith("Option with ") and (v is None or fits(t[1:],v[0],ty[12:]))
  if k=="D": ty=ty[9:] if ty.startswith("Duo with ") else "?"
  p=parts(ty); 
  if not p or len(p)!=2: return None
  a,b=split(t[1:]); return fits(a,v[0],p[0]) and fits(b,v[1],p[1])
def match(s):
  d=0
  for i,c in enumerate(s):
    d+=(c=="(")-(c==")")
    if d==0: return i
def parts(s):
  if s[:1]!="(" or match(s)!=len(s)-1: return None
  s=s[1:-1]; out=[""]; d=0
  for c in s:
    d+=(c=="(")-(c==")")
    if c=="," and d==0: out.append("")
    else: out[-1]+=c
  return [x.strip() for x in out]
def prog(items,mode):
  src=P2; at=[]
  for i,(e,t) in enumerate(items):
    a=src.count("\n")+1
    used="".join("\t"+l.strip()+"\n" for l in SET.strip().split("\n") if re.search(r"\b%s\b"%l.split()[1],e))
    src+="function q%d()\n"%i+used+("\tmarked(%s)\n"%e if mode=="t" else emit("["+t,e,1)+'\tprint("|%d\\n")\n'%i)+"end 'q%d'\n\n"%i
    at.append((a,src.count("\n"),i))
  src+="function main() returns ExitCode\n"+("".join("\tq%d()\n"%i for i in range(len(items))) if mode!="t" else "")+"\treturn 0\nend 'main'\n"
  return src,at
def ask(name,items,mode,w):
  src,at=prog(items,mode); rc,o=run(name,src,"build" if mode=="t" else "execute",w); g={}
  for m in re.finditer(r"error (E\d+): .*?main\.maxon:(\d+):(\d+): (.*)",o):
    for a,b,i in at:
      if a<=int(m[2])<=b: g.setdefault(i,[]).append((m[1],int(m[3]),m[4])); break
    else: print("STRAY",m[0][:200])
  bad="panic" in o or rc not in(0,1) or (rc==1 and not g)
  return rc,o,g,bad
def types(name,items,w):
  rc,o,g,bad=ask(name,items,"t",w)
  if bad:
    if len(items)==1: return [("PANIC",o[:200])]
    h=len(items)//2; return types(name,items[:h],w)+types(name,items[h:],w)
  r=[]
  for i in range(len(items)):
    e=g.get(i,[]); m=[re.search(r"expected 'Marker', got '(.*)'$",x[2]) for x in e]
    r.append(("ok",m[0][1]) if len(e)==1 and m[0] else ("no","; ".join("%s@%d %s"%x for x in e)))
  return r
SHAPES=["(fn","(on","([on","S(on","(oSn","[(on","[(fn","D(onn","Dn(fn","C(fn","C(on","(f[n","(oDnn","So","Sn","(n(on","((ono","[[(on","D[nn","(CSnn","CSn","S(oSn","([n[n","(o(nn","DSnSn","[Sn","C[(fn","[(on","[(fn","[(o(nn","S(on","[S(on","[[(on"]
def main():
  seed=int(sys.argv[1]); n=int(sys.argv[2]); g=G(seed); R=g.R; items=[]
  for i in range(n):
    t=R.choice(SHAPES); m=R.choice([2,2,3]); vs=[g.val(t) for _ in range(m)]
    if len({v[0] for v in vs})<m: continue
    for p in itertools.permutations(range(m)):
      a=[vs[j] for j in p]; ex=[x[0] for x in a]; v=("L",)+tuple(x[1] for x in a)
      items.append(((i,"call",p),("pick(%s, b: %s)" if m==2 else "pick3(%s, b: %s, c: %s)")%tuple(ex),t,v))
      items.append(((i,"arr",p),"[%s]"%", ".join(ex),t,v))
      if m==2: items.append(((i,"deep",p),"deep(%s, b: [%s])"%(ex[0],ex[1]),t,("L",a[1][1],a[0][1])))
      if m==3: items.append(((i,"deep3",p),"deep(%s, b: [%s, %s])"%tuple(ex),t,("L",a[1][1],a[2][1],a[0][1])))
  st=collections.Counter(); res={}
  for z in range(0,len(items),150):
    ch=items[z:z+150]; its=[(x[1],x[2]) for x in ch]
    rs={w:types("g3-%d-%s"%(seed,w),its,w) for w in("new","mid","old")}
    acc=[]
    for i,x in enumerate(ch):
      nw,md,ol=(rs[w][i] for w in("new","mid","old")); res[x[0]]=(x[1],nw,md,ol)
      st[nw[0]]+=1
      if nw[0]=="PANIC": print("PANIC",x[1],nw[1])
      if ol[0]=="ok" and nw!=ol: st["oldok" if nw[0]!="ok" else "oldty"]+=1; print("OLDOK",x[0][1],x[1],"\n    old",ol[1],"\n    mid",md[1][:200],"\n    new",nw[0],nw[1][:250])
      elif md[0]=="ok" and nw!=md: st["midok" if nw[0]!="ok" else "midty"]+=1; print("MIDOK",x[0][1],x[1],"\n    mid",md[1],"\n    new",nw[1][:250])
      if nw[0]=="ok":
        f=fits("["+x[2],x[3],nw[1])
        if not f: print("TYPE",f,x[1],nw[1],x[3])
        acc.append(x)
    for tries in range(3):
      rc,o,g2,bad=ask("g3r-%d"%seed,[(x[1],x[2]) for x in acc],"r","new")
      if not g2: break
      for i,e in g2.items():
        st["late"]+=1; res[acc[i][0]]=(acc[i][1],("late",str(e)))+res[acc[i][0]][2:]
        if e[0][0] not in("E3057",): print("LATE",acc[i][1],e[0])
      acc=[x for i,x in enumerate(acc) if i not in g2]
    ls=[l for l in o.split("\n") if "|" in l]
    if rc or len(ls)!=len(acc): print("RUN",rc,len(ls),len(acc),o[-300:])
    else:
      for x,l in zip(acc,ls):
        try: ok=outflat(l.split("|")[0])==flat("["+x[2],x[3])
        except Exception as ex: ok=False
        st["ran"]+=1
        if not ok: print("VALUE",x[1],l,flat("["+x[2],x[3]))
  by=collections.defaultdict(dict)
  for (i,f,p),v in res.items(): by[(i,f)][p]=v
  for k,d in by.items():
    if len({(v[1][0],v[1][1] if v[1][0]=="ok" else "") for v in d.values()})>1:
      st["order"]+=1; print("ORDER",k)
      for v in d.values(): print("    ",v[0],"\n        ",v[1][0],v[1][1][:200])
  for (i,f) in list(by):
    if f!="call": continue
    p=min(by[(i,f)]); c=by[(i,"call")][p]; a=by[(i,"arr")][p]
    if (c[1][0]=="ok")!=(a[1][0]=="ok"): st["callarr"]+=1; print("CALLARR",c[0],"\n    call",c[1][0],c[1][1][:220],"\n    arr",a[1][0],a[1][1][:220])
  print("STATS",seed,len(items),dict(st))
if __name__=="__main__": main()
