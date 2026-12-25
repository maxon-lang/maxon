# Windows' exception and APC dispatch on a stack outside the TEB's bounds: a probe

This is not for main. It asks, before stacks that grow are built, what Windows does on a green thread's stack that is small,
lies in a committed block without a guard page, and is outside the bounds the TEB holds (those of the worker's stack).

## What the probe does

`tests/runtime/probe-faults-and-apcs-on-a-hand-made-stack-on-windows.maxon` switches main's green thread to a hand-made 8 KiB
stack and runs one case there. Under the stack lie 64 KiB filled with `0xA7`, and under those 64 KiB reserved and not
committed. The block is a view of the file `probe-dispatch.bin`, so what the system and the program wrote is still there
after the process is dead. A first vectored handler of the probe's own (a few instructions) records the fault and leaves
it to Maxon's handler.

Two things stand in for what a growing stack would do by itself:

- the green thread's switch record says, while the probe is there, that its stack is the hand-made one, so that
  `rt.hostCall` leaves it for the worker's stack and the trace walks it;
- `backend/workerstack.maxon` carries a patch that keeps the door from loading the green thread's bounds into the TEB again.

## Running it

The program needs `MAXON_PREEMPT=off`. From a checkout of this commit:

```powershell
.\tools\gate.ps1 build
.\maxon-bin\.maxon\maxon.exe build tests\runtime\probe-faults-and-apcs-on-a-hand-made-stack-on-windows.maxon --target=x64-windows --output=temp\risks\probe.exe
```

A `probe.exe` built on another host runs as it is and needs nothing beside it (with `probe.exe.mxdbg` next to it the traces
name functions). In the directory that holds it, which must be writable:

```powershell
$env:MAXON_PREEMPT = 'off'
$runs = 'info', 'a map control', 'a map 4096', 'a map 928', 'a private 4096', 'b map 4096', 'bsp map 4096',
    'c map control', 'c map 4096', 'c map 928', 'c private 4096', 'c-sleep map 4096', 'c-sleep map 928',
    'e map control', 'e map 4096', 'e map 928', 'f map control', 'f map 4096', 'g map control', 'g map 4096', 'g low 4096'
& {
    foreach ($r in $runs) {
        Remove-Item probe-dispatch.bin -ErrorAction Ignore
        "=== $r"
        & .\probe.exe ($r -split ' ') 2>&1 | ForEach-Object { "$_" }
        "exit {0} (0x{0:X8})" -f $LASTEXITCODE
        if (Test-Path probe-dispatch.bin) {
            '--- after death'
            & .\probe.exe depth 2>&1 | ForEach-Object { "$_" }
        }
    }
} | Tee-Object probe-results.txt
```

The arguments are the case, the block (`map` the file's view, `private` memory, `low` private memory at a low address,
`control` no switch: the same code on the green thread's ordinary stack) and about how many bytes of the 8 KiB lie below
the body's stack pointer (256, 928, 4096 or 6144). `probe.exe depth` reads the file of the run before it; after a `control`
run or a `c` run it says nothing about the dispatch (a `c` run prints its own figures, being alive).

## The cases, and what each result means for the design

Every run first prints the XSTATE features the system enables and the size of a CONTEXT with them: the frame the system
writes for a fault or an APC grows with it (AVX-512 is far larger than AVX2), so record the CPU with the results.

| case | what it does | expected | what another result means |
|---|---|---|---|
| `a` | nil read | the panic line, a trace naming `probeBody` and `rt.greenStart`, exit 2; the handler ran once | no line and exit `0xC0000005`: **the system cannot dispatch from such a stack**, and the TEB's bounds must move with the stack, as today |
| `b` | a write 32 KiB under the view | as `a` | as `a` |
| `bsp` | a descent until the stack pointer leaves the committed memory | **no line at all**, exit `0xC0000005` or `0xC00000FD`, the handler ran 0 times | a line would mean the system kept room of its own |
| `c` | 10,000 special user APCs from a second thread while the body spins | `APCs queued 10000, run 10000`, `the program went on`, exit 0 | a death: an APC does not fit or is not allowed here |
| `c-sleep` | the same, and the routine calls `Sleep(0)` | as `c`; `deepest nesting` says whether one APC lands on another | a nesting that grows: no room of a fixed size holds special APCs |
| `e` | a fault inside `ntdll`'s `RtlFillMemory`, called through `rt.hostCall` | `fatal error: exception 0xc0000005`, `module=...ntdll.dll thread=green`, exit 2; the fault's stack pointer is off the hand-made stack | a fault on the hand-made stack means the door did not leave it |
| `f` | `ud2` outside the program's code: an exception Maxon's first handler leaves to the system | compare with `f map control`: the same line or the same silence | the control writes `fatal error: exception 0xc000001d` and `map` does not: `rt.lastFault` is not reached from such a stack, and no handler but a vectored one can be relied on there |
| `g` | `ntdll`'s `__chkstk` for 12 KiB, what any library function with a frame over a page runs | `the program went on` | a death in `low` (the block lies below the worker's `StackLimit`): **third-party code that runs on a green stack** (an APC's routine, another DLL's vectored handler) **crashes** when its frame is over a page, so the arenas must lie above every worker's stack or the TEB's bounds must move |

`bsp` is what a missing or wrong entry check looks like under P4: the process is gone without a word. The named fatal of an
overflow can come from the check alone.

### The depths

`lowest byte written` is how far below the faulting (or spinning) stack pointer anything changed, and how far that is under
the bottom of the 8 KiB stack. In an arena, what goes under the bottom is another object's memory.

For a fault the file holds two figures: **the first handler's entry** is what the system's dispatch takes before any code of
Maxon's runs, and **lowest byte written** adds Maxon's handler, the fatal door and the trace.

- The first handler's entry plus a small handler frame must fit in the room the design keeps below the limit (4,096 bytes
  more on Windows). Where it does not, the room is too small on that CPU.
