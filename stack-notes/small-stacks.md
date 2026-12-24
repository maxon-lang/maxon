# Small fixed stacks: a measuring device, never to land

It answers one question: what a green thread costs when its stack is a small slot of a shared region instead of a 256 MiB
mapping of its own. The stacks cannot grow, so its figures are an estimate of a design with growing stacks, not a
measurement of one. An overflow is not a clean error on every target. Do not merge it, and do not build on it.

Based on main at `3af0ccff`.

| | x64-linux | x64-windows |
|---|---|---|
| slot | 4 KiB | 16 KiB, since an exception is dispatched on the running stack |
| region | 8 GiB mapped once, `NORESERVE` | 8 GiB reserved once, committed 1 MiB at a time |
| guard | none | none |
| entry check | yes, with `MAXON_PROBE_STACK=1` | none |
| what was run | built and measured | cross-built and linked only, **never run** |

A slot is never given back. Threads of the program's own (`main`'s and the workers') keep their 256 MiB stacks.

## Windows commands

The Windows arm is in `runtime/` alone, so the compiler of `main` builds both arms: a compiler reads the `runtime/` found
by walking up from its own executable. Do not build the compiler from this branch on Windows: it would run its own green
threads on 16 KiB slots.

```powershell
git worktree add ..\churn-main 3af0ccff
git worktree add ..\churn-small wip/718-small-stacks
$env:MAXON_RUN_CACHE_ROOT = 'off'

# the unchanged arm
cd ..\churn-main
.\tools\gate.ps1 build
New-Item -ItemType Directory -Force temp\718
.\maxon-bin\.maxon\maxon.exe build bench\concurrency\coroutine-churn.maxon --output=temp\718\churn-main.exe

# this arm: the same compiler, copied into this tree so that it reads this tree's runtime\
cd ..\churn-small
New-Item -ItemType Directory -Force temp\718
Copy-Item ..\churn-main\maxon-bin\.maxon\maxon.exe temp\718\maxon.exe
.\temp\718\maxon.exe build bench\concurrency\coroutine-churn.maxon --output=temp\718\churn-small.exe

# the two programs must differ
Get-FileHash ..\churn-main\temp\718\churn-main.exe, temp\718\churn-small.exe

foreach ($n in 10000, 20000, 40000, 80000) {
    foreach ($exe in '..\churn-main\temp\718\churn-main.exe', '.\temp\718\churn-small.exe') {
        1..5 | ForEach-Object {
            $t = Measure-Command { $out = & $exe $n }
            "$exe $n $($t.TotalMilliseconds) ms: $out"
        }
    }
}
```

Each run must print `coroutine-churn S`, where S is 49995000, 199990000, 799980000 and 3199960000 for the four counts.
All coroutines are alive at once. At 80,000 the slots commit about 1.25 GiB.

## What a crash of this arm would mean

It was never run on Windows, so a fault there is first a fault of the device, and says nothing about growing stacks.

- With no guard page, a stack that passes its slot writes into the slot below, another thread's stack and the record at
  its top. That shows as an access violation anywhere, a hang, or a wrong sum, not as a stack overflow. The likely causes
  are a system call or an exception dispatch deeper than what is left of 16 KiB.
- `probe: cannot reserve the region of stacks`: the fixed address of the region was taken.
- An out-of-memory fatal: the system refused to commit another step of the region.

## x64-linux

The check is in the compiler and the slots are in `runtime/`, and the compiler must not run on the slots itself. So build
it against main's `runtime/`, then build the programs against this branch's:

```sh
git checkout 3af0ccff -- runtime && ./tools/gate.sh build && mkdir -p temp/718 && cp maxon-bin/.maxon/maxon temp/718/maxon
git checkout HEAD -- runtime
MAXON_RUN_CACHE_ROOT=off MAXON_PROBE_STACK=1 temp/718/maxon build bench/concurrency/coroutine-churn.maxon --output=temp/718/churn-small
```

A failed check ends the program with `panic: stack overflow (probe check)`. A 2 KiB slot runs the programs of
`bench/concurrency` and fails in `HttpClient.send`, whose coroutine parks 1,464 bytes deep under the check's 928 bytes of
room.

Measured on x64-linux with the default `vm.max_map_count` (medians of 5 runs; memory with every thread parked in a
sleep):

| | main | this arm, 4 KiB |
|---|---|---|
| coroutine-churn 10,000 | 0.218 s | 0.034 s |
| coroutine-churn 30,000 | 0.682 s | 0.111 s |
| coroutine-churn 80,000 | fails: `cannot guard a green thread's stack` | 0.254 s |
| 10,000 parked: resident + page tables | 49 MiB + 49 MiB, 20,032 mappings | 48 MiB + 0.2 MiB, 31 mappings |
| 100,000 parked | cannot be made | 472 MiB + 1 MiB, 37 mappings |
