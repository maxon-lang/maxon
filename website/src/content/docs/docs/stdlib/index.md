---
title: Standard Library
description: An overview of Maxon's standard library and its core functions.
sidebar:
  order: 1
---

## Overview

The standard library is a directory of ordinary Maxon source files, `stdlib/`, that ships beside the
compiler. Every program is compiled together with it, so there is nothing to import: `print`, `String`,
`Array`, `File`, `Json` and everything else on these pages are in scope in every file.

Most modules are a type used as a namespace (`File.readText`, `Clock.nowNanos`, `Json.parse`) or a type
with instance methods (`String`, `Array`, `FilePath`). A handful of names are free functions (`print`,
`printError`, `sleep`, `sha256`, `spreadHash`) and a handful are type aliases used across the library
(`ByteArray`, `StringArray`, `ExitCode`).

A message or a `spawn` factory that calls a library operation which waits on another party, such as
`HttpServer.serve` or `Scheduler.quiesce`, is
E3221; the reference names each such operation. A service
that makes a file, socket, subprocess or `HttpClient` call, or reads `stdin`, is held for as long as the peer
takes, and messages queue behind it.

Generic types are used through a type alias that names the element type:

```maxon
typealias Score = int(0 to 100)

typealias ScoreArray = Array with Score

function main() returns ExitCode
	var scores = ScoreArray.create(0)
	scores.push(90)
	print("{scores.count()}\n")
	return 0
end 'main'
```

### Pages

