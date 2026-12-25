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
$runs = 'info', 'a control 4096', 'a map 4096', 'a map 928', 'a private 4096', 'b map 4096', 'bsp map 4096',
    'c control 4096', 'c map 4096', 'c map 928', 'c private 4096', 'c-sleep map 4096', 'c-sleep map 928',
    'c-one control 4096', 'c-one map 4096', 'c-one map 928', 'c-pair control 4096', 'c-pair map 4096', 'c-pair map 928',
    'e control 4096', 'e map 4096', 'e map 928', 'f control 4096', 'f map 4096', 'g control 4096', 'g map 4096', 'g low 4096'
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

The arguments are the case, the block and about how many bytes of the 8 KiB lie below the body's stack pointer (256, 928,
4096 or 6144), all three of them. The block is `map` (the file's view), `private` memory, `low` (private memory at a low
address) or `control`: no switch, the same code on the green thread's ordinary stack, which is the control of its case.
`probe.exe depth` reads the file of the run before it; it gives depths only for a run that used the hand-made stack. A `c`
run that lives prints its own figures, which `depth` gives for one that died.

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
| `c-one` | 1,000 APCs one at a time: the next is queued once the routine has run and the body has spun on for 1,000 turns | `APCs queued 1000, run 1000`; `lowest byte written` is what **one** APC takes below the stack pointer | over the room left: one special APC does not fit |
| `c-pair` | 1,000 times two APCs queued at once, then the same wait | as `c-one`; `lowest byte written` says whether the second lands under the first | about twice `c-one`'s: each APC that waits while one is being continued takes its room again, so the room holds only as many as arrive together |
| `e` | a fault inside `ntdll`'s `RtlFillMemory`, called through `rt.hostCall` | `fatal error: exception 0xc0000005`, `module=...ntdll.dll thread=green`, exit 2; the fault's stack pointer is off the hand-made stack | a fault on the hand-made stack means the door did not leave it |
| `f` | `ud2` outside the program's code: an exception Maxon's first handler leaves to the system | compare with `f control 4096`: the same line or the same silence | the control writes `fatal error: exception 0xc000001d` and `map` does not: `rt.lastFault` is not reached from such a stack, and no handler but a vectored one can be relied on there |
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
  stack before they claim the exit and trace, as Go's Windows `sigtramp` goes to `g0`.
- For `c-one` with 928 bytes left, a lowest byte under the bottom says that the room of the other systems is not enough on
  Windows, which is expected (a CONTEXT alone is over 1,200 bytes).
- For `c-one` with 4,096 left, a lowest byte under the bottom says that 4,096 is not enough for one special APC on that
  CPU.

## On Windows 11, Ryzen 7 5800X

These runs used the program of commit ce73ceb2, without `c-one` and `c-pair`.

- **A fault is dispatched.** The first handler's entry lies 2,576 to 2,608 bytes below the faulting stack pointer, and the
  whole path, with Maxon's handler, fatal door and trace, writes up to 4,928 bytes below it. The system's part fits in
  4,096 bytes; the whole path does not. **The vectored handlers must go to the worker's stack first.**
- **`c` dies on the hand-made stack in every run**, after 16 APCs at most. Each APC's frame lies about 4 KB below the one
  before, while the routine's nesting stays 1: the next APC seems to be given while the one before is being continued, its
  frame not yet popped. No room of a fixed size holds special APCs that come faster than they are continued from.
- **The runtime queues no APC of its own**, so only foreign tools could send one to a green thread.

## When the probe itself fails

- `panic at probe-faults-and-apcs-...maxon:<line>: <message>` before the line that starts `case`: the setup was refused
  (`cannot reserve`, `no page of code` under a policy that forbids writable code, `cannot view the file where asked`).
  Nothing was measured.
- `set MAXON_PREEMPT=off first`, exit 9.
- `NO SPECIAL USER APC on this system`: neither `QueueUserAPC2` nor `ntdll`'s `NtQueueApcThreadEx` exists (wine). The `c`
  cases then measure nothing.
- A `control` run that does not end as the table says for its case, or a run that dies with no line **before** its `case`
  line: a defect of the probe. Its machine code (the recording handler, the APC routine) is the first suspect.
- Exit `0xC0000005` with no line **after** the `case` line, in a run that switches, is a result, not a failure of the probe.
- `a short file` from `depth`: the run before it made no view.

## Under wine 9 (x64 Linux host): the probe works; none of this is Windows

XSTATE features 7, CONTEXT with XSTATE 1,647 bytes.

| run | result |
|---|---|
| `a`, `b` | line, trace, exit 2. System's dispatch 2,128 to 2,160 bytes; everything 4,328 to 4,360 (208 under the bottom with 4,120 left, 3,408 under with 952) |
| `bsp` | silent, the handler ran 0 times |
| `c`, `c-sleep`, `c-one`, `c-pair` | no special APC in wine: not measured. The queuing thread calls the routine itself, which tried the machine code and the pacing: 1,000 and 2,000 runs |
| `e` | `fatal error: exception 0xc0000005`, `ntdll.dll`, exit 2; 208 bytes written on the hand-made stack |
| `f` | silent, in `f control 4096` too (the host's exit code is 29, the low byte of `0xC000001D`): no information |
| `g` | went on, in `control`, `map` and `low`: wine's `__chkstk` is no proof |
