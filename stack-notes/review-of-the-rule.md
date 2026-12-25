# Round 1: attacks on "no address into the moving stack exists outside a few known words"

Read: the design's Q2, Q3, Q4, 3.1 to 3.5, and the clean checkout. Nothing was built or run. Paths are relative to `read/`.
"Shown" means that the text of the rule and the present source are enough. "Likely" means that one step rests on how the
rule will be implemented. "Possible" means that I found no path in the present source that completes it.

Result: the claim does not hold as written. The induction "no load can give back a tainted word, because none was stored"
covers only stores made by the function being checked. A callee that stays is trusted, and nothing checks it. Six holes
break the address rule (H1 to H6). The others are runtime paths that the move breaks although no compiled address leaks.

## H1. The result of a stays call is not tainted. Shown (rule); likely (the path below)

Rule text: "Taint follows moves, arithmetic, merges and spills." The result of a call is not in that list. The rule also
says that a stays function "may not keep" the address, but it does not say that it may not return it.

Runtime path, `runtime/subprocess.maxon:1307-1312` with `runtime/Process.maxon:1662-1666`:

    let pair = lookedPair(__Raw.frameBuffer(lookedPairBytes), first: wait, second: until)   // returns its argument
    while true: looked(codeAddress("runLooked"), subject: pair, ...); ... eventWaitAttached(...)   // parks

1. `lookedPair` is two stores and a return, so it is a natural stays function. The buffer's address goes only to it, so the
   predicate keeps the buffer in the frame.
2. `pair` is the call's result. It is untainted, though it equals the frame address.
3. `eventWaitAttached` parks and the stack is halved, or a deeper call grows it.
4. `looked(subject: pair)` passes the check. `runLooked` loads `wait` and `until` from the freed stack.

Condition: `lookedPair` is marked stays and is still a call. If it is inlined, the check sees the address. If it is a moving
call, passing the address forces an area. The mark is the only thing between this and the bug.
Others of the shape: `procPath`, `procTaskPath`, `pathEnded` (`runtime/Process.maxon:3056-3070`) and `traceLine`
(`runtime/trace.maxon:244-249`, which returns the argument plus an offset). The entry table already has a word for it:
result `lent`, "a value that may be an operand or memory an operand reaches" (`maxon-bin/ir/runtime_entries.tsv`, header).

Repair: the result of a stays, host or system call that was given a tainted word is tainted, unless the callee's row says
that its result is no address (a proven fact, see H2).

## H2. "A stays function may not keep the address" is checked by nothing. Shown (rule); possible (no completed path today)

Taint starts only at rsp, rbp, sp and x29. Inside a stays function a parameter that holds the caller's frame address starts
untainted, so a store of it to the heap passes. The link proves depth, not escape.

Leaf functions that do exactly this today, and that must be callable from stays code because the allocator, the stack cache
and the scheduler use them:
- `listPush` stores `item` into the holder's list (`runtime/heap.maxon:560-563`).
- `semQueue`, under `semQueued`, stores the semaphore's address into the waiter (`runtime/sema.maxon:246`, `165-174`).
- `greenSemAcquireUntil` stores it into the green record (`runtime/sema.maxon:93`).

Order of events for a new caller: `let w = frameBuffer(..)`, `listPush(hub, item: w)`, `park(..)`, then `loadWord(slot of w)`
by rbp. No address is live over the park, so the buffer stays in the frame. The park shrinks or a call grows the stack.
Another thread pops `w` and writes to the old stack. The write is lost and it corrupts whoever owns that memory now.
Today's one frame waiter (`runtime/Process.maxon:432-450`) escapes this only because the same buffer's address also goes to
`greenSemAcquireUntil`, which parks. I found no caller that fails today, so the class is open but not yet hit.

Repair: run the same check inside stays functions with every address parameter tainted (declared per parameter as `lent`).
Such a parameter may not be stored outside a spill, returned without the row saying so, or passed to a parameter without
the mark. The design switches the check off exactly where it is the only evidence.

## H3. A stays callee can store one frame address into another frame object. Shown (rule); possible (no present caller)

