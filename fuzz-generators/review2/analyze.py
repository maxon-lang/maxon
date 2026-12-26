"""Blocks of a raw deflate stream: kind, tokens, code lengths and the bits a word of the writer holds after a distance."""
LB=[3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258]
LE=[0,0,0,0,0,0,0,0,1,1,1,1,2,2,2,2,3,3,3,3,4,4,4,4,5,5,5,5,0]
DB=[1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073,4097,6145,8193,12289,16385,24577]
DE=[0,0,0,0,1,1,2,2,3,3,4,4,5,5,6,6,7,7,8,8,9,9,10,10,11,11,12,12,13,13]
OR=[16,17,18,0,8,7,9,6,10,5,11,4,12,3,13,2,14,1,15]
class R:
    def __init__(s,b): s.v=b; s.p=0
    def bits(s,n):
        x=0
        for i in range(n):
            x|=((s.v[s.p>>3]>>(s.p&7))&1)<<i; s.p+=1
        return x
    def sym(s,t):
        c=1
        while True:
            c=c<<1|((s.v[s.p>>3]>>(s.p&7))&1); s.p+=1
            if c in t: return t[c]
            if c>1<<16: raise ValueError("code")
def table(ls):
    t={}; code=0
    for n in range(1,16):
        for s,l in enumerate(ls):
            if l==n: t[1<<n|code]=s; code+=1
        code<<=1
    return t
def blocks(b, limit=None):
    r=R(b); out=[]
    while True:
        st=r.p; last=r.bits(1); k=r.bits(2); B=dict(kind=k,start=st,last=last,held=0,lits=0,matches=0,bytes=0,dists=set())
        if k==0:
            r.p=(r.p+7)&~7; n=r.bits(16); m=r.bits(16); assert n^m==65535
            r.p+=8*n; B['bytes']=n
        else:
            if k==1: ll=[8]*144+[9]*112+[7]*24+[8]*8; dl=[5]*32
            else:
                a=r.bits(5)+257; d=r.bits(5)+1; c=r.bits(4)+4; cl=[0]*19
                for i in range(c): cl[OR[i]]=r.bits(3)
                B['clmax']=max(cl); t=table(cl); L=[]
                while len(L)<a+d:
                    s=r.sym(t)
                    if s<16: L.append(s)
                    elif s==16: L+=[L[-1]]*(3+r.bits(2))
                    elif s==17: L+=[0]*(3+r.bits(3))
                    else: L+=[0]*(11+r.bits(7))
                ll=L[:a]; dl=L[a:]; B['nl']=sum(x>0 for x in ll); B['nd']=sum(x>0 for x in dl)
            B['lmax']=max(ll); B['dmax']=max(dl)
            lt=table(ll); dt=table(dl); held=r.p&7; run=[]
            while True:
                s=r.sym(lt)
                if s<256: run.append(ll[s]); B['lits']+=1; B['bytes']+=1; continue
                h=held
                h&=7
                i=0
                while len(run)-i>=3: h=(h+sum(run[i:i+3]))&7; i+=3
                h+=sum(run[i:]); run=[]
                if s==256: break
                s-=257; h+=ll[s+257]+LE[s]; n=LB[s]+r.bits(LE[s])
                if h>36: h&=7
                D=r.sym(dt); r.bits(DE[D]); h+=dl[D]+DE[D]; B['held']=max(B['held'],h); held=h
                B['dists'].add(D); B['matches']+=1; B['bytes']+=n
        out.append(B)
        if last: break
        if limit and len(out)>=limit: break
    return out
