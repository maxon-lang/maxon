# Runs each executable and holds it to the header of its case.
import glob, re, subprocess, sys
red = 0
for kind in ("old", "new"):
    for exe in sorted(glob.glob(f"probe/{kind}/*.exe")):
        src = open(exe[:-4] + ".maxon", encoding="utf-8").read()
        want = "".join(l + "\n" for l in re.findall(r"^//> ?(.*)$", src, re.M))
        errs = re.findall(r"^// expect-stderr: (.*)$", src, re.M)
        code = int((re.findall(r"^// expect-exit: (\d+)", src, re.M) or ["0"])[0])
        for run in range(5):
            try:
                r = subprocess.run([exe], capture_output=True, timeout=60)
                out, err, rc = r.stdout.decode(errors="replace").replace("\r\n", "\n"), r.stderr.decode(errors="replace"), r.returncode
            except subprocess.TimeoutExpired:
                out, err, rc = "", "timed out", -1
            ok = rc == code and out == want and all(e in err for e in errs)
            if not ok: break
        print(("PASS" if ok else "FAIL"), kind, exe.split("\\")[-1].split("/")[-1][:90], "exit", hex(rc & 0xffffffff))
        if "deepest" in exe or not ok: print("   " + "\n   ".join((err + ("" if ok else "\nstdout: " + out)).strip().splitlines()[:4])[:900])
        if not ok and kind == "new": red = 1
        sys.stdout.flush()
sys.exit(red)