`helper(pair, first: A, second: B)` is `lookedPair` again, now with A a frame address. Both buffers are in the frame and the
callee makes the store, so the caller has stored nothing. After a moving call the caller loads the word from `pair` by rbp
displacement. The load is untainted by the rule's own argument, and it is an address into the old stack.
Where the store is made in the function itself (`memoryCopied`, `runtime/Process.maxon:3377-3384`) the check does see it.
Moving that body's four stores into a helper is enough to lose it. The same holds for a kernel or library call that writes
an address it was given into an out word.

Repair: H2's check inside stays functions. For host and system calls, use a reviewed row for each call that says which
arguments may be written back or retained. An unnamed call counts as retaining, which forces an area.

## H4. The home of a slot is not decided in one place, so an address and the direct accesses can part. Shown

3.1 says that one place, `frameAddressInto`, decides where an address-taken slot lives, "plus the address patterns". The
same objects are also read and written by rbp plus a displacement, without it:
- `emitStrBytes` writes the inline bytes by `frameBase()+disp` and only then takes the address
  (`maxon-bin/backend/strings.maxon:288-293`).
- `emitFrameWipe` zeroes by `frameBase()` (`maxon-bin/backend/isel.maxon:1552-1558`).
- Slot zeroing (`maxon-bin/backend/slotzero.maxon:182-198`), `opOwnSlot` (`isel.maxon:807`), drops (`isel.maxon:1561-1562`)
  and String slot loads, stores and moves (`strings.maxon:383-393`).

Path: a failed assertion with a text of at most 15 bytes in a parallel loop calls
`partReport(part, data: __Raw.stringBytes(text), ..)` (`runtime/parallel.maxon:224`). `partReport` allocates, so it is a moving
call. `frameAddressInto` gives the area's address, but the bytes were stored in the frame. The report prints what the area held.
The taint check is satisfied, because it proves that no frame address escapes and not that a slot has one home.
For an owning slot the drop would read the frame's word and leak or free the wrong value. For `frameWipe` a key stays in the
area. The predicate has the same fault: "an address stays in the frame when ..." is per address. One slot can have two address
computations, one used in place and one passed on, and then it has two homes.

Repair: decide per slot, box or area before selection, from all its instructions. Have one function give (base, displacement)
for every access, `frameBase()+slotOffset` included. Verify that no rbp-relative access falls into an object that is in an area.

## H5. The link cannot see calls through a loaded address, nor a library's stack. Shown

3.3 rests on `StackDepths`. It walks symbol fixups only. By its own comment, a data symbol "counts nothing, nor a call of an
import, which is the system's own stack" (`maxon-bin/backend/linker.maxon:1012-1015`, walk at `1043-1075`). A call through a
register whose word came from a record leaves no fixup, so it adds no depth and is not refused. The design says that the
link "already refuses ... code that says nothing of its stack"; that refusal is per named callee only.

Existing uses, one of them made for this effect:
- `fatalClaim` calls the hold "through its address ... a cycle the link refuses a stack depth through"
  (`runtime/output.maxon:509-512`). Every stays function that can panic reaches it.
- The listing (`runtime/output.maxon:552`), the sanitizer's report (`runtime/sanitize.maxon:977`), `retryOnEAGAIN`
  (`runtime/posix.maxon:585`), and the hub and monitor codes (`runtime/monitor.maxon:404`, `runtime/sched.maxon:258`, `778`).

What goes wrong: the hidden callee may run past the 800 bytes, or may be a checked function that moves the stack while
frame addresses of stays callers are live. Under rt.asyncPreempt it would move a stopped stack. Imports count 0 today since a
stack is 256 MiB; a stays function that calls one directly, not through `onWorkerStack`, has no bound at all.

Repair: a stays function may not call through a register, unless a row names the possible targets, each of them stays, and
the link adds the deepest. An import counts as unbounded unless it runs on the worker's stack.

## H6. "Never parks" can not be true of the code under a stop, so it is not a checkable property. Shown

