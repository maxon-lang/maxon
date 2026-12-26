import zlib, random, struct, sys, subprocess, os

class Bits:
    def __init__(s): s.b=[]
    def w(s,v,n):
        for i in range(n): s.b.append((v>>i)&1)
        return s
    def c(s,v,n):
        for i in reversed(range(n)): s.b.append((v>>i)&1)
        return s
    def align(s):
        while len(s.b)%8: s.b.append(0)
        return s
    def raw(s,data):
        s.align()
        for x in data: s.w(x,8)
    def out(s):
        s.align()
        return bytes(sum(s.b[i+j]<<j for j in range(8)) for i in range(0,len(s.b),8))

LB=[3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258]
LE=[0]*8+[1]*4+[2]*4+[3]*4+[4]*4+[5]*4+[0]
DB=[1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073,4097,6145,8193,12289,16385,24577]
DE=[0,0,0,0]+[i//2 for i in range(2,28)]
ORD=[16,17,18,0,8,7,9,6,10,5,11,4,12,3,13,2,14,1,15]

def codes(lens):
    cnt=[0]*17
    for l in lens: cnt[l]+=1
    cnt[0]=0; nxt=[0]*17; c=0
    for b in range(1,17):
        c=(c+cnt[b-1])<<1; nxt[b]=c
    r=[]
    for l in lens:
        r.append((nxt[l],l));
        if l: nxt[l]+=1
    return r

def randlens(rng,n,maxb,force=()):
    """A complete random code over some of n symbols, with lengths up to maxb."""
    leaves=[0]
    k=rng.randint(max(2,len(force)),n)
    while len(leaves)<k:
        i=rng.randrange(len(leaves)) if rng.random()<.5 else leaves.index(max(leaves)) if rng.random()<.5 else leaves.index(min(leaves))
        if leaves[i]>=maxb:
            i=leaves.index(min(leaves))
            if leaves[i]>=maxb: break
        l=leaves.pop(i); leaves+= [l+1,l+1]
    rest=[s for s in range(n) if s not in force]; rng.shuffle(rest)
    syms=list(force)+rest[:len(leaves)-len(force)]
    rng.shuffle(syms)
    lens=[0]*n
    for s,l in zip(syms,leaves): lens[s]=l
    return lens

def dynheader(rng,B,ll,dl):
    n=len(ll); d=len(dl); seq=ll+dl; i=0; toks=[]
    while i<len(seq):
        v=seq[i]; run=1
        while i+run<len(seq) and seq[i+run]==v: run+=1
        if v==0 and run>=3 and rng.random()<.9:
            r=min(run,138)
            if rng.random()<.2: r=rng.randint(3,r)
            toks.append((17,r-3,3) if r<=10 else (18,r-11,7)); i+=r
        elif i>0 and seq[i-1]==v and run>=3 and rng.random()<.9:
            r=min(run,6); toks.append((16,r-3,2)); i+=r
        else: toks.append((v,0,0)); i+=1
    used=set(t[0] for t in toks)
    force=tuple(used)
    while True:
        if len(used)==1: force=tuple(used)+((1,) if 1 not in used else (2,))
        cl=randlens(rng,19,7,force)
        if all(cl[u] for u in used): break
    order=[cl[s] for s in ORD]
    k=19
    while k>4 and order[k-1]==0: k-=1
    k=rng.randint(k,19)
    B.w(n-257,5).w(d-1,5).w(k-4,4)
    for x in order[:k]: B.w(x,3)
    cc=codes(cl)
    for s,e,w in toks: B.c(*cc[s]); B.w(e,w)

def synth(rng):
    """A random valid stream with every block kind, long codes, far distances and empty blocks."""
    B=Bits(); out=bytearray(); nb=rng.randint(1,8)
    for b in range(nb):
        last=b==nb-1; kind=rng.choice([0,1,2,2,2,2])
        B.w(last,1).w(kind,2)
        if kind==0:
            n=rng.choice([0,0,1,7,8,9,300,rng.randint(0,2000),65535 if rng.random()<.1 else 5])
            data=rng.randbytes(n); B.align(); B.w(n,16).w(n^65535,16); B.raw(data); out+=data; continue
        if kind==1:
            ll=[8]*144+[9]*112+[7]*24+[8]*8; dl=[5]*32
        else:
            ll=randlens(rng,rng.randint(257,286),rng.choice([9,10,11,12,15,15]),(256,))
            m=rng.random(); n=rng.randint(1,30)
            if m<.1: dl=[0]*n
            elif m<.25: dl=[0]*n; dl[rng.randrange(n)]=1
            elif n>=2: dl=randlens(rng,n,rng.choice([7,8,9,12,15]))
            else: dl=[1]
            dynheader(rng,B,ll,dl)
        lc=codes(ll); dc=codes(dl)
        lits=[s for s in range(256) if ll[s]]
        lens=[s for s in range(257,min(286,len(ll))) if ll[s]]
        ds=[s for s in range(min(30,len(dl))) if dl[s]]
        for _ in range(rng.choice([0,1,5,rng.randint(0,800)])):
            if lens and ds and rng.random()<.5 and len(out)>0:
                d=rng.choice(ds)
                if DB[d]>min(len(out),32768):
                    ok=[x for x in ds if DB[x]<=len(out)]
                    if not ok: continue
                    d=rng.choice(ok)
                e=rng.choice([0,(1<<DE[d])-1,rng.randrange(1<<DE[d])])
                if DB[d]+e>len(out): e=0
                s=rng.choice(lens); x=rng.choice([0,(1<<LE[s-257])-1,rng.randrange(1<<LE[s-257])])
                B.c(*lc[s]); B.w(x,LE[s-257]); B.c(*dc[d]); B.w(e,DE[d])
                dist=DB[d]+e
                for _ in range(LB[s-257]+x): out.append(out[-dist])
            elif lits:
                s=rng.choice(lits); B.c(*lc[s]); out.append(s)
        B.c(*lc[256])
    return B.out(),bytes(out)

WORDS=[b'the ',b'of ',b'and ',b'compress',b'window ',b'\n',b'block',b'0123456789']
def content(rng):
    m=rng.randrange(7); n=rng.choice([0,1,2,10,300,3000,40000,rng.randint(0,200000)])
    if m==0: return rng.randbytes(n)
    if m==1: return bytes(n)
    if m==2: return b''.join(rng.choice(WORDS) for _ in range(n//5))[:n]
    if m==3: p=rng.randbytes(rng.choice([1,2,3,5,7,8,9,255,32767,32768,32506])); return (p*(n//len(p)+1))[:n]
    if m==4: return bytes(rng.choice(b'abcd') for _ in range(n//4))
    if m==5: return b''.join(rng.randbytes(50)+bytes(rng.randrange(400)) for _ in range(n//300))
    return b''.join(bytes([rng.randrange(256)])*rng.randrange(1,20) for _ in range(n//10))

def pack(rng,data,wbits):
    c=zlib.compressobj(rng.randint(0,9),8,wbits,rng.randint(1,9),rng.choice([0,1,2,3,4]))
    out=b''; i=0
    while i<len(data):
        k=rng.randint(1,max(1,len(data))); out+=c.compress(data[i:i+k]); i+=k
        if rng.random()<.6: out+=c.flush(rng.choice([zlib.Z_SYNC_FLUSH,zlib.Z_FULL_FLUSH,zlib.Z_PARTIAL_FLUSH,zlib.Z_BLOCK]))
    return out+c.flush()

def header(rng):
    f=rng.choice([0,rng.randrange(32),rng.randrange(32)]); h=bytes([0x1f,0x8b,8,f])+rng.randbytes(6)
    if f&4: x=rng.randbytes(rng.choice([0,1,5,300])); h+=struct.pack('<H',len(x))+x
    if f&8: h+=b'n'*rng.choice([0,3,2000])+b'\0'
    if f&16: h+=b'comment\0'
    if f&2: h+=struct.pack('<H',zlib.crc32(h)&65535)
    return h

def member(rng):
    if rng.random()<.4: s,d=synth(rng)
    else: d=content(rng)[:20000] ; s=pack(rng,d,-15)
    return header(rng)+s+struct.pack('<II',zlib.crc32(d),len(d)&0xffffffff)

def mutate(rng,b):
    b=bytearray(b)
    if not b: return bytes(b)
    m=rng.randrange(5)
    if m==0: return bytes(b[:rng.randrange(len(b))])
    hi=len(b) if rng.random()<.5 else min(len(b),40)
    if m==1: b[rng.randrange(hi)]^=1<<rng.randrange(8)
    elif m==2: b[rng.randrange(hi)]=rng.randrange(256)
    elif m==3: i=rng.randrange(hi); del b[i:i+rng.randint(1,4)]
    else: i=rng.randrange(hi); b[i:i]=rng.randbytes(rng.randint(1,4))
    return bytes(b)

def reference(kind,data):
    """(status, content or None): content None where zlib keeps it back. 0 ok, 1 cut, 2 bad"""
    out=b''; rest=data; first=True
    while True:
        d=zlib.decompressobj(-15 if kind==0 else 31)
        try: out+=d.decompress(rest)
        except zlib.error as e:
            return 2,str(e),out
        if not d.eof: return 1,'cut',out
        if kind==0 or not d.unused_data: return 0,'ok',out
        rest=d.unused_data

if __name__=='__main__':
    seed=int(sys.argv[1]); n=int(sys.argv[2]); cfg=sys.argv[3]; kindsel=sys.argv[4] if len(sys.argv)>4 else 'mix'
    rng=random.Random(seed); cases=[]
    for i in range(n):
        kind=rng.randrange(2) if kindsel=='mix' else int(kindsel)
        if kind==0:
            if rng.random()<.6: s,d=synth(rng); r=zlib.decompressobj(-15); g=r.decompress(s); assert g==d and r.eof
            else: s=pack(rng,content(rng),-15)
        else: s=b''.join(member(rng) for _ in range(rng.choice([1,1,2,3])))
        if rng.random()<.6: s=mutate(rng,s)
        cases.append((kind,s))
    base='/home/user/maxon/temp/763-review/c%d'%seed
    open(base+'.in','wb').write(b''.join(bytes([k])+struct.pack('<I',len(s))+s for k,s in cases))
    p=subprocess.run(['/home/user/maxon/temp/763-review/diff',base+'.in',base+'.out',str(seed),cfg],capture_output=True,text=True)
    print(p.returncode,p.stdout[-3000:],p.stderr[-1500:])
    o=open(base+'.out','rb').read(); at=0; stats={}; bad=0
    for i,(k,s) in enumerate(cases):
        st=o[at]; l=struct.unpack('<I',o[at+1:at+5])[0]; got=o[at+5:at+5+l]; at+=5+l
        w,why,exp=reference(k,s)
        m={0:0,1:1}.get(st,2)
        stats[(k,m,w)]=stats.get((k,m,w),0)+1
        good = m==w and (got==exp if w<2 else got.startswith(exp))
        if not good:
            bad+=1
            if bad<=12: print('DIFF case',i,'kind',k,'maxon',st,len(got),'zlib',w,why,len(exp),'hex',s[:60].hex())
    assert at==len(o)
    print(stats,'differences',bad)
    if not bad and p.returncode==0 and len(sys.argv)<6: os.remove(base+'.in'); os.remove(base+'.out')
