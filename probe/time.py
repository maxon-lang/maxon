import subprocess, time, statistics
for name, args in (("churn", ["200000"]), ("osc", [])):
    t = {"base": [], "new": []}
    for i in range(21):
        for w in (("base", "new") if i % 2 else ("new", "base")):
            s = time.perf_counter(); r = subprocess.run([f"probe/time/{name}-{w}.exe", *args], capture_output=True); t[w].append((time.perf_counter() - s) * 1000)
            assert r.returncode == 0, r
    print("TIME", name, *(f"{w}: least {min(v):.1f} median {statistics.median(v):.1f} ms" for w, v in t.items()))
