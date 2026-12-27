---
title: Debug Stream
description: The shared-memory event ring a --debugstream build writes and maxon monitor reads — its wire format, producer and consumer.
sidebar:
  order: 5
---

A program built with `--debugstream` writes events into a shared-memory ring that `maxon monitor` reads while
the program runs. What the flags and the command do for a user is under
[Commands](../CLI_REFERENCE.md#commands).

## The wire format

The producer and the consumer are compiled separately and must agree byte for byte, so each checks the other's
schema version, and a change to the layout raises it.
The producer's constants live in `runtime/debugstream.maxon`, the consumer's decoder and constants live in
`maxon-bin/debugger/stream.maxon`, and compile-time lowering lives in `maxon-bin/ir/debugstream.maxon`.
The schema version is 3.

**Segment.** A 128-byte header, a 2 MiB ring and a 64 KiB reserve that nothing writes, kept so both sides map
the same length (2,162,816 bytes total). An entry at absolute cursor position `c` lives at
`base + 128 + (c & (ringSize - 1))`.

| Offset | Header field |
| --- | --- |
| 0 | magic, `0x4D58444253545200` |
| 8 | schema version the monitor expects |
| 16 | ring size |
| 24 | write cursor (absolute; never wraps) |
| 32 | read cursor |
| 40 | flags: bit 0 is "producer alive" |
| 48 (`0x30`) | producer claim: 0 until the one process that writes this ring sets it to 1 |
| 56 | start timestamp, in monotonic milliseconds (`monotonicNanos() / 1_000_000`) |
| 64, 72 | total and dropped events |
| 80 | the doorbell's armed fill: the bytes of unread ring at which the reader wants a wake, 0 for none |
| 88 | rings of the doorbell the producer has made |
| 96 | peak ring use |
| 104 | schema version the producer announces |
| 112 | 0 until the reader makes the segment's one doorbell, then 1 |
| 120 | the start of the publisher's `ProcessIdentity`, whose id the segment's name carries: 0 until written. The publisher writes it before the magic for the sweep of ended rings ([What a ring leaves behind](#what-a-ring-leaves-behind)), and the producer does not read it |

**Entry header**, one 64-bit word: bits 0–7 the event type, 8–15 flags (bit 8 of the word is *committed*),
16–31 the entry's total size in bytes, 8-aligned, and 32–63 milliseconds since the start timestamp. An entry
never straddles the ring's end; the producer fills the tail with a padding entry (type 255), born committed.

The ring carries the log family (`0x60`–`0x63`). Every entry carries the green thread id at offset 8, the
processor id at offset 16, and a packed 64-bit fields word at offset 24:

| Code | Event | Size | Fields word and payload |
| --- | --- | --- | --- |
| `0x60` | phase begin | 32 bytes | 16-bit `nameId` (bits 0–15) and 32-bit `unitId` (bits 32–63) |
| `0x61` | phase end | 32 bytes | 16-bit `nameId` (bits 0–15) and 32-bit `unitId` (bits 32–63) |
| `0x62` | event | 48 bytes | `category` (0–7), `level` (8–15), `nameId` (16–31), `unitId` (32–63); `arg0` at offset 32 and `arg1` at offset 40 |
| `0x63` | text | 32 + 8-aligned text bytes (max 65,496 bytes) | `category` (0–7), `level` (8–15), 16-bit byte length (16–31), `unitId` (32–63); UTF-8 text at offset 32 |

The 16-bit `nameId` field bounds the name table below to 65,535 entries.

## Names

Names travel in the executable, not the ring. `__DebugStream.nameId("…")` is interned at compile time by the
checker (`c.nameIds.idOf` in `maxon-bin/check/debugstream.maxon`); `maxon-bin/ir/debugstream.maxon` lowers it
to a constant and builds the `MXDS_STRS` table (`debugStreamNameBlob`: magic, NUL, 16-bit count and
length-prefixed strings; index 0 means "no name"), which is written into the entry unit's data and kept alive
by the entry stub (`keepDebugStreamNames` in `maxon-bin/backend/start.maxon`). The monitor reads this table
from the executable it launched (`traceNamesOf` and `traceNamesIn` in `maxon-bin/debugger/stream.maxon`).

## The producer

A build carries the producer whenever `--debugstream` is passed (`p.debugStream` in
`maxon-bin/ir/debugstream.maxon`). It stays dark until the first `__DebugStream` call runs `dsBase()` and
`dsAttach()` (`runtime/debugstream.maxon`), synchronized through `schedDebugStreamOffset`. `dsAttach` adopts
the shared-memory segment named by `MAXON_DEBUGSTREAM`, checks the magic, announces `dsSchemaVersion` at
offset 104 before checking the monitor's version at offset 8, wins the claim compare-and-swap from 0 to 1 at
offset 48, and sets bit 0 ("producer alive") at offset 40.

A segment serves exactly one producer process for its life. The first process to compare-and-swap the claim
from 0 to 1 writes the ring; any other process that finds the segment emits nothing. The claim is never
released, so a process the program starts, which inherits `MAXON_DEBUGSTREAM`, stays dark whether the
program is still running or has exited.

- **Without `--debugstream`**, emit sites compile to nothing: no load, no call (`lowerDebugStream` returns 0).
- **With `--debugstream`**, each site calls its runtime entry (`debugStreamEnabled`, `debugStreamPhase`,
  `debugStreamEvent`, `debugStreamText` in `runtime/debugstream.maxon`), which checks whether the ring is
  dark (`dsBase() == dsDark`).

`dsOpenEntry` and `dsReserve` claim space under the ring's runtime lock (`lock`, Go's lock2), write the header uncommitted and
advance the write cursor; the emitter writes the identity and payload (`dsWriteIdentity`); `dsCommit` sets
the committed bit and rings a waiting reader ([The doorbell](#the-doorbell)). The producer never overwrites unread data:
with no room `dsDropped` drops the event and counts it. Log entries carry the current green thread and processor id, 0 and 0
outside the scheduler.

The write cursor is published with a release store and the commit bit with a sequentially consistent one (`STLR` on arm64,
`XCHG` on x64), so the monitor sees a header before the cursor that reaches it and a payload before the bit that commits it. The producer reads the monitor's read
cursor with an acquire load before it reuses the space behind it. The monitor reads and writes these words
through `SharedSegment.readWord` (an acquire) and `writeWord` (a release). The lock orders producers
against each other only.

## The doorbell

The reader that published a segment may make its doorbell, once, and wait on it in place of looking at the ring again and
again: a FIFO at `/dev/shm/<segment name>.wake` on Linux and `/tmp/<segment name>.wake` on macOS, readable and writable by
its owner alone as the segment is, and on Windows an event named `<segment name>.wake`, which stays set until the
reader's next arm resets it.

The reader arms the word at offset 80 with the fill it wants a wake at, in bytes, then looks at the ring again, and waits
only where the ring holds less than the fill or its oldest unread entry is uncommitted. A producer's commit loads the word;
where it is armed and the unread bytes reach it, the producer that exchanges it for 0 rings, so one arm is rung at most
once: it opens the doorbell at its first event, or on its first ring where the reader had made none by then, and keeps it, counts the ring at offset 88, and writes one byte to the FIFO or
sets the event. A commit while nothing is armed costs one acquire load. The arm and the look, and the commit and the load of
the word, are sequentially consistent, so no entry is committed unseen by both sides. Opening, the exchange and the write
take no lock and allocate nothing.

A producer's ring into a FIFO whose reader has gone is refused (`ENXIO` at the open, `EPIPE` at a write, which raises no
signal since the runtime ignores `SIGPIPE`), and one into a FIFO already holding rings does nothing (`EAGAIN`). A reader
that dies armed therefore costs its producer one ring. The reader removes the FIFO when the first ring reaches it, since the
producer then holds it open, and on the drop of the doorbell otherwise. A reader that is killed before either leaves a FIFO
that nothing reads: its producer removes it on the ring that finds it so, and otherwise it goes with its segment
([What a ring leaves behind](#what-a-ring-leaves-behind)). A producer that cannot open the doorbell, since it has no file descriptor left, arms it again for its next
commit; its reader wakes at that commit, once the doorbell opens, or at the program's end.

The doorbell is the library tier's `__RingDoor` and `__RingWatch` (`stdlib/system/sharedmemory`); a watch's `untilFilled`
waits for a fill, may be one member of an `awaitAny` and is awaited again after another member wins.

## What a ring leaves behind

A POSIX system keeps a segment's name and a doorbell's FIFO after their reader is killed, and no directory lists a segment, so
`maxon monitor`, `debug --trace` and a traced spec run mark each ring they make (`scratch.claimRing`, `maxon-bin/scratch`). The
mark is the file `<segment name>.ring` in the compiler's folder of temporary files (`<TMPDIR>/maxon-tmp`); it holds the
segment's name and its maker's identity, `<pid>@<start>` (`ProcessIdentity`), one to a line. It is made, exclusively, before
the segment and removed after the segment and the FIFO, and a name that a mark holds is not taken: the next serial is, to the
last one, past which the claim is refused. The maker
removes all three at its end, a signal's included (`monitor`, `spec-test`, `debug` and `dap` take SIGINT, SIGTERM and SIGHUP, or
a console's events, as the order to end), but for a traced session of `debug` or `dap`, whose segment and FIFO go with the
session and whose mark goes with the process.

What a killed one leaves is removed by the next command that opens a ring and has the same temporary folder. Each mark of its
pid space whose maker has ended is locked (`FileLock`, so that one sweep takes it) and judged again. A maker has ended where its
identity no longer opens or has ended; a mark that is empty or cut short holds no identity and is judged by the id in its name
alone; a mark of another pid space is never judged, and one that the sweep may not open, as another user's, stays.

A segment's name is machine-wide while its mark is one temporary folder's, so a maker of the same id under another temporary
folder may have taken the name of an ended one. The sweep therefore opens the segment under the name, without making one, and
reads whose its header says it is:

| Under the name | What the sweep removes |
| --- | --- |
| a segment of the identity that the mark holds | the segment and the FIFO, then the mark |
| a segment of another identity than the mark's | the mark alone |
| a segment that names no publisher (killed, or still at work, before it wrote the word; or an older compiler's), or any segment beside a mark that holds no identity | where no process has the id in the name, the segment and the FIFO, then the mark; otherwise nothing, and a later sweep judges again |
| no segment | the FIFO, then the mark, and the name too where no process has the id, since a segment not yet sized reads as none |

The reading and the removal are two steps, so a maker of a reused id that publishes the name between them loses it. A Windows
section and event go with their last handle, so there a removal takes only the mark. A ring whose mark is gone, as after a
cleaner of temporary files, stays until a command of the same id takes its name.

## The monitor

`maxon monitor` creates and seeds the segment — version, ring size, start timestamp, unclaimed claim, the start of its own
identity, and magic written last so a half-written header is never seen — before it spawns the program with
`MAXON_DEBUGSTREAM` naming it (`md<space>-<pid>-<serial>` via `segmentName` in
`stdlib/system/pidspace/PidSpace.maxon`, which makes every name of this process that another may meet, so the name carries the pid space and fits the 31 bytes every system takes). On Linux and macOS a segment's
name and a doorbell's FIFO outlive a publisher that is killed, and only an ended process of this id and pid space can have left
one of these names, so `publishTraceSegment` removes both (`scratch.withdrawRing`) before it publishes; a publish that is refused
all the same, as over another user's leftover, refuses the trace. Such a leftover is one that no mark in this monitor's temporary
folder leads to. On Windows a section ends with its last handle, so no name is left behind. It
refuses a producer announcing another schema version. Only the program
the monitor spawns reports into the ring; the processes that program starts report none.

While the program runs, the monitor waits for the ring's doorbell, armed for any entry, and for the program's end, and drains
the ring at each. It makes the doorbell before it starts the program, and ends the program where it cannot follow it.

Each drain (`drainTrace` in `maxon-bin/debugger/stream.maxon`) reads the committed prefix of the ring one
entry at a time (8-byte header, then payload, relying on tail padding and the 64 KiB reserve so no entry
straddles the wrap), stops at the first uncommitted entry, and publishes the read cursor. An uncommitted entry
left by a producer that exited is stepped over and counted as abandoned. The summary reports events, drops,
abandoned entries and peak ring use. A ring the wire format does not allow — an entry shorter than its header
or reaching past the write cursor, a write cursor behind the read cursor, a log entry shorter than its fields,
a negative count or a peak past the ring — is refused like another schema: the monitor stops draining, names
what it found on standard error once the program has ended, and exits with 2 (`TraceFault` in
`maxon-bin/debugger/stream.maxon`, mapped to exit code 2 by `maxon-bin/driver/monitor.maxon`).

The interactive debugger ([Debugger](debugger.md)) uses the same ring for `maxon debug --trace`: it calls
`openTrace`, passes `MAXON_DEBUGSTREAM` in the debuggee's environment, and drains the ring directly via
`TraceRing.drain` into a 4,096-line buffer (`traceLinesKept`, default `trace` reply 20 lines).
