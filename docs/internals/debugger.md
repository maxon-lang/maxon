---
title: Debugger
description: The parts of maxon debug — the .mxdbg debug-info sidecar, its writer and reader, and the debugger that reads it.
sidebar:
  order: 6
---

`maxon debug` debugs a native program from outside it: breakpoints, stepping, backtraces and locals, on x64 Windows,
and it reads the debug info of an executable on every host. What it offers a user is under
[Commands](../CLI_REFERENCE.md#commands); this page is an outline of its parts.

## The parts

| Part | Where | Role |
| --- | --- | --- |
| The format | `maxon-bin/mxdbg/format.maxon` | The `.mxdbg` byte layout: a header of (offset, count) pairs, one array of fixed-width records for each section, and a string pool. |
| The writer and the reader | `maxon-bin/mxdbg/writer.maxon`, `reader.maxon` | `MxdbgWriter` takes the records in the order of the code and lays the sections out; `MxdbgReader` parses a file, refusing one whose magic, version or tables are wrong, and reads each record in place by index. |
| The sidecar | `maxon-bin/backend/sidecar.maxon` | `sidecarBytes` turns the lines of a linked executable's code into the files, functions, line table, types, locals, inline sites, constant words, globals and layout figures, which the build places as `<out>.mxdbg` beside it (`ast.deliver`). |
| The lines | `maxon-bin/backend/lines.maxon` | Places each unit's line rows, locals, their constant words and inline sites at their offsets in the linked code, records where each kept function starts and ends, and where the link put each global a debugger reads. |
| The locals | `maxon-bin/backend/locals.maxon` | Reads, once allocation is done, where each local and parameter is over each stretch of a function's code, or the constant a local's one register is, and the function's frame. |
| The types | `maxon-bin/backend/debugtypes.maxon` | Closes the types the locals name, with the types of their fields, cases and elements, and numbers them in the order of their names. |
| The debugger | `maxon-bin/debugger/` | The session (`session.maxon`), the commands (`commands.maxon`), the engine that plants traps and runs, steps and walks to a stop (`engine.maxon`), symbol lookup and frames (`symbols.maxon`), values (`values.maxon`), the answers and their rendering (`replies.maxon`, `text.maxon`), the instruction lengths a breakpoint needs (`decode.maxon`) and the Windows host (`host_windows.maxon`). |
| The command | `maxon-bin/driver/debug.maxon` | The `maxon debug` entry point, including `--dump-info` and `--symbolize`. |

A build writes the sidecar unless it is given `--no-debug-info` (or its project file says `debug_info: false`), and the
executable is the same bytes either way: every record is an observation of code already laid out. The debugger drives
the unmodified executable through the host's debug interface, so a debuggee carries nothing of the debugger.

## The sidecar

A row of the line table is where the span of the code changes, 20 bytes at a fixed stride so that a reader binary-searches
it; a function has its frame, its locals and the inline sites whose code it holds. The reader refuses a sidecar whose build
id differs from the executable's code, so a sidecar of another build is never believed. `debug --dump-info <exe>` prints the
sections, and `debug --symbolize <exe> <offset>...` names the function, file, line and column of code offsets.

## The session

The session starts the program as the debugger's child under the debug port, parked at its image's entry before any of its
code runs (`DebugEngine.waitLoader` plants a trap there at the loader's stop, runs the program to it and lifts it), and answers the commands in order: a batch writes one JSON object per line and a `ready` line after the launch
and after each command; a conversation writes text after a prompt. The thread that waits for the debug events is the one
that started the program, so the session pins its green thread to its machine before the launch.

**Resuming off a breakpoint.** The engine lifts the trap, single-steps the thread over the instruction and plants the trap
again. Every other thread is suspended for that one step, so a trap is out only while the stepping thread runs.

**Stepping.** A line, a call or a return is walked out of the line table, the inline sites and what each instruction did to
the stack; the lengths of the instructions between a row and an address come from `decode.maxon`, so that a trap is never
written inside one.

**Frames and values.** A stopped thread's frames are unwound by the frame pointer, with the frames of inlined calls inside each;
a local's value is read from the register or the frame slot its record names, or taken from the record's constant or the
sidecar's constant words, and rendered by its type.
