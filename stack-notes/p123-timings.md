# Timings on Windows: calls on the worker's stack, stops in 512 bytes, frames by distance

Not for main. Two trees, `base` at c3530a5e and `new` at this branch (three changes above it), each built with `.\tools\gate.ps1 build`. Run it on a quiet
machine from the directory that holds both. It takes the arms in turn, and one run of each is thrown away.

```powershell
$env:MAXON_RUN_CACHE_ROOT = 'off'
$arms = 'base', 'new'
$programs = @(
    @('coroutine-churn', '20000'), @('fan-in', '20000'), @('ping-pong', '2000000'), @('shared-counter', '20000'),
    @('spawn-many', '1000000'), @('thread-ring', '5000000'), @('worker-pool', '4096', '1000000'))
foreach ($a in $arms) {
    New-Item -ItemType Directory -Force "$a\temp\t" | Out-Null
    foreach ($p in $programs) { & ".\$a\maxon-bin\.maxon\maxon.exe" build "$a\bench\concurrency\$($p[0]).maxon" "--output=$a\temp\t\$($p[0]).exe" }
}
$rows = foreach ($round in 0..7) {
    foreach ($p in $programs) {
        $order = if ($round % 2) { 'new', 'base' } else { $arms }
        foreach ($a in $order) {
            $rest = @($p | Select-Object -Skip 1)
            $ms = (Measure-Command { & ".\$a\temp\t\$($p[0]).exe" @rest | Out-Null }).TotalMilliseconds
            if ($LASTEXITCODE) { throw "${a}: $($p[0]) failed" }
            if ($round) { [pscustomobject]@{ program = $p[0]; arm = $a; ms = $ms } }
        }
    }
}
# the compiler of each arm checks its own tree: it refuses the other's, which lies outside its library
$rows += foreach ($round in 0..5) {
    $order = if ($round % 2) { 'new', 'base' } else { $arms }
    foreach ($a in $order) {
        Push-Location $a
        $ms = (Measure-Command { & .\maxon-bin\.maxon\maxon.exe check maxon-bin | Out-Null }).TotalMilliseconds
        if ($LASTEXITCODE) { throw "${a}: check failed" }
        Pop-Location
        if ($round) { [pscustomobject]@{ program = 'check maxon-bin'; arm = $a; ms = $ms } }
    }
}
$rows | Group-Object program, arm | ForEach-Object {
    $v = @($_.Group.ms | Sort-Object)
    '{0,-28} median {1,8:n0}  min {2,8:n0}  max {3,8:n0}' -f $_.Name, $v[[int][math]::Floor($v.Count / 2)], $v[0], $v[-1]
}
```

The sources of the two trees differ by the three changes, so a difference under 1% in `check maxon-bin` says nothing.
Each program checks its own answer and fails with another exit code. The self compile proper is `.\tools\gate.ps1 selftime` in each tree, with a table outside of it:
`--table=<copy of docs\self-compile-times.md> --note=<arm>`.

What is looked for: more than 3% in a program that calls the system or switches much (`ping-pong`, `thread-ring`, `shared-counter`), since each host call costs about 3 ns
more and each switch makes two more tests.
