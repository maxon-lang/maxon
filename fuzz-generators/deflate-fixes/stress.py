import subprocess, sys
from tools import *
for seed in sys.argv[2:]:
    subprocess.run([sys.executable, "-I", S + "smallest/stress_gen.py", "400", seed], check=True)
    cs = [open(S + "smallest/rand/%d" % i, "rb").read() for i in range(400)]
    name = "stress" + seed
    write(cs, name)
    rows = pack(sys.argv[1], name, split=1)
    bad = check(sys.argv[1], name, cs, rows)
    files = []
    for row, s in zip(rows, streams(sys.argv[1], name)):
        f = D + "out/st.%s.%d.%s" % (seed, row[0], row[1]); open(f, "wb").write(s); files.append(f)
    got = subprocess.run([S + "matcher/go/flatebench", "inflate"] + files, capture_output=True, check=True).stdout
    print("Go reads the same:", got == b"".join(c for c in cs for _ in range(3)), "total", {e: sum(r[3] for r in rows if r[1] == e) for e in E})
    subprocess.run(["rm", "-f"] + files)
