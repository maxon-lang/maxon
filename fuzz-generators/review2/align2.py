
"""Short coded blocks before stored ones, for a stored block at every alignment; all 286 symbols in one block."""
import random
from drv import run
from analyze import blocks
r=random.Random(5); C=[];N=[]
for k in range(60):
    C.append(bytes(r.choice(b"ab") for _ in range(16384*8+k*7))[:65535]+r.randbytes(65535+k)+b"z"*(k*40)+r.randbytes(20000)); N.append("a%d"%k)
for k in range(10):
    out=bytearray(range(256))*3
    J=[(261,1+d) for d in range(4)]+[(l,r.randrange(1,700)) for l in range(4,259)]; r.shuffle(J)
    for l,d in J:
        out+=r.randbytes(2)
        for _ in range(l): out.append(out[-d])
    C.append(bytes(out)); N.append("s%d"%k)
R=run(C,"align2",N,quiet=True)
al={0:set(),1:set(),2:set()}; nl=0
for i,row in enumerate(R):
    if i<60 and i%4: continue
    for e in range(3):
        for B in blocks(row[e]):
            if B["kind"]==0: al[e].add(B["start"]%8)
            nl=max(nl,B.get("nl",0))
print(al,nl)