- Where only the lowest byte goes past the room, the fix is in the runtime: the vectored handlers must go to the worker's
  stack before they claim the exit and trace, as Go's Windows `sigtramp` goes to `g0`. **This is the result to expect**:
  under wine the whole fatal path takes about 4,300 bytes, and writes under the bottom already with 4,120 bytes left.
- For `c` with 928 bytes left, a lowest byte under the bottom says that the room of the other systems is not enough on
  Windows, which is expected (a CONTEXT alone is over 1,200 bytes).
- For `c` with 4,096 left, a lowest byte under the bottom says that 4,096 is not enough for a special APC on that CPU.

## When the probe itself fails

- `panic at probe-faults-and-apcs-...maxon:<line>: <message>` before the line that starts `case`: the setup was refused
  (`cannot reserve`, `no page of code` under a policy that forbids writable code, `cannot view the file where asked`).
  Nothing was measured.
- `set MAXON_PREEMPT=off first`, exit 9.
- `NO SPECIAL USER APC on this system`: neither `QueueUserAPC2` nor `ntdll`'s `NtQueueApcThreadEx` exists (wine). The `c`
  cases then measure nothing.
- A `control` run that dies, or a run that dies with no line **before** its `case` line: a defect of the probe. Its machine
  code (the recording handler, the APC routine) is the first suspect.
- Exit `0xC0000005` with no line **after** the `case` line, in a run that switches, is a result, not a failure of the probe.
- `a short file` from `depth`: the run before it made no view.

## Under wine 9 (x64 Linux host): the probe works; none of this is Windows

XSTATE features 7, CONTEXT with XSTATE 1,647 bytes.

| run | result |
|---|---|
| `a`, `b` | line, trace, exit 2. System's dispatch 2,128 to 2,160 bytes; everything 4,328 to 4,360 (208 under the bottom with 4,120 left, 3,408 under with 952) |
| `bsp` | silent, the handler ran 0 times |
| `c`, `c-sleep` | no special APC in wine: not measured |
| `e` | `fatal error: exception 0xc0000005`, `ntdll.dll`, exit 2; 208 bytes written on the hand-made stack |
| `f` | silent in the control too (the host's exit code is 29, the low byte of `0xC000001D`): no information |
| `g` | went on, in `map` and `low`: wine's `__chkstk` is no proof |