Q4 says that the code called under rt.asyncPreempt's frame stays, and 3.3 says that a stays function never parks. That code is
`asyncPreempted -> honourAsk -> stopAsked -> leaveForScheduler -> switchStacks` (`runtime/green.maxon:1256-1300`, `470`, `553-557`),
which switches away and lets the thread run later on another processor. The set therefore needs an exemption. Once
`switchStacks` is allowed under a stays function, the link no longer tells a preemption (not shrunk) from a park (shrunk):
`parkGreen` and `stopAsked` reach the same switch and differ only by the word `intent`, a run-time value.
A stays function that reached `parkGreen` through a common helper would be shrunk with live frame addresses.

Repair: split the property. `stays` means no check and no route to `parkGreen`. A second mark, `switches`, is for the
preemption chain alone. At run time the shrink requires intent == park and a "no stays frame" word that rt.asyncPreempt and
rt.returnPreempt set in the green record.

## H7. Windows: the room below the limit is smaller than what the kernel itself pushes. Likely

928 bytes lie below the limit (800 + 128). The runtime already expects the kernel to lay a frame on the running stack at any
instruction: a special user APC (`runtime/green.maxon:1432-1434`, `docs/COMPILER.md:8498`), which is why rt.returnPreempt
lowers rsp first (`maxon-bin/backend/green.maxon:384-387`). A CONTEXT alone is 0x4D0 = 1,232 bytes
(`maxon-bin/backend/abi.tsv:443`), before the extended vector state and the APC's own frames. The same holds for each hardware
exception, whose vectored handler runs on the faulting stack (`maxon-bin/backend/entry.maxon:712`).
Order: a function passes its check with sp at the limit, an APC or a fault arrives, and the kernel writes at least 304 bytes
below the stack's low end. In a page-heap stack without a guard page that is another object's memory. Today it is the
reserve of 256 MiB. Not known from the text: whether anything here queues such an APC in practice, and what 3.6 adds.

Repair: on Windows the room is the size of the dispatch frame (CONTEXT with the enabled extended state, asked at start, plus
the records) plus the handler's depth, or a guard page stays under each stack. 8 KiB may then be too small as a first size.

## H8. The signal's test of "is sp on the green stack" computes the low end from the top by a constant. Shown (arithmetic); possible (harm)

`switchedStackFloor(top)` is `top + pooledStackBytes - stackReserveBytes` (`runtime/green.maxon:1341`, `1670-1672`). One word is
read on purpose: "the low of one stack with the top of the next ... would hold what lies between" (`1332-1335`). With stacks of
many sizes the low end can not be had from the top. A size kept in the old stack lies in freed memory, and two words of
the record can be read torn. The reader is a thread that still names g after its park while another thread runs g
(`1315`), and now g can also grow there. A torn pair may enclose the scheduler's stack. `stopHasRoom`, `stopAtReturn` and
`runningStack` (`runtime/trace.maxon:163-170`) use the same pair. The code found there is the runtime's, not preemptible,
which limits the harm I can show. The table's row "stack's record" treats this only as a stays question.

Repair: one word that holds top and size class together (tops are equal mod 2,048, so 11 low bits are free), read once.

## H9. A dump reads a parked stack that a missed thread then grows and frees. Shown

`dumpGreenStack` relies on "its stack stays mapped even so" (`runtime/dump.maxon:434-435`). That is kept by `unmapStack` alone,
which looks at the freeze before it releases (`runtime/green.maxon:1087-1094`). 3.5 has rt.moreStack "free the old stack" and
the shrink free one, and neither is named there.
Order: SIGQUIT's writer reads g as runnable and loads sp and the record; a thread the freeze missed runs g, which grows; the
old stack goes to the cache or the system; the writer walks it and faults in the handler, or prints another thread's words.
Reuse by a cache is enough, so an unmap is not needed. An area block given back has no such reader today.

Repair: every release of a stack in moreStack and in the shrink goes through the freeze look of `unmapStack`, before it goes
to a cache as well.

## H10. `onWorkerStack` leaves the green thread's switch record stale. Shown

