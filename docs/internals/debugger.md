---
title: Debugger
description: The parts of maxon debug — the .mxdbg debug-info sidecar, its writer and reader, and the debugger that reads it.
sidebar:
  order: 6
---

`maxon debug` debugs a native program from outside it: breakpoints, stepping, backtraces and locals, on x64 Windows
and arm64 macOS, and it reads the debug info of an executable on every host. What it offers a user is under
[Commands](../CLI_REFERENCE.md#commands); this page is an outline of its parts.

## The parts

| Part | Where | Role |
| --- | --- | --- |
| The format | `maxon-bin/backend/abi.tsv`, `maxon-bin/mxdbg/format.maxon` | The `.mxdbg` byte layout: a header of (offset, count) pairs, one array of fixed-width records for each section, and a string pool. Its figures (the magic, the version, the strides and the fields' offsets) are the table's rows that name `sidecar`, generated into `mxdbg/format_gen.maxon`; `format.maxon` has the functions, the enums, and the kinds and flags of types and locals. |
| The writer and the reader | `maxon-bin/mxdbg/writer.maxon`, `reader.maxon` | `MxdbgWriter` takes the records in the order of the code and lays the sections out; `MxdbgReader` parses a file, refusing one whose magic, version or tables are wrong, and reads each record in place by index. |
| The sidecar | `maxon-bin/backend/sidecar.maxon` | `sidecarBytes` turns the lines of a linked executable's code into the files, functions, line table, types, locals, inline sites, constant data, globals and layout figures, which the build places as `<out>.mxdbg` beside it (`ast.deliver`). |
| The lines | `maxon-bin/backend/lines.maxon` | Places each unit's line rows, locals and inline sites at their offsets in the linked code, copies the constant data the kept locals name, with each address in it written as a constant address, records where each kept function starts and ends, and where the link put each global a debugger reads. |
| The locals | `maxon-bin/backend/locals.maxon` | Reads, once allocation is done, where each local and parameter is over each stretch of a function's code, or the constant a local's one register is, laying what a constant address names in the unit's `debugData`, and the function's frame. |
| The types | `maxon-bin/backend/debugtypes.maxon` | Closes the types the locals name, with the types of their fields, cases and elements, and numbers them in the order of their names. |
| The debugger | `maxon-bin/debugger/` | The session (`session.maxon`), the commands (`commands.maxon`), the engine that plants traps and runs, steps and walks to a stop (`engine.maxon`), the one wait for the program, its output, its debug stream and the client (`waits.maxon`), the one walk of a thread's frames, over a memory, a code source and the thread's base and with no engine (`walk.maxon`), symbol lookup and the frames a backtrace shows (`symbols.maxon`), values (`values.maxon`), the answers and their rendering (`replies.maxon`, `text.maxon`), the instruction lengths a breakpoint needs (`decode.maxon`) and the hosts (`host.maxon`, which states their contract, `host_windows.maxon`, `host_linux.maxon` and `host_macos.maxon`). |
| The profiles | `maxon-bin/debugger/profile_*.maxon` | The report of a CPU or a heap profile, over the debugger's sidecar and its naming of a stack: the files' data (`profile_cpu.maxon`, `profile_heap.maxon`), the names (`profile_names.maxon`), the report and its renderings (`profile_report.maxon`), and the run of a program that samples itself (`profile_run.maxon`), which starts it as the debugger starts its child, untraced. |
| The command | `maxon-bin/driver/debug.maxon` | The `maxon debug` entry point, including `--dump-info` and `--symbolize`. |
| The program itself | `runtime/tracenames.maxon` | Names the calls of an ending program's trace from the sidecar beside its executable, reading at their offsets the records of functions, line rows, inline sites and ranges and files, with no code of the compiler's reader (docs/CLI_REFERENCE.md, "Stack traces"). |

A build writes the sidecar unless it is given `--no-debug-info` (or its project file says `debug_info: false`), and the
executable is the same bytes either way: every record is an observation of code already laid out. The debugger drives
the unmodified executable through the host's debug interface, so a debuggee carries nothing of the debugger.

## The sidecar

A row of the line table is where the span of the code changes, 20 bytes at a fixed stride so that a reader binary-searches
it; a function has its frame, its locals and the inline sites whose code it holds. The reader refuses a sidecar whose build
id differs from the executable's code, so a sidecar of another build is never believed, and a program that names its own calls
holds it to the ID in its code.
`debug --dump-info <exe|.mxdbg>` prints the sections, and `debug --symbolize <exe|.mxdbg> <offset>...` names the function, file, line and column of code offsets.

## The session

The session starts the program as the debugger's child under the debug port, parked at its image's entry before any of its
code runs (`DebugEngine.waitLoader` plants a trap there at the loader's stop, runs the program to it and lifts it), and answers the commands in order: a batch writes one JSON object per line and a `ready` line after the launch
and after each command; a conversation writes text after a prompt. The thread that waits for the debug events is the one
that started the program, so the session pins its green thread to its machine before the launch.

**The host contract.** A host leaves every exception it reported unanswered, with its thread still in it, until the program
next runs: a wait that resumes it, a detach, or the program's end before its kill. The engine reads and writes the stopped
thread's registers in between. On macOS a thread answered while its task is suspended leaves its exception: on its way back
to its code the kernel delivers a signal pending on it, so the registers the engine then reads or writes are the signal
frame's, and a write of its state waits on a thread that runs, which a signal to the debugger aborts. Windows keeps the
contract by itself, since a debug event holds the whole process until the next wait continues it. `MAXON_DEBUG_STOP_HOLD`
([Environment Variables](../CLI_REFERENCE.md#environment-variables)) pins it on macOS: at the first report of each site it runs the program
for a bound with the reported thread unanswered, and says whether that thread ran.

**Preemption.** A debugged program is preempted asynchronously as any program is. Correctness at a stop rests on the host
contract (an exception stays unanswered until the program runs) and on the step-resume trap.

**A changed return.** A green thread asked to stop while it runs the runtime's code has a return into its program's code
changed to `rt.returnPreempt` ([COMPILER](../COMPILER.md), "A stop at a return"). Every return address
that a walk or a step reads goes through `originalReturn`, which gives the address the green thread's record keeps. A thread
stopped in the stub stands in the caller of the changed return, and a step runs it on to that address as it runs a call over.

**Resuming off a breakpoint.** The engine lifts the trap, single-steps the thread over the instruction and plants the trap
again. Every other thread is suspended for that one step, so a trap is out only while the stepping thread runs.

**The step-resume trap.** A step answered with a signal pending is delivered the signal first: the thread lands at the
entry of the runtime's signal trampoline, `rt.sigreturn`, with the instruction it was to step unrun, and the trampoline
returns to it once the handler has run. The engine tells such a landing from a step's (`DebugEngine.stepLanding`: a step
from outside the trampoline that lands in it), lands the step as any other, and plants a trap of the purpose `stepResume` at
the pc of the context the signal was delivered (signals pending together are delivered one on another, each at the
trampoline's entry in the context of the one before, and the step's context is the first outside the trampoline), keyed
by that context's stack pointer; the motion runs on, the step owed. When a thread reaches the trap with that stack
pointer, the purpose is lifted and the step begins again on that thread, with no stop: the runtime's preemption parks the
green thread its signal stopped, and any of the program's threads may run it again, so the frame, not the system thread,
owes the step. A thread there at another stack pointer stops as at any trap. A stop that settles the motion lifts the
trap, and the step is owed no longer. The predicate never holds on Windows, which has no such trampoline.

**Stepping.** A line, a call or a return is walked out of the line table, the inline sites and what each instruction did to
the stack; the lengths of the instructions between a row and an address come from `decode.maxon`, so that a trap is never
written inside one.

**Frames and values.** A stopped thread's frames are unwound by the frame pointer, with the frames of inlined calls inside each;
one walk (`FrameWalk`) does it for every thread over a memory of the program, so that it needs no engine. A thread stopped in
the system's code, which has no frame pointer the walk may follow, goes on from the thread's system record (the stack pointer,
frame pointer and return address its last call into the system wrote, which the thread's base finds through its context), so
that a backtrace, `pause` and `threads` place it by the program frame that made the call. So does one stopped in `rt.hostCall` or
`rt.onWorkerStack`, which may have left the green thread's stack for the thread's own, or in a function that the latter runs, once the call's
record is made. The record's stack pointer is its
owner flag (set first, cleared last) and its return address its validity flag (set last, cleared first): a walk from the system's code uses a record
whose return address is not 0, and one from a door goes by the stack pointer alone, under which the door's own frame record lies, also while
the green thread's stack moves. The record is of the outermost door, and is not used for code that a signal stopped before that door was called, as by the
signal's handler. Where the system's code was called by a door used in another's call, as a wait in a
function on the worker's stack is, the walk goes on from that door's frame, which the thread's list of nested doors names, so that such a
function is in the backtrace. The walk goes through a signal trampoline to the code the signal stopped, on Linux too, where the
kernel's signal frame holds that code's registers. On x64 Linux a signal handler calling the runtime keeps the interrupted
frame pointer. The walk finds the return to `rt.sigreturn` above the handler's stack space. On arm64 the interrupt handler
reserves temporary storage while waking the hub, so the walk recovers its caller's stack pointer from the frame record.
The walk continues below `rt.asyncPreempt` to the preempted code's caller. A function that C calls runs in the program, on the
green thread that waits for the call of C, so its backtrace is whole: below it is the thunk of its callback type, which is shown as
`<C calls export::Compare>` and stands for the C of the worker process, whose own frames the debugger does not see, and below that the runtime's frames and
the foreign function that the program called. `finish` of a frame whose caller is not the program's runs to the return into the nearest frame
below it that is, as `step` and `next` off its end do. A thread stopped amid a switch of stacks is walked
on the one its stack pointer is in, by the registers its switch record holds. Every walk ends at its entry. A question about one frame walks as far as it takes, and a list of frames that ends before the stack does
says so. A local's word is read from the register or the frame slot its record names, or taken from the record's constant or the
sidecar's constant words. An address that came in a register can also be read through the direct calls that passed it.
Where the record gives both a live register and an entry register, the top frame uses the live register alone.
A suspended frame asks for the entry register only if the walk cannot recover the live one.
Each lookup uses the immediate physical caller's return address minus one and the register number on entry to the
callee. A caller can forward an address in a different register. Each step uses that caller's frame pointer and saved
registers, and a missing record ends the chain. A known value that is an address (of a long String literal's bytes, of a constant's box) is a
constant address, which is none of the program's: every value is read by `recordedBytes`, which serves a constant address from
the sidecar's constant data and every other address from the program, and the value is rendered by its type.
A loop that keeps an array's elements in registers has not written them to the buffer yet, so the sidecar's held elements
records name the buffer's address and each word of it at the stopped code. The session builds that overlay once per thread
view, from the frames its walk marks as stopped where their registers are (no call lies inside such a loop, so no other
frame is in one), and `recordedBytes` reads a covered word from the register, the slot or the constant of its record and
never from memory. A record that says the word is optimized out makes the element so; one that cannot tell the address of
the buffer hides every word at its offset in every array, since the debugger cannot tell which array it was. A word that no offset
places, as one that a call has, an element at an index in a register or what a removed store wrote, may then be anywhere: no number,
`bool`, enum, float, word union or handle is read from memory, while the addresses, lengths, case indices and Strings that lead to
values are. So too where the array of an element at an index is found and the index is not: the array shows nothing, and a name
that reaches the element by another way reads nothing either.

**A removed store.** A store that a later store of the same bytes overwrites does not run ([COMPILER](../COMPILER.md), the common
subexpression pass). Its record holds the word from where it stood until past the later store and is marked overwritten: a stop
between the two shows that value where a register or a constant still has it and `optimized-out` where nothing does, never the
older value in memory.

**A breakpoint's condition** reads its value by the reading `print` has (`readingAtStop`): the held words of every frame of
the stopped thread and of every green thread, a word that a call has and one that a removed store wrote alike. A coroutine
that was lent a field or a variable and has parked holds its word while the caller stands at a breakpoint, and memory has
what the call was passed. The condition reads the word where it is held, and one that nothing tells is unreadable, which
stops. The walk is made once for a stop, by the first condition there that reads a place: a path past its local, or a local
that lies in a slot or behind an address, since a call may be lent either. A register and a constant are the frame's alone.
So a condition that reads a field asks every green thread at each hit what it holds, and one on a local that lies in a
register does not. A green thread that a thread runs is walked at each hit. The walk of a parked one is a function of the
bytes that it reads, its record's stack, and the sidecar and the code, so the engine keeps what each such walk gave
(`GreenWalks`, by the address of the thread's record) with every read that it made, which the journal of the host's reads
notes (`ReadJournal`), and at the next hit makes those reads again, those of a page as one: where each gives what it gave,
what the walk gave is added again, and else the thread is walked anew. The journal holds about 8000 words read one by one; a
thread whose walk reads more, by a deep stack, is walked at each hit. `print` walks every green thread.

The rendering is eager and bounded: an array shows its first 32 elements, a
String the whole characters of its first 256 bytes, and a value 8 values below the one asked for that has parts of its own is marked `too-deep` and not
opened, so a chain in the program's memory costs neither a deep recursion nor a large tree. A path (`print a.b.c`) is rendered
from the value it ends at, so its depth starts there. The debugger checks the names against the sidecar's types before
reading the path. An unreadable record gives its field the same unavailability reason. An unknown field, an inactive
union case or an index past the elements shown leaves the path unresolved.