| Page | Sections |
|------|----------|
| [Core](#overview) | [Core Functions](#core-functions) |
| [Text](/docs/stdlib/text/#string) | String, Character, Ascii, Unicode, CharacterSet, Strconv, Markdown |
| [Collections](/docs/stdlib/collections/#array) | Array, List, Map, Set, Cell, Table, Option, FixedArray, Range, Iterators, Interfaces |
| [I/O and processes](/docs/stdlib/io/#file) | File, FilePath, Directory, Console, Stream, CommandLine, Log, Process, Process Management, Interrupts, Subprocess, SharedMemory, Pid Space, Debuggee, Sampler |
| [Network](/docs/stdlib/network/#tcpclient) | TcpClient, TcpListener, HttpClient, HttpServer, URL |
| [Data](/docs/stdlib/data/#json) | Json, Base64, Hex, Pem, Der, Sha2, Hmac, Hkdf, Rsa, Aead, AesGcm, ChaCha20Poly1305, Aes, ChaCha20, Poly1305, X25519, Ed25519, EcdhP256, Ecdsa, EcdsaP256, EcdsaP384, Hasher |
| [System](/docs/stdlib/runtime/#clock) | Clock, Scheduler, HeapStats, Reply, Random, Math, Primitive Extensions |
| [Testing](/docs/stdlib/testing/) | Testing |
| [Build](/docs/stdlib/build/) | Build |

### Names available in every file

| Name | Definition | Declared by |
|------|------------|-------------|
| `ExitCode` | `int(0 to u32.max)` on Windows, `int(0 to 255)` elsewhere | Process |
| `Byte` | `int(0 to u8.max)` | String |
| `ByteArray` | `Array with Byte` | File |
| `Count` | `int(0 to u64.max) implements ElementIndex` — what a collection's `count()` returns | Array |
| `StringArray` | `Array with String` | Json |
| `CharSet` | `Set with Character` | CharacterSet |
| `FilePathArray` | `Array with FilePath` | Directory |
| `FullRangeInt` / `FullRangeIntArray` | `int(i64.min to i64.max)` / `Array with FullRangeInt` | Builtins |
| `FullRangeFloat` | `float(f64.min to f64.max)` | Builtins |
| `IndentDepth` | `int(0 to u64.max)` — a nesting depth while `Json` renders | Json |
| `RandomDraw` / `RandomBound` / `RandomByteCount` | `int(0 to u64.max)` / `int(1 to u64.max)` / `int(0 to u64.max)` | Random |
| `RootCertificates` | `Array with ByteArray` | TlsClient |
| `BytePos`, `GraphemeIndex` | `int(0 to u64.max)` | String |
| `Codepoint` | `int(0 to 1114111)` | Character |
| `CodepointDelta` | `int(-1114111 to 1114111)` | Character |
| `AsciiValue` | `int(0 to 127)` | Character |
| `HashValue` | `int(0 to u32.max)` | Interfaces |
| `IterStep` | `int(0 to u64.max)` | Interfaces |
| `RangeBound` | `int(i64.min to i64.max)` | Range |
| `HashDigest` | `bits(64)` | Hasher |
| `OrderedWord` | `bits(64)` — a word read from or appended to a `ByteArray` in a byte order | Builtins |
| `SourceLineNumber` | `int(1 to i32.max)` | Builtins |
| `FileSize` | `int(0 to u64.max)` | File |
| `NanosOfSecond` | `int(0 to 999999999)` | File |
| `DurationMs`, `InstantMs`, `DurationNanos`, `InstantNanos` | `int(0 to u64.max)` | Clock |
| `UnixSeconds`, `UnixNanos`, `UnixDays` | `int(i64.min to i64.max)` | Clock |
| `NetworkPort` | `int(0 to 65535)` | TcpClient; also `URL.port()` |
| `EnvMap` | `Map with String, String` | Subprocess |
| `JsonNodeId` / `JsonNodeIdArray` | `int(0 to u64.max)` / `Array with JsonNodeId` | Json |
| `SegmentByteCount`, `SegmentOffset`, `SegmentWord` | see [SharedMemory](/docs/stdlib/io/#sharedmemory) | SharedMemory |

A program may declare one of these names itself. Its declaration is then what the bare name means in every
file of the program, and the library's is reached as `stdlib.ByteArray` (see
[Qualified Names](/docs/language/namespaces/#qualified-names)); the two are two types, and a value crossing
between them needs a cast. Prefer the library's alias where it fits, and otherwise give your own a
different name. A file reads its own directory's declaration of a name bare; two project declarations of one name a file can both see, in directories other than its own and the root, are refused: name the one you mean with its module.

### Names a library signature asks for

A signature may not name a type less visible than the function itself, so every type a `public`
library signature mentions, and each top-level alias below, is `public` too and can be written down in your own code — as a cast target, or
to declare a value you are about to pass in. They are listed here because they are part of the surface, not
because a program normally spells them: a value cast to the alias the signature asks for is the usual reason
to name one. Float aliases are distinct types as integer aliases are, so a value of a program's own float
alias reaches a `FullRangeFloat` or `JsonFloat` parameter through `as`; a float literal needs no cast.

| Name | Definition | Declared by |
|------|------------|-------------|
| `ElementIndex` | `int(0 to u64.max)` | Array |
| `ReportedCapacity` | `int(i64.min to i64.max)` | Array |
| `Radix` | `int(2 to 36)` — a base an integer's `fromString` reads | Core Functions |
| `EntryCount` | `int(0 to 9223372036854775808)` | Map |
| `MemberCount` | `int(0 to 9223372036854775808)` | Set |
| `IterPos` | `int(0 to u64.max)` | Range |
| `JsonInt` | `int(i64.min to i64.max)` | Json |
| `JsonFloat` | `float(f64.min to f64.max)` | Json |
| `Milliseconds` | `int(0 to u64.max)` | Sleep |
| `CivilYear` / `CivilMonth` / `CivilDay` | `int(i64.min to i64.max)` / `int(1 to 12)` / `int(1 to 31)` | Clock |
| `LogInteger`, `LogRank` | `int(i64.min to i64.max)` / `int(i32.min to i32.max)` | Log |
| `LogReal` | `float(f64.min to f64.max)` | Log |
| `SocketDeadlineMs` | `int(0 to 4294967295)` — a socket deadline | TcpClient |
| `ReadCapacity` | `int(1 to i64.max)` — the most bytes one `readSome` returns | Stream |
| `LineCap` | `int(0 to u64.max)`, implementing `BytePos` — the longest line a read takes | Stream |
| `HttpByteCap` | `int(0 to 1099511627776)` | HttpServer |
| `Pid`, `ByteLimit` | `int(0 to u64.max)` | Subprocess |
| `ExitInt` | `int(0 to u32.max)` | Subprocess |
| `WaitDeadlineMs` | `int(1 to u64.max)` — the milliseconds a `WaitDeadline.within` allows, and the finite deadline of every run that collects a child's output | Subprocess |
| `OsErrorCode` | `int(0 to u32.max)` — the Windows error code a `SubprocessError` case carries: `GetLastError` on Windows; on Linux and macOS the errno mapped onto its Windows equivalent, 31 when it has none | Subprocess |
| `EnvSourceValue` | `int(0 to 1)` | Subprocess |
| `StdioKindValue` | `int(0 to 4)` | Subprocess |
| `AssertedReal` | `float(f64.min to f64.max)` | Testing |
| `Tolerance` | `float(0.0 to f64.max)` | Testing |

`Byte` and `BytePos` are declared once, in `String` (see the table above). `BytePos`, `GraphemeIndex`,
`JsonNodeId` and `Count` implement `ElementIndex`; `EntryCount` implements `Count`; and `MemberCount` implements `EntryCount`. So each indexes an
`Array` with no cast, and any two of them compare with no cast through their common ancestor; an index of
any other alias, or of a non-integer type, is **E3005** (see
[Subtypes With `implements`](/docs/language/ranged-typealiases/#subtypes-with-implements)). An `ElementIndex` goes where
a `Count` is declared only by cast.

`Array`, `List` and `FixedArray` `count()`, `JsonDoc.arrayLength`, `Character.byteLength()` and the `count()` of a
string's codepoint and UTF-16 views return `Count`. `String.count()` returns a `GraphemeIndex` and a byte
view's `count()` a `BytePos`.

The inner typealiases that a program may write qualified are `Array.ElementArray`, `List.ElementArray`,
`Iterable.ElementArray` (each `Array with Element`) and `HttpHeaders.CaseInsensitiveHeaders`. The other inner typealiases of
the library's collections and iterators (`Map.Entry`, `Array.ElementKeep`, `List.ListIter` and the like) belong to the
library: a program passes a function or a tuple where one is asked, and it holds an iterator by inference.

### Target support

Everything that is pure computation (strings, collections, `Json`, `Base64`, `Pem`, `DerReader`, the SHA-2, HMAC
and HKDF functions, `Hasher`, `Math`, `URL` parsing) works on every target, and so does `Random`. Operating-system facilities are available on `x64-windows`,
`arm64-macos`, `arm64-linux` and `x64-linux`. On `wasm32-wasi` a program is one thread with no scheduler and reaches the host through WASI's clocks, random numbers, standard output and error, arguments and environment: a call of a file, a directory, standard input, a process, a socket or the scheduler (green threads, `async`, `spawn`, services) is refused at compile time with `E3104`, naming the runtime entry it lowers to.

### Text at the operating-system boundary

Text the operating system hands a program, or takes from it, is UTF-8 on every target: command-line
arguments, environment variable names and values, file and directory names and the names a directory
listing answers, the working directory, the executable path and shared-memory section names. On
`x64-windows` the runtime converts that text to and from UTF-16 at each call, so a name holding any
Unicode character reaches the OS intact, and a `Subprocess` child receives its arguments, environment
and working directory as UTF-16. Invalid UTF-8 handed to the OS, and an unpaired UTF-16 surrogate handed
back, each become U+FFFD.

### Compiler-managed resources

Files, directory searches and sockets are held by compiler-managed handle types (`__ManagedFile`,
`__ManagedDirectory`, `__ManagedSocket`) that release the operating-system resource when their last
reference goes out of scope. Programs use them through the library types (`File`, `Directory`,
`TcpClient`, `TcpListener`); names beginning with `__` are reserved for the compiler and the library.

### The library tier

The raw surface the library is written against belongs to the library tier: a source file in the `stdlib/`, `runtime/` or `maxon-bin/` found
above the running compiler. Anywhere else each of these is
E3185 (see
[Raw Memory and the Library Tier](/docs/language/memory-model/#raw-memory-and-the-library-tier)):

- every `__Builtins.*` intrinsic;
- `.managed`, `__ManagedMemory` and `__ManagedMemoryCursor`;
- `String.cstr()` and `cstring`;
- `Promise.inner`;
- the raw handle types `__ManagedFile`, `__ManagedDirectory`, `__ManagedSocket`, `__ManagedPages`,
  `__ManagedHandle` and `__ManagedPin`.

A program reaches the same facilities through the library:

| Reading or action | API |
|-------------------|-----|
| The allocator's counters and scavenger | [HeapStats](/docs/stdlib/runtime/#heapstats) |
| The machine's uptime, a thread's CPU time | `Clock.osTickMs()`, `Clock.threadCpuTicks()` |
| This process's id, namespace and priority; whether another process has ended | `Process.id()`, `Process.namespace()`, `Process.setPriority(level)`, `Process.priority()`, and for a process the program started its handle (`runDetached()`, `StreamingSubprocess.openProcess()`) or for one named by text a `ProcessIdentity`: `hasEnded()` or `waitExit(deadline)` |
| Logical CPUs, scheduler counters, pinning | `Scheduler.machineCpuCount()`, `Scheduler.counters()`, `Scheduler.pinToMachine()`, [`MachinePin`](/docs/stdlib/runtime/#machinepin) |
| A float's IEEE 754 bits | `Math.bitsOf(x)`, `Math.fromBits(bits)` |
| Terminal colour, raw standard input | `Console.stdoutWantsColor()`, `Console.stdin().readBytes(n)` |
| Whether a promise has finished; the first of several | `p.isComplete()`, `promises.awaitAny()` |
| Asking a coroutine to end early, its promise still awaited | [`p.requestCancel()`](/docs/language/async/#cancellation-and-dropped-promises) |
| Driving or sampling another process | [Debuggee](/docs/stdlib/io/#debuggee), [Sampler](/docs/stdlib/io/#sampler) |

### The runtime tier

A `runtime/` directory ships beside `stdlib/`, and the compiler loads both on every compile; a compiler
with only one of them beside it cannot compile anything. The runtime that every program links against is
written there in Maxon, with privileges no other source has: it may declare `__`-prefixed names and call the
raw `__Raw.*` intrinsics. A program cannot reach into it:

| Rule | Error |
|------|-------|
| A `__Raw.*` call outside `runtime/` | E3152 |
| Calling a runtime entry from outside the tier | E3004 |
| Naming a runtime entry as a function value | E3155 |

The rules for the runtime files themselves are in [The Runtime Tier](/docs/language/overview/).

### The scriptlib tier

The `scriptlib/` directory of packages shared by scripts sits beside the compiler's `stdlib/`, in the directory where
`stdlib/` is found. Each subdirectory is a package, `scriptlib.<package>`, whose `public` declarations a program that is
one source file names as it names the library's (see [Namespaces](/docs/language/namespaces/)). A directory
program, a project and a spec case see no scriptlib, a `.maxon` file directly in `scriptlib/` is never loaded, and a
top-level directory named `scriptlib` in a project is refused (E3182). `maxon check scriptlib` checks every package,
whether a program reaches it or not, and `maxon check --codegen scriptlib` carries every function of them through code
generation.

## Core Functions

These are free functions and compiler builtins available everywhere.

### Output and waiting

| Function | Description |
|----------|-------------|
| `print(value String)` | Write `value` to standard output. No newline is added. |
| `printError(value String)` | Write `value` to standard error. |
| `sleep(milliseconds int(0 to u64.max))` | Suspend the current green thread; other green threads run meanwhile. On `wasm32-wasi` the whole program waits. |
| `panic(message String)` | Stop the program: prints `panic at <file>:<line>: <message>` to stderr, exits with code 2. |

To print something that is not a `String`, interpolate it: `print("{count}\n")`.

On Windows a console takes the text as UTF-8 whatever its code page: `print`, `printError` and a logger write it as
Unicode, each byte that starts no well-formed UTF-8 sequence shows as U+FFFD, and a sequence split across two writes is one
character. A pipe or a file gets the bytes as they were written.

### Numeric builtins

| Function | Returns | Description |
|----------|---------|-------------|
| `abs(x float)` | `float` | Absolute value. A value of an integer alias is converted to `float`. |
| `sqrt(x float)` | `float` | Square root. A value of an integer alias is converted. |
| `floor(x float)` | `float` | Round toward negative infinity. |
| `ceil(x float)` | `float` | Round toward positive infinity. |
| `round(x float)` | `float` | Round to nearest; halfway cases round to even (`round(2.5)` is `2.0`). |
| `trunc(x float)` | `FullRangeInt` | Truncate toward zero; the way to turn a `float` into an integer. Cast the result to reach a narrower alias. |
| `min(a float, b float)` | `float` | The smaller value. |
| `max(a float, b float)` | `float` | The larger value. |
| `min(a int, b int)`, `max(a int, b int)` | integer | Of two integers, an integer of the operands' alias, or of the exact range of the result, so the integers need no `trunc` and no cast back. A float on either side is the float function. |

Their float result is a `FullRangeFloat`, which a narrower float alias takes through `as`.

Trigonometry, logarithms and powers are in [Math](/docs/stdlib/runtime/#math).

### Compile-time builtins

| Builtin | Description |
|---------|-------------|
| `sizeof(TypeName)` | Storage size of a type in bytes, as a constant `Count`: `int` and `float` are 8, `bool` and `Byte` are 1. |
| `countof(TypeName)` | How many elements a fixed-size container type holds, as a `Count`, such as `FixedArray with 3 Coord`. A type with no fixed element count, a runtime-sized `FixedArray with Coord` among them, is refused (E2015); ask the value for `count()`. |
| `__file__`, `__line__` | Legal only as a parameter's default value; each expands at the **call site**. |

`__line__` parameters are declared `SourceLineNumber` and `__file__` parameters `String`. The file is the
calling file's path relative to the compile root, `/`-separated on every host. Using either anywhere other
than a parameter default is error E2060.

```maxon
function check(ok bool, from String = __file__, at SourceLineNumber = __line__) returns bool
	if not ok 'bad'
		printError("{from}:{at}: check failed\n")
	end 'bad'
	return ok
end 'check'

function main() returns ExitCode
	_ = check(1 + 1 == 2)
	return 0
end 'main'
```

### Parsing text into numbers

`int`, `float`, `bool` and `Byte` each have a static `fromString` that throws `ParseError.invalidFormat`
on malformed input. A type of your own can offer the same shape by implementing `Parsable`
(`static function fromString(input String) returns Self throws <error>`).

```maxon
function main() returns ExitCode
	let n = try int.fromString("42") otherwise 0
	let f = try float.fromString("3.25") otherwise 0.0
	let b = try bool.fromString("true") otherwise false
	let y = try Byte.fromString("255") otherwise 0
	let bad = try int.fromString("x1") otherwise -1
	print("{n} {f} {b} {y} {bad}\n")
	print("{abs(-5.5)} {floor(-3.2)} {round(2.5)} {trunc(-3.7)} {min(3.0, 5.0)}\n")
	sleep(1)
	printError("done\n")
	return 0
end 'main'
```

Output: `42 3.25 true 255 -1` and `5.5 -4.0 2.0 -3 3.0` on stdout, `done` on stderr.

An integer type's `fromString` takes a second argument, `base:`, from 2 to 36 (default 10): `Count.fromString("fF",
base: 16)` is 255, the digits past 9 being the letters `a` to `z` in either case. A `-` is read as the sign of the
number even for a type with no negative member (`"-0"` is 0 there). `fromDigits(input, base:)` reads digits alone, as
Go's `strconv.ParseUint` does, so a `-` is `ParseError.invalidFormat` even before a zero: it is how a chunk size or a
group of an IP address is read.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `bool.fromString(input String)` | `bool` | `ParseError` | `true` for exactly the text `true` and `false` for exactly `false`, in lower case with nothing around it; any other text is `invalidFormat`. |
| `float.fromString(input String)` | `float` | `ParseError` | The double the text is, correctly rounded, in the type the call names: an optional `-`, digits with `_` between them, at most one `.` and an exponent `e` or `E` with an optional sign, as a float literal is written. Other text is `invalidFormat`; a magnitude past `f64.max`, or a number outside the range of the type, is `outOfRange`. |
| `float.bitsFromText(text String)` | `__FloatTextResult` | — | The 64 bits of the double the text is, read as `fromString` reads it, as the signed integer whose sign is the double's: `bits(value)` for a float literal, `overflow` for a magnitude past `f64.max`, `malformed` for other text. The result is matched by its cases; a program cannot name its type. |
| `float.textFromBits(bits FullRangeInt)` | `String` | — | The shortest text that reads back as the double of the 64 bits: no point a whole number does not need (`100`), the sign of a negative zero (`-0`), and an exponent where the first digit would stand more than seventeen places before the point or more than four after it (`1E+17`, `1E-05`). An infinity or a NaN is its bits in hexadecimal. |

### ParseError

Every `fromString` throws `ParseError`; `Parsable.fromString` is the requirement a type of your own implements to offer the same shape.

```maxon
enum ParseError implements Error
	invalidFormat
	outOfRange
end 'ParseError'
```

`invalidFormat`: the text is not written as the type's values are. `outOfRange`: the text is a number that the type, which may be an alias with a narrower range, cannot hold.

### Format specifiers

Interpolation also takes format specifiers — `"{255:x}"` is `ff`, `"{7:04}"` is `0007`, `"{3.14159:.2}"`
is `3.14`, and `"{name:q}"` prints a `String` or `Character` between quotes with the escapes of a literal. See string
interpolation in [LANGUAGE_REFERENCE.md](/docs/language/overview/).