`dumpThreads` lists a thread that stands on its own stack but names a green thread from that thread's switch record, since "that
green thread's switch record holds the whole of it" (`runtime/dump.maxon:364-368`). That holds because only rt.stackSwitch
leaves the stack. `onWorkerStack` leaves it too and is not said to write the record. While g runs, the record's sp, rbp and
kept registers are of its last switch. After a growth they point into the old, freed stack.
Order: g parks once, runs, grows, enters the allocator's slow path on the worker's stack; a panic or SIGQUIT comes; the walk starts
from the old sp. At best sp is refused as "out of its stack" (`461-465`) and the thread has no trace. If the old range was reused by
this stack, the listing is of arbitrary words. `runningFrames` from the slow path (`runtime/heapprofile.maxon:218`) also stops at
the edge between the stacks, so allocation profiles lose the program's frames.

Repair: `onWorkerStack` writes sp and rbp of the green stack into the switch record before it leaves (as Go's systemstack does
with g.sched). moreStack rewrites those two words after the copy. The walkers go on across that edge.

## H11. `onWorkerStack` may run twice on one stack. Likely (the rule does not say)

3.4 runs a function "on the stack the worker saved when it switched". The allocator's slow path is one user and a host call
that maps pages is another. The inner call would start again at the saved sp and write over the outer function's frame.
A signal's handler that makes a host call while the slow path runs is the same case.
Repair: the door switches only when the running-stack word names a green thread's record; else it calls in place.

## H12. Shrinking inside `leaveGreen` breaks the order that function depends on. Shown

3.5 shrinks "in `leaveGreen` before the status turns to waiting". The comment there says that until the thread's green word is
empty "nothing is done that may fail, lock, trace or enter a call into the system, whose code would take the scheduler's stack
for the green thread's" (`runtime/green.maxon:719-721`), and the word is emptied after the status. Taking a smaller stack takes a
lock, and giving back 32 KiB or more is a system call. A stop, a deadlock report or a dump in between reads g with sp on
the scheduler's stack. After the status is written, another thread may already run g, so later is too late.
Repair: a third state. Empty the thread's word first with the status still running, shrink, then write the status, and have
`markReady`, `threadRunning` and the dump know that state. Or do the shrink on the worker's stack inside `parkGreen`, before the switch.

## H13. An entry that wipes keys leaves them in a copied stack. Likely, not an address

The `wipes` rows (`maxon-bin/ir/runtime_entries.tsv:1425-1435`) promise that nothing of the key is left on the stack. If any
function below such an entry is checked and grows, the copy leaves key material in the freed old stack, and `wipeStack` clears
only the new one. The rule makes these functions stays because they name `stackFloor`, which avoids the move. But then each chain
must fit 800 bytes, and sha takes a buffer of 512 alone (`runtime/sha.maxon:84`, `166`). If one is sent to `onWorkerStack`
instead, `stackFloor()` still gives the green stack's floor (`runtime/green.maxon:1354-1360`). Where that is above the worker's sp,
the wipe clamps to it and clears nothing (`maxon-bin/backend/green.maxon:212-218`).
Callers of these entries (TLS code) hold keys in frames that a later growth copies, and no wipe covers that.
Repair: the entry's own check asks for its whole `calleeStackDepth()`, so nothing below it moves. `stackFloor` answers by the
running-stack word. Say openly whether an old stack is zeroed when freed; I would zero it when a wiping entry has run on it.

## H14. The compiler's belief that a callee stays is not recorded for the link. Possible

The check runs per compile, the proof at the link. A cached unit was checked against the mark a callee had then. The link
also replaces functions by other bodies (`maxon-bin/ir/linkswaps.maxon`; `rt.unbracketed` and the pins). If a mark goes away,
or a replacement does not stay, the caller keeps a frame address over the call and the link only sees that the stays set
is closed. `samebody` compares walk kind and stack bytes, not this. The replacements I read are harmless one-thread forms.
Repair: each unit lists the symbols it treated as stays; the link refuses one whose final body, after swaps, is not proven.

## Enforcement gap to settle, not a hole

The check as stated refuses each host call: `enterSystem` stores rsp and rbp into the thread's context
(`maxon-bin/backend/isel.maxon:1389-1392`). The table names the words, but the rule "may not be stored outside a spill slot" has
no exception. The exception must be for this one instruction sequence, not for "a store into the context".

## Attacks that failed

