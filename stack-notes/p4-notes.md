# What the finished pieces of P4 leave to the later ones. Read your commit's part, and "All".

## All
- A stack's low end comes from its own record (after K1/K9: `span`), never from today's fixed reserve.
- K4 (addresscheck.maxon): `checkStackAddresses(fn, areas:, convs:)`. A form with no cell in the column `address` fails the generator.
- K5a (entrychecks.maxon, linker.maxon): a check is described by `CodeSection.headBytes`/`tailBytes` (`setSectionCheck`). `LinkUnit.placed` is the ONE place that turns an offset of a unit's code
  into a place in the image. New hand-written code that is called on a green stack must state its stack, or the link refuses it by name.

- Sections that the link reaches by a table it writes itself (the foreign stubs) have no fixup that names them: the proof takes them from the table. A new table of that kind needs the same.

## K5b (areas)
- The self build has 9,648 objects in 5,611 functions whose address leaves (x64-linux). Slots of those functions: median 24 bytes, 90% at most 120, 99% at most 480; 46 pass 512. onlineProcessors and pinProcess have 4,104.
- 1,087 objects are only held over a call; making the address again after the call would spare most of them an area (192 are bytes of a String, where that may not work). Worth it only if simple.
- 1,547 "held" faults are at `panicAt`, which never returns, but the element read made in place jumps back after it; 79 objects need an area for that alone. Ending that way in a trap spares them.
- `stringJoinDigits` returns an address of its frame on a way that cannot run. Once the object lies in an area the check sees no returned address any more: say how a returned address of an area that ends with the function is refused.
- Every clock read takes an area. The allocator's functions under its locks do too (K3 has them on the worker's stack; their slow path of an area must not lock again).
- The check cannot see an address loaded from a record, or one that hand-written code gives a compiled function, such as the CONTEXT of a fault handler.

- K3: the locks of the page heap and the central record are taken by `lockHeap`/`tryLockHeap` alone, never on a green stack, and no other lock is taken under them. The page heap's lock may be taken
  under `schedLock`, never the reverse. The image of the arguments that `pageAlloc` and its like hand to the door will be an area object, so the area's own take of a page must call the `...OnWorker` functions,
  which need none.
- `onGreenStack` asks the bounds of the green stack, not the system record, which a signal's handler makes wrong.

- K1: the stack record (limit first, 6 words: limit, area top, area end, area block start, area spare, span) is the front of the switch record. The thread's own switch record is in its context
  (`contextSwitchOffset`), beside a second record for its handlers (`contextHandlerRecordOffset`). The word: `fs:[8]` on x64 Linux, a second TLS slot (`g.tlsStackOffset`, 0x1480 added) on x64 Windows, x28 on arm64;
  `backend/stackrecord.maxon` writes it. `g.contextlessRecord` serves SIGQUIT on threads with no context, which all share it: it must never be given an area.

## K6 (the check)
- K1 added the operand kind `absolute` to the x64 generator (`mov r, fs:[8]` with no base register).
- The head compares against the section's `stackBytes` less the return address, pushes included.
- `sectionOffset()`, which places jump tables, must count from the body.
- arm64: the tail's `bl` overwrites x30, so the tail saves it in a register first.
- The map gives a kept head and tail rows of their own, so `x64OwnReturn` should need no change (by reading). Tables and routines with no frame cannot hold a head; the proof allows for that.
- Windows: the image keeps the TLS offset with 0x1480 added, which makes the head 4 bytes shorter; without it the text passes +6%.
- By the choice of K5a 15,344 of 39,770 functions of the compiler keep a check on x64-linux. No real head was linked yet; `placed` is untested on locals and on a routine's steps after a cut.

## K7 (growth)
- `rt.moreStack` and what it calls on the green stack may take at most 664 bytes on x64 and 672 on arm64. List it in `callsOffGrowingStack` if it calls through a register.
- Hand-written chains today: the changed return with a stop 552 bytes on x64 (link's count), 416 on arm64.

## K8 (wipes)
- K5b does the wipes of the areas (room for the link's area depth first, then the wipe above the top). K8 has only what the moving stack needs: the form of the check that asks for the whole depth, and `stackFloor`.
- The rule of K5a cuts the check of `aesGcmSealRangeSpans`, a function that wipes. The checks that ask for a whole depth must be forced to stay.

## K9 (small stacks)
- A foreign function of more than about 90 arguments, or with a large record by value, passes 800 bytes in its stub; the link then stops with an internal error. Make it a diagnostic, or have the stub check.
- Stack and area blocks lie above every worker's stack in the address space (Windows' __chkstk against the TEB's StackLimit).
- Windows: 4,096 bytes of room hold the dispatch of a fault (about 2,600) and two special APCs (3,872).

- Cost of the mend on main (d1789333), one processor, by callgrind: `inHandler` adds about 20 instructions to a switch away (thread-ring +1.3%, ping-pong +1.7%). P4's form should be one compare on the switch path: measure the same two again when it is picked.

- **K9 owes a case:** `coroutine-churn 200000` on x64 Linux with the default `vm.max_map_count` (65,530) prints its sum. It panics at 5af44a5b's layout and on K5b (`posix.maxon:630: cannot guard a green thread's stack`, near 32,750 stacks), as each guard costs two mappings. The case runs a program of `tests/runtime` with 100,000 or more parked at once, and K9 also takes the paragraph on `vm.max_map_count` and the "about 9 KB" out of `bench/concurrency/README.md` (lines 98-99 and 112-117).

- K5b fafbf5cb on real hosts (2026-12-25): x64-windows corpus 127 passed, 0 failed, 6 unsupported; backend 292, debugger 226, driver 25, servers 5, 0 fail; arm64-macos 116 passed, 0 failed, 17 unsupported, and the same counts of the rest. The compiler built with and without MAXON_MOVE_STACKS=1 is the same bytes on both.
- RULED (orchestrator): a cost of K5b that cannot come under about 2% is a QUESTION with its choices.

## K5b as built, for K6, K7, K8, K10 (fafbf5cb; its slow path is being made cheaper on top)
- The take of an area follows the frame's setup, so the entry check goes before it. The own frame of `rt.areaMore` is hand-written stack use ahead of the body.
- `areaGrown` and `areaShrunk` may take no area. `schedMoveStacksOffset` holds n for the half that moves stacks. In the mode a record's `AreaEnd` is end/16: read it by `areaPast`.
- Tests get a frame's address by `callersFrame()`. Hand-made stack records need an area (`stack-switch`). The model has no areas. A vfork child leaves the top moved, and the caller's give repairs it.
- K8 keeps only the form of the check that asks for the whole depth, and `stackFloor`. K10: the block that is kept; HeapStats still counts a green area's pages.
- P4's form of the handlers' rule (6220097d) goes on top of K5b: `inHandler` is one compare with the thread's record of its handlers.