- Late addresses (spill, SSA destruction, parallel copies, rematerialisation, address modes): the check runs after register
  allocation and follows them. A miss is a refused compile. I found no pass after allocation that makes a new long-lived
  address; `pairs`, `marks`, `sideexits` and `backedge` are analyses, not such passes. `backedge` is about spilling and no poll.
- `rep stosq` and vector zeroing: one register, no call between.
- arm64's x16 for stack arguments and x64's pushed arguments: read by the callee after its check, at its new frame.
- Tail calls: I found none in the instruction selection of compiled functions. Hand-written routines jump after giving their frame
  back (`tailSymbol`, `jumpSymbol`, `maxon-bin/backend/routine_asm.maxon:99-104`); I saw none that passes a frame address, but did not read all.
- `mutates`, `sets`, views, closures, iterators, async arguments and lent results: each passes its address to a program function
  or stores it, so each is a moving call or a store and goes to an area. The language gave no hole of its own. The open places are
  only the runtime's trusted callees.
- Async lends outliving the frame: the promise is tied and settled before the area dies (`maxon-bin/ir/startbody.maxon:368-380`).
- Parallel helpers after the caller left: the count's last step is a helper's last touch (`runtime/parallel.maxon:153-168`).
- Changed return (rt.returnPreempt) into a caller with a tainted word live over a stays call: it yields by `intentPreempted`,
  which is not shrunk. Safe only while H6's distinction by intent holds.
- Stop inside rt.moreStack: sp is then in neither bound, so `stopFinding` says unsafe and changes no return.
- Stop between the load and the store of the area's top: the record is the stack's own and stays with it on another thread.
- Semaphore waiters in frames: the waiter lies in the green record (`runtime/sema.maxon:148-154`), not in a frame.
- Overlapped records kept by the kernel: those that outlast the call are on the heap (`runtime/os.maxon:1476`,
  `runtime/windows_socket.maxon:763`). The one in a frame (`runtime/tracenames.maxon:271`) is of a synchronous read. A new one in
  a frame would be H3.
- C functions of programs: by its comments the stub runs in a foreign type's worker, on a record in the worker's own memory, and a fault
  in C ends that worker (`maxon-bin/backend/foreignstubs.maxon:1-13`). So C gets no green stack address. No caller exists to confirm it.
- A debugger that calls a function in the stopped program: `maxon-bin/debugger` has no such command.
- The 128-byte rule: the compile-time check calls every callee without the stays mark moving, so an unchecked function is still
  a moving call for its callers. This breaks if someone reuses the link's "no check needed" set as the stays set. Say so.
- Drop routines and closures reached by a register: moving by the rule.
- Early exits, thrown errors and cancels: all leave through the epilogue; `finished` runs after the program's frames returned.
  A panic does not return.

Not read: all of the runtime's routine bodies, 3.6, Q7, the macOS libraries, and each of the 366 `addressOf` sites. I listed
those sites by a text search and read about 15.

## Fuzzer shapes

"Move at every check" finds H1 and H4 at once if the paths run. It does not find H5 to H12. Add:
1. (H1 to H3) A generator of small runtime-style functions: a frame buffer, a random chain of leaf helpers that return, offset,
   store or cross-store their parameters, a forced move, then a read through each result and slot. Mark leaves stays at random.
   The verdict must be "compile refuses" or "right value". Fill and protect the old stack.
2. (H4) Short Strings (0 to 15 bytes), interface boxes and owning slots, each used in place and also passed to a call that
   moves, with the area filled at each take and give.
3. (H5, H6) A link test, not a fuzzer: a stays function with a call through a loaded word, one with an import, and one that
   reaches `parkGreen` must each be refused.
4. (H7) Windows: a stress thread that queues special user APCs at threads that sit at their limit, with a red zone under
   each stack that is checked at every switch.
5. (H8, H9, H12) The lane `concurrent` with SIGQUIT dumps and preemption at random times, growth and shrinking forced at every
   park, and freed stacks protected and never reused.
6. (H10, H11) A panic, a dump and a nested host call forced inside each `onWorkerStack` function; the listing must name the program's
   frames.
