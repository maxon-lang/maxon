# Maxon Standard Library Reference

## Overview

The standard library is a directory of ordinary Maxon source files, `stdlib/`, that ships beside the
compiler. Every program is compiled together with it, so there is nothing to import: `print`, `String`,
`Array`, `File`, `Json` and everything else on these pages are in scope in every file.
The [built-in reference](BUILTINS_gen.md) lists the signatures and behavior of functions the compiler provides.

Most modules are a type used as a namespace (`File.readText`, `Clock.nowNanos`, `Json.parse`) or a type
with instance methods (`String`, `Array`, `FilePath`). A handful of names are free functions (`print`,
`printError`, `sleep`, `sha256`, `spreadHash`) and a handful are type aliases used across the library
(`ByteArray`, `StringArray`, `ExitCode`).

A message or a `spawn` factory that calls a library operation which waits on another party, such as
`HttpServer.serve` or `Scheduler.quiesce`, is
E3221; the reference names each such operation. A service
that makes a file, socket, subprocess or `HttpClient` call, or reads `stdin`, is held for as long as the peer
takes, and messages queue behind it. So is one that waits for a file's lock (`FileLock.acquire`), which is no E3221
though another service may hold the lock: no check knows which file a path names, so services that wait for each
other's locks are found as the program runs, by the report of a deadlock, on the file systems that [FileLock](#filelock) lists.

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
| [Text](#string) | String, Character, Ascii, Unicode, CharacterSet, Strconv, ByteSearch, Markdown |
| [Collections](#array) | Array, ByteCopy, List, Map, Set, Cell, Table, FixedArray, Range, Iterators, Interfaces |
| [I/O and processes](#file) | File, Link, FilePath, Directory, Console, Stream, CommandLine, Log, Process, Process Management, Interrupts, Subprocess, SharedMemory, Pid Space, Debuggee, CpuProfile |
| [Network](#tcpclient) | TcpClient, TcpListener, HttpClient, HttpServer, URL, PercentEncoding |
| [Data](#json) | Json, Base64, Hex, Compression, Archives, Pem, Der, Key material, Sha2, Hmac, Hkdf, Rsa, Aead, AesGcm, ChaCha20Poly1305, Aes, ChaCha20, Poly1305, X25519, Ed25519, EcdhP256, Ecdsa, EcdsaP256, EcdsaP384, Hasher |
| [System](#clock) | Clock, Scheduler, HeapStats, Reply, Random, RandomSource, SeededRandom, Math, Bits, Primitive Extensions, Foreign |
| [Testing](#testing) | Testing |
| [Build](#build) | Build |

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
| `DirectoryEntryArray` | `Array with DirectoryEntry` | Directory |
| `ByteNeedleList` | `Array with ByteArray` | ByteSearch |
| `ForeignLibraryArray` | `Array with ForeignLibrary` | Build |
| `ForeignHintArray` | `Array with ForeignHint` | Build |
| `ForeignStatusArray` | `Array with CInt64` | Build |
| `FullRangeInt` / `FullRangeIntArray` | `int(i64.min to i64.max)` / `Array with FullRangeInt` | Builtins |
| `FullRangeFloat` | `float(f64.min to f64.max)` | Builtins |
| `FullRangeFloat32` | `float32(f32.min to f32.max)` | Builtins |
| `IndentDepth` | `int(0 to u64.max)` — a nesting depth while `Json` renders | Json |
| `RandomDraw` / `RandomBound` / `RandomByteCount` | `int(0 to u64.max)` / `int(1 to u64.max)` / `int(0 to u64.max)` | RandomSource |
| `RandomInteger` / `RandomFraction` | `int(i64.min to i64.max)` / `float(0.0 to 1.0)` | RandomSource |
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
| `UnixSeconds`, `UnixNanos` | `int(i64.min to i64.max)` | Clock |
| `UnixDays` | `int(-109_572_750_719_528 to 109_572_749_280_837)` | Clock |
| `NetworkPort` | `int(0 to 65535)` | TcpClient; also `URL.port()` |
| `EnvMap` | `Map with String, String` | Subprocess |
| `JsonNodeId` / `JsonNodeIdArray` | `int(0 to u64.max)` / `Array with JsonNodeId` | Json |
| `SegmentByteCount`, `SegmentOffset`, `SegmentWord` | see [SharedMemory](#sharedmemory) | SharedMemory |

A program may declare one of these names itself. Its declaration is then what the bare name means in every
file of the program, and the library's is reached as `stdlib.ByteArray` (see
[Qualified Names](LANGUAGE_REFERENCE.md#qualified-names)); the two are two types, and a value crossing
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
| `CivilYear` / `CivilMonth` / `CivilDay` | `int(-300_000_000_000 to 300_000_000_000)` / `int(1 to 12)` / `int(1 to 31)` | Clock |
| `LogInteger`, `LogRank` | `int(i64.min to i64.max)` / `int(i32.min to i32.max)` | Log |
| `LogReal` | `float(f64.min to f64.max)` | Log |
| `SocketDeadlineMs` | `int(0 to 4294967295)` — a socket deadline | TcpClient |
| `ReadCapacity` | `int(1 to i64.max)` — the most bytes one `readSome` returns | Stream |
| `LineCap` | `int(0 to u64.max)`, implementing `BytePos` — the longest line a read takes | Stream |
| `HttpByteCap` | `int(0 to 1099511627776)` | HttpServer |
| `Pid` | `int(1 to 4294967295)` — a process id, an unsigned 32-bit number on Windows; Linux and macOS give none past 2147483647 | Subprocess |
| `ByteLimit` | `int(0 to u64.max)` | Subprocess |
| `ExitInt` | `int(0 to u32.max)` | TerminationStatus |
| `WaitDeadlineMs` | `int(1 to u64.max)` — the milliseconds a `WaitDeadline.within` allows, and the finite deadline of every run that collects a child's output | Subprocess |
| `OsErrorCode` | `int(0 to u32.max)` — the Windows error code a `SubprocessError` case carries: `GetLastError` on Windows; on Linux and macOS the errno mapped onto its Windows equivalent, 31 when it has none | Subprocess |
| `LinuxErrno` | `int(1 to 4095)` — an `errno` of Linux, what `WslStartFailure.launcherRefused` carries | Wsl |
| `EnvSourceValue` | `int(0 to 1)` | Subprocess |
| `StdioKindValue` | `int(0 to 4)` | Subprocess |
| `AssertedReal` | `float(f64.min to f64.max)` | Testing |
| `Tolerance` | `float(0.0 to f64.max)` | Testing |
| `SpecValues`, `SpecFields`, `SpecVectors` | `Array with SpecValue`, `Array with SpecField`, `Array with SpecVector` | Testing |
| `SpecInteger` | `int(i64.min to i64.max)` — a whole number that a vector's argument holds | Testing |
| `SpecTextRewrite` | `function(String) returns String` — a rewrite of the texts of a vector | Testing |
| `SignedDecimal` | `int(i64.min to i64.max)` — an integer `Strconv.appendInt` writes | Strconv |
| `FileDevice` | `int(0 to u64.max)` — what tells one file system from another | File |
| `PercentKept` | `function(Byte) returns bool` — whether `PercentEncoding.encode` writes a byte as it is | PercentEncoding |
| `WordBitCount` | `int(0 to 64)` | Bits |

`Byte` and `BytePos` are declared once, in `String` (see the table above). `BytePos`, `GraphemeIndex`,
`JsonNodeId` and `Count` implement `ElementIndex`; `EntryCount` implements `Count`; and `MemberCount` implements `EntryCount`. So each indexes an
`Array` with no cast, and any two of them compare with no cast through their common ancestor; an index of
any other alias, or of a non-integer type, is **E3005** (see
[Subtypes With `implements`](LANGUAGE_REFERENCE.md#subtypes-with-implements)). An `ElementIndex` goes where
a `Count` is declared only by cast.

`Array`, `List` and `FixedArray` `count()`, `JsonDoc.arrayLength`, `Character.byteLength()` and the `count()` of a
string's codepoint and UTF-16 views return `Count`. `String.count()` returns a `GraphemeIndex` and a byte
view's `count()` a `BytePos`.

The inner typealiases that a program may write qualified are `Array.ElementArray`, `List.ElementArray`,
`Iterable.ElementArray` (each `Array with Element`). The other inner typealiases of
the library's collections and iterators (`Map.Entry`, `Array.ElementKeep`, `List.ListIter` and the like) belong to the
library: a program passes a function or a tuple where one is asked, and it holds an iterator by inference.

### Target support

Everything that is pure computation (strings, collections, `Json`, `Base64`, `Pem`, `DerReader`, the SHA-2, HMAC
and HKDF functions, `Hasher`, `Math`, `URL` parsing) works on every target, and so do `Random` and `SeededRandom`. Operating-system facilities are available on `x64-windows`,
`arm64-macos`, `arm64-linux` and `x64-linux`. On `wasm32-wasi` a program is one thread with no scheduler and reaches the host through WASI's clocks, random numbers, standard output and error, arguments and environment: a call of a file, a directory, standard input, a process, a socket or the scheduler (green threads, `async`, `spawn`, services) is refused at compile time with `E3104`, naming the runtime entry it lowers to.

### Text at the operating-system boundary

Text the operating system hands a program, or takes from it, is read as UTF-8 on every target: command-line
arguments, environment variable names and values, file and directory names and the names a directory
listing answers, the working directory, the executable path and shared-memory section names. On
`x64-windows` the runtime converts that text to and from UTF-16 at each call, so a name holding any
Unicode character reaches the OS intact, and a `Subprocess` child receives its arguments, environment
and working directory as UTF-16. Invalid UTF-8 handed to the OS, and an unpaired UTF-16 surrogate handed
back, each become U+FFFD. On the other targets the bytes pass both ways unchanged, so text from outside
a program need not be well-formed UTF-8 (see [String](#string)).

### Compiler-managed resources

Open files and sockets are held by handle types of the library (`__ManagedFile`, `__ManagedSocket`) that have
no copy and no drop: a handle is released by its `close()` alone, which the compiler requires on every path
(`E3919`). Programs use them through the library types (`File`, `Directory`, `TcpClient`, `TcpListener`);
names beginning with `__` are reserved for the compiler and the library.

### The library tier

The raw surface the library is written against belongs to the library tier: a source file in the `stdlib/`, `runtime/` or `maxon-bin/` found
above the running compiler. Anywhere else each of these is
E3185 (see
[Raw Memory and the Library Tier](LANGUAGE_REFERENCE.md#raw-memory-and-the-library-tier)):

- every `__Builtins.*` intrinsic;
- `.managed`, `__ManagedMemory` and `__ManagedMemoryCursor`;
- `String.cstr()` and `cstring`;
- `Promise.inner`;
- the raw handle types `__ManagedFile`, `__ManagedDirectory`, `__ManagedSocket`, `__ManagedPages`,
  `__ManagedHandle` and `__ManagedPin`;
- every other name beginning with `__`, but for the four given to programs (`__DebugStream`, `__EnumLookupError`,
  `__file__` and `__line__`).

A program reaches the same facilities through the library:

| Reading or action | API |
|-------------------|-----|
| The allocator's counters and scavenger | [HeapStats](#heapstats) |
| The machine's uptime, a thread's CPU time | `Clock.osTickMs()`, `Clock.threadCpuTicks()` |
| This process's id, namespace and priority; whether another process has ended | `Process.id()`, `Process.namespace()`, `Process.setPriority(level)`, `Process.priority()`, and for a process the program started its handle (`runDetached()`, `StreamingSubprocess.openProcess()`) or for one named by text a `ProcessIdentity`: `hasEnded()` or `waitExit(deadline)` |
| Logical CPUs, scheduler counters, pinning | `Scheduler.machineCpuCount()`, `Scheduler.counters()`, `Scheduler.pinToMachine()`, [`MachinePin`](#machinepin) |
| A float's IEEE 754 bits | `Math.bitsOf(x)`, `Math.fromBits(bits)`; of a float32, `Math.float32BitsOf(x)`, `Math.float32FromBits(bits)` |
| Terminal colour, what a standard stream is open on, raw standard input | `Console.stdoutWantsColor()`, `Console.kind(StandardStream.output)`, `Console.stdin().readBytes(n)` |
| Whether a promise has finished; the first of several | `p.isComplete()`, `promises.awaitAny()` |
| Waiting for one promise while keeping its outcome | [`p.wait(deadline)`](LANGUAGE_REFERENCE.md#waiting-for-one-promise) |
| Waiting for a successful promise | [`promises.awaitAnySuccess()`](LANGUAGE_REFERENCE.md#waiting-for-a-success) |
| Collecting every promise | [`promises.awaitAll()` and `promises.awaitAllSettled()`](LANGUAGE_REFERENCE.md#collecting-every-promise) |
| Asking a coroutine to end early, its promise still awaited | [`p.requestCancel()`](LANGUAGE_REFERENCE.md#cancellation-and-dropped-promises) |
| Driving another process | [Debuggee](#debuggee) |
| Where the program's own CPU time goes | [CpuProfile](#cpuprofile) |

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

The rules for the runtime files themselves are in [The Runtime Tier](LANGUAGE_REFERENCE.md).

### The scriptlib tier

The `scriptlib/` directory of packages shared by scripts sits beside the compiler's `stdlib/`, in the directory where
`stdlib/` is found. Each subdirectory is a package, `scriptlib.<package>`, whose `public` declarations a program that is
one source file names as it names the library's (see [Namespaces](LANGUAGE_REFERENCE.md#namespaces)). A directory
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

The [numeric builtins](BUILTINS_gen.md#functions) include `abs`, `sqrt`, `floor`, `ceil`, `round`, `trunc`,
`min` and `max`. A floating-point result has type `FullRangeFloat`, or `FullRangeFloat32` where an operand is a float32,
which these calculate in single precision. Use `as` to narrow it to a float alias.
For example, `round(2.5)` gives `2.0`. To convert a float to a narrower integer alias, apply `trunc` before the cast.
In `try trunc(x) as Count otherwise 0`, one handler covers both the conversion to `FullRangeInt` and the cast.
NaN, infinities and values outside [−2⁶³, 2⁶³) overflow. A constant or declared range that proves the
whole part fits lets a float pass through `trunc` without a handler.

`abs`, `sqrt`, `floor`, `ceil`, `round` and the functions of [Math](#math) take a float or an integer constant. Cast a
value of an integer alias first: `sqrt(n as FullRangeFloat)`. `trunc`, `min` and `max` take integers as well.

With two integer arguments, `min` and `max` preserve the operands' alias or infer the exact range of the result.
The result needs neither `trunc` nor a cast back to the alias.

Trigonometry, logarithms and powers are in [Math](#math).

### Compile-time builtins

| Builtin | Description |
|---------|-------------|
| `sizeof(TypeName)` | Bytes that a value of the type takes by its declaration, the same on every target, as a constant `Count`: `int` and `float` are 8, `bool` and `Byte` are 1 ([rules](LANGUAGE_REFERENCE.md#sizeof-and-countof)). |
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

```stdout
42 3.25 true 255 -1
5.5 -4.0 2.0 -3 3.0
```

It writes `done` to stderr.

An integer type's `fromString` takes a second argument, `base:`, from 2 to 36 (default 10): `Count.fromString("fF",
base: 16)` is 255, the digits past 9 being the letters `a` to `z` in either case. A `-` is read as the sign of the
number even for a type with no negative member (`"-0"` is 0 there). `fromDigits(input, base:)` reads digits alone, as
Go's `strconv.ParseUint` does, so a `-` is `ParseError.invalidFormat` even before a zero: it is how a chunk size or a
group of an IP address is read.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `bool.fromString(input String)` | `bool` | `ParseError` | `true` for exactly the text `true` and `false` for exactly `false`, in lower case with nothing around it; any other text is `invalidFormat`. |
| `float.fromString(input String)` | `float` | `ParseError` | The double the text is, correctly rounded, in the type the call names: an optional `-` and then a float literal as the language writes it, or a whole number, with or without an exponent. A digit comes first on each side of the point, `_` may follow a digit of either side, and the exponent is `e` or `E`, an optional sign and digits with no `_`: `0.5`, `5`, `1_000.5` and `1e-3` are read, and `.5`, `5.`, `1.0e` and `1.0e1_0` are not. Other text is `invalidFormat`; a magnitude past `f64.max`, or a number outside the range of the type, is `outOfRange`. |
| `float.bitsFromText(text String)` | `FullRangeInt` | `ParseError` | The 64 bits of the double the text is, read as `fromString` reads it, as the signed integer whose sign is the double's: `invalidFormat` for text not of that form, `outOfRange` for a magnitude past `f64.max`. |
| `float.textFromBits(bits FullRangeInt)` | `String` | — | The shortest text that reads back as the double of the 64 bits: no point a whole number does not need (`100`), the sign of a negative zero (`-0`), and an exponent where the first digit would stand more than seventeen places before the point or more than four after it (`1E+17`, `1E-05`). An infinity or a NaN is its bits in hexadecimal. |
| `float32.fromString(input String)` | `float32` | `ParseError` | The float32 the text is, in the type the call names, read in the form `float.fromString` reads and rounded once, from the text itself, to the nearest float32 with ties to even: never by way of the nearest double. Other text is `invalidFormat`; a magnitude that rounds past `f32.max`, or a number outside the range of the type, is `outOfRange`. |

### ParseError

Every `fromString` throws `ParseError`; `Parsable.fromString` is the requirement a type of your own implements to offer the same shape. `invalidFormat` is text that is not written as the type's values are: for a float, a float literal or a whole number with a digit on each side of a point, so `0.5` and not `.5`.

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
interpolation in [LANGUAGE_REFERENCE.md](LANGUAGE_REFERENCE.md).

## String

`String` is an immutable-by-default string of UTF-8 text. It holds bytes, which nothing checks when a program
makes one at run time: a byte that starts no well-formed UTF-8 sequence is read as U+FFFD, one byte long, and kept as
it is (see [Characters and Strings](LANGUAGE_REFERENCE.md#characters-and-strings)). Its unit of iteration and counting is the **grapheme
cluster**, a user-perceived character: `"é👍🏽".count()` is 2, although it is 10 bytes and 3 codepoints.
Positions are `StringIndex` values, which carry both a grapheme index and a byte position so stepping
never rescans the string.

`String` implements `Hashable`, `Equatable`, `Comparable` (byte order, a shorter prefix first), `Stringable`, `Iterable`
(over borrowed `String` views) and `Cloneable`.

```maxon
function main() returns ExitCode
	let s = "Hello, World"
	let parts = "a,b,,c".split(",")
	print("{parts.count()}\n")
	print("{"x-y-z".replace("-", with: "+")} {"x-y-z".replaceFirst("-", with: "+")}\n")
	let start = s.startIndex()
	let comma = try s.findFirst(",") otherwise s.endIndex()
	let head = s.slice(start, endIndex: comma)
	let five = s.sliceLength(start, length: 5)
	print("{comma.charIndex()} {head} {five}\n")
	for c in "héllo" 'each'
		print("[{c}]")
	end 'each'
	print("\n{"  padded  ".trim()}|{"Hello".toUpper()}\n")
	return 0
end 'main'
```

```stdout
4
x+y+z x+y-z
5 Hello Hello
[h][é][l][l][o]
padded|HELLO
```

### Construction and conversion

For conversions between `String` and `ByteArray`, see [`String.from` and `toByteArray`](BUILTINS_gen.md#string).

| Member | Returns | Description |
|--------|---------|-------------|
| `String.init(managed)` | `String` | The compiler's literal initializer, over library-tier storage; programs write a literal. |
| `cstr()` | `cstring` | Library tier (E3185 elsewhere): a NUL-terminated view of the bytes, for an intrinsic that takes `cstring`. Valid while the string is alive and unmodified. |
| `clone()` | `String` | An independent copy; writes to either never show through the other. |
| `toString()` | `String` | The string's own text, a copy: what `Stringable` asks of every type. |

### Properties

On non-ASCII text, `count()` takes O(n) time. Cache the result if you need it repeatedly. The `==` operator
calls `equals`. The [String builtins](BUILTINS_gen.md#string) also include `byteLength`, `isEmpty`, `isAscii`
and the `readWord64`, `readWord32` and `readWord16` methods. A [`ByteArray`](BUILTINS_gen.md#array) has
matching reads, writes and appends for each word size.

| Member | Returns | Description |
|--------|---------|-------------|
| `hash()` | `HashValue` | A hash of the string's UTF-8 bytes under the process's seed ([`Hasher`](#hasher)), so it differs between processes. It is not promised to be what a `Hasher` that folds those bytes gives. |
| `compare(other String)` | `Ordering` | Orders by the bytes, a shorter string that the other starts with first; `<`, `<=`, `>` and `>=` call it. |

### Search

See the [String search methods](BUILTINS_gen.md#string) for `contains`, `containsCharacter`, `startsWith`,
`endsWith`, `findFirst` and `findLast`.

### Indexing and Slicing

The [String builtins](BUILTINS_gen.md#string) cover `startIndex`, `endIndex`, `indexAfter`, `charAt` and
the three slicing methods `slice`, `sliceLength` and `sliceBytes`. To walk backwards, use `indexBefore`.

| Member | Returns | Description |
|--------|---------|-------------|
| `indexBefore(idx StringIndex)` | `StringIndex` | Previous grapheme boundary. Throws `StringError` at `startIndex()`. |

A slice, like `trim`, `trimStart` and `trimEnd`, is a view of the receiver's bytes made with no allocation and no copy. A view is read, compared, interpolated and sliced again, and a `let` or `var` that holds one keeps the receiver alive and unchanged until its last use (a change to the receiver first is E3186). Storing a view in a field or an element, returning it or passing it `consumes` is refused (E3900, or E3901 for a view expression stored straight into a field); copy it with `.clone()` first.

For `charIndex()` and `bytePos()`, see the [StringIndex builtins](BUILTINS_gen.md#stringindex).
`StringIndex` implements `Equatable` and `Comparable`.

| `StringIndex` member | Returns | Description |
|----------------------|---------|-------------|
| `equals(other StringIndex)` | `bool` | True when both have the same grapheme index. |
| `compare(other StringIndex)` | `Ordering` | Orders by grapheme index. |

```maxon
function main() returns ExitCode
	let s = "héllo"
	var i = s.endIndex()
	while i != s.startIndex() 'backwards'
		i = try s.indexBefore(i) otherwise break
		print("{s.charAt(i)}")
	end 'backwards'
	print("\n")
	return 0
end 'main'
```

```stdout
olléh
```

### Transforming

The [String builtins](BUILTINS_gen.md#string) include `replace`, `replaceFirst`, `toLower` and `toUpper`.
For example, `"Héllo".toUpper()` gives `"HéLLO"`.

| Member | Returns | Description |
|--------|---------|-------------|
| `split(delimiter String)` | `StringArray` | The pieces between delimiters, empty pieces included. An empty delimiter, or an empty string, gives a one-element array. |
| `splitOn(chars CharacterSet = CharacterSet.whitespacesAndNewlines)` | `StringArray` | The pieces between runs of the clusters `chars` holds, none empty. |
| `cutPrefix(prefix String)` | `borrowed String` | The string after `prefix`, as Go's `strings.CutPrefix` cuts it, a view of the receiver. Throws `StringError.notFound` where the string does not start with `prefix`; Go's `TrimPrefix` is `try text.cutPrefix(prefix) otherwise text`. |
| `cutSuffix(suffix String)` | `borrowed String` | The string before `suffix`, as `strings.CutSuffix` cuts it. Throws `StringError.notFound` where the string does not end with `suffix`. |
| `lines()` | `StringArray` | The lines as Go's `bufio.ScanLines` reads them: cut at each LF, a CR before it dropped, no line after a final LF (an empty string has none), a CR inside a line kept. Each line is a copy. |
| `repeated(count Count)` | `String` | The string written `count` times. |
| `padStart(width Count, fill String = " ")` | `String` | Add padding before the string. |
| `padEnd(width Count, fill String = " ")` | `String` | Add padding after the string. |
| `countOccurrences(needle String)` | `Count` | How many occurrences of `needle` there are that do not overlap. |

Both padding methods measure `width` in grapheme clusters, as `count()` does. Terminal columns can differ.
An empty `fill` always panics. Otherwise a string already at least `width` clusters long comes back unchanged.
For a shorter string, the methods repeat `fill` and take only the clusters needed from its last copy.
For example, `"山".padStart(4, fill: "ab")` gives `"aba山"` and `"山".padEnd(4, fill: "ab")` gives `"山aba"`.
The methods count before joining. Clusters can merge at a join, so `"\n".padStart(2, fill: "\r")` gives
`"\r\n"`, a single cluster.

### Trimming

| Member | Returns | Description |
|--------|---------|-------------|
| `trim(chars CharacterSet = CharacterSet.whitespacesAndNewlines)` | `borrowed String` | Remove characters in `chars` from both ends; by default Unicode whitespace and newlines. |
| `trimStart(chars CharacterSet = CharacterSet.whitespacesAndNewlines)` | `borrowed String` | From the start only. |
| `trimEnd(chars CharacterSet = CharacterSet.whitespacesAndNewlines)` | `borrowed String` | From the end only. |

Trimming walks grapheme clusters, so
`"\r\n"` is one unit: a set holding `'\r'` but not `"\r\n"` trims neither.

### Views

Use [`bytes()`, `codepoints()` or `utf16()`](BUILTINS_gen.md#string) to iterate in units other than grapheme clusters.

| Member | Returns | Iterates |
|--------|---------|----------|
| `createIterator()` | `StringIterator` | Each grapheme cluster as a borrowed `String` |

Each view has `count()` and `createIterator()`, and works in `for`-`in`. A `ByteView`'s `count()` is a
`BytePos`; a `CodepointView`'s and a `UTF16View`'s is a `Count`. A view reads the string's own bytes in place.
`StringIterator` implements `Iterator with String`, each element a view of the string's next grapheme cluster:

| `StringIterator` member | Returns | Throws | Description |
|-------------------------|---------|--------|-------------|
| `current()` | `borrowed String` | — | The grapheme cluster at the position, lent as a view of the string. |
| `advance()` | — | `IterationError` | Moves to the next cluster; `exhausted` at the last. |

### Building a String

There is no `StringBuilder` and no `String.append`. A `String` is built by interpolation, and an interpolation assigned back
to the `String` it starts with, `s = "{s}{x}"`, appends in place: the growth is geometric, so appending in a loop is
amortized constant time per byte, and an interpolation is one allocation with each part written into place.

```maxon
function main() returns ExitCode
	var text = ""
	for i in 1 to 3 'each'
		text = "{text}item {i};"
	end 'each'
	print("{text} {text.isEmpty()}\n")
	return 0
end 'main'
```

```stdout
item 1;item 2;item 3; false
```

### Errors and aliases

```maxon
enum StringError implements Error
	notFound
	invalidIndex
end 'StringError'
```

`BytePos` and `GraphemeIndex` are both `int(0 to u64.max)`.

## Character

`Character` is one grapheme cluster, such as the literal `'é'` or `'👍🏽'`, or the result of
`String.charAt`. It implements `Hashable`, `Equatable`, `Comparable` (byte-wise), `Stringable` and
`Cloneable`, and it works as the bound of a range: `for c in 'a' to 'e'`.

See the [Character builtins](BUILTINS_gen.md#character) for byte and codepoint access, `asciiValue`,
`advanceBy` and `equals`.

| Member | Returns | Description |
|--------|---------|-------------|
| `Character.fromString(input String)` | `Character` | The character the text is, when the text is exactly one grapheme cluster; an empty text, or one of several clusters, throws `ParseError.invalidFormat`. |
| `clone()` | `Character` | An independent copy. |
| `compare(other Character)`, `hash()` | | Interface conformances. `hash()` is the `String.hash()` of the cluster's UTF-8 bytes. |

```maxon
enum CharacterError implements Error
	notAscii
end 'CharacterError'
```

`AsciiValue` is `int(0 to 127)`; `Codepoint` is `int(0 to 1114111)`.

```maxon
function main() returns ExitCode
	let e = 'é'
	let a = try 'A'.asciiValue() otherwise 0
	let refused = try e.asciiValue() otherwise 0
	print("{e.codepoint()} {e.byteLength()} {a} {refused}\n")
	return 0
end 'main'
```

```stdout
233 2 65 0
```

## Ascii

`Ascii` classifies a `Character` by ASCII rules only; any character outside ASCII answers `false`. For
Unicode classification use [CharacterSet](#characterset).

| Function | True when the character is |
|----------|----------------------------|
| `Ascii.isDigit(c Character)` | `0`–`9` |
| `Ascii.isAlpha(c Character)` | `a`–`z` or `A`–`Z` |
| `Ascii.isAlphanumeric(c Character)` | a letter or a digit |
| `Ascii.isUpper(c Character)` | `A`–`Z` |
| `Ascii.isLower(c Character)` | `a`–`z` |
| `Ascii.isWhitespace(c Character)` | space, tab, `\n` or `\r` |

```maxon
function main() returns ExitCode
	print("{Ascii.isDigit('7')} {Ascii.isAlpha('é')} {Ascii.isUpper('Q')} {Ascii.isWhitespace('\t')}\n")
	return 0
end 'main'
```

```stdout
true false true true
```

## Unicode

| Function | Returns | Description |
|----------|---------|-------------|
| `Unicode.isWhitespace(cp Codepoint)` | `bool` | True for every codepoint with the Unicode `White_Space` property: tab through carriage return, space, NEL, no-break space, the U+2000 space block, line and paragraph separators, and the other spaces. |
| `Unicode.isPrint(cp Codepoint)` | `bool` | True for a codepoint that prints, as Go's `unicode.IsPrint` decides it: a letter, mark, number, punctuation or symbol by Unicode 16's general categories, or the space U+0020. No other space, no control or format character, surrogate, private-use or unassigned codepoint prints. |

| Function | Returns | Description |
|----------|---------|-------------|
| `unicodeGeneralCategory(cp Codepoint)` | `GeneralCategory` | The Unicode 16 General_Category of `cp`, the number of its category in the table below. A free function, not a member of `Unicode`. |

| Name | Definition | Description |
|------|------------|-------------|
| `GeneralCategory` | `int(0 to 29)` | A general category's number: 0 `Cn` (unassigned); 1 `Lu`, 2 `Ll`, 3 `Lt`, 4 `Lm`, 5 `Lo`; 6 `Mn`, 7 `Mc`, 8 `Me`; 9 `Nd`, 10 `Nl`, 11 `No`; 12 `Pc`, 13 `Pd`, 14 `Pe`, 15 `Pf`, 16 `Pi`, 17 `Po`, 18 `Ps`; 19 `Sc`, 20 `Sk`, 21 `Sm`, 22 `So`; 23 `Zs`, 24 `Zl`, 25 `Zp`; 26 `Cc`, 27 `Cf`, 28 `Co`, 29 `Cs`. |

```maxon
function main() returns ExitCode
	print("{Unicode.isWhitespace(32)} {Unicode.isWhitespace(160)} {Unicode.isWhitespace(65)}\n")
	print("{Unicode.isPrint(32)} {Unicode.isPrint(160)} {Unicode.isPrint(0x4E2D)}\n")
	return 0
end 'main'
```

```stdout
true true false
true false true
```

## CharacterSet

A `CharacterSet` is a set of characters defined by Unicode general categories, explicit members, or both.
It is what the `String` trimming methods take. The presets below are `public static let` constants: constant
data, read as `CharacterSet.letters` with no call. `from` builds a set of exactly the characters given.

| Member | Contents |
|--------|----------|
| `CharacterSet.whitespaces` | Space separators (Zs) and tab — no newlines |
| `CharacterSet.newlines` | LF, CR, CRLF, VT, FF, NEL, line and paragraph separators |
| `CharacterSet.whitespacesAndNewlines` | Both of the above |
| `CharacterSet.decimalDigits` | Decimal digits (Nd) |
| `CharacterSet.letters` | Letters and marks (L\*, M\*) |
| `CharacterSet.lowercaseLetters` | Lowercase letters (Ll) |
| `CharacterSet.uppercaseLetters` | Uppercase and titlecase letters (Lu, Lt) |
| `CharacterSet.alphanumerics` | Letters, marks and numbers (L\*, M\*, N\*) |
| `CharacterSet.punctuation` | Punctuation (P\*) |
| `CharacterSet.symbols` | Symbols (S\*) |
| `CharacterSet.controlCharacters` | Control and format characters (Cc, Cf) |
| `CharacterSet.from(chars CharSet)` | A function, not a preset: exactly the characters given; `CharSet` is `Set with Character` |

| Member | Returns | Description |
|--------|---------|-------------|
| `contains(c Character)` | `bool` | True when `c` is a member or falls in one of the set's categories. |

```maxon
function main() returns ExitCode
	var members = CharSet.create()
	members.insert('x')
	members.insert('y')
	let xy = CharacterSet.from(members)
	print("[{"xyhixy".trim(xy)}] [{"123abc456".trim(CharacterSet.decimalDigits)}]\n")
	print("{CharacterSet.symbols.contains('$')} {CharacterSet.lowercaseLetters.contains('ß')}\n")
	return 0
end 'main'
```

```stdout
[hi] [abc]
true true
```

## Strconv

`Strconv` writes text between quotes with Go's escapes, as Go's `strconv` package quotes a string or a rune: the form
Go's `%q` prints and a Go program reads back. It is not the quoting of a Maxon literal, which `"{text:q}"` writes. It
also appends an integer in decimal to bytes.

| Member | Returns | Description |
|--------|---------|-------------|
| `Strconv.quote(text String)` | `String` | `text` between double quotes, as Go's `strconv.Quote` writes it. |
| `Strconv.appendQuote(text String, mutates into ByteArray)` | — | The same, written after the bytes of `into` with no String made, as Go's `strconv.AppendQuote`. |
| `Strconv.quoteRune(rune Codepoint)` | `String` | `rune` between single quotes, as Go's `strconv.QuoteRune` writes it. A surrogate is written as U+FFFD. |
| `Strconv.appendInt(value SignedDecimal, mutates into ByteArray)` | — | The decimal digits of `value`, with `-` ahead of them where it is below 0, written after the bytes of `into` with no String made, as Go's `strconv.AppendInt`. |
| `Strconv.appendUint(value Count, mutates into ByteArray)` | — | The same of a count, as Go's `strconv.AppendUint`. |

What each codepoint is written as:

| Codepoint | Written as |
|-----------|------------|
| The quote (`"`, or `'` in `quoteRune`) and `\` | Itself after a backslash. |
| One that prints (`Unicode.isPrint`) | Itself. |
| BEL, BS, FF, LF, CR, HT and VT | `\a`, `\b`, `\f`, `\n`, `\r`, `\t` and `\v`. |
| Any other control below U+0020, and DEL | `\xNN`. |
| Any other below U+10000 | `\uNNNN`. |
| Any other | `\UNNNNNNNN`. |
| A byte of `text` that starts no well-formed UTF-8 sequence | `\xNN`, that byte alone; the next byte is read afresh. |

The hex digits are lower case. A byte that starts no well-formed sequence is a continuation byte, an overlong form, a
surrogate, a value past U+10FFFF or the start of a sequence the text ends inside.

```maxon
function main() returns ExitCode
	print("{Strconv.quote("tab\there \"é\"")}\n")
	print("{Strconv.quote(String.from(ByteArray from [0x61, 0xFF, 0xC2, 0xA0]))}\n")
	print("{Strconv.quoteRune(0x27)} {Strconv.quoteRune(0x1F600)} {Strconv.quoteRune(0xE0001)}\n")
	return 0
end 'main'
```

```stdout
"tab\there \"é\""
"a\xff\u00a0"
'\'' '😀' '\U000e0001'
```

## Markdown

`Markdown` reads the structure of a Markdown document (its fenced blocks, the cases of a spec file and its comment
lines) and the white space around a line's content, so that every reader of a document (the compiler's formatter,
its spec runner, the gate's samples step and the converter) finds the same blocks and comment lines. What a
fence's tag means stays with each reader. A comment line is a line that opens with `<!--`; the spec files'
`<!-- test: name -->` and `<!-- env: NAME=VALUE -->` lines are such.

| Member | Returns | Description |
|--------|---------|-------------|
| `Markdown.commentAt(text String, at Count, until Count)` | `MarkdownComment` | Reads the line from byte `at` up to `until`, ignoring trailing white space. Throws `MarkdownError.noComment` unless the line starts with `<!--`. |
| `Markdown.commentKey(body String)` | `String` | The word a comment's body starts with, before its first `:`, or the whole body when it has none, with the white space at both ends left out. |
| `Markdown.commentValue(body String)` | `String` | The text after the body's first `:`, trimmed at both ends. A final `:` gives the empty string. A body without a `:` throws `MarkdownError.noValue`. |
| `Markdown.commentText(body String)` | `String` | The comment line that holds `body`: `<!-- body -->`. |
| `Markdown.commentOpener()` | `String` | What opens a comment, `<!--`. |
| `Markdown.commentCloser()` | `String` | What closes a comment, `-->`. |
| `Markdown.maxonFenceTag()` | `String` | The tag that marks a fenced block as Maxon, `maxon`, and in a spec case its source. |
| `Markdown.testsHeading()` | `String` | The heading of a spec file's section of cases, `## Tests`. |
| `Markdown.caseBlockRole(tag String)` | `CaseBlockRole` | What a fenced block tagged `tag` is to the test of the spec case that holds it: `source` for `maxon`, `prose` for no tag or `text`, and `result` for any other tag, which says what the run must print, exit with or be refused with. |
| `Markdown.indentEnd(text String, begin Count, until Count)` | `Count` | Where the text from `begin` until `until` starts once the spaces and tabs that indent it are left out. |
| `Markdown.trimStart(text String, begin Count, until Count)` | `Count` | Where the text from `begin` until `until` starts once its leading white space (a space, a tab, a line feed, a vertical tab, a form feed and a carriage return) is left out. |
| `Markdown.trimEnd(text String, begin Count, until Count)` | `Count` | Where the text from `begin` until `until` ends once its trailing white space is left out. |
| `Markdown.startsWithAt(text String, at Count, until Count, prefix String)` | `bool` | Whether the text from `at` until `until` starts with `prefix`. |
| `Markdown.indexOfByte(text String, c Byte, at Count, until Count)` | `Count` | Where the first byte `c` of the text from `at` until `until` is, or `until` when there is none. |

### MarkdownComment

A `MarkdownComment` is what `commentAt` finds:

| Member | Type | Description |
|--------|------|-------------|
| `body` | `String` | The text between `<!--` and the `-->` that ends the line, with the white space at both ends left out, so that `<!--  test: x -->` and `<!-- test: x<TAB>-->` read alike. Where the line has no `-->`, the rest of the line. |
| `closed` | `bool` | Whether the line ends with `-->`. |
| `opensCase()` | `bool` | Whether the comment is the marker that opens a spec case: its key is `test`. |
| `caseName()` | `String` | The text after the marker's `test:`, trimmed as by `Markdown.commentValue`. Throws `MarkdownError.noValue` if the marker lacks a `:`. |

```maxon
function main() returns ExitCode
	let line = "<!--  test: counts in order\t-->"
	let comment = try Markdown.commentAt(line, at: 0, until: line.byteLength()) otherwise return 1
	let name = try comment.caseName() otherwise return 1
	print("{comment.body}|{comment.closed}|{comment.opensCase()}|{name}\n")
	print("{Markdown.commentText(Markdown.commentKey("env: A=1"))}\n")
	return 0
end 'main'
```

```stdout
test: counts in order|true|true|counts in order
<!-- env -->
```

### MarkdownError

| `MarkdownError` case | Meaning |
|---|---|
| `noComment` | The line does not open with `<!--`. |
| `noValue` | The comment body has no `:`. |

### MarkdownDocument

`MarkdownDocument.scan(text String)` reads a document's structure. A fence of three or more backticks after the
line's indent, then the block's tag, which holds no backtick, opens a fenced block (a line such as
` ```x ``` and more ` is prose with inline code), and a line of at least as many backticks and nothing
else closes it: a line with text after its backticks does not. A block that no line closes runs to the end of the
document. A heading or a comment line counts only outside a fenced block and at the start of its line; a heading
ends the case before it, and only what follows the `## Tests` heading holds cases. Offsets are bytes of the text,
and lines are counted from 1.

| Member | Type | Description |
|--------|------|-------------|
| `MarkdownDocument.scan(text String)` | `MarkdownDocument` | The structure of the document `text`. |
| `blocks` | `Array with FencedBlock` | The document's fenced blocks, in text order. |
| `cases` | `Array with SpecCase` | The spec cases of the `## Tests` section, in text order. |
| `tests` | `TestsHeading` | Where the first `## Tests` heading stands. |
| `loose` | `Array with PlacedComment` | The comment lines that no case holds: in the Tests section every one, and above it the markers of a case. |

```maxon
function main() returns ExitCode
	let doc = MarkdownDocument.scan("## Tests\n<!-- test: one -->\n  ```maxon\n  main\n  ```\n```stdout\nx\n")
	for block in doc.blocks 'blocks'
		print("{block.tag}|[{block.indent}]|{block.line}|{block.closeLine}|{block.closed}\n")
	end 'blocks'
	print("{doc.cases.count()}\n")
	return 0
end 'main'
```

```stdout
maxon|[  ]|3|5|true
stdout|[]|6|8|false
1
```

The file ends inside the `stdout` block, which is why its second line says `false`.

### TestsHeading

| `TestsHeading` case | Meaning |
|---|---|
| `missing` | The document has no `## Tests` heading. |
| `at(line Count)` | The first such heading is on `line`, counting from 1. |

### FencedBlock

A `FencedBlock`:

| Member | Type | Description |
|--------|------|-------------|
| `tag` | `String` | The text after the opening fence's backticks, with the white space at both ends left out: empty for a fence with none. |
| `indent` | `String` | The spaces and tabs before the opening fence. |
| `open` | `Count` | Where the opening fence's line starts. |
| `line` | `Count` | The opening fence's line. |
| `begin` | `Count` | Where the block's text starts: the line after the opening fence. |
| `until` | `Count` | Where the block's text ends: where the closing fence's line starts, or the text's length. |
| `after` | `Count` | Where the text after the closing fence's line starts, or the text's length. |
| `closeLine` | `Count` | The closing fence's line, or one past the document's last line when no line closes the block. |
| `closed` | `bool` | Whether a line closes the block. |
| `inCase` | `bool` | Whether the block belongs to a spec case. |
| `inner` | `InnerFence` | The first tagged fence inside the block with enough backticks to close it. |

### InnerFence

| `InnerFence` case | Meaning |
|---|---|
| `opensAt(line Count)` | Such a fence opens on `line`. |
| `closedCleanly` | The block holds no such fence. Check `closed` separately to tell whether it has a closing fence. |

### SpecCase

A `SpecCase` is a `<!-- test: name -->` line of the `## Tests` section, with the comment lines and the fenced blocks
that follow it up to the next marker or heading:

| Member | Type | Description |
|--------|------|-------------|
| `marker` | `PlacedComment` | The marker's comment line, whose `caseName()` names the case. |
| `next` | `Count` | Where the line after the marker starts. |
| `comments` | `Array with PlacedComment` | The comment lines between the marker and the next marker or heading. |
| `firstBlock`, `untilBlock` | `Count` | The case's blocks are those of the document's `blocks` from `firstBlock` until `untilBlock`. |

### PlacedComment

A `PlacedComment` is a comment line of a document and its line, counted from 1:

| Member | Type | Description |
|--------|------|-------------|
| `comment` | `MarkdownComment` | The comment. |
| `line` | `Count` | Its line. |

### CaseBlockRole

`CaseBlockRole` is what `Markdown.caseBlockRole` answers for a fenced block of a spec case:

```maxon
enum CaseBlockRole
	source
	prose
	result
end 'CaseBlockRole'
```

`source` is the program the test runs, a block tagged `maxon`; `prose` holds nothing of the test; `result` says by its tag what the run must print, exit with or be refused with.

## Array

`Array` is a growable, contiguous, generic sequence. Declare a concrete type with `typealias`, or write a
literal: `[1, 2, 3]`. `Array` implements `Iterable` and `Cloneable`; it is also `Hashable` and `Equatable`
when its element is. `equals` (and `==`) compares two arrays element by element through the element's own
`equals`, and equal arrays hash equal. `hash()` is a [`Hasher`](#hasher) fold, so it differs between
processes. An array whose elements are equal exactly when their bits are (every integer type, `Byte`
included, and a payload-free enum that declares neither `hash` nor `equals`) is folded as one run of its
storage bytes; any other array (`float`, `String`, an element with its own `hash` or `equals`)
folds each element's `hash()` in turn.

```maxon
typealias Score = int(i64.min to i64.max)

typealias ScoreArray = Array with Score

function main() returns ExitCode
	var a = ScoreArray.create(0)
	a.push(5)
	a.push(1)
	a.push(4)
	let last = a.pop()
	a.insert(0, value: 9)
	a.sort()
	for x in a 'each'
		print("{x} ")
	end 'each'
	a.sortBy(function(x Score, y Score) gives y.compare(x))
	let first = try a.first() otherwise 0
	let missing = try a.get(50) otherwise -1
	print("\n{last} {first} {missing} {a.contains(9)}\n")
	return 0
end 'main'
```

```stdout
1 5 9 
4 9 -1 true
```

### Creating

Call [`Array.create`](BUILTINS_gen.md#array) through an alias. Even an empty array states its capacity
(`ScoreArray.create(0)`, E3195 if omitted): `create(n)` holds `n` zero elements, and `create(n, zeroed: false)` is an
empty array with room for `n`. A buffer of at most 232 bytes fits in the same allocation as the array.
The `zeroed:` argument must be a literal. Use `create(n, zeroed: false)` for a struct, a `String`, a nested
container, a `Promise`, a ranged alias that excludes zero or an enum or union with no zero raw value.
Zero-initializing those elements is E3106.

| Member | Returns | Description |
|--------|---------|-------------|
| `[a, b, c]` | `Array` | A literal; its element type is inferred from context or from the first element. |
| `clone()` | `Array` | An independent copy. Each record, `String` or union element is cloned; an array of scalars shares its storage copy-on-write, which separates on the first write to either, unless the storage was created at a known size of at most 256 bytes, which is copied at once. An element that is a record holding a field at an interface type is copied through that field's conformer; an element held at an interface type itself is refused (a value at an interface type is two machine words, which no element holds). A copy of an element that is or holds a promise is E3141. |
| `Array.from(source Iterable)` | `Array` | Collect every element of an iterable, called through an alias (`ScoreArray.from(range)`). The iterable must bind `Element` to the alias's own element (E3127). |
| `Array.ElementArray` | alias | `Array with Element`, the array of the same element; declared where `Element` is `Equatable`. A program's extension of `Array` may name it bare. |
| `managed` | field | The array's raw storage, for `appendMemory` and library code. Library tier: reading it elsewhere is E3185. |

### Reading

See the [Array builtins](BUILTINS_gen.md#array) for `count`, `isEmpty`, `capacity`, `get`, `first`, `last`
and `slice`. Use `.clone()` to keep a copy of a borrowed element. A [slice](#arrayview) can be read, iterated
or passed to a `let` parameter of the view's type. To keep its elements beyond the borrow, use `toArray()`.

`contains` and `containsSequence` require `Element implements Equatable`.

| Member | Returns | Description |
|--------|---------|-------------|
| `findFirst(element Element)` | `ElementIndex` | The index of the first element equal to `element`; throws `ArraySearchError.notFound`. Requires `Element implements Equatable`. |
| `findFirstWhere(keep function(Element) returns bool)` | `ElementIndex` | The index of the first element `keep` holds for, as Go's `slices.IndexFunc` finds it; throws `ArraySearchError.notFound`. Any element type. `containsWhere(keep)`, Go's `slices.ContainsFunc`, is the iterable's. |
| `binarySearch(target Element)` | `(ElementIndex, bool)` | In a sorted array, where `target` is or would go to keep it sorted, and whether it is there, as Go's `slices.BinarySearch` answers: the first index whose element is not below `target`, and whether that element equals it. Requires `Element implements Comparable`. |
| `binarySearchBy(probe function(Element) returns Ordering)` | `(ElementIndex, bool)` | `binarySearch` for an array sorted by what `probe` compares, as Go's `slices.BinarySearchFunc`: `probe` says how an element compares to a target it captures (`lessThan` before it, `equalTo`, `greaterThan` after it). Any element type. |
| `joined(separator String = "")` | `String` | The elements written one after another as interpolation writes them, with `separator` between each two. Requires `Element implements Stringable`. |

### Writing

The [Array mutation methods](BUILTINS_gen.md#array) include `set`, `push`, `append`, `pop`, `insert`,
`remove`, `swapRemove`, `dropEmpty` and `clear`. For an array of promises, each of
`awaitAny`, `awaitAnySuccess`, `awaitAll` and `awaitAllSettled` requires a `var`
array or a `mutates` parameter or receiver because each promise can have only one waiter.

| Member | Description |
|--------|-------------|
| `appendMemory(source)` | Append every element of raw storage (another array's `managed`) without wrapping it in an `Array`. Its argument is library-tier storage, so library code calls it; a program appends another array with `append`. |

### Capacity and length

An array grows by doubling while small and eases toward 1.25x once it is large.
See [Array capacity and length operations](BUILTINS_gen.md#array) for `reserve`, `resize`, `truncate`,
`growFilled` and `refill`. For elements with no zero value, even a call to `resize` that only shrinks the
array is E3106. Use `growFilled` for a `Copyable` element and `truncate` for a `Droppable` element.

### Sorting

| Member | Description |
|--------|-------------|
| `sort()` | Stable sort by `Comparable.compare`. Requires `Element implements Comparable`. |
| `sortUnstable()` | Unstable sort (pattern-defeating quicksort). Requires `Element implements Comparable`. |
| `sortBy(cmp function(Element, Element) returns Ordering)` | Stable sort by a comparator; any element type. |
| `sortUnstableBy(cmp function(Element, Element) returns Ordering)` | Unstable sort by a comparator. |

### Iterating

| Member | Returns | Description |
|--------|---------|-------------|
| `createIterator()` | `ArrayIterator` | Positioned at the first element. Throws `IterationError.exhausted` when empty. |
| `cursor()` | `ArrayIterator` | The same as `createIterator()`. |
| `filter(consumes self, keep function(Element) returns bool)` | `Array` | The elements `keep` holds for, in order: the array is consumed, each kept element is moved into the result and the rest are dropped, so nothing is copied and an element of any type is kept. Requires `Element implements Droppable`. |
| `swap(mutates self, i ElementIndex, j ElementIndex)` | — | Exchanges the elements at `i` and `j` in place, moving them between their slots; an index at or past `count()` panics. |
| `hash()` | `HashValue` | The array's hash, where its element is `Hashable` and `Equatable`: a [`Hasher`](#hasher) fold, so it differs between processes. |

`map` and `containsWhere(predicate)` come from [Iterable](#interfaces), and so does `filter` for an array that is borrowed rather than consumed: it copies each kept element.

### Waiting for a successful promise

| Member | Returns | Throws | Description |
|---|---|---|---|
| `awaitAnySuccess(mutates self)` | `ElementIndex` | [`PromiseError`](#promiseerror) | On an array of promises that can fail, waits for a success and gives the lowest successful index seen on the scan. All outcomes stay in the array. The element type must meet `FallibleAwaitable`. |

### Collecting every promise

For work returning `T` and throwing `E`, the [collectors](LANGUAGE_REFERENCE.md#collecting-every-promise)
take every promise, leaving the array empty. Cancellation asks all pending jobs to stop and the wait continues
until each has finished.

| Member | Returns | Throws | Description |
|---|---|---|---|
| `awaitAll(mutates self)` | `Array with T` or nothing for void | `E` for fallible work only | Gives results in input order, or throws the lowest indexed failure after every job finishes. Fallible work requires droppable results and errors. |
| `awaitAllSettled(mutates self)` | `Array with PromiseOutcome with (T, E)` or `Array with PromiseCompletion with E` for void | — | Gives every outcome in input order. Requires work that can throw. |

`PromiseOutcome with (T, E)` holds `success(value T)` or `failure(error E)`.
`PromiseCompletion with E` holds `success` or `failure(error E)`.

### PromiseError

```maxon
enum PromiseError implements Error
	noSuccess
end 'PromiseError'
```

| Case | Meaning |
|---|---|
| `noSuccess` | The collection holds no promises or every promise it holds failed. Each failed promise still holds its original error. |

### ArrayError

```maxon
enum ArrayError implements Error
	indexOutOfBounds
	emptySlot
end 'ArrayError'
```

`indexOutOfBounds` means the index lies outside `[0, count())`. `emptySlot` identifies a missing element
in a collection with slots, such as a removed entry in a [`SlotMap`](#slotmap).

### ArraySearchError

```maxon
enum ArraySearchError implements Error
	notFound
end 'ArraySearchError'
```

`notFound`: `findFirst` found no element equal to the one it was given, or `findFirstWhere` no element a test holds for.

### ArrayView

The [ArrayView builtins](BUILTINS_gen.md#arrayview) operate on the elements of a slice. Search results
are indexes relative to the view.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `findFirst(element Element)` | `ElementIndex` | `ArraySearchError` | The index in the view of its first element equal to `element`. Requires `Element implements Equatable`. |
| `findFirstWhere(keep function(Element) returns bool)` | `ElementIndex` | `ArraySearchError` | The index in the view of its first element that `keep` holds for, as Go's `slices.IndexFunc` finds it. |
| `containsWhere(keep function(Element) returns bool)` | `bool` | — | Whether `keep` holds for an element of the view, as Go's `slices.ContainsFunc` tests. |
| `binarySearch(target Element)` | `(ElementIndex, bool)` | — | Where `target` is in the view, which is sorted, or would go to keep it sorted, and whether it is there, as Go's `slices.BinarySearch` answers. Requires `Element implements Comparable`. |
| `binarySearchBy(probe function(Element) returns Ordering)` | `(ElementIndex, bool)` | — | `binarySearch` for a view sorted by what `probe` compares, as Go's `slices.BinarySearchFunc`. |

## ByteCopy

`ByteCopy` copies runs of bytes into a byte array that already holds room for them, each in one call of the runtime's
copy. To append a range of bytes, append a slice (`out.append(try bytes.slice(a, endIndex: b) otherwise ... .toArray())`),
which the compiler makes one copy.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `ByteCopy.within(mutates bytes ByteArray, from Count, to Count, count Count)` | — | `ArrayError` | Copies the `count` bytes from `from` over those from `to` on, as if through a copy, so the two runs may overlap. |
| `ByteCopy.repeatBack(mutates bytes ByteArray, at Count, distance Count, count Count)` | — | `ArrayError` | Writes `count` bytes from `at` on, each the byte `distance` before it, so that a `distance` below `count` repeats the `distance` bytes before `at`: the match of an LZ77 decompressor. `distance` is 1 to `at`. |
| `ByteCopy.copy(source ArrayView with Byte, mutates into ByteArray, at Count)` | — | `ArrayError` | Copies the bytes of `source`, a `ByteArray` or a slice of one, over those of `into` from `at` on. |

Each throws `ArrayError.indexOutOfBounds` where a run does not lie inside the array, and then writes nothing.

```maxon
function main() returns ExitCode
	var window = b"ab......"
	try ByteCopy.repeatBack(window, at: 2, distance: 2, count: 4) otherwise return 1
	try ByteCopy.copy(b"!", into: window, at: 6) otherwise return 2
	try ByteCopy.within(window, from: 5, to: 7, count: 1) otherwise return 3
	print("{String.from(window)}\n")
	return 0
end 'main'
```

```stdout
ababab!b
```

## List

`List` is a ring buffer over an array: O(1) insertion and removal at both ends and O(1) access by index, and O(n) insertion
and removal in the middle, which move the elements on the nearer side of the index. It implements
`Iterable` and array construction: `List from [1, 2, 3]`, an array literal. An `Array` value after `from` is refused
(`E3005`); a list is filled from one by appending each element.

| Member | Returns | Complexity | Description |
|--------|---------|-----------|-------------|
| `List.create()` | `List` | O(1) | An empty list. |
| `count()` | `Count` | O(1) | Number of elements. |
| `isEmpty()` | `bool` | O(1) | True when empty. |
| `first()` | `borrowed Element` | O(1) | Lends the element; throws `ArrayError` when empty. A copy is `.clone()`. |
| `last()` | `borrowed Element` | O(1) | Lends the element; throws `ArrayError` when empty. |
| `get(index)` | `borrowed Element` | O(1) | Lends the element; throws `ArrayError.indexOutOfBounds`. |
| `prepend(consumes value Element)` | — | O(1) | Move `value` to the front. |
| `append(consumes value Element)` | — | O(1) | Move `value` to the back. |
| `insert(at, consumes value Element)` | — | O(n) | `at` may be `0` through `count()`. Past `count()` throws `ArrayError.indexOutOfBounds`. Needs an `Element` that can be dropped. |
| `removeFirst()` | `Element` | O(1) | Throws `ArrayError` when empty. |
| `removeLast()` | `Element` | O(1) | Throws `ArrayError` when empty. |
| `remove(at)` | `Element` | O(n) | Throws `ArrayError.indexOutOfBounds`. |
| `clear()` | — | O(n) | Remove every element. Needs an `Element` that can be dropped. |
| `dropEmpty(consumes self)` | — | O(1) | End an empty list of values that have destructors. |
| `clone()` | `List` | O(n) | The built-in deep copy, as of every `Copyable` type. A copy of an element that is or holds a promise is E3141. |
| `createIterator()` | `ListIterator` | O(1) | Throws `IterationError.exhausted` when empty. |
| `List.ElementArray` | alias | — | `Array with Element`, the array of the list's element. |

`ListIterator` implements `Iterator with Element`:

| `ListIterator` member | Returns | Throws | Description |
|-----------------------|---------|--------|-------------|
| `current()` | `borrowed Element` | — | Lends the element at the position; the list keeps it. |
| `advance()` | — | `IterationError` | Moves to the next element, wrapping round the ring; `exhausted` after the last. |

The list's throwing methods throw `ArrayError`.

```maxon
typealias Score = int(i64.min to i64.max)

typealias ScoreList = List with Score

function main() returns ExitCode
	var list = ScoreList.create()
	list.append(2)
	list.prepend(1)
	try list.insert(2, value: 3) otherwise panic("index is within [0, count]")
	let front = try list.removeFirst() otherwise 0
	for value in list 'each'
		print("{value} ")
	end 'each'
	print("\n{front} {list.count()}\n")
	return 0
end 'main'
```

```stdout
2 3 
1 2
```

## Map

`Map` is a hash table from keys to values. The key type must be `Hashable` and `Equatable`. Maps are built
with `create()` or a dictionary literal `["a": 1, "b": 2]`, and iterate as `(key, value)` tuples in table
order, which is unspecified: it follows the process's hash seed, so it is not the order of insertion and differs
from run to run, for a map of any size. Sort the keys, or keep an `Array` beside the map, where an order is needed.
The seed's resistance to keys chosen to collide covers `String`, `Character`, `Array`, integer and float keys and
keys whose `hash()` is built with [`Hasher`](#hasher). A table
resizes when its entries and removals fill seven eighths of it. Keys whose hashes are equal, or too alike
to tell tables apart by, share a table that grows in place, so the map's memory stays linear in its
entries; a lookup among keys of one hash compares with each of them.

| Member | Returns | Description |
|--------|---------|-------------|
| `Map.create()` | `Map` | An empty map. |
| `insert(consumes key Key, consumes value Value)` | — | Add a new entry. Throws `MapError.keyAlreadyExists` when the key is present. |
| `upsert(consumes key Key, consumes value Value)` | — | Add the entry, or replace the value of an existing key. |
| `get(key Key)` | `borrowed Value` | Lends the value; throws `MapError.keyNotFound`. A copy is `.clone()`. |
| `contains(key Key)` | `bool` | Key test. |
| `remove(key Key)` | `bool` | Remove the entry; true when the key was present. |
| `count()` | `EntryCount` | Number of entries. |
| `getCapacity()` | table capacity | Total slots in the table: `0` for a map from `create()` until its first insert, `8` after that for a map of at most eight entries. A table is rebuilt or split once its entries plus the removals since its last rebuild reach 7/8 of its slots, so the capacity after a run of inserts and removes follows that sequence. |
| `clone()` | `Map` | The built-in independent copy of every key and value; writing either map leaves the other unchanged. A map whose values are or hold promises is E3141. |
| `createIterator()` | `MapIterator` | Throws `IterationError.exhausted` when empty. |

`MapIterator` implements `Iterator with (Key, Value)`:

| `MapIterator` member | Returns | Throws | Description |
|----------------------|---------|--------|-------------|
| `current()` | `borrowed (Key, Value)` | — | The entry at the position, a pair of lent key and value. |
| `key()` | `borrowed Key` | — | The key of the current entry alone, which a `Set` walks. |
| `advance()` | — | `IterationError` | Moves to the next entry in table order; `exhausted` after the last. |

`insert` and `upsert` take the key and the value `consumes`: a value built for the call moves in with no copy, and a caller
that goes on using its key writes `key.clone()`. A key that is an element of a collection is E3901, and one used after the
call is E3102. A frozen value given for a key or value of the type it holds is E3197; `thaw(...)` gives an owned copy. The
table owns its keys, which it never writes, so a key's hash stays the one it was filed under. `insert`, `upsert` and `remove`
need a `Key` and a `Value` that can be dropped.

### MapError

```maxon
enum MapError implements Error
	keyNotFound
	keyAlreadyExists
end 'MapError'
```

`keyNotFound`: `get` was given a key the map does not hold. `keyAlreadyExists`: `insert` was given a key the map holds.

### Using a Map

```maxon
typealias Age = int(0 to 150)

typealias Ages = Map with String, Age

function main() returns ExitCode
	var ages = Ages.create()
	try ages.insert("ann", value: 30) otherwise panic("new key")
	try ages.insert("ann", value: 31) otherwise 'duplicate'
		print("ann is already present\n")
	end 'duplicate'
	ages.upsert("bob", value: 25)
	ages.upsert("ann", value: 32)
	let ann = try ages.get("ann") otherwise 0
	print("{ann} {ages.contains("bob")} {ages.remove("bob")} {ages.count()}\n")
	for (name, age) in ages 'each'
		print("{name}: {age}\n")
	end 'each'
	return 0
end 'main'
```

```stdout
ann is already present
32 true true 1
ann: 32
```

## Set

`Set` is a hash set. The element type must be `Hashable` and `Equatable`. Build one with `create()`,
`Set from [1, 2, 3]`, an array literal; an `Array` value after `from` is refused (`E3005`), and a set is filled from
one by inserting each element. Iteration order is unspecified: as a `Map`'s, it follows the process's hash seed
and differs from run to run, for a set of any size. The seed's resistance to elements chosen to collide covers
`String`, `Character`, `Array`, integer and float elements and elements whose `hash()` is built with
[`Hasher`](#hasher). Elements whose hashes are equal, or too alike to tell tables apart by, share a table that
grows in place, so the set's memory stays linear in its members; a lookup among elements of one hash compares with
each of them.

| Member | Returns | Description |
|--------|---------|-------------|
| `Set.create()` | `Set` | An empty set. |
| `insert(consumes element Element)` | — | Move an element in; inserting a present element does nothing. Needs an `Element` that can be dropped. |
| `contains(element Element)` | `bool` | Membership test. |
| `remove(element Element)` | `bool` | Remove; true when the element was present. |
| `count()` | `MemberCount` | Number of elements. |
| `getCapacity()` | table capacity | Total slots in the table. A table is rebuilt or split once its members plus the removals since its last rebuild reach 7/8 of its slots, so the capacity after a run of inserts and removes follows that sequence. |
| `clone()` | `Set` | The built-in independent copy of every element; changing either set leaves the other unchanged. |
| `createIterator()` | `SetIterator` | Throws `IterationError.exhausted` when empty. |

`SetIterator` implements `Iterator with Element`:

| `SetIterator` member | Returns | Throws | Description |
|----------------------|---------|--------|-------------|
| `current()` | `borrowed Element` | — | The element at the position. |
| `advance()` | — | `IterationError` | Moves to the next element in table order; `exhausted` after the last. |

`insert` takes the element `consumes`, as `Map.insert` takes a key: an element built for the call moves in with no copy, and a
caller that goes on using it writes `element.clone()`. The set owns its elements, which it never writes.

```maxon
typealias Tags = Set with String

function main() returns ExitCode
	var tags = Tags.create()
	tags.insert("red")
	tags.insert("red")
	tags.insert("blue")
	print("{tags.count()} {tags.contains("red")} {tags.remove("red")} {tags.count()}\n")
	return 0
end 'main'
```

```stdout
2 true true 1
```

## Cell

`Cell with T` is a named place that holds one `T` or none. `T` is any type, a noncopyable one included. A cell
is an ordinary record, so it lives in a field. It keeps its value in an array of none or one,
so a value that is 0 is a value, and a value moves in with `fill` and out with `take`; `held` lends it in place.

```maxon
type Job
	export var n as ElementIndex

	static function create(n ElementIndex) returns Self
		return Self{n: n}
	end 'create'
end 'Job'

typealias JobCell = Cell with Job

function main() returns ExitCode
	var cell = JobCell.create("jobs")
	cell.fill(Job.create(3))
	print("{cell.isFull()} {cell.held().n}\n")
	let job = cell.take()
	print("{job.n} {cell.isEmpty()}\n")
	return 0
end 'main'
```

```stdout
true 3
3 true
```

| Member | Returns | Description |
|--------|---------|-------------|
| `Cell.create(name String)` | `Cell` | An empty cell. `name` appears in the panic of a misuse. |
| `isEmpty()` / `isFull()` | `bool` | Whether the cell holds a value. |
| `fill(mutates self, consumes item T)` | — | Moves `item` into the cell. Panics naming the cell when it is full. |
| `replace(mutates self, consumes item T)` | — | Moves `item` in whether or not the cell was full, dropping what it held; `T` is `Droppable`. |
| `held()` | `borrowed T` | Lends the value and leaves it in the cell. Panics naming the cell when it is empty. |
| `take(mutates self)` | `T` | Moves the value out. Panics naming the cell when it is empty. |
| `clear(mutates self)` | — | Empties the cell, dropping what it held; an empty cell stays empty. `T` is `Droppable`. |

### Slots

`Slots with T` is a fixed number of slots, each holding one `T` or none, at indexes that never move. `put` fills an empty slot, `take` moves a value out and leaves its slot empty, and `get` lends the value in place; each misuse is a `SlotError` the caller handles. Whether a slot is filled is a flag of its own, never read off the value, which may be 0.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Slots.create(count ElementIndex)` | `Slots` | — | `count` empty slots. |
| `Slots.from(consumes values Array with T)` | `Slots` | — | A slot for each of `values`, in their order, every one filled: how slots of values that cannot be dropped, which `put` does not take, are filled. |
| `count()` | `Count` | — | How many slots there are, filled or empty. |
| `isEmpty(at ElementIndex)` | `bool` | — | Whether the slot at `at` holds nothing; a slot past the last holds nothing, so it answers true there rather than failing. |
| `put(mutates self, at ElementIndex, consumes value T)` | — | `SlotError` | Puts `value` in the empty slot at `at`; `full` where the slot holds a value, `outOfRange` past the last slot, dropping `value` either way. `T` is `Droppable`. |
| `replace(mutates self, at ElementIndex, consumes value T)` | — | `SlotError` | Puts `value` in the slot at `at`, dropping what it held; `outOfRange` past the last slot, dropping `value`. `T` is `Droppable`. |
| `take(mutates self, at ElementIndex)` | `T` | `SlotError` | Moves the value at `at` out, leaving its slot empty; `empty` where the slot holds none, `outOfRange` past the last slot. |
| `get(at ElementIndex)` | `borrowed T` | `SlotError` | Lends the value at `at`, which stays in its slot; `empty` where the slot holds none, `outOfRange` past the last slot. |
| `awaitAny(mutates self)` | `ElementIndex` | — | Waits for a promise to finish and gives its slot's index. As with `Array.awaitAny`, only one coroutine can wait on the collection at a time. Each promise remains in its slot, including the winner. Empty slots are skipped. The call panics if all slots are empty. `T` is `Awaitable`. |
| `awaitAnySuccess(mutates self)` | `ElementIndex` | [`PromiseError`](#promiseerror) | Waits for a success and gives the lowest successful slot index seen on the scan. Skips empty slots and failures, leaving each outcome in place. Throws `noSuccess` if every slot is empty or every held promise failed. `T` is `FallibleAwaitable`. |
| `awaitAll(mutates self)` | Array of results or nothing for void | Work's error if fallible | As for [Array](#collecting-every-promise), taking occupied slots in increasing index order. Skips empty slots and leaves every slot empty without changing the size. |
| `awaitAllSettled(mutates self)` | Array of `PromiseOutcome` or `PromiseCompletion` | — | As for [Array](#collecting-every-promise), returning one outcome per occupied slot in increasing index order. Skips empty slots and leaves every slot empty without changing the size. |
| `dropEmpty(consumes self)` | — | — | Ends the slots, none of which may hold a value, so slots of values that cannot be dropped end; slots that hold one panic. |
| `drain(mutates self)` | `Array with T` | — | Moves every value out, in the order of their slots, and leaves every slot empty. |

### SlotError

```maxon
enum SlotError implements Error
	full
	empty
	outOfRange
end 'SlotError'
```

`full`: `put` met a filled slot. `empty`: `take` or `get` met an empty one. `outOfRange`: the index is past the last slot.

### SlotMap

`SlotMap with T` is a keyed store of elements, unordered, that replaces pointers: `insert` gives the key of the element it stores, and the key finds the element until `remove` takes it out. A graph, a tree or a linked structure is a `SlotMap` of nodes that name each other by key. A key finds its element only while its slot holds that element: `remove` makes every key of it stale, and a slot that `remove` freed is reused by a later `insert` under a new generation, which the old key does not match. `insert` never makes a key stale, but it may move the elements' storage, which is why a place `get` lends does not outlive a change of the map. A `SlotMap` implements `Iterable with (T, SlotMapIterator)`.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `SlotMap.create()` | `SlotMap` | — | An empty map. |
| `count()` | `Count` | — | How many elements the map holds. |
| `isEmpty()` | `bool` | — | Whether the map holds none. |
| `contains(key SlotKey with T)` | `bool` | — | Whether the key names an element of this map. |
| `insert(mutates self, consumes value T)` | `SlotKey with T` | — | Stores the value and gives its key. A key the map gave before stays valid. |
| `get(key SlotKey with T)` | `borrowed T` | `ArrayError` | Lends the element the key names, to read or to change; `emptySlot` where the key names none, as a key of a removed element does. |
| `remove(mutates self, key SlotKey with T)` | `T` | `ArrayError` | Takes the element the key names out of the map, which makes every key of it stale; `emptySlot` where the key names none. |
| `dropEmpty(consumes self)` | — | — | Ends the map, which must hold no element, so a map of values with destructors ends; a map that holds one panics. |
| `createIterator()` | `SlotMapIterator` | `IterationError` | Walks the elements in the order of their slots, which no program may rely on. |

### SlotMapIterator

A `SlotMapIterator` yields each element lent, skipping the free slots:

| `SlotMapIterator` member | Returns | Throws | Description |
|--------------------------|---------|--------|-------------|
| `current()` | `borrowed T` | — | The element at the position. |
| `advance()` | — | `IterationError` | Moves to the next element that a key names; `exhausted` after the last. |

## Table

`Table with (K, T)` is a grow-only array whose elements are named by keys of a type of their own. The range analysis proves
that a key names an element, so `get` and `set` test nothing when the program runs and need no `try`. A graph, a tree or an
arena of nodes that name each other is a table and keys. [`SlotMap`](#slotmap) is the keyed store that removes elements.

The key `K` is a typealias of its own that implements the built-in `TableKey` over its whole range,
`int(0 to i64.max)`; any other key is **E3005**. A plain integer is not a `K`, and each table's key type keeps its keys
apart from another's.

```maxon
typealias NodeKey = int(0 to i64.max) implements TableKey

union NextNode
	last
	link(key NodeKey)
end 'NextNode'

type Node
	export var name as String
	export var next as NextNode

	static function create(consumes name String) returns Self
		return Self{name: name, next: NextNode.last}
	end 'create'
end 'Node'

typealias Nodes = Table with (NodeKey, Node)

function main() returns ExitCode
	var nodes = Nodes.create()
	let a = nodes.push(Node.create("a"))
	let b = nodes.push(Node.create("b"))
	nodes.get(a).next = NextNode.link(b)
	nodes.set(b, value: Node.create("c"))
	for k in nodes.keys() 'each'
		print("{k}={nodes.get(k).name} ")
	end 'each'
	print("{nodes.count()}\n")
	return 0
end 'main'
```

```stdout
0=a 1=c 2
```

Call [`Table.create()`](BUILTINS_gen.md#table) through the table's type alias. To preallocate space,
call `reserve` on the new table. `set` requires `T implements Droppable`, and `side` requires
`V implements Copyable`. For `keys(from: a, to: b)`, the compiler must prove `a <= b <= count()`
where the range is made (**E3057**).

`for x in table` lends each element, as an array's loop does. Nothing removes an element, so a key stays a key of its table
while the table lives. A lent element does not outlive a change of the table (**E3186**).

A `KeyRange with K` is a value that a program stores, passes and walks: `for k in run` gives each key of it, and holds no
borrow of the table, so the body may push. Only a table makes one (**E3076**).

### Which keys are known

`get` and `set` take a key that the compiler knows is one of that table's; any other is **E3057**. A key is known where:

- the table's `push` gave it;
- it is the variable of a `for` over the table's `keys()`;
- `let key = try table.check(k) otherwise ...` gave it, and the failure leaves. Bind the result before passing it to `get`;
- it is read out of the table's [owner](#the-owner-of-a-table);
- a `match` or a conditional expression gives it, and each arm that gives a value gives a key of that table:
  `let k = match link.next 'next'` with the arms `link(key) gives key` and `last gives panic("no next")`;
- it is a parameter of a function whose parameters hold exactly one table of its key type.

The last is a [precondition](LANGUAGE_REFERENCE.md#preconditions) that the function states with no clause of its own,
`requires k < t.count()`, and every call proves it (**E3976**). With two tables of the key type among the parameters, a
`requires` clause says which one. A `KeyRange` parameter is tied the same way, by its end. A requirement of an interface
ties its parameters likewise, and a method that meets several requirements has the same ties from each (**E3977**). A
message of a service has no tie to a table of the service's state: it converts such a key with `check`.

A call that only grows a table keeps its keys known. Replacing the table, or passing it to a call that may replace it, ends
them. A clone is another table, whose keys `check` gives.

### The owner of a table

A record with a `Table` field owns that table, and holds at most one table of each key type (**E3005**). Every key and
`KeyRange` of that type in the record belongs to its table, including a key in a union payload, field or element. The
compiler proves each at the store and knows it at the read:

```maxon
typealias NodeKey = int(0 to i64.max) implements TableKey

typealias Weight = int(0 to 1000)

typealias Weights = Table with (NodeKey, Weight)

typealias Keys = Array with NodeKey

type Graph
	export var weights as Weights
	export var roots as Keys

	static function create() returns Self
		return Self{weights: Weights.create(), roots: Keys.create(0)}
	end 'create'

	function addRoot(mutates self, weight Weight)
		self.roots.push(self.weights.push(weight))
	end 'addRoot'

	function firstWeight() returns Weight
		let k = try self.roots.get(0) otherwise return 0
		return self.weights.get(k)
	end 'firstWeight'
end 'Graph'

function main() returns ExitCode
	var graph = Graph.create()
	graph.addRoot(3)
	print("{graph.firstWeight()}\n")
	return 0
end 'main'
```

The variable of a `for` over an array of keys is not known to be the table's; convert it with `check`.

These are **E3057**:

- a stored key that is not proven, such as a number (`roots.push(0)`), and `resize(n)` on an array of keys;
- a key stored, or a table replaced, through a method that lends a place in a value holding the owner, or through a
  requirement: the call does not name the owner;
- a part of the owner passed to a call that may store a key in it: pass the owner;
- the table replaced alone, or passed to a call that may replace it, while the owner holds keys of it: replace the owner
  whole;
- a key read out of a `clone()` of a part of the owner, where an argument or a loop that runs after the copy may replace the
  table: compute the argument into a variable first.

### SideTable

`SideTable with (K, V)` holds one value for each key of the table it was made from, such as a mark for each node of a graph.
`table.side(value)` makes it. Of the [SideTable methods](BUILTINS_gen.md#sidetable), `set` requires
`V implements Droppable`.

A key of the table reads and writes a side table only where `side()` made it, or `extend(to:)` grew it, after the table last
grew; otherwise `get` and `set` are **E3057**. A function that takes a side table beside the one table of its key requires
`s.count() >= t.count()`, which every call proves (**E3976**). A `for` does not walk a side table (**E3005**): walk the
table's `keys()`.

```maxon
typealias NodeKey = int(0 to i64.max) implements TableKey

typealias Nodes = Table with (NodeKey, String)

function main() returns ExitCode
	var nodes = Nodes.create()
	let a = nodes.push("a")
	var marks = nodes.side(false)
	marks.set(a, value: true)
	let b = nodes.push("b")
	marks.extend(to: nodes)
	print("{marks.get(a)} {marks.get(b)}\n")
	return 0
end 'main'
```

```stdout
true false
```

## FixedArray

`FixedArray` is a fixed-size array whose element count is part of its type: `FixedArray with 3 Coord`
holds exactly three elements, and `countof(Vec3)` is the constant `3`. A `FixedArray with Coord` with no count
is [runtime-sized](LANGUAGE_REFERENCE.md#runtime-sized-fixed-arrays): its length is given to `create(n)`. It
implements `Iterable`. The growable array is [`Array`](#array).

Choose the [`FixedArray.create` overload](BUILTINS_gen.md#fixedarray) that matches the alias.
Give a length only for a runtime-sized alias (**E3194**). For example, use `Vec3.create(value: v)`
for a sized alias and `Buf.create(n, value: v)` for `typealias Buf = FixedArray with Coord`.
Supply `value:` for managed elements, aliases excluding zero and enums or unions without a zero raw
value (**E3106**). Each slot of a managed element holds its own reference to `v`. A fixed array
takes one allocation at any size. Its length stays fixed for its lifetime.

| Member | Returns | Description |
|--------|---------|-------------|
| `FixedArray from [a, b, c]` | `FixedArray` | A literal; the count is the literal's length, through a runtime-sized alias too. |
| `clone()` | `FixedArray` | An independent copy. A fixed array of scalars shares its storage copy-on-write, which separates on the first write to either; a fixed array of managed elements clones each element. |

An index the compiler proves inside `0 to N-1` makes `get` and `set` total: the call cannot throw, is
written without `try`, and a `try` on it is **E3944**. A proven index is a constant, a value whose ranged
type lies inside (`typealias Lane = int(0 to 2) implements ElementIndex` for a `FixedArray with 3`), the
counter of a counted `for` loop between compile-time bounds inside the size, or a `let` computed from
those. A constant index at or past the size is **E3005**. Any other index is checked at run time and needs
`try` (**E3057** without it), as every index into a runtime-sized fixed array is. See
[Fixed arrays](LANGUAGE_REFERENCE.md#fixed-arrays-and-proven-indices).

```maxon
typealias Coord = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Coord

function readOr(v Vec3, index ElementIndex, fallback Coord) returns Coord
	return try v.get(index) otherwise fallback
end 'readOr'

function main() returns ExitCode
	var v = Vec3.create()
	v.set(1, value: 7)
	for i in 0 upto countof(Vec3) 'fill'
		v.set(i, value: try v.get(i) + 1 otherwise 0)
	end 'fill'
	let literal = FixedArray from [1, 2, 3]
	var sum = 0 as Count
	for x in literal 'each'
		sum = try sum + x otherwise 0
	end 'each'
	print("{v.count()} {countof(Vec3)} {v.get(1)} {readOr(v, index: 3, fallback: -1)} {sum}\n")
	return 0
end 'main'
```

```stdout
3 3 8 -1 6
```

## Range

In a `for` header, `start to end` and `start upto end` compile to a counted loop with no allocation.
Anywhere else they are values:

| Expression | Type | Visits |
|------------|------|--------|
| `start to end` | `Range` | `start` through `end`, both included |
| `start upto end` | `OpenRange` | `start` up to but excluding `end` |

Both implement `Iterable with (RangeBound, RangeIterator)`; `RangeBound` is `int(i64.min to i64.max)`.

### OpenRange

`OpenRange` is the half-open range, and `Range` the inclusive one; their members:

| Member | Returns | Description |
|--------|---------|-------------|
| `Range.create(start RangeBound, finish RangeBound)` | `Range` | The same as `start to finish`. |
| `OpenRange.create(start RangeBound, endExclusive RangeBound)` | `OpenRange` | The same as `start upto endExclusive`. |
| `Range.createIterator()` | `RangeIterator` | Throws `IterationError.exhausted` for an empty range (`finish < start`). |
| `OpenRange.createIterator()` | `RangeIterator` | Throws `IterationError.exhausted` for an empty range (`endExclusive <= start`). |

`RangeIterator` implements `BidirectionalIterator with RangeBound`, and so `Iterator with RangeBound`:

| `RangeIterator` member | Returns | Description |
|------------------------|---------|-------------|
| `RangeIterator.create(first RangeBound, last RangeBound)` | `RangeIterator` | Both inclusive. Throws `exhausted` when `last < first`. |
| `current()` | `RangeBound` | The current value. |
| `index()` | `IterPos` | Steps taken from `first`. |
| `advance()` | — | Throws `exhausted` at `last`. |
| `retreat()` | — | Throws `atStart` at `first`. |

```maxon
function main() returns ExitCode
	let inclusive = 1 to 4
	var total = 0 as RangeBound
	for x in inclusive 'sum'
		total = try total + x otherwise 0
	end 'sum'
	for (i, x) in (10 upto 13).enumerated() 'each'
		print("{i}:{x} ")
	end 'each'
	print("total={total}\n")
	return 0
end 'main'
```

```stdout
0:10 1:11 2:12 total=10
```

## Iterators

A live iterator always points at a valid element, so `current()` cannot fail; navigation throws
`IterationError`. `createIterator()` on an empty collection throws `IterationError.exhausted` instead of
returning an iterator with nothing under it.

```maxon
enum IterationError implements Error
	exhausted
	atStart
end 'IterationError'
```

`exhausted`: an `advance` past the last element. `atStart`: a `retreat` before the first. A failed move
leaves the position unchanged.

### ArrayIterator

`ArrayIterator` (what `Array.createIterator()` and `Array.cursor()` return)
implements `BidirectionalIterator with Element` and adds random access:

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `current()` | `Element` | — | The element at the position. |
| `index()` | `int(0 to u64.max)` | — | The position. |
| `advance()` | — | `IterationError` | Forward one; `exhausted` at the end. |
| `retreat()` | — | `IterationError` | Back one; `atStart` at position 0. |
| `seek(index)` | — | `IterationError` | Jump to an absolute position; `exhausted` when out of bounds. |
| `peek(ahead)` | `Element` | `IterationError` | The element `ahead` positions on, without moving. |

`advanceBy(n)` and `retreatBy(n)` come from `Iterator` and `BidirectionalIterator` (see [Default methods](#default-methods)).
They step one at a time, so a move that fails part-way leaves the iterator where the
throw happened. `IterStep` is unsigned: the direction is the method you call, so a negative step is refused
at the argument door rather than read as a move the other way.

```maxon
typealias Score = int(i64.min to i64.max)

typealias ScoreArray = Array with Score

function main() returns ExitCode
	var values = ScoreArray.create(0)
	for i in 1 to 5 'fill'
		values.push(i * 10)
	end 'fill'
	var c = try values.cursor() otherwise panic("not empty")
	try c.advance() otherwise panic("has a second element")
	let ahead = try c.peek(2) otherwise 0
	print("{c.index()} {c.current()} {ahead}\n")
	try c.advanceBy(3) otherwise panic("in range")
	let beyond = try c.peek(1) otherwise -1
	print("{c.current()} {beyond}\n")
	return 0
end 'main'
```

```stdout
1 20 40
50 -1
```

### The other iterators

| Iterator | Produced by | Element |
|----------|-------------|---------|
| `ListIterator` | `List.createIterator()` | the list's element |
| `MapIterator` | `Map.createIterator()` | `(Key, Value)` |
| `SetIterator` | `Set.createIterator()` | the set's element |
| `StringIterator` | `String.createIterator()` | `borrowed String` |
| `RangeIterator` | `Range`/`OpenRange.createIterator()` | `RangeBound` |

Each has `current()` and `advance()`, listed with its collection ([List](#list), [Map](#map), [Set](#set),
[String](#string), [Range](#range)). A program takes one from its collection's `createIterator()`; an iterator
built over a collection's storage is the library's own.

## Interfaces

The protocols the library and the language are built on.

| Interface | Requirement | Used by |
|-----------|-------------|---------|
| `Error` | none | Every throwable type: `enum E implements Error` |
| `Equatable` | `function equals(other Self) returns bool` | `==`, `!=`, `contains` |
| `Comparable` | `function compare(other Self) returns Ordering` | `sort()` |
| `Hashable` | `function hash() returns HashValue` | `Map` keys, `Set` elements |
| `Cloneable` | extends `Copyable`: the built-in `clone()` meets it, and a type that declares its own `clone` is refused (E3006) | a bound that may call `clone()` |
| `Stringable` | `function toString() returns String` | `"{value}"` |
| `FormattedStringable` | `function toString(format String) returns String` | `"{value:format}"` — the text after the colon is passed as `format` |
| `Iterator with Element` | `current() returns borrowed Element`, `advance(mutates self) throws IterationError` | iterators |
| `BidirectionalIterator with Element` | extends `Iterator with Element`; `retreat(mutates self) throws IterationError` | reversible iterators |
| `Iterable with (Element, Iter)` | `createIterator() returns Iter throws IterationError` | `for`-`in` |
| `Parsable` | `static fromString(input String) returns Self throws ParseError` | `int.fromString` and friends |
| `InitableFromArrayLiteral with Element` | `static function init(value Array with Element) returns Self`, which the literal is handed to, its elements moved into the array | `Type from [a, b, c]`: `List`, `Set` |

Each requirement, as the interface declares it:

| Requirement | Returns | Description |
|-------------|---------|-------------|
| `Equatable.equals(other Self)` | `bool` | Whether the two values are equal; `==` and `!=` call it. |
| `Comparable.compare(other Self)` | `Ordering` | Where the value orders against `other`. |
| `Hashable.hash()` | `HashValue` | The value's hash; two equal values hash equal. |
| `Cloneable.clone()` | `Self` | An independent copy. |
| `Stringable.toString()` | `String` | The text `"{value}"` writes. |
| `FormattedStringable.toString(format String)` | `String` | The text `"{value:format}"` writes, `format` being the text after the colon. |
| `Iterator.current()` | `borrowed Element` | The element at the position; it cannot fail, because a live iterator points at a valid element. |
| `Iterator.advance(mutates self)` | — | Moves to the next element; throws `IterationError.exhausted` on the last one and leaves the position unchanged. |
| `BidirectionalIterator.retreat(mutates self)` | — | Moves to the previous element; throws `IterationError.atStart` on the first. |
| `Iterable.createIterator()` | `Iter` | A fresh iterator at the first element, each call independent; throws `IterationError.exhausted` when empty. |
| `Parsable.fromString(input String)` | `Self` | The value the text is; throws `ParseError`. |

The literal-initialization interfaces (`InitableFromStringLiteral`, `InitableFromArrayLiteral`) let a type be written as
`MyType from <literal>`;
see Initializing From Literals in [LANGUAGE_REFERENCE.md](LANGUAGE_REFERENCE.md).

A type declares `toString` once, so it implements `Stringable` or `FormattedStringable`, not both.

### Ordering

```maxon
enum Ordering
	lessThan
	equalTo
	greaterThan
end 'Ordering'
```

### Supporting types

`HashValue` is `int(0 to u32.max)`; `IterStep` is `int(0 to u64.max)`.

| Function | Returns | Description |
|----------|---------|-------------|
| `spreadHash(hash HashValue)` | `HashValue` | Mix a hash's bits (the MurmurHash3 32-bit finalizer), for a table of your own that picks a slot by a hash's low bits. A `hash()` implementation does not need to call it, nor does a key of a `Map` or `Set`. |

### Default methods

| Method | Returns | Description |
|--------|---------|-------------|
| `Iterator.advanceBy(n IterStep)` | — | Call `advance()` `n` times; throws `IterationError` where one of them does. |
| `BidirectionalIterator.retreatBy(n IterStep)` | — | Call `retreat()` `n` times; throws `IterationError` where one of them does. |
| `Iterable.map(transform function(Element) returns Element)` | `Array with Element` | Each element transformed. |
| `Iterable.filter(keep function(Element) returns bool)` | `Array with Element` | The elements `keep` accepts. |
| `Iterable.containsWhere(predicate function(Element) returns bool)` | `bool` | True when any element matches. |
| `Iterable.ElementArray` | alias | `Array with Element`, what `map` and `filter` return. |

`filter` needs `Element` to be `Copyable`, since it keeps a clone of each element. `for (i, x) in xs.enumerated()` is a form of the `for`, not a method: it binds each element's `ElementIndex` to `i`.

```maxon
typealias Cents = int(0 to u32.max)

type Money implements FormattedStringable, Equatable, Comparable, Hashable
	let cents as Cents

	static function create(cents Cents) returns Money
		return Money{cents: cents}
	end 'create'

	function toString(format String) returns String
		return "{format} {cents}"
	end 'toString'

	function equals(other Money) returns bool
		return cents == other.cents
	end 'equals'

	function compare(other Money) returns Ordering
		return cents.compare(other.cents)
	end 'compare'

	function hash() returns HashValue
		return cents.hash()
	end 'hash'
end 'Money'

typealias Prices = Set with Money

function main() returns ExitCode
	let price = Money.create(250)
	var prices = Prices.create()
	prices.insert(price.clone())
	prices.insert(price.clone())
	print("{price:EUR} | {price:USD} | {price == Money.create(250)} {price.compare(Money.create(1))} {prices.count()}\n")
	return 0
end 'main'
```

```stdout
EUR 250 | USD 250 | true greaterThan 1
```

## File

`File` reads, writes, renames, links, deletes and inspects files. Every method is static and takes a
[FilePath](#filepath). On Windows a path of any length works, past the legacy 260-unit limit included, and `CONOUT$`
and `CONIN$` (or `CON`) are the console, written and read as UTF-8 as standard output and standard input are ([Console](#console)).

| Method | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `File.readText(path FilePath)` | `String` | `FileAccessError` | The whole file as text, read to its end — bytes appended while it is read are included. |
| `File.readBinary(path FilePath)` | `ByteArray` | `FileAccessError` | The whole file as bytes, read the same way. |
| `File.readRange(path FilePath, offset Count, length Count)` | `ByteArray` | `FileAccessError` | The `length` bytes of the file from `offset`, or those up to its end where it ends before, read without the bytes before `offset`. |
| `File.openRead(path FilePath)` | `FileStreamReader` | `FileAccessError` | Open the file for reading through a [StreamReader](#stream): lines, exact byte counts and the rest of the file. A read that fails throws `StreamError.failed`. `reader.source.close()` closes the file early. |
| `File.openPlain(path FilePath)` | `FileStreamReader` | `FileAccessError` | `openRead` of a file whose entry says that it is plain (`DirectoryEntry.isPlain`), for a program that opens many: the system is not asked what the file is or how long, and `FileSource.isAtEnd` still tells its end. Of a file that is not plain, one that the system makes up as it is read above all, `isAtEnd` may be true too early, and a read of a FIFO or a socket holds its thread. An entry tells what its directory holds, so that is also so of a file that another is mounted over, or has taken the place of since. |
| `File.writeText(path FilePath, content String, mode FilePermission = .normal)` | — | `FileWriteError` | Create or truncate, then write. A file that is there keeps its attributes, on Windows a hidden or a system file's among them. |
| `File.createText(path FilePath, content String)` | — | `FileWriteError` | Create a file that must not exist yet, then write. An existing file is `alreadyExists` and is left as it was, and so is a symbolic link, whether or not what it names exists. A failed write deletes the new file and throws the write's error; when that delete fails too, it throws `partialFileLeft`. |
| `File.writeBinary(path FilePath, content ArrayView with Byte, mode FilePermission = .normal)` | — | `FileWriteError` | Create or truncate, then write. A `ByteArray` is given as a whole view, and a slice of one writes just that slice. |
| `File.replace(path FilePath, content ArrayView with Byte, guarantee FileGuarantee, sweep BesideSweep)` | — | `FileReplaceError` | Create a missing file or replace an existing file in one rename. Choose [atomic or durable replacement](#fileguarantee), and say [who removes](#besidesweep) the files that ended writers left beside it. |
| `File.exists(path FilePath)` | `bool` | — | True when a file or a directory exists at `path`. A link is followed, as Go's `os.Stat` follows it: one whose target is gone is false, and `File.linkMode` asks about the link itself. |
| `File.delete(path FilePath)` | — | `FileDeleteError` | Remove one name of a file, leaving its other hard links intact. A symbolic link, even a dangling one, or a junction gives `isLink` and stays in place. Use [`Link.delete`](#link) to remove it. A directory is `isDirectory`, and so is, on Windows, a folder that a volume is mounted in, which no delete removes. A path that ends in a separator (`a/`, on Windows also `a\`) names the directory it leads to, never the file or the link before the separator, and nothing is deleted: a directory there, through a link or a junction too, is `isDirectory`; after a file, a link to one or a link whose target is gone nothing is at the path as spelled (`notFound`), so take the separator off to name the entry. Linux and macOS have no call that deletes a file and no link, so there a link that another program puts at `path` as the call looks at it is deleted, and never what it leads to. On Windows an executable that a process runs, or ran a moment ago, is `busy`: Windows releases an ended process's image a moment after the process's end, with no signal of it, so `Directory.removeTree(path, waitForBusy:)` removes one that has just run. |
| `File.rename(from FilePath, to FilePath)` | — | `FileRenameError` | Move a file, replacing any existing destination in one step, so a reader of `to` never sees a partly written file. |
| `File.renameNew(from FilePath, to FilePath)` | — | `FileRenameError` | Move a file to a destination that must not exist. An existing `to` is `alreadyExists` and is left as it was. The check for a taken name is the system's own, so of several processes renaming onto one path exactly one succeeds. Where the file system has no exclusive rename, the move of a file is a link and an unlink, so a file that another program puts at `from` in between is removed; a directory takes no link, so there its move is `failed`, as on Linux and macOS is a move of a directory below itself. |
| `File.createHardLink(path FilePath, existing FilePath)` | — | `FileHardLinkError` | Give the file at `existing` another name at `path` on the same volume. Follows a symbolic link at `existing`. Any entry at `path`, even a dangling link, stays in place and gives `alreadyExists`. |
| `File.isSameFile(first FilePath, second FilePath)` | `bool` | `FileAccessError` | True if both paths lead to the same file or directory. Follows symbolic links and junctions. A missing path or dangling link throws `notFound`, even for two identical paths. |
| `File.info(path FilePath)` | `FileInfo` | `FileAccessError` | Size, timestamps and attributes, from one OS call. |
| `File.mode(path FilePath)` | `FileMode` | `FileAccessError` | The kind (a `FileKind`) and the permission bits (`FilePermissions`) of the file, of what a symbolic link or a junction names, as Go's `os.Stat` reads them. |
| `File.linkMode(path FilePath)` | `FileMode` | `FileAccessError` | The same, of a symbolic link or a junction itself, as Go's `os.Lstat` reads them. |
| `File.device(path FilePath)` | `FileDevice` | `FileAccessError` | The device that holds the file, of what a symbolic link or a junction names: `st_dev` on Linux and macOS, and on Windows the serial number of the volume. Two files with different devices are on different file systems. |
| `File.setTimes(path FilePath, accessedTime: Timestamp, modifiedTime: Timestamp)` | — | `FileAccessError` | Set the times the file was last read and last written, to the file system's resolution, as Go's `os.Chtimes`. |

### Hard links

After `try File.createHardLink(alias, existing: original)`, both names refer to one file.
Writing through either name changes what a reader sees through the other. `File.delete` removes
just the named entry. Replacing one entry with `File.replace` leaves the other naming the original file.

`try File.isSameFile(original, second: alias)` compares the two identities while both entries are open.
Only distinct identities give `false`. If either lookup fails, the call throws, for example
`accessDenied` when the system refuses access. Both operations require a native target.

### Types

| Type | Definition |
|------|------------|
| `FileSize` | `int(0 to u64.max)` — bytes |
| `Timestamp` | a record of `seconds` (`UnixSeconds`, negative before 1970) and `nanos` (`NanosOfSecond`): a moment on the file system's clock |
| `FileCreatedTime` | a union: `time(stamp Timestamp)`, or `notReported` where the system records no birth time |
| `FileStamp` | a union: `absent`, or `present(size FileSize, modifiedTime Timestamp, createdTime FileCreatedTime)`; `FileStamp.of(path)` reads it with `File.info`, a missing file or a directory `absent`, and throws `FileAccessError`; `exists()` is whether it is `present`, `changedSince(read)` whether it differs from an earlier stamp |
| `ByteArray` | `Array with Byte` |

### FileInfo

`FileInfo` has read-only fields and a factory:

| Member | Returns | Description |
|--------|---------|-------------|
| `FileInfo.create(size FileSize, modifiedTime Timestamp, createdTime FileCreatedTime, accessedTime Timestamp, isDirectory bool, isReadOnly bool)` | `FileInfo` | The metadata of a file. |

| Field | Type | Description |
|-------|------|-------------|
| `size` | `FileSize` | Size in bytes |
| `modifiedTime` | `Timestamp` | Last modification |
| `createdTime` | `FileCreatedTime` | Creation, where the system records it |
| `accessedTime` | `Timestamp` | Last access |
| `isDirectory` | `bool` | The path is a directory |
| `isReadOnly` | `bool` | The file is read-only |

`File.info` follows a symbolic link on every host, and on Windows a junction: it describes the file that the link names, and a
dangling link is `notFound`. A Windows reparse point that is no link, such as an app execution alias or a cloud file, is described
as itself. The page file, which Windows keeps from every other program, has the size and times of its directory's record.

A `Timestamp` holds the nanoseconds the file system gives (multiples of 100 ns on Windows). It is `Equatable` and
`Comparable` by its seconds and then its nanoseconds, and interpolates as the lossless decimal `1600000000.000000500`.
`Timestamp.create(seconds, nanos:)`, `Timestamp.fromUnixSeconds(seconds)` and `Timestamp.fromUnixNanos(nanos)` make one;
`unixSeconds()` reads its whole seconds and `unixNanos()` its nanoseconds since 1970, which throws `ArithmeticError` more than
about 292 years from 1970.

`FilePermission` is `normal` (0666) or `executable` (0755 on Unix).

Reading and inspecting a file throw `FileAccessError`; deleting, writing and renaming throw enums of their own. They share these cases:

| `FileAccessError` case | Thrown when |
|------------------------|-------------|
| `notFound` | The file, or a directory on its path, does not exist |
| `accessDenied` | The operating system refuses access to the path |
| `busy` | Another process holds the file open in a way that excludes this operation |
| `failed` | Any other failure |

On every target a path holding a NUL byte is a missing file: each operation on it answers as it does for a
file that is not there, and the file named by the bytes before the NUL is left as it was.

| Error enum | Cases |
|------------|-------|
| `FileAccessError` | `notFound`, `accessDenied`, `busy`, `failed` |
| `FileDeleteError` | `notFound`, `accessDenied`, `busy`, `isLink`, `isDirectory`, `failed` |
| `FileWriteError` | `failed`, `notFound`, `accessDenied`, `alreadyExists`, `busy`, `partialFileLeft` |
| `FileRenameError` | `failed`, `notFound`, `accessDenied`, `busy`, `alreadyExists` |
| `FileHardLinkError` | `notFound`, `accessDenied`, `alreadyExists`, `isDirectory`, `otherVolume`, `unsupported`, `notPermitted`, `failed` |

`alreadyExists` reports a name collision during exclusive creation or rename. `partialFileLeft` reports
that cleanup of a file the operation created failed. `isLink` and `isDirectory` report an entry that is no file,
which `Link.delete` or `Directory.delete` deletes.

For a hard link, `isDirectory` means that `existing` leads to a directory, `otherVolume` that the new name
would be on another volume, and `unsupported` that the file system lacks hard links. A policy or file
attribute that forbids the operation gives `notPermitted`. On Linux a refusal with `EPERM` gives
`notPermitted` unless a check after the refusal finds a directory or a file system known to lack hard links,
such as FAT or exFAT. A concurrent rename can affect what that check finds.

Each enum's `failure()` preserves `notFound`, `accessDenied`, `alreadyExists` and `busy` where present.
Every other case gives `FileFailure.failed`, so one `match` handles the causes of any file operation.

| Member | Returns | Description |
|--------|---------|-------------|
| `FileAccessError.failure()`, `FileDeleteError.failure()`, `FileWriteError.failure()`, `FileRenameError.failure()`, `FileHardLinkError.failure()`, `FileReplaceError.failure()` | `FileFailure` | The cause of the error as a `FileFailure`. |

```maxon
function main() returns ExitCode
	let dir = FilePath from "scratch"
	try Directory.createAll(dir) otherwise panic("cannot make {dir.path}")
	let notes = dir.join("notes.txt")
	try File.writeText(notes, content: "hello") otherwise panic("cannot write {notes.path}")
	let text = try File.readText(notes) otherwise ""
	let info = try File.info(notes) otherwise panic("just written")
	print("{text} {info.size} {info.isDirectory}\n")
	let moved = dir.join("moved.txt")
	try File.rename(notes, to: moved) otherwise panic("rename failed")
	print("{File.exists(notes)} {File.exists(moved)}\n")
	try File.delete(moved) otherwise panic("delete failed")
	let gone = try File.readText(moved) otherwise "no such file"
	print("{gone}\n")
	return 0
end 'main'
```

```stdout
hello 5 false
false true
no such file
```

### FileGuarantee

`File.replace` creates a missing file or replaces an existing one. Pass a byte array or a slice, or use
`text.toByteArray()` for UTF-8 text. The call requires a guarantee and a [`BesideSweep`](#besidesweep), neither
with a default. `File.writeText` and `File.writeBinary` truncate the destination in place and can expose a partial
write.

```maxon
enum FileGuarantee
	atomic
	durable
end 'FileGuarantee'
```

- `FileGuarantee.atomic` writes and closes a temporary file in the target directory, then renames it into place.
  A reader opening an existing path sees the whole old file or the whole new one. An open handle keeps reading
  the old file. A missing path stays absent until the rename succeeds.
- `FileGuarantee.durable` adds the platform's requests to persist the bytes and the directory entry. On Linux
  the order is file `fsync`, close, rename, then parent directory `fsync`. macOS uses `F_FULLFSYNC` for the file,
  falling back to `fsync` only on `ENOTSUP`. Windows uses `FlushFileBuffers`, close, then `MoveFileExW` with
  `MOVEFILE_REPLACE_EXISTING` and `MOVEFILE_WRITE_THROUGH`. A refused sync raises an error. A program can test
  this order but cannot verify survival of a power loss. That depends on the file system and storage device.

Use a stable, trusted parent directory on a local file system that supports atomic rename. Replacement changes
only the final directory entry. A final symbolic link is itself replaced. Its referent stays intact. A directory
cannot be replaced. The old file's extended attributes, access lists and other hard links, which keep the old
content, do not pass to the new file. On Linux and macOS the new file takes the owner and the group of the file it
replaces as far as the system lets the process give them: root gives both, and another user can give a group that it
is a member of. Where either is not given, the new file has what a file that the process creates there has.
On Windows it has its own owner and access control list. Windows uses the directory's inherited permissions and can refuse replacement of a read-only file or
a file held open without delete sharing. On Unix, directory permissions can allow replacement of a read-only file.
The compiler reports `E3104` for `File.replace` on `wasm32-wasi`.

The temporary file is the `written` file beside the target that [`besideOf`](#pid-space) names,
`maxon.tmp-<space>-<pid>-new-<nanoseconds>-<tag>`, which is no longer for a longer target. Creation is exclusive, and a name that is taken is followed by one
of a later reading of the clock, up to 10,000 names. The name must fit the file system's limits. On Unix the
temporary file is private while written (mode 0600 subject to the umask). Before the rename it takes the old
file's owner and group, as above, and then its read, write and execute bits. It never has a set-user-ID, set-group-ID or
sticky bit, also where it has the old file's owner and group. For a missing target
or a symbolic link, an empty, exclusively created sibling, the temporary name with `.mode` appended, supplies the
ordinary creation mode (0666 subject to the umask) and is removed. This leaves the process's umask unchanged.

A writer that is killed or panics inside the call leaves its temporary file, and can leave the `.mode` sibling.
With `BesideSweep.byWriter` a call first lists the target's directory once and removes the files beside `path`
whose process, of this pid space, has ended. With `BesideSweep.byDirectoryOwner` it lists nothing, and the owner
of the directory removes what `endedBesideFiles` returns. Files of a running process, of another pid space or
beside another target stay, and so does an `aside` while no file is at `path` ([`BesideSweep`](#besidesweep)). A directory that cannot be listed, or a file that cannot be removed, does not fail
the call.

### FileReplaceError

| `FileReplaceError` case | State after the call |
|-------------------------|----------------------|
| `unwritten(refusal FileWriteError)` | Creation, writing, setting permissions, syncing the file, closing it or cleanup failed. The old target remains intact or the missing path stays absent. |
| `unrenamed(refusal FileRenameError)` | The rename failed. The old target remains intact or the missing path stays absent. |
| `publishedUnsynced` | The new content is in place and may not survive a loss of power. Opening, syncing or closing the parent directory failed after the rename. |

Match the error before retrying. `failure()` returns the underlying error's cause for the first two cases
and `FileFailure.failed` for `publishedUnsynced`.

The call closes and removes its own temporary files on failure. If removal fails,
`unwritten(FileWriteError.partialFileLeft)` reports the leftover. Cancellation before a green thread starts
prevents the write. A write already underway can finish, including the rename and cleanup. A panic, a crash or a
killed process can leave temporary files beside the target, which the [`sweep`](#besidesweep) of a later call
removes or the directory's owner does.

### FileFailure

```maxon
enum FileFailure
	notFound
	accessDenied
	alreadyExists
	busy
	failed
end 'FileFailure'
```

Why a file operation failed, whichever operation it was: every `File` error answers it through `failure()`.

### FileKind

```maxon
enum FileKind
	regular
	directory
	symbolicLink
	namedPipe
	socket
	device
	characterDevice
	irregular
	junction
end 'FileKind'
```

What kind of file a path names, as `File.mode` and `File.linkMode` read it: a regular file, a directory, a symbolic link (only
`linkMode` sees one, since `mode` follows it), a named pipe, a socket, a block device, a character device, a junction of
Windows (only `linkMode` sees one, as with a symbolic link), or something none of these is: on Windows a volume mounted in a
folder, which only `linkMode` sees too, and a file that is a reparse point of another tag, such as an app execution alias. A
directory of such a tag, as a cloud folder is, is a `directory`. A path that ends in a separator names what the link before it
names, for `linkMode` too.

### FilePermissions

```maxon
union FilePermissions
	bits(value PermissionBits)
	notReported
end 'FilePermissions'
```

A file's permission bits where the system keeps them (Linux, macOS), and `notReported` where it has none (Windows, whose read-only attribute
is `FileInfo.isReadOnly`).

| Type | Definition |
|------|------------|
| `PermissionBits` | `int(0 to 4095)` — the twelve permission bits of a POSIX mode: read, write and execute for the owner, the group and others, with set-user-ID, set-group-ID and sticky above them (`0o7777`) |

### FileMode

The kind and the permissions of a file, as Go's `os.FileMode` holds them.

| Member | Returns | Description |
|--------|---------|-------------|
| `FileMode.make(kind FileKind, consumes permissions FilePermissions)` | `FileMode` | The mode of a kind and permissions. |
| `kind` | `FileKind` | What the path names. |
| `permissions` | `FilePermissions` | Its permission bits, where the system reports them. |
| `isExecutableByOwner()` | `bool` | Whether the owner may execute the file: `false` where the system reports no permission bits. |

### FileStamp

```maxon
union FileStamp
	absent
	present(size FileSize, modifiedTime Timestamp, createdTime FileCreatedTime)
end 'FileStamp'
```

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `FileStamp.of(path FilePath)` | `FileStamp` | `FileAccessError` | Reads the stamp with `File.info`: a missing file or a directory is `absent`. |
| `exists()` | `bool` | — | Whether the stamp is `present`. |
| `changedSince(read FileStamp)` | `bool` | — | Whether the stamp differs from an earlier one: another size, modification time or creation time, or presence. |

### FileWriter

A file open for writing, linear as an open file is: `close()` and the `writeAll` functions consume it.
[`FileSink`](#filesink) makes a `ByteSink` of it.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `FileWriter.open(path FilePath, mode FilePermission = FilePermission.normal)` | `FileWriter` | `FileWriteError` | Create the file or truncate it, and open it for writing. |
| `FileWriter.openNew(path FilePath, mode FilePermission = FilePermission.normal)` | `FileWriter` | `FileWriteError` | Create a file exclusively with the requested mode. An existing file gives `alreadyExists` and stays intact. |
| `FileWriter.openAppend(path FilePath)` | `FileWriter` | `FileWriteError` | Open the file to append, made where it is not there: every write goes at its end, whatever else writes the file, as Go's `os.OpenFile(path, O_WRONLY\|O_CREATE\|O_APPEND, 0666)` opens it. |
| `write(mutates self, content ByteArray)` | — | `FileWriteError` | Write the bytes. |
| `writeAll(destructs self, content ByteArray)` | — | `FileWriteError` | Write the bytes and close the file, which is closed where the write fails too. |
| `writeAllText(destructs self, content String)` | — | `FileWriteError` | Write the text and close the file, as `writeAll` does. |
| `sync(mutates self)` | — | `FileWriteError` | Force the file's data to its device, as Go's `File.Sync` does; throws `failed` where the system refuses or fails it. |
| `close(destructs self)` | — | `FileWriteError` | Close the file. |

### FileSink

The [`ByteSink`](#bytesink) that writes to a [`FileWriter`](#filewriter)'s file, for code that writes to any
sink, such as a [`GzipWriter`](#gzipwriter). It is linear: `finish` or `abandon` ends it.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `FileSink.over(consumes writer FileWriter)` | `FileSink` | — | A sink that writes to the file, after what was written to it before. |
| `writeBytes(mutates self, content ArrayView with Byte)` | — | `StreamError` | Write the bytes, an array or a slice of one; a failure is `StreamError.failed`, its reason naming the cause. |
| `finish(destructs self)` | `FileWriter` | — | End the sink and give its file back, still open: `close` it. |
| `abandon(destructs self)` | — | — | Close the file, ignoring a close that fails. The file stays on the disk with what was written to it, which is part of a file where the writing stopped part way. |

### FileLock

An advisory lock of the whole file at a path, held until `release()` or the end of the process. The file is made where it is not there and
never emptied or deleted. A lock keeps out the locks of other processes and of other `FileLock`s of the same file in this process; a program
that does not lock the file can still read and write it. It is taken as Go's `cmd/go/internal/lockedfile` takes one: `LockFileEx` of every
byte of the file on Windows, and `flock` on Linux and macOS. A lock is a value with one destructor, `release`, so every path that takes one
releases it or moves it on (E3919), and the system gives it up besides when the process ends however it ends.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `FileLock.acquire(path FilePath, kind FileLockKind)` | `FileLock` | `FileWriteError` | Take the lock, waiting while another holds one that keeps it out; the other green threads run meanwhile. |
| `FileLock.tryAcquire(path FilePath, kind FileLockKind)` | `FileLockAttempt` | `FileWriteError` | Take the lock if no other holds one that keeps it out, without waiting. |
| `FileLock.acquireAnnouncing(path FilePath, kind FileLockKind, line String, stream LogStream)` | `FileLock` | `FileWriteError` | Take the lock as `acquire` does; where another holds one, write `line` and a newline once to `stream` before waiting, so a caller that finds the lock free says nothing. |
| `release(destructs self)` | — | `FileWriteError` | Give the lock up and close the file. The lock is given up whether or not this throws. |

Where the program itself holds the lock that keeps `acquire` out, by whichever path or link to the file, the waiting green thread parks
as at an `await`: its coroutines run meanwhile, `Scheduler.quiesce()` does not wait for it, and a program in which nothing can run any
longer ends with exit code 2 and the report of a deadlock, whose line names the file by the path that the waiter wrote
(`main waits for the lock of the file two-locks.lock, which this program holds`). A second `acquire` of a file by the holder of its
exclusive lock, with nothing else to release the first, ends so. A wait for a lock that another process holds lasts until that process releases it or ends, and may be a
call into the system, during which the coroutines of the waiting green thread do not run.

The waits of this program for a lock that it holds are served in the order they came. A release hands the lock to the first, and the shared
waits that are behind a shared one have it with that one. A green thread that waits beside its coroutines, or a coroutine, may be unable to run
when its turn comes, while another of them computes or is in a call into the system: the waits behind it then go on past it, and where the lock
is taken when it can run it waits in its old place again. A wait that is queued does not keep out a lock that the system grants: a shared
`acquire` takes its lock beside another shared one while an exclusive wait is queued.

The runtime knows whose lock keeps a wait out only where the file system gives each file an identity of its own: ext2, ext3, ext4, xfs, btrfs,
tmpfs and f2fs on Linux, a local APFS or HFS+ volume on macOS, and a local NTFS volume on Windows. On any other (overlayfs, on which
the files of most containers lie, a network share, FUSE, 9p, FAT, ReFS) every wait is a call into the system: a deadlock over such a file is not
reported, and the program hangs. Two cloned NTFS volumes that are mounted at once, a driver that calls its file system NTFS while its file
indexes are not unique, and a tmpfs with 32-bit inode numbers once they have wrapped can give two files one identity: while this program
holds the lock of one and another process the lock of the other, a wait for the second counts as one for a lock that this program holds,
and can be reported as a deadlock.

Nor is a deadlock reported in one case on those file systems. A wait that is in the system behind another process's lock stays there when
this program then gets the lock, as a shared `acquire` can beside a waiting exclusive one, a `tryAcquire` can once the other process lets go,
and one of two waits of different kinds does. Where nothing lets the program's own lock go after that, the program hangs.

### FileLockKind

```maxon
enum FileLockKind
	exclusive
	shared
end 'FileLockKind'
```

Whether a lock keeps every other lock of the file out (`exclusive`), or only an exclusive one (`shared`).

### FileLockAttempt

```maxon
union FileLockAttempt
	acquired(lock FileLock)
	heldByAnother
end 'FileLockAttempt'
```

What `FileLock.tryAcquire` found: the lock, or that another holds a lock that keeps it out.

## Link

`Link` makes, reads, finds and deletes links in the file system. Every method is static, takes a [FilePath](#filepath) and is of
the link itself, never of what it leads to; the `File` methods that read and write follow a link, and
`File.linkMode` tells its kind. A link is a symbolic link, and on Windows also a junction and any other entry that stands for
another path, such as one that WSL makes. A [hard link](#hard-links) is another name of a file, made with
`File.createHardLink` and removed with `File.delete`. A volume mount folder, a shortcut (`.lnk`) and a Finder
alias also fall outside `Link`.

| Method | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Link.create(path FilePath, target String, directoryIfMissing bool = false)` | — | `LinkCreateError` | Make a symbolic link at `path` that holds `target` as it is written: a relative target is read from the link's directory, and one that names nothing makes a link all the same. An entry at `path`, a broken link included, is `alreadyExists` and is left as it was. An empty target, or one with a NUL byte, is `invalidTarget`, and a file system that has no symbolic links is `unsupported`. On Windows each `/` of `target` is written `\`, since a link's text with a `/` leads nowhere there, and a link is a directory link or a file link by what the target, taken from the link's own directory, is as the link is made; where nothing is there, or it cannot be looked at, it is a file link, and with `directoryIfMissing` a directory link, which leads into the directory once that is made. Making a link there needs an elevated process or Developer Mode (Settings, System, For developers), and is `notPermitted` without either; on Linux and macOS a link in an immutable directory is `notPermitted`. |
| `Link.createJunction(path FilePath, target FilePath)` | — | `LinkCreateError` | Make a junction at `path` to the directory `target`, on Windows, where it takes no privilege. A junction holds only a full path to a directory on a local drive: a relative path, a path of the network, an entry that is there and is no directory, and the root of a volume by its GUID (`\\?\Volume{…}\`), which would mount the volume, are `invalidTarget`. The directory need not be there, and a `.` or `..` in its path is resolved. An entry at `path` is `alreadyExists`. A volume that has no junctions (FAT32, exFAT) is `unsupported`, as Linux and macOS are. A failure leaves nothing at `path`. |
| `Link.target(path FilePath)` | `String` | `LinkError` | The text that the link at `path` holds, one step of the way, as Go's `os.Readlink` reads it. A relative text is read from the link's own directory; `resolvedPhysically()` of the [path](#filepath) goes the whole way. On Windows an absolute text comes as a path that can be opened, without the `\??\` it is stored after (`C:\…`, `\\server\share\…`), and for a folder of a volume by its GUID `\\?\Volume{…}\…`. A link of Windows that holds no text the system reads, such as one that WSL makes, is `failed`. |
| `Link.exists(path FilePath)` | `bool` | — | Whether `path` itself is a link, one whose target is gone or that leads back to itself among them. It is false where the path may not be looked at. |
| `Link.delete(path FilePath)` | — | `LinkError` | Delete the link at `path`, of any kind; what it leads to stays. Anything else is `notALink` and stays. Linux and macOS have no call that deletes a link alone, so there a file that another program puts at `path` between the look at the entry and the delete is deleted; Windows judges and deletes the entry through one handle. |

A path that ends in a separator names the directory it leads to, never the link before the separator: `Link.exists` of it is
false, and `Link.target` and `Link.delete` are `notALink` where a directory is there, through a link or a junction too, and
`notFound` where anything else or nothing is. Take the separator off to name the link.

On `wasm32-wasi` every call of `Link` is refused with `E3104` ([Target support](#target-support)).

### LinkError

What `Link.target` and `Link.delete` throw.

```maxon
enum LinkError implements Error
	notFound
	accessDenied
	notALink
	busy
	failed
end 'LinkError'
```

| `LinkError` case | Meaning |
|------------------|---------|
| `notFound` | Nothing is at `path`, or a directory on its way is missing or is a file |
| `accessDenied` | The system refuses the process the entry |
| `notALink` | What is at `path` is no link: a file, a directory, or on Windows a folder that a volume is mounted in |
| `busy` | Another process holds the link in a way that excludes this operation |
| `failed` | Any other failure |

| Member | Returns | Description |
|--------|---------|-------------|
| `LinkError.failure()` | `FileFailure` | The cause of the error as a [`FileFailure`](#filefailure): `failed` for `notALink`. |

### LinkCreateError

What `Link.create` and `Link.createJunction` throw.

```maxon
enum LinkCreateError implements Error
	notFound
	accessDenied
	alreadyExists
	unsupported
	notPermitted
	invalidTarget
	failed
end 'LinkCreateError'
```

| `LinkCreateError` case | Why no link was made |
|------------------------|----------------------|
| `notFound` | A directory on the way to `path` is missing, or is a file |
| `accessDenied` | The process may not write in the directory or search the way to it |
| `alreadyExists` | An entry is at `path`, a broken link among them |
| `unsupported` | The file system has no links of the kind, or the system has no junctions |
| `notPermitted` | The system refuses the process the operation |
| `invalidTarget` | No link of the kind holds the target: for a symbolic link an empty text or one with a NUL byte |
| `failed` | Any other refusal |

| Member | Returns | Description |
|--------|---------|-------------|
| `LinkCreateError.failure()` | `FileFailure` | The cause of the error as a [`FileFailure`](#filefailure): `failed` for `unsupported`, `notPermitted` and `invalidTarget`. |

```maxon
function main() returns ExitCode
	let dir = try Directory.createTemporary("links-*") otherwise panic("no temporary directory")
	let notes = dir.join("notes.txt")
	let latest = dir.join("latest")
	try File.writeText(notes, content: "hello") otherwise panic("cannot write {notes.path}")
	try Link.create(latest, target: "notes.txt") otherwise (e) 'refused'
		print("no link: {e.name}\n")
		return 1
	end 'refused'
	let text = try File.readText(latest) otherwise ""
	let target = try Link.target(latest) otherwise panic("just made")
	print("{text} {target} {Link.exists(latest)} {Link.exists(notes)}\n")
	try Link.delete(latest) otherwise panic("the link stays")
	print("{Link.exists(latest)} {File.exists(notes)}\n")
	_ = Directory.removeTree(dir)
	return 0
end 'main'
```

## FilePath

`FilePath` is a filesystem path. On Linux and macOS `/` is the one separator and `\` is a byte of a name, which
construction, every method, `File` and `Directory` keep; on Windows both `\` and `/` separate, and construction writes
each as `\`. Construction accepts `file://` URLs, which are converted to paths with their percent escapes decoded
(`file:///tmp/a%20b` is `/tmp/a b`, and `%5C` is a `\`). It implements `Equatable`, `Hashable`
and `InitableFromStringLiteral`. Its text is the field `path`: it has no `toString` and is not interpolated, so
`"{p.path}"` writes it. Equality and hashing follow the host filesystem:
case-insensitive on Windows, byte-exact elsewhere. A path of any length is a valid `FilePath`, and on
Windows every `File` and `Directory` method takes it, and so does a `Subprocess` start of the program it names: the runtime resolves a relative path, or one of 248
units or more, with the operating system and hands it the extended form (`\\?\`, or `\\?\UNC\` for a
network path), so `.`, `..`, `/` and repeated separators name the same entry at every length. A path
already spelled `\\?\` or `\\.\` is passed as written.

### Construction

| Member | Returns | Description |
|--------|---------|-------------|
| `FilePath from "a/b.txt"` | `FilePath` | From a literal; an invalid path panics. |
| `FilePath.init(value String)` | `FilePath` | The literal initializer that `FilePath from "a/b.txt"` calls: `from`, which panics on a path it would refuse. |
| `FilePath.from(path String)` | `FilePath` | Throws `FilePathError.invalidCharacter` for a NUL on every host, and on Windows for any other control character or one of `< > " \| ? *` (the `?` of a leading `\\?\` is no such character), `notFileURL` for a URL whose scheme is other than `file`, or `malformedURL` for text holding `://` that `URL.parse` refuses. |
| `FilePath.empty()` | `FilePath` | The empty path. |
| `FilePath.separator()` | `String` | The host separator. |
| `FilePath.isSeparator(byte Byte)` | `bool` | Whether `byte` separates a path's names on this host: `/` on Linux and macOS, `\` or `/` on Windows. |
| `FilePath.rootLengthOf(spelling String)` | `BytePos` | How many leading bytes of `spelling` are its root: every leading `/` on Linux and macOS; on Windows `C:\`, a drive-relative `C:`, a UNC `\\server\share\`, a device path's `\\?\C:\`, `\\.\C:\` or `\\?\UNC\server\share\` (`/` for any `\`), or a leading `\`. |
| `FilePath.joinedSpelling(base String, name String)` | `String` | `name` joined onto `base`: an empty `base` gives `name` and `.` gives `./name`; the separators ending `base` after its root are dropped and one is written, and a `base` that is only a root that ends in a separator (or a drive-relative `C:`) is followed directly by `name`. On Windows each `/` of `name` is written as `\`. `name` is not cleaned and no `..` is folded. |
| `FilePath.toSlash(path String)` | `String` | `path` with each host separator written as `/`, as Go's `filepath.ToSlash`. Only the host's separator is replaced: on Linux and macOS the text comes back unchanged, so a `\` in a file name is kept. |
| `FilePath.fromSlash(path String)` | `String` | `path` with each `/` written as the host separator, as Go's `filepath.FromSlash`; unchanged on Linux and macOS. |
| `path` | field, `String` | The text, its separators written as `\` on Windows. |

### Components

| Member | Returns | Description |
|--------|---------|-------------|
| `filename()` | `String` | The last component (the whole path when there is no separator). |
| `fileExtension()` | `String` | The extension with its dot, or `""`. A leading dot is not an extension (`.gitignore` has none). |
| `stem()` | `String` | The filename without its extension. |
| `parent()` | `FilePath` | The containing directory. A path directly under a root gives that root, spelled as one (`/foo` gives `/`, `C:\foo` gives `C:\`), so walking upwards keeps answering absolute paths. Throws `FilePathError.noParent` for a root and for a relative path with no separator. |

### Building paths

| Member | Returns | Description |
|--------|---------|-------------|
| `join(component String)` | `FilePath` | `FilePath.joinedSpelling(path, name: component)` as a path. |
| `joinPath(component FilePath)` | `FilePath` | Append another path. |
| `changeExtension(newExt String)` | `FilePath` | Replace or add an extension; include the dot (`".exe"`). |
| `anchoredAt(base FilePath)` | `FilePath` | A relative path joined onto `base`, or an absolute path kept. Only what cannot change the file named is folded — `.` components, repeated separators and a trailing one — and every `..` is left for the filesystem, so through a symbolic link it names the file the spelling names. On Windows a drive-relative path (`C:foo`) is joined onto a `base` rooted on the same drive; against any other `base` it stays drive-relative, because it names that drive's current directory. |
| `resolve(base FilePath)` | `FilePath` | `anchoredAt(base)`, then folded as `normalize()` folds it — lexically, so a `..` after a symbolic link cancels the link's name. |
| `resolvedPhysically()` | `FilePath` | The path's one physical spelling, which the filesystem answers: every symbolic link along it is followed, every `..` is taken against the directory the walk has reached, and a relative path is taken against the working directory. Two spellings of one file answer the same path, so it is the path to key a cache or a lock by; the lexical `normalize()` gives each spelling a key of its own. The file need not be readable, and a FIFO is named without waiting for its other end. On Windows the `\\?\` prefix is dropped and a network path comes back as `\\server\share\…`; a volume reachable only as `\\?\Volume{…}\` throws `failed`. Throws `PathResolveError.notFound` when the path names nothing, `accessDenied` when the process may not look it up, and `failed` for any other refusal. Refused on `wasm32-wasi` with E3104 ([Target support](#target-support)). |
| `relativeTo(base FilePath)` | `FilePath` | The part after `base`, matched by `comparisonSpelling()`. Throws `FilePathError.noParent` when the path is not inside `base`. |
| `normalize()` | `FilePath` | The path folded lexically, without asking the filesystem: `.` components removed, each `..` cancelling the component before it, repeated separators collapsed and a trailing one dropped. A `..` above an absolute path's root is dropped; a leading one in a relative path is kept. A relative path that folds away entirely is `.`. |

### Queries

| Member | Returns | Description |
|--------|---------|-------------|
| `isEmpty()` | `bool` | The path is `""`. |
| `isAbsolute()` | `bool` | On Windows a drive path (`C:\`), a UNC path (`\\server`) or a rooted path (`\dir`); a leading `/` elsewhere. |
| `isRelative()` | `bool` | Not absolute. |
| `isInside(dir FilePath)` | `bool` | The path equals `dir` or lies beneath it, compared by whole components (`/foo/bar` is not inside `/foo/ba`). |
| `startsWith(prefix FilePath)` | `bool` | Component-wise prefix test of `comparisonSpelling()`. |
| `equals(other FilePath)`, `hash()` | | Host filesystem semantics: they compare `comparisonSpelling()`. |
| `comparisonSpelling()` | `String` | The path as the host compares paths: lower-cased on Windows, as written on macOS and Linux. `equals`, `hash`, `isInside`, `startsWith` and `relativeTo` compare this spelling, so it is the one to key a map or a digest by. |
| `FilePath.canonicalForCompare(s String)` | `String` | Text in the spelling `comparisonSpelling()` gives a path: lower-cased on Windows, as written on macOS and Linux. It is for a path held as a `String` that is not made a `FilePath`. |

```maxon
enum FilePathError implements Error
	invalidCharacter
	notFileURL
	malformedURL
	noParent
end 'FilePathError'
```

### PathResolveError

```maxon
enum PathResolveError implements Error
	notFound
	accessDenied
	failed
end 'PathResolveError'
```

### Example

```maxon
function main() returns ExitCode
	let base = FilePath from "project"
	let source = base.join("src").join("main.maxon")
	let relative = try source.relativeTo(base) otherwise FilePath.empty()
	let parent = try source.parent() otherwise FilePath.empty()
	let web = try FilePath.from("https://example.com/x") otherwise FilePath.empty()
	print("{source.filename()} {source.stem()} {source.fileExtension()} {parent.filename()}\n")
	print("{source.isInside(base)} {source.isRelative()} {relative.join("x").isEmpty()} {web.isEmpty()}\n")
	print("{source.changeExtension(".txt").filename()}\n")
	return 0
end 'main'
```

```stdout
main.maxon main .maxon src
true true false true
main.txt
```

## Directory

Every method takes a [FilePath](#filepath) of any length on Windows, as `File` does.

| Method | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Directory.list(path FilePath, endingIn String = "")` | `FilePathArray` | `DirectoryListError` | The entries of a directory whose names end in `endingIn`, each joined onto `path`; the default lists every entry. The names are compared byte for byte, case included, and an entry left out costs no allocation. Throws `notFound` for a directory that does not exist, `accessDenied` for one the process may not list, and `listFailed` for any other failure. |
| `Directory.entries(path FilePath, tellsPlain bool = false)` | `DirectoryEntryArray` | `DirectoryListError` | Each entry of a directory, `.` and `..` left out: a `DirectoryEntry` with its `name` alone and its `kind`, a `FileKind`, which is the entry's own where it is a link, as `File.linkMode` reads it. The kind comes from the directory itself where the system keeps it there, so a walk of a tree asks nothing of each file. `tellsPlain: true` asks for each entry's `isPlain` too, which costs one more call into the system for the directory: for a program that then reads the files. Where the directory does not keep a kind, the entry is looked at: one gone by then is left out, and one that may not be looked at refuses the whole listing. Throws as `Directory.list` does. |
| `Directory.exists(path FilePath)` | `bool` | — | True when `path` is an existing directory, or a link to one. A link whose target is gone is not one. |
| `Directory.isDirectory(path FilePath)` | `bool` | — | The same as `exists`. |
| `Directory.temporary()` | `FilePath` | `TemporaryDirectoryError` | The directory of temporary files, as Go's `os.TempDir` names it: on Windows what `GetTempPathW` gives, elsewhere `TMPDIR`, or `/tmp` where it is unset or empty. Throws `unnamed` where the system names none. |
| `Directory.createAll(path FilePath)` | — | `DirectoryCreateError` | Create the directory and any missing parents, as Go's `os.MkdirAll` does. A directory that is there already is no error, and neither is one that another creator makes while this call runs. Throws `notADirectory(path)` where an entry that is not a directory is at `path` or at a parent it runs through, and `createFailed(path)` where the system refuses a directory. The root and a relative path of one name have no parent to make. |
| `Directory.createTemporary(pattern String, parent FilePath = FilePath.empty())` | `FilePath` | `TemporaryDirectoryError` | Create a new directory in `parent` and answer its path, as Go's `os.MkdirTemp` does: the name is `pattern` with a part no other directory of `parent` has put at the last `*` of the pattern, or after it where there is none, a part of one width (its process id, clock reading and attempt zero-padded), so every name one pattern makes has one length, and the directory is made by one exclusive call, so two callers never get one. An empty `parent`, the default, is `Directory.temporary()`. Throws `badPattern` for a pattern with a path separator (`/`, and `\` on Windows), and `createFailed` where no directory can be made: a `parent` that is missing or is not a directory, a refusal of the system, or 10000 names all taken. |
| `Directory.delete(path FilePath)` | — | `DirectoryDeleteError` | Remove an empty directory. A directory that still holds an entry throws `notEmpty`. One that another process holds, on Windows as its working directory, throws `busy`. A file at `path` throws `notADirectory`, and a link, a dangling link, a link to a directory and a junction among them, `isLink`: each stays, and `File.delete` and [`Link.delete`](#link) delete them. On Windows a folder that a volume is mounted in throws `deleteFailed`, and no delete removes it. `notFound` means nothing is at `path`. A path that ends in a separator names the directory it leads to: an empty directory is removed, a link or a junction to a directory is `deleteFailed` and stays with its target, and after a file, a link to one or a link whose target is gone nothing is there (`notFound`: take the separator off to reach the entry). |
| `Directory.afterRunWait` | `WaitDeadline` | — | A `public static let`: `WaitDeadline.within(2000)`, the bound for removing what a program has just run or been. `Directory.removeTree(path, waitForBusy: Directory.afterRunWait)` asks an entry refused as `busy` again until it goes or 2 seconds have passed, and any other reason an entry stays ends the wait at once, as `waitForBusy` documents below. On Windows a process's image stays busy to a delete for a moment after the process has ended, with no signal of its release, so removing the executable of a child that has just exited needs it; a POSIX host unlinks a file that is held open, so there it seldom does. |
| `Directory.removeTree(path FilePath, waitForBusy WaitDeadline = WaitDeadline.none)` | `FilePathArray` | — | Remove `path` and everything below it, and answer the entries that could not be removed; an empty answer means nothing is left, and a path that does not exist answers empty. A symbolic link or junction is removed as one entry, and what it points at stays as it was. On every system a volume mounted at `path` or below it stays as it is, its content too, and the directory it is mounted at is answered: `removeContents` of that directory empties it. A path that ends in a separator names the directory it leads to: such a directory is removed, a link or a junction to one is answered and nothing is removed, and after a file, a link to one or a link whose target is gone nothing is at the path, so the answer is empty. On Windows a directory refused as `busy`, another process's working directory, is answered, and the entries under it are removed all the same. With `waitForBusy` `none`, the removal is one pass. With `within(timeoutMs)` (`WaitDeadline`, see [Subprocess](#subprocess)), an entry refused as `busy` — on Windows, a file a process holds open without sharing its deletion, or a directory that is a process's working directory — is asked again, at once and then after pauses that start at 1 ms and double up to 100 ms, and once the busy entries are gone the directories that stayed only for them are removed. Any other reason an entry stays ends the wait at once. The deadline covers the whole call, and the answer is what stays at return. A POSIX host unlinks a file that is held open, so there the wait seldom applies. |
| `Directory.removeContents(path FilePath, waitForBusy WaitDeadline = WaitDeadline.none)` | `FilePathArray` | — | Remove everything inside the directory `path` and keep the directory, answering what could not be removed, the directory of a volume mounted below `path` among it, and waiting for busy entries as `removeTree` does. A volume mounted at `path` itself is emptied. A link or a junction to a directory at `path`, with a separator at its end or without one, has the directory it leads to emptied. |
| `Directory.currentPath()` | `FilePath` | `PathResolveError` | The working directory. `notFound` for one that has been removed, `accessDenied` for one the process may not look up, `failed` for any other refusal. |

```maxon
enum DirectoryListError implements Error
	notFound
	accessDenied
	listFailed
end 'DirectoryListError'
```

```maxon
enum DirectoryDeleteError implements Error
	notFound
	notEmpty
	deleteFailed
	busy
	isLink
	notADirectory
end 'DirectoryDeleteError'
```

| Error enum | Case | Thrown when |
|------------|------|-------------|
| `DirectoryDeleteError` | `notFound` | Nothing exists at `path` |
| `DirectoryDeleteError` | `notEmpty` | The directory still holds an entry |
| `DirectoryDeleteError` | `deleteFailed` | `path` ends in a separator and leads to a directory through a link, or holds, on Windows, a mounted volume, or the removal fails for any other reason |
| `DirectoryDeleteError` | `busy` | Another process holds the directory: on Windows, its working directory or an open handle that does not share deletion; on Linux and macOS, `EBUSY`, as for a mount point |
| `DirectoryDeleteError` | `isLink` | `path` holds a link of any kind, a dangling one included |
| `DirectoryDeleteError` | `notADirectory` | `path` holds a file |
| `DirectoryCreateError` | `notADirectory(path)` | An entry that is not a directory is at `path`, or at a parent that `createAll` had to make through |
| `DirectoryCreateError` | `createFailed(path)` | The system refused to make the directory at `path`, and no other creator made it |
| `TemporaryDirectoryError` | `unnamed` | The system names no directory of temporary files |
| `TemporaryDirectoryError` | `badPattern` | The pattern of `createTemporary` holds a path separator |
| `TemporaryDirectoryError` | `createFailed` | `createTemporary` could not make a directory in `parent` |

### DirectoryEntry

An entry of a directory, as `Directory.entries` gives it.

| Member | Returns | Description |
|--------|---------|-------------|
| `name` | `String` | Its name alone. |
| `kind` | `FileKind` | What kind of file it is itself: a link's where it is one. |
| `isPlain` | `bool` | Whether it is a regular file of a file system on a disk of the machine or in its memory (ext4, XFS, Btrfs, F2FS and tmpfs on Linux, APFS and HFS+ on macOS), which `File.openPlain` opens with fewer calls into the system than `File.openRead`. False where `Directory.entries` was not asked, and always on Windows, where the two cost the same. |

### OpenDirectory

A directory held open, for a program that opens many of its files: the system follows the path of the directory once, and each file is
opened by its name alone. What later takes the directory's place at its path changes nothing. A program that opens one ends it with
`close` on every path. `wasm32-wasi` has no such directory.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `OpenDirectory.open(path FilePath)` | `OpenDirectory` | `FileAccessError` | Hold the directory at `path`, following the links in it. A path that names no directory is `failed`. |
| `openPlain(name String)` | `FileStreamReader` | `FileAccessError` | `File.openPlain` of the file of this name, one entry of the directory, which a listing of it said is plain (`DirectoryEntry.isPlain`). A link there is not followed: it is `failed`, as is a name that holds a path separator. |
| `close()` | - | - | Close the directory. The files opened in it stay open. |

### DirectoryCreateError

```maxon
union DirectoryCreateError implements Error
	notADirectory(path FilePath)
	createFailed(path FilePath)
end 'DirectoryCreateError'
```

### TemporaryDirectoryError

```maxon
enum TemporaryDirectoryError implements Error
	unnamed
	badPattern
	createFailed
end 'TemporaryDirectoryError'
```

### DoublingPause

A pause that doubles at each take up to a longest one, the schedule of a wait that asks again: `Directory.removeTree` asks a busy entry
again after pauses that start at 1 ms and double up to 100 ms.

| Member | Returns | Description |
|--------|---------|-------------|
| `DoublingPause.from(firstMs DurationMs, longestMs DurationMs)` | `DoublingPause` | A pause whose first take is `firstMs`, or `longestMs` where that is shorter. |
| `take(mutates self)` | `DurationMs` | The pause to make now, and doubles the next one, capped at `longestMs`. |

### BusyWait

A bounded wait for a file that another program holds for a moment, as a virus scanner or an indexer holds a file just written
on Windows: the system refuses it as `busy`, and the same call a moment later is not. A caller asks again while `paused` says
there was time for a pause and gives up when it says there was not. The pauses are those of a `DoublingPause`, 1 ms doubling
to 100 ms, and the wait ends once it has lasted its bound, counted as the longer of the time that has passed and the pauses
taken, so that a wait whose pauser does not sleep ends as one that does. `Directory.removeTree(waitForBusy:)`, the build
cache's reads and the placing of a build's output wait this way.

| Member | Returns | Description |
|--------|---------|-------------|
| `BusyWait.within(boundMs DurationMs)` | `BusyWait` | A wait of at most `boundMs`, begun now. |
| `BusyWait.momentary()` | `BusyWait` | A wait of 2 seconds, the bound every caller takes for a file that is busy for a moment. |
| `paused(mutates self, pausing BusyPauser = sleepsFor)` | `bool` | Whether the wait had time for another pause; `pausing` has been called with it then, and the pause is cut to what is left of the bound. |
| `renameWhileBusy(from FilePath, to FilePath, pausing BusyPauser = sleepsFor)` | — | `File.rename`, asked again while it is refused as `busy` for as long as a `BusyWait.momentary()` has time. Throws the `FileRenameError` of any other refusal at once, and that of a refusal still `busy` once the wait is over. |
| `renameNewWhileBusy(from FilePath, to FilePath, pausing BusyPauser = sleepsFor)` | — | `File.renameNew`, asked again as `renameWhileBusy` asks. |
| `deleteWhileBusy(path FilePath, pausing BusyPauser = sleepsFor)` | — | `File.delete`, asked again as `renameWhileBusy` asks, which throws `FileDeleteError`: a link (`isLink`) or a directory (`isDirectory`) is refused at once. A file that a running program has mapped as its image is `busy` for as long as the program runs, so a caller whose file may be one asks once. |
| `sleepsFor(pauseMs DurationMs)` | — | Sleeps for `pauseMs`, the default `BusyPauser` of every wait. |

| Type | Definition |
|------|------------|
| `BusyPauser` | `function(DurationMs)` — how a wait passes a pause: `sleepsFor`, or a test's own, which sees each pause and may act at it |

### Paths with a NUL byte

On every target a path holding a NUL byte is a missing directory: `Directory.createAll` throws `createFailed`, and the
other methods answer as they do for a directory that is not there.

### Example

```maxon
function main() returns ExitCode
	let dir = FilePath from "listing-demo"
	try Directory.createAll(dir.join("nested")) otherwise panic("cannot make the directory")
	print("{Directory.exists(dir)}\n")
	try File.writeText(dir.join("a.txt"), content: "a") otherwise panic("write")
	for entry in try Directory.list(dir) otherwise panic("list") 'each'
		print("{entry.filename()} {Directory.isDirectory(entry)}\n")
	end 'each'
	let here = try Directory.currentPath() otherwise panic("no working directory")
	print("{here.isAbsolute()}\n")
	return 0
end 'main'
```

It prints `true`, then `a.txt false` and `nested true` in the order the OS lists them, then `true`.
`Directory.list` does not report `.` or `..`.

## Console

`Console.stdin()` returns a [StreamReader](#stream) over standard input, a `StdinReader`. Keep one reader for
the life of the program so that each read can use the bytes already buffered. On Windows a console's input
is read as UTF-8 whatever its code page. Ctrl-Z at the start of a line ends input. Within a line it is data,
even when it is the first character of a read.

On Linux and macOS a program can inherit a nonblocking standard stream. A read waits for data or the end
of input. A write to standard output or error waits for room and continues with the remaining bytes after
a partial write. The stream keeps its inherited flags.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Console.stdin()` | `StdinReader` | — | A reader over standard input with nothing buffered. Its source is a `StdinSource`, whose `readSome(most ReadCapacity)` reads up to `most` bytes of standard input, an empty array at its end. |
| `Console.kind(stream StandardStream)` | `StreamKind` | — | What `StandardStream.input`, `output` or `error` is open on: `terminal`, `file`, `pipe`, `socket`, `other` (a device that is no terminal, such as the null device, or a directory), `closed`, or `notReported`, which is the answer for every stream on `wasm32-wasi`. Windows gives `pipe` for a socket. |
| `Console.write(bytes ByteArray)` | — | — | Writes the bytes to standard output as they are, UTF-8 or not, whole and at once as `print` writes a String. A failure is dropped, as `print`'s is |
| `Console.stdoutWantsColor()` | `bool` | — | True for a character device when `NO_COLOR` is unset and `TERM` differs from `dumb` (compared case-insensitively). On a Windows console the call also enables processed output and virtual terminal processing, returning `false` if that fails. Always `false` on `wasm32-wasi`. |

An ordinary file or pipe gives `false`. The Windows `NUL` device and Unix `/dev/null` count as character devices.
Setting `NO_COLOR` to any value, including an empty string, turns automatic colour off. A program that writes
an escape character directly to a Windows console also asks the console to process ANSI escapes.

`readLine()` answers `LineOrEnd.line(text)` without the `\n` or a `\r` before it, a last line with no
terminator included, and `ended` once input has ended; `readBytes(n)` answers up to `n` bytes, unchanged, from
the same buffer.

```maxon
function echoLine(mutates stdin StdinReader) returns bool
	let read = try stdin.readLine() otherwise return false
	match read 'read'
		line(text) then print("[{text}]\n")
		ended then return false
	end 'read'
	return true
end 'echoLine'

function main() returns ExitCode
	var stdin = Console.stdin()
	var lines = 0 as Count
	while echoLine(stdin) 'read'
		lines = try lines + 1 otherwise 0
	end 'read'
	print("{lines} lines\n")
	return 0
end 'main'
```

Given `one\r\ntwo\nthree` on stdin, it prints `[one]`, `[two]`, `[three]`, `3 lines`.

### StandardStream

```maxon
enum StandardStream
	input
	output
	error
end 'StandardStream'
```

### StreamKind

```maxon
enum StreamKind
	terminal
	file
	pipe
	socket
	other
	closed
	notReported
end 'StreamKind'
```

## Stream

`StreamReader` is one buffered reader over any byte source: a child process's output stream, a file, a
`TcpClient`, a `TlsStream` or standard input. It holds its source in the public field `source`, for the
source's own operations (`send` on a `TcpClient`, `close()` on a `FileSource`), and the bytes read from it but
not yet handed out.

Three interfaces say how bytes move: [`ByteSource`](#bytesource) reads them in order, [`ByteSink`](#bytesink)
writes them in order, and [`ByteStore`](#bytestore) reads them at any offset. [`BytesSource`](#bytessource) and
[`BytesSink`](#bytessink) are those of bytes held in memory.

### ByteSource

```maxon
interface ByteSource
	function readSome(mutates self, most ReadCapacity) returns ByteArray throws StreamError
end 'ByteSource'

type StreamReader uses Source where Source implements ByteSource
	public var source as Source
end 'StreamReader'
```

A source's `readSome` answers between one and `most` bytes, parking the calling green thread until one
arrives, and an empty array only at the end of the stream. A `StreamReader` is itself a `ByteSource`, so a
reader reads from another reader and code bound to `ByteSource` takes one.

| Requirement | Returns | Throws | Description |
|-------------|---------|--------|-------------|
| `readSome(mutates self, most ReadCapacity)` | `ByteArray` | `StreamError` | Up to `most` bytes, parking until one arrives; empty only at the end of the stream. |

### ByteSink

```maxon
interface ByteSink
	function writeBytes(mutates self, content ArrayView with Byte) throws StreamError
	function abandon(destructs self)
end 'ByteSink'
```

A sink takes bytes in order. `abandon` is a destructor, so a sink is linear: whoever holds one ends it, by
`abandon` or by a destructor of its own type that completes it, and code bound to `ByteSink` that leaves one
unended is `E3919`. [`FileSink`](#filesink) and [`BytesSink`](#bytessink) are sinks.

| Requirement | Returns | Throws | Description |
|-------------|---------|--------|-------------|
| `writeBytes(mutates self, content ArrayView with Byte)` | — | `StreamError` | Write the whole of `content` after what was written before, parking until the sink has taken it. An array is given as a whole view, and a slice writes just that slice. |
| `abandon(destructs self)` | — | — | End the sink without completing it. |

### ByteStore

```maxon
interface ByteStore
	function size() returns FileSize throws StreamError
	function readAt(mutates self, offset Count, most ReadCapacity) returns ByteArray throws StreamError
end 'ByteStore'
```

A store is read at any offset. [`FileSource`](#filesource) and [`BytesSource`](#bytessource) are stores.

| Requirement | Returns | Throws | Description |
|-------------|---------|--------|-------------|
| `size()` | `FileSize` | `StreamError` | How many bytes the store holds. |
| `readAt(mutates self, offset Count, most ReadCapacity)` | `ByteArray` | `StreamError` | Up to `most` bytes from `offset`, which may be fewer than the store holds there; empty only where `offset` is at or past the end. |

### BytesSource

Bytes held in memory, as a `ByteSource` and a `ByteStore`. No read of them fails; `readSome`, `size` and
`readAt` are declared `throws StreamError` as the interfaces are, so a call is written with `try`.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `BytesSource.over(content ByteArray)` | `BytesSource` | — | A source and store of `content`, which `readSome` reads from its first byte. |
| `readSome(mutates self, most ReadCapacity)` | `ByteArray` | `StreamError` | The next `most` bytes, fewer only where the content ends; empty once every byte is read. |
| `size()` | `FileSize` | `StreamError` | How many bytes the content has, those read included. |
| `readAt(mutates self, offset Count, most ReadCapacity)` | `ByteArray` | `StreamError` | The `most` bytes from `offset`, fewer only where the content ends. What `readSome` gives next is unchanged. |

### BytesSink

A `ByteSink` that keeps what is written to it in memory. No write of it fails; `writeBytes` is declared
`throws StreamError` as the interface's is. It is linear: `finish` or `abandon` ends it.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `BytesSink.create()` | `BytesSink` | — | An empty sink. |
| `writeBytes(mutates self, content ArrayView with Byte)` | — | `StreamError` | Append `content` to what the sink holds. |
| `finish(destructs self)` | `ByteArray` | — | End the sink and give every byte written to it, in the order of the writes. |
| `abandon(destructs self)` | — | — | End the sink and drop what was written to it. |

```maxon
function main() returns ExitCode
	var sink = BytesSink.create()
	try sink.writeBytes("one two".toByteArray()) otherwise panic("a BytesSink takes every write")
	var source = BytesSource.over(sink.finish())
	let tail = try source.readAt(4, most: 10) otherwise panic("a BytesSource is read")
	let head = try source.readSome(3) otherwise panic("a BytesSource is read")
	print("{String.from(head)} {String.from(tail)}\n")
	return 0
end 'main'
```

```stdout
one two
```

### StreamReader

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `source` | `Source` | — | The public field that holds the source, for its own operations. |
| `StreamReader.over(source Source)` | `StreamReader` | — | A reader over `source` with nothing buffered. |
| `readSome(mutates self, most ReadCapacity)` | `ByteArray` | `StreamError` | A reader is a `ByteSource`: up to `most` of the bytes read from the source and not yet handed out, and where there are none, what the source gives; empty only at the end of the stream. |
| `readLine()` | `LineOrEnd` | `StreamError` | `line(text)` without its LF or a CR before it, however long, a last line with no LF included; `ended` at the end of the stream. |
| `readLineWithin(cap LineCap)` | `LineRead` | `StreamError` | `line(text)` and `ended` as `readLine`; `pastTheCap` when no LF arrives within `cap` bytes. |
| `readUntil(delimiter String, cap LineCap)` | `LineRead` | `StreamError` | The text up to `delimiter`, nothing stripped; the delimiter is consumed. `ended` when the stream ends before a delimiter, and `pastTheCap` as `readLineWithin`. |
| `readBytes(count BytePos)` | `ByteArray` | `StreamError` | Exactly `count` bytes, fewer only at the end of the stream. |
| `readToEnd()` | `ByteArray` | `StreamError` | Every byte left. |
| `unreadBytes()` | `BytePos` | — | The bytes read from the source and not yet handed out. |
| `readContentLengthFrame()` | `String` | `FrameError` | One message framed by `Content-Length` headers, as the Language Server Protocol and the Debug Adapter Protocol frame theirs: its header block (field lines up to an empty line), then exactly as many bytes of body as the header announces, which the call returns as text. See below. |

`pastTheCap` consumes nothing: the bytes stay buffered and the next read sees them.

| Constant | Type | Description |
|----------|------|-------------|
| `StreamMessageCap` | `LineCap` | 64 MiB, the cap for a line that carries a whole protocol message. |

### LineOrEnd

```maxon
union LineOrEnd
	line(text String)
	ended
end 'LineOrEnd'
```

### LineRead

```maxon
union LineRead
	line(text String)
	ended
	pastTheCap
end 'LineRead'
```

### StreamError

```maxon
union StreamError implements Error
	timedOut
	closed
	failed(reason String)
	secure(error TlsError)
	outputHeld(reason String)
	compressed(error CompressionError)
end 'StreamError'
```

| `StreamError` case | Meaning |
|--------------------|---------|
| `timedOut` | A deadline set on the stream passed |
| `closed` | The source was closed: a `TlsStream` after `close()`, or a child released while its reader was out |
| `failed(reason)` | A read or a write failed, for `reason` |
| `secure(error)` | The TLS session failed, its handshake included, with its `TlsError`: `truncated` for a connection that ended without a close_notify |
| `outputHeld(reason)` | A streaming child's output pipe: the run's deadline came after the child had exited, while a process other than it still held the pipe's write end (`StreamingSubprocess.endAtDeadline`). The read gave every byte the pipe held first. `reason` is `HeldStreams.heldReason()`'s wording for the stream |
| `compressed(error)` | The data of a compressed stream could not be decompressed, for its [`CompressionError`](#compressionerror) |

| Member | Returns | Description |
|--------|---------|-------------|
| `displayReason()` | `String` | Renders any case as one line. |

### Content-Length framing

`readContentLengthFrame()` reads header lines, each of at most 8192 bytes and the block of at most
64 KiB, until the empty line. A header name is read without regard to case; the `Content-Length` field's value is a run of decimal
digits between any spaces and tabs, no larger than `StreamMessageCap`, and a message that repeats the field is well formed only
if every copy gives the same count. Any other header is ignored. The body is the next `Content-Length` bytes. The functions
below write the same framing.

| Function | Returns | Description |
|----------|---------|-------------|
| `contentLengthFrame(body String)` | `String` | `Content-Length: <the byte length of body>`, a CR LF, an empty line, and `body`. |
| `writeContentLengthFrame(body String)` | — | Writes `contentLengthFrame(body)` to standard output. |
| `writeLineFrame(body String)` | — | Writes `body` and a line feed to standard output in one write: the framing of a protocol that sends one message per line, as the Model Context Protocol does on standard input and output. Panics when `body` holds a line feed. |

### FrameError

`readContentLengthFrame()` throws a `FrameError`:

```maxon
union FrameError implements Error
	ended
	malformed(detail String)
end 'FrameError'
```

| `FrameError` case | Meaning |
|-------------------|---------|
| `ended` | The stream ended before the message's headers did |
| `malformed(detail)` | The header block ran past its limits, a field line is not `name: value` or is folded, there is no `Content-Length`, its value is not a byte count or is past `StreamMessageCap`, two copies of it differ, a read failed, or the stream ended before the body did; `detail` says which |

| Member | Returns | Description |
|--------|---------|-------------|
| `displayReason()` | `String` | Renders either case as one line. |

### Sources and their readers

| Source | Reader | From |
|--------|--------|------|
| `ChildOutput` | `ChildOutputReader` | `StreamingSubprocess.takeStdout()`, `takeStderr()` ([StreamingSubprocess](#streamingsubprocess)) |
| `FileSource` | `FileStreamReader` | `File.openRead(path)` ([File](#file)) |
| `TcpClient` | `StreamReader with TcpClient` | `StreamReader.over(client)` ([TcpClient](#tcpclient)) |
| `TlsStream` | `StreamReader with TlsStream` | `StreamReader.over(stream)` ([TlsStream](#tlsstream)) |
| `StdinSource` | `StdinReader` | `Console.stdin()` ([Console](#console)) |
| `BytesSource` | `StreamReader with BytesSource` | `StreamReader.over(source)` ([BytesSource](#bytessource)) |

Each source's `readSome(most ReadCapacity)` is public. A `TcpClient` and
a `TlsStream` are noncopyable, so `StreamReader.over` moves one into the reader, and the program sends through
`reader.source`.

| Type | Definition |
|------|------------|
| `FileStreamReader` | `StreamReader with FileSource` — what `File.openRead` gives |
| `StdinReader` | `StreamReader with StdinSource` — what `Console.stdin()` gives |

### FileSource

The `ByteSource` and the `ByteStore` of an open file. One read gives at most 16 MiB, whatever it is asked for.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `readSome(mutates self, most ReadCapacity)` | `ByteArray` | `StreamError` | Up to `most` bytes of the file, an empty array at its end; a read that fails throws `StreamError.failed`. |
| `size()` | `FileSize` | `StreamError` | The size the system gives for the file, which is 0 for one that it makes up as it is read (Linux's `/proc`). |
| `openedSize()` | `FileSize` | `FileSizeError` | The size of a regular file at open time, without a system call. Throws `notStated` for other files and whenever the system reported 0. |
| `isAtEnd()` | `bool` | — | Whether `readSome` and `readInto` are known to have come to the end of the file, without a call into the system: a reader that asks needs no last read that gives 0. False where only such a read can tell. |
| `readAt(mutates self, offset Count, most ReadCapacity)` | `ByteArray` | `StreamError` | Up to `most` bytes from `offset`, empty at or past the end, leaving what `readSome` gives next as it was. A file that has no offsets, a pipe or a socket, throws `StreamError.failed`. |
| `readInto(mutates self, mutates buffer ByteArray, most Count = 16777216)` | `FileSize` | `StreamError` | Appends what comes next in the file to `buffer`, up to `most` bytes and no more than the room it has left (`capacity()` less `count()`), and gives how many: 0 at the end of the file, or where the buffer has no room. The buffer never grows, so one that is cleared and read into again costs no allocation. |
| `readIntoAt(mutates self, offset Count, mutates buffer ByteArray, most Count = 16777216)` | `FileSize` | `StreamError` | Appends to `buffer` as `readInto` does, from `offset`, leaving what `readSome` and `readInto` give next as it was. A file that has no offsets throws `StreamError.failed`. |
| `close(destructs self)` | — | `FileAccessError` | Closes the file. |

### FileSizeError

| `FileSizeError` case | Meaning |
|---|---|
| `notStated` | The file has no known positive size at open time. Read until `readSome` gives an empty array. |

### StdinSource

Standard input as a `ByteSource`; `Console.stdin()` reads it through a `StreamReader`.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `readSome(mutates self, most ReadCapacity)` | `ByteArray` | `StreamError` | Up to `most` bytes of standard input, an empty array at its end. |

### Example

```maxon
function main() returns ExitCode
	let path = FilePath from "notes.txt"
	try File.writeText(path, content: "one\r\ntwo\n") otherwise return 1
	var reader = try File.openRead(path) otherwise return 2
	let first = try reader.readLine() otherwise panic("read failed")
	let rest = try reader.readToEnd() otherwise panic("read failed")
	try reader.source.close() otherwise return 3
	let line = match first 'first'
		line(text) gives text.clone()
		ended gives ""
	end 'first'
	print("{line} {String.from(rest)}")
	try File.delete(path) otherwise return 4
	return 0
end 'main'
```

```stdout
one two
```

## CommandLine

For the full argument list, see [`CommandLine.args()`](BUILTINS_gen.md#commandline). A Windows process that was started with
an empty command line, which only the system's native calls can do, has one argument, the program's path.

| Method | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `CommandLine.optionValue(arg String)` | `String` | `StringError.notFound` | Everything after the first `=` of `--key=value`, later `=` included. |
| `CommandLine.getOptionValue(name String)` | `String` | `StringError.notFound` | The value of the first `--name=value` argument. |
| `CommandLine.readOptionalIntArgument(position Count, otherwise Count)` | `Count` | `ParseError.invalidFormat` | The non-negative integer in the argument at `position` (0 is the program path, 1 the first argument after it), or `otherwise` when there is no argument at `position`. An argument present but not a non-negative integer, or beyond `i64.max`, throws. |

```maxon
function main() returns ExitCode
	let args = CommandLine.args()
	let mode = try CommandLine.getOptionValue("mode") otherwise "default"
	let note = try CommandLine.optionValue("--note=a=b") otherwise ""
	print("{args.count()} {mode} {note}\n")
	return 0
end 'main'
```

Run as `program --mode=fast`, it prints `2 fast a=b`.

```maxon
function main() returns ExitCode
	let rounds = try CommandLine.readOptionalIntArgument(1, otherwise: 1000) otherwise return 2
	print("{rounds} rounds\n")
	return 0
end 'main'
```

```stdout
1000 rounds
```

That is the run with no argument. Run as `program 50` it prints `50 rounds`, and run as `program -3` or `program many` it returns 2.

## Log

The log library makes no program-wide default: a program makes a `Logger` (or a `LogRoot` that makes them) and passes it to
the functions that log. A record is a level, a message and typed attributes, and it is written, whole, before the call
returns. The arguments of a call are lazy (see [Lazy Parameters](LANGUAGE_REFERENCE.md#lazy-parameters)), so a call
the logger refuses is one compare and a branch, and evaluates neither the message nor the attributes.

On `wasm32-wasi` the console sinks and a program's own writers work as elsewhere. `Logger.file` and `LogRoot.addFile`, which
open files, and a root's level changes (`setLevel`, `setGroupLevel`, `clearGroupLevel`), which are sent to services, are
refused at compile time with `E3104`.

```maxon
function load(log Logger, rows Count)
	log.debug("parsed {rows} rows")
	log.info("loaded", attrs: [LogAttr.count("rows", value: rows)])
end 'load'

function main() returns ExitCode
	let log = Logger.console(level: LogLevel.info, format: LogLineFormat.json, options: LogOptions.create(addTime: false))
	log.info("started", attrs: [LogAttr.string("mode", value: "fast"), LogAttr.count("workers", value: 4)])
	load(log, rows: 12)
	let requests = log.withAttrs([LogAttr.string("service", value: "api")]).withGroup("req")
	requests.error("failed", attrs: [LogAttr.bool("retry", value: false)])
	return 0
end 'main'
```

Output:

```stdout
{"level":"INFO","msg":"started","mode":"fast","workers":4}
{"level":"INFO","msg":"loaded","rows":12}
{"level":"ERROR","msg":"failed","service":"api","req":{"retry":false}}
```

The text format writes `time=… level=… source=file:line msg=…` and then ` key=value` for each attribute; a value that is
empty or holds a space, a control byte, a quote, `=` or the delete byte is quoted with `Json.quote`'s escapes. The JSON format
writes one object per line, and a float that JSON cannot hold as a string. In a quoted text and in the JSON format, each byte
that is not UTF-8 is written as U+FFFD.

### Writing records

Each writer takes `lazy message String`, then `lazy attrs LogAttrs` (default empty), then `file String` and
`line SourceLineNumber`, which default to the caller's location and feed the `source` output.

#### Logger

| `Logger` member | Returns | Description |
|-----------------|---------|-------------|
| `Logger.console(level LogLevel, stream LogStream, format LogLineFormat, options LogOptions)` | `Logger` | A logger that writes to a standard stream. The defaults are `LogLevel.info`, `LogStream.standardOutput`, `LogLineFormat.text` and `LogOptions.standard()`. |
| `Logger.file(path FilePath, level LogLevel, format LogLineFormat, options LogOptions)` | `Logger` | A logger that appends to a file, made where it is not there. Throws `FileWriteError` where the open fails. The file stays open for the life of the process, one descriptor and one lock for every logger of it. |
| `trace(lazy message String, lazy attrs LogAttrs, file String, line SourceLineNumber)`, `debug`, `info`, `warn`, `error` | — | Log `message` at that level. |
| `log(level LogLevel, lazy message String, lazy attrs LogAttrs, file String, line SourceLineNumber)` | — | Log at any level, a custom one included. |
| `enabled(level LogLevel)` | `bool` | True when this logger writes `level`: a guard for work that only a record needs. |
| `droppedRecords()` | `Count` | How many records the sinks of this logger dropped, by any logger: a failed write, or one after the root's end. |

A lazy argument holds no `try`, `await` or closure (E3984) and moves nothing of the caller's (E3983), so a `String` put in an
attribute is copied: `LogAttr.string("path", value: path.clone())`. Bind a value that needs a `try` before the call, or
guard the work with `if log.enabled(LogLevel.debug)`. A function with a lazy parameter meets no requirement (E3988), so a
program passes the `Logger` itself and does not put it behind an interface of its own.

### Levels

A `LogLevel` is a rank; a record is written when its rank is at or above the logger's floor.

#### LogLevel

| `LogLevel` member | Returns | Description |
|-------------------|---------|-------------|
| `LogLevel.trace`, `LogLevel.debug`, `LogLevel.info`, `LogLevel.warn`, `LogLevel.error` | `LogLevel` | Ranks -8, -4, 0, 4 and 8. |
| `LogLevel.create(rank LogRank)` | `LogLevel` | A custom level, named relative to a standard level near it: rank 2 prints `INFO+2`, rank -6 `DEBUG-2`, rank 12 `ERROR+4`. |
| `LogLevel.named(name String, rank LogRank)` | `LogLevel` | A custom level that prints `name`. |
| `rank` | `LogRank` | The rank. |
| `name()` | `String` | The printed name. |

#### LogLevels

`LogLevels` is the immutable value of a sink's floor with its overrides by level group. The most specific group wins: an override for
`db.pool`, else `db`, else the minimum.

| `LogLevels` member | Returns | Description |
|--------------------|---------|-------------|
| `LogLevels.minimum(level LogLevel)` | `LogLevels` | Levels with the floor `level` and no override. |
| `level()` | `LogLevel` | The floor. |
| `groupLevel(group String)` | `LogLevel` | The floor of the group: its override where it has one, else the floor. |
| `enables(level LogLevel)` | `bool` | True when `level` is at or above the floor. |
| `withLevel(level LogLevel)` | `LogLevels` | A copy with another floor. |
| `withGroupLevel(group String, level LogLevel)` | `LogLevels` | A copy with an override for the group. |
| `withoutGroupLevel(group String)` | `LogLevels` | A copy without the group's override. |

### Attributes

#### LogAttr

| Member | Returns | Description |
|--------|---------|-------------|
| `LogAttr.string(key String, value String)` | `LogAttr` | A text attribute. |
| `LogAttr.count(key String, value Count)` | `LogAttr` | A count attribute. |
| `LogAttr.int(key String, value LogInteger)` | `LogAttr` | An integer attribute. |
| `LogAttr.float(key String, value LogReal)` | `LogAttr` | A float attribute, printed in its shortest round-trip form. |
| `LogAttr.bool(key String, value bool)` | `LogAttr` | A boolean attribute. |
| `LogAttr.group(name String, attrs LogAttrs)` | `LogAttr` | `attrs` nested under `name`: `req.method` in text, `"req":{"method":…}` in JSON. |

| Type | Definition |
|------|------------|
| `LogAttrs` | `Array with LogAttr`, written as an array literal at the call |

There is no `LogField`, `LogValue` or frozen record.

### Loggers

A `Logger` carries its own copy of its floor, and attributes and a group to every record it writes.

| `Logger` member | Returns | Description |
|-----------------|---------|-------------|
| `withAttrs(attrs LogAttrs)` | `Logger` | A logger that adds `attrs` before each record's own, under the logger's current group. |
| `withGroup(name String)` | `Logger` | A logger whose later attributes are nested under `name`. It nests attributes only; level groups are the root's. |
| `level()` | `LogLevel` | The floor. |
| `setLevel(level LogLevel)` | — | Change this logger's floor, never below its group's least, so an admitted call always has a sink. |
| `withLevel(level LogLevel)` | `Logger` | A copy of this logger with another floor. |
| `applyLevels(table frozen with LogLevelTable)` | — | Take a level table that the logger's root sent, copying its group's least floor as the logger's own; a table of another root is ignored. |

### A root and its sinks

A `LogRoot` is a linear owner of named sinks, each with its own levels. It makes the loggers, changes the levels, and its `end`
closes the files it opened and gives each custom writer back to its `finish`.

```maxon
function main() returns ExitCode
	var root = LogRoot.create()
	try root.addConsole("out", level: LogLevel.debug, format: LogFormat.text(LogOptions.create(addTime: false))) otherwise panic("sink")
	try root.setGroupLevel("out", group: "db", level: LogLevel.warn) otherwise panic("sink")
	let app = root.logger()
	let db = root.logger(group: "db")
	app.debug("started")
	db.info("filtered")
	db.warn("slow", attrs: [LogAttr.float("seconds", value: 1.5)])
	let ended = try root.end() otherwise 0
	print("{ended}\n")
	return 0
end 'main'
```

Output:

```stdout
level=DEBUG msg=started
level=WARN msg=slow seconds=1.5
0
```

#### LogRoot

| `LogRoot` member | Returns | Throws | Description |
|------------------|---------|--------|-------------|
| `LogRoot.create()` | `LogRoot` | — | A root with no sink. |
| `addConsole(name String, stream LogStream, level LogLevel, format LogFormat)` | — | `LogError` | A sink that writes to a standard stream. |
| `addFile(name String, path FilePath, level LogLevel, format LogFormat)` | — | `LogError` | A sink that appends to a file; `openFailed` when it cannot open. |
| `addWriter(name String, consumes writer LogWriter, level LogLevel, format LogFormat)` | — | `LogError` | A sink over a writer of the program's own. |
| `logger(group String = "")` | `Logger` | — | A logger of a level group, whose floor is the least of its sinks' floors for the group. |
| `setLevel(sink String, level LogLevel)` | — | `LogError` | Change a sink's floor. |
| `setGroupLevel(sink String, group String, level LogLevel)` | — | `LogError` | Give a level group its own floor on a sink. |
| `clearGroupLevel(sink String, group String)` | — | `LogError` | Return a group to the sink's floor. |
| `subscribe(listener LogLevelListener.handle)` | — | — | Send each later level change to a service. |
| `dropped(sink String)` | `Count` | `LogError` | What a sink dropped: a failed write, or a write after `end`. |
| `end(destructs self)` | `Count` | `LogEndError` | Ends the root and gives how many sinks it ended. The console sinks are not ended, since the streams are the process's. Every sink is ended even where one fails, and the first failure is `closeFailed(sink)`. |

`Logger.console` writes to standard output by default.

### Log errors

#### LogError

```maxon
union LogError implements Error
	noSuchSink(name String)
	duplicateSink(name String)
	openFailed(name String, cause FileWriteError)
end 'LogError'
```

A root refuses a call with a sink name it does not have, one it already has, or a file it could not open.

#### LogEndError

```maxon
union LogEndError implements Error
	closeFailed(sink String)
end 'LogEndError'
```

`closeFailed` names the first sink whose close the system reported an error for; every sink is closed all the same.

### Formats and options

#### LogStream

```maxon
enum LogStream
	standardOutput
	standardError
end 'LogStream'
```

The standard stream a console sink writes to.

#### LogLineFormat

```maxon
enum LogLineFormat
	text
	json
end 'LogLineFormat'
```

The line format of `Logger.console` and `Logger.file`.

#### LogFormat

```maxon
union LogFormat
	text(options LogOptions)
	json(options LogOptions)
	custom(formatter LogFormatter)
end 'LogFormat'
```

A sink writes a record as a line of `key=value` pairs, as a JSON object per line, or as a program's own formatter writes it.

#### LogOptions

| `LogOptions` member | Returns | Description |
|---------------------|---------|-------------|
| `LogOptions.create(addTime bool = true, addSource bool = false)` | `LogOptions` | Options that say whether a line carries its time (RFC 3339, UTC, to the millisecond in text and the nanosecond in JSON) and its `file:line`. |
| `LogOptions.standard()` | `LogOptions` | The time on and the source off. |
| `addTime`, `addSource` | `bool` | Whether a line carries its time, and whether it carries the `file:line` that logged it. |

### Changing levels at run time

No word is shared between threads: each logger carries its own copy of its floor, and a change reaches it by a new logger or
by a message. A root's change makes a new frozen `LogLevelTable` and sends it to each service that subscribed. A service
implements `LogLevelListener`, which hands the table to its
logger's `applyLevels`; declare that message `has backlogPolicy Latest`, so only the newest table is handled. A service that has stopped
is dropped at the first send it fails. A service that did not subscribe, or code that holds a logger and is given no new one,
keeps the floor it had.

#### LogLevelTable

| Type | Definition |
|------|------------|
| `LogLevelTable` | The levels of one root's sinks at one change, frozen and shared by every logger made from it then; it has no members of its own that a program calls |

#### LogLevelListener

```maxon
interface LogLevelListener
	function setLogLevels(mutates self, levels frozen with LogLevelTable)
end 'LogLevelListener'
```

| Requirement | Description |
|-------------|-------------|
| `setLogLevels(mutates self, levels frozen with LogLevelTable)` | Receives the root's new table, which the service hands to its logger's `applyLevels`. |

### Formats and writers of your own

`LogFormatter` and `LogWriter` require `service`. A formatter runs on whatever thread logs. A writer is moved into its
sink and called under the sink's lock, one record whole at a time, so it keeps its state with no lock of its own. It must be
droppable to be an interface value, so an open file is no writer: `addFile` is the file sink.

A writer's `write` runs in a service's code: in the service that logs, or, for a record that a task logs (`main`, a test,
their coroutines and loop parts), in a service of the library's for the sink while the task waits. So a send in it does not
wait, and it may send to a service that logs through the same root. A task waits for its record whether it is cancelled or
not: a cancel ends no wait of a log call, and no send in `write` is refused for it. On `wasm32-wasi` `write` runs where the
record is logged.

#### LogFormatter

```maxon
interface LogFormatter extends Copyable requires service
	function format(record LogRecord, mutates into ByteArray)
	function formatBound(attrs LogAttrs, group String, mutates into ByteArray)
end 'LogFormatter'
```

| Requirement | Description |
|-------------|-------------|
| `format(record LogRecord, mutates into ByteArray)` | Writes a whole record, which holds the bytes of `formatBound` as `bound`. |
| `formatBound(attrs LogAttrs, group String, mutates into ByteArray)` | Writes the attributes that `Logger.withAttrs` binds, once, at that call, under the dotted group path that `withGroup` has named so far. |

#### LogWriter

```maxon
interface LogWriter requires service
	function write(mutates self, bytes ByteArray)
	function finish(consumes self)
end 'LogWriter'
```

| Requirement | Description |
|-------------|-------------|
| `write(mutates self, bytes ByteArray)` | Takes one record whole, called under the sink's lock. |
| `finish(consumes self)` | Takes the writer back when `LogRoot.end` ends its sink. |

#### LogRecord

A custom formatter is lent a `LogRecord`: a record as the logger made it.

| `LogRecord` member | Type | Description |
|--------------------|------|-------------|
| `time` | `UnixNanos` | When the record was made. |
| `level` | `LogLevel` | Its level. |
| `message` | `String` | Its message. |
| `attrs` | `LogAttrs` | Its own attributes. |
| `bound` | `ByteArray` | The bytes of the logger's bound attributes as the formatter wrote them. |
| `group` | `String` | The group path that the bound and the record's attributes sit under. |
| `file` | `String` | The file that logged it. |
| `line` | `SourceLineNumber` | The line that logged it. |

## Process

`Process` describes the running program. To start other programs see [Subprocess](#subprocess).

### ExitCode

`ExitCode` is the return type of `main`: `int(0 to u32.max)` on Windows and `int(0 to 255)` on Linux, macOS
and WASI, matching what each platform can report. Each target checks a value going into `ExitCode` against its
own range, and a computed value not proven inside it is converted with `try code as ExitCode otherwise …`,
which builds on every target; a value of `ExitCode` is taken to lie anywhere in `0` to `u32.max`.

### Members

See [`Process.id()` and `Process.environmentVariable(name)`](BUILTINS_gen.md#process). Windows matches
environment names without regard to case (`Path` matches `PATH`). Other systems match them exactly.
An empty name and a name containing a NUL raise `ProcessIntrospectionError.variableUnset`, as does a
name containing `=` on Linux, macOS and WASI. A process there can be started with a name more than once:
the first entry of the name is the variable, and no read, list of the entries or child of the process
meets a later one.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Process.executablePath()` | `FilePath` | `ProcessIntrospectionError.pathUnavailable` | The absolute path that the running executable's file has now: it follows a rename of the file or, on Linux and macOS, of a directory above it, and a link the program was started through that is turned to another file does not change it. Throws where the file has no path left, having been deleted or replaced by another under its name. |
| `Process.namespace()` | `String` | — | The pid space this process belongs to: on Linux the machine's identity (`/etc/machine-id`, else `/var/lib/dbus/machine-id`, else the kernel's boot id, the one part a reboot changes), `/` and the `/proc/self/ns/pid` link target; the platform UUID (`gethostuuid`) on macOS, in upper case, such as `C5F6D0B2-6A3E-4F0C-9D1B-2E7A8B4C1D3F`; the machine's `MachineGuid` on Windows. Two processes may probe each other's ids when their namespaces are equal: both draw ids from one space on one machine, and on Linux, macOS and Windows, where a reboot keeps the name, an id may name a later process that reused it, after a reboot as within one boot. `""` when the host withholds it: the process may then judge no id it read from elsewhere. |
| `Process.idForName(pid Pid)` | `String` | — | The text of a process id as a name carries it: ten decimal digits, zero-filled, so that a name has one length whatever the id. It takes the id of any process, this one's, a child's or an ended one's. Served on every target, WASI included. |
| `Process.idFromName(field String)` | `Pid` | `ParseError.invalidFormat`, `.outOfRange` | The process id that `field` holds as `idForName` writes it; the caller cuts the field from the name. `invalidFormat` for anything but ten ASCII digits, `outOfRange` for ten digits that are no id (0, or past 4294967295). Served on every target, WASI included. |
| `Process.hostname()` | `String` | `HostnameError.unavailable` | The name of the machine, in UTF-8, as Go's `os.Hostname` gives it: `uname`'s nodename on Linux, or the first read of `/proc/sys/kernel/hostname` where that is empty or 64 bytes or more, `kern.hostname` on macOS, and the physical DNS host name on Windows. Throws `unavailable` where the host gives none. |
| `Process.endDescendants()` | `DescendantProcessArray` | `DescendantsEndError.unlisted`, `.unfinished`, `.survived(pid)` | End every process descended from this one that is still running, detached ones included, wait until each has ended, and answer them; a descendant that has already ended is left out, and so is a Linux run's reaper: that of a run of this program is left, and any other is ended with the rest. The worker of a [foreign library](LANGUAGE_REFERENCE.md#foreign-libraries) that this program has open is left too and not answered, so the library goes on serving calls, while what C started in it is ended and answered, but for a library that the program opens while the end runs, of which the end may leave that too; the worker of another program's library is ended as any descendant is. On Windows the system's console host (`conhost.exe`) of a descendant's console is ended with it and not answered: no process started it. On macOS, which keeps no record of a process's descendants past its parent's end, a descendant is a live member of a process group this process holds (a group that a child it started leads, held while the child is unreaped, a zombie too, as a run's anchor is, [MxSubprocessError](#mxsubprocesserror)), so a member of a run whose anchor another process ended is still found, so a process this one started is found, and so is what a child starts in its group whatever became of its parent; a process that leaves its group (a detach) is found while this process is its parent, and not once its parent has ended; the child of another Maxon program's run is in the group of that run's anchor, which this process does not hold, so it is never answered, and the anchor ends it when that program ends, which an end that kills the program waits for. Throws `unlisted` when the host cannot list every descendant, `unfinished` when its bound passes before it is done with none it found still running (a start of this process still on its way, or the tree still changing), and `survived` with the id of the first that has not ended five seconds after its kill; the bound is five seconds to the first kill and five more from it, which no later kill extends; each way it has ended every other descendant it found, so a foreign library whose worker is slow to start keeps the end from no other process. Panics when the answer needs more than 64 KiB, which it reports after ending them all. An end takes its last look only when no start of this process is on its way, so the child of a start that has begun is ended too. `maxon test` and `spec-test` call it at the end of each test and case (see [Processes a test leaves](CLI_REFERENCE.md#commands)). A program that calls it tracks its descendants from startup, so the first call also finds the processes started before it. |
| `Process.endDescendantsForExit()` | `DescendantProcessArray` | `DescendantsEndError.unlisted`, `.unfinished`, `.survived(pid)` | The end of the descendants that a process makes as it is about to exit, which answers and throws as `Process.endDescendants()` does: it first closes the process to new starts, so that every start after it waits until the process exits and never begins, then waits until no start is on its way, so that every child already started is found, and ends them all within the bound of `Process.endDescendants()`. It does not answer what it ends in the trees of this program's own attached runs, or of what C started in the worker of a foreign library: those end with the program, and so does the worker. A foreign library may still be opened after it, since its worker leaves nothing behind. On Linux a program that this process traces is gone too when the end answers, whatever the thread that traces it does meanwhile: each thread that stands at its stop on the way out is let go, and the trace reports its end and not that stop. On Windows so is a program that this process started as its debuggee (`Debuggee.launch`, or a `traced` start) and has not detached: the end takes it off its debugger, and it has the exit code 1 of every other process that the end kills. A `maxon` command given `--exit-on-stdin-eof` makes it when its standard input ends (see [CLI_REFERENCE](CLI_REFERENCE.md#commands)). |
| `Process.setPriority(level ProcessPriority)` | — | `ProcessPriorityError.notPermitted`, `.refused`, `.unsettled`, `.unexplained` | Set this process's scheduling priority, for every thread it has and the threads and processes it starts afterwards, to `idle`, `background`, `normal` or `high`: on Windows the priority classes IDLE, BELOW_NORMAL, NORMAL and ABOVE_NORMAL, on Linux and macOS the nice values 19, 10, 0 and -10. A level above the process's own needs privilege on Linux and macOS (`notPermitted`), `refused` is any other refusal, and `unsettled` is Linux's where threads kept starting while each was set, and `unexplained` an answer of the runtime that is none of these; nothing is substituted for a refused level. Not run by the interpreter. |
| `Process.priority()` | `PriorityReading` | — | This process's scheduling priority: `level(priority)` where the host's value is one of the levels, or `other(raw)` with the host's raw value (a priority class, or a nice value). Not run by the interpreter. |
| `Process.setEnvironmentVariable(name String, value String)` | — | `ProcessEnvironmentError.invalidName`, `.invalidValue`, `.changeFailed` | Set a variable of this process's own environment, as Go's `os.Setenv` does: every later `environmentVariable` and `currentEnvironmentEntries` gives the value, and so does every child started with `Environment.inherit` or `inheritUpdating`. A variable set before is replaced in place, a new one is added last. A name that is empty or holds `=` or a NUL is `invalidName`, a value with a NUL `invalidValue`; `changeFailed` is the host's refusal (Windows, for a value past 32,767 characters). Safe beside readers on other threads. The interpreter changes the run's own table of variables, never its process's. |
| `Process.removeEnvironmentVariable(name String)` | — | `ProcessEnvironmentError.invalidName`, `.changeFailed` | Remove a variable from this process's own environment, as Go's `os.Unsetenv` does; every later read, and every child that inherits the environment, finds it unset. Removing a variable that is not set changes nothing and does not throw. The interpreter changes the run's own table of variables, never its process's. |
| `Process.currentEnvironmentEntries()` | `StringArray` | `ProcessIntrospectionError.environmentUnreadable` | Every `NAME=VALUE` entry of the environment as it is at one moment, in the order the OS reports them: a change that another thread makes meanwhile is in the answer whole or not at all. On Linux, macOS and WASI, of the entries the process started with that have one name only the first is listed, and an empty entry is not. Throws when the OS fails to hand the environment over. |
| `Process.envEntryName(entry String)` | `String` | — | The text before the first `=` (searching from the second byte, so Windows' `=C:=C:\dir` entries keep their name). |
| `Process.envEntryValue(entry String)` | `String` | — | The text after that `=`, or `""`. |
| `Process.envNameKey(name String)` | `String` | — | The key a variable name is compared by: lower-cased on Windows, `name` as given elsewhere. Two names with equal keys are one variable. |
| `EnvNameValueSeparator` | `Byte` | — | The separator byte, `=` (61). |

### ProcessIntrospectionError

```maxon
enum ProcessIntrospectionError implements Error
	pathUnavailable
	variableUnset
	environmentUnreadable
end 'ProcessIntrospectionError'
```

### ProcessEnvironmentError

```maxon
enum ProcessEnvironmentError implements Error
	invalidName
	invalidValue
	changeFailed
end 'ProcessEnvironmentError'
```

### ProcessPriority

```maxon
enum ProcessPriority
	idle
	background
	normal
	high
end 'ProcessPriority'
```

`idle` is below everything else, `background` below the programs a user runs, `normal` theirs, and `high` above them.

### ProcessPriorityError

```maxon
enum ProcessPriorityError implements Error
	notPermitted
	refused
	unsettled
	unexplained
end 'ProcessPriorityError'
```

### PriorityReading

```maxon
union PriorityReading
	level(priority ProcessPriority)
	other(raw FullRangeInt)
end 'PriorityReading'
```

`level` is the host's value where it is one of the levels of `ProcessPriority`; `other` carries the host's raw value (a Windows priority class,
or a nice value on Linux and macOS) that no level is.

### HostnameError

```maxon
enum HostnameError implements Error
	unavailable
end 'HostnameError'
```

### Example

```maxon
function main() returns ExitCode
	let exe = try Process.executablePath() otherwise FilePath.empty()
	let unset = try Process.environmentVariable("SURELY_NOT_SET_ANYWHERE") otherwise "unset"
	print("{exe.isAbsolute()} {unset}\n")
	print("{Process.envEntryName("A=b=c")} {Process.envEntryValue("A=b=c")}\n")
	return 0
end 'main'
```

```stdout
true unset
A b=c
```

### DescendantProcess

`DescendantProcess` is one process `Process.endDescendants()` ended.

| Member | Returns | Description |
|--------|---------|-------------|
| `DescendantProcess.create(pid Pid, name String)` | `DescendantProcess` | A description of an ended process. |
| `pid` | `Pid` | The process's id. |
| `name` | `String` | The name the host gives its executable, with every byte outside printable ASCII shown as `?`. |

| Type | Definition |
|------|------------|
| `DescendantProcessArray` | `Array with DescendantProcess` — what `Process.endDescendants()` answers |

### DescendantsEndError

```maxon
union DescendantsEndError implements Error
	unlisted
	unfinished
	survived(pid Pid)
end 'DescendantsEndError'
```

| Method | Returns | Description |
|--------|---------|-------------|
| `text()` | `String` | What the failure says, for a message: its case, and for `survived` the id of the process that ran on with the name the host lists it by at the moment of the call (the id alone where the host lists no such process). An interpolation of the error writes the case alone, since it writes a union itself. |

## Process Management

`Process.list()` lists the processes of the host, and `Process.open(pid)` opens one as a `ProcessHandle`, which reads it, waits for its end,
signals it and ends it, whoever started it. All of this is an addition beyond maxon, which cannot see a process that is not its own child.
The interpreter runs the process's own handle and the signals the program sends itself, and its machine holds no other process: a program that lists the host's processes, opens another process, reads its details, waits for it, arms a watch on it or ends the tree of another process is `// native-only: hostProcesses`.

### Listing

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Process.list()` | `ProcessEntryArray` | `ProcessError.failed` | Every process the host lists under a process id, as it was at the moment of the call. An entry whose id is no `Pid` is left out, as the one the host lists for the system itself under id 0 is: the kernel's on macOS, the System Idle Process on Windows. One buffer holds the whole listing and every entry reads its figures from it, so a listing of hundreds of processes copies no name. A listing that the host does not let the program read whole is `failed` and never a shorter one: on Linux, where each process is a file to open, a program at its limit of open files meets that. |
| `Process.entry(pid)` | `ProcessEntry` | `ProcessError.notFound`, `.failed` | The process of a listing taken now that has the id `pid`. |

`ProcessEntryArray` is `Array with ProcessEntry`:

| Type | Definition |
|------|------------|
| `ProcessEntryArray` | `Array with ProcessEntry` — what `Process.list()` gives |

### ProcessEntry

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `pid` | `Pid` | — | The process's id. |
| `parent` | `ProcessParent` | — | The parent recorded in the process listing. |
| `name()` | `borrowed String` | — | The name the host gives the executable. It views the listing's buffer and is valid while the entry lives; `.clone()` keeps it longer. |
| `startTime()` | `Reading with Timestamp` | — | When the process started, in UTC. |
| `cpu()` | `Reading with CpuTime` | — | The processor time the process has used. |
| `resident()` | `Reading with ByteCount` | — | The memory the process holds resident, in bytes. |
| `open()` | `ProcessHandle` | `ProcessError` | Opens the process of the entry, held to the start the listing gave: an id that another process has taken since is `notFound`. An entry whose host gave no start is opened by its id alone. |
| `identity()` | `Reading with ProcessIdentity` | — | The process's id with the start the listing gave, as a `ProcessIdentity`; `unsupported` where the host gave no start. |

An entry is a value that is never refreshed and stays good after the call that gave it. The identity of a process is its id with its start
time, since an id is used again once its process has ended.

### ProcessParent

| `ProcessParent` case | Meaning |
|---|---|
| `child(of Pid)` | The host gave the parent's id. |
| `parentless` | The host gave no parent. |

| Method | Returns | Description |
|---|---|---|
| `isChildOf(pid Pid)` | `bool` | `entry.parent.isChildOf(pid)` is true only for `child(pid)`. |

### ProcessError

```maxon
enum ProcessError implements Error
	notFound
	notPermitted
	unsupported
	failed
end 'ProcessError'
```

`unsupported` is a wait or a watch of a process that still runs on a
host that has no way to be told of its end (a Linux whose kernel has no `pidfd_open`, a Windows whose system has no wait completion packets),
or the signal a host has no number for.

### Reading with T

A `Reading with T` tells why a host could not give a figure, so a reading of 0 is unambiguous.

| `Reading` case | Meaning |
|----------------|---------|
| `value(figure)` | The host gave the figure. |
| `unsupported` | The host has no such figure, or this kind of process gives none. |
| `denied` | The host has it and keeps it from this user. |
| `ended` | It had one while the process ran and has none now. |

```maxon
function show(entry ProcessEntry)
	let name = entry.name()
	let resident = match entry.resident() 'resident'
		value(bytes) gives "{bytes}"
		unsupported gives "unsupported"
		denied gives "denied"
		ended gives "ended"
	end 'resident'
	print("{entry.pid} {name} {resident}\n")
end 'show'

function main() returns ExitCode
	let processes = try Process.list() otherwise return 1
	for entry in processes 'each'
		show(entry)
	end 'each'
	return 0
end 'main'
```

### CpuTime

| Member | Returns | Description |
|--------|---------|-------------|
| `CpuTime.create(user DurationNanos, system DurationNanos)` | `CpuTime` | The processor time of a process in two parts. |
| `user`, `system` | `DurationNanos` | The time in the process's own code, and the time in the system on its behalf. |
| `total()` | `DurationNanos` | The two parts added, saturating at the largest duration. |

### ProcessUse

`ProcessUse` is what `MxCollectedOutput.usage` and `StreamingSubprocess.usage()` give for a child: each figure is a `Reading`, absent
rather than 0 where the host does not give it.

| Member | Returns | Description |
|--------|---------|-------------|
| `ProcessUse.create(consumes cpu Reading with CpuTime, consumes peakResident Reading with ByteCount, consumes peakCommit Reading with ByteCount)` | `ProcessUse` | A use of the three figures. |
| `cpu` | `Reading with CpuTime` | The processor time the process used. |
| `peakResident`, `peakCommit` | `Reading with ByteCount` | The most memory the process held resident at once, and the most it had committed at once. |

On Linux and macOS a child's `peakResident` is the largest of its own and of each process it waited for. A program that is to
know what it held itself asks `details()` of its own [ProcessHandle](#processhandle). On Windows each peak includes the current
size in the same reading of the child's memory counters.

| Type | Definition |
|------|------------|
| `ByteCount` | `int(0 to u64.max)` — a count of bytes of memory |

### The machine's processor time

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Process.machineCpu()` | `Reading with MachineCpu` | — | The processor time of the whole machine since it started, summed over all its processors: on Windows from `GetSystemTimes` (busy is the kernel's and the user's time without the idle time), on Linux from the first line of `/proc/stat` in its clock ticks (idle is idle and iowait, busy the rest of user, nice, system, irq, softirq and steal), on macOS from each processor's ticks of `host_processor_info`, summed. `unsupported` where the host does not say. Both figures only grow, so the machine's use between two readings is the difference of their `busy`. The interpreter models it on the clock that `Clock.nowNanos` reads: one processor, idle while the clock skips to a timer because no thread can run and busy for the rest of the clock. |

The reading's type is described under [MachineCpu](#machinecpu).

### ProcessHandle

`ProcessHandle` is linear, as an open file is: it has no copy and no drop, and `close()` ends it and consumes it. A handle read after its close is
`E3102`, and one left open is `E3919`. A function that reads a handle takes it as a borrowed parameter and leaves the closing to the function that
opened it, since a `try` that leaves the scope while the handle is live is itself `E3919`. A coroutine opens the process again on a handle of its own.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Process.open(pid)` | `ProcessHandle` | `ProcessError.notFound`, `.notPermitted`, `.failed` | Opens the process that has the id now. An id names a process only while the program knows it is that process's own: its own id, a child it holds (`runDetached()` and `StreamingSubprocess.openProcess()` give the child's handle), a process blocked on something the program holds. A process known only as an id in text is opened by its `ProcessIdentity`; this open's `notFound` never means that a process has ended, since the id may have passed to another. |
| `identity()` | `ProcessIdentity` | — | The process's id and the start that the open kept, never read again, so it names this process whatever has become of its id. Its text is what a program prints for another to open the process by. |
| `details()` | `ProcessDetails` | `ProcessError` | A fresh read each call, never refreshed afterwards: `startTime`, `cpu`, `resident`, `peakResident`, `virtualSize`, `peakCommit`, `owner` (`uid(id)` on Linux and macOS, `sid(text)` on Windows) and `path`, each a `Reading`. |
| `hasEnded()` | `bool` | `ProcessError` | True once the process has ended, whether or not its parent has waited for it, and for an id that another process has taken since the open. Once ended, the process has let go of every handle, file descriptor and lock it held and of its working directory, but those another process shares; its executable file may still be held (on Windows by its image section, or by an antivirus scan). On Linux a process that a tracer holds (a debuggee) has ended once every thread of it is a zombie, before the tracer has collected them. |
| `waitExit(deadline)` | `ProcessWait` | `ProcessError` | Parks the calling green thread until the process has ended (`ended(status)`) or the deadline has passed (`stillRunning`). The deadline is a `WaitDeadline` (`none` or `within(ms)`) and ends nothing. |
| `notifyExit(message)` | `ExitWatch` | `ProcessError` | Arms a `services.PostedMessage` that the runtime posts to its service once, when the process has ended (at once where it had). |
| `kill()` | — | `ProcessError` | `signal(Signal.kill)`: `TerminateProcess` with the exit code 1 on Windows, SIGKILL on Linux and macOS. |
| `signal(signal)` | — | `ProcessError` | Sends the signal to that process alone, never to another that took its id. A request: the process may handle or ignore it, and `waitExit` confirms an end. |
| `killTree()` | `TreeEnd` | `ProcessError` | Ends the process and the tree below it: `ended`, or `left` with what is left of it ([TreeLeft](#treeleft)): `survived` where a process of it was seen to run on five seconds after, `refused(osError)` where part of it runs because the system refused to signal it, and `unconfirmed(reason)` where none was seen to run and nothing can say that the tree has ended: its bound passed before the end was done, its processes could not all be listed, or, on Linux, a process of it never showed its stop, which may have started one that its kill then sent out of the tree. |
| `close()` | — | — | Lets go of the host's hold on the process. The process itself is untouched. |

`details()` says `ended` for a figure of a process that has ended, `denied` for one the host keeps from this user, and `unsupported` for one the
host never gives; it never says 0. `signal` and `kill` throw `notFound` for a process that has ended (whether or not it has been waited for), and on Windows for one whose
exit is under way (Linux and macOS take the signal, which changes nothing), and `notPermitted` for a process of another user or a protected
one. On macOS `details()` says `ended` for the figures of a process whose exit is under way too, though `hasEnded` is false until the exit
is done.

`waitExit` blocks no thread, so a program that waits only for a process meets no deadlock. A process whose exit is stuck, as on macOS one
whose terminal holds output that nothing reads, has not ended, and the wait goes on; on macOS a wait looks at a process whose exit has
begun again after pauses of at most 100 ms. On Linux and macOS the wait for a process that a tracer
holds looks at it again after pauses of at most 100 ms, since the system tells of no end before the tracer has collected it. On macOS a tracer
that attaches after the wait has begun is seen within 10 seconds. On Linux such a tracer, or one outside this process's pid namespace, is not
seen, and the wait answers at its deadline, or with none when the tracer collects the process. Any number of green threads may wait for one process,
and each wait holds one entry of the host's event queue while it waits. A process that has ended answers `ended` at once, on a handle opened
after its end too, while nothing has reaped it (on Linux and macOS while its parent has not waited for it, on Windows while a process
still holds a handle of it): a reaped process is `notFound` at the open. The wait that takes the status of a child of this program
lets go of it on every host: on Linux and macOS it reaps it, and on Windows it closes every handle of it that the run held, so the child
opens only while another process still holds one, as the ended child and never another process. `within(0)` waits 1 ms.

```maxon
function waitFor(handle ProcessHandle) returns ExitCode
	let found = try handle.waitExit(WaitDeadline.within(5000)) otherwise return 2
	return match found 'found'
		ended(status) gives 0
		stillRunning gives 3
	end 'found'
end 'waitFor'

function main() returns ExitCode
	let handle = try Process.open(Process.id()) otherwise return 1
	let code = waitFor(handle)
	handle.close()
	return code
end 'main'
```

`notifyExit` is the form for a service, which has no coroutine to wait with. The `ExitWatch` it gives is linear: `cancel()` ends it and answers
`true` where the message was dropped (the process had ended or not) and `false` where the message had started. A service's state that holds one
implements `Ends` and its `finish` cancels it. Closing the handle drops the watches armed on it, and the process runs on. A watch costs one
parked green thread of the runtime for as long as the process runs. As with a `Timer`, an armed watch does not keep the program alive once `main`
returns.

```maxon
service ExitReporter has stopPolicy Drain
	var reports as Count

	static function create() returns Self
		return Self{reports: 0}
	end 'create'

	export function ended(mutates self)
		print("the process has ended\n")
		self.handle.requestStop()
	end 'ended'
end 'ExitReporter'

function arm(handle ProcessHandle, reporter ExitReporter.handle) returns ExitCode
	let watch = try handle.notifyExit(reporter.post(ExitReporter.Message.ended)) otherwise return 2
	_ = watch.cancel()
	return 0
end 'arm'

function main() returns ExitCode
	let handle = try Process.open(Process.id()) otherwise return 1
	let reporter = spawn ExitReporter.create()
	let code = arm(handle, reporter: reporter.handle)
	reporter.stop()
	handle.close()
	return code
end 'main'
```

```maxon
function endTree(handle ProcessHandle) returns bool
	let result = try handle.killTree() otherwise return false
	return match result 'result'
		ended gives true
		left gives false
	end 'result'
end 'endTree'

function interrupt(handle ProcessHandle) returns bool
	try handle.signal(Signal.interrupt) otherwise return false
	return true
end 'interrupt'
```

### ProcessIdentity

A process named exactly: its id and the host's own key of its start, which no other process of that id has had or will have. It is read only
from something that holds the process, so the id is certainly that process's own when it is read: `ProcessHandle.identity()`,
`ProcessEntry.identity()`, and what a child prints of a handle it holds. Its text, `<pid>@<start>` in decimal, crosses a process boundary: a child
prints the identity of a process it holds, and a parent that reads it opens that process, or learns that it has ended, long after the id may
have passed to another. A bare id is for display and the host's tools. An addition beyond maxon.

The start is the host's raw key and opaque, never a `Timestamp`: Linux's clock ticks since the boot, Windows' creation time (a FILETIME), macOS's
microseconds since 1970. Two identities are equal when the id and the start are.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `pid` | `Pid` | — | The process's id, for display and the host's tools: it names this process only with the start. |
| `ProcessIdentity.fromString(text)` | `ProcessIdentity` | `ParseError` | The identity of the text `toString` writes: `invalidFormat` for any other text, `outOfRange` for a number that an id or a start cannot hold. |
| `toString()` | `String` | — | `<pid>@<start>`, both decimal. A `ProcessIdentity` interpolates to it. |
| `equals(other)` | `bool` | — | Whether the two identities name the same process: the same id and the same start. |
| `open()` | `ProcessHandle` | `ProcessError` | Opens the process only if the process that has the id now started at this identity's start. `notFound` means that this process has ended (and been reaped; an ended process that is not reaped yet opens, and its handle answers that it has ended). |
| `hasEnded()` | `bool` | `ProcessError` | Whether the process has ended: true where it opens and its handle says so, and where it no longer opens. |
| `waitExit(deadline)` | `ProcessWait` | `ProcessError` | Waits as `ProcessHandle.waitExit` does, through a handle it opens and closes; `ended` with an `unsupported` status where the process no longer opens. |

```maxon
// A child prints the identity of a process it holds; its parent asks about that process without holding it.
function announce() returns ExitCode
	let held = try Process.open(Process.id()) otherwise return 1
	print("{held.identity()}\n")
	held.close()
	return 0
end 'announce'

// the parent, having read the line:
function askAfter(line String) returns ExitCode
	let named = try ProcessIdentity.fromString(line) otherwise return 2
	let ended = try named.hasEnded() otherwise return 3
	print("ended: {ended}\n")
	return 0
end 'askAfter'
```

### ProcessDetails

What the host said of a process at the moment `details()` asked: a value, never refreshed. Each figure is a `Reading`.

| Field | Type | Description |
|-------|------|-------------|
| `startTime` | `Reading with Timestamp` | When the process started. |
| `cpu` | `Reading with CpuTime` | The processor time it has used. |
| `resident` | `Reading with ByteCount` | The memory it holds resident. |
| `peakResident` | `Reading with ByteCount` | The most memory it has held resident. macOS gives it for this program's own process alone. |
| `virtualSize` | `Reading with ByteCount` | The size of its address space. |
| `peakCommit` | `Reading with ByteCount` | The most memory it has had committed. |
| `owner` | `Reading with ProcessOwner` | The user that owns it. |
| `path` | `Reading with FilePath` | The path of its executable. |

### ProcessOwner

```maxon
union ProcessOwner
	uid(id UserId)
	sid(text String)
end 'ProcessOwner'
```

`uid` is how Linux and macOS name the owner, and `sid` the text of the security identifier of the user of the process's token on Windows
(`S-1-5-21-...`).

| Type | Definition |
|------|------------|
| `UserId` | `int(0 to u32.max)` — a user number, as a POSIX host names the owner of a process |

### ProcessWait

```maxon
union ProcessWait
	ended(status Reading with TerminationStatus)
	stillRunning
end 'ProcessWait'
```

`ended` carries how the process ended ([TerminationStatus](#terminationstatus)) where the host gives it; `stillRunning` is a
deadline that passed first.

### TreeEnd

```maxon
union TreeEnd
	ended
	left(found TreeLeft)
end 'TreeEnd'
```

`ended` means the process and everything it left running are gone. `left` means part of the tree still runs, or may, as its
[TreeLeft](#treeleft) says.

| Member | Returns | Description |
|--------|---------|-------------|
| `displayReason()` | `String` | One line that describes the case: `the process tree ended`, or what `TreeLeft.displayReason()` says of what is left. |

### TreeLeft

```maxon
union TreeLeft
	survived
	refused(osError OsErrorCode)
	unconfirmed(reason String)
end 'TreeLeft'
```

What an end of a process tree left of it. `survived` means a process of the tree was seen to run on after the end. `refused` means part of
the tree runs because the system refused the signal that would end it (on Windows, the access to end it), with the system's error: a
sandbox or a security policy that lets a process be seen and not ended. `unconfirmed` means nothing can say that the tree has ended,
so a process of it may run on, with the reason: the time for the end passed before it was done, its processes could not all be
listed, the kill was refused and no wait saw the child end within five seconds, the handle was released, or, on Linux, the run's
helper process (`maxon-reaper`) had ended before the end, which then reached what it could. `MxSubprocessError.treeNotEnded`,
`TreeEnd.left` and `WaitRefusal.treeNotEnded` carry it.

| Member | Returns | Description |
|--------|---------|-------------|
| `displayReason()` | `String` | One line: `part of the process tree ran on after its end`, `the system refused the signal that would end the process tree: os error <n>`, or `part of the process tree may run on: <reason>`. |

### ExitWatch

| Member | Returns | Description |
|--------|---------|-------------|
| `cancel(destructs self)` | `bool` | Ends the watch and says whether its message was dropped: `true` where the message was never handled, `false` where it had started. A cancel before the process ends never posts. |

### Signal

```maxon
enum Signal
	interrupt
	hangup
	terminate
	quit
	kill
	stop
	resume
	user1
	user2
	windowChange
end 'Signal'
```

| Member | Returns | Description |
|--------|---------|-------------|
| `number()` | `Reading with SignalNumber` | The host's number of the signal, `unsupported` where the host has none. |
| `Signal.fromNumber(raw SignalNumber)` | `Reading with Signal` | The inverse of `number()`, `unsupported` for a number that names none of the cases. |

| Type | Definition |
|------|------------|
| `SignalNumber` | `int(0 to u32.max)` — a host's number of a signal |

### Differences between hosts

- **How it ended.** `waitExit` gives how the process ended, as a `Reading with TerminationStatus`, on Windows only, for any process. On Linux and macOS
  it is `unsupported` for every process, a child of this program included: a child's status belongs to the wait that reaps it, and how a spawned
  child ended is what its `StreamingSubprocess.waitExit` gives.
- **`killTree`.** On Linux and macOS, success means that every process FOUND was ended, not that no descendant remains. On Linux the
  tree is the root and what descends from it by parent. A process whose parent has exited descends from it no longer: where the
  root is the child of a run of a Maxon program, the run's reaper keeps such a process, which is of the tree if it is of the
  root's session; under any other root it is init's, and is ended only if it is in a process group that the root leads. A
  descendant that leads a session of its own (`setsid`, a detached start) is exempt, but the tree of a run that a Maxon program
  of the tree made is ended with the rest. On macOS the tree is the root and the live members of the process group the root leads, while the
  root holds that group, or, for the child of a run of this program, which leads no group, of its run's group, while the run's
  anchor holds it, a zombie too, as a run's tree is the groups the run holds ([MxSubprocessError](#mxsubprocesserror)): a descendant in
  another group (one that leads a group or a session of its own, the child of a Maxon program's run among them) is left. A tree
  whose root has ended can no longer be found (`notFound`). On Windows the orphans of an ended root are still found, and a detached descendant, which leads a job of its own, is
  exempt as on Linux and macOS. The tree of a run's child, which a deadline and `StreamingSubprocess.endTree()` end, is not this
  one: on Windows and Linux it is every process the child started and theirs, whatever became of their parents, and on macOS the
  groups the run holds ([MxSubprocessError](#mxsubprocesserror)).
- **Signals.** Windows signals only `kill`, with the exit code 1; every other `Signal` is `unsupported` there.
- **Listing.** On Linux the resident memory of a listing's entry is the kernel's approximate figure and can read low, even 0, for a small process,
  while `details()` of an opened process gives the exact one: open the process when the true figure matters. `peakCommit` is Windows's peak
  pagefile usage and Linux's `VmPeak`. macOS gives `peakResident` for this program's own process alone and no `peakCommit`, and Windows has no `virtualSize`.
  A known peak includes the current size in the same reading, even if the host sampled the peak first. On Linux this means
  `peakCommit` is at least `virtualSize` when both are known.
- **Open.** On Linux and macOS any process whose identity the host gives opens, another user's and a setuid one included, and a refusal comes at the
  signal (`notPermitted`). On Windows a process of another user, or a protected one, is `notPermitted` at the open.

## Interrupts

`InterruptWatch` takes signals from the system so that a program reads them instead of meeting their default action: Go's `os/signal`. Ctrl-C no
longer ends a program that watches `interrupt`. `InterruptAlarm` is the service that waits for one beside the program's work. Both are additions
beyond maxon, which handles no SIGINT, SIGTERM or SIGHUP. The interpreter runs the watches of the signals the program sends itself; no signal comes to it from outside, so a program that waits for one waits in the deadlock the interpreter reports.

### InterruptWatch

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `InterruptWatch.watch(signals)` | `InterruptWatch` | `InterruptError` | Watches each signal of the set from then until `cancel()`. A set of no signals panics, where Go's `Notify` would watch every signal. |
| `InterruptWatch.notify(signals, message:)` | `InterruptWatch` | `InterruptError` | Watches as `watch` does and arms the watch with a `services.PostedMessage`, which the runtime posts once when a signal comes. A refused `notify` drops its message. |
| `next(deadline)` | `Reading with Signal` | — | Parks until a signal is pending and takes the lowest, or gives `ended` where the deadline passed first and where the coroutine was cancelled. |
| `take()` | `Signals` | — | Takes every pending signal, the lowest number first, without waiting. |
| `rearm(message:)` | — | — | Arms the watch again, posting at once where a signal is pending. A message it was armed with and that has not started is dropped. |
| `cancel()` | `Signals` | — | Ends the watch and gives the signals that came and were never taken, the lowest number first: nothing is given to it or posted by it after. The last cancel of a signal gives it the action its first watch found. |

| Type | Definition |
|------|------------|
| `Signals` | `Array with Signal` — the signals of a watch in the order of the set given to it, or the lowest number first in what a watch gives |

### InterruptError

```maxon
union InterruptError implements Error
	unsupported(signal Signal)
	notSubscribable(signal Signal)
end 'InterruptError'
```

`notSubscribable(signal)` is for `kill` or `stop`, which no program may take, and `unsupported(signal)` for a signal the host never
gives a program. It names the first refused in the set's order, and a refused set watches nothing.

### Pending signals

A signal that comes again before it is taken is still one pending signal, and every watch of a signal gets its own copy. None is lost: each
is taken, or given by the watch's `cancel()`, or meets the action that the last cancel gave back. The watch is linear, as a
`Timer` is: only `cancel()` ends it, forgetting it is `E3919`, and a service's state that holds one implements `Ends` and its `finish` cancels it.
Every watch of a program shares one green thread of the runtime, so a watch costs no thread of its own.

**A watch hides a deadlock.** The runtime's hub is an event waiter, so a program whose only wait is a signal is no deadlock, and one that
waits for something that never comes while it holds a watch waits until a signal instead. `Scheduler.quiesce()` does not return while a watch
lives.

**The second-Ctrl-C idiom.** On the first `interrupt` the program cancels its watch and begins its graceful stop; a second Ctrl-C then ends it at
once through the default action, and one that came before the cancel is in what `cancel()` gives: `if not watch.cancel().isEmpty() then return 130`.
On Linux and macOS a program that started with SIGINT ignored, as a non-interactive shell starts a background
job, gets the ignore back at the cancel, as in Go, and a second Ctrl-C is dropped.

```maxon
function main() returns ExitCode
	var watch = try InterruptWatch.watch([Signal.interrupt, Signal.terminate]) otherwise panic("interrupt and terminate are watched on every host")
	let first = watch.next()
	if not watch.cancel().isEmpty() then return 130
	return match first 'first'
		value(signal) gives 130
		unsupported gives 1
		denied gives 1
		ended gives 1
	end 'first'
end 'main'
```

```maxon
service Shutdown has stopPolicy Drain
	var signals as Count

	static function create() returns Self
		return Self{signals: 0}
	end 'create'

	export function signalled(mutates self)
		self.signals = try self.signals + 1 otherwise self.signals
		print("signalled\n")
	end 'signalled'
end 'Shutdown'

function main() returns ExitCode
	let shutdown = spawn Shutdown.create()
	var watch = try InterruptWatch.notify([Signal.interrupt], message: shutdown.handle.post(Shutdown.Message.signalled)) otherwise panic("interrupt is watched on every host")
	watch.rearm(shutdown.handle.post(Shutdown.Message.signalled))
	_ = watch.cancel()
	shutdown.stop()
	return 0
end 'main'
```

### InterruptAlarm

To wait for a signal beside other work, use the notify form through a service. `async w.next()` cannot be kept in an `awaitAny` array: a spawn has no
receiver (`E2015`), a coroutine that borrows the watch gives a tied promise that cannot be stored (`E3212`), and a linear watch is not moved into
a coroutine (`E2015`). `InterruptAlarm` is a public service of the library that owns a watch armed with its own message and re-arms it as each signal
comes. It costs a service, one posted message per signal and one held reply per request, and no green thread while it waits.

| Member | Returns | Description |
|--------|---------|-------------|
| `InterruptAlarm.start(signals)` | `InterruptAlarm.owner` | Watches the signals and starts the alarm in one call. Throws `InterruptError` as `watch` does, with nothing watched and nothing started. |
| `InterruptAlarm.create(consumes watch InterruptWatch)` | `Self` | The alarm's state over a watch the program made, which `spawn InterruptAlarm.create(watch)` starts as an `InterruptAlarm.owner`. A signal that came between the watch and the alarm is posted at once, never lost. |
| `whenSignalled()` | `Promise with (Signal, ReplyStopped)` | Answered at once with the lowest pending signal, taken, or else with the next signal to come, which answers every request then waiting. |
| `take()` | `Signals` | Takes the pending signals without waiting. |

The alarm's end, the owner's `stop()`, cancels the watch, so the signal's default is back. A request still waiting is answered with the
lowest signal that came before the cancel, and fails with `serviceStopped` where none came. The signals that no request takes go with
the alarm: call `take()` before `stop()` to have them. An `awaitAny` array holds promises of one type (`E3098`), so work of another type is joined through a coroutine that awaits the
reply and gives the work's type.

This program does its work but stops early at Ctrl-C. `interrupted` turns the alarm's answer into the exit code, so that `main` waits for both in
one `awaitAny`.

```maxon
typealias Outcomes = Array with Promise with ExitCode

// The exit code of a program that Ctrl-C stopped, as a shell gives it: 128 and the number of SIGINT.
let InterruptedCode = 130 as ExitCode

// work is the program's own work, which ends of itself: here, a pause of three tenths of a second.
function work() returns ExitCode
	sleep(300)
	return 0
end 'work'

// interrupted is InterruptedCode once a signal of the alarm comes, or 0 where the alarm ends first.
function interrupted(consumes alarm InterruptAlarm.handle) returns ExitCode
	let signalled = try alarm.whenSignalled() otherwise return 0
	_ = try await signalled otherwise return 0
	return InterruptedCode
end 'interrupted'

function main() returns ExitCode
	let alarm = try InterruptAlarm.start([Signal.interrupt]) otherwise panic("interrupt is watched on every host")
	var outcomes = Outcomes.create(0)
	outcomes.push(async work())
	outcomes.push(async interrupted(alarm.handle))
	let first = outcomes.awaitAny() as Count
	let code = await (try outcomes.remove(first) otherwise panic("awaitAny gives an index of the array"))
	// The end of the alarm cancels its watch, so that a second Ctrl-C ends the program, and fails the request it holds.
	alarm.stop()
	let other = try outcomes.remove(0) otherwise panic("one promise is left")
	if first != 0 'signalFirst'
		// The work lost: it is cancelled where it waits. A graceful stop would await it instead.
		other.cancel()
		return code
	end 'signalFirst'
	// interrupted lost: its request failed at the alarm's end, so it gives 0 at once.
	_ = await other
	return code
end 'main'
```

### Differences between hosts

- **Windows watches two signals.** `interrupt` is Ctrl-C and Ctrl-Break, and `terminate` is what Go's `Notify` calls SIGTERM: the close of the
  console always, and a logoff or a shutdown only where the system delivers one to the program, which it does to a service and not to an
  interactive console program (nor to one whose process loaded user32 or gdi32). Every other signal is `unsupported` there.
- **The close of a console.** After it, a Windows program has until the system ends it: the hung-application time-out (`SPI_GETHUNGAPPTIMEOUT`,
  5000 ms by default). The library neither enforces nor measures it. A program that watched nothing ends with `STATUS_CONTROL_C_EXIT`, and one that
  watched `terminate` and had short work left gets it and exits 0.
- **A child in a process group of its own** gets no Ctrl-C on Windows, only Ctrl-Break, as in Go.
- **Signals whose default ignores them** (`resume`, `windowChange`) keep the runtime's handler after the last cancel on Linux and macOS, which drops
  what comes; the program cannot see the difference.
- **What a child starts with.** On Linux and macOS a child of a run starts with the default action of every signal but those that ask a process
  of a terminal to end or to stop (SIGINT, SIGTERM, SIGHUP, SIGTSTP, SIGTTIN and SIGTTOU): one of these that the program was started with
  ignored, and that nothing watches, stays ignored in the child, as after a `nohup` or a shell's `trap '' TERM`. A watched one reaches the
  child as its default.
- **`quit` replaces the dump.** On Linux and macOS SIGQUIT asks a program that runs the scheduler for the dump of the runtime's state and ends it
  with exit code 2 ([CLI reference](CLI_REFERENCE.md)); a watch of `quit` takes the signal instead, and the last cancel gives the dump back.

## Subprocess

`MxSubprocess` starts child processes. `MxSubprocess.run` waits for the child and collects its output;
`Configuration` gives full control; `StreamingSubprocess` keeps the child's pipes open for line-by-line
conversation. A spawn from a green thread parks that green thread, so others keep running.

A run that collects a child's output takes a finite deadline, a `WaitDeadlineMs` of at least one millisecond that is
required, never defaulted: `MxSubprocess.run`, `Configuration.create`, the built-in `Subprocess.run` and `runInDirectory` and
`runChildFedAfterLine` each name it, and a child still running when it passes has its whole process tree ended and the run
throws `timeout`. A child meant to live long (a server driven over its standard input and output, a watcher, a program under
a debugger) is no collecting run: `StreamingSubprocess` holds it as a process handle that waits for it with no deadline
unless `wait` is given one, and `runDetached` starts it outside the program's tree. `maxon run` and `maxon monitor` run the
program they are given as such a handle, with no deadline.

`MxSubprocess`, `MxCollectedOutput` and `MxSubprocessError` carry the prefix `Mx` because the compiler builds in types of its
own named `Subprocess` and `SubprocessError`, which take no `Configuration` or `workingDirectory:`. A program that runs a child
names the `Mx` types, except where a call takes a built-in. `WaitDeadline` is the built-in's alone (`none` or `within(timeoutMs)`),
which `StreamingSubprocess.wait`, `ProcessHandle.waitExit`, `Directory.removeTree` and `Directory.removeContents` take.
[Executable](#executable) is the library's alone, and the built-in `Subprocess.run` and `runInDirectory` take it too.

```maxon
function main() returns ExitCode
	var args = StringArray.create(0)
	args.push("--version")
	let result = try MxSubprocess.run(Executable.name("git"), arguments: args, deadline: 60000) otherwise (e) 'failed'
		print("could not run git: {e.displayReason()}\n")
		return 1
	end 'failed'
	print("{result.succeeded()} {result.status.description()} {result.stdout.startsWith("git version")}\n")
	return 0
end 'main'
```

With `git` on `PATH`, it prints `true exited with 0 true`.

The built-in `Subprocess` runs a child with no `Configuration`, collects all of standard output and standard error into an
[`MxCollectedOutput`](#mxcollectedoutput), and throws the built-in `SubprocessError`. Its case `outputHeld` (which carries nothing, as `timeout`
carries nothing there) is a run whose deadline came after its child had exited, while a process other than it still held its standard
output or error: after the exit the run waits for its output's end until its deadline, as Go's `exec.Cmd.Wait` does; the fix is
to wait for that process before the child exits, or to redirect the output of a process that is meant to outlive it
([MxSubprocessError](#mxsubprocesserror)).

| Method | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Subprocess.run(executable Executable, arguments StringArray, deadline WaitDeadlineMs)` | `MxCollectedOutput` | `SubprocessError` | Run `executable arguments...` in this process's working directory, and wait for it, terminating a child still running when `deadline` passes and then throwing `timeout`, at once where the child's status cannot be had, the child then left to its reaper ([`wait`](#streamingsubprocess)). A cancel of the coroutine that runs it ends the wait with `ioFailed` and leaves the child running. |
| `Subprocess.runInDirectory(executable Executable, arguments StringArray, directory FilePath, deadline WaitDeadlineMs)` | `MxCollectedOutput` | `SubprocessError` | `run`, with the child started in `directory`, relative to this process's working directory. |

### The terminal

A child that a run starts can have the terminal of the program that starts it: it then reads what is typed as a program that a
shell started does, and a key such as Ctrl-C reaches it and the program both. Which child has it is the host's:

- **Linux:** the child is in the program's process group, as Go's `os/exec` leaves it. It reads the terminal whenever the
  program may, from its standard input or from a `/dev/tty` that it opens, and the signals of the terminal's keys (Ctrl-C,
  Ctrl-\, Ctrl-Z) reach both. A signal that either sends to its own group, as a shell's `kill 0` does, reaches both too.
- **macOS:** the run's tree is a process group of its own, so the terminal is lent to it, for a child whose standard input is
  the program's terminal (`InputSource.inherit` or `StreamingInput.inherit`, where the program's own is the terminal). The
  keys' signals reach the child and are passed on to the program's job, and Ctrl-Z and `fg` stop and resume both. The program
  has the terminal back once the child has ended. A program in a background job lends it once the job comes to the front. Of
  several such children at once, one has the terminal at a time: another that reads it waits for that one to end, and a key
  reaches the program and the child that has it, not the others. A child with any other standard input (a `Configuration`'s
  default, `none`, is one) is lent nothing, and no key reaches it.
- **Windows:** a child shares the program's console, and Ctrl-C at it reaches the child. One with a console of its own
  (`windowsHideWindow`, a detached child, a child of a program that has no console) does not get it, and neither does one in a
  process group of its own (`windowsCreateNewProcessGroup`).

Ctrl-C ends a program that does not watch `interrupt`, and the trees of its runs end with it. A program whose child is to
finish by itself after Ctrl-C watches `interrupt` ([`InterruptWatch`](#interruptwatch)) until the child has ended, and, where
macOS lent that child no terminal, sends it the signal itself (`signal(Signal.interrupt)`).

**A child that is to be spared the terminal's signals** is started with [`runDetached()`](#mxsubprocess): it leads a session of
its own on Linux and macOS, and has a console of its own on Windows. It is then outside the program's tree too: no run collects
its output or holds it to a deadline, and it outlives the program.

On Linux, as in Go, a child that puts a group of its own in front of the terminal, as an interactive shell does, and is killed
leaves the terminal with that group: the program's next read of the terminal reads the end of input, or stops its job under a
shell.

On macOS, where the terminal is lent:

- A child whose standard input is not the terminal, and that opens `/dev/tty` to read it or to change its settings, as a
  password prompt does, stops there: until its run's deadline, or for good under a handle with none. Give that run the
  terminal as its standard input.
- While a child has the terminal, the program's own read of it, or a change of its settings, stops the program's job, or,
  where no shell could resume the job, fails (`Console.stdin()` then reads the end of input). Read before the child starts or
  after it has ended, or give the child another standard input (`none`, `bytes` or a pipe), which lends it nothing.
- A SIGSTOP sent to the child alone (`signal(Signal.stop)`) does not give the terminal back, so a read of the program's then
  stops its job. Resume the child (`signal(Signal.resume)`) before the read, or stop the whole job with Ctrl-Z.
- A program that ends while its child still has the terminal takes it back before it ends, where its own code ends it: a return
  of `main`, `Process.exit`, a panic or another fatal error, a fault, the dump of SIGQUIT, a write to an output that nobody
  reads. What follows the program in a script then reads the terminal at once. The program waits a second at most for the
  runs' anchors, which give it back; that takes well under a millisecond unless an anchor is stopped or the machine is
  overloaded. Once the second has passed the program takes the terminal itself, from the group of a run that still has it.
- A program that a signal ends without its own code, as SIGKILL does, and SIGTERM, SIGHUP or SIGINT where it does not watch
  them, takes nothing back. The terminal is then given back after the program's end, and before its child is ended. macOS wakes
  the shell at the same time, in no order, so a read that follows at once may come first: it stops the script, which `fg`
  continues, or fails with `EIO`. A script whose program may be killed waits for the child's end before it reads. Where the
  child has the program's standard output, a pipeline does: `cat` ends once the program and the child have.

  ```bash
  ./program | cat
  read -r answer
  ```
- A read of the terminal that a stop broke off (Ctrl-Z, or a read while the job is in the background) fails with `EINTR` once
  `fg` resumes the job, as under bash and zsh. A Maxon program reads again by itself; a child that takes the error for the end
  of its input has to read again.

### MxSubprocess

`dumpGrace` asks a Maxon program for the dump of its runtime's state before the deadline ends it: with `within(ms)`, the
deadline first sends the child SIGQUIT on Linux and macOS (to the child alone, not its group) or sets its event
`Local\maxon-dump-<pid>` on Windows ([CLI reference](CLI_REFERENCE.md), exit codes), waits up to `ms` for it to exit, and
then ends the tree as it would; the collected standard error holds the dump, and the run is still a `timeout`. A child that has
exited by the deadline, and on Windows one that runs no Maxon scheduler, is not asked and gets no wait. `none` asks for no dump.
A child with `launcherRoute` set to `through(route)` is asked through it instead: the route's command runs with the verb `dump`, and the wait begins
once it has exited, so the dump of a Linux program that runs under WSL, where the child is `wsl.exe`, is asked of the program itself.

| Method | Returns | Description |
|--------|---------|-------------|
| `MxSubprocess.run(executable Executable, arguments StringArray, deadline WaitDeadlineMs, workingDirectory WorkingDirectory = WorkingDirectory.inherit)` | `MxCollectedOutput` | Inherit the environment, no stdin, collect stdout and stderr up to 16 MiB each, and wait for the child for `deadline` milliseconds ([WaitDeadline](#waitdeadline)). |
| `MxSubprocess.runConfiguration(config Configuration)` | `MxCollectedOutput` | Run a configuration; `config.run()` calls this. |
| `MxSubprocess.runDetachedConfiguration(config Configuration)` | `ProcessHandle` | Start detached; `config.runDetached()` calls this. |

All of them throw `MxSubprocessError`. If either collected stream exceeds its limit, `run` and `runConfiguration`
throw [`outputTooLong`](#mxsubprocesserror) unless ending the tree fails. To collect more, set `standardOutput`
or `standardError` in a [`Configuration`](#configuration) to `OutputDestination.collect` with a larger limit.
A run whose start fails on Linux or macOS after its child ran, where its end of the child's tree
did not finish, throws `treeNotEnded` with the cause `TreeEndCause.start` ([MxSubprocessError](#mxsubprocesserror)).

### WaitDeadline

```maxon
union WaitDeadline
	none
	within(timeoutMs WaitDeadlineMs)
end 'WaitDeadline'
```

[`Promise.wait(mutates self, deadline WaitDeadline) returns bool`](LANGUAGE_REFERENCE.md#waiting-for-one-promise)
waits for a promise to finish. `none` waits indefinitely. `within(timeoutMs)` limits only the wait, leaving the work
running on expiry. The call returns `true` for completion including failure and `false` for expiry. Both keep the promise.

How long a `StreamingSubprocess.wait` or a `waitExit` waits: `none` until the process ends, `within(timeoutMs)` at most
`timeoutMs` milliseconds, which is at least one (`WaitDeadlineMs` is `int(1 to u64.max)`, so a `Count` takes `as WaitDeadlineMs`
to be one). `setDeadline` of a foreign value takes one too, the [time that each later call of a C function may
take](LANGUAGE_REFERENCE.md#deadlines), and so does its `serve`, the [time that it waits for the threads of
C](LANGUAGE_REFERENCE.md#serving-the-threads-of-c). A run that collects a child's output takes the `WaitDeadlineMs` itself, never `none`. A deadline that passes on a run
or on `StreamingSubprocess.wait` kills the child's whole process tree and throws `timeout`, or `treeNotEnded` when that tree cannot
be fully ended ([MxSubprocessError](#mxsubprocesserror)). `Directory.removeTree` and `Directory.removeContents` take
one as `waitForBusy`, the time they wait for an entry another process holds ([Directory](#directory)).

### Executable

```maxon
union Executable
	name(value String)
	path(value FilePath)
end 'Executable'
```

`name` is searched for when the child is spawned; `path` is used as given. A relative `path` is relative
to the child's `workingDirectory` on every OS, and to the parent's working directory under `WorkingDirectory.inherit`. A
`name` that carries a directory part (`sub/tool`, `./tool`, or on Windows `C:tool`) is anchored the same
way and looked for in that one directory. Where the relative working directory of such a start cannot be made absolute, as from
a working directory that has been removed, the start fails with the system's error (`spawnFailed`). On Windows a rooted name,
`\tool`, takes the drive of the working directory it is given, and where that directory is on a share the start is refused
(`os error 161`), as Go refuses it.

A `name` with no directory part is searched for as Go's `exec.LookPath` does it, in this program's `PATH`. On Linux and macOS
that is `PATH` alone, and an empty entry of it is `.`. The child is the first file of the name that this process may execute,
by its effective ids. Where it may execute none of them, starting the first is refused as access denied (`spawnFailed`), and
where no directory holds a file of the name the spawn throws `executableNotFound`. On Windows the search is this program's
working directory, while `NoDefaultCurrentDirectoryInExePath` is unset, and then `PATH`: the directory the running program was
loaded from, the system directories and the Windows directory are searched only where `PATH` names them. A name with an
extension is tried as given, and then, as a name without one is, with each `PATHEXT` extension in turn.

A file found only through the working directory (an empty or a relative entry of `PATH`, such as `.` or `bin`, or on Windows the
working directory itself) is not run: the spawn throws `foundRelativeToWorkingDirectory(name, path)`, which carries the file
found, since which file that is depends on where the program runs. Where a later absolute entry of `PATH` names the same file,
it is the one run. To run the file, name it with its directory (`./tool`), or put an absolute directory that holds the program
on `PATH`.

The search finds the file that is started, and nothing else: the child's first argument (`argv[0]`) is the name as written, the
word of `Executable.name` or the path of `Executable.path`, as for Go's `exec.Command`. A program that needs its own path asks
`Process.executablePath()`. A batch file (`.bat`, `.cmd`) on Windows is the exception: its command line begins with the path of
the file found, since `cmd.exe`, which runs it, looks that word up again by itself, the working directory first.

| Member | Returns | Description |
|--------|---------|-------------|
| `resolve()` | `FilePath` | The arm as a path, without searching `PATH`. Throws `ExecutableError.notFound` only for a name that is not a valid path; it is not an "is this installed" check. |
| `displayName()` | `String` | A readable form for messages. |

### ExecutableError

```maxon
enum ExecutableError implements Error
	notFound
end 'ExecutableError'
```

What `Executable.resolve()` throws for a name that is not a well-formed path. A missing executable is not this error: the
spawn reports it as `MxSubprocessError.executableNotFound`.

### Wsl

`Wsl` builds what a Windows program starts to run a Linux program in WSL's default distribution: `wsl.exe --exec /bin/sh -c
"exec <words>"`. The whole command line is one argument and each word in it is single-quoted for the shell, because `wsl.exe`
refuses an empty argument. `exec` leaves no shell in the process tree. The Linux program gets the variables that `WSLENV`
names, and starts in the Windows working directory as WSL translates it.

| Member | Returns | Description |
|--------|---------|-------------|
| `Wsl.executable()` | `Executable` | `wsl.exe`, by name. |
| `Wsl.useUtf8Messages()` | — | Has every `wsl.exe` that this program starts from then on write its own messages to a pipe or a file in UTF-8, where it writes UTF-16 otherwise, by setting `WSL_UTF8=1` in this program's environment, which a child inherits. A `wsl.exe` that predates the variable ignores it. |
| `Wsl.messageText(written)` | `String` | What `wsl.exe` itself wrote to a pipe or a file, given as its bytes. Bytes that start with a UTF-16 byte order mark or hold a zero byte, as no UTF-8 message does, are read as UTF-16LE, without the mark, where half of a surrogate pair and an odd last byte read as U+FFFD; any others are given as they are. |
| `Wsl.maxonRun(program, launcher:, arguments:, ends:)` | `WslRun` | The run of the Maxon program built for x64 Linux at `program`, a Windows path with a drive, with `arguments`, under the launcher at `launcher`, a path of the same kind: its `arguments`, those of `wsl.exe`, and its `route`, the `LauncherRoute` that reaches the program's Linux tree (`WslRun`). The launcher is a program built for x64 Linux that calls `Wsl.serveLaunch()` (below): one that does nothing else serves any program, and a program that calls it can be given as both paths. The launcher starts first, starts the program and ends as it ends (`runtime/README.md`, `linux_reaper.maxon`). WSL's `Relay` can lose the last output of a process it reaps among the orphans it adopted; under the launcher, `Relay` has only the launcher as its child, and every orphan of the program's tree belongs to the launcher. The Linux processes are outside the tree of the Windows run of `wsl.exe`, so the launcher ends them, as `ends` says ([`WslLauncherEnds`](#wsllauncherends)): with `atExit`, once the program has ended, the launcher ends every process of the program's tree still running and writes a line of each at the end of the program's standard error, framed with the run's token, which `Wsl.leftRunning` takes out; with `atExitOrDeadline` it also holds the run's deadline, counted from the program's start inside Linux, and the Windows run takes `transportDeadline`, a backstop past it. Each call draws a token of its own from the system's random source, [`WslRun.token`](#wslrun), by which the route's asker finds this run's launcher and no other's, and which `Wsl.leftRunning` takes to read the run's frames. A `WslRun` is for one run: call `maxonRun` again for another. A `Configuration` takes `LauncherReach.through(run.route.clone())` as its `launcherRoute`, a `StreamingSubprocess` with `setLauncherRoute` and `runChildFedAfterLine` as `launcherRoute`, and the Windows run's deadline, its `RunEnd` and `endTree()` then run a second `wsl.exe` command with the verb `dump` or `end`: the program is sent SIGQUIT (its dump, within `dumpGrace`), or the whole tree below the launcher is ended and the command exits once it is, 0 when every process has ended, so that `endTree()` is `ended`, `survived`, or `refused` where Linux refused the launcher a signal, for the Linux tree. A launcher the command does not find has nothing below it to end, its program having exited, or has not started and is ended by WSL's hangup once it does: the end is complete, and no dump is asked. WSL's hangup to the launcher once `wsl.exe` has ended ends the tree only for a run that dies. A start that the distribution's shell or the launcher refuses is framed with the token whatever `ends` says ([`WslStartFailure`](#wslstartfailure)), which `Wsl.leftRunning` reads. Throws `WslError.noDrive` where either path has no drive. |
| `Wsl.serveLaunch()` | — | Makes this program one that `maxonRun` can be given as its launcher. A process that `maxonRun`'s line or route started as a launcher serves there before `main` runs and ends there; in every process that reaches this call it returns at once. Only a program whose code reaches a call of it holds the launcher's code: any other, started as a launcher, exits 127 with a message that names the reserved argument. Only Linux has a launcher. |
| `Wsl.leftRunning(stderr, token:)` | `WslLeftRunning` | Extracts the launcher's reports from standard error. The [result](#wslleftrunning) holds the program's output, the processes left running and any signal, timeout or start failure. `token` is the run's [`WslRun.token`](#wslrun). A frame runs from the last `@@maxon-spec@@!` on a line to a tab and the token at the end of that line. It may follow output on the same line. A frame with another token or no token stays in `stderr`. |
| `Wsl.distributionProgram(program, arguments:)` | `StringArray` | The arguments that run one of the distribution's own programs (`/bin/sh`, `cat`), found as its shell finds it, with `arguments`. Such a program runs under no launcher, so it is `Relay`'s child, and its last output can be lost when an orphan of its tree ends at the same time. |
| `Wsl.requireReady()` | — | Runs `/bin/true` in the default distribution, waits up to 5 minutes, ends the probe's process tree (including `wslhost.exe`) and checks the result with `requireReadyOf`. Throws `WslUnready.unstarted(error)` on a failed start or wait. |
| `Wsl.requireReadyOf(status TerminationStatus)` | — | Accepts a probe that exited with 0. Throws `WslUnready.noDistribution(status)` for any other end. |
| `Wsl.path(windowsPath)` | `String` | The path in WSL of a Windows path with a drive: `C:\dir\file` becomes `/mnt/c/dir/file`, with the drive letter in lower case and each `\` a `/`. Throws `WslError.noDrive` when the path does not start with a drive letter and a colon. |

A launcher of any program is this one, built with `maxon build --target=x64-linux`:

```maxon
function main() returns ExitCode
	Wsl.serveLaunch()
	return 127
end 'main'
```

A Windows program that runs `C:\out\app`, a program built for x64 Linux, under that launcher at `C:\out\launcher`:

```maxon
function main() returns ExitCode
	var args = StringArray.create(0)
	args.push("--version")
	let run = try Wsl.maxonRun("C:\\out\\app", launcher: "C:\\out\\launcher", arguments: args, ends: WslLauncherEnds.atHangup) otherwise return 1
	var config = Configuration.create(Wsl.executable(), deadline: 60000)
	config.arguments = run.arguments.clone()
	config.launcherRoute = LauncherReach.through(run.route.clone())
	let result = try config.run() otherwise return 1
	return match result.status 'status'
		exited(code) gives try code as ExitCode otherwise 1
		signalled(signal) gives 1
	end 'status'
end 'main'
```

### WslError

```maxon
enum WslError implements Error
	noDrive
end 'WslError'
```

What `Wsl.path` and `Wsl.maxonRun` throw for a Windows path that names no drive, which WSL would find it on.

### WslRun

A Maxon program's run through WSL, which `Wsl.maxonRun` makes: the arguments of `wsl.exe` that start it, the route that a run
takes with them, and the token that names the run. No launch line is built without the route and the token that match it. A
`WslRun` is for one run: call `maxonRun` again for another.

| `WslRun` member | Type | Description |
|-----------------|------|-------------|
| `arguments` | `StringArray` | The arguments of `wsl.exe` that start the program. |
| `route` | [`LauncherRoute`](#launcherroute) | The route that reaches the program's Linux tree for the deadline of the Windows run, its `RunEnd` and `endTree()`. |
| `transportDeadline` | `WaitDeadline` | The deadline to give the Windows run of `wsl.exe`. `none` where the launcher holds no deadline. With `WslLauncherEnds.atExitOrDeadline`, a backstop that fires only for a transport that did not end: the program's deadline and dump grace, which the launcher counts from the program's start inside Linux, then 60 s for WSL's own start and end of its session, as `go test` kills a test binary a minute past the `-timeout` that the binary holds itself; `none` for one past the end of the clock. |
| `token` | `String` | What every frame of this run carries, which `Wsl.leftRunning` takes. |
| `WslRun.create(arguments StringArray, route LauncherRoute, transportDeadline WaitDeadline, token String)` | `WslRun` | Takes all four. |

### WslLauncherEnds

```maxon
union WslLauncherEnds
	atHangup
	atExit
	atExitOrDeadline(deadlineMs WaitDeadlineMs, dumpGrace WaitDeadline)
end 'WslLauncherEnds'
```

What WSL's launcher of a Maxon program ends besides its whole tree on WSL's hangup, which it gets once `wsl.exe` has ended
(`Wsl.maxonRun`). `atHangup` ends nothing else: what the program left running runs on until then. `atExit` ends every process
the program left running once it has ended, as a run with `Configuration.endsTreeAtExit` does (the trees of the program's own
attached runs end with it, and are not named), and names each in a frame with the token at the end of the program's standard
error (`Wsl.leftRunning`). If a signal ended the program, the launcher also reports its number in a frame with the token
before raising the signal itself. `atExitOrDeadline(deadlineMs, dumpGrace)` does that and
holds the run's deadline, `deadlineMs` counted from the program's start inside Linux, so WSL's own start and end of its session
count for nothing: at the deadline the program is sent SIGQUIT for the dump of its runtime's state where `dumpGrace` is `within`,
and given that long to write it and end, then its whole tree is ended and a frame of the deadline is written with the token, which
`Wsl.leftRunning` reads as `timedOut`. The Windows run then takes `WslRun.transportDeadline` as its deadline.

### WslLeftRunning

What `Wsl.leftRunning` found in the standard error of a program whose tree WSL's launcher ended.

| `WslLeftRunning` member | Type | Description |
|-------------------------|------|-------------|
| `stderr` | `String` | The program's standard error without the launcher's frames. |
| `left` | `DescendantProcessArray` | Each process the launcher ended once the program had ended. |
| `timedOut` | `bool` | Whether the launcher ended the program's tree at the deadline it holds (`WslLauncherEnds.atExitOrDeadline`). |
| `start` | `WslStart` | Whether the shell or launcher reported a refusal with this run's token. |
| `signal` | `WslEndSignal` | What `atExit` or `atExitOrDeadline` reported about the signal that ended the program. |
| `WslLeftRunning.create(stderr String, consumes left DescendantProcessArray, timedOut bool, start WslStart, signal WslEndSignal = WslEndSignal.unreported)` | `WslLeftRunning` | Constructs the report. |

### WslStart

| `WslStart` case | Meaning |
|---|---|
| `started` | No refusal frame. A program that exits 126 or 127 itself counts as started. |
| `refused(failure WslStartFailure)` | The shell or the launcher reported why it could not start the program. |

### WslEndSignal

| `WslEndSignal` case | Meaning |
|---|---|
| `unreported` | No signal frame, as on an ordinary exit, a refused start or a timeout. |
| `reported(number Count)` | The Linux signal that ended the program. |

### WslStartFailure

```maxon
union WslStartFailure
	shellRefused(status ExitInt)
	launcherRefused(errno LinuxErrno)
end 'WslStartFailure'
```

Why a Maxon program that `Wsl.maxonRun` ran did not start. `shellRefused(status)`: the distribution's shell could not execute the
launcher and exited with `status`, 127 where the launcher's path names nothing and 126 for any other refusal; the shell's message is
in the standard error before the frame, and the errno is not known to it. It says nothing of the program, which was not tried.
`launcherRefused(errno)`: the launcher could not execute the program, with the `errno` of the refusal: the program's path names
nothing, or what it names cannot be executed. It is Linux's number (`LinuxErrno`), not an `OsErrorCode`, which is Windows' code. Each is a frame with the run's token written by the one that refused, so a program that
exits 126 or 127 itself is a program that ran.

### WslUnready

| `WslUnready` case | Meaning |
|---|---|
| `unstarted(error MxSubprocessError)` | The probe could not start or finish, for example when `wsl.exe` is missing or the wait timed out. |
| `noDistribution(status TerminationStatus)` | The probe ran and failed, as on a host with no distribution installed. |

| Method | Returns | Description |
|---|---|---|
| `message()` | `String` | Explains the failure. Suggests installing WSL (`wsl --install`) or installing and starting a distribution (`wsl --install -d Ubuntu`). A timeout reports a slow or hung probe. |

### WorkingDirectory

```maxon
union WorkingDirectory
	inherit
	at(path FilePath)
end 'WorkingDirectory'
```

Where the child starts. `inherit` is the parent's working directory; `at(path)` is `path`, and a relative
`path` is relative to the parent's working directory. `at` with the empty path fails the spawn with
`SubprocessError.spawnFailed`, whose reason names `WorkingDirectory.inherit`. On Windows a child's working directory is held
to 260 characters, even where long paths are enabled; a start in an existing directory of that length or more throws
`spawnFailed` whose reason is `os error 267` followed by that limit and the fix, to start the child from a shorter directory.
A program's own path has no such limit.

### Configuration

Create one with `Configuration.create(executable, deadline: ms)` (or `Configuration.create(executable, deadline: ms, workingDirectory: WorkingDirectory.at(dir))`),
assign the fields you need, then run it. `ms` is the run's deadline, a `WaitDeadlineMs` that every run which collects the child's output requires.

| Field | Type | Default |
|-------|------|---------|
| `executable` | `Executable` | as given |
| `arguments` | `StringArray` | empty |
| `workingDirectory` | [`WorkingDirectory`](#workingdirectory) | `inherit` |
| `environment` | `Environment` | `inherit` |
| `standardInput` | `InputSource` | `none` |
| `standardOutput` | `OutputDestination` | `collect` up to 16 MiB |
| `standardError` | `OutputDestination` | `collect` up to 16 MiB |
| `deadline` | `WaitDeadlineMs` | as given |
| `dumpGrace` | [`WaitDeadline`](#waitdeadline) | `none` |
| `launcherRoute` | [`LauncherReach`](#launcherreach) | `direct` |
| `runEnd` | [`RunEndBinding`](#runendbinding) | `unbound` |
| `endsTreeAtExit` | `bool` | `false` |
| `platformOptions` | `PlatformOptions` | `PlatformOptions.defaults()` |

| Method | Returns | Description |
|--------|---------|-------------|
| `Configuration.create(executable Executable, deadline WaitDeadlineMs, workingDirectory WorkingDirectory = WorkingDirectory.inherit)` | `Configuration` | A configuration with an empty argument list, the given working directory, the inherited environment, no stdin, both output streams collected up to 16 MiB and the given deadline. |
| `run()` | `MxCollectedOutput` | Run and collect. Throws `MxSubprocessError`. On Linux the answer may come later than the deadline where the child had exited by then: the wait gives the run's `maxon-reaper` up to 5 seconds to report the child's status, and up to 5 more to reap the child, which only a reaper that is stopped from outside or starved of its processor uses up. |
| `runDetached()` | `ProcessHandle` | Start without waiting and return the child's handle, opened before the program lets go of the child, so it names the child however soon the child ends; the program closes it (the child outlives it), and `identity()` of it is what another process opens the child by. Its standard streams are those the configuration names: an output to `collect` is discarded, since nothing of this program reads it, and an input of `bytes` or `hold` throws `spawnFailed`, since nothing writes it. The process leads a tree of its own: a session on Linux and macOS, and on Windows a job object named `Local\maxon-tree-<pid>`, which it holds open until it ends. No signal of the keys of this program's terminal reaches it ([The terminal](#the-terminal)). It and every process it starts are outside the tree of every child this program starts, and of any `killTree()`, and it outlives this program, as no process of an attached run's tree does: that tree ends with the program. It belongs to none of this program's runs, so no deadline or `endTree()` of theirs ends it. Where this program is itself of the tree of another program's run, the detach belongs to that tree on Windows and Linux and ends with that run's deadline or `endTree()` ([MxSubprocessError](#mxsubprocesserror)): on Windows through the run's job, and on Linux through the run's reaper even when the detach's parent has exited. On macOS a run's tree is the process groups the run holds, and the detach, which leads a session of its own, is outside it: that run's end leaves it running. Throws `MxSubprocessError`: `detachRefused` on Windows when the job this program runs in does not allow breakaway, `spawnFailed` on Linux when the child cannot start its own session, and `spawnFailed` for an input of `bytes` or `hold`. |

`endsTreeAtExit` ends the child's whole process tree the moment the run sees the child exit, before its output has ended, the
tree a deadline ends (a Linux run's reaper's descendants, the Windows job, the process groups the run holds on macOS:
[MxSubprocessError](#mxsubprocesserror)). The result's `exitTreeEnd` ([MxCollectedOutput](#mxcollectedoutput)) names each process of the tree that
still ran then, each ended, so a process the child left holding a pipe of the run ends with it, and the run returns at once,
naming it, rather than at its deadline. It is Go's `exec.Cmd.Wait` with `WaitDelay`, which closes the pipes a process outside
the child holds once the child has exited, with no grace: the run ends that process instead of waiting for it, and says which
it was. The tree of an attached run that the child made is no process the child left running: it ends with the child, by that
run's own end, which this end waits for on Linux and macOS, and none of it is named. A deadline or `RunEnd` that ended the tree first leaves it nothing to do (`notAsked`), and the run is still a
`timeout`. On macOS a process that leads a session of its own is outside the run's tree, so a detach of the child is left
running and not named. `false` leaves what the child started running, as Go does. `runChildFedAfterLine` takes
`endsTreeAtExit` too, and its report's `exitTreeEnd` answers it.

### PlatformOptions

Knobs that only one OS reads. On Windows a child shares this program's console, and Ctrl+C at it reaches the child
([The terminal](#the-terminal)).

| `PlatformOptions` member | Type | Description |
|--------------------------|------|-------------|
| `windowsHideWindow` | `bool` | Gives the child a console of its own, which has no window to show, even when this program has one; the child then shares neither this program's console nor Ctrl+C at it. A child of a program that has no console (a service, a GUI program, an agent's tool) and a detached child always get such a console, so no child, and no console program it starts, opens a window. |
| `windowsCreateNewProcessGroup` | `bool` | Makes the child lead a process group of its own on Windows. |
| `PlatformOptions.defaults()` | `PlatformOptions` | Both fields false. |

### LauncherReach

| `LauncherReach` case | Meaning |
|---|---|
| `direct` | Reach the child through its own process. |
| `through(route LauncherRoute)` | Use the route to request a dump or end the program's tree before ending the transport. |

### LauncherRoute

How a run reaches the program of a child whose own process is only the transport to where the program runs (`wsl.exe` for a Linux
program under WSL): a command, `executable`, and its `arguments`. A run starts it with the verb `dump` or `end` as one more
argument when its deadline or `endTree()` asks the child for its dump (within `dumpGrace`) or ends its tree. The command does the
verb where the program runs and exits 0 once it is done, another code where it could not: no dump is then asked, no end is
complete, and the run's `endTree()` leaves `refused` where the code is 6, which says that the system refused the signal of a process
that still runs, and else `unconfirmed`, as where the command could not start or was ended at its bound. That `refused` names Windows' access denied (`os error 5`): the code carries no error of its own.
`Wsl.maxonRun` makes the route with the arguments of its launch.

A run with a route, and each run of the route's command, waits at its child's exit for the child's own process tree to end by
itself, up to 5 s, in place of `endsTreeAtExit`: the transport's tree holds the transport's own processes (`wsl.exe` starts
`wslhost.exe`, which ends once the distribution's session it served has), and a run that returned at the transport's exit would
leave them running. On Windows a process of the tree has ended once its own handle says so, as `ProcessHandle.hasEnded` reads it,
which comes after the process has left the job's count. What still runs at the bound is ended and named in the result's
`exitTreeEnd`, which is `ended` with no process for a tree that ended by itself.

| `LauncherRoute` member | Type | Description |
|------------------------|------|-------------|
| `executable` | `Executable` | The command that does the verb. |
| `arguments` | `StringArray` | Its arguments, before the verb. |
| `LauncherRoute.create(executable Executable, arguments StringArray)` | `LauncherRoute` | Takes both. |

### RunEndBinding

| `RunEndBinding` case | Meaning |
|---|---|
| `unbound` | No `RunEnd` controls this run. |
| `bound(runEnd RunEnd.handle)` | The service can end this run as its deadline would. |

### RunEnd

`RunEnd` is a service, the end of a run that its caller asks for, as Go's `context` is for `exec.CommandContext`.
`spawn RunEnd.create()` gives its owner, the cancel, which the scope that holds it ends with `stop()`, and its
`handle`. Wrap the handle in `RunEndBinding.bound(handle)` for `Configuration.runEnd`, `StreamingSubprocess.setRunEnd`
or the `runEnd` argument of `runChildFedAfterLine`. `end()`, sent from any green thread, ends the child of every run that holds the handle as its deadline would:
the child is asked for its dump where it has a `dumpGrace`, its whole process tree is ended and the run drains and closes
its ends of the pipes, even if a process outside the tree holds them. When this end wins, `run()` throws `timeout` or
`treeNotEnded` carrying what it collected up to each stream's limit (a `StreamingSubprocess`'s `wait` throws them too, and a fed child run reports
`ChildEnd.deadline`). The error carries the time the run took: `run()`'s duration, and for a `wait` the time that wait took,
where a `wait` deadline's carries its bound. It replies once the trees of the runs that took the handle before it are ended. A run
never waits on the service: it tells the service it holds the handle by a message that does
not reply, so a service's message or factory may run a child that holds one. A run whose message arrives after the end was asked
for has its child ended by the service as the message arrives; one that takes the handle of a service that has ended ends its
child itself as it starts; an end asked for after a run has given its result does nothing to it, so it does not reach the child
that the cancel of a run's coroutine (`p.cancel()`) left running. A message of a task's cancelled coroutine is refused where the
service is behind, which ends no child: the run then ends by the cancel, and `setRunEnd` throws. Where the caller's own `endTree()`
ended the tree first, the `wait` gives the exit that end made. The owner's `stop()` is the end too, and so is `cancel()`, the
kind to post when another service's end is the run's end (`stop.notifyStopped(RunEnd.cancelOf(runEnd))`). A test holds a program at a point with it:
the program says it has reached the point, by a file it writes, and the test asks for the end then, where a deadline counted
from the spawn would race the program.

| Member | Returns | Description |
|--------|---------|-------------|
| `RunEnd.create()` | `RunEnd` | The state of an end that nothing has asked for, which `spawn` starts. |
| `end()` | `bool` | A message: ends the child of every run that holds the handle as its deadline would, and every later run's as it arrives, and replies once the trees of the runs that took the handle before it are ended: `true` where this call asked for the end, `false` where it was asked for already. |
| `endAsked()` | `bool` | A message: whether `end()` has been asked, which tells a run that the `RunEnd` ended from one that its deadline ended, since both throw the same error. |
| `cancel()` | — | A message that does not reply: asks for the service's end, which is the end of its runs. |
| `RunEnd.cancelOf(runEnd)` | `PostedMessage` | The message that posts `cancel()` to the `RunEnd` of `runEnd`, which only the library's module can make: `stop.notifyStopped(RunEnd.cancelOf(runEnd))`. |


### Environment

```maxon
union Environment
	inherit
	inheritUpdating(overrides EnvMap)
	custom(vars EnvMap)
end 'Environment'
```

What environment the child sees.

| Environment | The child sees |
|-------------|----------------|
| `inherit` | This process's environment |
| `inheritUpdating(overrides)` | This process's environment with `overrides` applied |
| `custom(vars)` | Exactly `vars` |

`EnvMap` is `Map with String, String`. On Windows variable names compare as `Process.envNameKey` folds
them, ignoring case: an override replaces the inherited variable of any spelling and the child sees the
override's spelling, and a map that names one variable in two spellings makes the spawn throw
`SubprocessError.spawnFailed`. So does a name that is empty or holds a `=`, which ends a name, past its first byte: Windows
keeps each drive's working directory in a variable such as `=C:`. The variables a map gives a child, all of `custom`'s and those `inheritUpdating` adds,
are written in name order.

### InputSource

```maxon
union InputSource
	none
	inherit
	bytes(data String)
	file(path FilePath)
	hold
end 'InputSource'
```

What the child's standard input is.

| InputSource | The child's stdin |
|-------------|-------------------|
| `none` | Closed; reads see end of input immediately |
| `inherit` | This process's stdin; where that is the terminal, the child reads it ([The terminal](#the-terminal)) |
| `bytes(data)` | `data` whole, NUL bytes included, then end of input. A child that exits or closes its stdin before reading all of it ends the feed, and the run reports the child's own exit status |
| `file(path)` | The file's contents |
| `hold` | A pipe that stays open and silent until the child exits, so a read blocks |

### OutputDestination

```maxon
union OutputDestination
	discard
	inherit
	collect(limitBytes ByteLimit)
	file(path FilePath)
end 'OutputDestination'
```

Where the child's standard output or standard error goes.

| OutputDestination | The stream |
|-------------------|------------|
| `discard` | Dropped |
| `inherit` | Passed through to this process's stream |
| `collect(limitBytes)` | Collect up to and including `limitBytes` bytes. The first byte past the limit ends the run with [`outputTooLong`](#mxsubprocesserror). A limit of zero allows only an empty stream. |
| `file(path)` | Written to a file |

A run feeds `bytes` input while it drains the child's output, so a child that writes before it
reads still receives its whole input, and a deadline fires while input is still pending.

A child inherits only the three standard streams its own configuration gives it; the files this process
holds open and the pipes of other spawns in progress at the same moment stay with this process.

### MxCollectedOutput

What a run that collected its output gives. It has public fields and a factory.

| Field / method | Type | Description |
|----------------|------|-------------|
| `MxCollectedOutput.create(status TerminationStatus, stdout String, stderr String, pid Pid, durationMs DurationMs, usage ProcessUse, exitTreeEnd ExitTreeEnd)` | `MxCollectedOutput` | A result of the given parts. |
| `status` | `TerminationStatus` | How the child ended |
| `stdout`, `stderr` | `String` | Collected output (empty unless collected) |
| `pid` | `Pid` | The child's process id, for display: the run reaped the child by the time it returned, so the id may name another process and is never opened |
| `durationMs` | `DurationMs` | Wall time the run took |
| `usage` | `ProcessUse` | What the child used, as the reap that took it measured it: its processor time and its peak resident memory, each `unsupported` where the system gave none |
| `exitTreeEnd` | `ExitTreeEnd` | What the end of the tree at the child's exit did (`Configuration.endsTreeAtExit`, or the wait for the tree of a run with `launcherRoute` set to `through(route)`: [LauncherRoute](#launcherroute)) |
| `succeeded()` | `bool` | Exited with code 0 |

### TerminationStatus

```maxon
union TerminationStatus
	exited(code ExitInt)
	signalled(signal SignalNumber)
end 'TerminationStatus'
```

How a process ended, at every member that reports an end. On Linux and macOS a process that a signal ended is `signalled` with the
signal's number, which [`Signal.fromNumber`](#signal) names where it is one of the cases of `Signal`; every other end is `exited`
with the code. A Windows process is always `exited`: one that ended abnormally with its NTSTATUS for its code, and one that
`Signal.kill` ended with 1.

| Method | Returns | Description |
|--------|---------|-------------|
| `isSuccess()` | `bool` | True for `exited(0)`. |
| `exitedWith(code ExitInt)` | `bool` | True only for `exited(code)`. To read the code or signal number, `match` the status. |
| `description()` | `String` | `exited with 3`, or `ended by signal 9 (SIGKILL)`, with the signal's name where the host has one for its number. |

An interpolation of a status writes the name of its case alone, since it writes a union itself.

### ExitTreeEnd

```maxon
union ExitTreeEnd
	notAsked
	ended(left DescendantProcessArray)
	notEnded(left DescendantProcessArray, reason DescendantsEndError)
end 'ExitTreeEnd'
```

`notAsked` is a run that did not ask for the end, or whose deadline or `RunEnd` ended its tree first; `ended` names every process
of the tree that still ran when the child exited, each ended; `notEnded` names those it ended and why it could not end every one,
as `Process.endDescendants()` throws: `unlisted` where the host could not list the tree, `unfinished` where its bound
passed before it was done with none it found still running, and `survived(pid)` where one still ran five seconds after its kill.

### MxSubprocessError

```maxon
union MxSubprocessError implements Error
	executableNotFound(name String)
	foundRelativeToWorkingDirectory(name String, path String)
	spawnFailed(reason String)
	busy
	ioFailed(reason String)
	timeout(elapsedMs DurationMs, stdout String, stderr String)
	treeNotEnded(cause TreeEndCause, stdout String, stderr String, left TreeLeft)
	detachRefused(osError OsErrorCode)
	inputTooLarge
	outputTooLong(stream StdioStream, limitBytes ByteLimit, stdout String, stderr String)
	statusLost(stdout String, stderr String)
	outputHeld(streams HeldStreams, status TerminationStatus, stdout String, stderr String, exitTreeEnd ExitTreeEnd)
end 'MxSubprocessError'

enum HeldStreams
	stdout
	stderr
	both
end 'HeldStreams'
```

`executableNotFound` is thrown on every target when the executable does not exist: a bare name no search
finds, or an `Executable.path` naming a missing file. `spawnFailed` is any other refusal to start the child —
a `file` stream that cannot be opened and a `workingDirectory` that does not exist included, though either
fails with a not-found code; its reason carries the OS error number (`os error 5`), one of Windows' on every
system: `os error 193` is a file that is no program of the system, `os error 206` a name or arguments that are
too long, `os error 1921` links that lead back to themselves, and `os error 89` a system that starts no more
processes. A spawn whose pipe
cannot be made throws it with the error of the call that failed, `os error 4` when the process has too many
files open. On Linux a run whose reaper cannot be started (`/proc` not mounted, or `/proc/self/exe` not
executable) throws it too, with a reason that names `/proc/self/exe` and the error number, never as
`executableNotFound`.

`foundRelativeToWorkingDirectory` is thrown when a bare name is found only through the working directory, on every target that
starts a child ([Executable](#executable)). `name` is the name searched for and `path` the file found, and the reason names both
and what to write instead. The built-in `SubprocessError` has the case without the payload.

`busy` is thrown when the operating system refuses to start an executable because it is open for writing.
Windows and Linux refuse; macOS starts it. The refusal is a sharing violation (`os error 32`) on Windows and
`ETXTBSY` on Linux. A `file` stream or `workingDirectory` that is busy stays `spawnFailed`, as it does for a missing one.

A NUL byte in the program name or path, an argument, the working directory, an environment variable's name
or value, or a `file` stream's path throws `spawnFailed` before any child starts, with a reason naming that
operand.

`outputTooLong` names the first stream the run found past its limit (`StdioStream.stdout` or `StdioStream.stderr`)
and that limit in bytes. Its `stdout` and `stderr` are the prefixes kept, each cut at its own limit and empty for
a stream the run did not collect. A byte limit can split a UTF-8 character. The run ends a running child and its
tree as at a deadline. Even after the child exits, a byte past the limit still fails the run, including one
written by a process holding the pipe. If ending the tree fails, the run throws `treeNotEnded` with
`TreeEndCause.outputTooLong(stream, limitBytes)` and the same prefixes.

While the child runs, the first of a collection limit, a deadline, a cancellation and a [`RunEnd`](#runend)
to claim the run decides its outcome. If both streams exceed their limits, the first reader to claim the run
names the stream. A deadline after exit drains the pipes, and that last read can still reveal an excess.

`timeout` carries the output collected up to each stream's limit when the deadline killed the child, since that partial
text is usually the only evidence of why it hung. Both fields are empty when the layer that threw was not
collecting output, which is `StreamingSubprocess.wait`.

A deadline ends the child's whole process tree, and so does [`StreamingSubprocess.endTree()`](#streamingsubprocess).
What the tree is, and what holds it, is the host's. On Windows and Linux the tree is every process the child starts,
and every process they start, at any depth, whatever became of their parents: a process of the tree that starts one
with `runDetached()` makes it part of the tree, and it ends with it. On macOS the tree is the process groups the run
holds, and nothing else: a process that leaves its group is outside it. On every host a `runDetached()` that this
program makes belongs to none of its runs, and no run's end reaches it.

**The tree of every attached run ends when the program that started it ends, however it ends** (a hard kill
included), on every host, and no caller asks for it. A run that has finished or been released keeps its tree until
the program ends or the tree is empty. A process that must outlive the program that starts it is started with
[`runDetached()`](#mxsubprocess): only a `runDetached()` that the program itself makes outlives the program, and a
detach that a member of a run makes stays in the run's tree on Windows and Linux (on macOS it leaves the groups the run
holds, and is outside the tree).

- **Windows:** the child is created suspended inside a job of the program's own, which ends it if the program ends first, and
  runs only once it is inside the run's job object, so no instant passes in which it runs outside it. The
  job ends its members when its last handle closes, and only this program holds that handle, so the tree ends when the
  program ends however it dies. Nothing leaves the job, and a process that breaks away
  inside it (a fork of msys's `sh`) stays in it, so the tree is the job's members whether or not their parents still
  run. A run that finishes or is released while its tree still runs leaves its job to the program, which keeps it
  until the job has no active process. Windows 10 or later is needed; on an older system a start that runs a child
  stops the program with a message that says so.
- **Linux:** each run has a reaper, a process of the runtime that this program starts for the run and that starts the
  child, so the reaper is the child's parent: the child's `getppid`, its `/proc/<pid>/status` and `ps` name the
  reaper (`maxon-reaper`), not this program, and a run costs one process more. The child is in this program's process group,
  and the reaper leads a session of its own, so that no key of a terminal and no signal to that group ends or stops it before
  it has ended the tree. The reaper is a child subreaper, so
  every process the child starts is its descendant, and so is every one of theirs whose parent has exited. An end walks
  down from the reaper; each process it finds is opened by its start time and, where the system gives one, a pidfd, stopped, killed and waited for
  through that identity, so that a process which took a listed id is never signalled, and each is ended however it was
  started, a leader of a group or a session of its own included. The reaper of a run of this program is never an end's
  victim; the reaper of another program's run that an end reaches (a run made inside the tree, or one whose program has
  ended) is ended with the tree, and no end answers a reaper (`Process.endDescendants`, the frames of a test's exit
  gate), since whether one is still there when an end looks depends on when it saw its program end. The reaper
  watches this program, by its pidfd or where the system gives none by a socket that only this program holds the other end of: when this program ends, however it ends, the reaper ends the run's tree as an
  end does, then exits. It also exits once the run is released and nothing of its tree is left. A run's reaper is the program's own executable started
  again through `/proc/self/exe`, so a start throws `spawnFailed` where `/proc` is not mounted or that link cannot be
  executed, its reason naming `/proc/self/exe` and the error number, never `executableNotFound`; its first argument, the
  control byte 0x01 then `maxon-reaper`, is reserved: a program started with it that starts no child, or without both of the
  reaper's descriptors open, exits with 127 before `main`, with a message that names the reserved argument. On Linux and
  macOS every first argument that begins with the control byte 0x01 then `maxon-` is reserved: a program started with one
  that it does not serve exits with 127 in the same way, and one that begins with the control byte and anything else
  reaches `main`.
- **macOS:** each attached run has an anchor, which this program starts before the child: the anchor leads the run's
  process group, the child joins that group, so that the child never runs with no anchor to end its group, and a run's
  end reaches it. The tree is the live members of the process
  group the run holds, which its anchor holds for as long as it lives, so no signal reaches a process that took a freed
  id. When this program ends, however it ends, the anchor sees the end of its input, ends its group as a run's end
  does, and exits; it also exits on its own once the start has finished (where the child has the terminal, once the child has
  ended) and its group has no live member but itself. An anchor ignores every signal but those of its own faults, so that a
  child's `kill 0` leaves it to end the tree, and for a child that has the terminal it lends it and gives it back
  ([The terminal](#the-terminal)). An end
  that kills a member waits for the anchors of the member's own runs to exit, so that their trees have ended when the end
  returns. An anchor is the program's own
  executable started again, the file the program was started from however it has been renamed since, and never another
  file: where that file was replaced or deleted since the program started, every attached run fails as `spawnFailed`, with a
  reason that says so, until you start the program again, as you must after an upgrade that
  replaced its file while it ran. Where the program's file is written over in place while the program runs,
  macOS ends the anchor for its signature, so nothing else runs in its place, but the run goes on without an anchor, and its
  tree is then not ended with the program. An anchor is a process a run costs: its standard input is a pipe from the program and its output the
  null device, and it holds none of a run's pipes. It is ended with its group, and no end answers an anchor, this
  program's or another's (`Process.endDescendants`, the frames of a test's exit gate). Its first argument is reserved as
  the reaper's is on Linux (the control byte 0x01, then `maxon-anchor`), and a program started with it that starts no child,
  or that leads no group of its own or has no start pipe, exits with 127 and a message that names the reserved argument. An end
  opens each live member of the held group
  by its unique id, then stops, kills and waits for each by that identity, newest first, lists the group again and
  repeats until it lists no live member but its holders, within the bound of `Process.endDescendants()`, and reaps the child after the end. The
  look again is what reaches a child that a stopped member was forking: it is in neither a listing nor the group's kill
  while the kernel creates it, and its forking parent is listed until it is. The group is ended even when the child
  itself has already exited. **A process that leaves its group is outside the tree**,
  as macOS has no subreaper and no record of a tree that a process cannot leave by its own act: one that leads a group
  or a session of its own (`setsid`, `setpgid`, a `runDetached()` made inside the tree) is left running by every end,
  and no end reports it. The child of a run that a Maxon program of the tree makes is in the group of that run's anchor,
  which the tree's end does not hold: no end reports it, and that anchor ends it when its program ends, which an end that
  kills the program waits for.
  A stop that meets a process inside its exec is lost, and the process runs on in its new image until its kill, so the
  name an end reports for it (the frames of a test's exit gate) can be the image it was leaving.

When the tree cannot be fully ended (on Linux `/proc`
cannot be read or listed, or, where the run's reaper was ended from outside, a process of the tree never showed its stop,
which may have started one that its kill then sent out of the tree, on macOS the processes or a group cannot be listed,
a held group still lists a live member other than its holders, an
allocation fails, a process in the tree refuses its stop or kill, as one running as another user does, or a
killed process is still running five seconds later, as on macOS one whose exit is stuck on a terminal that holds output nothing
reads), the deadline throws `treeNotEnded`. The child itself is reaped by then, or, where it is what still runs, once it ends. Its
`cause` is `TreeEndCause.deadline(elapsedMs)`, and it
carries the output `timeout` carries on the same path and what is left of the tree ([TreeLeft](#treeleft)): `refused` where the
system refused the signal of a process that is still running, with its error (on Windows the access to end it; 5 for `EPERM` and
for access denied), `survived` where a process of the tree was seen to run on after the bound, and `unconfirmed` where neither is
so: the time for the end passed before it was done, the tree could not all be listed, or the run's reaper had ended. Its reason is the cause's and then the tree's, such as
`timed out after 5000ms, but part of the process tree ran on after its end`.

A start throws `treeNotEnded` too. On Linux and macOS a start (`MxSubprocess.run`, `Configuration.run()`, a spawn of
[`StreamingSubprocess`](#streamingsubprocess)) whose child ran but whose exit cannot be watched ends the
child's tree, as a deadline would, and fails: with `spawnFailed` where that end finished, and where it did not, with
`treeNotEnded` whose `cause` is `TreeEndCause.start`, since processes the child started may still run. It carries no
output, and its reason is such as
`the start failed after the child ran, but part of the process tree ran on after its end`.
On Linux that is also the answer of a start whose reaper was ended from outside and whose child had ended by then and was waited for
by another process. Where the child of such a start still runs, the start gives a run as any other, which has lost its status
([`statusLost`](#mxsubprocesserror)). A start throws `spawnFailed` only where the child never ran, or its tree was ended.

`detachRefused` is what `runDetached()` throws on Windows when the job this program runs in does not allow
breakaway. It carries the `GetLastError` code, and its reason says to run the program outside that job or allow
breakaway on it.

`outputHeld(streams, status, stdout, stderr, exitTreeEnd)` is what `MxSubprocess.run` and a `Configuration`'s `run()` throw for a run
whose deadline came after its child had exited, while a process other than it still held the write end of its `stdout`, its
`stderr` or both (`streams`; an error merged onto the output is the output's): a process it started in the background, or one
outside its tree that it handed the pipe. On Windows a process that `cmd` starts (`start`) inherits every handle `cmd` holds, so it
holds both outputs of the run whatever its own redirections say; a child that starts it through the library with its streams named
(`runDetached()` with `inherit`, `none` or `discard`) hands it only those. After the child's exit the run reads each stream to its end, as Go's `exec.Cmd.Wait`
waits for its copying goroutines, so a process that lets the pipe go before the deadline (a job that redirects its output once it
runs) causes no `outputHeld`. At the deadline the run takes what each pipe holds, up to each collection limit, then ends its tree.
The output includes the holder's bytes. `status` is the child's own and `exitTreeEnd` is what the end of its tree at the exit ended. Its reason names
the streams, says they are held, and gives the fix: wait for the process that holds the pipe before the child exits, or redirect
the output of a process that is meant to outlive it. A deadline before the child's exit, and a `RunEnd`, throw `timeout` or
`treeNotEnded` instead, held pipe or not, and a deadline after the exit whose end of the tree leaves part of it running throws
`treeNotEnded` with the collected prefixes. A process that outlives the end may be what holds the pipe. A streaming child's read of a held stream throws `StreamError.outputHeld` with the same
wording, for that stream alone, once `StreamingSubprocess.endAtDeadline()` has ended its run after the exit.
`HeldStreams.heldReason()` gives the wording.

At the child's exit the run also closes its end of the child's input and drops what it had not written, with no error, so a
process that holds the input's read end and never reads it does not hold the run. A later `writeStdin` or `writeStdinLine` of a
streaming child throws `ioFailed` (`the child's stdin is closed`).

A pipe that the system refuses is told. `MxSubprocess.run`, a `Configuration`'s `run()`, the built-in `Subprocess.run` and
`runChildFedAfterLine` throw `ioFailed` where the child exited 0 and a write of its input or a read of one of its outputs failed,
naming the stream and the system's error, an [`OsErrorCode`](#names-a-library-signature-asks-for) (`write to child stdin failed: os error 1117`,
`a read on the child's stdout failed: os error 1117` for an I/O error of a device; the built-in carries no reason). A child that did not succeed gives its own status. A child that stopped reading its input (`EPIPE`;
`ERROR_BROKEN_PIPE` or `ERROR_NO_DATA` on Windows) fails no run. A streaming child's caller is told of every failure of its own write:
`writeStdin` throws `ioFailed` with the system's error, or `write to child stdin failed: the child no longer reads its input` for a
child that stopped reading; a read of a stream that the system refused throws `StreamError.failed` naming the error.

`ioFailed(reason)` is also what `MxSubprocess.run`, a `Configuration`'s `run()`, `runChildFedAfterLine`, `StreamingSubprocess.wait`
and, with no reason, the built-in `Subprocess.run` throw when their coroutine is cancelled (`p.cancel()`) while they wait. A cancel
ends waits, never a process: a child that runs and what it started run on, whatever `endsTreeAtExit` says, and the child is reaped
once it exits. A run closes its ends of the child's pipes and drops the output it had read; a `StreamingSubprocess.wait` leaves the
child's streams as they are, and the child may be waited for again. The wait ends at once, or, where an end of the child's tree is in
progress (at its exit, at the deadline or by a [RunEnd](#runend)), once that end is made; a deadline or a `RunEnd` that has ended the
tree is the run's end, which throws `timeout` or `treeNotEnded`, and which `runChildFedAfterLine` gives as its report's `ending`. A
run made by a coroutine that is cancelled already starts its child and ends its wait the same way, unless the child has exited by
then and its output has ended. A cancelled run leaves its child to neither its deadline nor its `RunEnd`: a child that must not
outlive the run is ended by the `RunEnd`'s `end()` before the cancel or in place of it, and after the cancel by
`Process.endDescendants()`.

`statusLost(stdout, stderr)` is what `MxSubprocess.run` and `StreamingSubprocess.wait` throw for a
child that has ended with an exit status that this program cannot have, as where another process took it. A deadline that fires while the
child runs answers `timeout` or `treeNotEnded` wherever the status went. It carries the
output `run` collected; `wait` throws empty fields. Whether the status is available
depends on whether the child finished dying before the process holding it, such as a debugger's stub, let it go.
On Linux it is also the answer of a run whose reaper was ended from outside, at any moment, before it relayed the child's status
(the reaper's report of the child's exit comes first, so the answer never depends on timing). An end of that run's
tree then reaches only what descends from the child, and nothing says whether that is the whole tree: a process whose own
parent had ended may run on. So `endTree()`, and a deadline or a `RunEnd`, which throws `treeNotEnded`, say `TreeLeft.unconfirmed`. It is also the answer of a run whose deadline came after the child's exit while
the reaper, stopped from outside or starved of its processor, did not relay the status within 5 seconds more.

| Method | Returns | Description |
|--------|---------|-------------|
| `displayReason()` | `String` | Renders any case as one line, such as `timed out after 5000ms, and the kill was sent to the child's whole process tree`. |
| `timedOut()` | `bool` | True for `timeout`. |
| `deadlineFired()` | `bool` | True for `timeout` and for a `treeNotEnded` whose cause is a deadline, so a caller can test for either without a `match`. |

### TreeEndCause

```maxon
union TreeEndCause
	deadline(elapsedMs DurationMs)
	outputTooLong(stream StdioStream, limitBytes ByteLimit)
	start
end 'TreeEndCause'
```

`TreeEndCause` tells why the run tried to end the tree in `treeNotEnded`. A deadline passed after `elapsedMs`,
a collected stream exceeded its limit or the start failed after its child ran. A [`RunEnd`](#runend) counts as a
deadline with `elapsedMs` equal to the time the wait took. The error's `deadlineFired()` is true only for a deadline.
Its `timedOut()` is false for every cause.

| Method | Returns | Description |
|--------|---------|-------------|
| `displayReason()` | `String` | The opening of the error's reason, `timed out after <ms>ms`, `<stream> exceeded its collection limit of <limit> bytes` or `the start failed after the child ran`. |
| `deadlineFired()` | `bool` | True for `deadline`. |

### RunProcessError

```maxon
enum RunProcessError implements Error
	spawnFailed
	statusLost
	treeNotEnded
end 'RunProcessError'
```

The error the library-tier intrinsic `__Builtins.runProcess` throws: `spawnFailed` when its command names
nothing the host can start, `statusLost` when the child ended and its exit status is not to be had, and
`treeNotEnded` for a start that failed after its child ran and whose end of the child's tree did not finish, as a
start's `MxSubprocessError.treeNotEnded` (cause `start`).
A program starts processes through `Subprocess`, which reports its failures as `MxSubprocessError`.

### StreamingSubprocess

A child whose standard streams stay open as pipes the caller drives, for a long-lived worker that answers
request after request. A read or a wait parks the calling green thread, so its siblings keep running. A spawn that
fails on Linux or macOS after its child ran, where its end of the child's tree did not finish, throws `treeNotEnded` with the
cause `TreeEndCause.start` ([MxSubprocessError](#mxsubprocesserror)).

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `StreamingSubprocess.spawn(executable, arguments:)` | `StreamingSubprocess` | `MxSubprocessError` | Spawn in the parent's working directory. |
| `StreamingSubprocess.spawnWithCwd(executable, arguments:, workingDirectory WorkingDirectory)` | `StreamingSubprocess` | `MxSubprocessError` | With a working directory. |
| `StreamingSubprocess.spawnWithEnvironment(executable, arguments:, workingDirectory WorkingDirectory, environment Environment)` | `StreamingSubprocess` | `MxSubprocessError` | With a working directory and an environment. |
| `StreamingSubprocess.spawnTraceable(executable, arguments:, workingDirectory WorkingDirectory, environment Environment, traced bool, standardInput StreamingInput = StreamingInput.pipe, standardOutput StreamingOutput = StreamingOutput.pipe, standardError StreamingErrorOutput = StreamingErrorOutput.pipe, endsTreeAtExit bool = false, platformOptions PlatformOptions = PlatformOptions.defaults())` | `StreamingSubprocess` | `MxSubprocessError` | As `spawnWithEnvironment`, each standard stream a pipe unless the three stream parameters say otherwise (below). With `traced`, the child is created for a debugger, which this process becomes: on Windows it is the calling thread's debuggee, and on macOS its task is created suspended at its entry until a debugger takes it (`MachTask.attach`) and resumes it, and the child ends if this process ends before the resume, even when this process ignores SIGHUP; on Linux the calling thread traces the child (`ProcessTrace`, which answers that thread alone, so the caller pins to its machine first: `Scheduler.pinToMachine`) and the child stops at its `execve`, before its first instruction, a stop the tracer's next `wait` reports, and is killed if its tracer ends first; a start whose trace the kernel refuses throws `spawnFailed` naming `PTRACE_SEIZE`, and for a refusal of permission the host's refusal as `notAttachable()` words it. On Linux a `pollExit`, `waitExit` or `wait` of a child that this process traces, started so or attached to since (`ProcessTrace.seize`), takes the ends of its threads for the trace, whose next `wait` still reports them, so it sees the child exit though nobody waits for the trace. A thread that stands at an [`exitEvent`](#traceevent) which the trace has not reported yet is let end by a call on the thread that traces it, and by no other; one whose `exitEvent` the trace has reported holds the child's exit back until it is resumed. The three stream choices work on every host. `endsTreeAtExit` ends the child's whole process tree the moment a `wait`, a `poll` or `release` sees the child exit, as `Configuration.endsTreeAtExit` does, and `exitTreeEnd()` answers what it ended. `platformOptions` is [PlatformOptions](#platformoptions), as `Configuration` takes it: `windowsHideWindow` gives the child a console of its own, which the end of this program's console host cannot reach between the child's creation and its first instruction. |
| `processId()` | `Pid` | `MxSubprocessError` | The child's operating-system process id, for display and the host's tools: once the child has been reaped it may name another process, so it is not opened. Throws once the handle is released. |
| `openProcess()` | `ProcessHandle` | `ProcessError` | The child as a `ProcessHandle` of its own, the program's to close, which outlives `release()`: opened by the identity the child's own open kept as it started, so it names this child and no later process of its id; `identity()` of it is what another process opens the child by. Throws `notFound` once the child is released, and once a `wait` or a poll has taken the child's status, which lets go of it on every host (`wait`); one opened before then keeps the child's id its own. |
| `writeStdinLine(line String)` | — | `MxSubprocessError` | Write `line` and a newline, NUL bytes included. Throws `ioFailed` when the write fails, including a write to a child that has exited or closed its stdin; a write that the system refused names its error. |
| `writeStdin(text String)` | — | `MxSubprocessError` | Write `text` exactly as given, NUL bytes included, for a framed protocol. Throws as `writeStdinLine`. |
| `takeStdout()` | `ChildOutputReader` | `MxSubprocessError` | Take the child's stdout out as a [`StreamReader`](#stream), once: a second take throws `ioFailed`, and so does a take once the handle is released and a take of a stdout that is not a pipe (`the child's stdout is inherited`). The reader shares no data with the child, so a coroutine or a service can read it beside the child's owner. |
| `takeStderr()` | `ChildOutputReader` | `MxSubprocessError` | As `takeStdout()`, for the child's stderr, which throws `ioFailed` as well when it is not a pipe (`the child's stderr goes onto its stdout`, or `the child's stderr is inherited`). Reading stderr beside stdout keeps a child that writes a lot of it from blocking on a full pipe. |
| `pollExit()` | `ExitPoll` | — | Whether the child has ended, without blocking or killing it: `running`, `ended(status)`, or `reapedElsewhere` when it has ended and its exit status is not to be had ([`statusLost`](#mxsubprocesserror)). A poll that sees the end takes the status and reaps the child, as `wait` does. Whether a status is available depends on whether the child finished dying before the process holding it, such as a debugger's stub, let it go. A released handle answers `running`. |
| `streamHasEnded(stream StdioStream)` | `bool` | — | Whether a read of the child's `stdout` or `stderr` has found the end of that stream, answering at once. A read latches the end, so reading the stream through its reader moves this to `true`; a stream nothing reads stays `false`. A read that failed, a stream held at the run's deadline and a released handle answer `true`. |
| `outputHasEnded()` | `bool` | — | Whether reads have found the end of both `stdout` and `stderr`: `streamHasEnded` for each. |
| `closeStdin()` | — | — | Close the child's stdin so it sees end of input. Idempotent. |
| `wait(deadline WaitDeadline = WaitDeadline.none)` | `TerminationStatus` | `MxSubprocessError` | Park the calling green thread until the child exits, or until `deadline` passes ([WaitDeadline](#waitdeadline)): then it throws `timeout` and kills the child's whole process tree, or `treeNotEnded` when that tree cannot be fully ended or known to have ended. A deadline is held even where the child's status cannot be had: once the deadline has ended the tree, the wait takes the status if it is there and otherwise throws `timeout` (or `treeNotEnded`) at once. On Linux and macOS this is the case of a child whose tracer, such as a debugger in another process, has not collected its end, for which `hasEnded()` is true; on macOS also of one whose exit has begun and does not finish, such as one whose terminal holds output that nobody reads, for which `hasEnded()` is false. Such a wait takes no status and does not let go of the child: `waitExit` answers `stillRunning` at its deadline, `details()` and `openProcess()` still answer, and a later `wait` gives how the child ended once it can be had, then lets go of the child. `release()` lets go of it at any time, and the child's reaper reaps it when its status comes. A run with a deadline (`Subprocess.run`, `MxSubprocess.run`) throws `timeout` the same way and leaves the child to its reaper. A `RunEnd` that could not end the whole tree ends a wait beside it with `treeNotEnded`, and a later `wait` throws it too, or `timeout` once a later end has ended the tree; `pollExit()` gives the status once it can be had. `endAtDeadline()` ends a wait beside it as the wait's own deadline would. The wait that takes the child's status lets go of the child, as Go's `Process.Wait` does, on every host: once it returns `details()` and `openProcess()` throw `notFound`, `hasEnded()` is true, `waitExit` and another `wait` give its end again, and the run holds no handle of the child and has left no status of it untaken. On Linux and macOS the child is reaped, so `Process.open` of its id finds no process. On Windows every handle the run held to it is closed, and the process goes when the last handle any process holds to it closes, so `Process.open` of its id may still open the ended child for a while, and never another process: an id is not reused while a handle to it is open, and an `openProcess()` taken before the wait keeps the id the child's. The end of its tree after the wait still reaches every process the tree holds. On Linux the answer may come later than the deadline where the child had exited by then: the wait gives the run's `maxon-reaper` up to 5 seconds to report the child's status, and up to 5 more to reap the child, which only a reaper that is stopped from outside or starved of its processor uses up. A child whose exit status is not to be had throws `statusLost`, and a failed wait `ioFailed`, as does one whose coroutine is cancelled while it waits: the child runs on, and may be waited for again. Both deadline errors carry empty output fields — a streaming child's bytes belong to the caller reading the streams. |
| `exitTreeEnd()` | `ExitTreeEnd` | `MxSubprocessError` | What the end of the child's tree at its exit did (`spawnTraceable`'s `endsTreeAtExit`, or the wait for the tree of a child given a launcher route: [LauncherRoute](#launcherroute); [ExitTreeEnd](#exittreeend)), once a `wait` or a `poll` has seen the exit: `notAsked` before then, for a child that did not ask for it, and where a deadline, `endTree()` or `RunEnd` ended the tree first. |
| `endTree()` | `TreeEnd` | — | Ends the child's whole process tree at once, the kill a `wait` deadline sends but with no wait to expire, and returns once every process it killed has ended, waiting at most five seconds for them. The child may already have exited: what it left running is the tree: on Windows and Linux every process the child started and theirs at any depth, whatever became of their parents, and on macOS the process groups the run holds, as [MxSubprocessError](#mxsubprocesserror) states for each host. The answer is `ended` when the tree is gone, and otherwise `left` with what is left ([TreeLeft](#treeleft)): `survived` when a process of the tree was seen to run on after those five seconds, `refused(osError)` when part of the tree runs because the system refused a signal of the end, and `unconfirmed(reason)` when nothing can say that the tree has ended: the time for the end passed before it was done, its processes could not all be listed, the kill was refused and no wait saw the child end within those five seconds, the handle is released, or, on Linux, the run's reaper was ended from outside before it: such an end ends the child and what descends from it, and a process of the tree whose parent had ended may run on. An end that left part of the tree running may be asked for again: it ends what is left, within a bound of its own, and its answer takes the place of the earlier one. A tree that has ended is ended once. |
| `endAtDeadline()` | `TreeEnd` | — | Ends the child's run as a deadline the caller keeps ends it: the whole tree, as `endTree()` ends it, and each output stream with what its pipe holds, so a read parked on it returns. Where the child had exited by then, a stream whose pipe a process other than the child still held is held: its read gives what the pipe held and then throws `StreamError.outputHeld`; otherwise every stream reads to its end. Answers what `endTree()` answers. A read parks until its pipe ends or its run does, which this, `endTree()`, a `RunEnd`, a `wait` deadline and `release()` make; the child's exit alone ends no read. |
| `setDumpGrace(grace WaitDeadline)` | — | — | Give the child the dump grace of `Configuration.dumpGrace`: from then on a `wait` deadline and `endTree()` first ask the child for the dump of its runtime's state and wait up to the grace for it to exit, so its dump reaches the standard error the caller reads. `none` asks for no dump. Nothing after `release()`. |
| `setLauncherRoute(route LauncherReach)` | — | `MxSubprocessError` | `through(route)` sends dump and end requests through the launcher before ending the transport. Throws what starting the route's command would for a missing program name or a NUL. `direct` removes the route and lets `endsTreeAtExit` govern the child's exit. The call waits for any end of the tree in progress. Does nothing after `release()`. |
| `setRunEnd(mutates self, runEnd RunEndBinding)` | — | `MxSubprocessError` | `unbound` removes the binding. `bound(handle)` binds the run to that [`RunEnd`](#runend). Its `end()` ends the child's tree as a `wait` deadline would, whether or not a `wait` is parked, at once where it was asked for already, and a `wait` that gives the child's exit after it throws what that deadline throws. Nothing after `release()`. Throws `ioFailed` where a task's coroutine is cancelled and a `RunEnd` is behind on its messages: the child runs on, and the `RunEnd` of `runEnd` does not end it; the one the child had may hold it still. |
| `usage()` | `ProcessUse` | — | What the child used, as the reap that took it measured it: its processor time, its peak resident memory and, on Windows, the most memory it had committed. It is known once `wait` or `pollExit` has taken the child's status; every figure is `unsupported` before that, after `release()`, where the system gives none, and for a child whose status nothing takes. |
| `details()` | `ProcessDetails` | `ProcessError` | What the host says of the child now, as `ProcessHandle.details` does of any process. Throws `notFound` once the child is released, and once a `wait` or a poll has taken its status, which lets go of it (`wait`). |
| `hasEnded()` | `bool` | `ProcessError` | Whether the child has ended, as `ProcessHandle.hasEnded` answers for any process: true once it has, whether or not it has been waited for. It reaps nothing and kills nothing. Throws `notFound` once the child is released. |
| `waitExit(deadline WaitDeadline = WaitDeadline.none)` | `ProcessWait` | `ProcessError` | Parks the calling green thread until the child has ended or `deadline` has passed, as `ProcessHandle.waitExit` does of any process, with these differences: the status of an ended child is had on every host, the one `wait` gives (`unsupported` only where it is lost, [`statusLost`](#mxsubprocesserror)), the child is reaped, and a deadline kills nothing and is at least 1 ms. Throws `notFound` once the child is released. A traced child's status is its tracer's to free. Where the tracer is another process, or a thread of the child stands at a stop on its way out that is the tracer's to end (see `spawnTraceable`), the wait answers `stillRunning` at its deadline although `hasEnded()` may be true, and `pollExit` sees no exit; a `wait` sees none either, and its deadline throws `timeout` or `treeNotEnded` (see `wait`). |
| `notifyExit(message PostedMessage)` | `ExitWatch` | `ProcessError` | Arms `message` to be posted to its service once the child has ended, as `ProcessHandle.notifyExit` does of any process, which it shares the cost and the watch of (one parked green thread of the runtime for each armed watch). The child is left for `wait` or `pollExit` to reap, and a watch armed after either has taken its status is posted at once. `release()` drops a watch that is armed while the child runs, its message never handled. Throws `notFound` once the child is released; the message is dropped then. |
| `kill()` | — | `ProcessError` | Ends the child alone, as `ProcessHandle.kill` ends any process; `endTree()` ends its whole tree. The child is left for `wait` or `pollExit` to reap. Throws `notFound` once the child is released, and for a child that has ended, waited for or not. |
| `signal(signal Signal)` | — | `ProcessError` | Sends a signal to the child, as `ProcessHandle.signal` sends one to any process: a signal that ends a POSIX child makes its status `signalled` with the signal's number ([TerminationStatus](#terminationstatus)). Throws `notFound` once the child is released. |
| `release()` | — | — | Free the OS handle. Idempotent. Forgetting it leaks the handle and a process slot. A reader taken from the child throws `StreamError.closed` afterwards. |
| `released` | field | — | Whether the handle has been released. |

```maxon
function main() returns ExitCode
	var args = StringArray.create(0)
	args.push("--version")
	var child = try StreamingSubprocess.spawn(Executable.name("git"), arguments: args) otherwise (e) 'spawn'
		print("{e.displayReason()}\n")
		return 1
	end 'spawn'
	var output = try child.takeStdout() otherwise return 1
	let read = try output.readLine() otherwise return 1
	let line = match read 'read'
		line(text) gives text.clone()
		ended gives ""
	end 'read'
	let status = try child.wait() otherwise (e) 'wait'
		print("{e.displayReason()}\n")
		return 1
	end 'wait'
	let state = match child.pollExit() 'poll'
		running gives "running"
		reapedElsewhere gives "reaped elsewhere"
		ended(again) gives again.description()
	end 'poll'
	child.release()
	print("{line.startsWith("git version")} {status.isSuccess()} {state}\n")
	return 0
end 'main'
```

With `git` on `PATH`, it prints `true true exited with 0`. `TreeEnd.displayReason()` renders what `endTree()` answers as one line for a
diagnostic ([TreeEnd](#treeend)).

What a streaming child's standard streams are is chosen by the last three parameters of `spawnTraceable`, each defaulting to `pipe`:

| Parameter | Type | Cases |
|-----------|------|-------|
| `standardInput` | `StreamingInput` | `pipe`: a pipe the caller writes with `writeStdin` and closes with `closeStdin`. `none`: the null device, whose first read sees end of input. `inherit`: this process's own standard input. A write to an input that is not a pipe throws `ioFailed`. |
| `standardOutput` | `StreamingOutput` | `pipe`: a pipe the caller reads. `inherit`: this process's own standard output. |
| `standardError` | `StreamingErrorOutput` | `pipe`: a pipe the caller reads. `ontoOutput`: a duplicate of the child's standard output, so the two arrive in the order written. `inherit`: this process's own standard error. |

A stream that is not a pipe reads as at its end, and `takeStdout` or `takeStderr` of it throws `ioFailed` naming where it goes.

A read through a reader parks until bytes or the end of the stream arrive. An owner that must stay
responsive hands each reader to a service of its own, one per stream, and `awaitAny`s over `async` calls
awaiting the services' reads beside a timer coroutine; a deadline then ends the child's process tree, which
ends its streams and the reads parked on them.

### ExitPoll

```maxon
union ExitPoll
	running
	reapedElsewhere
	ended(status TerminationStatus)
end 'ExitPoll'
```

What `StreamingSubprocess.pollExit()` found: the child is still running, it has ended and its status is lost, or how it ended
([TerminationStatus](#terminationstatus)).

| Method | Returns | Description |
|--------|---------|-------------|
| `childIsKnownGone()` | `bool` | True for `ended` alone: a `reapedElsewhere` child may still be running. |

### StdioStream

```maxon
enum StdioStream
	stdout
	stderr
end 'StdioStream'
```

One of a streaming child's two output streams.

### StreamingInput

```maxon
enum StreamingInput
	pipe
	none
	inherit
end 'StreamingInput'
```

What a streaming child's standard input is: a pipe the caller writes, none (the null device, whose first read sees end of input),
or this process's own, which the child reads where it is the terminal ([The terminal](#the-terminal)).

### StreamingOutput

```maxon
enum StreamingOutput
	pipe
	inherit
end 'StreamingOutput'
```

What a streaming child's standard output is: a pipe the caller reads, or this process's own.

### StreamingErrorOutput

```maxon
enum StreamingErrorOutput
	pipe
	ontoOutput
	inherit
end 'StreamingErrorOutput'
```

What a streaming child's standard error is: a pipe the caller reads, a duplicate of its standard output (one handle, so the order
the two were written in is kept), or this process's own.

### ChildOutput

One of a streaming child's output pipes as a byte source, which `takeStdout()` and `takeStderr()` wrap in a `ChildOutputReader`.

| `ChildOutput` member | Returns | Throws | Description |
|----------------------|---------|--------|-------------|
| `readSome(most ReadCapacity)` | `ByteArray` | `StreamError` | Up to `most` bytes that the pipe holds, parking until some arrive, the stream ends or the run ends; an empty array is the end of the stream. The child's exit alone ends no read: a process other than the child that holds the pipe keeps it open, as Go's copying goroutines wait for it. Throws `failed` when the read failed, naming the system's error, or answered nothing with the stream still open, `outputHeld` once the run ended after the child's exit (`StreamingSubprocess.endAtDeadline`) while a process other than it held the pipe (the bytes the pipe held come first), and `closed` once the child is released. |

### ChildOutputReader

`StreamReader with ChildOutput`: the reader of a streaming child's output pipe, which `StreamingSubprocess.takeStdout()` and `takeStderr()` give ([Stream](#stream)).

### ChildPump

`ChildPump.of(child, lineCap: LineCap = StreamMessageCap)` reads a streaming child's piped streams a line at a time, and a stream that is not a pipe is not read: it makes no event, not even `closed`. A line longer than `lineCap` is handed out as `said` pieces of at most `lineCap` bytes, each cut at a UTF-8 character boundary (the bytes of a character the cut passes through start the next piece), and the stream is read on, so a child that writes one never blocks on a full pipe. A sink therefore hears such a line through `heard`; no `broke` event reports it. The reads run beside the program, so `silent` says that no line has arrived yet, not that the child has written none.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `ChildPump.of(child StreamingSubprocess, lineCap LineCap = StreamMessageCap)` | `ChildPump` | `MxSubprocessError` | Takes the child's piped streams and starts a read of each. Throws what `takeStdout()` and `takeStderr()` throw. |
| `poll()` | `PumpEvent` | — | The event that has already arrived, without waiting: `silent` when none has, `exhausted` once the end of every stream has been given. |
| `next(waitMs DurationMs = DefaultPumpWaitMs)` | `PumpEvent` | — | As `poll()`, then waits up to `waitMs` for an event when none had arrived (0 waits for none), and answers `silent` when none comes. |
| `nextWithin(waitMs DurationMs, started InstantMs, deadlineMs DurationMs)` | `PumpEvent` | — | As `next(waitMs)`, with the wait cut to the time left of `deadlineMs` counted from `started`. |
| `stop()` | — | — | Consumes the pump and cancels every read that is parked on the child's streams, whether or not they have ended. |
| `release(child StreamingSubprocess)` | — | — | Consumes the pump, as `stop()`, and releases the child. |
| `drainAndRelease(child StreamingSubprocess, into Sink)` | — | — | Delivers every event to `into` until every stream has ended, with no bound but the child's exit, then releases the pump and the child. |

### PumpEvent

```maxon
union PumpEvent
	said(stream StdioStream, text String)
	closed(stream StdioStream)
	broke(stream StdioStream, reason String)
	held(stream StdioStream)
	silent
	exhausted
end 'PumpEvent'
```

What a `ChildPump` found: a line, or a piece of one past the cap, of `stream` (`said`); the end of `stream` (`closed`); a read of
`stream` that failed, with the reason (`broke`); a `stream` that a process other than the child held when the run ended after the child's exit (`held`); nothing yet (`silent`); or the end of every stream (`exhausted`).

| Method | Returns | Description |
|--------|---------|-------------|
| `deliverTo(sink Sink)` | — | Hands `said` to the sink's `heard`, `broke` to its `broken` and `held` to its `held`; every other event is not delivered. `Sink` is any type that implements [`ChildLineSink`](#childlinesink). |

### ChildLineSink

What hears a pump's lines.

| Requirement | Description |
|-------------|-------------|
| `heard(stream StdioStream, text String)` | A line, or a piece of one, that `stream` gave. |
| `broken(stream StdioStream, reason String)` | A read of `stream` that failed. |
| `held(stream StdioStream)` | A read of `stream` that found it held by a process other than the child when the run ended after the child's exit (`endAtDeadline`). |

### CappedRetention

The text of a line stream kept within a byte cap, so that both how it began and how it ended are kept, such as a
program's error output and the report of its panic. While the lines and their newlines fit the cap, all of them are
kept. Once they do not, the first lines are kept in a quarter of the cap and the last lines in the rest, and `take()`
says `(<n> lines omitted)` between them, `<n>` being the whole lines left out. Each end holds whole lines, but for a line
longer than that end, which is cut there between two characters and is not counted in `<n>`, so `<n>` is 0 where no other
line is left out. The line that counts them is beyond the cap.

| Member | Returns | Description |
|--------|---------|-------------|
| `CappedRetention.create(capBytes Count)` | `CappedRetention` | An empty retention that holds at most `capBytes` bytes. |
| `keep(line String)` | — | Adds `line` and a newline. |
| `keepPart(part ByteArray)` | — | Adds a piece of a line whose rest is still to come, by `keepPart` again or by the `keep` that ends the line. The pieces may be cut anywhere, within a character too. |
| `take()` | `String` | The text kept since the last `take()`, with the line `(<n> lines omitted)`, or `(part of a line omitted)`, where any of it is left out, and the retention is empty again. |

### WaitRefusal

```maxon
union WaitRefusal
	treeNotEnded(left TreeLeft)
	ioFailed(reason String)
end 'WaitRefusal'
```

Why a wait on the child failed: the end of its process tree left part of it ([TreeLeft](#treeleft)), or the wait's I/O failed.

| Method | Returns | Description |
|--------|---------|-------------|
| `displayReason()` | `String` | The refusal as one line. |

### ChildEnd

```maxon
union ChildEnd
	ended(status TerminationStatus)
	reapedElsewhere
	deadline(tree TreeEnd)
	waitFailed(refusal WaitRefusal)
end 'ChildEnd'
```

How a fed run's child ended: with its [status](#terminationstatus), with its status lost ([`statusLost`](#mxsubprocesserror)), at the run's deadline (also where a
`RunEnd` ended the run), with `tree` the answer of the end of the child's tree that ended it, or with a wait that failed.

### ChildRunReport

What `runChildFedAfterLine` gives of a run.

| `ChildRunReport` member | Type | Description |
|-------------------------|------|-------------|
| `ending` | `ChildEnd` | How the child ended. |
| `stdout`, `stderr` | `String` | The lines each stream gave, each ended by a newline. |
| `elapsedMs` | `DurationMs` | How long the run took. |
| `exitTreeEnd` | `ExitTreeEnd` | What the end of the tree at the child's exit did ([MxCollectedOutput](#mxcollectedoutput)). |
| `ChildRunReport.create(ending ChildEnd, stdout String, stderr String, elapsedMs DurationMs, exitTreeEnd ExitTreeEnd = ExitTreeEnd.notAsked)` | `ChildRunReport` | A report of the given parts. |

### FedChildOutcome

```maxon
union FedChildOutcome
	ran(report ChildRunReport)
	outputHeld(streams HeldStreams, report ChildRunReport)
end 'FedChildOutcome'
```

What `runChildFedAfterLine` gives: the report of a run that ended (`ran`), or of one whose deadline came after its child had
exited, while a process other than it still held `streams` (`outputHeld`;
the report holds every byte read, the holder's included). A run that ended at a deadline before the child's exit, at one after it
whose end of the tree left part of it running, at a `RunEnd` or on a wait that failed is `ran` whether or not a process holds the
output.

| Function | Returns | Throws | Description |
|----------|---------|--------|-------------|
| `runChildFedAfterLine(exe Executable, argv StringArray, workingDirectory WorkingDirectory, environment Environment, deadlineMs WaitDeadlineMs, anchor String, feed String, dumpGrace WaitDeadline = WaitDeadline.none, runEnd RunEndBinding = RunEndBinding.unbound, endsTreeAtExit bool = false, launcherRoute LauncherReach = LauncherReach.direct)` | `FedChildOutcome` | `MxSubprocessError` | Runs a child, reads its lines, writes `feed` and a newline to its stdin once a line of its stdout is `anchor`, and ends the run at the child's exit, at `deadlineMs`, or where a `RunEnd` ends it (where `runEnd` holds one). All the child wrote is read once it has exited; a process other than the child that still holds a pipe of its output then fails the run as `FedChildOutcome.outputHeld`, and a deadline, a failed wait or an exit taken elsewhere ends the run without it. `dumpGrace`, `launcherRoute` and `endsTreeAtExit` are those of `Configuration`. Throws what `setRunEnd` throws, `ioFailed` where the child exited 0 and the system refused a write of its input or a read of one of its outputs, and `ioFailed` where its coroutine is cancelled while it waits; the child then runs on. |

### HeldStreams

```maxon
enum HeldStreams
	stdout
	stderr
	both
end 'HeldStreams'
```

The output streams of a child that a process other than it held at its exit (`MxSubprocessError.outputHeld`).

| Method | Returns | Description |
|--------|---------|-------------|
| `heldReason()` | `String` | The wording of a held stream: it names the streams, says they are held, and gives the fix. `MxSubprocessError.outputHeld` and a streaming read's `StreamError.outputHeld` share it. |
| `with(stream StdioStream)` | `HeldStreams` | The streams held once the held ones of `self` are joined by `stream`. |
| `HeldStreams.ofStream(which StdioStream)` | `HeldStreams` | The streams that a streaming child's read of `which` found held. |

## SharedMemory

A `SharedSegment` is a noncopyable, named block of memory that several processes map at once: one publishes it under a
name, another adopts the same name and sees the same bytes. Available on `x64-windows` (Win32 section
objects), `arm64-macos` (`shm_open` and `mmap`) and both Linux targets (a `/dev/shm` file and `mmap`);
refused at compile time elsewhere.

### SharedSegment

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `SharedSegment.create(name String, bytes SegmentByteCount)` | `SharedSegment` | `SharedMemoryError` | Publish a section of `bytes` bytes under `name` and map it, adopting one already published under that name. |
| `SharedSegment.publish(name String, bytes SegmentByteCount)` | `SharedSegment` | `SharedMemoryError` | Publish a NEW section of `bytes` bytes under `name` and map it; a name already published is refused with `createFailed`. |
| `SharedSegment.withdraw(name String)` | — | `SharedMemoryError` | Remove `name`, so that a `publish` of it is a fresh section: for a name that a publisher that ended without its drop left behind, which a POSIX system keeps (`publish` of it is `createFailed`). Nothing on Windows, where a section goes with its last handle. Call it only for a name no live process publishes; an invalid name is `invalidName`, as for `publish`. |
| `segmentName()` | `borrowed String` | — | The name another process maps it by. |
| `readWord(offset SegmentOffset)` | `SegmentWord` | `SharedMemoryError` | The 64-bit word `offset` bytes in. |
| `writeWord(offset SegmentOffset, value SegmentWord)` | — | `SharedMemoryError` | Write a 64-bit word `offset` bytes in. |
| `copyOut(offset SegmentOffset, byteCount SegmentByteCount)` | `ByteArray` | `SharedMemoryError` | An independent copy of a byte range. |

`readWord` is an acquire load and `writeWord` a release store, so a word is how one process announces
bytes to another: once `readWord` returns a value another process wrote with `writeWord`, every write that
process made before it is visible, including a range read afterwards with `copyOut`.

Offsets are in bytes, not words. Every access is checked against the section's size: a word (8 bytes) or a
`copyOut` range (`offset + byteCount`) that would reach past the end throws `SharedMemoryError.outOfBounds`
and touches nothing.

**`create` adopts a name that is already published**, keeping the size that section already has; on every
target one smaller than `bytes` is refused with `SharedMemoryError.createFailed`. Two processes creating one
name at once both succeed, one publishing and one adopting. On Linux and macOS a section whose publisher exited
without its drop running is still published, and `create` adopts it. **`publish` only publishes**: a caller that needs
a fresh section gets one, or `createFailed` when the name is taken. **Dropping a segment withdraws the name only when this
segment published it**: an adopter's drop leaves the name published for as long as the publisher holds it.

| Type | Definition |
|------|------------|
| `SegmentByteCount` | `int(1 to u32.max)` — never zero |
| `SegmentOffset` | `int(0 to u32.max)` |
| `SegmentWord` | `int(i64.min to i64.max)` |

### SharedMemoryError

```maxon
union SharedMemoryError implements Error
	createFailed
	mapFailed
	invalidName
	outOfBounds
end 'SharedMemoryError'
```

`createFailed`: the name is published by a section smaller than `bytes` (`create`) or is published at all
(`publish`), or the host refuses the name or the size.
`invalidName`: the name is empty, longer than 31 bytes, or holds a `/`, a `\` or a NUL byte. The rule is the
same on every target (31 bytes is macOS's limit), so a name that works on one host works on all of them.
`mapFailed`: no address space for the view. `outOfBounds`: a `readWord`, `writeWord` or `copyOut` would
reach past the end of the section.

### Lifetime

A segment has no `close()`: its drop unmaps the view, closes the handle and, for the segment that published the name,
withdraws it, so the section goes when its last owner does. End the owner's scope, or pass the segment to a function that
consumes it, to release it sooner. A section stays alive while any view of it is mapped, and on Linux and macOS the name
outlives a process whose drop did not run until it is withdrawn or the machine restarts.

```maxon
function main() returns ExitCode
	var segment = try SharedSegment.create("docs-demo-segment", bytes: 4096) otherwise (e) 'failed'
		print("no segment: {e}\n")
		return 1
	end 'failed'
	try segment.writeWord(8, value: 42) otherwise return 2
	let word = try segment.readWord(8) otherwise return 2
	let copied = try segment.copyOut(8, byteCount: 8) otherwise return 2
	print("{segment.segmentName()} {word} {copied.count()}\n")
	return 0
end 'main'
```

```stdout
docs-demo-segment 42 8
```

## Pid Space

A process id names a process only in the pid space that gave it, and processes of several spaces can share a directory (Windows
and WSL in one checkout, containers on one mount). These functions make every name a process leaves where another process may
meet it, `<prefix><space>-<pid>` with an optional `-<tail>`: `<space>` is twelve hexadecimal digits of the SHA-256 of the
host's system and `Process.namespace()`, and `<pid>` the id as [`Process.idForName`](#process) writes it, ten digits,
zero-filled. A process removes such a name only where its space is the process's own and no process runs under its id; a process
whose `Process.namespace()` is empty removes none.
They also replace a file whole: a reader, or a program that runs the file, meets the old file or the new one, never half of
either.

| Function | Returns | Throws | Description |
|----------|---------|--------|-------------|
| `ownEntryAfterSweep(parent FilePath, prefix String, mutates problems StringArray, tail OwnEntryTail = OwnEntryTail.untailed, removal EndedRemoval = ...)` | `FilePath` | — | The path of this process's entry of `prefix` in `parent`, with `-<text>` added for `tailed(text)`. It first removes, with `removal` (by default `Directory.removeTree`), every entry of `prefix` there, with or without a tail, whose process of this pid space has ended, and adds a sentence to `problems` for each it could not remove and where `parent` cannot be listed. It makes nothing and never waits on a process. |
| `ownEntryName(prefix String, tail String)` | `String` | — | The name of this process's entry of `prefix` ended by `-` and `tail`, `<prefix><space>-<pid>-<tail>`, for an entry that stays after its process ends and that no sweep of `prefix` removes, as a cache's segment. |
| `entryNameOf(prefix String, pid Pid)` | `String` | — | The name of the entry of `prefix` that process `pid` of this pid space makes, `<prefix><space>-<pid>`, with no tail: what a process looks for, or plants, under the id of another one, a child or an ended one. |
| `entryTail(name String, prefix String)` | `String` | `EntryNameError` | The tail of `<prefix><space>-<pid>-<tail>` in any pid space. Throws `untailed` if the entry lacks a tail and `otherPrefix` if the name is no entry of `prefix`. |
| `ownerHasEnded(name String, prefix String)` | `bool` | — | Whether the process of this pid space that made `name`, an entry of `prefix` with or without a tail, has ended: false for an entry of another space, or one named otherwise, whose end this process cannot judge. |
| `ownerState(name String, prefix String)` | `OwnerState` | — | What this process knows of the process that made `name`, an entry of `prefix` with or without a tail: `unjudged` for an entry of another space, or one named otherwise, which `ownerHasEnded` does not tell apart from one whose process runs. |
| `sweepEndedEntries(parent FilePath, mutates problems StringArray, removal EndedRemoval = ...)` | — | — | Removes, with `removal`, every entry of `parent`, under whatever prefix, that names a process of this pid space which has ended, and adds a sentence to `problems` for each it could not remove and where `parent` cannot be listed. It is for a parent that ended processes of its own, in a directory none of whose entries is to outlive the process it names. |
| `segmentName(serial SegmentSerial)` | `String` | — | The name of this process's shared-memory segment of `serial`, `md<space>-<pid>-<serial>`, at most 31 bytes, for `SharedSegment.publish`. |
| `besideOf(target FilePath, sweep BesideSweep)` | `Beside` | — | This process's files beside `target`, each in its directory and named `maxon.tmp-<space>-<pid>-<role>-<nanoseconds>-<tag>`, where `<tag>` is a digest of the target's name. With `BesideSweep.byWriter` it first lists the target's directory once and removes the files beside `target` that ended processes of this space left, all but an `aside` while no file is at `target` ([`BesideSweep`](#besidesweep)). |
| `endedBesideFiles(paths StringArray)` | `StringArray` | — | The paths among `paths`, in their order, of files beside a target whose process, of this pid space, has ended, all but an `aside` while no file is at its target ([`BesideSweep`](#besidesweep)): what the owner of a directory whose writers say `BesideSweep.byDirectoryOwner` removes. |
| `namesBesideFile(path String)` | `bool` | — | Whether `path` names a file beside a target, made by `besideOf` in a process of any pid space. |
| `replaceWhole(path FilePath, bytes ByteArray, mode FilePermission, sweep BesideSweep)` | — | `ReplaceError` | Write `bytes` to a new file beside `path` and rename it over `path`. If the system refuses the rename, as Windows can for a running executable, the old file may move aside first. Readers can find `path` absent during that move. If restoring the old file fails, `stranded` names it. A name beside `path` that is taken, for the new file or for the old one, is followed by another, up to 10,000 names. Use `File.replace` for atomic visibility. |
| `copyWhole(from FilePath, to FilePath, mode FilePermission, sweep BesideSweep)` | — | `CopyError` | Read `from` and replace `to` with its bytes as `replaceWhole` does. |
| `writeNewFile(path FilePath, bytes ByteArray, mode FilePermission)` | — | `ReplaceError` | Create `path` exclusively and write `bytes`. An existing path stays intact. A failed write removes the new file or reports `unwritten(FileWriteError.partialFileLeft)` if cleanup fails. |
| `renameInto(from FilePath, to FilePath, aside FilePath, keepsEarlier bool, pausing BusyPauser = sleepsFor)` | `Displaced` | `ReplaceError` | Rename the new file at `from` to `to`. With `keepsEarlier` a file at `to`, or a symbolic link there that names no directory, one whose target is gone among them, is first renamed to `aside`, so the caller can put it back; otherwise the new file is renamed over it, and only where the system refuses that is the file at `to` moved to `aside` first. A move aside overwrites nothing: it first claims `aside` by an exclusive create, and a file already there is `unmovedAside(alreadyExists)`. A refused rename after a move aside restores the file, and never over a file that another writer has put at `to` since; where the restore fails or meets such a file, it reports `stranded`. A file system with neither an exclusive rename nor hard links has only a plain rename for the restore, which may replace such a file. Where the file at `to` has gone by the time it would be moved aside, as another writer's move aside takes it, the rename in is tried once more, and its refusal is the answer. A directory at `to` is never moved. A rename that the system refuses as `busy`, a file that another program holds for a moment, is asked again as `renameWhileBusy` asks, each pause passed by `pausing`: only that one call, so a file moved aside is never moved twice and the step that was refused is the one reported. Any other refusal, a running executable at `to` included, is reported at once. |

| Type | Definition |
|------|------------|
| `EndedRemoval` | `function(FilePath) returns FilePathArray` — removes an entry an ended process left and gives what stayed |
| `SegmentSerial` | `int(0 to 99999)` — keeps every `segmentName` within 31 bytes |

Replacing a file whole, so that a crash never leaves it half written:

```maxon
function main() returns ExitCode
	let target = FilePath.init("docs-demo-notes.txt")
	try replaceWhole(target, bytes: "first\n".toByteArray(), mode: FilePermission.normal, sweep: BesideSweep.byWriter) otherwise return 1
	try replaceWhole(target, bytes: "second\n".toByteArray(), mode: FilePermission.normal, sweep: BesideSweep.byWriter) otherwise return 1
	let text = try File.readText(target.clone()) otherwise return 2
	try File.delete(target) otherwise return 3
	print(text)
	return 0
end 'main'
```

```stdout
second
```

### Beside

The names of this process's files beside one target, which `besideOf` alone makes.

| Member | Returns | Description |
|--------|---------|-------------|
| `path(role BesideRole)` | `FilePath` | This process's file of `role` beside the target. |

### OwnEntryTail

| `OwnEntryTail` case | Meaning |
|---|---|
| `untailed` | End the name at the process id. |
| `tailed(text String)` | Append a hyphen and `text` after the process id. |

### EntryNameError

| `EntryNameError` case | Meaning |
|---|---|
| `otherPrefix` | The name fails to identify an entry of the given prefix. |
| `untailed` | The entry ends at the process id. |

### OwnerState

```maxon
enum OwnerState
	ended
	running
	unjudged
end 'OwnerState'
```

What `ownerState` knows of the owner of a name. `ended`: no process runs under its id. `running`: one does, or the host does not
say. `unjudged`: the name is of another pid space or no function here made it, or this process's own space has no name.

### BesideRole

```maxon
enum BesideRole
	written
	aside
end 'BesideRole'
```

`written`: the new bytes of a whole write, which a rename puts at the target. `aside`: the file that was at the target, moved
aside for that rename. An `aside` file is empty where its writer ended after claiming the name and before the move.

### BesideSweep

```maxon
enum BesideSweep
	byDirectoryOwner
	byWriter
end 'BesideSweep'
```

Who removes the files beside a target that ended processes left, which `besideOf`, `File.replace`, `replaceWhole` and
`copyWhole` are told. `byDirectoryOwner`: the owner of the target's directory, with `endedBesideFiles`, so a write there lists
nothing. `byWriter`: the write itself, where no owner sweeps, as in a user's directory.

Neither removes an `aside` while no file is at its target. Such a file may hold the only copy of what was there, left by a writer
that ended between its move aside and its rename in; it is not put back either, since it may be the empty claim of a move that
never came. Once a write has put a file at the target, the next sweep removes it.

### ReplaceError

```maxon
union ReplaceError implements Error
	unwritten(refusal FileWriteError)
	unrenamed(refusal FileRenameError)
	directoryThere
	unmovedAside(refusal FileRenameError)
	stranded(refusal FileRenameError, aside FilePath)
end 'ReplaceError'
```

`unwritten`: the write of the new file was refused. `unrenamed`: its rename into place was refused. `directoryThere`: a
directory is at the path, which the system reports as a denied access. `unmovedAside`: the move aside of the file there was
refused. `stranded`: the rename into place was refused after the file there was moved to `aside`, and it could not be moved back; no sweep removes it while no file is at the path ([`BesideSweep`](#besidesweep)).

### CopyError

```maxon
union CopyError implements Error
	unread(refusal FileAccessError)
	unreplaced(refusal ReplaceError)
end 'CopyError'
```

`unread`: the file to copy could not be read. `unreplaced`: the copy did not replace its target.

### Displaced

```maxon
union Displaced
	nothingThere
	renamedOver
	movedAside(path FilePath)
end 'Displaced'
```

What `renameInto` did with what was at its target: found no file there to keep, renamed the new file over it, or moved it to
`path`.

## Debuggee

The debugger surface: `DebugPort` drives a debuggee through the Win32 debug API on Windows,
`ProcessTrace` drives one through `ptrace` on Linux, and `MachTask` drives one through its Mach task on macOS.
The types compile on every native target; an operation that reaches the debug channel of another host panics.
`DebugPort` and `ProcessTrace` each own a scratch region they reserve at `create()` (`isReady()` reports whether
they did) and release at `close()`; an operation after `close()` panics. `MachTask` reserves its region at `attach`.
A thread that a `DebugPort` or a `MachTask` suspends, and a task that a `MachTask` suspends, is held by it until its
resume, its `close()` or its drop, which lets every hold go, so none is left suspended by an owner that is gone.

A transfer through `ProcessTrace`'s `readMemory` or `writeCode` moves at most 2048 bytes. A longer one
throws `unreadable` or `unwritable` before the debuggee is touched. `DebugPort` and `MachTask` move a transfer of any
length, a window of their scratch region at a time. A transfer of 0 bytes returns at once.

```maxon
enum DebuggeeError implements Error
	unreadable
	unwritable
	outOfBounds
end 'DebuggeeError'
```

`unreadable`: memory or registers the OS refused to read, or a read past `ProcessTrace`'s window.
`unwritable`: a write the debuggee refused, a write past `ProcessTrace`'s window, or a register block of the wrong size.
`outOfBounds`: a `RegisterBlock` offset off a word boundary or past the end.

A host that will not let this process trace another is refused in one text, which
the debugger and a Linux traced start that the kernel refuses (`StreamingSubprocess.spawnTraceable`) all give:

| Function | Returns | Description |
|----------|---------|-------------|
| `notAttachable()` | `String` | The host's refusal to let this process trace another: what the host asks and how to give it. On macOS the task is given only for an image signed with `com.apple.security.get-task-allow`, to a user the developer tools let debug: run the program through `maxon execute` or `maxon test`, or sign a copy of it with the entitlement, and enable the developer tools (`sudo DevToolsSecurity -enable`). On Linux a process traces only one of its own user that no other tracer holds, unless it has `CAP_SYS_PTRACE`, and where Yama's `ptrace_scope` (`/proc/sys/kernel/yama/ptrace_scope`) is above 0, as it is read at the call, the text names its value and what each value refuses. Windows refuses none, since a `DebugPort` drives only a program that this process starts, and the call panics there. |

The built-in `Debuggee` record starts the debuggee the Windows `DebugPort` drives.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Debuggee.launch(executable Executable, arguments StringArray, outputToError bool)` | `Count` | `SubprocessError` | Start `executable arguments...` as this thread's debuggee (`DEBUG_ONLY_THIS_PROCESS`), on Windows only, and give its process id; its output and error are this process's own, or both this process's error where `outputToError` is true. Only the thread that launched it may wait for its events, so the caller pins itself to its machine first. |

### RegisterBlock

Every register set a debuggee hands back is a `RegisterBlock`: a record of 64-bit words read at word-aligned
byte offsets.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `word(offset RegisterOffset)` | `RegisterWord` | `DebuggeeError.outOfBounds` | The word at byte `offset`, a multiple of 8 below the block's size. |
| `with(offset RegisterOffset, word RegisterWord)` | `RegisterBlock` | `DebuggeeError.outOfBounds` | A new block with that word replaced; the receiver keeps its words. |
| `programCounter()`, `stackPointer()`, `framePointer()` | `RegisterWord` | `DebuggeeError.outOfBounds` | `rip`, `rsp` and `rbp` of a Windows x64 `CONTEXT`. |
| `flags()` | `RegisterWord` | `DebuggeeError.outOfBounds` | `EFlags` of a Windows x64 `CONTEXT`. |
| `gpr(index Win64GprIndex)` | `RegisterWord` | `DebuggeeError.outOfBounds` | General-purpose register `index` of a `CONTEXT`, in its order `rax`, `rcx`, `rdx`, `rbx`, `rsp`, `rbp`, `rsi`, `rdi`, `r8` to `r15`. |
| `xmmLane(index Win64XmmIndex)` | `RegisterWord` | `DebuggeeError.outOfBounds` | The low 64 bits of `xmm<index>` of a `CONTEXT`. |
| `withProgramCounter(address RegisterWord)` | `RegisterBlock` | `DebuggeeError.outOfBounds` | A new `CONTEXT` with `rip` replaced. |
| `withFlags(flags RegisterWord)` | `RegisterBlock` | `DebuggeeError.outOfBounds` | A new `CONTEXT` with `EFlags` replaced. |

The `CONTEXT` accessors throw `outOfBounds` for a block of any other size.

### ReadJournal

A `ReadJournal` holds the reads of a debuggee's memory that a debugger makes between `begin` and `taken`, each with
the bytes it gave or that it was refused, so that the debugger can make them again later and compare. It keeps them in
pages of its own, and a holder that has it only through a borrow adds to it.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `ReadJournal.create()` | `ReadJournal` | — | A journal with its pages reserved; the drop gives them back. |
| `begin()` | — | — | Forget what the journal holds and keep what is noted from here on. |
| `note(address DebuggeeAddress, bytes ByteArray)` | — | — | A read at `address` that gave `bytes`; nothing is kept outside `begin` and `taken`. |
| `noteRefused(address DebuggeeAddress, count DebuggeeByteCount)` | — | — | A read of `count` bytes at `address` that was refused; nothing is kept outside `begin` and `taken`. |
| `taken()` | `JournalReads` | `ReadJournalError` | The reads noted since `begin`, in their order, after which nothing is kept until the next `begin`: `overflowed` where more was noted than the journal holds, `notKept` where the system refused its pages. |

### JournalRead

```maxon
union JournalRead
	read(address DebuggeeAddress, bytes ByteArray)
	refused(address DebuggeeAddress, count DebuggeeByteCount)
end 'JournalRead'
```

One read that a `ReadJournal` holds: `read` (the bytes it gave) or `refused` (how many bytes it asked for).

### JournalReads

```maxon
typealias JournalReads = Array with JournalRead
```

The reads that `ReadJournal.taken` gives, in the order they were made.

### ReadJournalError

```maxon
enum ReadJournalError implements Error
	notKept
	overflowed
end 'ReadJournalError'
```

Why a `ReadJournal` has no reads to give: `notKept` (the system refused its pages) or `overflowed` (more was noted than it holds).

### DebugPort

`DebugPort` holds the event the debuggee last reported; `continueEvent` and `eventThread` refer to it.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `DebugPort.create()` | `DebugPort` | — | A port with its scratch region and its table of held threads reserved. |
| `isReady()` | `bool` | — | True while the scratch region and the table are held. |
| `close()` | — | — | End a parked wait of `nextEvent` with `released`, resume every thread the port holds, and release the scratch region and the table. The drop does the same. |
| `nextEvent()` | `DebugPortNext` | — | Take the debuggee's next event where one waits, and else give the wait for one: a coroutine that parks until the system has an event for this thread and takes none, so call `nextEvent` again once it says `queued`. An event that comes after the look ends the wait at once. A wait that another member of an `awaitAny` beat stays parked: keep its promise and await it again, and cancel it before the port's next `nextEvent` or `waitEvent`, which loses nothing. Only the thread that started the debuggee is told of its events, so the caller pins itself to its machine (`Scheduler.pinToMachine`) before the launch; a wait on a thread that started none panics. |
| `waitEvent(budgetMs DebuggeeWaitMs)` | `DebugPortEvent` | — | Wait up to `budgetMs` for the next debug event, holding the thread; 0 takes only one that waits already. |
| `eventThread()` | `DebuggeeThreadId` | — | The thread that reported the last event. |
| `continueEvent(disposition DebugDisposition)` | `bool` | — | Let the debuggee run on from the last event, `handled` or `unhandled`; true when the OS accepted it. |
| `readMemory(process DebugHandle, address DebuggeeAddress, count DebuggeeByteCount)` | `ByteArray` | `DebuggeeError.unreadable` | `count` bytes of the debuggee's memory; a short read throws. |
| `writeCode(process DebugHandle, address DebuggeeAddress, content ByteArray)` | — | `DebuggeeError.unwritable` | Write `content` into code: lift the page protection, write, restore it and flush the instruction cache. |
| `readContext(thread DebugHandle)` | `RegisterBlock` | `DebuggeeError.unreadable` | The thread's `CONTEXT`: control, integer and floating-point registers. |
| `writeContext(thread DebugHandle, context RegisterBlock)` | — | `DebuggeeError.unwritable` | Set the thread's `CONTEXT` from a block of `CONTEXT` size. |
| `suspend(thread DebugHandle)` | `bool` | — | Suspend the thread and hold it until `resume`, `resumeAll`, `close()` or the drop; a thread held already stays held as it is. The port holds the thread and not the handle's value, which the system may give to another thread once it closes the handle: a closed handle names no thread, and a suspend through it is refused. False where the system refuses. |
| `resume(thread DebugHandle)` | `bool` | — | Resume a thread the port holds; false where it holds none. |
| `resumeAll()` | — | — | Resume every thread the port holds, through its own reference to each, so a thread whose handle the system has closed (by `detach`) is resumed too; the port stays ready. |
| `breakIn(process DebugHandle)` | `bool` | — | Make the debuggee raise a breakpoint. |
| `detach(processId DebuggeeProcessId)` | `bool` | — | Stop debugging the process and let it run. |
| `terminate(process DebugHandle, exitCode Win32ExitCode)` | `bool` | — | End the debuggee with `exitCode`, which `processExited` reports once the port answers the events before it; false where the system refuses. |

`DebugDisposition` is `handled` or `unhandled`.

### DebugHandle

An OS handle that a `DebugPortEvent` carries and that `DebugPort`'s operations take. A program passes it back and reads nothing
of it, and never closes it: the system closes a thread's handle once the port answers its `threadExited`, and the process's and
its threads' once the port answers `processExited` or `detach` stops debugging it. A handle the system has closed is refused
by the operations that take it, and a thread the port holds is still let go by `resume`, `close()` and the drop.

### DebugPortEvent

```maxon
union DebugPortEvent
	timedOut
	processCreated(processId DebuggeeProcessId, thread DebuggeeThreadId, process DebugHandle, threadHandle DebugHandle, imageBase DebuggeeAddress, threadBase DebuggeeAddress)
	threadCreated(thread DebuggeeThreadId, threadHandle DebugHandle, startAddress DebuggeeAddress, threadBase DebuggeeAddress)
	threadExited(thread DebuggeeThreadId)
	processExited(thread DebuggeeThreadId, exitCode DebuggeeExitCode)
	libraryLoaded(thread DebuggeeThreadId)
	exception(thread DebuggeeThreadId, code DebuggeeFaultCode, address DebuggeeAddress)
	other(thread DebuggeeThreadId)
end 'DebugPortEvent'
```

| `DebugPortEvent` case | Meaning |
|-----------------------|---------|
| `timedOut` | The budget passed with the debuggee silent. |
| `processCreated` | The debuggee started; `process` and `threadHandle` are its `DebugHandle`s, and `threadBase` is the address of its first thread's environment block (its TEB). |
| `threadCreated` | A thread started; `threadBase` is the address of its environment block. |
| `threadExited` | A thread ended. |
| `processExited` | The debuggee ended with `exitCode`. |
| `libraryLoaded` | A DLL loaded. |
| `exception` | An exception, with its fault code and address. |
| `other` | Any other debug event. |

### DebugPortNext

```maxon
union DebugPortNext
	came(event DebugPortEvent)
	awaited(arrival Promise with DebugPortArrival)
end 'DebugPortNext'
```

What `DebugPort.nextEvent` found: `came` (the debuggee's next event, which `continueEvent` answers) or `awaited` (no event
waits, and the coroutine parks until one does).

### DebugPortArrival

```maxon
enum DebugPortArrival
	queued
	released
	cancelled
end 'DebugPortArrival'
```

Why a wait of `DebugPort.nextEvent` ended: `queued` (an event waits to be taken), `released` (the port was closed, or made
another wait since) or `cancelled` (the waiting coroutine was cancelled).

### ProcessTrace

`ProcessTrace` addresses the debuggee by process and thread id.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `ProcessTrace.create()` | `ProcessTrace` | — | A tracer with its scratch region reserved. |
| `ProcessTrace.unopened()` | `ProcessTrace` | — | A tracer with no scratch region, for a holder that traces on Linux alone: `isReady()` is false and `close()` releases nothing. |
| `isReady()` | `bool` | — | True while the scratch region is held. |
| `close()` | — | — | Release the scratch region, and drop the reports of the processes this tracer waited for that it has not read. |
| `configure(process DebuggeeProcessId)` | `bool` | — | Trace new threads of the stopped `process` too, kill it when the tracer exits, and stop a thread at a clone (`cloneEvent`), at an `execve` (`otherEvent`, see `executedAs`) and on its way out ([`exitEvent`](#traceevent)). |
| `wait(budgetMs DebuggeeWaitMs, target TraceWaitTarget)` | `TraceReport` | — | Wait up to `budgetMs` for the target's next report and take it: `TraceWaitTarget.process(id)`, any thread of process `id`, or `TraceWaitTarget.thread(id)`, that thread alone. The reports come in the order the kernel gave them, and each tracer of a program gets those of its own processes. The answer is `nothing` at once where nothing of the target is traced. A cancel does not end the wait. |
| `awaitReport(budgetMs DebuggeeWaitMs, target TraceWaitTarget)` | `bool` | — | Wait as `wait` does until a report of the target has come, and leave it for the next `wait`, so that a wait that lost an `awaitAny` has lost no report. False where none came, and at once where the coroutine is cancelled. |
| `reportArrival(target TraceWaitTarget)` | `Promise with bool` | — | A coroutine that parks until a report of the target waits to be read, and takes none: `wait(0, ...)` takes it, and a wait made before that answers again. True once one does, false where nothing of the target is traced or the coroutine is cancelled. The trace may be used while it is parked. A wait that another member of an `awaitAny` beat stays parked: keep its promise and await it again. End it before `close()`. |
| `executedAs(thread DebuggeeThreadId)` | `DebuggeeThreadId` | `DebuggeeError.unreadable` | Where the stopped `thread` stands at its process's `execve`, the id that the thread which made it had before. Throws `unreadable` at any other stop, and where a kill has taken `thread` from there since its report. The kernel ends the other threads of the process, and the one that made the call goes on under the process's id. |
| `resume(thread DebuggeeThreadId, signal DebuggeeSignal, stepping bool)` | `bool` | — | Continue the thread, or single-step it when `stepping`, delivering `signal`; 0 resumes it silently. True too where a kill, as that of another thread's `execve`, has taken the thread from the stop that was read last: what came of it, its end at the latest, is still to be reported. False for a thread that runs, and for one that another OS thread traces. |
| `detach(thread DebuggeeThreadId, signal DebuggeeSignal)` | `bool` | — | Stop tracing the stopped thread, delivering `signal`. False where it stands at no stop: one that a kill has taken from its stop stays traced, and its end is still to be reported. |
| `cloneChild(parent DebuggeeThreadId)` | `DebuggeeThreadId` | `DebuggeeError.unreadable` | The id of the thread `parent` started, read while `parent` is stopped at the `cloneEvent` that reported it; `unreadable` at any other stop, and where a kill has taken `parent` from there since. The kernel has traced that thread since its birth, and may report its first stop, or its end, before the `cloneEvent`. |
| `threadState(process DebuggeeProcessId, thread DebuggeeThreadId)` | `TraceThreadState` | — | What `/proc` says of one thread of `process`. |
| `signalThread(process DebuggeeProcessId, thread DebuggeeThreadId, signal DebuggeeSignal)` | `bool` | — | Send `signal` to one thread. |
| `signalWasSentByKill(thread DebuggeeThreadId)` | `bool` | — | True when the signal that stopped the thread came from `kill`. |
| `stopSignal(thread DebuggeeThreadId)` | [`TraceSignal`](#tracesignal) | `DebuggeeError.unreadable` | The signal of the stop the thread stands at, with its `si_code` and `si_addr`; at an event's stop, `SIGTRAP` with the event above the low byte of its code. |
| `threadPointer(thread DebuggeeThreadId)` | `RegisterWord` | `DebuggeeError.unreadable` | The stopped thread's thread pointer: `fs_base` on x64, `tpidr_el0` on arm64. |
| `readMemory(process DebuggeeProcessId, address DebuggeeAddress, count DebuggeeByteCount)` | `ByteArray` | `DebuggeeError.unreadable` | `count` bytes of the debuggee's memory. |
| `writeCode(thread DebuggeeThreadId, address DebuggeeAddress, content ByteArray)` | — | `DebuggeeError.unwritable` | Write `content` a word at a time, keeping the bytes around it. |
| `registers(thread DebuggeeThreadId)` | `RegisterBlock` | `DebuggeeError.unreadable` | The thread's general registers, as the kernel lays them out for the architecture. |
| `setRegisters(thread DebuggeeThreadId, block RegisterBlock)` | — | `DebuggeeError.unwritable` | Set them from a block of that size. |
| `vectorRegisters(thread DebuggeeThreadId)` | `RegisterBlock` | `DebuggeeError.unreadable` | The thread's floating-point and vector registers. |

Three free functions signal a process on Linux and macOS; on another host each panics.

| Function | Returns | Description |
|----------|---------|-------------|
| `signalProcess(process DebuggeeProcessId, signal DebuggeeSignal)` | `bool` | Send `signal` to the process; true when it was delivered. |
| `continueProcess(process DebuggeeProcessId)` | `bool` | Send the process `SIGCONT`, which resumes a stopped one. |
| `stopProcess(process DebuggeeProcessId)` | `bool` | Send the process `SIGSTOP`. |

Three public constants name where the general-register block keeps the registers a frame walk starts from,
as byte offsets for the architecture the program is built for:

| Constant | arm64 | x64 |
|----------|-------|-----|
| `TraceFramePointerOffset` | 232 (`x29`) | 32 (`rbp`) |
| `TraceStackPointerOffset` | 248 (`sp`) | 152 (`rsp`) |
| `TraceProgramCounterOffset` | 256 (`pc`) | 128 (`rip`) |

### TraceReport

```maxon
union TraceReport
	nothing
	exited(thread DebuggeeThreadId, code DebuggeeExitCode)
	killed(thread DebuggeeThreadId, status DebuggeeExitCode)
	stopped(thread DebuggeeThreadId, signal DebuggeeSignal, event TraceEvent)
end 'TraceReport'
```

What `ProcessTrace.wait` found.

| `TraceReport` case | Meaning |
|--------------------|---------|
| `nothing` | The budget passed with the debuggee silent. |
| `exited(thread, code)` | The thread exited with `code`. |
| `killed(thread, status)` | A signal ended the thread; `status` is the raw wait status. |
| `stopped(thread, signal, event)` | The thread stopped with `signal`; `event` is a [`TraceEvent`](#traceevent). |

| Method | Returns | Description |
|--------|---------|-------------|
| `arrived()` | `bool` | True for every case but `nothing`. |

### TraceSignal

The signal a stopped thread stands at, as the kernel gives it to the thread's handler (`ProcessTrace.stopSignal`).

| Member | Type | Description |
|--------|------|-------------|
| `signal` | `DebuggeeSignal` | The signal's number. |
| `code` | `TraceSignalCode` | Its `si_code`: `0` for `kill`, a negative code for `tgkill` and the like, a positive one for a fault the kernel raised. |
| `address` | `RegisterWord` | Its `si_addr`, the address a fault was at, which only a fault's code gives a meaning. |

### TraceEvent

```maxon
enum TraceEvent
	signalStop
	cloneEvent
	exitEvent
	otherEvent
end 'TraceEvent'
```

Why a thread stopped: a signal (`signalStop`), the start of a thread (`cloneEvent`), its way out (`exitEvent`), or any other
ptrace event (`otherEvent`).

At an `exitEvent` the thread runs none of its code again. Its registers and memory can still be read, and its end is the only
thing it reports from then on, so ask no stop of it and wait for none. `resume` it and it ends, unless it is the first thread of
a process whose other threads live: its end comes last, as the process's. A thread that a signal kills may end with no
`exitEvent` before.

### TraceThreadState

```maxon
union TraceThreadState
	absent
	present(code String)
end 'TraceThreadState'
```

What `/proc` says of one thread: `absent` when the thread is not there, `present(code)` with the thread's record, whose
`code` starts with its state letter. The `code` is empty, and the thread neither has left nor is in any state, where the thread is there and its
record cannot be read, for want of a descriptor or since `/proc` hides the process.

| Method | Returns | Description |
|--------|---------|-------------|
| `hasLeft()` | `bool` | True for `absent` and for a thread that is a zombie (`Z`) or dead (`X`). |
| `isIn(state TraceProcessState)` | `bool` | True for a present thread in that state. |

### TraceProcessState

```maxon
enum TraceProcessState
	running
	uninterruptible
	traceStopped
end 'TraceProcessState'
```

A state a thread can be in: `running` (state `R`), `uninterruptible` (state `D`) or `traceStopped` (state `t`, a thread stopped for
its tracer).

### TraceWaitTarget

```maxon
union TraceWaitTarget
	process(id DebuggeeProcessId)
	thread(id DebuggeeThreadId)
end 'TraceWaitTarget'
```

Whom `ProcessTrace.wait` waits for: any thread of process `id` (`process`), or that thread alone (`thread`).

### MachTask

`MachTask` holds a send right to another process's task and a scratch region. A child that
`StreamingSubprocess.spawnTraceable` starts with `traced` is suspended at its first instruction until its task
is resumed. The task is given only for a program signed with the `get-task-allow` entitlement, which every
program the compiler builds to run itself carries, and to a user who may debug (`sudo DevToolsSecurity -enable`
and the `_developer` group). A `MachThread` is a send right to a thread's port, which the last owner gives back.
Every right a `MachTask` holds is given back by its last owner's drop, the claim of its exceptions included: the drop
puts the task's exception ports back first, then resumes the task and every thread that `suspend` and `suspendThread`
hold. `close()` does the same early.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `MachTask.attach(processId DebuggeeProcessId)` | `MachTask` | `MachError.notAttachable`, `.noScratch` | Take the task of another process: a program is refused its own (`notAttachable`), whose hold it could not let go. |
| `name()` | `RegisterWord` | — | The name of the task's port in this process, the same for every right this process holds to it at once. |
| `suspend()` | `bool` | — | Hold every thread of the task until `resume`, `close()` or the drop; a task held already stays held as it is. False where the task has ended. |
| `resume()` | `bool` | — | Let the task go: the hold `suspend` made, or where there is none, the suspension a traced child starts in. False where the task has ended. |
| `threads()` | `MachThreadArray` | — | The task's threads now; the kernel's list is given back. |
| `identity(thread MachThread)` | `MachThreadIdentity` | `DebuggeeError.unreadable` | The thread's `threadId`, unique while the system runs, and `threadHandle`, the base of its thread-specific data (0 until libpthread has started it). Throws `unreadable` for a thread that has ended. A thread is named by its id across exceptions: its port's name may change once no right to it is held. |
| `suspendThread(thread MachThread)` | `bool` | — | Hold one thread apart from the task until `resumeThread`, `close()` or the drop; a thread held already stays held as it is. False for a thread that has ended. |
| `resumeThread(thread MachThread)` | `bool` | — | Let a thread `suspendThread` holds go; false where it holds none. |
| `state(thread MachThread, flavor MachStateFlavor)` | `MachRegisterWords` | `DebuggeeError.unreadable` | The thread's registers of the flavor, as words: `general` (`ARM_THREAD_STATE64`: `x0` to `x28`, `fp`, `lr`, `sp`, `pc`, then `cpsr`), `vector` (`ARM_NEON_STATE64`: `v0` to `v31`, two words each, then `fpsr` and `fpcr`) or `debug` (`ARM_DEBUG_STATE64`, `mdscr_el1` last). |
| `setState(thread MachThread, flavor MachStateFlavor, words MachRegisterWords)` | — | `DebuggeeError.outOfBounds`, `.unwritable` | Set them from words of the flavor's count. |
| `setSingleStep(thread MachThread, stepping bool)` | — | `DebuggeeError.unreadable`, `.unwritable` | Arm or disarm the single step (`mdscr_el1.SS`): the next instruction the thread runs ends in a `breakpoint` exception whose `subcode` is 0. |
| `readMemory(address DebuggeeAddress, count DebuggeeByteCount)` | `ByteArray` | `DebuggeeError.unreadable` | `count` bytes of the task's memory. |
| `writeCode(address DebuggeeAddress, content ByteArray)` | — | `DebuggeeError.unwritable` | Write `content` over code or writable data. A page that takes the write as it is, as data does, is written so; a page of code becomes a private writable copy, is written, is made executable again, and the instruction caches over it are flushed; the task is held meanwhile, since the page cannot be run while it is writable, and runs on if it ran. Only code and writable data may be written. |
| `claimExceptions()` | — | `MachError.unclaimed` | Have the task raise its bad accesses, bad instructions, arithmetic and software exceptions and breakpoints to a port this process receives on, keeping the ports it replaces. The claim holds a right of its own to the task. |
| `exceptionPorts()` | `MachExceptionHandlerArray` | — | The task's handlers of those exceptions now, the claim's port while it holds them; none for a task that has ended. |
| `receive(budgetMs DebuggeeWaitMs)` | `MachException` | `MachError` | Wait up to `budgetMs` for an exception; 0 takes only one already raised. Its thread stays stopped until `reply`. Throws `unclaimed` without a claim and `budgetSpent` if no exception arrives in time. |
| `exceptionArrival()` | `Promise with MachExceptionArrival` | — | A coroutine that parks until an exception waits to be received, and takes none: `receive(0)` takes it, and a wait made before that says `queued` again. It holds nothing of the task, which may be used, and its claim ended, while it is parked. A wait that another member of an `awaitAny` beat stays parked: keep its promise and await it again. One wait of a claim may be parked at a time. A task with no claim says `released` at once. |
| `reply(exception MachException, handled bool)` | `bool` | — | Answer the exception: `handled` resumes its thread as the debugger left it; otherwise the exception is handed on and the program gets its signal. False when the answer could not be sent. |
| `releaseExceptions()` | — | — | End the claim, if there is one: the exception ports it replaced are put back and every right of the claim given back, while the task stays held. An exception raised to the claim and not yet received is handed on. A wait of `exceptionArrival` parked on the claim ends with `released`, and the call waits until it has left. |
| `close()` | — | — | End the claim, resume the task and every thread it holds, and give back the task and the scratch region. |

### MachExceptionArrival

```maxon
enum MachExceptionArrival
	queued
	released
	cancelled
end 'MachExceptionArrival'
```

Why a wait of `MachTask.exceptionArrival` ended: `queued` (an exception waits to be received), `released` (the claim
has ended, or there was none) or `cancelled` (the waiting coroutine was cancelled).

### MachError

```maxon
enum MachError implements Error
	notAttachable
	noScratch
	unclaimed
	budgetSpent
end 'MachError'
```

Why `MachTask.attach`, `claimExceptions` or `receive` failed. `notAttachable` means the system refused the task or the
caller asked for its own task. `noScratch` means the system could not reserve pages for the scratch region or the table
of holds. `unclaimed` means the task's exception ports could not be set or `receive` had no claim to use.
`budgetSpent` means the wait expired without an exception.

### MachStateFlavor

```maxon
enum MachStateFlavor
	general
	vector
	debug
end 'MachStateFlavor'
```

A family of a thread's registers, as `MachTask.state` reads them: each a whole number of words, in the layout of its Mach flavor.
`general` is `ARM_THREAD_STATE64`, `vector` is `ARM_NEON_STATE64` and `debug` is `ARM_DEBUG_STATE64`.

### MachExceptionKind

```maxon
enum MachExceptionKind
	badAccess
	badInstruction
	arithmetic
	software
	breakpoint
end 'MachExceptionKind'
```

An exception that a thread of the task raised, as Mach names it: `EXC_BAD_ACCESS` (a load or a store at an address that is not
mapped so; `code` is the kernel's reason and `subcode` the address), `EXC_BAD_INSTRUCTION`, `EXC_ARITHMETIC`, `EXC_SOFTWARE`, and
`EXC_BREAKPOINT` (a `brk`, whose `subcode` is its address, or the end of a single step, whose `subcode` is 0).

| Method | Returns | Description |
|--------|---------|-------------|
| `number()` | `RegisterWord` | The exception's number, as Mach numbers it (`EXC_*`). |

### MachThread

A thread of the task: a send right to its port, which the last owner gives back.

| `MachThread` member | Returns | Description |
|---------------------|---------|-------------|
| `name()` | `RegisterWord` | The name of the thread's port in this process, the same for every right this process holds to it at once. |

### MachThreadIdentity

What the kernel says of a thread: its id, unique and never reused while the system runs, which names it across messages, where
its port's name in this process may change once no right to it is held; and its handle, the base of its thread-specific data
(`tpidrro_el0`), 0 until the thread has run libpthread's start.

| `MachThreadIdentity` member | Type | Description |
|-----------------------------|------|-------------|
| `threadId` | `DebuggeeThreadId` | The thread's id. |
| `threadHandle` | `DebuggeeAddress` | The base of its thread-specific data. |

### MachException

An exception a thread raised, held until `MachTask.reply` answers it: the thread stays stopped until then. A breakpoint's `subcode`
is the address of its `brk`, where the thread's `pc` stands; a finished single step's is 0. One dropped without a `reply` hands the
exception on.

| `MachException` member | Type | Description |
|------------------------|------|-------------|
| `thread` | `MachThread` | The thread that raised it. |
| `kind` | `MachExceptionKind` | What was raised. |
| `code`, `subcode` | `RegisterWord` | The two 64-bit codes of the exception. |

### MachExceptionHandler

A handler of some of a task's exceptions, as `MachTask.exceptionPorts()` reads it. It holds a send right to the port while it is
held.

| `MachExceptionHandler` member | Type | Description |
|-------------------------------|------|-------------|
| `mask` | `RegisterWord` | The `EXC_MASK_*` bits of the exceptions it takes. |
| `portName` | `RegisterWord` | The name in this process of the port they are raised to: 0 for none, `0xFFFFFFFF` for a port that has died. |
| `behavior` | `RegisterWord` | How they are raised, an `EXCEPTION_*` behavior. |
| `flavor` | `RegisterWord` | The thread state sent with them. |

| Function | Returns | Description |
|----------|---------|-------------|
| `machPortNameHeld(name RegisterWord)` | `bool` | Whether this process's port space holds the name: a right's name stays until its last reference is given back, so a name still held once its owner gave everything back is a leaked right. |

| Type | Definition |
|------|------------|
| `MachThreadArray` | `Array with MachThread` |
| `MachRegisterWords` | `Array with RegisterWord` |
| `MachExceptionHandlerArray` | `Array with MachExceptionHandler` |
| `DebuggeeAddress`, `DebuggeeThreadId`, `DebuggeeProcessId`, `TransferByteCount` | `int(0 to u64.max)` |
| `DebuggeeByteCount` | `int(0 to 0x40000000)` |
| `DebuggeeWaitMs` | `int(0 to 0xFFFFFFFF)` |
| `DebuggeeExitCode`, `RegisterWord` | `int(i64.min to i64.max)` |
| `DebuggeeFaultCode`, `Win32ExitCode` | `int(0 to u32.max)` |
| `DebuggeeSignal` | `int(0 to 255)` |
| `TraceSignalCode` | `int(i32.min to i32.max)` |
| `RegisterOffset` | `int(0 to 0xFFFF)` |
| `Win64GprIndex`, `Win64XmmIndex` | `int(0 to 15)` |

## CpuProfile

A CPU profile that a program takes of itself, on every native target: 100 times for each second that one of its threads computes, the stack that the
thread runs, written to a `.mxcpu` file. `maxon profile report --data=<file> <exe>` says where the time went. A profile of a program from its
start to its end needs no code: `MAXON_CPU_PROFILE` asks for one ([CLI_REFERENCE.md](CLI_REFERENCE.md#environment-variables)).

```maxon
function sumOfDivisors(n Count) returns Count
	var sum = 0 as Count
	for i in 1 to n 'numbers'
		if n mod i == 0 then sum = try sum + i otherwise panic("the sum is past a Count")
	end 'numbers'
	return sum
end 'sumOfDivisors'

function main() returns ExitCode
	try CpuProfile.start(FilePath.init("divisors.mxcpu")) otherwise (e) 'unstarted'
		printError("{e.text()}\n")
		return 1
	end 'unstarted'
	print("{sumOfDivisors(1000000000)}\n")
	try CpuProfile.stop() otherwise (e) 'unstopped'
		printError("{e.text()}\n")
		return 1
	end 'unstopped'
	return 0
end 'main'
```

| `CpuProfile` member | Returns | Throws | Description |
|---------------------|---------|--------|-------------|
| `CpuProfile.start(path FilePath)` | — | `CpuProfileStartError` | Start a profile into a new file at `path`, which only the user may read. The file must not exist, and a link is not followed. |
| `CpuProfile.stop()` | — | `CpuProfileStopError` | End the profile that the program started, and wait until its file is written and closed. |

One profile runs at a time in a process. A `start` while one runs throws `alreadyRunning`, and the first runs on. Any part of the program may stop the
profile that another part started. After a stop another profile may start.

The profile that `MAXON_CPU_PROFILE` asked for is not the program's own: while it runs, `start` throws `alreadyRunning` and `stop` throws
`notRunning`, and it goes on to the program's end.

A write to the file that fails, as on a full disk, ends the profile there and not the program. The file keeps the samples from before, with no more after
them, and the program hears of it from `stop`, which throws `incomplete`; until then `start` throws `alreadyRunning`. A profile that still runs as the program
ends is ended with it, and its file is whole where the program ended by itself, which waits for a `start` or a `stop` that is under way then.

`wasm32-wasi` has no CPU profiler: there `start` throws `unsupported` and `stop` throws `notRunning`.

### CpuProfileStartError

```maxon
union CpuProfileStartError implements Error
	alreadyRunning
	fileNotMade(cause FileWriteError)
	unsupported
end 'CpuProfileStartError'
```

| `CpuProfileStartError` case | Description |
|-----------------------------|-------------|
| `alreadyRunning` | A profile runs in the process, the program's own or the one that `MAXON_CPU_PROFILE` asked for. |
| `fileNotMade(cause FileWriteError)` | The file cannot be made: `alreadyExists` where there is one, or a link, and `notFound` where its directory is missing. |
| `unsupported` | The system has no CPU profiler: `wasm32-wasi`, and a macOS that lacks a function of the system's that a profile calls. |

| `CpuProfileStartError` member | Returns | Description |
|-------------------------------|---------|-------------|
| `text()` | `String` | What went wrong, as a phrase for a message. |

### CpuProfileStopError

```maxon
enum CpuProfileStopError implements Error
	notRunning
	incomplete
end 'CpuProfileStopError'
```

| `CpuProfileStopError` case | Description |
|----------------------------|-------------|
| `notRunning` | The program has started no profile that still runs. |
| `incomplete` | A write to the profile's file failed, so the file holds only the samples from before that. |

| `CpuProfileStopError` member | Returns | Description |
|------------------------------|---------|-------------|
| `text()` | `String` | What went wrong, as a phrase for a message. |

## TcpClient

`TcpClient` is a TCP connection over IPv4 or IPv6. It is noncopyable and has a destructor, `close()`, so it cannot be
dropped: a program ends every `TcpClient` by calling `close()` on it, or by moving it to something that does (E3919
otherwise). A connection moves into a [service](LANGUAGE_REFERENCE.md#services--spawn), a message or a reply, and the
receiving green thread reads and writes it; the network poller wakes that thread wherever it runs. The same holds for a
`TcpListener` and a `TlsStream`.

A host holding a colon is a bare IPv6 literal (`::1`, `2001:db8::7`, `::ffff:192.0.2.1`; no brackets and no
zone id) and connects over an IPv6 socket, an IPv4-mapped one as its IPv4 address; one outside the address
grammar throws `resolveFailed`. A dotted quad connects over IPv4. Any other host is a name, which resolves to
every address it has, IPv4 and IPv6.

`connect` dials the addresses as Go's `Dialer` does (`dialParallel`): they are split by the family of the first
address, the first family's addresses are tried in turn, and the other family's start 300 ms later, or at once
when the first family has failed. The first connection made is kept and the other attempt is ended. A
`deadlineMs` bounds the resolution and the whole dial together, and each address of several is given an equal
share of what is left, at least 2 s while the deadline allows it (Go's `partialDeadline`). A dial of a port of this
machine that nobody listens at may be given that very port by the system, and is then connected to itself: it is made
again, up to three dials in all, and then fails `connectFailed`. Where no connection is made, the first error of the
first family decides what `connect` throws. `TcpListener.bind` binds the first IPv4 address of a name, else its first
address.

A connected or accepted socket has keepalive on: its first probe comes after 15 s of idle time, then one every 15 s,
and 9 probes without an answer end the connection. Before Windows 10 version 1709 these settings stay the system's.

Available on `x64-windows`, `arm64-macos`, `arm64-linux` and `x64-linux`; refused at compile time (E3104) on
`wasm32-wasi`. Windows and macOS resolve host names through the platform resolver (`GetAddrInfoW` and
`getaddrinfo`, asked for both address families), which returns every address the name has, in the order the
system gives them; on Windows a call that fails with `WSATRY_AGAIN` is made again, up to two calls within 5 s.
`deadlineMs` and a cancel end the wait for the platform resolver as they end any other, and the coroutines beside it go on
meanwhile, on every target. The system does not take its call back: it runs on in a thread of the runtime's until the system
gives up, and its answer is dropped. At most 500 such calls are made at a time (Go's limit; on macOS 30 fewer than the
process may have files open, where that is less), and a lookup past them waits its turn, within its own deadline. On Windows a
non-ASCII host name reaches the
resolver in its Unicode form, and Windows applies IDNA to it; the other targets hand the name's UTF-8 bytes to
their resolver as they are.

The two Linux targets link no libc and resolve with a built-in copy of Go's own resolver (the pure-Go resolver
of package `net`):

- **Sources.** The `hosts` line of `/etc/nsswitch.conf` gives the order of `/etc/hosts` and DNS: files, then
  DNS where the file or the line is missing, and a source other than `files` and `dns` reads as DNS. A name
  lists every IPv4 and IPv6 address of the `/etc/hosts` lines that carry it.
- **Configuration.** `/etc/resolv.conf` is read at each lookup: at most 3 `nameserver` lines, each an IPv4 or
  an IPv6 address (127.0.0.1 and `::1` where it names none), the last `search` or `domain` line (the domain
  part of the machine's name where it has none), and the options `ndots:`, `timeout:`, `attempts:`, `rotate`,
  `single-request`, `use-vc` and `trust-ad`.
- **Names.** A name that ends in a dot is asked as it is. Any other is asked as it is first when it holds
  `ndots` dots or more (1 by default), then with each search suffix, and as it is last when it holds fewer: a
  name with no dot is completed by the search list before it is asked alone. DNS is not asked for a name that
  ends in `.onion`.
- **Queries.** `A` and `AAAA` are asked at once (one after the other with `single-request`), each with a random
  ID and an EDNS0 record that advertises 1232 bytes. A query goes out over UDP and, when the answer is
  truncated, again over TCP; with `use-vc` it goes over TCP alone. Each exchange ends after the configuration's
  `timeout` (5 s by default) or at the caller's deadline, whichever comes first, and the servers are asked in
  turn, up to `attempts` times (2 by default). A server that answers with a failure code, or with a referral
  that holds no answer, is followed by the next server; a name that does not exist stops the servers being
  asked for that name. The first name of the list that has any address ends the lookup, and a family that
  fails beside the other's addresses is no failure.
- **Order.** The addresses are sorted by RFC 6724 over the source address each would be reached from on this
  machine, so a destination with no route follows those that have one, and a name with only an `AAAA` record
  is reached over IPv6.

The Linux resolver differs from Go's in four ways: it does not cache the two files, which it reads at each
lookup; it leaves out an IPv6 address whose zone names an interface (`fe80::1%eth0`), and keeps one whose zone
is a number; it does not follow `CNAME` records, using the address records that a recursive server puts in the
same answer; and it always sends the EDNS0 record.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `TcpClient.connect(host String, port NetworkPort, deadlineMs SocketDeadlineMs = 0)` | `TcpClient` | `NetworkError` | Resolve `host` and dial every address it has (above). `resolveFailed` or `connectFailed`, or `timedOut` when the resolution and the dial together take longer than `deadlineMs`; `0` waits with no deadline. |
| `send(data String)` | `int(0 to u64.max)` | `NetworkError` | Send every byte, looping over partial sends; returns the byte count. |
| `readSome(most ReadCapacity)` | `ByteArray` | `StreamError` | Between one and `most` bytes, and an empty array once the peer has closed: the client is a [`ByteSource`](#stream), and `StreamReader.over(client)` reads lines and exact counts from it. A read past the read deadline throws `timedOut`, and an OS error `failed(reason)`. |
| `setReadDeadline(milliseconds SocketDeadlineMs)` | — | `NetworkError` | Once this has passed, make a read that is waiting throw `StreamError.timedOut`, and every later one too before it takes anything, though bytes have come: they stay for a read made after the deadline is set again or cleared. Measured from this call; `0` clears it. |
| `setWriteDeadline(milliseconds SocketDeadlineMs)` | — | `NetworkError` | Once this has passed, make a send that is waiting throw `timedOut`, and every later one too before it sends anything, though the connection has room; a `send` keeps what it sent before then. A send goes to the OS in 1 MiB slices, so the deadline also ends a large send to a peer that has stopped reading. |
| `shutdownWrite()` | — | `NetworkError` | Stop sending: the peer reads end-of-stream while this side can still read. |
| `close(destructs self)` | — | `NetworkError` | Close the connection and end the value. |
| `setKeepAlivePeriod(milliseconds KeepAlivePeriodMs)` | — | `NetworkError` | Set the idle time before the first keepalive probe (above), rounded up to a whole second; `0` turns keepalive off. `connectionClosed` where the system refuses the option. |
| `sendPair(head String, body String)` | `BytePos` | `NetworkError` | Send all of `head` and then all of `body`, in one vectored send where the socket takes them, and give the byte count. `timedOut` once the write deadline passes, `sendFailed` where the peer is gone, though a send that the system takes before it learns so succeeds. |
| `sendFile(consumes reader FileStreamReader, deadlineMs SocketDeadlineMs)` | `BytePos` | `NetworkError` | Send the rest of an open file, what its reader holds unread and then the file from where it is, by the system's `sendfile` on Linux and macOS and by reads and sends on Windows, a slice at a time, each under a write deadline of `deadlineMs` (`0` for none); the file is closed whether or not the send succeeds. `timedOut` past a slice's deadline, `sendFailed` where the peer is gone or the file cannot be read, though a send that the system takes before it learns that the peer is gone succeeds. Those deadlines are the file's alone: after the call, whether or not it succeeds, the connection has the write deadline it had before, the same instant that `setWriteDeadline` set, passed or not, or none. |

A deadline setter and `shutdownWrite` throw `connectionClosed` when the socket is already closed.

A service reads and writes a connection by readiness, without a green thread of its own: it arms the socket with a message that the service's handle posts, handles the message by calling the members that never wait, and arms the socket again when one would. An edge that came before the arm posts the message at once, a message may arrive when there is nothing to take, and a call that waits (`readSome`, `send`) ends the arm of its mode first. A `close` ends the arm, and its message is never handled.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `notifyReadable(consumes message PostedMessage)` | — | — | Post `message` to its service once the connection may have bytes to read, or has ended: once, until it is armed again. |
| `notifyWritable(consumes message PostedMessage)` | — | — | Post `message` to its service once the connection may take bytes again: once, until it is armed again. |
| `readAvailable(most ReadCapacity)` | `ReadAttempt` | `StreamError` | Read up to `most` bytes that have come, never waiting: `wouldBlock` where none have, `ended` once the peer has ended its sending. Throws `timedOut` past the read deadline, whatever has come. |
| `readAvailableInto(mutates buffer ByteArray, most ReadCapacity)` | `ReadInto` | `StreamError` | `readAvailable` into `buffer`, after the bytes it holds: it grows to hold them where it must, and otherwise nothing is allocated. `read(count)` gives the bytes added. Throws `timedOut` past the read deadline. |
| `trySend(data String)` | `BytePos` | `NetworkError` | Send what the connection takes of `data` now, never waiting, and give the count: `0` where it takes none, which `notifyWritable` waits out. Throws `timedOut` past the write deadline. |

| Type | Definition |
|------|------------|
| `KeepAlivePeriodMs` | `int(0 to 32767000)`: the idle time before the first keepalive probe, in milliseconds, `0` meaning no keepalive; 32767 s is the most Linux takes. |

`NetworkPort` is `int(0 to 65535)`. Port `0` asks `TcpListener.bind` for any free port; a live connection
always has a nonzero one. `SocketDeadlineMs` is `int(0 to 4294967295)`, the milliseconds a deadline setter takes.
`ReadCapacity` is `int(1 to i64.max)`: an empty read is how a closed peer is reported, so a read asks for at
least one byte.

### NetworkError

```maxon
enum NetworkError implements Error
	resolveFailed
	connectFailed
	sendFailed
	connectionClosed
	timedOut
	bindFailed
	acceptFailed
	acceptInterrupted
end 'NetworkError'
```

| Case | Meaning |
|------|---------|
| `resolveFailed` | The host name did not resolve. An empty host, or one holding a NUL byte, is always this, for `connect` and `bind` alike |
| `connectFailed` | The connection was refused or could not be made |
| `sendFailed` | The OS reported an error |
| `connectionClosed` | The peer closed the connection, or the socket is closed |
| `timedOut` | A connect, write or accept deadline has passed |
| `bindFailed` | The address or port could not be bound |
| `acceptFailed` | The listener can accept nothing more: it is closed, or the OS refused it for good |
| `acceptInterrupted` | The OS refused one connection, for example with the process out of descriptors; the listener can take the next |

These also arise without any OS error: a coroutine whose promise has been dropped or `cancel()`ed throws the
variant of the next operation that would wait on a far end rather than starting it — see
[Cancellation and Dropped Promises](LANGUAGE_REFERENCE.md#cancellation-and-dropped-promises). `close()` is
unaffected.

### ReadAttempt

What a read that never waits found: bytes, nothing yet, or the end of the peer's sending.

```maxon
union ReadAttempt
	bytes(data ByteArray)
	wouldBlock
	ended
end 'ReadAttempt'
```

### ReadInto

What a read into a lent buffer found: the count of bytes added after the buffer's own, nothing yet, or the end of the peer's sending.

```maxon
union ReadInto
	read(count Count)
	wouldBlock
	ended
end 'ReadInto'
```

## TcpListener

`TcpListener` is a listening socket. It has no `send` or `readSome`; `accept()` returns a `TcpClient` for each
connection. `accept()` parks its green thread until a connection arrives, so a waiting server blocks no OS
thread. It is ended by `close()`, as a `TcpClient` is. Same targets as `TcpClient`.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `TcpListener.bind(host String, port NetworkPort)` | `TcpListener` | `NetworkError` | Bind and listen, queuing as many connections not yet accepted as the system allows (Linux's `somaxconn`, macOS's `kern.ipc.somaxconn`, `SOMAXCONN` on Windows). Port `0` takes any free port. A name binds its first IPv4 address, else its first address. A bare IPv6 literal such as `::1` binds an IPv6 socket, as `TcpClient.connect` reads one. |
| `port()` | `NetworkPort` | — | The bound port, as the OS reports it. |
| `accept()` | `TcpClient` | `NetworkError` | The next connection. Throws `timedOut` past the accept deadline, `acceptInterrupted` when the OS refused one connection, and `acceptFailed` when the listener is closed or has failed. |
| `setAcceptDeadline(milliseconds SocketDeadlineMs)` | — | `NetworkError` | Once `milliseconds` have passed, make an `accept()` that is waiting throw `timedOut`, and every later `accept()` and `tryAccept()` too, before it takes a connection; `0` clears it. Throws `acceptFailed` when the listener is closed. |
| `close(destructs self)` | — | `NetworkError` | Stop listening, release the port and end the value. |
| `notifyAcceptable(consumes message PostedMessage)` | — | — | Post `message` to its service once a connection may be waiting to be accepted: once, until it is armed again, as [`TcpClient`](#tcpclient) arms a read. |
| `tryAccept()` | `AcceptAttempt` | `NetworkError` | The next connection, never waiting: `wouldBlock` where none is waiting. `timedOut` past the accept deadline, `acceptFailed` when the listener can accept nothing more. |

Binding a port that a live listener holds throws `bindFailed`. A port that a closed connection still holds in
`TIME_WAIT` binds at once (on Linux and macOS the listener sets `SO_REUSEADDR`). A listener on `::` takes IPv4
connections too.

```maxon
function echoOnce(mutates listener TcpListener)
	var conn = try listener.accept() otherwise panic("accept failed")
	let data = try conn.readSome(1024) otherwise panic("read failed")
	_ = try conn.send(String.from(data)) otherwise panic("send failed")
	try conn.close() otherwise panic("close failed")
end 'echoOnce'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise panic("bind failed")
	let port = listener.port()
	let server = async echoOnce(listener)
	var client = try TcpClient.connect("127.0.0.1", port: port) otherwise panic("connect failed")
	try client.setReadDeadline(5000) otherwise panic("deadline failed")
	_ = try client.send("ping") otherwise panic("send failed")
	let reply = try client.readSome(1024) otherwise panic("read failed")
	try client.close() otherwise panic("close failed")
	await server
	try listener.close() otherwise panic("close failed")
	print("{String.from(reply)}\n")
	return 0
end 'main'
```

```stdout
ping
```

### AcceptAttempt

What an accept that never waits found: a connection, or none yet.

```maxon
union AcceptAttempt
	accepted(client TcpClient)
	wouldBlock
end 'AcceptAttempt'
```

## TlsClient

`TlsClient` connects to a TLS server: it opens a `TcpClient` connection, runs the handshake and returns a
[`TlsStream`](#tlsstream) that reads and writes the decrypted bytes. TLS 1.3 and TLS 1.2 are enabled; the suites
are ChaCha20-Poly1305, AES-128-GCM and AES-256-GCM (TLS 1.2 with ECDHE and an ECDSA or RSA certificate), over
X25519 and secp256r1. The server's chain is verified for the name the client connects to, against the operating
system's trust unless `TlsClientOptions` names others. Available on `x64-windows`, `arm64-macos`,
`arm64-linux` and `x64-linux`; refused at compile time (E3104) on `wasm32-wasi`.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `TlsClient.connect(host String, port NetworkPort, options TlsClientOptions = TlsClientOptions.create(), dialDeadlineMs SocketDeadlineMs = 0)` | `TlsStream` | `TlsError` | Resolve `host`, connect, handshake. `dialDeadlineMs` bounds the resolution and the dial together, as `TcpClient.connect`'s `deadlineMs` does: one that takes longer throws `timedOut`; `0` waits with no deadline. The handshake is bounded by the options' [handshake deadline](#tlsclientoptions), and one that outlasts it throws `handshakeTimedOut`. A failure after the connection was made closes it. |

The name the certificate is verified for, and the server name sent in the ClientHello, is `host`; `setServerName`
replaces it. An IP address literal is verified against the certificate's IP addresses, and no server name is
sent for it. A client that gets the server's alert, or sends one, throws the matching [`TlsError`](#tlserror).

### TlsClientOptions

`TlsClientOptions.create()` holds the defaults: the system's trust, TLS 1.3 and TLS 1.2, no ALPN protocol, no
client certificate, the server name of the host, a 30 s handshake deadline, the current time. A setter returns
nothing and replaces what the option held. A configuration that no handshake could use is refused where it is set.

| Member | Throws | Description |
|--------|--------|-------------|
| `TlsClientOptions.create()` | — | The defaults. |
| `setTrustedRoots(roots RootCertificates, acceptUnsupported bool = false)` | `TlsError` | The DER roots a server's chain must end in, in place of the system's. An empty list is `invalidConfiguration`, and a root that does not parse `invalidCertificate`. A root that signs itself with SHA-1, or has another algorithm this library does not verify by, is `certificateRejected(unsupportedAlgorithm)`; `acceptUnsupported: true` keeps it. The certificates a server sends are read as without it. |
| `setServerName(name String)` | `TlsError` | The name to verify and to send, in place of the host. An empty name is `invalidConfiguration`. |
| `setProtocols(protocols TlsProtocolArray)` | `TlsError` | The versions to offer, `TlsProtocol.tls13` and `TlsProtocol.tls12`. An empty array is `invalidConfiguration`. |
| `setCipherSuites(suites TlsCipherSuiteArray)` | `TlsError` | The cipher suites to offer, in order of preference, in place of the defaults. An empty array is `invalidConfiguration`; a suite of a version that is not offered is not sent. |
| `setApplicationProtocols(names StringArray)` | `TlsError` | The ALPN protocol names to offer, in order. A name of no bytes or of more than 255 is `invalidConfiguration`. |
| `setIdentity(identity TlsIdentity)` | — | The certificate chain and key to present when the server asks for a client certificate. |
| `setHandshakeDeadline(milliseconds SocketDeadlineMs)` | — | How long the handshake may take, from when `connect` starts it, before `connect` throws `handshakeTimedOut`; `0` waits with no deadline. |
| `setVerificationTime(seconds UnixSeconds)` | — | The Unix time certificates are checked at, in place of the clock. |

On Linux the library verifies the chain against system roots on disk. macOS and Windows use the platform verifier
(`SecTrustEvaluateWithError` or crypt32's chain engine and SSL policy) unless `SSL_CERT_FILE` or `SSL_CERT_DIR` selects
roots on disk.

Roots from disk are read once a process. The first connection that needs them reads them, the others wait for that
read, and every later connection uses its result, a failure included. When the system's trust cannot be read,
`connect` throws `trustStoreUnavailable` after the connection was made. A connection whose coroutine is cancelled while
it reads them fails the same way and keeps nothing, so the next connection reads them. In a directory of certificates,
a link to another file of that directory is left out, as Go leaves it out. A message body may make a TLS connection or
an `HttpClient` request.

```maxon
function main() returns ExitCode
	var options = TlsClientOptions.create()
	try options.setApplicationProtocols(["h2", "http/1.1"]) otherwise return 1
	var stream = try TlsClient.connect("example.com", port: 443, options: options) otherwise return 2
	_ = try stream.send("GET / HTTP/1.1\r\nHost: example.com\r\nConnection: close\r\n\r\n") otherwise panic("send failed")
	let head = try stream.readSome(4096) otherwise panic("read failed")
	stream.close()
	print(String.from(head))
	return 0
end 'main'
```

## TlsListener

`TlsListener` accepts TLS connections: a `TcpListener` whose `accept()` returns a [`TlsStream`](#tlsstream) as
soon as the TCP connection is accepted, and the stream runs the server handshake on its first use. The server presents the chain and key of a [`TlsIdentity`](#tlsidentity). It enables TLS 1.3
and TLS 1.2, and takes the cipher suite by its own order and the first of its ALPN protocols that the client lists.
Same targets as `TlsClient`.

The default order follows the processor. Where it has the AES instructions and the carry-less product, it is
AES-128-GCM, AES-256-GCM, then ChaCha20-Poly1305, and a client that puts ChaCha20 first is served ChaCha20. Elsewhere
ChaCha20-Poly1305 comes first.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `TlsListener.bind(host String, port NetworkPort, options TlsServerOptions)` | `TlsListener` | `TlsError` | Bind and listen. Port `0` takes any free port. `bindFailed` when the address cannot be bound. |
| `port()` | `NetworkPort` | — | The bound port. |
| `accept()` | `TlsStream` | `TlsError` | The next connection, before its handshake. The handshake's errors surface from the stream's first `send`, `readSome` or `handshake()`, and the listener goes on accepting; `acceptFailed` when the listener is closed or has failed. |
| `setAcceptDeadline(milliseconds SocketDeadlineMs)` | — | `TlsError` | Make an `accept()` still waiting for a connection `milliseconds` after this call throw `timedOut`; `0` clears it. |
| `close(destructs self)` | — | — | Stop listening and end the listener. |

The handshake runs on the stream's first `send`, `readSome`, `shutdownWrite` or `handshake()`, under the options'
handshake deadline (30 s by default), so a client that connects and then stalls holds only its own stream. A server
that accepts in a loop and moves each stream into a service of its own (a `spawn`ed one) answers other
clients meanwhile.

### TlsServerOptions

| Member | Throws | Description |
|--------|--------|-------------|
| `TlsServerOptions.create(identity TlsIdentity)` | — | The chain and key the server presents, TLS 1.3 and TLS 1.2, no ALPN protocol, no client authentication, a 30 s handshake deadline, the current time. |
| `setProtocols(protocols TlsProtocolArray)` | `TlsError` | The versions to accept. An empty array is `invalidConfiguration`. |
| `setCipherSuites(suites TlsCipherSuiteArray)` | `TlsError` | The cipher suites to accept, in order of preference, in place of the defaults. An empty array is `invalidConfiguration`. |
| `setApplicationProtocols(names StringArray)` | `TlsError` | The ALPN protocols, in order of preference. A client that offers ALPN and none of them is refused with `no_application_protocol`; a client that offers none is accepted without one. |
| `requestClientCertificates(roots RootCertificates, acceptUnsupported bool = false)` | `TlsError` | Ask clients for a certificate. One that is presented must chain to `roots` for the client authentication purpose, or the handshake ends; a client that presents none is accepted. `bind` refuses a root that does not parse with `invalidCertificate`, and one that signs itself with SHA-1, or has another algorithm this library does not verify by, with `certificateRejected(unsupportedAlgorithm)`; `acceptUnsupported: true` keeps the latter. The certificates a client sends are read as without it. |
| `requireClientCertificates(roots RootCertificates, acceptUnsupported bool = false)` | `TlsError` | The same, and a client that presents none is refused with `certificate_required` (TLS 1.3) or `handshake_failure` (TLS 1.2). No roots is `invalidConfiguration`. |
| `setHandshakeDeadline(milliseconds SocketDeadlineMs)` | — | How long a connection's handshake may take, from its first `send`, `readSome` or `handshake()`, before that call throws `handshakeTimedOut`; `0` waits with no deadline. |
| `setVerificationTime(seconds UnixSeconds)` | — | The Unix time client certificates are checked at, in place of the clock. |

With client certificates asked for, the CertificateRequest names the subjects of `roots`.

```maxon
function serve(mutates listener TlsListener)
	var stream = try listener.accept() otherwise panic("accept failed")
	let request = try stream.readSome(4096) otherwise panic("read failed")
	_ = try stream.send("echo:{String.from(request)}") otherwise panic("send failed")
	stream.close()
end 'serve'

function main() returns ExitCode
	let chain = "-----BEGIN CERTIFICATE-----\n...\n-----END CERTIFICATE-----\n"
	let key = "-----BEGIN PRIVATE KEY-----\n...\n-----END PRIVATE KEY-----\n"
	let identity = try TlsIdentity.fromPem(chain, key: key) otherwise return 1
	var listener = try TlsListener.bind("127.0.0.1", port: 8443, options: TlsServerOptions.create(identity)) otherwise return 2
	serve(listener)
	listener.close()
	return 0
end 'main'
```

### TlsIdentity

A `TlsIdentity` is a certificate chain and the private key of its first certificate: what a server presents and
what a client presents to a server that asks. The certificates are DER, the leaf first. The key is accepted as
PKCS #8 (P-256, P-384, Ed25519 or RSA), SEC1 `ECPrivateKey` (P-256 or P-384) or PKCS #1 `RSAPrivateKey`.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `TlsIdentity.fromDer(chain ByteArrays, key ByteArray)` | `TlsIdentity` | `TlsError` | `invalidCertificate` for an empty chain or a first certificate that is not X.509; `certificateRejected(unsupportedAlgorithm)` for a first certificate with an algorithm this library does not verify by, SHA-1 with RSA among them; `invalidPrivateKey` for a key that cannot be read (an element left after it, an EC scalar that is zero or not below the curve order, an RSA modulus outside 2048 to 4096 bits, a SEC1 curve that differs from the PKCS #8 one) or whose public key is not the first certificate's. |
| `TlsIdentity.fromPem(certificates String, key String)` | `TlsIdentity` | `TlsError` | The `CERTIFICATE` blocks of `certificates`, in order, and the first `PRIVATE KEY`, `EC PRIVATE KEY` or `RSA PRIVATE KEY` block of `key`, which may be the same text. `invalidPem` for text that is not PEM or a `key` with no key block. |

## TlsStream

`TlsStream` is a TLS connection, the one `TlsClient.connect` and `TlsListener.accept()` return. `connect` returns an
established stream; a stream from `accept()` runs its handshake on its first `send`, `readSome` or `shutdownWrite`, or on
`handshake()`. It is used from one green thread at a time, through a `var`. `send`, `readSome` and the deadlines follow `TcpClient`; the
bytes are the application data, and a write is split into records of at most 16 KiB.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `send(data String)`, `sendBytes(data ByteArray)` | `BytePos` | `TlsError` | Send every byte; returns the count. `closed` after `close` or `shutdownWrite`. A send that fails part-way, at its write deadline or on a transport error, fails the write side for good: this call throws the failure and every later `send` and `shutdownWrite` throws the same one, because the peer may hold part of a record. The reply that a read sends to a peer asking for new keys is such a send, under the write deadline: where it fails, the read goes on. |
| `handshake()` | — | `TlsError` | Run the handshake if it has not run; a stream whose handshake has completed returns at once. `send`, `readSome` and `shutdownWrite` run it first. A failure is thrown here, closes the connection, and every later call throws `closed`. |
| `readSome(most ReadCapacity)` | `ByteArray` | `StreamError` | Between one and `most` bytes of application data; the stream is a [`ByteSource`](#stream). After the peer's close_notify and the data before it, an empty array; a TCP connection that ends without one throws `secure(truncated)`. `timedOut` past the read deadline, `closed` once the stream is closed, and `secure(error)` for every other `TlsError`, a failed handshake included. |
| `protocol()` | `TlsProtocol` | `TlsError` | `tls13` or `tls12`, whichever was negotiated. `handshakePending` until the handshake has completed. |
| `cipherSuite()` | `TlsCipherSuite` | `TlsError` | `tls13(suite)` with a `Tls13CipherSuite`, or `tls12(suite)` with a `Tls12CipherSuite`. `handshakePending` until the handshake has completed. |
| `applicationProtocol()` | `TlsApplicationProtocol` | `TlsError` | `negotiated(name)` or `unnegotiated`. `handshakePending` until the handshake has completed. |
| `peerCertificates()` | `ByteArrays` | `TlsError` | The chain the peer presented, DER, in the order sent: the server's for a client, the client's (none when it presented none) for a server. `handshakePending` until the handshake has completed. |
| `setReadDeadline(milliseconds SocketDeadlineMs)` | — | `TlsError` | A read that waits longer than this throws `timedOut`; the stream stays usable. Measured from this call; `0` clears it. Set before the handshake has completed, it applies from the moment the handshake completes. `closed` once the stream is closed. |
| `setWriteDeadline(milliseconds SocketDeadlineMs)` | — | `TlsError` | A write that cannot finish within this many milliseconds of this call throws `timedOut` and fails the write side (see `send`). Measured from this call; `0` clears it. Set before the handshake has completed, it applies from the moment the handshake completes. `closed` once the stream is closed. |
| `shutdownWrite()` | — | `TlsError` | Send close_notify and stop sending: the peer reads the end of the stream while this side can still read. The close_notify is written under a write deadline of 5 seconds, which replaces the one set; a peer that has stopped reading ends it with `timedOut`. |
| `close(destructs self)` | — | — | Send close_notify, under a write deadline of 5 seconds, close the connection and end the stream; a stream whose write side has failed sends none. It never throws, since the peer may already be gone. |

A `TlsStream` has a destructor, so it cannot be dropped: `close()` ends it, and sends the close_notify that tells a peer the
data is complete (a connection that ends without one the peer reads as `truncated`). A fatal alert, from the peer
or found by this side, ends the stream: the error is thrown once and every later call, the deadline setters included, throws `closed`.

```maxon
function main() returns ExitCode
	var stream = try TlsClient.connect("example.com", port: 443) otherwise return 1
	let negotiated = try stream.cipherSuite() otherwise panic("handshake")
	let protocol = try stream.protocol() otherwise panic("handshake")
	let suite = match negotiated 'suite'
		tls13(chosen) gives chosen.name
		tls12(chosen) gives chosen.name
	end 'suite'
	print("{protocol.name} {suite}\n")
	stream.close()
	return 0
end 'main'
```

### TlsApplicationProtocol

The ALPN protocol a handshake settled on.

```maxon
union TlsApplicationProtocol
	unnegotiated
	negotiated(name String)
end 'TlsApplicationProtocol'
```

### TlsProtocol

A TLS version, which `protocol()` answers and `setProtocols` takes in a `TlsProtocolArray`.

```maxon
enum TlsProtocol
	tls13
	tls12
end 'TlsProtocol'
```

| Type | Definition |
|------|------------|
| `TlsProtocolArray` | `Array with TlsProtocol`: the TLS versions a client or server enables. |
| `TlsCipherSuiteArray` | `Array with TlsCipherSuite`: cipher suites in order of preference, as `setCipherSuites` takes them. |
| `TlsVersionCode` | `int(0 to u16.max)`: a protocol version code point, carried as sent; `0x0304` is TLS 1.3. |
| `TlsKeyBytes` | `int(16 to 32)`: the size of a cipher suite's AEAD key. |
| `TlsIvBytes` | `int(4 to 12)`: the size of a cipher suite's IV, 12, or the 4-byte implicit part of a TLS 1.2 AES-GCM nonce. |
| `TlsSequenceNumber` | `int(0 to u64.max)`: the number of a record in one direction, the next one a record protection seals or opens. |
| `TlsPaddingLength` | `int(0 to u32.max)`: how many zero bytes of padding a TLS 1.3 record carries after its content type. |

### TlsCipherSuite

The cipher suite a handshake negotiated, of either version.

```maxon
union TlsCipherSuite
	tls13(suite Tls13CipherSuite)
	tls12(suite Tls12CipherSuite)
end 'TlsCipherSuite'
```

### Tls13CipherSuite

A TLS 1.3 cipher suite, with its code point as the raw value.

```maxon
enum Tls13CipherSuite
	aes128GcmSha256 = 0x1301
	aes256GcmSha384 = 0x1302
	chaCha20Poly1305Sha256 = 0x1303
end 'Tls13CipherSuite'
```

| `Tls13CipherSuite` member | Returns | Description |
|---------------------------|---------|-------------|
| `hashAlgorithm()` | `HashAlgorithm` | The hash of the suite's key schedule and transcript: SHA-256, or SHA-384 for `aes256GcmSha384`. |
| `keyBytes()` | `TlsKeyBytes` | The size of the suite's AEAD key: 16, or 32. |
| `ivBytes()` | `TlsIvBytes` | The size of the suite's IV, always 12. |

### Tls12CipherSuite

A TLS 1.2 ECDHE cipher suite with an AEAD, with its code point as the raw value.

```maxon
enum Tls12CipherSuite
	ecdheEcdsaAes128GcmSha256 = 0xC02B
	ecdheRsaAes128GcmSha256 = 0xC02F
	ecdheEcdsaAes256GcmSha384 = 0xC02C
	ecdheRsaAes256GcmSha384 = 0xC030
	ecdheEcdsaChaCha20Poly1305Sha256 = 0xCCA9
	ecdheRsaChaCha20Poly1305Sha256 = 0xCCA8
end 'Tls12CipherSuite'
```

| `Tls12CipherSuite` member | Returns | Description |
|---------------------------|---------|-------------|
| `hashAlgorithm()` | `HashAlgorithm` | The hash of the suite's PRF and transcript: SHA-256, or SHA-384 for the AES-256 suites. |
| `keyBytes()` | `TlsKeyBytes` | The size of the suite's AEAD key: 16, or 32. |
| `ivBytes()` | `TlsIvBytes` | The size of the suite's implicit IV: 4 for AES-GCM, 12 for ChaCha20-Poly1305. |

### Tls13RecordProtection

One direction's TLS 1.3 record protection (RFC 8446 section 5): it seals or opens one record at a time and numbers the records itself, so a program that speaks the record layer over a transport of its own drives one for each direction.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Tls13RecordProtection.create(suite Tls13CipherSuite, key ByteArray, iv ByteArray, sequenceNumber TlsSequenceNumber = 0)` | `Tls13RecordProtection` | `TlsRecordError` | A protection for `key` and the 12-byte `iv`, whose first record is number `sequenceNumber`. `invalidKeyLength` or `invalidIvLength` where they are not the suite's sizes. |
| `seal(contentType TlsContentType, plaintext ArrayView with Byte, paddingLength TlsPaddingLength = 0)` | `ByteArray` | `TlsRecordError` | The protected record of `plaintext`, with `paddingLength` zero bytes after the inner content type; `invalidContentType` for `changeCipherSpec`, `emptyFragment` for an empty handshake or alert, `recordOverflow` past a record's size, `sequenceNumberExhausted` after the last number. |
| `open(record ByteArray)` | `TlsOpenedRecord` | `TlsRecordError` | The content type and plaintext of one whole protected record. `badRecordMac` where it does not authenticate, `decodeError` where its length field is not its size, `recordOverflow` where it is longer than a record can be, `unexpectedMessage` where its outer or inner type is none a protection holds. |

### TlsOpenedRecord

The content type and plaintext of one opened record.

| Member | Returns | Description |
|--------|---------|-------------|
| `contentType` | `TlsContentType` | The record's content type; for TLS 1.3, the inner one. |
| `plaintext()` | `ByteArray` | The record's plaintext, the TLS 1.3 padding removed; borrowed from the record. |

### TlsContentType

A record's content type, with its wire value as the raw value. `changeCipherSpec` is never protected.

```maxon
enum TlsContentType
	changeCipherSpec = 20
	alert = 21
	handshake = 22
	applicationData = 23
end 'TlsContentType'
```

### TlsRecordError

Why a record protection refused a key, a record or a plaintext: the first check that failed.

```maxon
enum TlsRecordError implements Error
	invalidKeyLength
	invalidIvLength
	invalidContentType
	emptyFragment
	recordOverflow
	decodeError
	unexpectedMessage
	protocolVersion
	badRecordMac
	sequenceNumberExhausted
end 'TlsRecordError'
```

| Case | Meaning |
|------|---------|
| `invalidKeyLength`, `invalidIvLength` | The key or the IV is not the size its suite takes. |
| `invalidContentType` | A record of `changeCipherSpec` was asked to be protected. |
| `emptyFragment` | A handshake or alert record of no bytes. |
| `recordOverflow` | A record, or the plaintext of one, is longer than a record can be. |
| `decodeError` | A record whose length field is not the size of its body, or that is shorter than its header. |
| `unexpectedMessage` | A protected record whose outer or inner content type is not one a protection holds, or whose plaintext is all padding. |
| `protocolVersion` | A TLS 1.2 record whose version is not TLS 1.2. |
| `badRecordMac` | The record does not authenticate. |
| `sequenceNumberExhausted` | The direction has sealed or opened the last record number. |

## TlsError

Every failure of `TlsClient`, `TlsListener` and `TlsStream` is a `TlsError`, a union. A handshake that fails sends
the peer the alert that names the failure (`TlsAlert`) and closes the connection. Before it closes, the refusing side shuts down its write side and reads what the peer still sends, for at most 500 ms and 256 KiB, so a peer that is not speaking TLS and is still sending hears the alert and not a reset.

```maxon
union TlsError implements Error
	resolveFailed
	connectFailed
	bindFailed
	acceptFailed
	acceptInterrupted
	timedOut
	handshakeTimedOut
	sendFailed
	recvFailed
	connectionClosed
	truncated
	closed
	handshakePending
	trustStoreUnavailable
	invalidConfiguration
	invalidCertificate
	invalidPrivateKey
	invalidPem
	certificateRejected(reason X509VerifyError)
	protocolError(alert TlsAlert)
	peerAlert(alert TlsAlert)
	peerAlertUnrecognised(code Byte)
end 'TlsError'
```

| Case | Meaning |
|------|---------|
| `resolveFailed`, `connectFailed`, `bindFailed`, `acceptFailed`, `acceptInterrupted`, `timedOut`, `sendFailed` | The `NetworkError` case of the same name. `timedOut` is a connect, accept, read or write deadline that passed. |
| `recvFailed` | Reading the TCP connection failed. |
| `handshakeTimedOut` | A connection was made and its handshake did not finish within its deadline. A stream from a listener throws this from the call that runs its handshake, and `accept()` throws `timedOut` when no connection arrived, so a caller can tell the two apart. |
| `connectionClosed` | The transport refused a write because the peer had gone. |
| `truncated` | The TCP connection ended without a close_notify, so the data may be incomplete. |
| `closed` | The stream was closed, or ended in an error that was already thrown. |
| `handshakePending` | `protocol()`, `cipherSuite()`, `applicationProtocol()` or `peerCertificates()` was called on a stream whose handshake has not completed. |
| `trustStoreUnavailable` | The system's trust cannot be read. |
| `invalidConfiguration` | An option no handshake could use. |
| `invalidCertificate`, `invalidPrivateKey`, `invalidPem` | A `TlsIdentity` input could not be used. |
| `certificateRejected(reason)` | This side refused the peer's chain, for the `X509VerifyError` `reason`: `hostnameMismatch`, `unknownAuthority`, `expired`, and the others; or a root or an identity that the program gave has an algorithm this library does not verify by (`unsupportedAlgorithm`). The alert sent is `bad_certificate`, `unknown_ca`, `certificate_expired` or `unsupported_certificate`. |
| `protocolError(alert)` | This side ended the connection and sent `alert`: a malformed or unexpected message, no common version (`protocolVersion`), no common ALPN protocol (`noApplicationProtocol`), a missing client certificate (`certificateRequired`, `handshakeFailure`), a record longer than a record can be (`recordOverflow`). |
| `peerAlert(alert)` | The peer sent a fatal alert, or close_notify before the handshake finished. In TLS 1.3 a server decides about a client certificate after the client's handshake is complete, so the client reads that alert from its first `readSome`. |
| `peerAlertUnrecognised(code)` | The peer sent an alert whose code `TlsAlert` does not name. |

A record header is checked as it is read: content type, version and length are bounded before any body is waited for,
so input that is not TLS, or a header that declares more than a record holds, ends with `protocolError` at once.
A handshake message is bounded the same way: one that announces more than 65536 bytes, or more than 262144 for a
Certificate, ends with `protocolError(internalError)` as soon as its 4-byte header is read, so a peer cannot make the
connection buffer megabytes. An alert or application data that arrives inside an unfinished handshake message, and more
than 16 records in a row that change nothing (a dropped `change_cipher_spec`, an ignored alert, a skipped TLS 1.2
HelloRequest), end with `protocolError(unexpectedMessage)`.

### TlsAlert

A TLS alert description (RFC 8446 section 6), with its code point as the raw value.

```maxon
enum TlsAlert
	closeNotify = 0
	unexpectedMessage = 10
	badRecordMac = 20
	recordOverflow = 22
	handshakeFailure = 40
	badCertificate = 42
	unsupportedCertificate = 43
	certificateRevoked = 44
	certificateExpired = 45
	certificateUnknown = 46
	illegalParameter = 47
	unknownCa = 48
	accessDenied = 49
	decodeError = 50
	decryptError = 51
	protocolVersion = 70
	insufficientSecurity = 71
	internalError = 80
	inappropriateFallback = 86
	userCanceled = 90
	noRenegotiation = 100
	missingExtension = 109
	unsupportedExtension = 110
	unrecognizedName = 112
	badCertificateStatusResponse = 113
	unknownPskIdentity = 115
	certificateRequired = 116
	noApplicationProtocol = 120
end 'TlsAlert'
```

## HttpClient

An HTTP/1.1 client over `TcpClient`, and over [`TlsStream`](#tlsstream) for an `https` URL. A request carries
`Host` and `Connection: close` unless it sets its own, and a `Content-Length` whenever it has a body or is a `POST`, `PUT` or `PATCH`, which
state `Content-Length: 0` without one. `Host` leaves
out the port when it is the default of the URL's scheme, 80 for `http` and 443 for `https`. An IPv6 literal in the
URL (`http://[::1]:8080/`) is connected to, and verified against a certificate, as the bare address `::1`, and
`Host` carries it bracketed: `Host: [::1]:8080`.

A request goes by the proxy that the environment names for its URL, if it names one: see [Proxies](#proxies).

A response body is `Content-Length` bytes, or a `Transfer-Encoding: chunked` one, which is decoded (a chunk
extension after `;` is ignored, and the trailer section is discarded), or is read until the server closes the
connection where the response has neither. A response to `HEAD`, and a `204` or `304`,
ends at its head. Interim `1xx` responses before the final one are skipped, at most 8 of them.
`HttpError.invalidResponse` is thrown for a `101 Switching Protocols`, response heads over 64 KiB, the interim ones and the
final one together, a head or a trailer section of more than 100 field lines, a body over 1 TiB
(`HttpLargestBodyBytes`), a connection that closes before the body is complete, and a response that two readers could
end at two places: one with both a `Content-Length` and a `Transfer-Encoding`, two lengths, equal or not, a coding other
than one `chunked`, `chunked` in HTTP/1.0, a status line that is not HTTP/1.x's, or a chunk line or trailer that is malformed.

Every exchange has a deadline: `HttpClientLimits.timeoutMs`, 30000 by default, covers the whole `send`, from the
first connect, that of a proxy too, to the last body byte, every request of a chain of [redirects](#redirects) included, and throws
`HttpError.timedOut` when it passes, also where the server never stops sending or a host name's lookup never ends. A response whose
body is longer than
`HttpClientLimits.maxBodyBytes` throws `HttpError.bodyTooLarge`, however it is framed; the default is
`HttpBodyCap.unbounded`.

A host is a name, or an address as it is written here: four decimal numbers with no leading zero (`127.0.0.1`), or an
IPv6 address in brackets, with no zone. A name that holds a `%`, and one whose last part is a number (all digits, or
`0x` and hex digits, past one dot at the end) but which is not such an address (`127.1`, `2130706433`, `0x7f000001`,
`0177.0.0.1`, `127.0.0.1.`), is `HttpError.invalidUrl`, a `Location` that names one is
`redirectRefused(invalidLocation, ...)`, and a proxy's address that names one is `proxyFailed(invalidAddress)`: a
system's resolver reads such a name as an address, so it could name this machine where the client's rules saw no
loopback address.

A server, or a proxy, may answer before it has read the whole request, and close. Where the sending then fails, the
client reads what had come: a whole head is the answer, a response, a redirect or a proxy's refusal as any other, and
without one it is `HttpError.sendFailed`. Nothing is sent again. The answer is given where the system still has it: a
reset of the connection can throw away bytes that had come, so a large request can end as `sendFailed` though the
server answered it.

Limitations: a URL whose scheme is neither `http` nor `https` throws `HttpError.unsupportedScheme` before any
connection is attempted. A user name and password in a URL are not sent: set `Authorization`. The whole response is held in
memory. The URL's port defaults to 80 for `http` and 443 for `https`. Every request is its own connection, over
TLS as over TCP.

### HttpClient

| Method | Returns | Description |
|--------|---------|-------------|
| `HttpClient.send(request HttpRequest, limits HttpClientLimits = HttpClientLimits.create(), tls TlsClientOptions = TlsClientOptions.create(), redirects HttpRedirects = HttpRedirects.followed(10), proxy HttpProxy = HttpProxy.fromEnvironment)` | `HttpResponse` | Send a request within `limits` and [follow the redirects](#redirects) that answer it, as `redirects` says. `tls` configures the handshake of each `https` request, and `proxy` says which [proxy](#proxies) each request goes by. |
| `HttpClient.get(url String)` | `HttpResponse` | `GET`. |
| `HttpClient.post(url String, body String)` | `HttpResponse` | `POST` with a body. |
| `HttpClient.put(url String, body String)` | `HttpResponse` | `PUT` with a body. |
| `HttpClient.delete(url String)` | `HttpResponse` | `DELETE`. |

All throw `HttpError`. `get`, `post`, `put` and `delete` use the default limits, the default TLS options, the default
redirects and the proxy of the environment.

### Redirects

`HttpClient` follows a redirect: a 301, 302, 303, 307 or 308 whose `Location` is not empty. It sends the request that
`Location` asks for and returns the answer to that, following at most 10 redirects, which is 11 requests, unless
`redirects` says otherwise: the limit counts the redirects followed. Any other 3xx, and one of these without a
`Location`, is the response. With `redirects: HttpRedirects.returned`, every redirect is the response.

| Status | Method of the next request | Body |
|--------|----------------------------|------|
| 301, 302 | a `POST` becomes a `GET`; every other method is kept | dropped with a `POST`, else kept |
| 303 | `GET`; a `HEAD` stays a `HEAD` | dropped |
| 307, 308 | kept | kept |

A dropped body takes the `Content-Type`, `Content-Encoding`, `Content-Language` and `Content-Location` fields with it.

`Location` is resolved against the URL of the request that it answered, and a fragment it lacks is taken from that URL.
A byte that its path, query or fragment cannot hold as it is, such as a space, `|` or one that is not ASCII, is
percent-encoded. For a response from a server, `response.answerer()` gives `server(url)` with the final URL.
A relative `Location` keeps the user name and password of your URL in it, so print it with care where yours has them.

A redirect from `http` to `https` is followed, under `tls`. One from `https` to `http` never is: a program that wants it
takes the redirect with `returned` and makes the request itself.

Two URLs are of one origin when their scheme, their host and their port are the same: the host in any case, an IPv6
literal by its address, and the scheme's default port where the URL names none. A redirect to another origin than that
of the request you sent:

- drops `Authorization`, `Cookie`, `Cookie2`, `Proxy-Authorization`, `WWW-Authenticate` and `Proxy-Authenticate`;
- presents no client certificate (`setIdentity`) and verifies the host of its URL, not the name of `setServerName`. The
  rest of `tls`, its trust roots among it, holds for every request.

What one redirect drops stays dropped for the rest of the chain, also when a later one leads back. **Every other field
is sent on**, so a secret in a field of your own, such as `X-Api-Key`, goes to whichever server a redirect names. **So is
the body** where the next request keeps it: a 307 or 308 sends it to the other origin, and so does a 301 or 302 to a
method other than `POST`, from `post` and `put` too. A `Host` you set is kept where `Location` is relative and left out
where it names a host. No `Referer` is added.

A `Location` may name any host, so a server can send the client to an address of its own machine or network, direct even
where the request before it went by a proxy. A program that fetches URLs that it does not trust, or whose fields or body
must not leave the origin it sent them to, takes `HttpRedirects.returned` and judges each `Location` itself.

A redirect that is not followed throws `HttpError.redirectRefused(reason, location)`. `location` is the `Location` as
the server sent it: it is the server's text and may hold anything that a field's value may, so treat it as untrusted.

```maxon
function fetchFrom(url String) returns String
	let response = try HttpClient.get(url) otherwise (error) 'failed'
		return match error 'which'
			redirectRefused(reason, _) gives "redirect refused: {reason.name}"
			proxyFailed(cause) gives "no proxy: {cause.name}"
			tlsFailed(cause) gives "TLS failed: {cause.name}"
			invalidUrl or
			connectFailed or
			sendFailed or
			recvFailed or
			invalidResponse or
			unsupportedScheme or
			timedOut or
			bodyTooLarge gives error.name
		end 'which'
	end 'failed'
	let from = match response.answerer() 'answered'
		server(answering) gives answering.toString()
		program gives url.clone()
	end 'answered'
	return "{response.statusCode().number()} from {from}"
end 'fetchFrom'
```

#### HttpRedirects

What `HttpClient.send` does with a redirect.

```maxon
union HttpRedirects
	returned
	followed(atMost HttpRedirectLimit)
end 'HttpRedirects'
```

| Case | Meaning |
|------|---------|
| `returned` | The redirect is the response. |
| `followed(atMost)` | The redirect is followed, and those that answer it, up to `atMost` of them; `atMost` is 1 to 100. |

#### HttpRedirectRefusal

Why a redirect was not followed.

```maxon
enum HttpRedirectRefusal
	tooMany
	insecure
	invalidLocation
	unsupportedScheme
end 'HttpRedirectRefusal'
```

| Case | Meaning |
|------|---------|
| `tooMany` | The limit's number of redirects was followed already: a longer chain, or a loop. |
| `insecure` | The redirect leads from `https` to `http`. |
| `invalidLocation` | `Location` came on two lines, or is no URL that a request can be made for: a control byte, a bad percent escape, a character ahead of the path that a scheme or an authority cannot hold, no host, or a port that is none. |
| `unsupportedScheme` | The scheme of `Location` is neither `http` nor `https`. |

### HTTPS

An `https` URL is fetched over TLS: the client dials the URL's port (443 by default), runs the handshake, and sends
the request inside the session. The URL's host is the server name sent in the ClientHello (SNI) and the name the
server's certificate must match; an IP address literal is matched against the certificate's IP addresses and
sends no server name. The client offers the ALPN protocol `http/1.1`, whatever `tls` lists. The chain is verified
against the system's trust, at the current time, unless `tls` says otherwise.

`tls` is a [`TlsClientOptions`](#tlsclientoptions), so every option of `TlsClient` applies; a
[redirect](#redirects) to another origin takes neither the name of `setServerName` nor the certificate of
`setIdentity`:

| Option | Effect |
|--------|--------|
| `setTrustedRoots(roots)` | Verify against these DER roots in place of the system's. |
| `setServerName(name)` | Verify and send this name in place of the URL's host. |
| `setIdentity(identity)` | Present this client certificate to a server that asks for one (mutual TLS). |
| `setProtocols(protocols)` | Offer only these TLS versions. |
| `setHandshakeDeadline(milliseconds)` | Bound the handshake by this deadline, or by what remains of the timeout when that is sooner. |
| `setVerificationTime(seconds)` | Check certificates at this Unix time in place of the clock. |

The handshake's deadline is `tls`'s handshake deadline capped at what remains of `HttpClientLimits.timeoutMs`, and
a handshake that outlasts it, or a read that outlasts the timeout, throws `HttpError.timedOut`. Every other TLS failure throws `HttpError.tlsFailed(error)`, which
carries the [`TlsError`](#tlserror): `certificateRejected(reason)` for a chain the client refused (`unknownAuthority`,
`hostnameMismatch`, `expired`), `protocolError` and `peerAlert` for an alert, `truncated` for a connection that
ended without close_notify while a response was still being read, which includes a body that ends with the
connection. A server that requires a client certificate and gets none answers with an alert, which TLS 1.3
delivers on the first read, still as `tlsFailed(peerAlert(certificateRequired))`.

```maxon
function describe(error HttpError) returns String
	return match error 'which'
		tlsFailed(cause) gives "TLS failed: {cause.name}"
		invalidUrl or
		connectFailed or
		sendFailed or
		recvFailed or
		invalidResponse or
		unsupportedScheme or
		timedOut or
		bodyTooLarge gives error.name
		redirectRefused(reason, _) gives "redirect refused: {reason.name}"
		proxyFailed(cause) gives "no proxy: {cause.name}"
	end 'which'
end 'describe'

function main() returns ExitCode
	let request = try HttpRequest.create(HttpMethod.get, url: "https://example.com/") otherwise return 1
	let response = try HttpClient.send(request) otherwise (error) 'failed'
		print("request failed: {describe(error)}\n")
		return 1
	end 'failed'
	print("{response.statusCode().number()} {response.body().byteLength()} bytes\n")
	return 0
end 'main'
```

With a root of your own and a client certificate:

```maxon
function fetch(url String, root ByteArray, identity TlsIdentity) returns String
	var tls = TlsClientOptions.create()
	try tls.setTrustedRoots(RootCertificates from [root.clone()]) otherwise return "no usable root"
	tls.setIdentity(identity)
	let request = try HttpRequest.create(HttpMethod.get, url: url) otherwise return "bad url"
	let response = try HttpClient.send(request, tls: tls) otherwise return "request failed"
	return response.body()
end 'fetch'
```

### Proxies

`HttpClient.send` reaches a server through an HTTP proxy where its `proxy` says so. The proxy itself is reached over
plain `http`, also for an `https` URL. A proxy that is reached over `https`, and a SOCKS proxy, are not supported.

#### HttpProxy

Which proxy a `send` uses.

```maxon
union HttpProxy
	fromEnvironment
	direct
	through(server HttpProxyServer)
end 'HttpProxy'
```

| Case | Meaning |
|------|---------|
| `fromEnvironment` | The default: the proxy that the environment names for the URL, if it names one. `get`, `post`, `put` and `delete` use it. |
| `direct` | No proxy, whatever the environment names. |
| `through(server)` | `server`, for every host, loopback too; `NO_PROXY` is not read. |

With `fromEnvironment`, an `https` URL takes `HTTPS_PROXY` and an `http` URL takes `HTTP_PROXY`, the upper case name
first and then the lower (`https_proxy`, `http_proxy`); an empty variable counts as unset. The value is an address as
`HttpProxyServer.at` takes it. A URL goes direct where its host is `localhost` or a loopback address, or where
`NO_PROXY` (or `no_proxy`) covers it. That variable is a list of entries separated by commas:

| Entry | Covers |
|-------|--------|
| `*` | Every host. |
| `example.com` | That name and every name under it. |
| `.example.com`, `*.example.com` | The names under `example.com`, not the name itself. |
| `10.0.0.5`, `::1` | That address, where the URL names the host by its address. |
| `10.0.0.0/8`, `fd00::/8` | The addresses of that block. |

A name or an address may carry a port (`example.com:8080`, `[::1]:8080`), and then covers that port alone. Names are
compared by their text, in any case: a name is never resolved to be compared with an address. Spaces around an entry are
left out, and an entry of another form, such as a URL or `<local>`, covers nothing.

Only these variables are read: not `ALL_PROXY`, not the proxy settings of the system, and no PAC file.

The variables are read once for each `send`, and each request of a chain of [redirects](#redirects) is then judged by
its own URL, so one may go by a proxy and the next direct.

Under CGI, where `REQUEST_METHOD` is set, a client's `Proxy` header arrives as `HTTP_PROXY`: an `http` URL that would
take a proxy from the environment fails with `proxyFailed(untrustedInCgi)`.

#### HttpProxyServer

A proxy's address, with the user name and password that it is sent.

| Member | Returns | Description |
|--------|---------|-------------|
| `HttpProxyServer.at(url String)` | `HttpProxyServer` | The proxy at `http://host:port`, or `host:port`. The port is 80 where none is named. A user name and password ahead of the host (`http://name:secret@host:port`) are percent-decoded. Throws `HttpError.proxyFailed` with `invalidAddress`, `unsupportedScheme` or `invalidCredentials`. |
| `setCredentials(user String, password String)` | none | Send this user name and password, taken as they are, in place of any of the address. Throws `HttpError.proxyFailed(invalidCredentials)` for a user name with a colon, or for a control byte in either. |

In an address, write the bytes of a user name or password that would end their part of it percent-encoded: `@` as
`%40`, `/` as `%2F`, `?` as `%3F`, `#` as `%23` and `%` itself as `%25`, so the password `p@ss` is
`http://name:p%40ss@host:port`. `setCredentials` takes both as they are. A user name can hold no colon.

The user name and password are sent as Basic credentials (`Proxy-Authorization`), which anyone who reads the
connection to the proxy can decode. A server never receives them. No other scheme is spoken: a proxy that asks for
NTLM, Negotiate or Digest answers 407, which is `proxyFailed(refused(407))`.

```maxon
function proxyTrouble(cause HttpProxyError) returns String
	return match cause 'why'
		refused(status) gives "the proxy answered {status.number()}"
		invalidAddress or
		unsupportedScheme or
		invalidCredentials or
		untrustedInCgi or
		connectFailed gives cause.name
	end 'why'
end 'proxyTrouble'

function fetchThroughProxy(url String, password String) returns String
	var proxy = try HttpProxyServer.at("proxy.example.com:3128") otherwise return "bad proxy address"
	try proxy.setCredentials("build", password: password) otherwise return "bad credentials"
	let request = try HttpRequest.create(HttpMethod.get, url: url) otherwise return "bad url"
	let response = try HttpClient.send(request, proxy: HttpProxy.through(proxy)) otherwise (error) 'failed'
		return match error 'which'
			proxyFailed(cause) gives proxyTrouble(cause)
			redirectRefused or
			tlsFailed or
			invalidUrl or
			connectFailed or
			sendFailed or
			recvFailed or
			invalidResponse or
			unsupportedScheme or
			timedOut or
			bodyTooLarge gives error.name
		end 'which'
	end 'failed'
	return "{response.statusCode().number()}"
end 'fetchThroughProxy'
```

#### What the proxy is sent

For an `http` URL the client sends the proxy the request itself, with the whole URL in its request line
(`GET http://example.com/path HTTP/1.1`), without the URL's user name, password and fragment. For an `https` URL it
asks for a tunnel (`CONNECT example.com:443`) and, on any 2xx, runs TLS through it with the server, under `tls`: the
server's certificate must match the URL's host, and the proxy sees the host and port and no more. The body of another
answer to a `CONNECT` is not read. A byte that the proxy sends behind the head of its 2xx fails the request:
`invalidResponse` where it came with the head, and `tlsFailed` where it reaches the handshake.
`HttpClientLimits.timeoutMs` covers the proxy too.

A `Proxy-Authorization` that you set on a request reaches only a proxy: it is sent on an `http` request to a proxy
that has no credentials of its own, and left out of a direct request, of a `CONNECT` and of everything that goes through
a tunnel. To give a proxy a user name and password, also for an `https` URL, use `setCredentials` or the address.
The user name and password of the proxy are sent with every request that goes by it, those of a chain of
[redirects](#redirects) included, while a `Proxy-Authorization` of yours that a redirect drops stays dropped.

#### HttpProxyError

Why a request did not go by its proxy, carried by `HttpError.proxyFailed`. No case carries the proxy's address, which
may hold a password.

```maxon
union HttpProxyError
	invalidAddress
	unsupportedScheme
	invalidCredentials
	untrustedInCgi
	connectFailed
	refused(status StatusCode)
end 'HttpProxyError'
```

| Case | Meaning |
|------|---------|
| `invalidAddress` | The proxy's address does not parse, names no host or one that [a request may not name](#httpclient), or has a path, a query or a fragment. |
| `unsupportedScheme` | The address is for a proxy that is not reached over plain `http`, such as `https` or SOCKS. |
| `invalidCredentials` | A user name with a colon, or a user name or password with a control byte. |
| `untrustedInCgi` | The environment names a proxy for an `http` URL under CGI. |
| `connectFailed` | No connection to the proxy could be made. |
| `refused(status)` | The proxy answered a `CONNECT` with a status that is no 2xx, or an `http` request with 407. Any other status of an `http` request is the response. |

### HttpClientLimits

| Member | Type | Description |
|--------|------|-------------|
| `HttpClientLimits.create()` | `HttpClientLimits` | The defaults: `timeoutMs` 30000, `maxBodyBytes` `unbounded`. |
| `timeoutMs` | `HttpExchangeDeadlineMs` | Milliseconds for the whole `send`, every connect and every request of a chain of redirects included. `int(1 to 4294967295)`. |
| `maxBodyBytes` | `HttpBodyCap` | The most that the body of the returned response may hold: `unbounded`, or `atMost(bytes HttpByteCap)`. |

### HttpRequest

| Member | Returns | Description |
|--------|---------|-------------|
| `HttpRequest.create(method HttpMethod, url String)` | `HttpRequest` | Throws `HttpError.invalidUrl` where the URL does not parse. Write a character that `URL.parse` refuses, such as a space or one that is not ASCII, percent-encoded. |
| `setHeader(name String, value String)` | — | Set a header, as `HttpHeaders.set` does: throws `HttpFieldError`. |
| `setBody(body String)` | — | Set the body. |
| `method()` | `HttpMethod` | |
| `url()` | `URL` | |
| `headers()` | `HttpHeaders` | |
| `body()` | `String` | |

### HttpResponse

| Member | Returns | Description |
|--------|---------|-------------|
| `HttpResponse.create(code StatusCode, reasonPhrase String, responseHeaders HttpHeaders, responseBody String)` | `HttpResponse` | Build a response. |
| `statusCode()` | `StatusCode` | |
| `reason()` | `String` | The reason phrase, such as `OK`. |
| `headers()` | `HttpHeaders` | |
| `body()` | `String` | |
| `header(name String)` | `String` | Throws `HttpError` when absent. |
| `answerer()` | `HttpAnswerer` | Who supplied this response. |

### HttpAnswerer

| `HttpAnswerer` case | Meaning |
|---|---|
| `program` | The program constructed the response. |
| `server(url URL)` | The server at `url` answered. After a redirect this is the final URL. |

### HttpHeaders

The fields of a head, in name order, a value to a name. A name is one in any case, and no name or value that `set` takes
can end its line or its head.

| Member | Returns | Description |
|--------|---------|-------------|
| `HttpHeaders.create()` | `HttpHeaders` | No fields. |
| `set(name String, value String)` | — | Set a field, replacing the one of its name in any case. Throws `HttpFieldError`: `invalidName` where the name is no token (RFC 9110 section 5.1), `invalidValue` where the value holds a control byte other than a tab, or where a `Host` is not a host and an optional port. |
| `get(name String)` | `String` | The field's value; those of a field that came on several lines joined by `, `, and `Set-Cookie`'s by a line feed. Throws `HttpError` when absent. |
| `has(name String)` | `bool` | Presence test. |
| `remove(name String)` | `bool` | Remove the field; true when there was one. |
| `names()` | `StringArray` | The names of the fields, in lower case and in name order. |

```maxon
function serveOnce(mutates listener TcpListener)
	var conn = try listener.accept() otherwise panic("accept failed")
	_ = try conn.readSome(4096) otherwise panic("read failed")
	_ = try conn.send("HTTP/1.1 200 OK\r\nX-Demo: yes\r\nContent-Length: 2\r\n\r\nhi") otherwise panic("send failed")
	try conn.close() otherwise panic("close failed")
end 'serveOnce'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise panic("bind failed")
	let port = listener.port()
	let server = async serveOnce(listener)
	let response = try HttpClient.get("http://127.0.0.1:{port}/hello") otherwise (e) 'failed'
		print("request failed: {e}\n")
		server.cancel()
		try listener.close() otherwise panic("close failed")
		return 1
	end 'failed'
	await server
	try listener.close() otherwise panic("close failed")
	let demo = try response.header("x-demo") otherwise "absent"
	print("{response.statusCode().number()} {response.reason()} {response.body()} {demo}\n")
	return 0
end 'main'
```

```stdout
200 OK hi yes
```

### HttpMethod

A request's method; each case is the method of its name in capitals.

```maxon
enum HttpMethod
	get
	post
	put
	delete
	head
	patch
	options
end 'HttpMethod'
```

### HttpError

A union, matched and not compared with `==`. `tlsFailed` carries the `TlsError` of a handshake or a TLS session that failed,
and `proxyFailed` the `HttpProxyError` of a request that did not go by its proxy.

```maxon
union HttpError
	invalidUrl
	connectFailed
	sendFailed
	recvFailed
	invalidResponse
	unsupportedScheme
	timedOut
	bodyTooLarge
	tlsFailed(error TlsError)
	redirectRefused(reason HttpRedirectRefusal, location String)
	proxyFailed(error HttpProxyError)
end 'HttpError'
```

| Case | Meaning |
|------|---------|
| `invalidUrl` | The URL does not parse, has no host, or holds a byte that a request's head cannot. |
| `unsupportedScheme` | The URL's scheme is neither `http` nor `https`. |
| `connectFailed` | The connection could not be made: the host did not resolve, or the connection was refused. |
| `sendFailed` | The request could not be sent: the peer closed the connection or the transport failed. |
| `recvFailed` | Reading the response failed. |
| `invalidResponse` | The response is malformed or ends before its body is complete; also what `HttpHeaders.get` and `HttpResponse.header` throw for a header that is absent. |
| `timedOut` | The exchange outlasted `HttpClientLimits.timeoutMs`. |
| `bodyTooLarge` | The body is longer than `HttpClientLimits.maxBodyBytes`. |
| `tlsFailed(error)` | A TLS failure other than a timeout; `error` is the `TlsError`. |
| `redirectRefused(reason, location)` | A [redirect](#redirects) was not followed: `reason` is the `HttpRedirectRefusal`, `location` the `Location` as the server sent it. |
| `proxyFailed(error)` | The request did not go by its [proxy](#proxies): `error` is the `HttpProxyError`. |

### StatusCode

A response's status. `number()` gives the code as an `HttpStatusNumber`, and a status with no named case is `other(code HttpStatusNumber)`.

```maxon
union StatusCode
	ok
	created
	accepted
	noContent
	movedPermanently
	found
	seeOther
	notModified
	temporaryRedirect
	permanentRedirect
	badRequest
	unauthorized
	forbidden
	notFound
	methodNotAllowed
	requestTimeout
	conflict
	gone
	lengthRequired
	payloadTooLarge
	tooManyRequests
	headerFieldsTooLarge
	internalServerError
	notImplemented
	badGateway
	serviceUnavailable
	httpVersionNotSupported
	other(code HttpStatusNumber)
end 'StatusCode'
```

| Member | Returns | Description |
|--------|---------|-------------|
| `number()` | `HttpStatusNumber` | The status number: `ok` 200, `created` 201, `accepted` 202, `noContent` 204, `movedPermanently` 301, `found` 302, `seeOther` 303, `notModified` 304, `temporaryRedirect` 307, `permanentRedirect` 308, `badRequest` 400, `unauthorized` 401, `forbidden` 403, `notFound` 404, `methodNotAllowed` 405, `requestTimeout` 408, `conflict` 409, `gone` 410, `lengthRequired` 411, `payloadTooLarge` 413, `tooManyRequests` 429, `headerFieldsTooLarge` 431, `internalServerError` 500, `notImplemented` 501, `badGateway` 502, `serviceUnavailable` 503, `httpVersionNotSupported` 505, and the number of `other`. |

| Type | Definition |
|------|------------|
| `HttpStatusNumber` | `int(200 to 999)`: a status code's three-digit number; an informational status (1xx) is never a response's. |
| `HttpExchangeDeadlineMs` | `int(1 to 4294967295)`: the milliseconds of an exchange's deadline. |
| `HttpRedirectLimit` | `int(1 to 100)`: the most redirects one `send` follows. |

### HttpBodyCap

The largest response body `HttpClient.send` accepts.

```maxon
union HttpBodyCap
	unbounded
	atMost(bytes HttpByteCap)
end 'HttpBodyCap'
```

### Free functions

| Function | Returns | Description |
|----------|---------|-------------|
| `reasonPhraseOf(code StatusCode)` | `String` | The reason phrase HTTP/1.1 pairs with a status code, such as `Not Found` for 404; empty for `other`. |
| `statusCodeOf(number HttpStatusNumber)` | `StatusCode` | The named case for `number`, or `other(number)`. |

### Header parsing

A header line is `name:value`. The name is an HTTP token, and the value is trimmed of spaces and tabs at both
ends, so a line with no space after its colon is a valid header. A value may hold any byte but a control
character, tab excepted. A line that breaks one of these rules, or has no colon, is malformed: `HttpClient`
reading such a response throws `HttpError.invalidResponse`, and `HttpServer` answers such a request `400`.

A header that arrives more than once is read as one, its values joined by `, ` in arrival order.
`Set-Cookie` values are joined by a line feed, since a cookie's own value can hold a comma.
`Content-Length` repeated is malformed, whether its values are equal or not.
A request with more than one `Host` line is malformed.

A line that opens with a space or tab continues the header above it (obsolete line folding). In both a request and a response
it is joined to that header with one space before the value is read, and the header still counts as one line; a folded line
with no header above it (first after the start line, or first in a trailer section) is malformed.

A `Host` header set with `HttpRequest.setHeader` is sent as set, and is a host and an optional port alone: the URL's
authority supplies `Host` only when the caller set none.

A request's `Host` line leads its head, and the fields the client states itself follow it. The caller's other fields
are written in name order, by the names' bytes without regard to case, whatever order they were set in; so are a
response's, after those its head states. A head states its body's length itself, so a caller's `Content-Length` and
`Transfer-Encoding` are left out of it: give the body as it is, unframed.

## HttpServer

An HTTP/1.1 server over a listening socket, on the same green-thread scheduler `TcpClient` and `HttpClient` run on,
serving HTTPS when it is bound with `bindTls`. Its connections are services that read their sockets by readiness, so an
idle connection holds no green thread. A connection is kept alive after an answer, and a request's body, framed by
`Content-Length` or chunked, is read whole before the handler is called, up to the configured cap. Framing is strict: a
request that breaks it is refused with the status the RFC names (400, 408, 413, 414, 417, 431, 501 or 505) before the handler
runs. Every answer carries a `Date` field.

A handler answers through a linear exchange and returns the token the answer gives, so answering twice, or not at all, is
refused at compile time:

```maxon
type Hello implements HttpHandler
	let greeting as String

	static function create(greeting String) returns Hello
		return Hello{greeting: greeting.clone()}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		let target = exchange.request.target()
		return exchange.respondWith(StatusCode.ok, body: "{greeting} {target}", contentType: HttpFieldValue.plainText)
	end 'handle'
end 'Hello'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise panic("bind failed")
	let port = server.port()
	let serving = server.serve(freeze(Hello.create("hello")))
	let response = try HttpClient.get("http://127.0.0.1:{port}/world") otherwise panic("request failed")
	print("{response.statusCode().number()} {response.body()}\n")
	serving.stop(1000)
	return 0
end 'main'
```

```stdout
200 hello /world
```

### HttpServer

An `HttpServer` is a bound listener that is not yet serving. It holds the listening socket, so it is ended by `serve` or
`close`.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `HttpServer.bind(host String, port NetworkPort)` | `HttpServer` | `NetworkError` | Bind and listen. `port: 0` takes whichever free port the kernel gives. |
| `HttpServer.bindTls(host String, port NetworkPort, options TlsServerOptions)` | `HttpServer` | `TlsError` | Bind and serve HTTPS: each accepted connection runs the TLS handshake under `options` before its request is read, offering the ALPN protocol `http/1.1`. See [HTTPS](#https-server). |
| `port()` | `NetworkPort` | — | The port this server is bound to. |
| `serve(destructs self, consumes handler frozen with HttpHandler, config ServerConfig = ServerConfig.create())` | `HttpServing` | — | Serve the connections that come, each a service of its own under `config`, until `stop` on what this gives. Every connection calls `handler`, which they share frozen, for each request it reads. |
| `close(destructs self)` | — | — | Stop listening and release the port, serving nothing. |

The handler is one read-only value every connection reads at once, so `serve` takes it `frozen with HttpHandler`: build it
with `freeze(...)`. State the connections share lives in a [service](LANGUAGE_REFERENCE.md#services--spawn) the handler
holds a handle to.

### HttpServing

An `HttpServing` holds the owner of the server's accept loop, so it cannot be dropped: a program ends it with `wait()` or
`stop(deadlineMs)` before `main` returns. A `stop` stops the server too in a coroutine that was asked to stop or cancelled.

| Member | Returns | Description |
|--------|---------|-------------|
| `stop(destructs self, deadlineMs SocketDeadlineMs)` | — | Close the listener at once and an idle connection at once; a connection busy with a request finishes its answer and closes. One still open `deadlineMs` after the stop is closed then. Returns once every connection has ended. |
| `wait(destructs self)` | — | Wait until the server has stopped. Nothing but a stop ends a server, so a `wait()` serves for as long as the process runs. |

### ServerConfig

`ServerConfig.create()` gives the defaults, sized for clients that misbehave by bug, not for attackers; its fields are
public and `var`.

| Member | Returns | Description |
|--------|---------|-------------|
| `ServerConfig.create()` | `ServerConfig` | The defaults of the fields below. |

| Field | Type | Default | Meaning |
|-------|------|---------|---------|
| `headDeadlineMs` | `SocketDeadlineMs` | 10000 | A request's head must have arrived this long after the connection opened, or after its first byte past an idle wait: 408 and a close otherwise. |
| `maxHeadBytes` | `HttpByteCap` | 32768 | The most bytes of a request's head: 431 past it. |
| `maxRequestLineBytes` | `HttpByteCap` | 8192 | The most bytes of a request line: 414 past it. |
| `maxHeaderCount` | `Count` | 100 | The most header lines: 431 past it. |
| `bodyDeadlineMs` | `SocketDeadlineMs` | 60000 | A request's body must have arrived this long after its head: 408 and a close otherwise. |
| `maxBodyBytes` | `HttpByteCap` | 1048576 | The most bytes of a request's body: 413 and a close past it. |
| `writeDeadlineMs` | `SocketDeadlineMs` | 60000 | A send that makes no progress for this long fails, and the connection closes. |
| `idleTimeoutMs` | `SocketDeadlineMs` | 75000 | A kept-alive connection with no request coming is closed after this long. |
| `lingerMs`, `lingerBytes` | `SocketDeadlineMs`, `HttpByteCap` | 500, 262144 | A connection closed with bytes still coming reads and drops them for at most this long and this many bytes first, so the close does not reset the answer. |
| `maxConnections` | `ConnectionCap` | `unlimited` | `unlimited` or `atMost(connections)`: at the cap the server accepts no more until one ends, and the kernel's backlog holds the rest. |

These deadlines bound the waits on a connection. None of them interrupts a running handler.

### ConnectionCap

How many connections a server keeps open at once. At the cap it accepts no more until one ends, and the kernel's backlog holds the rest.

```maxon
union ConnectionCap
	unlimited
	atMost(connections Count)
end 'ConnectionCap'
```

### HTTPS server

`HttpServer.bindTls(host, port:, options:)` takes the [`TlsServerOptions`](#tlsserveroptions) of a
[`TlsListener`](#tlslistener): the identity it presents, the TLS versions, and whether clients are asked for a
certificate (`requestClientCertificates`) or must present one (`requireClientCertificates`). The server offers the ALPN
protocol `http/1.1` whatever `options` lists, so a client that offers only other protocols (`h2`) is refused by the
handshake, and a client that offers none is served. The handshake runs under the head deadline, a failure sends its alert
and closes, and a peer's close_notify is the end of the connection. A handler reads what the handshake settled, and the chain
a client presented, from [`exchange.security()`](#httpexchange).

### Requests

A request line is `METHOD target HTTP/x.y`. An unknown method is 501, and so is one of more than 34 bytes, and a transfer
coding other than `chunked` before a last `chunked`; a version other than 1 is 505, and an expectation other
than `100-continue` is 417; `Expect: 100-continue` is answered `100 Continue` once the server would wait for the body, and not
where any of it came with the head, however the reads split what came. The target is handed to
the handler as it was sent, in `exchange.request.target()`. An absolute-form target (`http://example.com/a`) names the request's
host itself (RFC 9112 section 3.2.2): the value of the head's `Host` is then the target's authority, whatever `Host` came.
An HTTP/1.0 request with such a target may carry no `Host`, and its head then has none: the host is in `target()` alone.
Up to four empty lines ahead of the request line are skipped. Header lines follow [Header parsing](#header-parsing).

Framing is strict. Each of these is a 400: a bare CR or LF, a folded first header line, whitespace before a colon, two
`Content-Length` lines even where they are equal, `Content-Length` beside `Transfer-Encoding`, an empty member of a
`Transfer-Encoding` list, and an HTTP/1.0 request with a `Transfer-Encoding`.

HTTP/1.1 requires exactly one `Host` field. HTTP/1.0 permits it to be absent. The value must contain a nonempty
host name, an IPv4 address or a bracketed IPv6 or IPvFuture literal. An optional port follows a colon and may be
empty or a decimal number from 0 to 65535, as in `Host: [::1]:8080`. If `Host` is missing when required, repeated
or malformed, the server answers `400 Bad Request` before calling the handler.

### RequestHead

A request's head, over its bytes: the handler reads it from `exchange.request`.

| `RequestHead` member | Returns | Description |
|----------------------|---------|-------------|
| `method` | `HttpMethod` | The method. |
| `minorVersion` | `Count` | 0 or 1; a minor version above 1 is read as 1. |
| `framing` | `BodyFraming` | `none`, `length(bytes)` or `chunked`. |
| `closes` | `bool` | Whether the connection closes after the answer. |
| `expectsContinue` | `bool` | Whether the request asked to be told to send its body. |
| `target()` | `String` | The request target, as it was sent. |
| `fieldCount()`, `fieldName(at)`, `fieldValue(at)` | `Count`, `HttpFieldName`, `HttpFieldValue` | The field lines in the order they came, walked with `for i in 0 upto head.fieldCount()`; nothing is allocated until a name or value is asked for. |
| `field(name HttpFieldName)` | `String` | The values of matching lines joined by `, `. Matches names without regard to case. `Host` is the authority of an absolute-form target. Throws `HttpFieldError.absent` if the field is missing. |
| `hasField(name HttpFieldName)` | `bool` | Whether the head has a field of that name; allocates nothing. |

### BodyFraming

How a request's body is framed: none, a length, or chunks (RFC 9112 section 7.1), whose length is known once the last has come.

```maxon
union BodyFraming
	none
	length(bytes Count)
	chunked
end 'BodyFraming'
```

### HeadParse

What reading a head out of the bytes that have come found: the head and the count of bytes it took, more to wait for, or a request to refuse with a status.

```maxon
union HeadParse
	parsed(head RequestHead, through Count)
	needsMore
	refused(status StatusCode)
end 'HeadParse'
```

The server reads each head with `parseRequestHead`, which a program can call on bytes of its own:

| Function | Returns | Description |
|----------|---------|-------------|
| `parseRequestHead(bytes ByteArray, from Count, maxHead Count, maxLine Count, maxFields Count, mutates fields HeadFields)` | `HeadParse` | Read a request's head out of `bytes` from `from`, the bytes before it being those of requests already read: `parsed(head, through)`, where `through` is where the head ends; `needsMore`; or `refused(status)`, a 431 past `maxHead` bytes of head or `maxFields` field lines and a 414 past `maxLine` of request line. Its field lines are read into `fields`, whose room each parse into it reuses, and the head keeps a copy of its own. |

### HeadFields

The fields of a request's head as `parseRequestHead` reads them, kept from one request to the next: a connection holds one, so their room is made once, and each head read into it keeps a copy of its own.

| Member | Returns | Description |
|--------|---------|-------------|
| `HeadFields.create()` | `HeadFields` | None yet, with room for a few field lines: `var fields = HeadFields.create()`, then `parseRequestHead(bytes, from: 0, maxHead: 32768, maxLine: 8192, maxFields: 100, fields: fields)` for each request. |

### HttpExchange

An `HttpExchange` owns the request and the connection's socket for the handler's call. Each way to answer consumes it and
gives the one `HttpAnswered` the handler returns. A send that fails is the connection's, which closes, so answering
throws nothing.

| Member | Returns | Description |
|--------|---------|-------------|
| `request` | `RequestHead` | The request's head. |
| `requestBody` | `ByteArray` | The request's body, whole, read up to `ServerConfig.maxBodyBytes`. |
| `security(mutates self)` | `HttpConnectionSecurity` | What the connection the request arrived on settled: `plaintext` over a plain connection, and over TLS the protocol and cipher suite negotiated, the ALPN protocol and the chain the client presented. It reads the exchange without answering it, and throws nothing: the handshake has completed by the time a request is read. |
| `respond(consumes self, answer HttpAnswer)` | `HttpAnswered` | Answer with `answer`: its status, with the status's reason, its fields and its body. The connection states the body's length and whether the connection is kept, where the [fields](#httpfields) do not. A body on a status that has none (204, 304) is left out, as the answer to a `HEAD` leaves out every body. |
| `respondWith(consumes self, code StatusCode, body String, contentType HttpFieldValue)` | `HttpAnswered` | Answer with `code`, its reason phrase and `body` of the type `contentType`. |
| `fail(consumes self, code StatusCode)` | `HttpAnswered` | Answer with `code` and no body: `return exchange.fail(StatusCode.internalServerError)`. |
| `respondFile(consumes self, consumes opened FileStreamReader, contentType HttpFieldValue)` | `HttpAnswered` | Answer 200 with the rest of an open file, sent by the system's file send, its length read from the open file. Exactly that many bytes are sent, whatever becomes of the file meanwhile: of one that grows no more goes, and one that has become shorter ends the connection after what it had. A file whose size the system gives as 0, as those of Linux's `/proc`, is answered with an empty body. The file is closed within the call. |
| `abandon(consumes self)` | `HttpAnswered` | Close the connection with no answer. |
| `respondLater(consumes self)` | `(HttpResponder, HttpAnswered)` | Defer the answer: the handler returns the `HttpAnswered`, and whoever holds the `HttpResponder` answers later. The connection reads nothing more until then. |
| `respondLaterWatching(consumes self, consumes clientGone services.PostedMessage)` | `(HttpResponder, HttpAnswered)` | Defer the answer as `respondLater` does, and post `clientGone` once if the client goes first ([A client that goes](#a-client-that-goes)). |

#### A client that goes

`respondLaterWatching` takes a message of a service, made by the handle's `post`, and the connection posts it at most
once: when the client's input ends or fails, or when a write of the answer's stream fails. A client that only shuts its
sending, and still reads, counts as gone, so the message says that no more will come from the client, not that an answer
cannot reach it: end the responder or the stream all the same. The message is dropped unposted where the answer, or the
stream's end, reaches the connection first, and where the server's stop closes the connection. One already posted as the
answer is sent may still come, so a service ignores the news of a request it has answered.

<!-- within:
typealias JobKey = int(0 to 1000000)

service Jobs has stopPolicy Drain
	var gone as Count

	static function create() returns Self
		return Self{gone: 0}
	end 'create'

	export function run(key JobKey, consumes responder HttpResponder) has backlogPolicy Keep
		responder.respondWith(StatusCode.ok, body: "{key}", contentType: HttpFieldValue.plainText)
	end 'run'

	export function clientGone(mutates self, key JobKey)
		self.gone = try self.gone + 1 otherwise 0
		print("gone {key}\n")
	end 'clientGone'
end 'Jobs'

type Work implements HttpHandler
	let jobs as Jobs.handle

	static function create(jobs Jobs.handle) returns Self
		return Self{jobs: jobs.clone()}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		let key = 1 as JobKey
		...
	end 'handle'
end 'Work'
-->
```maxon fragment
let (responder, answered) = exchange.respondLaterWatching(self.jobs.post(Jobs.Message.clientGone(key)))
try self.jobs.run(key, responder: responder) otherwise (failure) 'unsent'
	match consumes failure 'why'
		serviceStopped(_, unsent) then unsent.fail(StatusCode.serviceUnavailable)
		cancelled(_, unsent) then unsent.fail(StatusCode.serviceUnavailable)
	end 'why'
end 'unsent'
return answered
```

While it waits, the connection reads what the client sends and keeps it for after the answer, so a pipelined request is
answered next. It keeps up to `maxHeadBytes` and `maxBodyBytes` together; past that it reads no more until the answer
ends, and the end of that client's input is not noticed, though a failed write of a stream still is.

### HttpConnectionSecurity

What a handler can tell of the connection a request arrived on, from `exchange.security()`.

```maxon
public union HttpConnectionSecurity
	plaintext
	tls(protocol TlsProtocol, cipherSuite TlsCipherSuite, applicationProtocol TlsApplicationProtocol, peerCertificates ByteArrays)
end 'HttpConnectionSecurity'
```

| Case | Meaning |
|------|---------|
| `plaintext` | The request arrived over a plain connection. |
| `tls(protocol, cipherSuite, applicationProtocol, peerCertificates)` | The request arrived over TLS: the [`TlsProtocol`](#tlsprotocol) and [`TlsCipherSuite`](#tlsciphersuite) negotiated, the ALPN protocol (`TlsApplicationProtocol`: `negotiated(name)` or `unnegotiated`), and the DER chain the client presented in the order sent, empty for a client that presented none. |

### HttpAnswer

A server's answer to a request: a final status, its fields and its body. Its reason is the status's own (`reasonPhraseOf`), its length and `Connection` field are the connection's to state, and a body on a status that has none (204, 304) is not sent, so every answer can be sent as it is.

| Member | Returns | Description |
|--------|---------|-------------|
| `HttpAnswer.create(status StatusCode, fields HttpFields, body String)` | `HttpAnswer` | An answer of `status` with `fields` and `body`. |
| `status` | `StatusCode` | The answer's status. |
| `fields` | `HttpFields` | The answer's fields. |
| `body` | `String` | The answer's body. |

### HttpFields

The fields of an answer, each sent as one line, in name order (by the names' bytes, without regard to case), those of
one name in the order they were added.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `HttpFields.create()` | `HttpFields` | — | No fields. |
| `add(mutates self, name HttpFieldName, value HttpFieldValue)` | — | — | Add a field, after those of its name added before it. |

The connection writes some fields itself. Where a handler adds one of them, it is sent as given, in place of the
connection's:

| HTTP field | What the handler's does |
|-------|-------------------------|
| `Date` | Replaces the time the answer is sent. |
| `Content-Length` | Replaces the length of the body. The parts of a stream then go as they are, not as chunks, and the connection is kept after them. |
| `Transfer-Encoding` | Replaces the length or the coding the connection would state. A whole body is sent as given, so the handler encodes it; the parts of a stream are still sent as chunks, to a client of HTTP/1.1. |
| `Connection` | Replaces what the connection says of itself. With the option `close`, the connection closes after the answer. |

Nothing checks such a field against the answer. A length that is not the body's, or a coding that the body does not have,
makes a client misread the answer and those after it on the connection, and so may a proxy that shares the connection
between clients.

### HttpFieldError

Why a field could not be made or read.

```maxon
enum HttpFieldError implements Error
	invalidName
	invalidValue
	absent
end 'HttpFieldError'
```

| Case | Meaning |
|------|---------|
| `invalidName` | A field's name holds a byte that is no token's (RFC 9110 section 5.1), or none. |
| `invalidValue` | A field's value holds a control byte other than a tab (RFC 9110 section 5.5), or a `Host` is not a host and an optional port (section 7.2). |
| `absent` | `RequestHead.field` found no field of that name. |

### HttpFieldName

A field's name (RFC 9110 section 5.1): a common one, or `custom` with its text. It implements `Equatable`, `Hashable` and `InitableFromStringLiteral`, so `HttpFieldName from "X-Made-By"` is the door of a literal, which panics where `of` would throw. Either door gives the common case for text that spells one in any case, so `HttpFieldName from "content-type"` is `HttpFieldName.contentType`, and a custom name equals another and hashes as it does whatever their case.

<!-- within:
...

extension HttpFieldName
	function equals(other HttpFieldName) returns bool
		return self.ordinal == other.ordinal
	end 'equals'

	function hash() returns HashValue
		return self.ordinal.hash()
	end 'hash'
end 'HttpFieldName'
-->
```maxon fragment
union HttpFieldName implements Equatable, Hashable, InitableFromStringLiteral
	accept
	acceptEncoding
	acceptLanguage
	authorization
	cacheControl
	connection
	contentDisposition
	contentEncoding
	contentLength
	contentType
	cookie
	date
	etag
	expires
	host
	ifModifiedSince
	ifNoneMatch
	lastModified
	location
	origin
	range
	referer
	server
	setCookie
	transferEncoding
	userAgent
	vary
	xForwardedFor
	custom(name HttpCustomName)
end 'HttpFieldName'
```

Each common case is the field of its name as RFC 9110 spells it: `accept` is `Accept`, `etag` is `ETag`, `ifModifiedSince` is `If-Modified-Since`, `referer` is `Referer`, `xForwardedFor` is `X-Forwarded-For`.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `HttpFieldName.of(name String)` | `HttpFieldName` | `HttpFieldError` | The name `name`, or `invalidName` where it is empty or holds a byte that is no token's; the common case where it spells a common name, in any case. |
| `name()` | `String` | — | The name as it is sent: a common one's usual spelling, a custom one's text. |
| `equals(other HttpFieldName)` | `bool` | — | Whether `other` is the same name: the same common case, or two custom names whose text is the same without regard to case. |
| `hash()` | `HashValue` | — | A hash that equal names share. |

### HttpFieldValue

A field's value (RFC 9110 section 5.5): a common one, the content types each with its usual charset, or `text` with its text. It implements `Equatable`, `Hashable` and `InitableFromStringLiteral`; `HttpFieldValue from "max-age=60"` is the door of a literal, which panics where `of` would throw, and either door gives the common case for text that is a common value exactly.

<!-- within:
...

extension HttpFieldValue
	function equals(other HttpFieldValue) returns bool
		return self.ordinal == other.ordinal
	end 'equals'

	function hash() returns HashValue
		return self.ordinal.hash()
	end 'hash'
end 'HttpFieldValue'
-->
```maxon fragment
union HttpFieldValue implements Equatable, Hashable, InitableFromStringLiteral
	plainText
	html
	css
	javascript
	json
	octetStream
	formUrlEncoded
	noCache
	noStore
	text(value HttpCustomValue)
end 'HttpFieldValue'
```

The common cases are the values `text/plain; charset=utf-8`, `text/html; charset=utf-8`, `text/css; charset=utf-8`, `text/javascript; charset=utf-8`, `application/json`, `application/octet-stream`, `application/x-www-form-urlencoded`, `no-cache` and `no-store`, in that order.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `HttpFieldValue.of(value String)` | `HttpFieldValue` | `HttpFieldError` | The value `value`, or `invalidValue` where it holds a CR, an LF or a NUL; the common case where it is a common value. |
| `value()` | `String` | — | The value as it is sent. |
| `equals(other HttpFieldValue)` | `bool` | — | Whether `other` is the same value: the same common case, or two values of the same text. |
| `hash()` | `HashValue` | — | A hash that equal values share. |

| Type | Definition |
|------|------------|
| `HttpCustomName` | The text of a field's name that is no common one: token bytes only, as it is sent, compared and hashed without regard to case. Only `HttpFieldName.of` and `HttpFieldName from` make one. |
| `HttpCustomValue` | The text of a field's value that is no common one: no CR, LF or NUL. Only `HttpFieldValue.of` and `HttpFieldValue from` make one. |

### HttpResponder

`exchange.respondLater()` and `exchange.respondLaterWatching(clientGone)` return an `HttpResponder`, the right to answer one
request later and the duty to. It is linear: each of `respond(answer)`, `respondWith(code, body:, contentType:)`,
`fail(code)`, `openStream(code, fields:)` and `abandon()` ends it, once, so dropping it unanswered is refused at compile
time. An answer is a message to the connection that keeps no reply, so it never waits and any message may send it; a
coroutine that was asked to stop or cancelled sends it too. An answer to a connection that has ended goes nowhere.

| Member | Returns | Description |
|--------|---------|-------------|
| `respond(destructs self, answer HttpAnswer)` | — | Answer with `answer`, as `HttpExchange.respond` does. |
| `respondWith(destructs self, code StatusCode, body String, contentType HttpFieldValue)` | — | Answer with `code`, its reason phrase, and `body` of the type `contentType`, as `HttpExchange.respondWith` does. |
| `fail(destructs self, code StatusCode)` | — | Answer with `code` and its reason phrase, and no body. |
| `openStream(destructs self, code StatusCode, fields HttpFields)` | `HttpStream` | Answer with `code`, `fields` and a body sent in parts ([HttpStream](#httpstream)). |
| `abandon(destructs self)` | — | Close the connection with no answer. |

### HttpStream

`responder.openStream(code, fields:)` starts an answer whose body comes in parts. The connection writes the head at once,
with `Transfer-Encoding: chunked` and no `Content-Length`, and then each part as a chunk of its own as it is sent. A
client of HTTP/1.0 takes no transfer coding: its parts go as they are and the connection closes where the body ends. Where `fields`
state a `Content-Length`, the parts go as they are, and are to come to that many bytes together. The
answer to a `HEAD`, and one of a status that has no content (204, 304), is the head alone, and its parts are dropped.

An `HttpStream` is linear: `finish()` or `abandon()` ends it, once, so dropping it unfinished is refused at compile time.

| Member | Returns | Description |
|--------|---------|-------------|
| `send(mutates self, text String)` | — | Send `text` as the next part of the body. Empty text sends nothing. |
| `finish(destructs self)` | — | End the body whole. The connection is kept as after any answer. |
| `abandon(destructs self)` | — | Close the connection with the body unfinished, which a client of HTTP/1.1 can tell by the missing last chunk. A client of HTTP/1.0 reads the close as the end of the body. |

Every call is a message to the connection that keeps no reply, and the connection writes the parts in the order they were
sent, joining none. A client that reads slowly slows the sending service once some tens of messages wait at the
connection; one that takes nothing for `ServerConfig.writeDeadlineMs` fails the write, and no more is written. A `send`
from a coroutine that was cancelled is refused where the connection is behind: nothing more is sent then, and the stream
ends as `abandon` ends it. What is sent to a connection that has ended goes nowhere. A server's `stop` lets a stream go on
until its deadline, and then closes it as it stands; the parts already waiting at the connection are written first, each
under `writeDeadlineMs`, so a client that reads slowly or not at all can hold the close past the stop's deadline.

### HttpHandler

| Requirement | Description |
|-------------|-------------|
| `admit(head RequestHead)` returns `HttpAdmission` | Decide on the parsed head before the body size check, any `100 Continue` and any read of the body. |
| `handle(consumes exchange HttpExchange)` returns `HttpAnswered` | Answer one exchange. It throws nothing: a handler answers its own failures. |

`HttpHandler` requires `service`, so a connection may call it. Neither method waits on another service. A handler is shared,
frozen, by every connection of its server, and is read only.

### HttpAdmission

```maxon
union HttpAdmission
	accepted
	refused(answer HttpAnswer)
end 'HttpAdmission'
```

Return `HttpAdmission.accepted` to let the connection read the body and call `handle` on a complete request.
Return `HttpAdmission.refused(answer)` to send the answer immediately and skip `handle`. If the request
declares a nonempty body or uses chunked framing, the connection lingers and closes after sending the answer.
Otherwise the usual keep-alive rules apply.

### HttpServerError

The failure of `httpBuildResponseHead`, and the cases of a server's connections that a handler's own code may name.

```maxon
union HttpServerError implements Error
	acceptFailed
	malformedRequest
	headersTooLarge
	bodyTooLarge
	unsupportedTransferEncoding
	readTimedOut
	connectionClosed
	sendFailed
	listenerClosed
	acceptTimedOut
	alreadyResponded
	unsupportedMethod
	unsupportedVersion
	acceptInterrupted
	invalidResponse
	deferralUnavailable
	tlsFailed(error TlsError)
end 'HttpServerError'
```

| Case | Meaning |
|------|---------|
| `invalidResponse` | A response that cannot be sent: a body on a status that has none, or a reason phrase or header that holds a byte that would end its line. |
| `acceptFailed`, `malformedRequest`, `headersTooLarge`, `bodyTooLarge`, `unsupportedTransferEncoding`, `readTimedOut`, `connectionClosed`, `sendFailed`, `listenerClosed`, `acceptTimedOut`, `alreadyResponded`, `unsupportedMethod`, `unsupportedVersion`, `acceptInterrupted`, `deferralUnavailable`, `tlsFailed(error)` | The failures of a server's connections and of reading a request. No public function throws them. |

The head of a response, for a program that serves HTTP over a transport of its own:

| Function | Returns | Throws | Description |
|----------|---------|--------|-------------|
| `httpBuildResponseHead(response HttpResponse)` | `String` | `HttpServerError` | The head of `response` as it is sent: `HTTP/1.1`, its status and reason, `Content-Length` where the status has a body, `Connection: close`, and its fields in name order, then the empty line. `invalidResponse` where it cannot be sent. |

## URL

`URL` parses, prints and resolves URI references following RFC 3986. It implements `Equatable` and
`Stringable`.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `URL.parse(input String)` | `URL` | `URLError` | Parse an absolute URL or a relative reference, with the spaces, tabs and line ends at its ends left out. Each part holds only the characters that RFC 3986 lets it hold: a control character, a space, `"`, `<`, `>`, `\`, `^`, `` ` ``, `{`, `\|`, `}`, a `[` or `]` outside an IP literal and a character that is not ASCII are refused, so write them percent-encoded. Of several faults, the one in the first part is thrown. |
| `URL.resolve(base URL, reference String)` | `URL` | `URLError` | Resolve `reference` against `base` (RFC 3986 section 5). The URL is the one its `toString()` parses to: a path that starts with two slashes and has no authority before it, which the text would name, is given `/.` before it (`/.//a`). |
| `scheme` | `String` | — | A field: `""` for a relative reference. |
| `path` | `String` | — | A field: always present, possibly empty. |
| `host()` | `String` | `URLError.fieldNotPresent` | The host with an IP literal's brackets removed: `::1` for `http://[::1]/`, the address a socket connects to. |
| `authorityHost()` | `String` | `URLError.fieldNotPresent` | The host as the authority spells it, an IP literal keeping its brackets: `[::1]`. It is what `toString()` writes and what a `Host` header carries. |
| `port()` | `int(0 to 65535)` | `URLError.fieldNotPresent` | |
| `userinfo()` | `String` | `URLError.fieldNotPresent` | The part before `@`. |
| `query()` | `String` | `URLError.fieldNotPresent` | Without the `?`. |
| `fragment()` | `String` | `URLError.fieldNotPresent` | Without the `#`. |
| `toString()` | `String` | — | The serialized URL. |
| `equals(other URL)` | `bool` | — | Component-wise equality. |

### URLError

```maxon
enum URLError implements Error
	invalidScheme
	invalidHost
	invalidPort
	invalidEncoding
	emptyInput
	relativeWithoutBase
	fieldNotPresent
	invalidPath
end 'URLError'
```

| Case | Meaning |
|------|---------|
| `emptyInput` | The input is empty or only spaces, tabs and line ends |
| `invalidScheme` | The scheme does not start with a letter or has invalid characters |
| `invalidHost` | A host outside RFC 3986's grammar: a character a host cannot hold (a space, say), four numbers that are no IPv4 address (`256.1.1.1`, `01.2.3.4`), an IP literal that is unclosed or an invalid IPv6 or IPvFuture address, or text between `]` and the port |
| `invalidPort` | A port holding a non-digit, or above 65535 |
| `invalidEncoding` | Malformed percent-encoding, such as `%GG`, or a character that a user name, a query or a fragment cannot hold as it is |
| `relativeWithoutBase` | `resolve` was given a schemeless base |
| `fieldNotPresent` | An accessor was called for a component the URL lacks |
| `invalidPath` | A character that a path cannot hold as it is, such as a space |

```maxon
function main() returns ExitCode
	let url = try URL.parse("https://user@example.com:8080/a/b?q=1#top") otherwise return 1
	let host = try url.host() otherwise ""
	let port = try url.port() otherwise 0
	let query = try url.query() otherwise ""
	print("{url.scheme} {host} {port} {url.path} {query} {url}\n")
	let base = try URL.parse("http://a/b/c/d?q") otherwise return 1
	let resolved = try URL.resolve(base, reference: "../g") otherwise return 1
	let mail = try URL.parse("mailto:someone@example.com") otherwise return 1
	let mailHost = try mail.host() otherwise "no host"
	print("{resolved} {mailHost}\n")
	return 0
end 'main'
```

```stdout
https example.com 8080 /a/b q=1 https://user@example.com:8080/a/b?q=1#top
http://a/b/g no host
```

## PercentEncoding

`PercentEncoding` writes bytes as RFC 3986's percent-encoding, `%` and two uppercase hex digits, and reads it back.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `PercentEncoding.encodePath(path String)` | `String` | — | `path` as the path of a URL has it: the unreserved characters, the sub-delimiters, `:`, `@` and `/` as they are, and every other byte percent-encoded. |
| `PercentEncoding.encode(bytes ArrayView with Byte, keeping PercentKept)` | `String` | — | `bytes` with each byte that `keeping` refuses percent-encoded. `keeping` is to refuse `%`, so that the text decodes to `bytes`. |
| `PercentEncoding.appendEscape(byte Byte, mutates into ByteArray)` | — | — | Appends the escape of `byte` to `into`. |
| `PercentEncoding.decode(bytes ArrayView with Byte)` | `ByteArray` | `PercentDecodeError` | The bytes that `bytes` spells: each escape as its byte and every other byte, `+` among them, as it is. |

### PercentDecodeError

| `PercentDecodeError` case | When |
|---------------------------|------|
| `invalidEscape(at Count)` | The `%` at `at` is not followed by two hex digits. |

```maxon
function main() returns ExitCode
	let encoded = PercentEncoding.encodePath("/a b/50%/é")
	let decoded = try PercentEncoding.decode(encoded.toByteArray()) otherwise return 1
	print("{encoded}\n{String.from(decoded)}\n")
	return 0
end 'main'
```

```stdout
/a%20b/50%25/%C3%A9
/a b/50%/é
```

## Json

An RFC 8259 JSON parser and serializer. A `JsonDoc` owns a flat arena of `JsonNode`s; an array or object
refers to its children by `JsonNodeId`. Walk a document through the `JsonDoc` accessors.

### Json

| Method | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Json.parse(text String)` | `JsonDoc` | `JsonError` | Parse a document; `doc.root` is the top-level value. A number reads as the float nearest its decimal value and keeps its text (`numberText`); one too large for a float is `numberOverflow`, and one too small reads as zero. Arrays and objects nest at most 512 deep, counted together, and one more is `nestedTooDeeply`. A string holds UTF-8 alone. A byte order mark before the document is skipped. |
| `Json.stringify(doc JsonDoc)` | `String` | `JsonWriteError` | Compact output of the tree at `doc.root`. A value that JSON cannot hold is refused. What `Json.parse` gave, unchanged, never is. A number parsed without a fraction or an exponent is written with the digits it had; any other is written from its `numberValue`. |
| `Json.stringifyPrettyNode(doc JsonDoc, root JsonNodeId)` | `String` | `JsonWriteError` | Indented output (two spaces per level) of the subtree at `root`, refused as `stringify` refuses. |
| `Json.quote(text String)` | `String` | `JsonQuoteError` | `text` as one quoted JSON string value, with `"`, `\` and control characters escaped. A `text` that is not UTF-8 is refused. |
| `Json.appendQuoted(text String, mutates into ByteArray)` | — | `JsonQuoteError` | `Json.quote(text)` written after the bytes of `into`, with no `String` made. Where it throws, `into` is as it was. |

### JsonDoc

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `JsonDoc.create()` | `JsonDoc` | — | An empty document. |
| `nodes` | field, `Array with JsonNode` | — | The arena. |
| `root` | field, `JsonNodeId` | — | The top-level node's id, set by a parse. For an array or object it is the last node added, because children are added before their parent. Assign it when building. |
| `add(consumes node JsonNode)` | `JsonNodeId` | — | Move the node into the arena and return its id. |
| `get(id JsonNodeId)` | `borrowed JsonNode` | — | The node, lent in place (`clone()` it to keep a copy); an id outside the arena panics. |
| `rootKind()` | `JsonKind` | — | The kind of the root node. |
| `getChild(parent JsonNodeId, key String)` | `JsonNodeId` | `JsonAccessError` | An object member's id: `notObject` or `missingKey`. |
| `hasChild(parent JsonNodeId, key String)` | `bool` | — | Whether `parent` is an object holding `key`; `false` for any other kind of node. |
| `getString(parent, key:)` | `String` | `JsonAccessError` | A string member; `wrongType` for another kind. |
| `getInt(parent, key:)` | `int(i64.min to i64.max)` | `JsonAccessError` | A number member, truncated toward zero. It is read from the digits the number was parsed from, so every whole number of the range is exact; one past the range is `outOfRange`. |
| `getBool(parent, key:)` | `bool` | `JsonAccessError` | A boolean member. |
| `numberText(id JsonNodeId)` | `String` | `JsonAccessError` | A number node as text: the text it was parsed from, or, for a built node or one given another `numberValue`, what `stringify` writes. `outOfRange` for NaN and the infinities, `wrongType` for another kind; an id outside the arena panics. Read a whole number past `getInt`'s range from it (`int(0 to u64.max)`'s `fromString`). |
| `arrayLength(id JsonNodeId)` | `Count` | `JsonAccessError` | `notArray` for another kind. |
| `arrayAt(id JsonNodeId, index)` | `JsonNodeId` | `JsonAccessError` | `outOfBounds` past the end. |

### JsonNode

| Member | Description |
|--------|-------------|
| `kind` | `JsonKind` |
| `boolValue` | Set for `jsonBool` |
| `numberValue` | Set for `jsonNumber` (a `JsonFloat`). Assigning a different number drops the parsed text: the new value is the node's number |
| `stringValue` | Set for `jsonString`; on a parsed `jsonNumber` it holds the number's text |
| `children` | `JsonNodeIdArray`, for `jsonArray` and `jsonObject` |
| `keys` | `StringArray`, parallel to `children`, for `jsonObject` |
| `JsonNode.nullNode()` | A `null` |
| `JsonNode.boolNode(value bool)` | A boolean |
| `JsonNode.numberNode(value JsonFloat)` | A number |
| `JsonNode.stringNode(consumes value String)` | A string |
| `JsonNode.arrayNode(consumes children JsonNodeIdArray)` | An array of already-added nodes |
| `JsonNode.objectNode(consumes keys StringArray, consumes children JsonNodeIdArray)` | An object; the key at index `i` names the child at index `i` |

### JsonKind

`JsonKind` tells which payload field of a `JsonNode` holds its value; `match` on it before reading one.

```maxon
enum JsonKind
	jsonNull
	jsonBool
	jsonNumber
	jsonString
	jsonArray
	jsonObject
end 'JsonKind'
```

### JsonError

`JsonError` is what `Json.parse` throws: the first problem of the text, and where it is.

```maxon
union JsonError implements Error
	unexpectedChar(at JsonPosition)
	unexpectedEof(at JsonPosition)
	invalidEscape(at JsonPosition)
	invalidNumber(at JsonPosition)
	invalidSurrogate(at JsonPosition)
	invalidUtf8(at JsonPosition)
	numberOverflow(number String, at JsonPosition)
	trailingContent(at JsonPosition)
	nestedTooDeeply(limit Count, at JsonPosition)
end 'JsonError'
```

`invalidNumber` is a number with a digit missing, `invalidUtf8` bytes in a string that are not UTF-8, `numberOverflow`
a number too large for a float, with its text, and `nestedTooDeeply` the array or object past the limit.

| Member | Returns | Description |
|--------|---------|-------------|
| `position()` | `JsonPosition` | Where the problem is, whichever the case is. |

### JsonPosition

| Member | Description |
|--------|-------------|
| `offset` | The bytes before the place |
| `line` | 1 and the line feeds before the place |
| `column` | 1 and the bytes between the last line feed before the place and it |

### JsonWriteError

`JsonWriteError` is what `Json.stringify` and `Json.stringifyPrettyNode` throw: the first value, in document order, that
JSON cannot hold, and its node.

```maxon
union JsonWriteError implements Error
	notFinite(node JsonNodeId)
	invalidUtf8(node JsonNodeId)
	nestedTooDeeply(limit Count, node JsonNodeId)
end 'JsonWriteError'
```

`notFinite` is a number that is NaN or an infinity, `invalidUtf8` a string that is not UTF-8 or an object with such a key,
and `nestedTooDeeply` the array or object past 512 levels, the limit that `Json.parse` has.

### JsonQuoteError

`JsonQuoteError` is what `Json.quote` and `Json.appendQuoted` throw for a text that is not UTF-8. `offset` is the place of
its first byte that starts no well-formed sequence.

```maxon
union JsonQuoteError implements Error
	invalidUtf8(offset Count)
end 'JsonQuoteError'
```

### JsonAccessError

`JsonAccessError` is what the typed accessors of `JsonDoc` throw.

```maxon
enum JsonAccessError implements Error
	notObject
	notArray
	missingKey
	wrongType
	outOfBounds
	outOfRange
end 'JsonAccessError'
```

### Aliases

| Name | Definition |
|------|------------|
| `JsonNodeId` | `int(0 to u64.max)`, implementing `ElementIndex` |
| `JsonNodeIdArray` | `Array with JsonNodeId` |
| `JsonInt` | `int(i64.min to i64.max)` |
| `JsonFloat` | `float(f64.min to f64.max)` |
| `IndentDepth` | `int(0 to u64.max)` |

### UTF-8 helpers

The text scanners of the library are public so that a program scanning a `String`, or bytes, steps by the same rule.

| Function | Returns | Description |
|----------|---------|-------------|
| `utf8SequenceWidth(s String, pos BytePos)` | `Utf8SequenceWidth` | The number of bytes of the well-formed UTF-8 sequence (RFC 3629) that starts at the byte `pos` of `s`, 1 to 4, or 0 where none does: a continuation byte, a lead no sequence starts with, an overlong form, a surrogate, a value past U+10FFFF, or a sequence the string ends inside. |
| `utf8ByteLengthAt(s String, pos BytePos)` | `ByteWidth`, 1 to 4 | The width `utf8SequenceWidth` gives, and 1 where it gives 0, so a scan that steps by it moves past a malformed byte alone. |
| `utf8DecodeAt(s String, pos BytePos)` | `Codepoint` | The code point of the sequence that starts at `pos`, and U+FFFD for a byte that starts no well-formed sequence, for which `utf8SequenceWidth` is 0. |
| `utf8AppendCodepoint(codepoint Codepoint, mutates out ByteArray)` | — | Appends the UTF-8 encoding of `codepoint` to `out`. A surrogate (U+D800 to U+DFFF) has no encoding and panics. |
| `utf8DecodeBytes(bytes ArrayView with Byte, at Count)` | `(Codepoint, Utf8SequenceWidth)` | The code point of the sequence that starts at the byte `at` of `bytes`, and its width. Where no well-formed sequence starts there, at or past the end among those places, U+FFFD of width 0, which tells it from a U+FFFD that the bytes hold. |
| `utf8SubpartWidth(bytes ArrayView with Byte, at Count)` | `Utf8SequenceWidth` | The bytes from `at` that one U+FFFD stands for where ill-formed text is repaired (Unicode's maximal subpart): those that begin a well-formed sequence which the next byte does not go on with, 1 for a byte that starts none, the whole width of a well-formed one, and 0 at or past the end. |
| `utf8CharacterStart(bytes ArrayView with Byte, at Count)` | `Count` | The start of the well-formed sequence that the byte `at` lies in, and `at` where it lies in none, or at or past the end. |
| `utf8IsWellFormed(bytes ArrayView with Byte)` | `bool` | Whether `bytes` is well-formed UTF-8. A run of ASCII is read a word at a time. |

| Name | Definition |
|------|------------|
| `Utf8SequenceWidth` | `int(0 to 4)` |

### Parsing and building a document

```maxon
function main() returns ExitCode
	let doc = try Json.parse("\{\"name\": \"maxon\", \"stars\": 42, \"tags\": [\"a\", \"b\"]\}") otherwise (e) 'bad'
		let at = e.position()
		print("invalid JSON: {e} at {at.line}:{at.column}\n")
		return 1
	end 'bad'
	let name = try doc.getString(doc.root, key: "name") otherwise "?"
	let stars = try doc.getInt(doc.root, key: "stars") otherwise 0
	let tags = try doc.getChild(doc.root, key: "tags") otherwise 0
	let second = try doc.arrayAt(tags, index: 1) otherwise 0
	print("{doc.rootKind()} {name} {stars} {doc.get(second).stringValue}\n")
	var built = JsonDoc.create()
	var keys = StringArray.create(0)
	var children = JsonNodeIdArray.create(0)
	keys.push("ok")
	children.push(built.add(JsonNode.boolNode(true)))
	keys.push("score")
	children.push(built.add(JsonNode.numberNode(1.5)))
	let root = built.add(JsonNode.objectNode(keys, children: children))
	built.root = root
	let written = try Json.stringify(built) otherwise (e) 'unwritable'
		print("JSON cannot hold the document: {e}\n")
		return 1
	end 'unwritable'
	print("{written}\n")
	return 0
end 'main'
```

```stdout
jsonObject maxon 42 b
{"ok":true,"score":1.5}
```

## ByteSearch

`ByteSearch` finds a byte, or a run of bytes, in bytes, on the processor's vectors. A `ByteArray` is searched where it lies, and
so is a slice of one, with no copy.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `ByteSearch.findByte(byte Byte, within ArrayView with Byte, from Count = 0)` | `ElementIndex` | `ByteSearchError` | The index of the first `byte` at or after `from`. |
| `ByteSearch.find(needle ArrayView with Byte, within ArrayView with Byte, from Count = 0)` | `ElementIndex` | `ByteSearchError` | The index of the first place at or after `from` where the bytes of `needle` lie one after another. An empty `needle` lies at `from`, up to the end of the bytes. |
| `ByteSearch.findLastByte(byte Byte, within ArrayView with Byte, before Count = u64.max)` | `ElementIndex` | `ByteSearchError` | The index of the last `byte` before `before`. |
| `ByteSearch.countByte(byte Byte, within ArrayView with Byte)` | `Count` | | How many bytes of `within` are `byte`. |

The time of a search grows with the bytes it reads, whatever the bytes and the needle are.

### ByteNeedles

`ByteNeedles` looks for one byte string or for several in one pass over the bytes. It is made once and used for any number of
searches, so for many short searches for the same string it is quicker than `ByteSearch.find`.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `ByteNeedles.of(needles ByteNeedleList)` | `ByteNeedles` | | The needles made ready to be looked for. It panics where there is no needle, or an empty one. |
| `find(within ArrayView with Byte, from Count = 0)` | `ElementIndex` | `ByteSearchError` | The index of the first place at or after `from` where the bytes of any needle lie. |

```maxon
function main() returns ExitCode
	let log = "ok\nWARN: slow\nERROR: disk\n".toByteArray()
	let wanted = ByteNeedles.of(ByteNeedleList from ["ERROR".toByteArray(), "WARN".toByteArray()])
	let first = try wanted.find(log) otherwise return 1
	let lineStart = try ByteSearch.findLastByte(0x0A, within: log, before: first as Count) otherwise return 2
	print("{first}, after the line end at {lineStart}, of {ByteSearch.countByte(0x0A, within: log)} lines\n")
	return 0
end 'main'
```

```stdout
3, after the line end at 2, of 3 lines
```

### LineHits

`LineHits` finds the lines that a `ByteNeedles` starts in, many of them in one search: for a program that takes every such line,
one after another, and would else begin a search for each. It is made once and used for any number of searches.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `LineHits.make(most Count, terminator Byte = 0x0A, countsLines bool = true)` | `LineHits` | | Room for up to `most` lines of one search, which end with `terminator`. With `countsLines: false` the lines before each are not counted, and are 0. It panics where `most` is 0. |
| `find(needles ByteNeedles, within ArrayView with Byte, from Count = 0)` | `Count` | | Finds the first lines that a needle starts in, from the start of a line on, in place of those found before, and gives how many. It may find fewer than there is room for; there are no more only where it gives 0. The next search goes on from the stop of the last line. |
| `count()` | `Count` | | How many lines the last search found. |
| `line(index Count)` | `(Count, Count, Count)` | | Where a line starts, where it stops, after its terminator where it has one, and how many lines end between the place that the search began at and its start. It panics where the last search found no line of that index. |

```maxon
function main() returns ExitCode
	let log = "ok\nERROR: disk\nok\nERROR: net".toByteArray()
	let wanted = ByteNeedles.of(ByteNeedleList from ["ERROR".toByteArray()])
	var hits = LineHits.make(64)
	var from = 0 as Count
	var number = 1 as Count
	while hits.find(wanted, within: log, from: from) != 0 'searches'
		let first = number
		for i in 0 upto hits.count() 'lines'
			let (start, stop, before) = hits.line(i)
			number = try first + before otherwise panic("the number of a line")
			let line = try log.slice(start, endIndex: stop) otherwise panic("a line of the log")
			print("{number}: {String.from(line.toArray()).trim()}\n")
			from = stop
		end 'lines'
		number = try number + 1 otherwise panic("the number of a line")
	end 'searches'
	return 0
end 'main'
```

```stdout
2: ERROR: disk
4: ERROR: net
```

### ByteSearchError

| `ByteSearchError` case | When |
|------------------------|------|
| `notFound` | What is looked for lies nowhere at or after `from`. |

```maxon
function main() returns ExitCode
	let log = "ok\nerror: disk\nok\nerror: net\n".toByteArray()
	let first = try ByteSearch.find("error".toByteArray(), within: log) otherwise return 1
	let lineEnd = try ByteSearch.findByte(0x0A, within: log, from: first as Count) otherwise return 2
	print("{first} to {lineEnd}\n")
	let none = try ByteSearch.find("fatal".toByteArray(), within: log) otherwise (e) 'absent'
		print("{e}\n")
		return 0
	end 'absent'
	print("{none}\n")
	return 3
end 'main'
```

```stdout
3 to 14
notFound
```

## Base64

`Base64` converts between bytes and base64 text with the standard alphabet and `=` padding (RFC 4648
section 4).

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Base64.encode(data ByteArray)` | `String` | — | The canonical encoding: padded to a multiple of 4 characters, on one line, with the unused bits of the last symbol zero. |
| `Base64.decode(text String)` | `ByteArray` | `Base64Error` | The bytes `text` encodes. It accepts exactly the strings `encode` produces. |

### Base64Error

`Base64Error` is what `Base64.decode` throws. Decoding is strict, and its checks run in a fixed order, so every input has exactly one error:

| `Base64Error` case | When |
|--------------------|------|
| `invalidSymbol` | A character outside the alphabet, whitespace and line breaks included. |
| `invalidLength` | A length other than a multiple of 4, unpadded input included. |
| `invalidPadding` | `=` anywhere but as one or two final characters, or non-zero pad bits in the last symbol. |

```maxon
function main() returns ExitCode
	let text = Base64.encode("Maxon".toByteArray())
	let back = try Base64.decode(text) otherwise return 1
	print("{text} {String.from(back)}\n")
	let unpadded = try Base64.decode("TWF4b24") otherwise (e) 'refused'
		print("{e}\n")
		return 0
	end 'refused'
	print("{unpadded.count()}\n")
	return 1
end 'main'
```

```stdout
TWF4b24= Maxon
invalidLength
```

## Hex

`Hex` converts between bytes and hexadecimal text, two digits to a byte with the high digit first, as Go's
`encoding/hex` does.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Hex.encode(data ByteArray)` | `String` | — | The digits of `data`, two to a byte, in lower case. |
| `Hex.decode(text String)` | `ByteArray` | `HexError` | The bytes `text` spells, each digit in either case. |

### HexError

`HexError` is what `Hex.decode` throws.

| `HexError` case | When |
|-----------------|------|
| `invalidSymbol` | A byte that is no hexadecimal digit, wherever it stands, whitespace and a `0x` prefix included. |
| `invalidLength` | An odd number of digits, where every byte is a digit. |

```maxon
function main() returns ExitCode
	let text = Hex.encode("Maxon".toByteArray())
	let back = try Hex.decode("4D61786F6E") otherwise return 1
	print("{text} {String.from(back)}\n")
	let odd = try Hex.decode("abc") otherwise (e) 'refused'
		print("{e}\n")
		return 0
	end 'refused'
	print("{odd.count()}\n")
	return 1
end 'main'
```

```stdout
4d61786f6e Maxon
invalidLength
```

## Compression

The checksums and formats of compressed data.

### CompressionError

Why compressed data could not be decompressed. A stream of compressed data throws it as
[`StreamError.compressed`](#streamerror).

```maxon
union CompressionError implements Error
	malformed(reason String)
	cutOff
	checksum
	sizeDiffers
	unsupported(feature String)
	tooLarge
end 'CompressionError'
```

| `CompressionError` case | When |
|-------------------------|------|
| `malformed(reason)` | The data breaks the rules of its format; `reason` says which |
| `cutOff` | The data ends before its format says it does |
| `checksum` | A checksum that the data names, of the content or of a header, is not the one of what it covers |
| `sizeDiffers` | The content's length is not the one that the data's trailer names |
| `unsupported(feature)` | The data keeps to its format and needs `feature`, which is not provided |
| `tooLarge` | The content is longer than the `most` that the caller allowed it |

| Member | Returns | Description |
|--------|---------|-------------|
| `displayReason()` | `String` | Renders any case as one line. |

### Crc32

`Crc32` is the CRC-32 that gzip and zip hold their data to: the reflected polynomial `0xEDB88320`, the sum
complemented where it starts and where it is read. A sum depends only on the bytes passed to `update`, so
every way of splitting them gives one value. It finds damage, not a change made on purpose: use
[`sha256`](#sha2) for that.

| Member | Returns | Description |
|--------|---------|-------------|
| `Crc32.create()` | `Crc32` | The sum of no bytes. |
| `update(data ArrayView with Byte)` | — | Add `data` to the sum. |
| `value()` | `Word32` | The CRC-32 of every byte passed to `update`. It does not end the sum: more updates may follow. |

```maxon
function main() returns ExitCode
	var crc = Crc32.create()
	crc.update("12345".toByteArray())
	crc.update("6789".toByteArray())
	print("{crc.value():08x}\n")
	return 0
end 'main'
```

```stdout
cbf43926
```

### DeflateReader

`DeflateReader with Source` gives the content of a raw DEFLATE stream (RFC 1951) that it reads from a
[`ByteSource`](#bytesource). It is a `ByteSource` itself, so a [`StreamReader`](#streamreader) over it reads
the content by lines or counts. A raw stream has no header, checksum or length of its own.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `DeflateReader.over(consumes source)` | `DeflateReader` | — | A reader of the stream that `source` gives. |
| `readSome(most ReadCapacity)` | `ByteArray` | `StreamError` | Up to `most` bytes of the content; empty only after all of it. |
| `source` | field, `Source` | — | The source the reader reads. |

- A fault of the stream is `StreamError.compressed` with a [`CompressionError`](#compressionerror):
  `malformed` where the data breaks the format, `cutOff` where the source ends first. It is thrown once the
  content before it has been read, and every later read throws it again.
- An error of the source goes through unchanged and loses nothing: after a `timedOut`, a later `readSome`
  goes on from where it was.
- What is decoded is returned before the source is asked again, so a read waits for the source only when it
  has nothing to give. A read after the last block asks the source for nothing.
- Bytes of the source after the stream's last block may have been read already; the reader does not give them
  back.
- The reader holds a window of the last 32 KB of content and the chunk of the source it is in, whatever the
  length of the stream.
- A reader over a linear source, as a [`FileSource`](#filesource), is linear too: it is ended by ending the
  field, `reader.source.close()`.

```maxon
typealias MemoryInflate = DeflateReader with BytesSource

function main() returns ExitCode
	let packed = ByteArray from [0x4b, 0x49, 0x4d, 0xcb, 0x49, 0x2c, 0x49, 0xd5, 0x51, 0x48, 0x41, 0x63, 0x00, 0x00]
	var reader = MemoryInflate.over(BytesSource.over(packed.clone()))
	var content = ByteArray.create(0)
	while true 'reading'
		let chunk = try reader.readSome(4096) otherwise (e) 'failed'
			print("{e.displayReason()}\n")
			return 1
		end 'failed'
		if chunk.isEmpty() then break
		content.append(chunk)
	end 'reading'
	print("{String.from(content)}\n")
	return 0
end 'main'
```

```stdout
deflate, deflate, deflate
```

### DeflateEffort

How hard a compressor looks for repeats, which trades time for the size of its output. The same content at the
same effort gives the same bytes on every host, however it is split into writes.

```maxon
enum DeflateEffort
	quick
	normal
	smallest
end 'DeflateEffort'
```

| `DeflateEffort` case | What the compressor does |
|----------------------|--------------------------|
| `quick` | Takes the first repeat it finds, and passes over bytes the faster the longer nothing repeats |
| `normal` | Takes the longest of a few recent repeats, at a place and just after it |
| `smallest` | Looks for the longest repeat among hundreds of earlier places, and takes one once the next byte has none longer |

### DeflateWriter

`DeflateWriter with Sink` is a [`ByteSink`](#bytesink) that compresses what is written to it and writes a raw
DEFLATE stream (RFC 1951) to its own sink. A raw stream has no header, checksum or length of its own.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `DeflateWriter.over(consumes sink, effort DeflateEffort)` | `DeflateWriter` | — | A writer to `sink`. |
| `writeBytes(content ArrayView with Byte)` | — | `StreamError` | Compress `content`, writing to the sink what of the stream is ready. |
| `finish()` | `Sink` | `StreamError` | End the stream, write the rest of it and give the sink back. |
| `abandon()` | — | — | Abandon the sink, leaving the stream without its end. |

- A writer is linear: it is ended by `finish` or by `abandon`, and a writer that is left without either is
  refused (`E3919`).
- The sink that `finish` gives back is the caller's to end.
- The writer keeps the first failure of its sink. Later `writeBytes` calls throw it again without writing to
  the sink, and `finish` abandons the sink and throws it.
- A `finish` whose own write fails abandons the sink and throws that error. Either way, a `finish` that throws
  leaves neither a writer nor a sink to end.
- The stream reaches the sink in chunks, so what was written may not be at the sink until `finish` returns.
- The writer's memory is a fixed amount, whatever the length of the stream. Data that does not compress grows by
  no more than 5 bytes in every 16 KB.

```maxon
typealias MemoryDeflate = DeflateWriter with BytesSink

function packed(content ByteArray) returns ByteArray throws StreamError
	var writer = MemoryDeflate.over(BytesSink.create(), effort: DeflateEffort.normal)
	try writer.writeBytes(content) otherwise (e) 'unwritten'
		writer.abandon()
		throw e
	end 'unwritten'
	let sink = try writer.finish()
	return sink.finish()
end 'packed'

function main() returns ExitCode
	let content = "deflate, deflate, deflate".toByteArray()
	let small = try packed(content) otherwise return 1
	print("{content.count()} bytes in {small.count()}\n")
	return 0
end 'main'
```

```stdout
25 bytes in 13
```

### Gzip

`Gzip` is the gzip format (RFC 1952) over data held in memory. [`GzipReader`](#gzipreader) and
[`GzipWriter`](#gzipwriter) are the same format over a source and a sink.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Gzip.compress(data ArrayView with Byte, effort DeflateEffort = DeflateEffort.normal)` | `ByteArray` | — | The gzip file of `data`: the bytes that a `GzipWriter` writes of it. |
| `Gzip.decompress(data ArrayView with Byte, most Count)` | `ByteArray` | `CompressionError` | The content of the gzip file `data`, of `most` bytes at the most. |

`decompress` reads every member of the file, as `GzipReader` does, and refuses content longer than `most`
bytes as `tooLarge` without decompressing much past `most`. A small file can name a great deal of content,
so choose `most` for data that is not trusted by what the program can hold, not by the size of the file.

```maxon
function main() returns ExitCode
	let packed = Gzip.compress("to be, or not to be, to be, or not".toByteArray())
	let content = try Gzip.decompress(packed, most: 1024) otherwise return 1
	print("{String.from(content)}\n")
	let refused = try Gzip.decompress(packed, most: 10) otherwise (e) 'refused'
		print("{e.displayReason()}\n")
		return 0
	end 'refused'
	print("{refused.count()}\n")
	return 1
end 'main'
```

```stdout
to be, or not to be, to be, or not
the decompressed content is longer than the most allowed
```

### GzipReader

`GzipReader with Source` gives the content of a gzip file that it reads from a [`ByteSource`](#bytesource). It
is a `ByteSource` itself, so a [`StreamReader`](#streamreader) over it reads the content by lines or counts.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `GzipReader.over(consumes source)` | `GzipReader` | — | A reader of the file that `source` gives. |
| `readSome(most ReadCapacity)` | `ByteArray` | `StreamError` | Up to `most` bytes of the content; empty only after all of it. |
| `source` | field, `Source` | — | The source the reader reads. |

- The members of a file that has several are read as one content. After a member only another member or the
  end of the source may come, and a source that gives no member at all is cut off.
- A header's extra field, name and comment are passed over, whatever their length, and a header CRC is checked
  where the header has one.
- A fault of the file is `StreamError.compressed` with a [`CompressionError`](#compressionerror): `malformed`
  where it breaks the format or anything but a member follows one, `cutOff` where the source ends first,
  `unsupported` for a compression method other than DEFLATE, and `checksum` or `sizeDiffers` where a header or a
  trailer does not match. It is thrown once the content before it has been read, so the content of a member whose
  trailer is wrong is read before the fault, and every later read throws it again.
- An error of the source goes through unchanged and loses nothing: after a `timedOut`, a later `readSome`
  goes on from where it was.
- What is decoded is returned before the source is asked again, and after a member the content is returned
  before the source is asked whether another one follows.
- The reader holds a window of the last 32 KB of content and the chunk of the source it is in, whatever the
  length of the file and the number of its members.
- A reader over a linear source, as a [`FileSource`](#filesource), is linear too: it is ended by ending the
  field, `reader.source.close()`.

```maxon
typealias Lines = StreamReader with (GzipReader with BytesSource)

function main() returns ExitCode
	let packed = Gzip.compress("first line\nsecond line\n".toByteArray())
	var lines = Lines.over(GzipReader.over(BytesSource.over(packed.clone())))
	while true 'reading'
		let read = try lines.readLine() otherwise (e) 'failed'
			print("{e.displayReason()}\n")
			return 1
		end 'failed'
		match read 'read'
			line(text) then print("read: {text}\n")
			ended then break 'reading'
		end 'read'
	end 'reading'
	return 0
end 'main'
```

```stdout
read: first line
read: second line
```

### GzipWriter

`GzipWriter with Sink` writes what is written to it as a gzip file of one member to its
[`ByteSink`](#bytesink). It is a `ByteSink` itself.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `GzipWriter.over(consumes sink, effort DeflateEffort)` | `GzipWriter` | — | A writer to `sink`. |
| `writeBytes(content ArrayView with Byte)` | — | `StreamError` | Compress `content`, writing to the sink what of the file is ready. |
| `finish()` | `Sink` | `StreamError` | End the file, write the rest of it and give the sink back. Ends the writer. |
| `abandon()` | — | — | Abandon the sink, leaving the file without its end. Ends the writer. |

- The header holds no file name, no time and no operating system, so the same content gives the same bytes on
  every host, however it is split into writes. Its byte on the compression says `quick` or `smallest`.
- The header is written with the first output or by `finish`, not by `over`. A writer that is given no content
  writes a valid file of an empty member.
- The writer keeps the first failure of its sink: every later write throws it without writing to the sink, and
  `finish` abandons the sink and throws it.

```maxon
typealias MemoryGzip = GzipWriter with BytesSink

function main() returns ExitCode
	var writer = MemoryGzip.over(BytesSink.create(), effort: DeflateEffort.smallest)
	try writer.writeBytes("written in ".toByteArray()) otherwise (e) 'failed'
		print("{e.displayReason()}\n")
		writer.abandon()
		return 1
	end 'failed'
	try writer.writeBytes("two pieces".toByteArray()) otherwise (e) 'failedAgain'
		print("{e.displayReason()}\n")
		writer.abandon()
		return 1
	end 'failedAgain'
	let sink = try writer.finish() otherwise return 1
	let packed = sink.finish()
	let content = try Gzip.decompress(packed, most: 100) otherwise return 1
	print("{String.from(content)}\n")
	return 0
end 'main'
```

```stdout
written in two pieces
```

## Archives

Archives in the tar and zip formats, and tar.gz: [`Archive`](#archive) for the files of them on the disk, the
names and entries of an archive, why reading or writing one fails, the interface that a reader of an archive
implements, the reader and writer of tar, over any [`ByteSource`](#bytesource) or [`ByteSink`](#bytesink), and
those of zip, over any [`ByteStore`](#bytestore) and [`ByteSink`](#bytesink).

On `wasm32-wasi` the streaming types work on memory, and a call of `Archive`, or of what it gives, is `E3104`,
as every file call is.

### Archive

`Archive` opens, lists, creates and extracts the archives in files.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Archive.open(path FilePath)` | `ArchiveFile` | `ArchiveError` | The archive in the file, whose format is told by its first bytes: a file that begins as a gzip file does is read as `.tar.gz`, one that begins with `PK\3\4` or `PK\5\6` as zip, and any other as tar, so a file that is none of these fails at its first `next`. A file that cannot be opened or read is `ArchiveError.file`. |
| `Archive.list(path FilePath)` | `ArchiveEntries` | `ArchiveError` | Every entry of the archive, without the content of its files. The archive is read to its end and the file closed, and the first fault met is thrown, `unsafePath` and `endMissing` among them. |
| `Archive.create(path FilePath, format ArchiveFormat, effort DeflateEffort, modifiedTime Timestamp)` | `ArchiveFileWriter` | `ArchiveError` | A writer of a new archive file. `effort` and `modifiedTime` may be left out. |
| `Archive.extract(path FilePath, into FilePath, limits ArchiveLimits, existing ExistingFiles)` | — | `ExtractError` | Extract the archive in a file into the directory `into`, made where it is not there. `existing` may be left out, and is `refuse`. |
| `Archive.extractFrom(mutates reader R, into FilePath, limits ArchiveLimits, existing ExistingFiles) uses R where R implements ArchiveReader` | — | `ExtractError` | `extract` from any reader that stands before its first entry. The caller ends the reader. |

`create` makes a file that is not there yet and never writes over one: where a file, a directory or a link is
at `path`, it throws `ArchiveError.file` with `FileFailure.alreadyExists` and leaves it as it was. It throws
`file` too where the file cannot be made, as on Windows for a last name that `ArchivePath.under` would refuse.
`effort`, left out `DeflateEffort.normal`, is what compressing a
`tarGzip` or a `zip` file spends, and nothing for `tar`. `modifiedTime` is the time of every entry. Left out it is
1980-01-01T00:00:00Z, whenever the program runs, so that the same input gives the same bytes.

A zip file with bytes in front of its first entry does not begin as one, so `open` takes it for tar: read it
with a [`ZipReader`](#zipreader).

`list` holds every entry at once, and a small compressed file can name very many. Read an archive from a
stranger with `open`, to stop where you choose.

`list` does not check the CRC-32 of the contents of a zip file: it reads the content of none of its files.

`extract` and `extractFrom` unpack and check the whole archive in a private directory before putting any
entry in place. Of an entry's permissions a file gets the owner's execute bit alone, and times are not set.
New entries get the mode, owner, group and access list of a new entry directly in `into`, with the exception
below. Replacing a file does not copy its permissions.

Before reading the first entry, the extraction tries an exclusive rename, which takes a name only if it
is free. Only if the file system reports that it lacks this operation does the extraction try hard links.
On a file system with hard links but no exclusive rename, such as some NFS mounts, the extraction gives
each complete file its final name by a hard link and removes its private name. Failure to remove that name
starts undoing the extraction. Directories and symbolic links are created at their final names and inherit their
immediate parent's defaults. If another program substitutes an empty directory or a symbolic link with
the same target before the extraction can read its identity, undoing may remove that substitute.
If a repeated request finds the name taken, only a hard link to the same file counts as a successful
creation. The extraction leaves an existing directory in place on undo and treats an existing symbolic
link according to [`ExistingFiles`](#existingfiles).

If the process is killed during placement, the private directory can remain alongside complete files and
partly filled directories. A file can have both its private and final names. Under `replace`, a name may
be free while the old entry and its replacement are both in the private directory. Check that directory
for files to recover before deleting it. A later extraction leaves it alone.

On Windows a symbolic link is a directory link or a file link by what its target names as the link is made
([`Link.create`](#link)), and an extraction makes its links before anything is in `into`. So a link whose
target is a directory only in `into`, and not in the archive, is a file link, which does not lead into it.

```maxon
function pack(path FilePath, notes FilePath) throws ArchiveError
	var writer = try Archive.create(path, format: ArchiveFormat.tarGzip, effort: DeflateEffort.smallest)
	writer.addFile(notes, at: ArchivePath from "release/notes.txt")
	writer.addBytes(b"0.1.0\n", at: ArchivePath from "release/version")
	try writer.finish()
end 'pack'

function show(path FilePath) throws ArchiveError
	for entry in try Archive.list(path) 'entries'
		print("{entry.path.text}\n")
	end 'entries'
end 'show'

function run(root FilePath) returns ExitCode
	let notes = root.join("notes.txt")
	try File.writeText(notes, content: "first\n") otherwise return 1
	let path = root.join("release.tar.gz")
	try pack(path, notes: notes) otherwise (e) 'unpacked'
		print("{e.displayReason()}\n")
		return 2
	end 'unpacked'
	try show(path) otherwise (e) 'unread'
		print("{e.displayReason()}\n")
		return 3
	end 'unread'
	return 0
end 'run'

function main() returns ExitCode
	let root = try Directory.createTemporary("archive-sample-*") otherwise return 4
	let code = run(root)
	_ = Directory.removeTree(root)
	return code
end 'main'
```

```stdout
release/notes.txt
release/version
```

### ArchiveFile

An `ArchiveFile` is a tar archive, a `.tar.gz` file or a zip file, open: an
[`ArchiveReader`](#archivereader) that `Archive.open` gives. What an entry holds and what fails are as for a
[`TarReader`](#tarreader), and of a zip file as for a [`ZipReader`](#zipreader). It is linear: it ends with
`close`.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `next()` | `EntryOrEnd` | `ArchiveError` | The next entry, or `ended` after the last. Content of the entry before that `readContent` has not given is passed over. |
| `readContent(most ReadCapacity)` | `ByteArray` | `ArchiveError` | The next bytes of the content of the entry that `next` last gave, at most `most` of them, and an empty array once all of it has been given. |
| `close()` | — | — | Close the file. |

| Type | Description |
|------|-------------|
| `ArchiveEntries` | `Array with ArchiveEntry`: the entries of an archive, in the order in which the archive holds them |

### ArchiveFileWriter

An `ArchiveFileWriter` writes a new archive file, a tar archive, a `.tar.gz` file or a zip archive, as
`Archive.create` makes it. It is linear: it ends with `finish` or `abandon`. What it writes of a tar archive is as
a [`TarWriter`](#tarwriter) writes it, and of a zip archive as a [`ZipWriter`](#zipwriter) does.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `addFile(source FilePath, at ArchivePath, permission FilePermission)` | — | — | Add the file at `source`, or the one that a link there names, as the entry `at`. `permission` may be left out, as `FilePermission.normal`. |
| `addBytes(content ArrayView with Byte, at ArchivePath, permission FilePermission)` | — | — | Add a file that holds `content` as the entry `at`. `permission` may be left out. |
| `addDirectory(path ArchivePath)` | — | — | Add the directory `path`. |
| `addLink(path ArchivePath, target String)` | — | — | Add the symbolic link `path` whose text is `target`, as it is given. |
| `addTree(directory FilePath, at ArchivePath)` | — | — | Add `directory` as the entry `at`, and everything below it under that name. |
| `addContents(directory FilePath)` | — | — | Add what is in `directory` at the top of the archive, with no entry for `directory` itself. |
| `finish()` | — | `ArchiveError` | End the archive and close its file. Where an entry could not be added, or the end cannot be written, the file is deleted, as by `abandon`, and the first failure thrown. |
| `abandon()` | — | — | Delete the file that the writer made. |

The writer keeps its first failure, which `finish` throws. No entry is added after it, so the calls that add
entries throw nothing:

- `file(path, failure)`: a file, a directory or a link that was to be added could not be opened, listed or read,
  or another program removed it or made something else of it while it was added. `path` is the one that failed.
- `sizeDiffers`: a file added grew or shrank while it was read, or its content is not of the size that the
  system states for it, as under `/proc` and `/sys`. Its size is taken first, and the content is read in pieces.
- `unsupported`: a device, a FIFO, a socket or another special file in a tree or given to `addFile`, which takes a
  regular file alone; a junction of Windows in a tree; a name or a link's text that is not UTF-8 or has more
  than 65,535 bytes, a directory's name counted with the `/` that the archive states; and, of a zip archive, the
  first entry where the writer's time is before December 1901 or after 2107.
- `unsafePath`: a link's text that is empty or holds a zero byte; and, of a zip archive, a name that holds a `\`
  or begins with a letter and `:`, as a file of a tree may on Linux and macOS.
- `unwritten`: a write of the archive's file, or its close, failed.

The writer deletes a file only where its name, in the directory that held it as it was made, still is that file:
what another program has put at `path` since stays, and so does the writer's file under a name that it has been
given. Where the system refuses to delete an unfinished file, it stays.

`addFile` follows the links of its path, which the program chose, and never waits for a FIFO.

The same entries with the same content give the same bytes on every host and at every run: every entry has the
writer's time, a tar archive states the owner 0 with no names and a zip archive states none, and the permission
bits are 0755 for a directory and for what may be executed and 0644 for every other entry.

The writer takes two entries of one name, as `addTree` and `addFile` to one name make them, and
[`Archive.extract`](#archive) takes no archive that has them, only a directory being named again: it is
`ExtractError.duplicate`. Nor does it take an entry at or below the name of a link of the archive, which is
`behindLink`. Give each file and link a name of its own.

What `addTree` adds:

- `directory`, or the directory that a link there names, as the entry `at`, and then everything below it, in
  the order of the bytes of the entries' names.
- A link below the directory as a link, never followed, with `/` for each separator of the host in its text.
- Each directory below `directory` as it is opened from the one that holds it, and each file and link as it is read
  there, so that nothing another program puts at a name leads out of the tree. An entry that has gone since its
  directory was listed, or is of another kind by then, is `ArchiveError.file`, and a FIFO is never waited for.
- On Windows, no entry whose name `ArchivePath.under` would refuse: such an entry is `ArchiveError.file`.
- A file as executable where the host says that someone may execute it. Windows says so of no file: there,
  add such a file with `addFile` and `FilePermission.executable`.
- A file that has several names under each of them, with its content.
- Not the archive's own file, wherever it lies below `directory`, under whatever name: it is left out.

`addContents` adds what is in `directory`, or in the directory that a link there names: each entry at its own name
at the top of the archive, with what is below it under that name, and no entry for `directory` itself. In all else
it is as `addTree`. An empty directory adds nothing.

### ArchivePath

`ArchivePath` is the name of an entry of an archive that is safe to use: relative, with no `..` component
and no zero byte. It decides which file below a directory the name means. It implements `Equatable`,
`Hashable` and `InitableFromStringLiteral`. Its text is the field `text`, joined by `/` on every host: it has
no `toString` and is not interpolated, so `"{name.text}"` writes it. Two names are equal where their text is
the same bytes, so `A` and `a` differ on every host.

| Member | Returns | Description |
|--------|---------|-------------|
| `ArchivePath from "a/b.txt"` | `ArchivePath` | From a literal; a text that `from` refuses panics. |
| `ArchivePath.init(value String)` | `ArchivePath` | The literal initializer that `ArchivePath from "a/b.txt"` calls: `from`, which panics where it would throw. |
| `ArchivePath.from(text String)` | `ArchivePath` | The name that `text` spells: components that are empty or `.` are dropped, and a last `/` with them, so `./a//b/` is `a/b`. A `\` is a byte of a component. Throws `ArchivePathError`: `absolute`, `climbs`, `holdsNul` or `empty`, the first of them that applies. |
| `text` | field, `String` | The components joined by `/`. |
| `under(directory FilePath)` | `FilePath` | The file of this name below `directory`, spelled with the host's separator. The file system is not asked, so a link below `directory` may lead elsewhere. On Windows throws `ArchivePathError.refusedByHost` where a component holds `\`, `:`, `<`, `>`, `"`, `\|`, `?`, `*` or a control character, ends in `.` or a space, or is a device's name (`CON`, `PRN`, `AUX`, `NUL`, `CONIN$`, `CONOUT$`, `COM0` to `COM9` and `LPT0` to `LPT9`, superscript `¹`, `²` and `³` included, in any case and with or without an extension). |
| `equals(other ArchivePath)` | `bool` | Whether the two names are the same bytes. |
| `hash()` | `HashValue` | A hash of the name's bytes. |

```maxon
function show(text String)
	let name = try ArchivePath.from(text) otherwise (e) 'refused'
		print("refused: {e.name}\n")
		return
	end 'refused'
	print("{name.text}\n")
end 'show'

function main() returns ExitCode
	show("./tool-1.0//bin/tool")
	show("../outside")
	show("/etc/passwd")
	show("./")
	return 0
end 'main'
```

```stdout
tool-1.0/bin/tool
refused: climbs
refused: absolute
refused: empty
```

### ArchivePathError

```maxon
enum ArchivePathError implements Error
	empty
	absolute
	climbs
	holdsNul
	refusedByHost
end 'ArchivePathError'
```

| `ArchivePathError` case | When |
|-------------------------|------|
| `empty` | Nothing is left of the name: it is empty, or all its components are empty or `.` |
| `absolute` | The text begins with `/` |
| `climbs` | A component of the name is `..` |
| `holdsNul` | The name holds a zero byte |
| `refusedByHost` | Windows would refuse a component of the name, or read it as something else. Only `under` throws it, on Windows |

### ArchiveEntry

`ArchiveEntry` is what an archive says of one entry. A file's content is not part of it: it passes through
a reader or a writer apart from the entry.

| Member | Returns | Description |
|--------|---------|-------------|
| `ArchiveEntry.create(path ArchivePath, kind ArchiveEntryKind, permissions FilePermissions, modifiedTime Timestamp)` | `ArchiveEntry` | An entry of a name and a kind. `permissions` and `modifiedTime` may be left out. `permissions` left out, or `notReported`, is `0o644`, and `0o755` for a directory; of given bits the nine of read, write and execute are kept. `modifiedTime` left out is 1980-01-01T00:00:00Z, whenever the program runs. |
| `path` | field, `ArchivePath` | The entry's name. |
| `kind` | field, `ArchiveEntryKind` | What the entry is. |
| `permissions` | field, `FilePermissions` | Read, write and execute for the owner, the group and others, always as `bits`: those of `create` where the archive keeps none. |
| `modifiedTime` | field, `Timestamp` | When the entry's content was last changed, as the archive says. |

```maxon
function main() returns ExitCode
	let entry = ArchiveEntry.create(ArchivePath from "bin/tool", kind: ArchiveEntryKind.file(5), permissions: FilePermissions.bits(0o755))
	match entry.permissions 'permissions'
		bits(value) then print("{entry.path.text} {value:o}\n")
		notReported then print("{entry.path.text}\n")
	end 'permissions'
	return 0
end 'main'
```

```stdout
bin/tool 755
```

### ArchiveEntryKind

```maxon
union ArchiveEntryKind
	file(size FileSize)
	directory
	symbolicLink(target String)
	hardLink(target ArchivePath)
	special
end 'ArchiveEntryKind'
```

| `ArchiveEntryKind` case | The entry |
|-------------------------|-----------|
| `file(size)` | A file whose content is `size` bytes long |
| `directory` | A directory |
| `symbolicLink(target)` | A symbolic link whose text is `target`, as the archive holds it: it is read from the link's own directory and may lead anywhere, so it is no `ArchivePath` |
| `hardLink(target)` | Another name of the file at `target`, an entry of the same archive |
| `special` | A device or a FIFO, which has no content |

### EntryOrEnd

| `EntryOrEnd` case | Meaning |
|---|---|
| `entry(entry ArchiveEntry)` | The next entry. Call `readContent` before advancing to read its bytes. |
| `ended` | The reader reached the end of the archive. |

### ArchiveReader

A reader of an archive gives its entries one after another. A reader over an open file must be ended, so no
interface value holds it: code that takes any reader is generic, `uses R where R implements ArchiveReader`.

```maxon
interface ArchiveReader
	function next(mutates self) returns EntryOrEnd throws ArchiveError
	function readContent(mutates self, most ReadCapacity) returns ByteArray throws ArchiveError
end 'ArchiveReader'
```

| Requirement | Returns | Throws | Description |
|-------------|---------|--------|-------------|
| `next(mutates self)` | `EntryOrEnd` | `ArchiveError` | The next entry, or `ended` after the last. Content of the entry before that `readContent` has not given is passed over. |
| `readContent(mutates self, most ReadCapacity)` | `ByteArray` | `ArchiveError` | The next bytes of the content of the entry that `next` last gave, at most `most` of them, and an empty array only once all of it has been given. An entry that is no file has no content. |

### ArchiveError

Why an archive could not be read or written.

```maxon
union ArchiveError implements Error
	unread(error StreamError)
	unwritten(error StreamError)
	file(path FilePath, failure FileFailure)
	malformed(reason String)
	cutOff
	endMissing
	checksum(path String)
	unsupported(feature String)
	unsafePath(name String)
	sizeDiffers(path ArchivePath)
end 'ArchiveError'
```

| `ArchiveError` case | When | What a program does |
|---------------------|------|---------------------|
| `unread(error)` | The archive's source refused a read | `StreamError.compressed` is damaged compressed data, which reading again does not mend. Any other case is a fault of the file or the connection, after which the whole read may be tried again |
| `unwritten(error)` | The archive's sink refused a write, or the file of a new archive could not be closed, so what it holds is no archive | Abandon a writer that holds such a sink, and write the archive again once the cause is gone |
| `file(path, failure)` | The file, directory or link at `path` could not be opened, made, listed or read: an archive that was to be opened or made, or what was to be added to one. `failure` is a [`FileFailure`](#filefailure): `alreadyExists` is a new archive's `path` that is taken, and `notFound` what is not there | Put right what is at `path`, and start again |
| `malformed(reason)` | The archive breaks the rules of its format; `reason` says which | Refuse it, and fetch it again where it came over a connection |
| `cutOff` | The archive ends before what it states: a tar archive inside a header or a content, and a zip archive without its end records, or short of what they name | Fetch it whole: the entries read so far are not all of it |
| `endMissing` | The tar archive stops after an entry with no end mark, and `next` has given every entry that it holds. A zip archive that has lost its end is `cutOff` | A program that takes such an archive matches this case and keeps them. Any other refuses it, since entries may be missing |
| `checksum(path)` | What the archive holds of the entry `path` does not have the checksum that the archive states for it: of a zip archive, the CRC-32 of its content. `path` is the name as the archive holds it, not as an `ArchivePath` spells it. No reading of tar throws it: a wrong checksum of a tar header is `malformed`, and one of gzip data `unread` | Fetch the archive again |
| `unsupported(feature)` | The archive, or what was to be written to it, needs `feature`, which is not provided | Make the archive without it |
| `unsafePath(name)` | An entry's name, or a hard link's target, is no `ArchivePath`, a zip entry's name holds a `\`, a name to be written to a zip archive begins with a letter and `:`, or a symbolic link's target is empty or holds a zero byte. `name` is what the archive holds, or what was to be written to it | Refuse an archive that is read: a reader goes on past the entry only so that a program can tell what else it holds. `name` is for a message alone: never join it to a path |
| `sizeDiffers(path)` | The content of the entry `path` is not of the size that the entry states, as written for it or as a zip archive that is read holds it | A writer's archive is unusable: abandon it, and give each entry the size of its content. Fetch an archive that is read again |

| Member | Returns | Description |
|--------|---------|-------------|
| `displayReason()` | `String` | Renders any case as one line. |

### ExistingFiles

What an extraction does with what is already at the name of an archive's file or link.

```maxon
enum ExistingFiles
	refuse
	replace
	keep
end 'ExistingFiles'
```

| `ExistingFiles` case | What is at the name of a file or a link of the archive |
|----------------------|------------------------------------------|
| `refuse` | It stops the extraction, `ExtractError.inTheWay`, before anything has changed |
| `replace` | The archive's takes the place of a file or a link, as a new file: the old one's mode, owner, group and access list are not carried over, and another name of it keeps the old content. A device, a FIFO, a socket or, on Windows, a folder that a volume is mounted in stops the extraction, `ExtractError.inTheWay`. A program that runs from the old file runs on. Windows lets no such file be removed, so there it stops the extraction, `ExtractError.uncreated` with `busy`, before anything has changed |
| `keep` | It stays, a device, a FIFO or a socket too, and the archive's is left out |

A link, and on Windows a junction, is replaced or kept itself, and what it leads to is never touched. Three
things hold for every case:

- A directory at the name of a file is `inTheWay`, an empty one too.
- What is no directory at the name of a directory is `inTheWay`. That includes a link or a Windows junction to a
  directory, wherever it leads.
- A directory of the archive goes into one that is there, whose other files stay.

### ArchiveLimits

The most that an extraction unpacks, since a small archive can hold a content of any size. What is counted is
what has been unpacked, never what the archive claims, and the extraction stops before the first byte past the
limit is written.

| Member | Returns | Description |
|--------|---------|-------------|
| `ArchiveLimits.create(bytes FileSize, entries Count)` | `ArchiveLimits` | The limits of `bytes` bytes and `entries` entries. Both are allowed, and one more is not. `entries` may be left out, as 100000. |
| `bytes` | field, `FileSize` | The most bytes: the contents of the files, the copy that is made for a hard link, and of each entry the whole name, as its `ArchivePath` spells it, and the target of its link, as often as entries repeat them. |
| `entries` | field, `Count` | The most entries, one that only names a directory again among them. A directory that is made for an entry below it, and that no entry before it named, counts as one. |

Whatever the limits, an extraction takes no entry whose name, or whose hard link's target, has more than 255
components: it is `ExtractError.archive` with `ArchiveError.unsupported`, which names the entry. Each directory
of a name is opened from the one above it, so this and `entries` bound the directories that one archive has
opened.

### ExtractError

Why an archive could not be extracted. Except for `unrestored` and `leftover`, the extraction undoes its
changes, subject to the [limits on concurrent changes](#archive). The private directory `.maxon-extract-...`
can remain after `uncleared` or `uncreated` with `accessDenied` for that directory. A `FilePath` here is a
place on the disk, and an `ArchivePath` a name of the archive.

```maxon
union ExtractError implements Error
	archive(error ArchiveError)
	inTheWay(path FilePath, kind FileKind)
	nameRefused(path ArchivePath)
	duplicate(path ArchivePath)
	behindLink(path ArchivePath, link ArchivePath)
	linkLeaves(path ArchivePath, target String)
	targetMissing(path ArchivePath, target ArchivePath)
	uncreated(path FilePath, failure FileFailure)
	unfitFileSystem(path FilePath)
	tooLarge
	tooManyEntries
	unrestored(stage FilePath, reason String)
	leftover(stage FilePath)
	uncleared(stage FilePath, reason String)
end 'ExtractError'
```

| `ExtractError` case | When | What a program does |
|---------------------|------|---------------------|
| `archive(error)` | The archive could not be opened or read, or has a fault, or holds a device or a FIFO, or a name or a hard link's target of more than 255 components, each of which is `ArchiveError.unsupported` | As [`ArchiveError`](#archiveerror) says |
| `inTheWay(path, kind)` | Something of the kind `kind` is at `path`, where the archive has a directory, or a file that does not replace it | Move it away, or extract somewhere else. At the name of a file, [`ExistingFiles.replace`](#existingfiles) takes the place of a file or a link, and `keep` leaves all but a directory |
| `nameRefused(path)` | The host has no file of the name `path`: Windows would read it as something else, or it is too long | Extract on another host, or rename the entry in the archive |
| `duplicate(path)` | The archive has more than one entry for the name `path`, or for names that the file system takes for one, as `A` and `a` on Windows and macOS, and in a directory of Linux that folds the case of its names. Only a directory may be named more than once, by the same name | Make the archive with one entry for each name |
| `behindLink(path, link)` | The entry `path` is at the name of the archive's symbolic link `link`, or below it, so that it would be written through the link | Refuse the archive: no sound one has such an entry |
| `linkLeaves(path, target)` | The target of the symbolic link `path` may lead out of the directory: it is absolute, begins with a drive, has a `..` behind a name or more of them than the link is deep, or is empty. On Windows it is also one with a `\` or with a name that Windows would read as something else | Refuse the archive, or make it with a link that stays inside |
| `targetMissing(path, target)` | The hard link `path` names `target`, which is no file and no symbolic link that the archive has before it. A file of that name in the directory is not taken for it | Make the archive with the file in it, before its hard link |
| `uncreated(path, failure)` | The system refused to create, inspect or move an entry at `path`, or to remove its private name after making a hard link. `failed` is a full disk among others, a system that lets the process make no symbolic link, and a directory that is on another file system than the one it lies in. `accessDenied` of a directory `.maxon-extract-...`, which is left as it is, says that another user may write in it: one put a directory of their own in the place of the private one that an extraction makes, or the file system lets all users write in every directory | As `failure` says: `busy` is a file that another program holds and, under `replace` on Windows, one that a program or a library is loaded from: end that program. A directory on another file system can be extracted into itself. Extract where no other user may write |
| `unfitFileSystem(path)` | The file system of `path` supports neither exclusive rename nor hard links, as with FAT under some drivers. The extraction stops before reading the first entry | Extract into a directory on another file system and copy from there |
| `tooLarge` | The archive unpacks to more bytes than `ArchiveLimits.bytes` | Refuse it, or allow more |
| `tooManyEntries` | The archive has more entries than `ArchiveLimits.entries` | Refuse it, or allow more |
| `unrestored(stage, reason)` | The extraction failed and could not undo every change. `reason` names the entries that could not be removed or put back and gives the location of any saved in `stage`. Restoring an entry never overwrites one that another program put at its name. On a file system that gives a moved file another identity, as FAT may on Windows, the extraction leaves it in place because it cannot tell whose file it is | Move what is wanted out of `stage` before deleting it. No later extraction uses or removes it |
| `leftover(stage)` | Everything is extracted, but the directory `stage`, with the files that were replaced, could not be removed. On Windows a program that runs from a replaced file is a cause: one that started while the extraction ran, or one whose file is read-only | Delete `stage` once the program has ended |
| `uncleared(stage, reason)` | The extraction failed and could not remove its private directory `stage`, which may hold files from the file system check or the archive. `reason` says why the extraction failed and which removal failed | Address the failure that `reason` describes and delete `stage` |

| Member | Returns | Description |
|--------|---------|-------------|
| `displayReason()` | `String` | Renders any case as one line. |

### ArchiveFormat

```maxon
enum ArchiveFormat
	tar
	tarGzip
	zip
end 'ArchiveFormat'
```

| `ArchiveFormat` case | Format |
|----------------------|--------|
| `tar` | A tar archive, not compressed |
| `tarGzip` | A tar archive compressed with gzip, a `.tar.gz` file |
| `zip` | A zip archive, whose files are each compressed with DEFLATE. Zip has no hard link and no special file: a writer refuses an entry of either |

### TarReader

`TarReader with Source` is the [`ArchiveReader`](#archivereader) of a tar archive that it reads from a
[`ByteSource`](#bytesource). For a `.tar.gz` file the source is a [`GzipReader`](#gzipreader) over the
compressed source. The ustar and pax formats of POSIX are read, GNU tar's long names and large numbers, and
the older format.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `TarReader.over(consumes source)` | `TarReader` | — | A reader of the archive that `source` gives. |
| `next()` | `EntryOrEnd` | `ArchiveError` | The next entry, or `ended` after the last and by every later call. Content of the entry before that `readContent` has not given is passed over. |
| `readContent(most ReadCapacity)` | `ByteArray` | `ArchiveError` | The next bytes of the content of the entry that `next` last gave, at most `most` of them, and an empty array once all of it has been given. An entry that is no file has no content, and after a `next` that gave no entry there is none. |
| `source` | field, `Source` | — | The source the reader reads. |

What an entry holds:

- Its name is an [`ArchivePath`](#archivepath), and so is a hard link's target. An entry `./`, which is the
  directory itself, is passed over.
- A symbolic link's target is given as the archive holds it, and can lead anywhere.
- A device or a FIFO is `ArchiveEntryKind.special`.
- Of the mode, the nine bits of read, write and execute. The time is cut down to whole nanoseconds.
- The owner of an entry is not given.

What fails:

- `unsafePath` refuses one entry, for its name or its link's target. The next call of `next` goes on with the
  entry after it, so that a program can tell what else the archive holds.
- Every other fault of the archive stays, and each later call throws it again. `cutOff`: the archive stops
  inside a header or a content. `endMissing`: from the `next` after the last entry of an archive with no end
  mark, which is two blocks of zeros or one at the end of the source. `malformed`: the archive breaks the
  rules of the format, a checksum of a header among them.
- `unsupported`: a sparse file (the reason says `sparse file` and names it), a volume of a split archive, an
  incremental listing, an extension of Solaris's tar, GNU tar's old form of long names, an extended header
  over 1 MiB, or a name or link target that is not UTF-8.
- `unsupported` too for a name or a link's target of more than 65,535 bytes, as the archive states it, a
  directory's `/` at its end included.
- An error of the source is `unread` and loses nothing: after a `timedOut`, a later call goes on from where it
  was.
- Behind the end mark the source is read to its end, and what it gives is dropped, before `next` gives `ended`,
  so that a fault that the source finds there, a wrong checksum of a gzip file among them, is thrown first.
- One call of `next` reads at most 16 MiB, 16,777,216 bytes, of the archive beyond the content of the entry
  before, which it passes over: headers, `./` entries, volume labels, extended headers and what is behind the
  end mark among them. Past that the archive is `malformed`. So `next` ends over a source that never does,
  unless that source is inside the content of an entry whose stated size it has not reached. A call that
  follows one that threw `unread` counts on from it.

The reader holds what one call asks of the content, the chunk of the source it is in, and of the headers only
what has arrived. A reader over a linear source, as a [`FileSource`](#filesource), is linear too: it is ended
by ending the field, `reader.source.close()`.

Sparse files are stored by some programs as their data and a map of their holes, which is not read. GNU tar
does so only when asked, with `--sparse`. bsdtar does so for any file with holes: give it `--no-read-sparse`.

```maxon
typealias Writer = TarWriter with BytesSink

typealias Reader = TarReader with BytesSource

function sample() returns ByteArray throws ArchiveError
	var writer = Writer.over(BytesSink.create())
	try writer.begin(ArchiveEntry.create(ArchivePath from "notes.txt", kind: ArchiveEntryKind.file(6))) otherwise (e) 'refused'
		writer.abandon()
		throw e
	end 'refused'
	try writer.writeContent(b"hello\n") otherwise (e) 'unwritten'
		writer.abandon()
		throw e
	end 'unwritten'
	let sink = try writer.finish()
	return sink.finish()
end 'sample'

function list(mutates reader Reader) throws ArchiveError
	while true 'entries'
		let given = try reader.next()
		match consumes given 'given'
			entry(entry) then print("{entry.path.text}\n")
			ended then break 'entries'
		end 'given'
		while true 'content'
			let chunk = try reader.readContent(4096)
			if chunk.isEmpty() then break
			print(String.from(chunk))
		end 'content'
	end 'entries'
end 'list'

function main() returns ExitCode
	let archive = try sample() otherwise return 1
	var reader = Reader.over(BytesSource.over(archive.clone()))
	try list(reader) otherwise (e) 'unread'
		print("{e.displayReason()}\n")
		return 2
	end 'unread'
	return 0
end 'main'
```

```stdout
notes.txt
hello
```

### TarWriter

`TarWriter with Sink` writes a tar archive to a [`ByteSink`](#bytesink): a ustar header for each entry, and
before it a pax extended header where the ustar header cannot hold a value. A
[`GzipWriter`](#gzipwriter) as the sink makes a `.tar.gz` file, and a [`FileSink`](#filesink) puts either
into a file.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `TarWriter.over(consumes sink)` | `TarWriter` | — | A writer to `sink`. |
| `begin(entry ArchiveEntry)` | — | `ArchiveError` | Write what stands before the content of `entry`. |
| `writeContent(content ArrayView with Byte)` | — | `ArchiveError` | Write the next bytes of the content of the entry that `begin` was last given, and did not refuse. |
| `finish()` | `Sink` | `ArchiveError` | End the archive with its end mark and give the sink back. Where this fails, or the archive is unusable already, the sink is abandoned and the failure thrown. |
| `abandon()` | — | — | Abandon the sink, leaving the archive without its end. |

- The writer is linear: it ends with `finish` or `abandon`.
- The same entries with the same content give the same bytes on every host, however the content is split. The
  owner is 0 with no names. The permission bits are 0755 for a directory and for what anyone may execute, and
  0644 for every other entry. A directory's name ends in `/`.
- A file's size is given first, in its entry. Content that would pass it is `sizeDiffers` at once, and content
  that falls short of it is `sizeDiffers` from the next `begin`, or from `finish`.
- After `sizeDiffers`, or a write that the sink refuses, `unwritten`, the archive is unusable: the sink is
  written to no more, and every later call throws that first failure.
- `begin` refuses, writing nothing and leaving the writer as it was: a `special` entry, a file too large for
  the format, and a name or link target that is not UTF-8 or has more than 65,535 bytes, a directory's `/` at
  its end included (`unsupported`); and a symbolic link's target that is empty or holds a zero byte
  (`unsafePath`).
- `writeContent` before the first entry, or after a `begin` that refused its entry, is `unsupported`, even with no
  bytes: nothing is written, the entry before is as it was, and the writer stays as it was.

```maxon
typealias Compressor = GzipWriter with BytesSink

typealias Packer = TarWriter with Compressor

typealias Unpacked = GzipReader with BytesSource

typealias Unpacker = TarReader with Unpacked

function pack(mutates writer Packer) throws ArchiveError
	let script = "#!/bin/sh\necho hello\n".toByteArray()
	try writer.begin(ArchiveEntry.create(ArchivePath from "tool", kind: ArchiveEntryKind.directory))
	let run = ArchiveEntry.create(ArchivePath from "tool/run", kind: ArchiveEntryKind.file(script.count() as FileSize), permissions: FilePermissions.bits(0o755))
	try writer.begin(run)
	try writer.writeContent(script)
end 'pack'

function show(mutates reader Unpacker) throws ArchiveError
	while true 'entries'
		let given = try reader.next()
		match consumes given 'given'
			entry(entry) then print("{entry.path.text}\n")
			ended then break 'entries'
		end 'given'
	end 'entries'
end 'show'

function main() returns ExitCode
	var writer = Packer.over(Compressor.over(BytesSink.create(), effort: DeflateEffort.smallest))
	try pack(writer) otherwise (e) 'refused'
		print("{e.displayReason()}\n")
		writer.abandon()
		return 1
	end 'refused'
	let compressor = try writer.finish() otherwise return 2
	let sink = try compressor.finish() otherwise return 3
	let archive = sink.finish()
	var reader = Unpacker.over(Unpacked.over(BytesSource.over(archive.clone())))
	try show(reader) otherwise return 4
	return 0
end 'main'
```

```stdout
tool
tool/run
```

### ZipReader

`ZipReader with Store` is the [`ArchiveReader`](#archivereader) of a zip archive that a
[`ByteStore`](#bytestore) holds, an open file among them. Stored and DEFLATE entries are read, ZIP64 records,
data descriptors, the extended timestamp and the Unicode Path field, and archives with bytes in front of them
or zeros behind them. The entries are given in the order of the archive's directory.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `ZipReader.over(consumes store)` | `ZipReader` | — | A reader of the archive that `store` holds, of which nothing is read yet. |
| `next()` | `EntryOrEnd` | `ArchiveError` | The next entry, or `ended` after the last and by every later call. Content of the entry before that `readContent` has not given is passed over, unread. |
| `readContent(most ReadCapacity)` | `ByteArray` | `ArchiveError` | The next bytes of the content of the entry that `next` last gave, at most `most` of them, and an empty array once all of it has been given. An entry that is no file has no content, and after a `next` that gave no entry there is none. |
| `store` | field, `Store` | — | The store the reader reads. A reader over a linear store is ended by ending it: `reader.store.close()`. |

What is read when:

- The first `next` reads the end records and the whole directory, and checks what the directory alone says of
  every entry.
- Each `next` reads the local header and data descriptor of its entry and holds them against the directory.
- A content is read by `readContent` alone, which checks its size and CRC-32 at its end. A program that only
  lists an archive checks the content of no file, and lists an encrypted file or one of another method.
  `next` reads and checks a symbolic link's target, which is its content, and the content of a directory, which
  is empty.

What an entry holds:

- Its name is that of its Unicode Path field where it has a usable one, and otherwise the stored bytes. UTF-8
  is taken as it stands, with or without the flag that states it. The name is an [`ArchivePath`](#archivepath)
  and holds no `\`. An entry `./`, which is the directory itself, is passed over.
- A symbolic link's target is given as the archive holds it, and can lead anywhere.
- An entry that a Unix writer made has the nine bits of read, write and execute of its mode, and any other has
  the usual permissions of its kind.
- The time is that of the extended timestamp, and otherwise the DOS date and time, which have no time zone,
  taken as UTC. Numbers that name no date are 1980-01-01T00:00:00Z.

What fails:

- `unsafePath` refuses one entry, for its name or its link's target. The next call of `next` goes on with the
  entry after it.
- Every other fault of the archive stays, and each later call throws it again. `cutOff`: the archive has no end
  record, being cut off, or states more than the store holds. `malformed`: it is no zip archive, or it breaks
  the rules of the format, two of its entries sharing bytes among them. `checksum` and `sizeDiffers`: a content
  is not what the directory states.
- `unsupported`: an encrypted entry, a method other than stored and DEFLATE, a split archive, a name or
  link target that is not UTF-8, or a link target of more than 65,535 bytes.
- An error of the store is `unread` and loses nothing: the same call can be made again.

Beside the entry at hand, the reader holds the bytes of the directory, 8 bytes for each of its entries, and
buffers of some 200 KiB; a content passes through it in pieces.

### ZipWriter

`ZipWriter with Sink` writes a zip archive to a [`ByteSink`](#bytesink), which need not seek, so a
[`FileSink`](#filesink) puts it into a file. A file's content is deflated and followed by a data descriptor. An
empty file, a directory and a symbolic link, whose content is its target, are stored, with everything in the
local header. ZIP64 records are written where a value needs them.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `ZipWriter.over(consumes sink, effort: = DeflateEffort.normal)` | `ZipWriter` | — | A writer to `sink`, which deflates with `effort`. |
| `begin(entry ArchiveEntry)` | — | `ArchiveError` | Write what stands before the content of `entry`, which is all of an entry that has none. |
| `writeContent(content ArrayView with Byte)` | — | `ArchiveError` | Write the next bytes of the content of the entry that `begin` was last given, and did not refuse. |
| `finish()` | `Sink` | `ArchiveError` | End the archive with its directory and give the sink back. Where this fails, or the archive is unusable already, the sink is abandoned and the failure thrown. |
| `abandon()` | — | — | Abandon the sink, leaving the archive without its end. |

- The writer is linear: it ends with `finish` or `abandon`.
- The same entries with the same content give the same bytes on every host, however the content is split. Each
  entry is stated as a Unix writer's. The permission bits are 0755 for a directory and for what anyone may
  execute, and 0644 for every other entry. A directory's name ends in `/`, and a name that is not ASCII is
  stated to be UTF-8.
- The modification time is stated twice. The DOS date and time hold it as UTC, from 1980 to 2107 to two
  seconds, an earlier time as the first that they hold. The extended timestamp field holds it in whole seconds
  of 32 bits, from 1901 to 2038, and is left out beyond them. A fraction of a second is dropped.
- A file's size is given first, in its entry. Content that would pass it is `sizeDiffers` at once, and content
  that falls short of it is `sizeDiffers` from the next `begin`, or from `finish`.
- What is written waits until there is a chunk of it, so the sink may refuse at a later call than the one that
  gave the bytes. After `sizeDiffers`, or a write that the sink refuses, `unwritten`, the archive is unusable:
  the sink is written to no more, and every later call throws that first failure.
- `begin` refuses, writing nothing and leaving the writer as it was: a hard link or a `special` entry, of which
  zip has neither, a name or link target that is not UTF-8 or has more than 65,535 bytes, a directory's `/` at
  its end included, and a time before December 1901 or after 2107 (`unsupported`); and a name that holds a `\`
  or begins with a letter and `:`, and a symbolic link's target that is empty or holds a zero byte
  (`unsafePath`).
- `writeContent` before the first entry, or after a `begin` that refused its entry, is `unsupported`, even with no
  bytes: nothing is written, and the writer stays as it was.
- An archive in which a name or a content would be read as a second end record is `unsupported` from `finish`.

```maxon
typealias Packer = ZipWriter with BytesSink

function pack(mutates writer Packer) throws ArchiveError
	let script = "#!/bin/sh\necho hello\n".toByteArray()
	try writer.begin(ArchiveEntry.create(ArchivePath from "tool", kind: ArchiveEntryKind.directory))
	let run = ArchiveEntry.create(ArchivePath from "tool/run", kind: ArchiveEntryKind.file(script.count() as FileSize), permissions: FilePermissions.bits(0o755))
	try writer.begin(run)
	try writer.writeContent(script)
end 'pack'

function main() returns ExitCode
	var writer = Packer.over(BytesSink.create(), effort: DeflateEffort.smallest)
	try pack(writer) otherwise (e) 'refused'
		print("{e.displayReason()}\n")
		writer.abandon()
		return 1
	end 'refused'
	let sink = try writer.finish() otherwise return 2
	let archive = sink.finish()
	let signature = try archive.slice(0, endIndex: 2) otherwise return 3
	print("{String.from(signature.toArray())}\n")
	return 0
end 'main'
```

```stdout
PK
```


## Pem

`Pem` reads and writes PEM text (RFC 7468): the `-----BEGIN CERTIFICATE-----` blocks that carry
certificates and keys, each a label and a base64 body.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Pem.decode(text String)` | `PemBlocks` | `PemError` | Every block in `text`, in order, duplicate labels kept. A text with no blocks gives an empty list. |
| `Pem.encode(label String, data ByteArray)` | `String` | `PemError` | One block: the BEGIN line, the base64 of `data` in lines of 64 characters, and the END line, each ending in LF. |

### PemBlock

A `PemBlock` is one block of PEM text.

| Member | Returns | Description |
|--------|---------|-------------|
| `label` | field, `String` | The text between `-----BEGIN ` and `-----`, such as `CERTIFICATE`. |
| `bytes` | field, `ByteArray` | The decoded body. |

| Name | Definition |
|------|------------|
| `PemBlocks` | `Array with PemBlock` |

### PemError

`PemError` is what `Pem.decode` and `Pem.encode` throw.

`decode` accepts LF and CRLF line endings and a last line with no line break. Text before, between and
after blocks is skipped, including a stray END line and a malformed BEGIN line. Trailing spaces and tabs
after a boundary's `-----` are allowed, and whitespace anywhere in a body is removed before the body is
decoded with `Base64.decode`.

| `PemError` case | When |
|-----------------|------|
| `unterminatedBlock` | A BEGIN line with no END line before the next BEGIN line or the end of the text. |
| `labelMismatch` | A line inside a block that starts with `-----END ` and names anything but the block's exact label. |
| `invalidBody` | A body that fails strict base64 decoding once whitespace is removed. |
| `invalidLabel` | `encode` only: a label RFC 7468 refuses. A label is empty, or printable ASCII characters joined by single spaces or hyphens. |

### Writing and reading a block

```maxon
function main() returns ExitCode
	let text = try Pem.encode("PUBLIC KEY", data: "key bytes".toByteArray()) otherwise return 1
	print(text)
	let blocks = try Pem.decode("a comment line\n{text}") otherwise return 1
	for block in blocks 'each'
		print("{block.label}: {String.from(block.bytes)}\n")
	end 'each'
	return 0
end 'main'
```

Output:

```stdout
-----BEGIN PUBLIC KEY-----
a2V5IGJ5dGVz
-----END PUBLIC KEY-----
PUBLIC KEY: key bytes
```

## Der

`DerReader` reads DER, the strict binary encoding of ASN.1 (ITU-T X.690 section 10) that certificates and
keys use, one element at a time. Each read consumes the next element, checks its tag, and checks it against
the DER rules; a constructed element is entered as a new reader over its content.

### DerReader

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `DerReader.create(bytes ByteArray)` | `DerReader` | — | A reader positioned at the first element of `bytes`. |
| `isAtEnd()` | `bool` | — | Whether every element has been read. |
| `finish()` | — | `DerError` | `trailingData` unless every element has been read. |
| `peekHeader()` | `DerHeader` | `DerError` | The next element's header, leaving the element unread. |
| `enterSequence()` | `DerReader` | `DerError` | A reader over the content of the next element, a SEQUENCE. |
| `enterSet()` | `DerReader` | `DerError` | A reader over the content of the next element, a SET. The order of a SET OF is not checked. |
| `enterExplicit(tagNumber DerTagNumber)` | `DerReader` | `DerError` | A reader over the content of the next element, a constructed context-specific `[tagNumber]`, the explicit tag X.509 writes. |
| `readInteger()` | `ByteArray` | `DerError` | A non-negative INTEGER's big-endian magnitude, without its sign octet. Zero is one zero octet. |
| `readObjectIdentifier()` | `ByteArray` | `DerError` | An OBJECT IDENTIFIER's content octets, such as `2a864886f70d010101` for `rsaEncryption`. |
| `readNull()` | — | `DerError` | Consumes a NULL. |
| `readBitString()` | `DerBitString` | `DerError` | A primitive BIT STRING. |
| `readOctetString()` | `ByteArray` | `DerError` | A primitive OCTET STRING's content. |
| `readUtcTime()` | `UnixSeconds` | `DerError` | A UTCTime `YYMMDDHHMMSSZ`. Years `50` to `99` are 1950 to 1999 and `00` to `49` are 2000 to 2049 (RFC 5280 section 4.1.2.5.1). |
| `readGeneralizedTime()` | `UnixSeconds` | `DerError` | A GeneralizedTime `YYYYMMDDHHMMSSZ`. Fractional seconds, which RFC 5280 forbids, are refused. |
| `readSignedInteger()` | `ByteArray` | `DerError` | An INTEGER of either sign, as its content octets: minimal big-endian two's complement. |
| `readBoolean()` | `bool` | `DerError` | A BOOLEAN, whose one content octet is `00` or `ff`. |
| `readString()` | `String` | `DerError` | A UTF8String, PrintableString, IA5String, TeletexString (each octet one ISO 8859-1 character), BMPString (UTF-16BE) or UniversalString (UTF-32BE), decoded. |
| `readElement()` | `ByteArray` | `DerError` | The next element, whatever its tag, as its whole encoding: identifier, length and content octets. |
| `readImplicit(tagNumber DerTagNumber)` | `ByteArray` | `DerError` | The content of a primitive context-specific `[tagNumber]`, the implicit tag X.509 writes on a key identifier or a dNSName. |
| `readImplicitBitString(tagNumber DerTagNumber)` | `DerBitString` | `DerError` | A primitive context-specific `[tagNumber]` holding an implicitly tagged BIT STRING. |
| `readImplicitSignedInteger(tagNumber DerTagNumber)` | `ByteArray` | `DerError` | A primitive context-specific `[tagNumber]` holding an implicitly tagged INTEGER, as `readSignedInteger` answers it. |

### DerHeader

A `DerHeader` is the identifier and length octets of one element, as `peekHeader` returns them.

| Member | Returns | Description |
|--------|---------|-------------|
| `tagClass` | field, `DerTagClass` | The class of the tag. |
| `tagNumber` | field, `DerTagNumber` | The tag number within its class. |
| `length` | field, `DerLength` | The number of content octets. |
| `isConstructed()` | `bool` | Whether the element holds further elements rather than content octets. |

### DerBitString

A `DerBitString` is a BIT STRING's content: whole octets, the last of which may carry unused low bits, always zero.

| Member | Returns | Description |
|--------|---------|-------------|
| `bytes()` | `ByteArray` | The octets after the unused-bits octet. |
| `unusedBits` | field, `DerUnusedBits` | How many low bits of the last octet are not part of the string. |

### DerTagClass

`DerTagClass` is the class bits of an identifier octet (X.690 section 8.1.2.2).

```maxon
enum DerTagClass
	universal
	application
	contextSpecific
	private
end 'DerTagClass'
```

| Name | Definition |
|------|------------|
| `DerTagNumber` | `int(0 to u32.max)` |
| `DerLength` | `int(0 to u64.max)`, implementing `Count` |
| `DerUnusedBits` | `int(0 to 7)` |

### DerError

`DerError` is what a `DerReader` throws when the element it was asked to read breaks the rules.

| `DerError` case | When |
|-----------------|------|
| `truncated` | The input ends inside a header, or an element's content runs past the input or past the element holding it. |
| `indefiniteLength` | The length octet `0x80`, BER's indefinite form. |
| `nonMinimalLength` | A long-form length the short form or fewer octets could carry. |
| `nonMinimalTagNumber` | A high-tag-number form holding a number below 31, or one with a leading `0x80` octet. |
| `tagNumberTooLarge` | A tag number above `DerTagNumber`. |
| `unexpectedTag` | The element is not the type the read asked for, the constructed form of a primitive type included. |
| `trailingData` | `finish` found an element left. |
| `emptyInteger` | An INTEGER with no content octets. |
| `nonMinimalInteger` | An INTEGER with a redundant leading `00` or `ff` octet. |
| `negativeInteger` | An INTEGER whose sign bit is set. |
| `invalidNull` | A NULL with content. |
| `invalidBitString` | A BIT STRING with no unused-bits octet, more than 7 unused bits, unused bits and no data, or a set unused bit. |
| `invalidObjectIdentifier` | An empty OBJECT IDENTIFIER, a subidentifier with a leading `0x80` octet, or a last octet with its continuation bit set. |
| `invalidTime` | A time not in the form above, or a date or clock time that does not exist. |
| `invalidBoolean` | A BOOLEAN that is not one octet of `00` or `ff`. |
| `invalidString` | Text outside its string type: malformed UTF-8, a PrintableString character outside `A-Z a-z 0-9`, space and `' ( ) + , - . / : = ?`, an IA5String octet above `7f`, a BMPString or UniversalString of partial units, or a surrogate or a value above U+10FFFF. |

### Reading a SEQUENCE

```maxon
function main() returns ExitCode
	var outer = DerReader.create(ByteArray from [0x30, 0x06, 0x02, 0x01, 0x05, 0x02, 0x01, 0x80])
	var numbers = try outer.enterSequence() otherwise return 1
	let first = try numbers.readInteger() otherwise return 1
	print("{Hex.encode(first)} {numbers.isAtEnd()}\n")
	_ = try numbers.readInteger() otherwise (e) 'refused'
		print("{e}\n")
		return 0
	end 'refused'
	return 1
end 'main'
```

```stdout
05 false
negativeInteger
```

## Key material

Where the CPU has the instructions they need, `Aes`, `AesGcm`, `ChaCha20`, `ChaCha20Poly1305`'s encryption, `Hmac`, `Hkdf`
and Ed25519's hashes of the private key and of its nonce's input do their work on a key in routines of the runtime that clear
what they used. Once such a routine has returned, it leaves nothing of a key on the thread's stack, on its signal stack or in
the registers a call may change.

The promise ends there. None of the following is cleared:

- **Memory the program owns.** Key arrays, the key schedules and other values a cipher holds, and arrays derived from a key
  keep their bytes when they are dropped.
- **What `sha256`, `sha384`, `sha512`, `sha1` and a `Digest` hash.** They take data that is no key: a secret hashed by
  them directly is not cleared. `hmac` and `hkdf` take a key and clear what the CPU's instructions used of it.
- **The library's portable code**, whose stack frames keep what it computed with: the bitsliced AES and GHASH, the portable
  ChaCha20 and SHA rounds (which run where the CPU lacks the instructions), Poly1305, the elliptic curves, RSA, DER and PEM
  reading, and TLS's key schedule and PRF.
- **A program run by `maxon-dev interp` or built for `wasm32-wasi`**, which run the portable code alone.
- **A process that a panic ends**, which stops before anything is cleared.

## Sha2

The SHA-2 hash functions of FIPS 180-4. `sha256`, `sha384` and `sha512` hash a whole `ByteArray`; a
`Digest` takes the message in chunks. SHA-256 runs on the CPU's SHA-256 instructions where it has them
(SHA-NI on x64, the ARMv8 SHA2 extension on arm64) and in portable code elsewhere, with the same digest
either way.

| Function | Returns | Description |
|----------|---------|-------------|
| `sha256(data ArrayView with Byte)` | `ByteArray` | The 32-byte SHA-256 digest. |
| `sha384(data ArrayView with Byte)` | `ByteArray` | The 48-byte SHA-384 digest. |
| `sha512(data ArrayView with Byte)` | `ByteArray` | The 64-byte SHA-512 digest. |
| `sha1(data ArrayView with Byte)` | `ByteArray` | The 20-byte SHA-1 digest. SHA-1 is broken: two messages with one digest can be made, so it is here only to work with what names things by it (git's object names, old protocols), never to protect anything; use `sha256` there. |

### HashAlgorithm

`HashAlgorithm` names one of the SHA-2 functions for `Digest`, [`hmac`](#hmac) and the [HKDF](#hkdf)
functions.

```maxon
enum HashAlgorithm
	sha256
	sha384
	sha512
end 'HashAlgorithm'
```

| Member | Returns | Description |
|--------|---------|-------------|
| `blockBytes()` | `HashBlockBytes` | The block the function compresses: 64 bytes for `sha256`, 128 for `sha384` and `sha512`. |
| `digestBytes()` | `HashDigestBytes` | The digest size: 32, 48 or 64 bytes. |

| Name | Definition |
|------|------------|
| `HashBlockBytes` | `int(64 to 128)`, implementing `Count` |
| `HashDigestBytes` | `int(32 to 64)`, implementing `Count` |

### Digest

A `Digest` hashes a message fed in chunks. The digest depends only on the bytes passed to `update`, so
every way of splitting a message gives its one-call digest.

| Member | Returns | Description |
|--------|---------|-------------|
| `Digest.create(algorithm HashAlgorithm)` | `Digest` | A new hash of the empty message, sharing nothing with any other. |
| `Digest.createSha1()` | `Digest` | A new SHA-1 hash of the empty message; see `sha1` for why SHA-1 is only for work that names things by it. |
| `usesHardware()` | `bool` | Whether this digest uses the processor's SHA instructions for compression. The choice is made when the digest is created and depends on the algorithm and processor. |
| `update(data ArrayView with Byte)` | — | Feed `data` into the hash. An empty `data` leaves it unchanged. |
| `finalize()` | `ByteArray` | The digest of every byte passed to `update`, in order. |

`finalize` ends a `Digest`: a later `update` or `finalize` on it panics.

```maxon
function main() returns ExitCode
	var digest = Digest.create(HashAlgorithm.sha256)
	digest.update("a".toByteArray())
	digest.update("bc".toByteArray())
	print("{Hex.encode(digest.finalize())}\n")
	print("{sha384("abc".toByteArray()).count()} {sha512("abc".toByteArray()).count()}\n")
	return 0
end 'main'
```

```stdout
ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad
48 64
```

The first line is the SHA-256 digest of `abc`.

## Hmac

`hmac` computes a message authentication code (RFC 2104, FIPS 198-1) over a SHA-2 function, and
`constantTimeEqual` checks a received code against the computed one.

| Function | Returns | Description |
|----------|---------|-------------|
| `hmac(algorithm HashAlgorithm, key ByteArray, message ByteArray)` | `ByteArray` | The full-length HMAC of `message` under `key`: `algorithm.digestBytes()` bytes. A key of any length is accepted; one longer than `algorithm.blockBytes()` is hashed first. |
| `constantTimeEqual(a ByteArray, b ByteArray)` | `bool` | Whether `a` and `b` hold the same bytes. For equal lengths every byte pair is compared, so the running time reveals the length and nothing else. |

Compare codes with `constantTimeEqual`: a comparison that stops at the first differing byte tells an
attacker how much of a forged code was right.

```maxon
function main() returns ExitCode
	let key = "Jefe".toByteArray()
	let tag = hmac(HashAlgorithm.sha256, key: key, message: "what do ya want for nothing?".toByteArray())
	let received = hmac(HashAlgorithm.sha256, key: key, message: "what do ya want for nothing?".toByteArray())
	print("{Hex.encode(tag)} {constantTimeEqual(tag, b: received)}\n")
	return 0
end 'main'
```

```stdout
5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843 true
```

## Hkdf

HKDF (RFC 5869) derives keys from secret input: `hkdfExtract` concentrates it into a pseudorandom key,
and `hkdfExpand` stretches that key into the bytes asked for, bound to an `info` string. `hkdf` does
both.

| Function | Returns | Throws | Description |
|----------|---------|--------|-------------|
| `hkdfExtract(algorithm HashAlgorithm, salt ByteArray, inputKeyMaterial ByteArray)` | `ByteArray` | — | The pseudorandom key: the HMAC of `inputKeyMaterial` keyed by `salt`. An empty salt gives the same key as `algorithm.digestBytes()` zero bytes. |
| `hkdfExpand(algorithm HashAlgorithm, pseudoRandomKey ByteArray, info ByteArray, length HkdfOutputLength)` | `ByteArray` | `HkdfError` | `length` bytes of key material. A shorter output is a prefix of a longer one from the same inputs. |
| `hkdf(algorithm HashAlgorithm, salt ByteArray, inputKeyMaterial ByteArray, info ByteArray, length HkdfOutputLength)` | `ByteArray` | `HkdfError` | `hkdfExpand` of `hkdfExtract`, with `length` checked before anything is derived. |

`length` reaches 255 times `algorithm.digestBytes()`: 8160 bytes for SHA-256, 12240 for SHA-384 and
16320 for SHA-512. A longer one throws `HkdfError.outputTooLong`.

| Name | Definition |
|------|------------|
| `HkdfOutputLength` | `int(0 to 16321)`, implementing `Count` |

### HkdfError

`HkdfError` is what `hkdfExpand` and `hkdf` throw.

```maxon
enum HkdfError implements Error
	outputTooLong
end 'HkdfError'
```

### Deriving a key

```maxon
function main() returns ExitCode
	let secret = "shared secret".toByteArray()
	let key = try hkdf(HashAlgorithm.sha256, salt: ByteArray.create(0), inputKeyMaterial: secret, info: "client key".toByteArray(), length: 16) otherwise return 1
	print("{key.count()}\n")
	_ = try hkdf(HashAlgorithm.sha256, salt: ByteArray.create(0), inputKeyMaterial: secret, info: ByteArray.create(0), length: 8161) otherwise (e) 'refused'
		print("{e}\n")
		return 0
	end 'refused'
	return 1
end 'main'
```

```stdout
16
outputTooLong
```

## Rsa

`Rsa` verifies RSA signatures under RSASSA-PKCS1-v1_5 and RSASSA-PSS, and makes signatures under both
(RFC 8017), over SHA-256, SHA-384 or SHA-512. PSS uses MGF1 over the same hash and a salt as long as the
digest, the parameters of TLS 1.3's `rsa_pss_rsae_*` schemes; PKCS #1 v1.5 is the `rsa_pkcs1_*` schemes of
TLS 1.2.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Rsa.verifyPkcs1v15(publicKey ByteArray, hash HashAlgorithm, message ByteArray, signature ByteArray)` | `bool` | `RsaError` | Whether `signature` is the PKCS #1 v1.5 signature of `message`. The expected encoded block is built and compared whole, so no lenient parse of the signature's block can accept a forgery. |
| `Rsa.verifyPss(publicKey ByteArray, hash HashAlgorithm, message ByteArray, signature ByteArray)` | `bool` | `RsaError` | Whether `signature` is the PSS signature of `message`. A signature made with another salt length is `false`. |
| `Rsa.signPkcs1v15(privateKey ByteArray, hash HashAlgorithm, message ByteArray)` | `ByteArray` | `RsaError` | The PKCS #1 v1.5 signature of `message`, exactly as long as the modulus. The signature is a function of the key, the hash and the message alone. |
| `Rsa.signPss(privateKey ByteArray, hash HashAlgorithm, message ByteArray, salt ByteArray)` | `ByteArray` | `RsaError` | The PSS signature of `message`, exactly as long as the modulus. Pass `hash.digestBytes()` fresh bytes from a [`Random`](#random) as `salt` for every signature. |

A public key is a DER SubjectPublicKeyInfo (RFC 5280), the form a certificate carries: `rsaEncryption` with
NULL parameters, a modulus of 2048 to 4096 bits that is odd, and an odd exponent `e` with `3 <= e < n`. A
private key is a DER PKCS #8 `PrivateKeyInfo` without attributes, holding a two-prime `RSAPrivateKey` with
the same modulus and exponent rules whose values agree: `p * q == n`, `e * d == 1` modulo `p - 1` and
`q - 1`, `dP` and `dQ` are `d` reduced modulo `p - 1` and `q - 1`, and `qInv * q == 1` modulo `p`. PEM keys
are decoded with [`Pem`](#pem) first.

### RsaError

`RsaError` is what the `Rsa` functions throw. The checks run in order and the first that fails is thrown:

| `RsaError` case | When |
|-----------------|------|
| `invalidPublicKey` | The public key breaks any rule above, or is not strict DER. |
| `invalidPrivateKey` | The private key breaks any rule above, or is not strict DER. |
| `invalidSignatureLength` | Verification only: the signature is not exactly as long as the modulus. |
| `invalidSaltLength` | `signPss` only: the salt is not exactly `hash.digestBytes()` long. |

Every other wrong signature, including one whose value is not below the modulus, verifies as `false`.

`signPkcs1v15` and `signPss` take time independent of the private key: the exponentiation walks the
exponent in fixed 4-bit windows, picks each table entry by masking every entry, and never branches or
indexes memory on a secret value. The input is blinded by a random factor drawn from [`Random`](#random), and
the signature is checked with the public exponent before it is returned. When the operating system cannot
supply random bytes, `signPkcs1v15` and `signPss` panic.

```maxon
function main() returns ExitCode
	let message = "hello".toByteArray()
	_ = try Rsa.verifyPss(ByteArray.create(0), hash: HashAlgorithm.sha256, message: message, signature: ByteArray.create(0)) otherwise (e) 'refused'
		print("{e}\n")
		return 0
	end 'refused'
	return 1
end 'main'
```

```stdout
invalidPublicKey
```

## AesGcm

AES-GCM (NIST SP 800-38D) with a 12-byte nonce and a 16-byte tag, implementing [`Aead`](#aead).
`AesGcm.create(key ByteArray)` takes a 16-, 24- or 32-byte key and throws `AeadError.invalidKeyLength`
for any other. `seal` accepts up to 2^36 − 32 bytes of plaintext, the most its 32-bit block counter
covers. The AES block, counter-mode and Galois-mode (GHASH) operations run on AES-NI on x64 (with PCLMULQDQ, SSSE3 and SSE4.1)
and on the ARMv8 Crypto extension on arm64 (with PMULL) when the CPU provides them, and on a
constant-time software cipher otherwise, including on `wasm32-wasi`; on either path the time taken does
not depend on the key or the data. For `open` the result is also the authentication check.

`sealInto(output ByteArray, at ElementIndex, nonce ByteArray, plaintext ByteArray, additionalData ByteArray)`
writes what `seal` returns into `output` from index `at`, an array the caller owns and may reuse from one call
to the next: the bytes before `at` stay, `output` ends with the tag, and an `output` that ends before `at` is
zero-filled up to it. It throws the errors `seal` throws, and leaves `output` as it was when it does. On the
hardware path `sealInto` allocates nothing when `output` already has the sealed length. `nonce`, `plaintext` and
`additionalData` are read as they were at the call, including when one of them is `output` itself.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `AesGcm.create(key ByteArray)` | `AesGcm` | `AeadError` | The cipher for a 16-, 24- or 32-byte `key`; any other length is `invalidKeyLength`. |
| `seal(nonce ArrayView with Byte, plaintext ArrayView with Byte, additionalData ArrayView with Byte)` | `ByteArray` | `AeadError` | The ciphertext of `plaintext` followed by the 16-byte tag over it and `additionalData`; a nonce of any size but 12 bytes is `invalidNonceLength`. |
| `sealInto(mutates output ByteArray, at ElementIndex, nonce ArrayView with Byte, plaintext ArrayView with Byte, additionalData ArrayView with Byte)` | — | `AeadError` | What `seal` returns, written into `output` from index `at`, as described above. |
| `open(nonce ArrayView with Byte, sealed ArrayView with Byte, additionalData ArrayView with Byte)` | `ByteArray` | `AeadError` | The plaintext of what `seal` returned, or `authenticationFailed` when the tag does not match; no plaintext is released on failure. |
| `sealInPlace(mutates buffer ByteArray, from ElementIndex, until ElementIndex, nonce ArrayView with Byte, additionalData ArrayView with Byte)` | — | `AeadError` | Encrypts `buffer`'s bytes from `from` to `until` where they are and writes the 16-byte tag into the 16 bytes from `until`; the buffer is never grown. On any error `buffer` is exactly as given. |
| `openInPlace(mutates buffer ByteArray, from ElementIndex, until ElementIndex, nonce ArrayView with Byte, additionalData ArrayView with Byte)` | — | `AeadError` | Decrypts the ciphertext in `buffer`'s bytes from `from` to `until` - 16 where it is, checking the 16-byte tag that follows it. A tag that does not match zeroes that range before `authenticationFailed` is thrown. |

### Aes

`Aes` is the AES block cipher (FIPS 197) under one key. `Aes.create(key ByteArray)` takes a 16-, 24- or 32-byte
key and throws `AesError.invalidKeyLength` for any other. A block is a `ByteArray` of exactly 16 bytes; any other
length throws `AesError.invalidBlockLength`. The cipher runs on AES-NI on x64 and on the ARMv8 Crypto extension on
arm64 when the CPU provides them, and on a constant-time software cipher otherwise, including on `wasm32-wasi`;
on either path the time taken is independent of the key and the data.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Aes.create(key ByteArray)` | `Aes` | `AesError` | The cipher for a 16-, 24- or 32-byte `key` (AES-128, AES-192 or AES-256); any other length is `invalidKeyLength`. |
| `encryptBlock(block ByteArray)` | `ByteArray` | `AesError` | The encryption of one block. |
| `decryptBlock(block ByteArray)` | `ByteArray` | `AesError` | The decryption of one block. |
| `encryptBlockInto(block ByteArray, output ByteArray, at ElementIndex)` | nothing | `AesError` | Writes the encryption of `block` into `output` at index `at`. |
| `decryptBlockInto(block ByteArray, output ByteArray, at ElementIndex)` | nothing | `AesError` | Writes the decryption of `block` into `output` at index `at`. |
| `xorKeyStream(nonce ByteArray, counter AesCounter, data ByteArray)` | `ByteArray` | `AesKeyStreamError` | `data` XORed with the counter-mode key stream of a 12-byte `nonce`, the first block's counter being `counter`. Encryption and decryption are the same call. |

The `Into` forms reuse an array the caller owns: they grow `output` to `at + 16` bytes, zero-filled, when it is
shorter, keep the bytes outside the block, and leave `output` as it was when they throw.

The `Into` forms of `encryptBlock`, `decryptBlock` and `xorKeyStream` write the caller's array.

| Name | Definition |
|------|------------|
| `AesCounter` | `int(0 to u32.max)`, the 32-bit big-endian block counter of counter mode |

| Function | Returns | Description |
|----------|---------|-------------|
| `aesHardwareAvailable()` | `bool` | Whether the CPU has the AES instructions `Aes` and `AesGcm` then run on (AES-NI on x64, the ARMv8 Crypto extension on arm64); `false` on every other target. |

### AesError

```maxon
enum AesError implements Error
	invalidKeyLength
	invalidBlockLength
end 'AesError'
```

`AesError` is what `Aes` throws for a key or a block of the wrong size.

### AesKeyStreamError

```maxon
enum AesKeyStreamError implements Error
	invalidNonceLength
	counterOverflow
end 'AesKeyStreamError'
```

`invalidNonceLength` is a nonce of a size other than 12 bytes, and `counterOverflow` is a stream that would carry the
counter past 2^32 − 1.

### Aead

`Aead` is authenticated encryption with associated data: `seal` encrypts a message and appends a 16-byte
tag over it and the associated data, and `open` checks the tag before decrypting. [`AesGcm`](#aesgcm) and
[`ChaCha20Poly1305`](#chacha20poly1305) implement it. Every key, nonce and message is a `ByteArray`, and
the work takes the same time whatever the key and the data hold.

| Requirement | Returns | Throws | Description |
|-------------|---------|--------|-------------|
| `seal(nonce ArrayView with Byte, plaintext ArrayView with Byte, additionalData ArrayView with Byte)` | `ByteArray` | `AeadError` | The ciphertext of `plaintext`, as long as it, followed by the tag. `additionalData` is authenticated and not encrypted. |
| `open(nonce ArrayView with Byte, sealed ArrayView with Byte, additionalData ArrayView with Byte)` | `ByteArray` | `AeadError` | The plaintext of what `seal` returned, given the same nonce and associated data. |
| `sealInPlace(mutates buffer ByteArray, from ElementIndex, until ElementIndex, nonce ArrayView with Byte, additionalData ArrayView with Byte)` | — | `AeadError` | Encrypts `buffer`'s bytes from `from` to `until` where they are and writes the 16-byte tag over them and `additionalData` into the 16 bytes from `until`. The buffer is never grown; on any error it is exactly as given. |
| `openInPlace(mutates buffer ByteArray, from ElementIndex, until ElementIndex, nonce ArrayView with Byte, additionalData ArrayView with Byte)` | — | `AeadError` | Decrypts the ciphertext in the bytes from `from` to `until` - 16 where it is, checking the tag in the last 16. A tag that does not match zeroes that range before `authenticationFailed` is thrown, so no unauthenticated plaintext is given back. |

The range of an offset form, `from` to `until` and for a seal the 16 bytes after it, must lie in the buffer; that is the
caller's obligation, stated by the requirements `from <= until` and `until <= buffer.count() - 16` (`until <= buffer.count()`
for `openInPlace`), which every call proves at compile time, and not an error the cipher reports.

### AeadError

```maxon
enum AeadError implements Error
	invalidKeyLength
	invalidNonceLength
	plaintextTooLong
	authenticationFailed
end 'AeadError'
```

`AeadError` has four cases: `invalidKeyLength` and `invalidNonceLength` for a key or a 12-byte nonce of
the wrong size, `plaintextTooLong` from `seal` past the cipher's limit, and `authenticationFailed` from
`open` when the tag does not match or `sealed` is shorter than a tag. `open` returns no plaintext unless
the tag matches.

A nonce must never be used twice under one key: two messages sealed under one key and nonce reveal the
XOR of their plaintexts, and let an attacker forge tags.

```maxon
function main() returns ExitCode
	let key = ByteArray.create(32)
	let nonce = ByteArray.create(12)
	let aead = try ChaCha20Poly1305.create(key) otherwise return 1
	let sealed = try aead.seal(nonce, plaintext: "hello".toByteArray(), additionalData: "v1".toByteArray()) otherwise return 1
	let opened = try aead.open(nonce, sealed: sealed, additionalData: "v1".toByteArray()) otherwise return 1
	print("{sealed.count()} {opened.count()}\n")
	let forged = try aead.open(nonce, sealed: sealed, additionalData: "v2".toByteArray()) otherwise (e) 'refused'
		print("{e}\n")
		return 0
	end 'refused'
	print("{forged.count()}\n")
	return 1
end 'main'
```

```stdout
21 5
authenticationFailed
```

## ChaCha20Poly1305

ChaCha20-Poly1305 (RFC 8439) with a 12-byte nonce and a 16-byte tag, implementing [`Aead`](#aead).
`ChaCha20Poly1305.create(key ByteArray)` takes a 32-byte key, keeping its own copy, and throws
`AeadError.invalidKeyLength` for any other. `seal` accepts up to 2^38 − 64 bytes of plaintext.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `ChaCha20Poly1305.create(key ByteArray)` | `ChaCha20Poly1305` | `AeadError` | The cipher for a copy of a 32-byte `key`; any other length is `invalidKeyLength`. |
| `seal(nonce ArrayView with Byte, plaintext ArrayView with Byte, additionalData ArrayView with Byte)` | `ByteArray` | `AeadError` | The ciphertext of `plaintext` followed by the 16-byte tag over it and `additionalData`; a nonce of any size but 12 bytes is `invalidNonceLength`. |
| `open(nonce ArrayView with Byte, sealed ArrayView with Byte, additionalData ArrayView with Byte)` | `ByteArray` | `AeadError` | The plaintext of what `seal` returned, or `authenticationFailed` when the tag does not match; no plaintext is released on failure. |
| `sealInPlace(mutates buffer ByteArray, from ElementIndex, until ElementIndex, nonce ArrayView with Byte, additionalData ArrayView with Byte)` | — | `AeadError` | Encrypts `buffer`'s bytes from `from` to `until` where they are and writes the 16-byte tag into the 16 bytes from `until`; the buffer is never grown. On any error `buffer` is exactly as given. |
| `openInPlace(mutates buffer ByteArray, from ElementIndex, until ElementIndex, nonce ArrayView with Byte, additionalData ArrayView with Byte)` | — | `AeadError` | Decrypts the ciphertext in `buffer`'s bytes from `from` to `until` - 16 where it is, checking the 16-byte tag that follows it. A tag that does not match zeroes that range before `authenticationFailed` is thrown. |

### ChaCha20

`ChaCha20` is the ChaCha20 stream cipher (RFC 8439) with a 12-byte nonce and a 32-bit block counter.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `ChaCha20.xorKeyStream(key ByteArray, nonce ArrayView with Byte, counter ChaCha20Counter, data ArrayView with Byte)` | `ByteArray` | `ChaCha20Error` | `data` XORed with the key stream of a 32-byte `key` and a 12-byte `nonce`, starting at block `counter`. Encryption and decryption are the same call. |

| Name | Definition |
|------|------------|
| `ChaCha20Counter` | `int(0 to u32.max)`, the ChaCha20 block counter |

### ChaCha20Error

`ChaCha20Error` is what `ChaCha20.xorKeyStream` throws.

```maxon
enum ChaCha20Error implements Error
	invalidKeyLength
	invalidNonceLength
	counterOverflow
end 'ChaCha20Error'
```

`invalidKeyLength` is a key of a size other than 32 bytes, `invalidNonceLength` a nonce of a size other than 12 bytes, and
`counterOverflow` a stream that would carry the counter past 2^32 − 1.

### Poly1305

`Poly1305` is the Poly1305 one-time authenticator (RFC 8439): a 16-byte tag under a 32-byte key used for one message.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Poly1305.mac(key ByteArray, message ByteArray)` | `ByteArray` | `Poly1305Error` | The 16-byte tag of `message` under a 32-byte one-time `key`. A key must never tag two messages. |

### Poly1305Error

`Poly1305Error` is what `Poly1305.mac` throws.

```maxon
enum Poly1305Error implements Error
	invalidKeyLength
end 'Poly1305Error'
```

## X25519

X25519 Diffie-Hellman key agreement (RFC 7748). Keys and the shared secret are 32 bytes, little-endian.

| Function | Returns | Throws | Description |
|----------|---------|--------|-------------|
| `X25519.publicKey(privateKey ByteArray)` | `ByteArray` | `X25519Error` | The public key of a 32-byte private key: the clamped key times the base point `u = 9`. |
| `X25519.sharedSecret(privateKey ByteArray, peerPublicKey ByteArray)` | `ByteArray` | `X25519Error` | The secret shared by a private key and a peer's public key. |

### X25519Error

```maxon
enum X25519Error implements Error
	invalidLength
	allZeroSharedSecret
end 'X25519Error'
```

`X25519Error` is `invalidLength` when a key is not exactly 32 bytes, or `allZeroSharedSecret` when the
secret is 32 zero bytes, which a low-order public key forces (TLS 1.3 requires the check). The private key
is clamped, bit 255 of the public key is ignored, a public key at or above 2^255 − 19 is reduced, and a
public key on the curve's twist is accepted. Both functions run in time independent of the private key.
Derive keys from the shared secret with [`hkdfExtract`](#hkdf), never use it directly.

## Ed25519

Ed25519 key derivation, signing and signature verification (RFC 8032).

| Function | Returns | Throws | Description |
|----------|---------|--------|-------------|
| `Ed25519.verify(publicKey ByteArray, message ByteArray, signature ByteArray)` | `bool` | `Ed25519Error` | Whether a 64-byte signature of `message` is valid under a 32-byte public key. |
| `Ed25519.publicKey(privateKey ByteArray)` | `ByteArray` | `Ed25519Error` | The 32-byte public key of a 32-byte private key. |
| `Ed25519.sign(privateKey ByteArray, message ByteArray)` | `ByteArray` | `Ed25519Error` | The 64-byte signature `R ‖ S` of `message` under a 32-byte private key. |

### Ed25519Error

```maxon
enum Ed25519Error implements Error
	invalidLength
end 'Ed25519Error'
```

`Ed25519Error` has one case, `invalidLength`, for a private or public key that is not 32 bytes or a
signature that is not 64; a 64-byte expanded private key is refused. Any other input to `verify` is
answered with a `bool`: the check is the cofactorless `[S]B = R + [k]A`, with `k` the SHA-512 digest of
`R`, the public key and the message reduced mod `L`. A public key that does not decode, and an `S` at or
above `L`, are `false`. Verification handles public data only and runs in variable time.

`publicKey` and `sign` hash the private key with SHA-512 and use its first half, clamped, as the scalar and
its second half as the nonce prefix, so every 32-byte key is valid, an all-zero one included. The signature
is a function of the key and the message alone, and `S` is below `L`. The base-point multiplications and
the reductions modulo `L` take time independent of the key: every step runs, each multiple of the base point
is picked by a masked scan of its whole precomputed table, and a masked select keeps each reduced value.
`verify` accepts every signature `sign` makes under the key `publicKey` returns.

## EcdhP256

Elliptic-curve Diffie-Hellman over NIST P-256 (secp256r1): the ECC CDH primitive of SP 800-56A with
cofactor 1, as the TLS 1.3 `secp256r1` key share uses it.

| Function | Returns | Throws | Description |
|----------|---------|--------|-------------|
| `EcdhP256.publicKey(privateKey ByteArray)` | `ByteArray` | `EcdhError` | The 65-byte uncompressed SEC 1 point `04 ‖ x ‖ y` of `d · G`, for a 32-byte big-endian private key `d`. |
| `EcdhP256.sharedSecret(privateKey ByteArray, peerPublicKey ByteArray)` | `ByteArray` | `EcdhError` | The shared secret: the 32-byte big-endian x-coordinate of `d · Q`, leading zero bytes kept. |

### EcdhError

```maxon
enum EcdhError implements Error
	invalidPrivateKey
	invalidPublicKey
end 'EcdhError'
```

`EcdhError` is `invalidPrivateKey` for a key that is not 32 bytes or whose value is 0 or at least the group
order `n` (it is never reduced), or `invalidPublicKey` for a peer key that is not 65 bytes starting with
`04` (compressed points included), has a coordinate at least `p`, or is not on the curve. The private key is
checked first. The private key is the caller's to choose, uniformly from `[1, n − 1]`.

Both calls run in time independent of the private key. Derive keys from the shared secret with
[`hkdfExtract`](#hkdf); never use it as a key directly.

```maxon
function main() returns ExitCode
	var alice = ByteArray.create(0)
	alice.growFilled(32, value: 1)
	var bob = ByteArray.create(0)
	bob.growFilled(32, value: 2)
	try 'agree'
		let fromAlice = EcdhP256.sharedSecret(alice, peerPublicKey: EcdhP256.publicKey(bob))
		let fromBob = EcdhP256.sharedSecret(bob, peerPublicKey: EcdhP256.publicKey(alice))
		print("{constantTimeEqual(fromAlice, b: fromBob)}\n")
	end 'agree' otherwise (failure) 'refused'
		match failure 'why'
			invalidPrivateKey then print("bad private key\n")
			invalidPublicKey then print("bad public key\n")
		end 'why'
	end 'refused'
	return 0
end 'main'
```

```stdout
true
```

## Ecdsa

ECDSA signature verification (FIPS 186-5) for the two pairs TLS 1.3 uses, `ecdsa_secp256r1_sha256` and
`ecdsa_secp384r1_sha384`.

| Function | Returns | Throws | Description |
|----------|---------|--------|-------------|
| `Ecdsa.verify(curve EcdsaCurve, publicKey ByteArray, message ByteArray, signature ByteArray)` | `bool` | `EcdsaError` | Whether `signature`, a DER `ECDSA-Sig-Value`, is valid for `message` under the uncompressed point `publicKey`. The message is hashed with the curve's hash. |

### EcdsaCurve

`EcdsaCurve` is `p256` (P-256 with SHA-256, 65-byte keys) or `p384` (P-384 with SHA-384, 97-byte keys).

```maxon
enum EcdsaCurve
	p256
	p384
end 'EcdsaCurve'
```

### EcdsaError

```maxon
enum EcdsaError implements Error
	invalidPublicKey
	invalidSignatureEncoding
end 'EcdsaError'
```

`EcdsaError` is the first failure of, in order:

1. `invalidPublicKey`: the key is not `04 ‖ x ‖ y` at the curve's size, has a coordinate at least `p`, or
   is not on the curve;
2. `invalidSignatureEncoding`: the signature is not exactly one strict-DER `SEQUENCE` of two `INTEGER`s,
   each minimal and non-negative, with minimal definite lengths. A negative `INTEGER` is an encoding error.

A well-formed signature whose `r` or `s` is 0 or at least `n` returns `false`; neither is reduced. Both
`s` and `n − s` verify. Verification handles only public data.

## EcdsaP256

Deterministic ECDSA signing on P-256 with SHA-256 (RFC 6979), as a TLS 1.3 server with a P-256 certificate
signs `CertificateVerify`.

| Function | Returns | Throws | Description |
|----------|---------|--------|-------------|
| `EcdsaP256.sign(privateKey ByteArray, message ByteArray)` | `ByteArray` | `EcdsaSignError` | The DER signature of `message` under a 32-byte big-endian private key, with the nonce of RFC 6979 section 3.2 over HMAC-SHA-256. |

### EcdsaSignError

```maxon
enum EcdsaSignError implements Error
	invalidPrivateKey
end 'EcdsaSignError'
```

`EcdsaSignError` has one case, `invalidPrivateKey`: a key that is not 32 bytes or whose value is 0 or at
least `n`. The signature is a function of the key and the message alone; `s` is not normalized to the low
half, and each `INTEGER` is minimal. The nonce, its inverse and the private key are handled in constant
time. [`Ecdsa.verify`](#ecdsa) with `EcdsaCurve.p256` accepts every signature it makes.

## EcdsaP384

Deterministic ECDSA signing on P-384 with SHA-384 (RFC 6979), as a TLS server with a P-384 certificate signs
`CertificateVerify` and `ServerKeyExchange` (`ecdsa_secp384r1_sha384`). It is [`EcdsaP256`](#ecdsap256) with
the curve, the hash and the sizes of P-384.

| Function | Returns | Throws | Description |
|----------|---------|--------|-------------|
| `EcdsaP384.sign(privateKey ByteArray, message ByteArray)` | `ByteArray` | `EcdsaSignError` | The DER signature of `message` under a 48-byte big-endian private key, with the nonce of RFC 6979 section 3.2 over HMAC-SHA-384. |

`EcdsaSignError.invalidPrivateKey` is a key that is not 48 bytes, so a P-256 key is refused rather than
zero-extended, or whose value is 0 or at least `n`. The signature is a function of the key and the message
alone, `s` is not normalized to the low half, and each `INTEGER` is minimal, so a signature is 8 to 104
bytes. The nonce, its inverse and the private key are handled in constant time. [`Ecdsa.verify`](#ecdsa)
with `EcdsaCurve.p384` accepts every signature it makes.

## X509

`X509` decodes X.509 certificates (RFC 5280) and validates the chain a TLS peer presents, the way a TLS
client decides whether to trust a server and a TLS server decides whether to trust a client. Everything is strict DER, read with [`DerReader`](#der); signatures
are checked with [`Ecdsa`](#ecdsa), [`Rsa`](#rsa) and [`Ed25519`](#ed25519).

| Function | Returns | Throws | Description |
|----------|---------|--------|-------------|
| `X509.parse(der ByteArray, acceptUnsupported bool = false)` | `Certificate` | `X509Error` | The certificate one DER X.509 v1 or v3 certificate encodes. |
| `X509.verify(leaf ByteArray, intermediates ByteArrays, roots ByteArrays, host X509VerifyHost, now UnixSeconds, purpose X509Purpose = X509Purpose.serverAuth, acceptUnsupported bool = false)` | `ByteArrays` | `X509VerifyError` | The chain from `leaf` to one of `roots`, leaf first, each certificate exactly as passed in, valid at `now` for `purpose`: the TLS server `host`, or a TLS client. |

`purpose` is an `X509Purpose`, `serverAuth` (a TLS client verifying a server) or `clientAuth` (a TLS server
verifying a client). `host` is an `X509VerifyHost`: `X509VerifyHost.named(name)` carries the DNS name or IP
address literal a client connected to, and `X509VerifyHost.none` is the absence of one. `serverAuth` needs
`named` and `clientAuth` needs `none`; any other pairing throws `invalidArgument` before the leaf is read.

`parse` runs its steps in order and throws the first failure: the outer structure, the version (v1 or
v3), the serial, the signature algorithm (the TBSCertificate's copy must equal the outer one byte for
byte), issuer, validity, subject, the public key, the unique identifiers, the extensions, and the signature.

`acceptUnsupported` is an opt-in to certificates whose signature or public key has an algorithm this library does not
verify by, SHA-1 with RSA among them. Without it `parse` throws `unsupportedAlgorithm`, and `verify` refuses such a leaf
and leaves such a root or intermediate out. With it they are read, the algorithm told as `sha1WithRsaEncryption` or
`unknown`, and `verify` keeps such a root, whose own signature nobody checks: some systems still trust roots that sign
themselves with SHA-1. Nothing verifies by such an algorithm either way: a chain that needs a signature made with one, or
checked with such a key, is `X509VerifyError.unsupportedAlgorithm`.

### X509Error

`X509Error` is what `X509.parse` throws: the first failing step of its decoding.

| `X509Error` case | When |
|------------------|------|
| `invalidEncoding` | Anything that is not strict DER (definite minimal lengths, single-octet tags, minimal INTEGERs, no encoded DEFAULT, a SET OF in order), an OBJECT IDENTIFIER arc above 2^63 - 1, or not the RFC 5280 structure. RSASSA-PSS parameters are read whole first, so an encoded DEFAULT there is `invalidEncoding` even when the parameters are also unsupported. |
| `unsupportedVersion` | A version other than v1 or v3. |
| `unsupportedAlgorithm` | A signature or key algorithm outside the tables below, unless `acceptUnsupported` is `true`, or RSASSA-PSS parameters other than SHA-2 with MGF1 over the same hash and a salt as long as the digest. |
| `unhandledCriticalExtension` | A critical extension not listed below, or a critical nameConstraints holding a subtree that is neither a dNSName nor an iPAddress. |
| `duplicateExtension` | Two extensions with the same OID. |

### X509SignatureAlgorithm

A certificate's signature algorithm. The supported ones are `ecdsaWithSha256`, `ecdsaWithSha384`,
`sha256WithRsaEncryption`, `sha384WithRsaEncryption`, `sha512WithRsaEncryption` (with NULL or absent
parameters), `rsassaPssSha256`, `rsassaPssSha384`, `rsassaPssSha512` and `ed25519`. `sha1WithRsaEncryption` and
`unknown`, any other algorithm, are read only with `acceptUnsupported: true`, and nothing verifies by either.

```maxon
enum X509SignatureAlgorithm
	ecdsaWithSha256
	ecdsaWithSha384
	sha256WithRsaEncryption
	sha384WithRsaEncryption
	sha512WithRsaEncryption
	rsassaPssSha256
	rsassaPssSha384
	rsassaPssSha512
	ed25519
	sha1WithRsaEncryption
	unknown
end 'X509SignatureAlgorithm'
```

### X509KeyAlgorithm

The algorithm of a certificate's public key: `rsa`, `ecP256` and `ecP384` (an uncompressed point) and `ed25519`. Key
sizes and whether a point is on its curve are not checked by `parse`. `unknown`, any other key (an elliptic curve other than
P-256 and P-384, DSA, an RSASSA-PSS key, ...), is read only with `acceptUnsupported: true`, and nothing verifies by it.

```maxon
enum X509KeyAlgorithm
	rsa
	ecP256
	ecP384
	ed25519
	unknown
end 'X509KeyAlgorithm'
```

### Certificate

A `Certificate` answers each field. `raw`, `version`, `serialNumber`, `signatureAlgorithm`, `issuer`, `notBefore`, `notAfter`, `tbsCertificate` and `signature` are fields, read without parentheses; the rest are functions:

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `raw` | `ByteArray` | — | The whole certificate DER, as `X509.parse` was given it. |
| `version` | `CertificateVersion` | — | 1 or 3. |
| `serialNumber` | `ByteArray` | — | The serial's content octets as encoded: two's complement, of any sign and length. |
| `signatureAlgorithm` | `X509SignatureAlgorithm` | — | The algorithm the issuer signed with. |
| `issuer` | `X509Name` | — | The issuer's name. |
| `subject()` | `X509Name` | — | The subject's name. |
| `notBefore` | `UnixSeconds` | — | The start of the validity period, inclusive. |
| `notAfter` | `UnixSeconds` | — | The end of the validity period, inclusive. |
| `publicKey()` | `X509PublicKey` | — | The subject's public key. |
| `basicConstraints()` | `X509BasicConstraints` | `X509FieldError` | The basicConstraints extension. |
| `keyUsage()` | `X509KeyUsages` | `X509FieldError` | The `X509KeyUsage` bits that are set, in bit order. |
| `extendedKeyUsage()` | `StringArray` | `X509FieldError` | The purposes, dotted decimal, in encoded order. |
| `subjectAltName()` | `X509SubjectAltName` | `X509FieldError` | The subjectAltName extension. Other name forms than a dNSName and an iPAddress are skipped. `parse` checks a skipped name by its form: a directoryName must be a valid Name. |
| `authorityKeyId()` | `ByteArray` | `X509FieldError` | The keyIdentifier of the authorityKeyIdentifier extension. |
| `subjectKeyId()` | `ByteArray` | `X509FieldError` | The subjectKeyIdentifier extension. |
| `nameConstraints()` | `X509NameConstraints` | `X509FieldError` | The nameConstraints extension. |
| `tbsCertificate` | `ByteArray` | — | The whole TBSCertificate DER, tag and length included: the signed message. |
| `signature` | `ByteArray` | — | The signatureValue BIT STRING's octets. |

An extension-backed member throws `X509FieldError.absent` when the certificate does not carry the
extension.

### X509Name

An issuer or subject name.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `attributes` | field, `X509Attributes` | — | Every attribute, its RDNs flattened in encoded order. |
| `der()` | `ByteArray` | — | The whole Name DER, tag and length included: what names are compared by. |

### X509Attribute

One AttributeTypeAndValue of a name.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `oid` | field, `String` | — | The attribute type, dotted decimal, such as `2.5.4.3`. |
| `value` | field, `String` | — | The decoded text. |
| `shortName()` | `String` | `X509FieldError` | `CN`, `O`, `OU` or `C` for 2.5.4.3, 2.5.4.10, 2.5.4.11 and 2.5.4.6; `absent` for any other type. |

### X509PublicKey

A certificate's SubjectPublicKeyInfo.

| Member | Returns | Description |
|--------|---------|-------------|
| `algorithm` | field, `X509KeyAlgorithm` | The key's algorithm. |
| `der()` | `ByteArray` | The whole SubjectPublicKeyInfo DER, the form `Rsa` takes. |
| `keyBytes()` | `ByteArray` | The subjectPublicKey: an uncompressed point, 32 Ed25519 bytes or an `RSAPublicKey` DER; for an `unknown` algorithm, its whole octets. |

### X509BasicConstraints

A basicConstraints extension.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `isCertificateAuthority` | field, `bool` | — | Whether `cA` is true. |
| `pathLength()` | `X509PathLength` | `X509FieldError` | The pathLenConstraint; `absent` when there is none. |

### X509KeyUsage

A keyUsage bit, in bit order.

```maxon
enum X509KeyUsage
	digitalSignature
	contentCommitment
	keyEncipherment
	dataEncipherment
	keyAgreement
	keyCertSign
	crlSign
	encipherOnly
	decipherOnly
end 'X509KeyUsage'
```

### X509SubjectAltName

A subjectAltName extension's DNS names and IP addresses.

| Member | Returns | Description |
|--------|---------|-------------|
| `dnsNames()` | `StringArray` | The dNSName entries, in encoded order. |
| `ipAddresses()` | `ByteArrays` | The iPAddress entries, 4 or 16 bytes each, in encoded order. |

### X509NameConstraints

A nameConstraints extension's dNSName and iPAddress subtrees.

| Member | Returns | Description |
|--------|---------|-------------|
| `permittedDnsNames()` | `StringArray` | The dNSName bases of permittedSubtrees, as encoded. |
| `excludedDnsNames()` | `StringArray` | The dNSName bases of excludedSubtrees, as encoded. |
| `permittedIpRanges()` | `ByteArrays` | The iPAddress bases of permittedSubtrees: an address then a mask, 8 or 32 bytes. |
| `excludedIpRanges()` | `ByteArrays` | The iPAddress bases of excludedSubtrees: an address then a mask, 8 or 32 bytes. |

### X509FieldError

An optional field the certificate does not carry.

```maxon
enum X509FieldError implements Error
	absent
end 'X509FieldError'
```

### X509Purpose

Whom `X509.verify` checks a chain for: a TLS server, `serverAuth`, or a client, `clientAuth`.

```maxon
enum X509Purpose
	serverAuth
	clientAuth
end 'X509Purpose'
```

### X509VerifyHost

The name `X509.verify` matches: the DNS name or IP address a client connected to, or `none`.

```maxon
union X509VerifyHost
	named(name String)
	none
end 'X509VerifyHost'
```

### Verifying a chain

`verify` first checks the leaf: it parses (otherwise `invalidCertificate`, or `unsupportedAlgorithm` when
that is why), is valid at `now`, its extended key usage allows `purpose`, and, with `serverAuth`, one of its
subjectAltName entries names `host` — the Common Name is never read. A certificate allows a purpose when it
has no extended key usage extension or lists the purpose's identifier (`serverAuth` 1.3.6.1.5.5.7.3.1,
`clientAuth` 1.3.6.1.5.5.7.3.2) or `anyExtendedKeyUsage`. `host` is an IPv4 or IPv6 literal,
matched against `ipAddresses()` byte for byte, or a DNS name, matched case-insensitively against
`dnsNames()`, where `*` as a whole first label stands for exactly one label and must be followed by at least
two. With `clientAuth` no name is matched and the leaf needs no subjectAltName. Then it builds candidate chains depth first, roots before intermediates, each in the order given, at
most 10 certificates long, linking a certificate to an issuer whose subject DER equals its issuer DER and
whose subjectKeyIdentifier does not contradict its authorityKeyIdentifier. Certificates that do not parse
are left out of the pools. Each link is checked in order: the issuer is valid at `now`, is a CA whose
keyUsage (when present) allows certificate signing, has not exceeded its path length, holds the leaf's names
inside its name constraints, allows `purpose`, and its key verifies the child's signature.
The root is checked like any issuer, except that its own signature is not. The first candidate that passes
is returned; when none does, the first candidate's error is thrown. Every candidate issuer the search
considers counts against a budget of 100, as Go's `maxChainSignatureChecks` does, so a pool of same-named
intermediates cannot make the search exponential; each signature is verified at most once per call.

### X509VerifyError

`X509VerifyError` is what `X509.verify` throws when it refuses a chain.

| `X509VerifyError` case | When |
|------------------------|------|
| `invalidCertificate` | The leaf does not parse. |
| `unsupportedAlgorithm` | The leaf's algorithm is not supported, a link is signed with an unsupported algorithm or has to be checked with such a key (`acceptUnsupported`), a P-256 key signs with SHA-384 or a P-384 key with SHA-256, or an issuer's RSA modulus is outside 2048 to 4096 bits. |
| `expired`, `notYetValid` | A certificate in the chain is not valid at `now`. |
| `incompatibleKeyUsage` | A certificate's extended key usage lists neither the purpose nor anyExtendedKeyUsage. |
| `hostnameMismatch` | `serverAuth` only: no subjectAltName entry of the leaf names `host`. |
| `unknownAuthority` | No chain links the leaf to a root. |
| `notAuthorizedToSign` | An issuer is not a CA, or its keyUsage lacks keyCertSign. |
| `pathLengthExceeded` | More intermediates sit below an issuer than its pathLenConstraint allows. |
| `nameConstraintViolation` | A dNSName or iPAddress of the leaf, or `host`, falls outside an issuer's name constraints. |
| `badSignature` | A signature does not verify under its issuer's key. |
| `signatureCheckLimitExceeded` | The search considered more than 100 candidate issuers before a chain passed. |
| `invalidArgument` | `host` and `purpose` disagree: `none` with `serverAuth`, or `named` with `clientAuth`. |
| `platformRefused` | A platform's verifier (the system's trust settings) refused the chain for a status this enum does not name, a revocation among them. No path of the library throws it yet. |

### Name constraints

Name constraints apply to every dNSName and iPAddress of the leaf's subjectAltName and, with `serverAuth`, to
`host`, from every CA in the chain, the root included. A DNS name matches a subtree when its last labels equal the subtree's; a subtree with a
leading `.` needs at least one more label, and an empty one matches every name. A wildcard leaf name is
refused when an excluded subtree lies under it. An address matches a range of its own family whose masked
bits it shares. A CA with only dNSName subtrees leaves addresses unconstrained, and the reverse.

`verify` does not check revocation, certificate policies or Certificate Transparency. Pass the wall clock as
`now` in production; `X509.verify` takes the trusted roots as an argument.

### X509 aliases

| Name | Definition |
|------|------------|
| `ByteArrays` | `Array with ByteArray` |
| `CertificateVersion` | `int(1 to 3)` |
| `X509PathLength` | `int(0 to i64.max)` |
| `X509KeyUsages` | `Array with X509KeyUsage` |
| `X509Attributes` | `Array with X509Attribute` |

### A refused chain

```maxon
function main() returns ExitCode
	let chain = try X509.verify(ByteArray.create(0), intermediates: ByteArrays.create(0), roots: ByteArrays.create(0), host: X509VerifyHost.named("example.com"), now: 1767225600) otherwise (e) 'refused'
		print("{e}\n")
		return 0
	end 'refused'
	print("{chain.count()}\n")
	return 1
end 'main'
```

```stdout
invalidCertificate
```

## Hasher

`Hasher` is the process's seeded hash, in the shape of Go's `hash/maphash`, for hash tables and in-process
keys, and it is not cryptographic. It folds from a seed that a program that hashes draws from the system before
`main` (where the system gives it no random bytes, the program ends there with exit code 2 and a panic that says
so), and its result is a `HashValue`, so it differs from run to run. `String.hash()`, `Character.hash()`,
`Array.hash()` and an integer's or a float's `hash()` are seeded folds, and so is a type's own `hash()` that folds its fields with a
`Hasher`.

| Member | Returns | Description |
|--------|---------|-------------|
| `Hasher.create()` | `Hasher` | A hasher at the start of the process fold. |
| `combine(value HashDigest)` | — | Fold in one value. |
| `combineBytes(bytes ByteArray)` | — | Fold in the bytes as one step. |
| `finalize()` | `HashValue` | The fold's 32-bit hash. |

Each step's state seeds the next, so the steps are delimited: `"ab"` then `"c"` hashes apart from `"abc"`
and from `"a"` then `"bc"`. Two folds through the same steps reach one hash within a process.

**Do not send a hash outside the program.** Neither a `finalize()` result nor any `hash()` may be sent to anyone
outside it: the result of an empty fold, `Hasher.create().finalize()`, is half of the process's seed, and a hash
of a value the other side knows lets it search for the seed, so a server that echoes a hash gives the secret away,
and with it which keys collide in the program's maps. For a value that leaves the program use a
[`KeyedHasher`](#keyedhasher) with a seed of its own ([`HashSeed.random()`](#hashseed)), which keeps the process's
seed out of it, or [`sha256`](#sha2), which has no seed. A `KeyedHasher` is not cryptographic either, so a value
that someone must not be able to forge is an [`Hmac`](#hmac)'s.

The seed is what keeps keys chosen to collide from crowding one slot of a [`Map`](#map) or [`Set`](#set).
That resistance covers `String`, `Character`, `Array`, integer and float keys
([Primitive Extensions](#primitive-extensions)) and keys whose `hash()` is built with `Hasher`.

The tier is chosen once, before `main`: `aes` (`AESENC` on x64, `AESE` and `AESMC` on arm64) when the CPU
has AES, else `software`, which is one function on every target.
Each tier is a different hash. `MAXON_HASH_TIER` forces one, and `MAXON_HASH_SEED` pins the process seed and the seeds
[`HashSeed.random()`](#hashseed) draws. Both are a testing switch: a program reads them only when it was built with the
`--hash-env` flag of `build`, `execute` and `interp`, which the test runners imply for every program they build; a program
built without it draws its secret from the system's entropy and takes the best tier its processor runs.

```maxon
function main() returns ExitCode
	var first = Hasher.create()
	first.combineBytes("ab".toByteArray())
	first.combine(7)
	var second = Hasher.create()
	second.combineBytes("ab".toByteArray())
	second.combine(7)
	print("{first.finalize() == second.finalize()}\n")
	return 0
end 'main'
```

```stdout
true
```

### KeyedHasher

`KeyedHasher` is the same fold from a [`HashSeed`](#hashseed) the program supplies, with its whole 64-bit
state: its result is a `HashDigest`, `bits(64)`. It is for a digest the program keeps, resumes, or threads
through expressions.

| Member | Returns | Description |
|--------|---------|-------------|
| `KeyedHasher.create(seed HashSeed)` | `KeyedHasher` | A hasher at the start of a fold from `seed`. |
| `KeyedHasher.resume(state HashDigest)` | `KeyedHasher` | Continue from a value `finalize()` returned. |
| `combine(value HashDigest)` | — | Fold in one value. |
| `combineBytes(bytes ByteArray)` | — | Fold in the bytes as one step. |
| `finalize()` | `HashDigest` | The running state, not post-processed, so `resume(finalize())` continues exactly. |
| `KeyedHasher.empty(seed HashSeed)` | `HashDigest` | The state of an empty fold from `seed`. |
| `KeyedHasher.combined(state HashDigest, value HashDigest)` | `HashDigest` | One step, as an expression. |
| `KeyedHasher.combinedBytes(state HashDigest, bytes ByteArray)` | `HashDigest` | The bytes as one step, as an expression. |

A digest depends on its seed, the steps folded and the hash tier, so it differs between seeds, tiers and
hosts. Two folds from one seed through the same steps reach one digest in any process on the same tier.
Keep a digest beside the seed it came from, and use [`sha256`](#sha2) for a digest that is the same
everywhere.

```maxon
function main() returns ExitCode
	let seed = HashSeed.random()
	var hasher = KeyedHasher.create(seed)
	hasher.combineBytes("ab".toByteArray())
	hasher.combine(7)
	let direct = KeyedHasher.combined(KeyedHasher.combinedBytes(KeyedHasher.empty(seed), bytes: "ab".toByteArray()), value: 7)
	print("{hasher.finalize() == direct}\n")
	return 0
end 'main'
```

```stdout
true
```

### HashSeed

Every `KeyedHasher` fold starts from a `HashSeed`.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `HashSeed.random()` | `HashSeed` | — | With `MAXON_HASH_SEED` unset or empty, or in a program built without `--hash-env`, 64 bits of fresh entropy from the operating system; when the operating system refuses it, the program ends with exit code 2 and a panic on stderr, `the operating system refused to supply the entropy for a hash seed`. Under a pin, the next seed of the sequence the pin fixes: the n-th draw of a process, whichever thread makes it, is the same seed on every run and on every hash tier, each draw differs from the pinned seed, and two pins draw two different sequences. Every call is a draw that advances the sequence, a call whose result is discarded included. |
| `toBytes()` | `ByteArray` | — | The seed as exactly 8 bytes. |
| `HashSeed.fromBytes(bytes ByteArray)` | `HashSeed` | `HashSeedError` | The seed 8 bytes spell; any other count throws `HashSeedError.wrongByteCount`. |

A seed written with `toBytes` and read back with `fromBytes` is the same seed, so a seed stored beside the
digests it made keys them in a later process on the same tier. The compiler's
build cache keeps its seed this way.

### HashSeedError

`HashSeedError` is what `HashSeed.fromBytes` throws for a count of bytes other than 8.

```maxon
enum HashSeedError implements Error
	wrongByteCount
end 'HashSeedError'
```

## Clock

`Clock` is a monotonic stopwatch: only the difference between two readings means anything. For the date
and time of day use `WallClock`. For the reading used by `elapsedNanos`, see [`Clock.nowNanos()`](BUILTINS_gen.md#clock).

| Method | Returns | Description |
|--------|---------|-------------|
| `Clock.elapsedNanos(since InstantNanos)` | `DurationNanos` | Nanoseconds since a `nowNanos()` reading; `0` if the clock appears to go backwards. |
| `Clock.nowMs()` | `InstantMs` | The same clock in milliseconds. |
| `Clock.elapsedMs(since InstantMs)` | `DurationMs` | Milliseconds since a `nowMs()` reading. |
| `Clock.remainingMs(started InstantMs, deadlineMs DurationMs)` | `DurationMs` | What is left of a `deadlineMs` budget measured from the `nowMs()` reading `started`; `0` once it has passed. |
| `Clock.osTickMs()` | `InstantMs` | How long the machine has been up, in milliseconds, from the operating system's tick count. It moves in host ticks, up to 16 ms apart on `x64-windows`. |
| `Clock.threadCpuTicks()` | `ThreadCpuTicks` | CPU time the calling thread has consumed. It advances only while the thread runs on a core, so a difference of two readings is that thread's cost alone, whatever else the machine runs. |

`since` is the first argument and has no default, so it is written without a label: `Clock.elapsedNanos(start)`.

The unit of `threadCpuTicks()` belongs to the platform: TSC cycles on Windows (`QueryThreadCycleTime`) and
nanoseconds elsewhere (`CLOCK_THREAD_CPUTIME_ID`). Compare two readings from one platform, or ratios of
differences. `ThreadCpuTicks` is `int(0 to u64.max)`. `osTickMs()` and `threadCpuTicks()` are refused on
`wasm32-wasi` (E3104).

| Target | Source | Period |
|--------|--------|--------|
| `x64-windows` | `QueryPerformanceCounter` | 100 ns |
| `arm64-macos`, `arm64-linux`, `x64-linux` | the kernel's monotonic clock | 1 ns |
| `wasm32-wasi` | WASI's `monotonic-clock` | the host runtime's clock resolution |

Readings are always in nanoseconds, but two back-to-back readings can be equal when the period is coarser.

`InstantMs`, `DurationMs`, `InstantNanos` and `DurationNanos` are all `int(0 to u64.max)`.

### WallClock

| Method | Returns | Description |
|--------|---------|-------------|
| `WallClock.nowUnixSeconds()` | `UnixSeconds` | Whole seconds since 1970-01-01 00:00:00 UTC. |
| `WallClock.nowUnixNanos()` | `UnixNanos` | Nanoseconds since 1970-01-01 00:00:00 UTC. |
| `WallClock.rfc3339Millis(nanos UnixNanos)` | `String` | RFC 3339 in UTC, truncated to three fractional digits, as in `2023-11-14T22:13:20.123Z`. For a `Timestamp`, use `toRfc3339()`. |
| `WallClock.rfc3339Nanos(nanos UnixNanos)` | `String` | RFC 3339 in UTC with nine fractional digits, as in `2023-11-14T22:13:20.123456789Z`. For a `Timestamp`, use `toRfc3339()`. |

Every reading and format is in UTC. `UnixSeconds` and `UnixNanos` are signed, negative
before 1970. The wall clock can step backwards (an NTP correction, a resumed virtual machine), so measure
durations with `Clock`.

```maxon
function main() returns ExitCode
	let start = Clock.nowNanos()
	sleep(20)
	let took = Clock.elapsedNanos(start)
	print("{took >= 20000000} {WallClock.nowUnixSeconds() > 1700000000}\n")
	return 0
end 'main'
```

```stdout
true true
```

### CivilDate

A `CivilDate` is a date in the proleptic Gregorian calendar, converted to and from a count of days since
1970-01-01 (`UnixDays`, signed). `UnixDays` spans exactly the dates from January 1 of year −300,000,000,000
through December 31 of year 300,000,000,000. Every `Timestamp` falls within these years.

| Member | Returns | Description |
|--------|---------|-------------|
| `CivilDate.create(year CivilYear, month CivilMonth, day CivilDay)` | `CivilDate` | A date from its parts. Throws `CivilDateError.impossibleDay` for a day past the end of its month (February 30, or February 29 in a common year). |
| `CivilDate.fromDays(days UnixDays)` | `CivilDate` | The date `days` after 1970-01-01. |
| `days()` | `UnixDays` | The inverse of `fromDays`. |
| `year`, `month`, `day` | `CivilYear`, `CivilMonth`, `CivilDay` | The parts; `month` and `day` count from 1. |

```maxon
function main() returns ExitCode
	let date = CivilDate.fromDays(20000)
	let march = try CivilDate.create(2000, month: 3, day: 1) otherwise panic("2000-03-01 is a real date")
	print("{date.year}-{date.month:02}-{date.day:02} {march.days()}\n")
	print("{WallClock.rfc3339Millis(1700000000123456789)}\n")
	return 0
end 'main'
```

```stdout
2024-10-04 11017
2023-11-14T22:13:20.123Z
```

### CivilDateError

The error `CivilDate.create` throws: `impossibleDay` is a day past the end of its month.

```maxon
enum CivilDateError implements Error
	impossibleDay
end 'CivilDateError'
```

### Timestamp

A `Timestamp` is a moment as whole Unix seconds (`seconds`, `UnixSeconds`, negative before 1970) and the
nanoseconds past them (`nanos`, `NanosOfSecond`). The clock module converts between a `Timestamp`, the wall clock's
counts and RFC 3339 text. The core library makes it `Equatable`, `Comparable` and `Stringable`.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Timestamp.create(seconds UnixSeconds, nanos NanosOfSecond)` | `Timestamp` | — | The moment `nanos` nanoseconds past the whole second `seconds` after 1970-01-01 UTC. |
| `Timestamp.fromUnixSeconds(seconds UnixSeconds)` | `Timestamp` | — | The moment `seconds` whole seconds after 1970-01-01 UTC, or before it for a negative count. |
| `Timestamp.fromUnixNanos(nanos UnixNanos)` | `Timestamp` | — | The moment `nanos` nanoseconds after 1970-01-01 UTC, or before it for a negative count; the seconds are rounded toward the past, so `nanos` past them is never negative. |
| `Timestamp.fromRfc3339(text String)` | `Timestamp` | `ParseError` | Read an RFC 3339 time, applying the offset and keeping only the moment. |
| `toRfc3339()` | `String` | `ArithmeticError.overflow` | Write the moment in UTC with a final `Z`. The UTC year must be in `0000` through `9999`. |
| `unixSeconds()` | `UnixSeconds` | — | The whole seconds since 1970-01-01 UTC, the nanoseconds past them left out. |
| `unixNanos()` | `UnixNanos` | `ArithmeticError.overflow` | The nanoseconds since 1970-01-01 UTC; it throws for a moment more than about 292 years from 1970, which a signed 64-bit count of nanoseconds does not reach. |
| `equals(other Timestamp)` | `bool` | — | True when both the seconds and the nanoseconds are the same. |
| `compare(other Timestamp)` | `Ordering` | — | The order on the timeline: by the seconds, then by the nanoseconds past them. |
| `toString()` | `String` | — | The lossless decimal Unix time with nine digits of nanoseconds, `1600000000.000000500`, and `-4.500000000` for the moment half a second after second `-5`. |

`Timestamp.fromRfc3339` reads a Gregorian date and time in the exact form `YYYY-MM-DDThh:mm:ss`,
an optional fraction and a required offset. Use ASCII digits, uppercase `T` and either uppercase `Z`
or a signed offset `+hh:mm` or `-hh:mm`. Hours run from `00` to `23` and minutes and seconds from `00`
to `59`, including the hours and minutes of the offset. `-00:00` gives the same moment as `Z`.

A fraction starts with a point and has at least one digit. The reader checks every digit and truncates
after the ninth. The writer omits trailing zeros and leaves out the whole fraction for an exact second.
For example, `1970-01-01T01:00:00.1200000009+01:00` reads as the moment written `1970-01-01T00:00:00.12Z`.

Reading the writer's result always gives the same `Timestamp`. Applying an offset can take a four-digit
year outside the range the writer accepts. For example, `9999-12-31T23:59:59-00:01` reads successfully,
but its UTC year is 10000, so `toRfc3339()` throws.

## Scheduler

The [Scheduler builtins](BUILTINS_gen.md#scheduler) control green threads and report processor counts,
machine affinity and scheduler events. `Scheduler` is a namespace with no fields.

`Scheduler.processorCount()` can be used directly in a parallel loop's `has workers Scheduler.processorCount()`. The runtime
resolves the count before `main` runs. `MAXON_MAX_PROCS` accepts values from 1 to 2147483647, even above
the available processor count. `machineCpuCount()` counts active processors in every processor group
on Windows and processors available to this process on Linux.

A loop that calls `Scheduler.yield()` is a busy wait and uses no timer.

Call `Scheduler.quiesce()` from `main`, a test body or a coroutine. A message or `spawn` factory that
reaches it is E3221. A machine waiting for its pinned thread counts as idle. A coroutine unwinding after
its promise was dropped keeps the wait open until it finishes. If that coroutine itself calls `quiesce`,
it gets the current count immediately. Services remain running after the call.

Green threads, `async` and `await` are described under Concurrency in [LANGUAGE_REFERENCE.md](LANGUAGE_REFERENCE.md).

```maxon
function worker() returns ExitCode
	Scheduler.yield()
	print("worker\n")
	return 0
end 'worker'

function main() returns ExitCode
	let p = async worker()
	Scheduler.yield()
	_ = await p
	print("main\n")
	return 0
end 'main'
```

```stdout
worker
main
```

### MachinePin

`MachinePin` is a pin of the calling green thread to its machine, held as a value: it takes one pin the way
`Scheduler.pinToMachine()` does. It has two destructors, `release` and `surrender`, so it cannot be copied or dropped: every
path that takes one releases it, surrenders it or moves it on (E3919; a `clone` is E3918), and a second release is a use of a
moved value (E3102). A pin never crosses to another green thread (E3217 at a service).

| Member | Returns | Description |
|--------|---------|-------------|
| `MachinePin.acquire()` | `MachinePin` | Pin the calling green thread to the machine running it. |
| `held()` | `bool` | True while the pin is held; false when there was no machine to pin to, and after `release()`. |
| `release(destructs self)` | — | Release the pin. |

Releasing a held pin is a fatal runtime error in three cases, each with its own message: from code that is
not running on a green-thread machine, from a green thread other than the one that took it, and when that
green thread holds no pin any longer (a `Scheduler.unpinFromMachine()` already released it).

### SchedulerCounters

Every field is a `SchedulerEventCount` (`int(0 to u64.max)`) summed over every processor. All but
`maxActiveWorkers` and `idleProcessors` are totals that only rise.

| Field | Counts |
|-------|--------|
| `steals` | Green threads a worker took from another processor's run queue. |
| `retakes` | Processors the system monitor took back from a machine stuck in a long kernel call. |
| `maxActiveWorkers` | How many worker machines were started, `main`'s own among them; at least 1, and there may be more than processors. |
| `recycledThreads` | Green-thread records a spawn took from the free list, in place of a fresh one. |
| `timerStarts` | Machines the monitor started for a timer no running machine would fire in time. |
| `syscalls` | Kernel calls entered by a machine holding a processor, where the monitor could retake it. |
| `slices` | Time slices the scheduler started. |
| `preempts` | Preemption requests green threads honoured, after 10 ms on one processor. |
| `parkWakes` | Times a parked machine's wait returned, for any reason. An idle program keeps it near zero. |
| `netpollBlocks` | Times a green thread suspended on the network poller waiting for a socket. |
| `idleProcessors` | Processors idle with no machine right now. |
| `threadRecordsCarved` | Green-thread records ever made because no free one was there to take. |
| `timerScanSteps` | Always 0: a cancel of a deadline leaves its entry dead where the entry's own index says, so it inspects no entry it does not name. |
| `globalPushes` | Green threads ever pushed onto the global run queue. |

### MachineCpu

`MachineCpu` is what `Process.machineCpu()` reads: the processor time of the whole machine since it started, summed over
all its processors, in nanoseconds. Both fields only grow, so the machine's use between two readings is the difference of
the busy times over the difference of the sums. The reading is described under [Process Management](#process-management).

| Field | Type | Description |
|-------|------|-------------|
| `busy` | `DurationNanos` | The time the processors ran anything. |
| `idle` | `DurationNanos` | The time the processors were idle. |

### Waiting forever

| Constant | Type | Description |
|----------|------|-------------|
| `ForeverMs` | `Milliseconds` | `u64.max`, the longest duration: a sleep of it ends only by a cancel. |

### Services: ending, stopping and timers

A service's [stop policy](#stop-policies) says which of the messages still queued a stop runs and which it drops. A
service's state implements `Ends` to be given itself when the service has stopped. `Timer` and `Ticker` post a
`PostedMessage` to a
service later, with no green thread waiting for it. An armed one keeps its service and the program alive, and the end of the service takes the arm back. The rules for owners and handles are under
[Services](LANGUAGE_REFERENCE.md#services--spawn) in LANGUAGE_REFERENCE.md.

### Stop policies

A `service` names in its `has stopPolicy` clause what a stop does with the messages still queued (see
[Stopping a Service](LANGUAGE_REFERENCE.md#stopping-a-service)). The library has two, and a program writes
[a stop policy of its own](LANGUAGE_REFERENCE.md#a-stop-policy-of-your-own) as a type that implements `StopPolicy`.

| Type | Kind | Description |
|------|------|-------------|
| `StopPolicy` | interface, requires `service` | What a stop policy implements: what becomes of a message that would start after its service was asked to stop. `Message` is the message union of the service, `Api.Message`. |
| `StopDecision` | enum | What a stop policy answers for a message. |
| `Drain` | `StopPolicy` | The messages still queued run, then the service ends. |
| `Discard` | `StopPolicy` | The messages still queued are dropped, then the service ends. |

| `StopDecision` case | Meaning |
|---------------------|---------|
| `run` | The message is handled. |
| `drop` | The message is not handled: its `unrun` body, if it has one, runs in its place, and a reply it owes fails. |

#### StopPolicy and its policies

| Member | Returns | Description |
|--------|---------|-------------|
| `StopPolicy.atStop(mutates self, message Message)` | `StopDecision` | What becomes of `message`, which the policy is lent: it may read it but never keep it. |
| `Drain.atStop(mutates self, message Message)` | `StopDecision` | Always `StopDecision.run`. |
| `Discard.atStop(mutates self, message Message)` | `StopDecision` | Always `StopDecision.drop`. |

### Ends

A service type whose state ends with the service: its `finish` is given the state once the service has stopped, after the
messages queued before the stop have run, or been dropped as its stop policy says (a stop is its owner's `stop()`,
a `requestStop()` or a one-shot; no drop of a handle ends a service), so the state's linear fields, an open file or a
socket, are closed rather than dropped. A service type whose state holds a value that cannot be dropped must implement it (E3956), and the
body of `finish` ends each such field (E3919), with a destructor or by moving it on. What `finish` leaves is dropped where
it returns: a `Reply` still held fails its sender's await with `serviceStopped` then, after the closes. `finish` is no
message: it is an instance method that is not exported.

| Requirement | Returns | Description |
|-------------|---------|-------------|
| `finish(consumes self)` | — | Ends the state of the stopped service. |

### PostedMessage

A message for the runtime to post to a service later, made by `h.post(T.Message.kind(...))` of a value of the service's
message union. A registration takes it, as `child.notifyStopped(message)` does, and the runtime posts it to the service once
what it waits for comes, as a message that no sender awaits. It holds a hold on the service, which lives on while it waits,
and a value of it is ended by a registration or by `cancel()`, never dropped (E3919).

| Member | Returns | Description |
|--------|---------|-------------|
| `cancel(destructs self)` | — | Drop the message unposted: it is never handled, and what it holds is dropped on its service. |

### Timer

A timer that posts a message to a service: `Timer.notifyAfter(5000, message: self.handle.post(Conn.Message.idleTimeout()))`
posts the message once, at least `ms` milliseconds later, with no green thread waiting for it, as a socket's readiness posts
one. A cancel, a reset or an arm anew drops a message whose fire is queued and not yet handled, so a handler never sees a
fire older than the last reset. A value of it is ended by `cancel()`, never dropped (E3919): a service's state that holds one
implements `Ends`, and its `finish` cancels it.

| Member | Returns | Description |
|--------|---------|-------------|
| `Timer.notifyAfter(ms DurationMs, consumes message PostedMessage)` | `Timer` | A timer that posts `message` to its service once, `ms` milliseconds from now, or about 146 years for more. |
| `rearm(mutates self, ms DurationMs, consumes message PostedMessage)` | — | Arm the timer again, to post `message` `ms` milliseconds from now, in whatever state it is: a message it was armed with and one whose fire is queued are dropped, never handled. |
| `reset(mutates self, ms DurationMs)` | `bool` | Move the pending fire to `ms` milliseconds from now: true where the timer was armed and is moved, false where it is spent, its message handled or queued, which is then dropped. |
| `cancel(destructs self)` | — | Stop the timer and free it: a message it was armed with and one whose fire is queued are dropped, never handled. |

### Ticker

A timer that posts a message to a service on every tick of a period: `Ticker.notifyEvery(10, message:
self.handle.post(Poll.Message.tick))` posts the message one period from now, and the handler of each tick arms the next with a
fresh message, `self.ticker.next(self.handle.post(Poll.Message.tick))`. The ticks are on a grid, the first tick plus a whole
number of periods, so they do not drift. The next tick is worked out when `next` is called: the first tick of the grid that is
past now, so the ticks missed while a handler was late are skipped, and none is fired at once for being late (a 35 ms handler
of a 10 ms ticker skips 3 ticks). A ticker holds one message at most: `reset` arms it on a new grid, and a `next(m)` called
while it holds the reset's message drops `m`, never handled. A value of it is ended by `cancel()`, never dropped (E3919): a
service's state that holds one implements `Ends`, and its `finish` cancels it.

| Member | Returns | Description |
|--------|---------|-------------|
| `Ticker.notifyEvery(period DurationMs, consumes message PostedMessage)` | `Ticker` | A ticker that posts `message` to its service one `period` of milliseconds from now, or about 146 years for more; a period of 0 ticks at once each time it is armed. |
| `next(mutates self, consumes message PostedMessage)` | — | Arm the ticker to post `message` at its next tick: the first of its last tick plus a whole number of periods that is past now. One that a `reset` in this tick's handler armed, still armed or its tick queued already, keeps the reset's message and tick, and `message` is dropped, never handled. |
| `reset(mutates self, period DurationMs, consumes message PostedMessage)` | — | Make the period `period` milliseconds and arm the ticker to post `message` on a new grid that starts now, its first tick one period from now, in whatever state it is: a message it was armed with and one whose tick is queued are dropped, never handled. |
| `cancel(destructs self)` | — | Stop the ticker and free it: a message it was armed with and one whose tick is queued are dropped, never handled. |

### Backlog policies

A message names what becomes of its work while its service is behind in a `has backlogPolicy T` clause
(see [Messages and Replies](LANGUAGE_REFERENCE.md#messages-and-replies)). A service is behind while a turn (64) of sent messages waits
on it, and, once a turn of its messages has run and more than half a turn (32) are left, until it catches up, which is when 32 or fewer are
left. The runtime asks a policy only while the service is behind, so a send
to a service that keeps up costs what it does without one. In each policy type `Message` is the message union of the service,
`Api.Message`, a case for each of its message kinds, whose payload is the message's arguments.

| Type | Kind | Description |
|------|------|-------------|
| `BacklogPolicy` | interface, requires `service` | What a policy implements: `admit` is lent the message that arrives, which its sender still owns, and may read it but never keep it. |
| `CoalescingPolicy` | interface, extends `BacklogPolicy` | A policy that may answer `Admission.replacePending`: its message kind has a word of the service's own, which holds the one message of the kind that was sent while the service was behind and has not run. It has no requirements of its own. |
| `SheddingPolicy` | interface, extends `BacklogPolicy`, requires `service` | A policy that also sheds, on the receiver. |
| `ClientKey` | interface, requires `service` | What names the client of a message for `PerClientFair`. |
| `Keep` | `BacklogPolicy` | Handles every message: the senders of a service that is behind are slowed, a service with timers or sockets of its own too, which are handled later then. It is what a message kind with no policy does. |
| `Refuse` | `BacklogPolicy` | Handles no message sent while the service is behind: a message with a reply fails its send with `busy` at once, and the sender is not slowed. |
| `DropNewest` | `BacklogPolicy` | Throws away a message sent while the service is behind, for telemetry, whose sender expects nothing back. |
| `DropOldest` | `SheddingPolicy` | Queues every message, and while its service is behind sheds the oldest of its kinds until a turn of them is left, so the newest are handled. |
| `Latest` | `CoalescingPolicy` | Keeps only the newest message of its kind that has not run: one sent while the service is behind waits in the kind's pending word, and the next of the kind replaces it there and drops it, so its sender is never slowed. |
| `PerClientFair` | `SheddingPolicy` | Queues every message, and while the service is behind sheds the oldest messages of each client that holds more than its share of a turn. The share is the most messages a client may keep for all of them to fit in a turn, and at least one; a client under it keeps every message. |

| Function | Returns | Description |
|----------|---------|-------------|
| `underLoad()` | `bool` | Whether the service whose message runs is behind, so a handler may do cheaper work while it is: it is false again once half a turn of messages is left, not only once none is. A coroutine or a parallel loop of a message, a factory or a `finish` gets its service's answer. In a task (`main`, a test body and what they start), it is false. |

#### BacklogPolicy and its policies

| Member | Returns | Description |
|--------|---------|-------------|
| `BacklogPolicy.admit(arrival Arrival, message Message)` | `Admission` | What becomes of `message`, a message sent while the service is behind. |
| `Keep.admit(arrival Arrival, message Message)` | `Admission` | Always `Admission.queue`. |
| `Refuse.admit(arrival Arrival, message Message)` | `Admission` | Always `Admission.refuse`. |
| `DropNewest.admit(arrival Arrival, message Message)` | `Admission` | Always `Admission.discard`. |
| `DropOldest.admit(arrival Arrival, message Message)` | `Admission` | Always `Admission.queue`. |
| `DropOldest.shed(mutates self, pending PendingView with Message)` | — | Marks the oldest of the pending messages as shed until `turnSize` of them are left; it marks nothing when `count` is no more than `turnSize`. |
| `Latest.admit(arrival Arrival, message Message)` | `Admission` | Always `Admission.replacePending`. |
| `PerClientFair.create(consumes key Key)` | `PerClientFair` | A policy whose clients `key`, a `ClientKey with Message`, names. It has state, so it is a field of its service, set by the service's factory (`var fair as PerClientFair with (Api.Message, ByClient)`, `Self{fair: PerClientFair.create(ByClient.make())}`) and named by `has backlogPolicy self.fair`. |
| `PerClientFair.admit(arrival Arrival, message Message)` | `Admission` | Always `Admission.queue`. |
| `PerClientFair.shed(mutates self, pending PendingView with Message)` | — | Walks the pending messages from the newest, keeps at most a client's share of them for each client and sheds the rest; it sheds nothing when `count` is no more than `turnSize`. |

#### SheddingPolicy

A policy with state of its own is a field of the service. Its `shed` runs at the start of a message of the service while the
service is behind, once for the messages queued since it last ran, single-threaded as a handler is, and marks which of the
queued messages of its kinds are not handled; it changes its own field and nothing else of the service.

| Requirement | Returns | Description |
|-------------|---------|-------------|
| `shed(mutates self, pending PendingView with Message)` | — | Marks messages of `pending` that are not handled. |

#### ClientKey

`PerClientFair` calls the key's `clientOf` from its `shed`, while the service is held, so `ClientKey` requires `service`: a
`clientOf` waits on no other party.

| Requirement | Returns | Description |
|-------------|---------|-------------|
| `clientOf(message Message)` | `Count` | The client of `message`, read from its arguments. |

#### PendingView

What a shedding policy's `shed` sees: the messages of the kinds that name it, queued on the service, the oldest first, from
the one that starts to the newest queued when the view was made. A message marked by `shed(i)` is not handled: its behaviour
drops what it holds and counts as handled for its sender's order. Every message is kept until it is marked.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `count` | `Count` | — | How many messages are pending. |
| `turnSize` | `Count` | — | The runtime's turn. |
| `message(i Count)` | `Message` | `ArrayError.indexOutOfBounds` | Lends the message at `i` where it waits in the queue, as a case of the service's message union, which `shed` may read but never keep. |
| `age(i Count)` | `DurationNanos` | `ArrayError.indexOutOfBounds` | Nanoseconds the message at `i` has waited since it was queued, measured against the monotonic clock snapshot taken when the view opened. |
| `shed(i Count)` | — | `ArrayError.indexOutOfBounds` | Marks the message at `i` as not handled; an index past `count` fails. |
| `keep(i Count)` | — | `ArrayError.indexOutOfBounds` | Takes the mark of the message at `i` back. |
| `isShed(i Count)` | `bool` | `ArrayError.indexOutOfBounds` | Whether the message at `i` is marked. |

#### Admission

What a policy's `admit` decides for a message sent while its service is behind.

```maxon
enum Admission
	// queue keeps it: it is handled later, and its sender is slowed as every sender of a service that is behind is.
	queue
	// refuse does not handle it: a message with a reply fails its send with `busy`, any other is dropped.
	refuse
	// discard does not handle it, as refuse does: for a message whose sender expects nothing back.
	discard
	// replacePending puts it in its kind's word, in place of the message of the kind that waits there, which is dropped;
	// only a CoalescingPolicy's kind has the word, and for any other kind it is queue.
	replacePending
end 'Admission'
```

#### Arrival

What `admit` sees of a message sent while its service is behind: how many messages the service holds, and the runtime's turn,
so a policy can say "more than a turn" without a number of its own.

| Member | Returns | Description |
|--------|---------|-------------|
| `Arrival.make(count Count, turnSize Count)` | `Arrival` | An arrival of `count` messages against a turn of `turnSize`, for a program that tests its policy's `admit` by calling it. |
| `count` | `Count` | How many messages the service holds. |
| `turnSize` | `Count` | The runtime's turn. |

## HeapStats

`HeapStats` reads the allocator's own counters. It is a namespace with no fields. `thread()` and
`process()` answer heap records. The scalar readings (`threadAllocations()` and its five siblings)
allocate nothing, so two of them bracket a stretch of code without counting the reads themselves.
Every total counts the program's own boxes alone, those it allocates and those the runtime gives it to
own: the runtime's scratch for a call (a system call's buffers, a float's formatting, a hash's words) is
not counted.

The counts are an executable's: the optimizer decides which values are boxes at all and the runtime how
large each is and how an array grows, so a reading of any of them under `maxon-dev interp`, which runs neither,
halts the run with the reason `heapCounts` (exit 6). Run a program that reads them as an executable
(`maxon execute`).

| Method | Returns | Description |
|--------|---------|-------------|
| `HeapStats.allocationsMade()` | `HeapCount` | Tracked (managed-box) allocations since the process started. |
| `HeapStats.allocationsLive()` | `HeapCount` | Tracked allocations live now. |
| `HeapStats.bytesAllocated()` | `HeapBytes` | Bytes those tracked allocations handed out, cumulative. |
| `HeapStats.threadAllocations()`, `HeapStats.threadFrees()` | `HeapCount` | The calling green thread's allocations and frees since it started: what each thread's heap counted while the green thread ran on it, so another green thread that runs on the same thread is never in them. |
| `HeapStats.threadBytes()` | `HeapBytes` | The bytes the calling green thread's allocations asked for, counted as its allocations are. |
| `HeapStats.processAllocations()`, `HeapStats.processFrees()` | `HeapCount` | Every thread's allocations and frees: the sum of the heaps' counts. |
| `HeapStats.processBytes()` | `HeapBytes` | The bytes every thread's allocations asked for: the sum of the heaps' counts. |
| `HeapStats.thread()` | `HeapActivity` | The calling green thread's allocations, frees and bytes, as `threadAllocations()`, `threadFrees()` and `threadBytes()` read them. |
| `HeapStats.process()` | `HeapActivity` | Every thread's allocations, frees and bytes, the sum of the heaps' counts. Each figure only rises, so two readings bracket a phase while other threads allocate. |
| `HeapStats.scavenge()` | `HeapBytes` | Return idle memory to the operating system, and answer the bytes handed back by this call. |

`scavenge()` gives the process's free memory back to the operating system at once, as Go's `debug.FreeOSMemory` does. It gives the
slots the running thread freed to every thread's use, and its kept runs of large values and every page that only freed slots lie in back
to the page heap, then hands the operating system the physical pages of every group of free pages (the system's page, at least 16 KB),
however lately it was freed. It answers the bytes that this call gave back, so one call after a burst gives back the burst and a second
right after finds next to nothing. What one call does not give back:

- the free slots and the kept runs of large values that other threads hold, which each gives up when it stops for want of work;
- a group of pages that holds anything live;
- what the running thread and each processor keep to allocate from next: the rest of the block the thread carves slots from, and the
  stacks a processor caches for green threads;
- what another thread frees while the call runs, which may wait for a later release.

The background release gives memory back without being asked, and leaves the pages freed since the release before and a tenth as
many free pages as are in use; `scavenge()` is for a program that wants it back now.

```maxon
typealias Payload = Array with Byte

function main() returns ExitCode
	let before = HeapStats.processAllocations()
	var kept = Payload.create(0)
	kept.push(1)
	let after = HeapStats.processAllocations()
	print("{after > before} {kept.count()}\n")
	return 0
end 'main'
```

```stdout
true 1
```

### HeapActivity

What `thread()` and `process()` answer. A program with no green threads answers `thread()` from the process-wide totals.

| Field | Type | Description |
|-------|------|-------------|
| `allocations` | `HeapCount` | Allocations made. |
| `frees` | `HeapCount` | Frees made. |
| `bytes` | `HeapBytes` | The bytes the allocations asked for. |

### Counts and indexes

| Name | Definition |
|------|------------|
| `HeapCount` | `int(0 to u64.max)` |
| `HeapBytes` | `int(0 to u64.max)` |

## Reply

`Reply with T` is a service message's reply, taken to answer later. A message that returns a `T` and declares
`throws ReplyStopped` writes `let pending = reply.later()` as the whole initializer of a `let` at the top level of
its body; the message then ends without answering, and the caller's `await` stays pending until some service
answers through the `Reply`. The rules for `reply.later()` and for where a `Reply` may live are in
[Deferred Replies](LANGUAGE_REFERENCE.md#deferred-replies--reply).

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyReply = Reply with Tally

typealias TallyReplyArray = Array with TallyReply

service Ledger has stopPolicy Drain
	var total as Tally
	var waiting as TallyReplyArray

	static function create() returns Self
		return Self{total: 0, waiting: TallyReplyArray.create(0)}
	end 'create'

	export function ask(mutates self) returns Tally throws ReplyStopped
		let pending = reply.later()
		self.waiting.push(pending)
		return
	end 'ask'

	export function deposit(mutates self, amount Tally)
		self.total = try self.total + amount otherwise 0
	end 'deposit'

	export function settle(mutates self)
		let pending = try self.waiting.pop() otherwise return
		pending.answer(self.total)
	end 'settle'
end 'Ledger'

function main() returns ExitCode
	let ledger = spawn Ledger.create()
	let asked = try ledger.ask() otherwise panic("a running service with room takes the send")
	try ledger.deposit(40) otherwise panic("a running service with room takes the send")
	try ledger.deposit(2) otherwise panic("a running service with room takes the send")
	try ledger.settle() otherwise panic("a running service with room takes the send")
	let total = try await asked otherwise panic("the continuation answered")
	print("{total}\n")
	ledger.stop()
	return 0
end 'main'
```

```stdout
42
```

A `Reply` is [noncopyable](LANGUAGE_REFERENCE.md#destructors). It lives in a service's state, in a container
or in a message argument. Any message may call [`answer(value)`](BUILTINS_gen.md#reply). Each reply can be answered only once.

### ReplyStopped

The error of the await of a message that defers its reply with `reply.later()`: its `Reply` was dropped unanswered, a
holder freed with it still inside included, so no answer will come. A deferring message declares `throws ReplyStopped`, its
one error. `serviceStopped` is the case the runtime fails such an await with.

```maxon
enum ReplyStopped implements Error
	serviceStopped
end 'ReplyStopped'
```

## Random

`Random` draws from the operating system's cryptographic random source, on every target, `wasm32-wasi` included
(through `wasi:random`). A system that refuses to supply random bytes ends the program with a panic.

Use `Random` for keys, nonces, tokens and seeds: what it gives cannot be predicted. Use
[`SeededRandom`](#seededrandom) for simulations, tests and games, where a seed has to repeat a run, and never for
a key. Both implement [`RandomSource`](#randomsource), which gives them `below`, `between`, `fraction`,
`choose` and `shuffle`.

| Member | Returns | Description |
|--------|---------|-------------|
| `Random.create()` | `Random` | A source that draws from the operating system. |
| `draw(mutates self)` | `RandomDraw` | A uniformly distributed integer from 0 to `u64.max`: all 64 bits random. |
| `bytes(mutates self, count RandomByteCount)` | `ByteArray` | `count` fresh random bytes. `bytes(0)` is empty and asks the operating system for nothing. |

Drawing changes the source, so a program keeps it in a `var`.

```maxon
function main() returns ExitCode
	var system = Random.create()
	let key = system.bytes(32)
	let roll = system.between(1, high: 6)
	print("{key.count()} {roll}\n")
	return 0
end 'main'
```

It prints 32 and a number from 1 to 6.

## RandomSource

`RandomSource` is a source of random numbers: `Random` and `SeededRandom` implement it, and so may a program's own
type. A type provides `draw` and `bytes`, and every `RandomSource` has the methods of the second table from them.

| Requirement | Returns | Description |
|-------------|---------|-------------|
| `RandomSource.draw(mutates self)` | `RandomDraw` | A uniformly distributed integer from 0 to `u64.max`. |
| `RandomSource.bytes(mutates self, count RandomByteCount)` | `ByteArray` | `count` random bytes. |

| Method | Returns | Description |
|--------|---------|-------------|
| `RandomSource.below(mutates self, bound RandomBound)` | `RandomDraw` | An integer from 0 to `bound - 1`, each equally likely, for any bound up to `u64.max`. |
| `RandomSource.between(mutates self, low RandomInteger, high RandomInteger)` | `RandomInteger` | An integer from `low` to `high`, both included, each equally likely. A panic where `low` is above `high`. |
| `RandomSource.fraction(mutates self)` | `RandomFraction` | A number in `[0, 1)`: the top 53 bits of one draw times 2^-53, each such multiple equally likely. |
| `RandomSource.choose(mutates self, items Array with T)` | `borrowed T` | An element of `items`, lent to be read, each equally likely. An empty array takes no draw and throws `ArrayError.indexOutOfBounds`. |
| `RandomSource.shuffle(mutates self, mutates items Array with T)` | — | Puts the elements of `items` in a random order, each order equally likely. No element is copied or dropped, so it takes elements that cannot be copied. |

| Name | Definition |
|------|------------|
| `RandomDraw` | `int(0 to u64.max)` |
| `RandomBound` | `int(1 to u64.max)`, implementing `RandomDraw` |
| `RandomByteCount` | `int(0 to u64.max)`, implementing `ElementIndex` |
| `RandomInteger` | `int(i64.min to i64.max)` |
| `RandomFraction` | `float(0.0 to 1.0)` |

What `choose` lends is the array's: the source may draw again while the element is read, and the array may not change
until its last use.

A function takes either source through a type parameter bounded by `RandomSource`:

```maxon
typealias Card = int(1 to 52)

typealias Deck = Array with Card

function deal(mutates deck Deck, mutates source R) uses R where R implements RandomSource
	source.shuffle(deck)
end 'deal'

function main() returns ExitCode
	var random = SeededRandom.create(7)
	var deck = Deck from [1, 2, 3, 4, 5]
	deal(deck, source: random)
	for card in deck 'cards'
		print("{card}")
	end 'cards'
	print("\n{random.between(1, high: 6)} {random.between(-10, high: 40)} {random.fraction()}\n")
	let card = try random.choose(deck) otherwise panic("an empty deck")
	print("{card}\n")
	var system = Random.create()
	deal(deck, source: system)
	return 0
end 'main'
```

```stdout
14523
3 -9 0.804305732408511
3
```

## SeededRandom

`SeededRandom` is a generator whose sequence its seed decides: for simulations, tests and games, and never for a
key, a nonce or a token, since the sequence can be worked out from what it gives. The sequence of a seed is the
same on every target and in every release, what `below`, `between`, `fraction`, `choose`, `shuffle`, `bytes` and
`split` make of it included. The algorithm is PCG with 128 bits of state and the DXSM output.

| Member | Returns | Description |
|--------|---------|-------------|
| `SeededRandom.create(seed RandomDraw)` | `SeededRandom` | The generator of `seed`, which SplitMix64 spreads over the 128 bits of state, so that neighbouring seeds give unrelated sequences. |
| `SeededRandom.fromState(high RandomDraw, low RandomDraw)` | `SeededRandom` | The generator at the 128-bit state whose halves are `high` and `low`. Its sequence is that of Go's `rand.NewPCG(high, low)`. |
| `draw(mutates self)` | `RandomDraw` | The next 64 bits of the sequence. |
| `bytes(mutates self, count RandomByteCount)` | `ByteArray` | `count` bytes of the sequence: each draw's eight from the least significant, the last draw's cut short. `bytes(0)` draws nothing. |
| `split(mutates self)` | `RandomStreams` | Generators by index, keyed by the next two draws of this one. |

A clone, one that `filled` makes included, goes on with the same numbers as the generator it is cloned from: for
generators whose numbers differ, use `split`.

There is no generator without a seed. For a run that differs each time and can still be repeated, draw the seed from
[`Random`](#random) and print it:

```maxon
function main() returns ExitCode
	var system = Random.create()
	let seed = system.draw()
	print("seed {seed}\n")
	var random = SeededRandom.create(seed)
	var replay = SeededRandom.create(seed)
	if random.draw() != replay.draw() then return 1
	return 0
end 'main'
```

### RandomStreams

The generators of one `split`, one for each index. The generator of an index depends on the draws of its `split`
and on the index alone, so work that takes the generator of its own index gets the same numbers whichever
processor runs it, and in whatever order: a `parallel` loop gives what a plain loop gives, on any number of
processors. Each `split` moves its generator on, so two loops in a row get different streams. No two indexes of one
`split` start from the same state. The streams are stretches of one sequence of 2^128 states, so two can overlap
only by chance: for `n` streams of `length` draws each, the odds are about n² × length / 2^128.

| Member | Returns | Description |
|--------|---------|-------------|
| `at(index ElementIndex)` | `SeededRandom` | The generator of `index`, the same however often it is asked for. |

```maxon
typealias Tally = int(0 to 1000)

typealias Tallies = Array with Tally

function sixes(mutates random SeededRandom) returns Tally
	var seen = 0 as Tally
	for _ in 0 upto 1000 'eachThrow'
		if random.below(6) == 5 'six'
			seen = try seen + 1 otherwise panic("more sixes than throws")
		end 'six'
	end 'eachThrow'
	return seen
end 'sixes'

function main() returns ExitCode
	var random = SeededRandom.create(2024)
	let streams = random.split()
	var totals = Tallies.filled(4, value: 0)
	parallel (i, total) in totals.enumerated() 'eachRun'
		var own = streams.at(i)
		total = sixes(own)
	end 'eachRun'
	for total in totals 'eachTotal'
		print("{total}\n")
	end 'eachTotal'
	return 0
end 'main'
```

```stdout
164
159
168
144
```

## Math

`Math` provides the elementary functions over `FullRangeFloat`, which is `float(f64.min to f64.max)`. The rounding and
`sqrt`/`abs`/`min`/`max` builtins are in [Core Functions](#core-functions). The functions calculate in 64 bits: give a
[float32](LANGUAGE_REFERENCE.md#single-precision--float32) to one as `x as FullRangeFloat`, and convert the result back
with `as`.

| Method | Returns | Description |
|--------|---------|-------------|
| `Math.sin(x FullRangeFloat)` | `FullRangeFloat` | Sine of radians, as Go's `math.Sin` computes it: an argument past π/4 is reduced modulo π/4, by Cody–Waite below 2^29 and Payne–Hanek above, in constant time at any magnitude, and the remainder takes Go's polynomial kernels; ±inf and NaN give NaN. |
| `Math.cos(x FullRangeFloat)` | `FullRangeFloat` | Cosine of radians, computed as `sin` is; ±inf and NaN give NaN. |
| `Math.tan(x FullRangeFloat)` | `FullRangeFloat` | Tangent of radians, reduced as `sin` is, with Go's rational kernel of the remainder; ±inf and NaN give NaN. |
| `Math.atan(z FullRangeFloat)` | `FullRangeFloat` | Arc tangent. |
| `Math.atan2(y FullRangeFloat, x FullRangeFloat)` | `FullRangeFloat` | The angle of `(x, y)`, in `[-π, π]`. |
| `Math.exp(x FullRangeFloat)` | `FullRangeFloat` | e raised to `x`. |
| `Math.log(x FullRangeFloat)` | `FullRangeFloat` | Natural logarithm. |
| `Math.log2(x FullRangeFloat)` | `FullRangeFloat` | Base-2 logarithm. |
| `Math.log10(x FullRangeFloat)` | `FullRangeFloat` | Base-10 logarithm. Exact at every power of ten a double represents exactly: `log10(10^k)` is `k` for `k` in 0 to 22. |
| `Math.pow(base FullRangeFloat, exponent FullRangeFloat)` | `FullRangeFloat` | `base` raised to `exponent`, following IEEE 754's special cases (`pow(0.0, -1.0)` is infinity; `pow(x, 0)` and `pow(1, y)` are 1 even for NaN). |
| `Math.hasNegativeSignBit(z FullRangeFloat)` | `bool` | True when the sign bit is set, including `-0.0`, which no comparison can distinguish from `0.0`. |
| `Math.isNaN(z FullRangeFloat)` | `bool` | True for every NaN, whatever its bit pattern. |
| `Math.positiveInfinity()` | `FullRangeFloat` | +∞. |
| `Math.negativeInfinity()` | `FullRangeFloat` | −∞. |
| `Math.quietNaN()` | `FullRangeFloat` | A quiet NaN. |
| `Math.bitsOf(x FullRangeFloat)` | `FloatBits` | The 64-bit IEEE 754 pattern of `x`, as a signed word: `Math.bitsOf(1.0)` is `0x3FF0000000000000`, and every negative value, `-0.0` included, has a negative pattern. |
| `Math.fromBits(bits FloatBits)` | `FullRangeFloat` | The double whose IEEE 754 pattern is `bits`; the inverse of `bitsOf`. |
| `Math.float32BitsOf(x FullRangeFloat32)` | `Float32Bits` | The 32-bit IEEE 754 pattern of `x`, unsigned: `Math.float32BitsOf(1.0)` is `0x3F800000`, and that of a negative value, `-0.0` included, is `0x80000000` or above. |
| `Math.float32FromBits(bits Float32Bits)` | `FullRangeFloat32` | The float32 whose IEEE 754 pattern is `bits`; the inverse of `float32BitsOf`. |

| Name | Definition |
|------|------------|
| `FloatBits` | `int(i64.min to i64.max)` |
| `Float32Bits` | `int(0 to u32.max)` |

These are implemented in Maxon from series expansions, so results can differ from a C library in the last
bit.

```maxon
function main() returns ExitCode
	print("{Math.sin(0.0)} {Math.exp(0.0)} {Math.log2(8.0)} {Math.pow(2.0, exponent: 10.0)}\n")
	print("{Math.atan2(1.0, x: 1.0)} {Math.hasNegativeSignBit(-0.0)}\n")
	return 0
end 'main'
```

```stdout
0.0 1.0 3.0 1024.0
0.7853981633974483 true
```

## Bits

`Bits` counts the bits of a 64-bit word and rotates it.

| Member | Returns | Description |
|--------|---------|-------------|
| `Bits.leadingZeros(word Word64)` | `WordBitCount` | The 0 bits above the highest 1 bit, and 64 for 0: 63 less it is the place of that bit. |
| `Bits.trailingZeros(word Word64)` | `WordBitCount` | The 0 bits below the lowest 1 bit, which is the place of that bit, and 64 for 0. |
| `Bits.ones(word Word64)` | `WordBitCount` | The 1 bits. |
| `Bits.rotateLeft(word Word64, by Count)` | `Word64` | `word` with its bits moved `by` places toward the highest, those past it coming in at the lowest; `by` counts round the word. |

```maxon
function main() returns ExitCode
	print("{Bits.leadingZeros(1)} {Bits.trailingZeros(8)} {Bits.ones(255)} {Bits.rotateLeft(0x8000000000000000, by: 1)}\n")
	return 0
end 'main'
```

```stdout
63 3 8 1
```

## Primitive Extensions

`int`, `float`, `float32` and `bool` conform to the core interfaces, so they work as `Map` keys, `Set` elements,
in `sort()` and in generic code. Every alias of `int`, `float` or `float32` conforms as its primitive does.

| Type | Conforms to | Notes |
|------|-------------|-------|
| `int` | `Hashable`, `Equatable`, `Comparable`, `Stringable`, `Cloneable` | `hash()` is the [`Hasher`](#hasher) fold of the value's 64 bits, so it differs between processes. Within one, values with the same 64 bits hash alike, whatever their type. |
| `float` | `Hashable`, `Equatable`, `Comparable`, `Stringable`, `Cloneable` | `compare` is a total order: NaN equals NaN and sorts below every other value. `hash()` is the [`Hasher`](#hasher) fold of the 64-bit IEEE-754 pattern, so it differs between processes; `-0.0` hashes as `0.0` does. |
| `float32` | `Hashable`, `Equatable`, `Comparable`, `Stringable`, `Cloneable` | As `float`, at binary32: `hash()` folds the 32-bit pattern, and the text is the shortest decimal that reads back as the same float32. |
| `bool` | `Equatable`, `Comparable`, `Stringable`, `Cloneable` | `false` sorts before `true`. |

Each conformance is a public method of the type, listed per type. `clone()` of each type answers the value itself.

| `bool` member | Returns | Description |
|---------------|---------|-------------|
| `equals(other Self)` | `bool` | Through `Equatable`: whether both are the same truth value. |
| `compare(other Self)` | `Ordering` | Through `Comparable`: `false` before `true`. |
| `toString()` | `String` | Through `Stringable`: the same text as interpolation. |

| `float` member | Returns | Description |
|----------------|---------|-------------|
| `hash()` | `HashValue` | Through `Hashable`: the seeded fold of the IEEE-754 pattern, with `-0.0` hashing as `0.0` does. |
| `equals(other Self)` | `bool` | Through `Equatable`: `==`, so NaN differs from every value, itself included. |
| `compare(other Self)` | `Ordering` | Through `Comparable`: a total order in which NaN equals NaN and sorts below every other value. |
| `toString()` | `String` | Through `Stringable`: the same text as interpolation. |

| `float32` member | Returns | Description |
|------------------|---------|-------------|
| `hash()` | `HashValue` | Through `Hashable`: the seeded fold of the 32-bit IEEE-754 pattern, with `-0.0` hashing as `0.0` does. |
| `equals(other Self)` | `bool` | Through `Equatable`: `==`, so NaN differs from every value, itself included. |
| `compare(other Self)` | `Ordering` | Through `Comparable`: a total order in which NaN equals NaN and sorts below every other value. |
| `toString()` | `String` | Through `Stringable`: the same text as interpolation. |

| `int` member | Returns | Description |
|--------------|---------|-------------|
| `hash()` | `HashValue` | Through `Hashable`: the seeded fold of the value's 64 bits. |
| `equals(other Self)` | `bool` | Through `Equatable`. |
| `compare(other Self)` | `Ordering` | Through `Comparable`. |
| `toString()` | `String` | Through `Stringable`: the same text as interpolation. |
| `int.fromString(input String, base Radix = 10)` | `FullRangeInt` | Takes one optional leading `-` and the digits of `base`, 2 to 36, the digits past 9 being the letters `a` to `z` in either case, as Go's `strconv.ParseInt` reads them with its base given (a `-` is part of the number, also for a type with no negative member); throws `ParseError.invalidFormat` for text that is not written as an integer, and `ParseError.outOfRange` for a well-formed integer outside `i64.min` to `i64.max`. Likewise `float.fromString`, `float32.fromString`, `bool.fromString`, `byte.fromString`. |
| `int.fromDigits(input String, base Radix = 10)` | `FullRangeInt` | `fromString` with no sign allowed, as Go's `strconv.ParseUint` reads digits: a `-` is `ParseError.invalidFormat`, even before a zero. |

```maxon
function main() returns ExitCode
	let five = 5
	let half = 2.5
	let yes = true
	print("{five.compare(3)} {half.compare(2.5)} {yes.compare(false)} {five.toString()}\n")
	return 0
end 'main'
```

```stdout
greaterThan equalTo greaterThan 5
```

## Foreign

What a `foreign type` and its calls into C are made of. A program names no module to use them. A `foreign type` is
declared for x64-windows, x64-linux, arm64-linux and arm64-macos (`E3104` elsewhere).

### C types

A number crosses to C as one of these aliases or a typealias that implements one, by itself, in a record or in an array.

| Type | C type | Definition |
|------|--------|------------|
| `CInt8` | `int8_t` | `int(i8.min to i8.max)` |
| `CInt16` | `int16_t` | `int(i16.min to i16.max)` |
| `CInt32` | `int32_t` | `int(i32.min to i32.max)` |
| `CInt64` | `int64_t` | `int(i64.min to i64.max)` |
| `CUint8` | `uint8_t` | `int(0 to u8.max)` |
| `CUint16` | `uint16_t` | `int(0 to u16.max)` |
| `CUint32` | `uint32_t` | `int(0 to u32.max)` |
| `CUint64` | `uint64_t` | `int(0 to u64.max)` |
| `CInt` | `int` | `int(i32.min to i32.max)` |
| `CUint` | `unsigned int` | `int(0 to u32.max)` |
| `CLong` | `long` | `int(i32.min to i32.max)` on Windows and wasm32, `int(i64.min to i64.max)` elsewhere |
| `CUlong` | `unsigned long` | `int(0 to u32.max)` on Windows and wasm32, `int(0 to u64.max)` elsewhere |
| `CSize` | `size_t` | `int(0 to u64.max)` |
| `CFloat` | `float` | `float32(f32.min to f32.max)` |
| `CDouble` | `double` | `float(f64.min to f64.max)` |
| `WideText` | `const wchar_t *` | with a terminator, UTF-16 on Windows and UTF-32 on Linux and macOS, never a result |
| `WorkerExitCode` | — | `int(0 to u32.max)`, the code a worker process ends with: on Windows its exit code, on Linux and macOS the number of the signal that ended it or the code that it gave to `exit` |

| Method | Returns | Description |
|--------|---------|-------------|
| `WideText.from(text String)` | `WideText` | `text` as `wchar_t`s of the system. A byte that starts no well-formed UTF-8 sequence is U+FFFD. A U+0000 of `text` makes the call that lends the value throw `ForeignError.textHoldsZero`. |

### ForeignError

```maxon
union ForeignError implements Error
	crashed(code WorkerExitCode)
	exited(code WorkerExitCode)
	ended
	nullPointer(function String)
	textHoldsZero
	tooLarge(function String)
	outOfRange(function String)
	pointerOfAnother(function String)
	callbackEnded(function String)
	protocolBroken
	callbacksFull(function String)
	deadlinePassed
end 'ForeignError'
```

Every call of a C function of a foreign type can fail with it, and so can the foreign value's `serve`. `crashed`: the worker died of a fault during the call, or on Linux and macOS of any signal, or answered it as no worker does and was ended for that; the code is
the exception's on Windows and the signal's number on Linux and macOS, where such an answer gives 9.
`exited`: the library ended the worker during the call; on Linux and macOS the code is 0 to 255. `ended`: the worker had already died, so no
call was made, or during the call a [`ForeignEnder`](#foreignender) ended it, or a call that a function of the program's made did. `nullPointer`: the function returned null where the type is no `ForeignMaybeNull`, or gave null to a function of
the program's that it calls, or `readMemory` or a foreign pointer's `taking` was given `ForeignPointer.none`. `textHoldsZero`: a text the
call lends holds a zero, so C was not called. `tooLarge`: the call needs more of the shared section than it can hold, or
than the system had the memory for; where it is the text that C returned, or what it gave a function of the program's, C has already run; `allocate` and the members that copy bytes fail with it where the number of bytes is past what a call can pass, or the worker has no memory for them; and where more than 1,023 [threads that C started](LANGUAGE_REFERENCE.md#threads-that-c-starts) call the program at once, which the text says after the function's name.
`outOfRange`: the function gave a number outside the range of its declared type, as its result, through a parameter that it changes, or
in a field or an element of one, or as what it gave a function of the program's; or `writeBlock` or `readBlock` reaches past the end of the block. A call that fails, by any of these errors, leaves each `mutates` argument as it was. A text is never refused: a `String`
keeps the bytes that C gave, UTF-8 or not. `pointerOfAnother`: the call was given a pointer that another foreign value's
worker gave, so C was not called, or `release` was given what another foreign value keeps, or `freeBlock`, `writeBlock`, `readBlock` or `readMemory` a block or a pointer of another's, or a function of the program's gave C such a pointer. A foreign pointer's `taking` also throws `pointerOfAnother` for a nonzero `ForeignPointer.constant`. `callbackEnded`: C called a function of the
program's that was released, or that was given for one call that has returned, and the name is that of the function's type. `protocolBroken`: C called the program back
while no code of C's ran on its thread, left a function of the program's by a `longjmp`, ended a thread before a function that it
had called returned, ended a call while a function that was called later on its thread waited on another fiber, or on another thread than it was
called on, or called one that changes what it captured while it ran; [Threads That C Starts](LANGUAGE_REFERENCE.md#threads-that-c-starts)
says when a leave is seen. Each of these two ends the worker, and so does each of the others where it is of
what C gave a function of the program's or got from it: the name is then that of the function's type, but in `tooLarge`, which names the C function. `callbacksFull`: the value has given C 1,024 functions, as many as it
can, so C was not called. `deadlinePassed`: the request spent the [deadline](LANGUAGE_REFERENCE.md#deadlines) of its value waiting for C, or the worker did not end a
[`serve`](LANGUAGE_REFERENCE.md#serving-the-threads-of-c) within 5 seconds of its time, and the worker was ended. `keep`, `release` and the members about [memory that C keeps](LANGUAGE_REFERENCE.md#memory-that-c-keeps) of a foreign value fail with `ForeignError` too.

### ForeignEnder

By which any green thread ends the worker of a foreign value: the value's `ender()` gives one, and
[Enders](LANGUAGE_REFERENCE.md#enders) says what becomes of its calls. It holds nothing of the value, `clone()` copies it, a message of a
service may carry it, and it is no argument or field of what C is given (`E3934`).

| Method | Returns | Description |
|--------|---------|-------------|
| `end()` | — | Ends the worker, without a wait, and cannot fail. It does nothing where an ender has ended the worker already, and after the value's `close`. |

### ForeignMaybeNull

What C may give or take as null, a `String`, a `WideText`, a record or a foreign pointer, declared in `stdlib/foreign/maybeNull.maxon`:

```text
union ForeignMaybeNull uses T
	null
	value(value T)
end 'ForeignMaybeNull'
```

Use it in a `foreign function`, a callback whose first parameter is `mutates` a foreign type, a field of a plain
record or a local. [Null](LANGUAGE_REFERENCE.md#null) gives the rules (`E3931`). Use `match` to distinguish the cases.

| Case | Meaning |
|------|-------------|
| `ForeignMaybeNull.null` | C's null pointer. |
| `ForeignMaybeNull.value(value T)` | What C has there: the value. The program owns one that a C function returns, and a function that C calls is lent the one it gets. |

For an output that may be null, let C write a `ForeignPointer`. If C transfers ownership of a stream, call
`try Stream.taking(address)` once in a method inside the foreign type's declaration. The resulting `Stream` belongs
to the worker that supplied the address. Passing it to another worker throws `pointerOfAnother` at the call.
See [An address that C may leave null](LANGUAGE_REFERENCE.md#an-address-that-c-may-leave-null).

### ForeignPointer

An address of C's, as a `void *` parameter takes it and a field of a record holds it. It implements `Equatable`. A C function that returns one gives it,
and so does `pointer()` of a foreign pointer. A program passes it on, compares it and copies it with `clone()`, and cannot read the address,
which means nothing outside the worker it came from; `value.readMemory(pointer, count: n)` of that value has the worker copy what lies there. `none` and a pointer that `constant` makes belong to every worker.

| Member | Returns | Description |
|--------|---------|-------------|
| `ForeignPointer.none` | `ForeignPointer` | A `public static let`: C's null pointer, which belongs to every worker. |
| `ForeignPointer.constant(number)` | `ForeignPointer` | A pointer constant of C's, `(void *)number`, as SQLite's `SQLITE_TRANSIENT` is `-1`. The number is written in the source, from -2147483648 to 65535: a literal, the name of a constant or of an enum's case, or arithmetic over them, and a negative one stands for all its bits. `constant(0)` is `none`. The address of memory is one that C gives. |
| `equals(other Self)` | `bool` | Whether the two are the same address of the same worker. Two whose address is one that `constant` takes, null among them, are equal when the addresses are, whatever workers gave them. |

### Kept

`Kept with F` is a function of type `F` that a foreign value keeps, for its C library to call later. `value.keep(f)` gives one and
`value.release(kept)` ends it, and one that is left over does not compile (`E3919`).

| Method | Returns | Description |
|--------|---------|-------------|
| `pointer()` | `ForeignPointer` | The address that C calls the function by, as an argument of a C function or in a field of a record. A call by it after the release fails with `ForeignError.callbackEnded`. |

### ForeignBlock

A block of a foreign value's worker, [memory that C keeps](LANGUAGE_REFERENCE.md#memory-that-c-keeps). `value.allocate(bytes)`
gives one, `value.writeBlock` and `value.readBlock` copy bytes to and from it, and `value.freeBlock(block)` ends it, and one that is
left over does not compile (`E3919`).

| Method | Returns | Description |
|--------|---------|-------------|
| `pointer()` | `ForeignPointer` | The address of the block, as an argument of a C function or in a field of a record. C may not use it once the block is freed. |

### ForeignOpenError

```maxon
union ForeignOpenError implements Error
	libraryNotFound(name String, reason String)
	symbolNotFound(name String)
	workerNotStarted(reason String)
end 'ForeignOpenError'
```

The `open` of a foreign type fails with it. `libraryNotFound`: a library of the type could not be loaded; the reason
[says where it is not](LANGUAGE_REFERENCE.md#how-a-library-is-found), or what the program or the system's loader found wrong
with the file, or what is wrong with the name.
`symbolNotFound`: no library of the type has a function of this name, or, where a static library of the type uses the
name, neither one of the type's dynamic libraries nor the system has it. `workerNotStarted`: no worker process could be
started, or it died while it loaded a library, looked up a function or started the static libraries of the type, or
the system refused what those need, or, on Linux, a library of the system's that they use cannot be loaded; the reason says
how, and names the library that it was loading or what was refused.

### ForeignLastError

What the last call of a foreign value left in its worker, which its `lastError()` gives.

| Field | Type | Description |
|-------|------|-------------|
| `errno` | `CInt` | The C runtime's `errno`, cleared before the call. |
| `windowsError` | `CUint32` | What `GetLastError` answered right after the call. It exists on Windows alone: a program that reads it elsewhere does not compile. |

### ForeignLayout

C's layout of a record, for the target that the program is compiled for, which `Rec.layoutInC` gives of a `type` that
crosses to C ([A Record's Layout in C](LANGUAGE_REFERENCE.md#a-records-layout-in-c)): the numbers by which a call lays the
record out, and no layout of the program's own, which `sizeof` gives.

| Field | Type | Description |
|-------|------|-------------|
| `size` | `CSize` | The record's size in bytes, C's `sizeof`. |
| `alignment` | `CSize` | The number of bytes that the record's address is a multiple of, C's `_Alignof`. |
| `offsets` | `Array with CSize` | The offset in bytes of each field, C's `offsetof`, in the order that the type declares them. |

## Testing

`Expect` is the assertion library a `test` declaration uses. Every matcher throws `TestFailure.assertion`
when it does not hold, so a test stops at its first failed assertion. A test body calls matchers without
`try`; in a helper function a test calls, a matcher needs `try` like any throwing call.
`maxon test` runs a project's tests — see [CLI_REFERENCE.md](CLI_REFERENCE.md#commands). [`SavedSpec`](#saved-specs) checks
a program against the test vectors of a published specification.

```maxon
test 'splits on commas'
	let parts = "a,b,c".split(",")
	Expect.equal(parts.count(), expected: 3)
	Expect.equal("a,b".replace(",", with: ";"), expected: "a;b")
	Expect.close(0.1 + 0.2, expected: 0.3, within: 0.000001)
	Expect.isTrue(parts.count() == 3, message: "three parts")
	Expect.contains("haystack", needle: "st")
end 'splits on commas'
```

A failure prints a report to stderr at the assertion, naming the caller's file and line:

```text
FAIL split.maxtest:20: Expect.equal
  expected: 5
  received: 4
  message: two plus two
```

The `message:` line appears only when a message was given.

### Expect

Every matcher also takes `message String = ""`, `file String = __file__` and
`line SourceLineNumber = __line__`; only `fail` requires its message.

| Matcher | Argument types | Holds when |
|---------|----------------|------------|
| `Expect.equal(actual, expected:)` | any `Equatable` type | `actual == expected` |
| `Expect.notEqual(actual, expected:)` | any `Equatable` type | `actual != expected` |
| `Expect.greaterThan(actual, than:)` | any `Comparable` type | `actual > than` |
| `Expect.lessThan(actual, than:)` | any `Comparable` type | `actual < than` |
| `Expect.atLeast(actual, than:)` | any `Comparable` type | `actual >= than` |
| `Expect.atMost(actual, than:)` | any `Comparable` type | `actual <= than` |
| `Expect.close(actual, expected:, within:)` | `AssertedReal` | `abs(actual - expected) <= within` |
| `Expect.isTrue(actual)` | `bool` | `actual` is `true` |
| `Expect.isFalse(actual)` | `bool` | `actual` is `false` |
| `Expect.contains(haystack, needle:)` | `String` | `haystack` contains `needle` |
| `Expect.startsWith(haystack, needle:)` | `String` | prefix match |
| `Expect.endsWith(haystack, needle:)` | `String` | suffix match |
| `Expect.isEmpty(haystack)` | `String` | no characters |
| `Expect.fail(message)` | — | never; fails unconditionally |

`equal`, `notEqual` and the four ordering matchers are each one
[generic function](LANGUAGE_REFERENCE.md#generic-functions): the type is inferred from the two arguments, so
`Expect.equal(parts.count(), expected: 3)` compares two `Count` values and a value of any alias needs
no cast. Each value is printed as its interpolation prints it; `String` values are quoted, so empty or
space-padded values stay visible.

`close` compares two floats within a tolerance and takes `AssertedReal`, so a non-float argument is refused
at the call. NaN satisfies no comparison, so it fails `close` and every ordering matcher.

`isTrue` is the general form for any predicate:
`Expect.isTrue(a == b, message: "expected {b}, got {a}")`.

### TestFailure

The error every matcher throws when it does not hold, and `SavedSpec` when a spec is not read or a check does not hold.

```maxon
enum TestFailure implements Error
	assertion
end 'TestFailure'
```

A `test` declaration is implicitly `throws TestFailure`. An error of any other type raised in a test body is
reported as a failure naming the error and the line of the operation that threw it.

### TestScratch

`TestScratch` names the two directories `maxon test` makes for each test process, empty when the process
starts ([Scratch directories](CLI_REFERENCE.md#commands)). The runner removes both when the process ends,
and a process that passes but leaves an entry in either fails, naming the entry. Each directory is named by
its physical path, every symbolic link along it resolved. `maxon dap` makes the same two for the test it launches, and holds
the test to leaving nothing there as the runner does.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `TestScratch.outsideCheckout()` | `FilePath` | `TestScratchError.unavailable` | A directory in the system temp area, outside every checkout and project: where a test stages a project, since a `.maxproj` inside another project is refused (E2074). |
| `TestScratch.insideProject()` | `FilePath` | `TestScratchError.unavailable` | A directory under the project's `.maxon/test/`, for what must sit inside the tree, such as a copy of a compiler that finds `stdlib/` by walking up from itself. |
| `TestScratch.outsideCheckoutVariable` | `String` | — | `MAXON_TEST_SCRATCH`, the variable that names the first directory. |
| `TestScratch.insideProjectVariable` | `String` | — | `MAXON_TEST_PROJECT_SCRATCH`, the variable that names the second. |

Both throw `unavailable` in a process that neither `maxon test` nor `maxon dap` started as a test, where the variable is
unset, empty or unparseable as a path.

### TestScratchError

The error `TestScratch` and `TestCompiler` throw in a process that neither `maxon test` nor `maxon dap` started as a test.

```maxon
enum TestScratchError implements Error
	unavailable
end 'TestScratchError'
```

### TestCompiler

`TestCompiler` names the compiler that runs the tests: `maxon test` names the run's copy of its own executable to each test process it
starts, and `maxon dap` a copy of its own to the test it launches, so that a test that runs the compiler (a language server, a build) runs the one under test and not another that
the machine has.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `TestCompiler.path()` | `FilePath` | `TestScratchError.unavailable` | The path of the run's copy of the `maxon` executable whose `maxon test` started this process, in the run's scratch directory: a build of the compiler while the run goes on changes no test's compiler. It throws `unavailable` in a process that neither `maxon test` nor `maxon dap` started as a test, where the variable is unset, empty or unparseable as a path. |
| `TestCompiler.variable` | `String` | — | `MAXON_TEST_COMPILER`, the variable that names it. |

### Saved specs

A saved spec is a copy of a published Canra specification that a project keeps: a Markdown document that describes
functions and states test vectors for them, each a call and what it must answer. `SavedSpec` (the module `testing/specs`)
reads the vectors, asks a program each one and fails where an answer is not the expected one. A project keeps a spec in
two files below its root:

```text
.canra/specs/<owner>/<name>/<name>.spec.md
.canra/specs/<owner>/<name>/metadata.json
```

A **connecting file** is a file of tests that says how the program answers the vectors of a spec, and which of them do not
apply to the program. This one holds the library's `Base64` to the spec `canra/base64`:

```maxon
type Base64Answers implements SpecAnswers
	static function create() returns Self
		return Self{}
	end 'create'

	function answer(mutates self, vector SpecVector) returns SpecAnswer throws SpecProblem
		match vector.operation 'called'
			"encode" then return SpecAnswer.gives(SpecValue.text(Base64.encode(try vector.given.bytesAt("data"))))
			"decode" then return decoded(try vector.given.textAt("text"))
			default throws SpecProblem.unanswered(vector.operation.clone())
		end 'called'
	end 'answer'
end 'Base64Answers'

// The names on the right are the spec's names of the errors.
function decoded(text String) returns SpecAnswer
	let bytes = try Base64.decode(text) otherwise (refusal) 'refused'
		match refusal 'error'
			invalidSymbol then return SpecAnswer.refuses("invalidCharacter")
			invalidLength then return SpecAnswer.refuses("invalidLength")
			invalidPadding then return SpecAnswer.refuses("invalidPadding")
		end 'error'
	end 'refused'
	return SpecAnswer.gives(SpecValue.bytes(bytes))
end 'decoded'

test 'canra/base64'
	var spec = SavedSpec.open("canra/base64")
	spec.leaveOut(SpecSet.argument("encoding", value: "base64url"), reason: "Base64 has the standard alphabet alone")
	spec.leaveOut(SpecSet.argument("encoding", value: "base32"), reason: "the library has no Base32")
	spec.leaveOut(SpecSet.argument("encoding", value: "base16"), reason: "base16 is Hex")
	spec.leaveOut(SpecSet.argument("mode", value: "lenient"), reason: "Base64.decode is strict")
	spec.leaveOut(SpecSet.argument("pad", value: "false"), reason: "Base64.encode always pads")
	spec.leaveOut(SpecSet.error("NonCanonical"), reason: "Base64Error names non-zero pad bits invalidPadding")
	spec.check(Base64Answers.create())
end 'canra/base64'
```

`maxon test` prints what each check counted under its test:

```text
  ✓ canra/base64
    canra/base64: 44 of 190 vectors pass, 146 left out
      29 left out: Base64 has the standard alphabet alone
      56 left out: the library has no Base32
      30 left out: base16 is Hex
      24 left out: Base64.decode is strict
      4 left out: Base64.encode always pads
      3 left out: Base64Error names non-zero pad bits invalidPadding
```

A check with a [`dataOf`](#data-that-vectors-refer-to) function also prints the number of its data lines, as
`449 data: fixture`, and one whose `rewriteTexts` changed the expected answer of some call prints the number of those calls,
as `12 rewritten: expected answers changed by rewriteTexts`.

[Saved specs in a test run](CLI_REFERENCE.md#saved-specs-in-a-test-run) says what else a run reports of its specs, and how
`--vector=<id>` asks one vector alone. That flag and the parts of a spec reach a check in the variables `MAXON_TEST_VECTOR`
and `MAXON_SPEC_PART`, which `check` reads only in a program that a runner started with its token, a test of `maxon test` or a
case of `maxon-dev spec-test` with a `vectors:` line: a program run otherwise asks every vector.

A check that does not hold fails at the line of `check`, as a matcher of `Expect` does. Without its last `leaveOut` line,
the file above fails so:

```text
FAIL base64.maxtest:35: Expect.fail
  message: canra/base64: vectors that fail: 3 of 47 asked
    decode-err-063: expected the error "NonCanonical", was refused with the error "invalidPadding"
    decode-err-064: expected the error "NonCanonical", was refused with the error "invalidPadding"
    decode-err-065: expected the error "NonCanonical", was refused with the error "invalidPadding"
```

The message lists the problems of the connecting file, then the first 10 vectors that fail, each as `<id>: <why>`, then
how many more of each function fail. Of the problems the first 50 are shown, then how many more. A character of a name, an
id or an answer that a terminal would obey, that breaks a line, that turns the direction of the text or that shows nothing
(a control or format character, or a line or paragraph separator) is written as `\uXXXX`, or as `\UXXXXXXXX` past U+FFFF,
and a byte that is no well-formed UTF-8 as `\xXX`.

#### A spec's text

`SavedSpec.open` reads the saved files. `SavedSpec.of` takes a spec's text from the program and opens no file, so it
checks a spec that the program writes itself, and it is the one of the two that `wasm32-wasi` has: a program that calls
`open` or `awaiting` is refused for that target
(E3104).

The text is Markdown. Its vectors stand in the blocks fenced as `test-vectors`, one JSON object to a line:

| Key | Holds |
|-----|-------|
| `id` | the vector's name, which no other vector of the spec has |
| `function` | the function it calls |
| `input` | `{"args": {...}}`, the arguments by name |
| `expected` | an object with one of `result`, `result_hex`, `error` or `assertion`; an `error` may have other fields beside it |
| `tags` | a list of texts |
| `repeat` | optional: how many times the function is called, 1 to 100000 |

A text is refused, naming the line, where it holds a byte that is not printable ASCII, a tab or a line feed (a carriage
return is one), a block is never closed or holds a fence, a line is no such object (a key unknown, missing or repeated
among them), a vector gives more than 256 arguments, an id is repeated, no block holds a vector, or the text has more than
64 MiB. It is also refused where a line outside every `test-vectors` block reads as a vector: after any spaces, tabs and
`>`, it starts with `{` and holds both `"id"` and `"function"`.

#### Data that vectors refer to

A value too long for a vector's line is given by data lines, which have the form of vectors and are not calls, and vectors
name it. `dataOf` returns the lines of one function, and `rewriteTexts` replaces the texts of every call before it is asked. This program's spec
refers to one `blob` line, as `@leaf`, and to one `fixture` line, as `$9f1c`:

```maxon
let blobLine = "\{\"id\": \"blob-leaf-1\", \"function\": \"blob\", \"input\": \{\"args\": \{\"name\": \"leaf\", \"data_hex\": \"30820a0b\"\}\}, \"expected\": \{\"result\": null\}, \"tags\": []\}"

let fixtureLine = "\{\"id\": \"fixture-9f1c-1\", \"function\": \"fixture\", \"input\": \{\"args\": \{\"name\": \"9f1c\"\}\}, \"expected\": \{\"result_hex\": \"1703\"\}, \"tags\": []\}"

let firstCall = "\{\"id\": \"size-1\", \"function\": \"size\", \"input\": \{\"args\": \{\"der_hex\": \"@leaf\"\}\}, \"expected\": \{\"result\": 4\}, \"tags\": []\}"

let secondCall = "\{\"id\": \"size-2\", \"function\": \"size\", \"input\": \{\"args\": \{\"der_hex\": \"$9f1c\"\}\}, \"expected\": \{\"result\": 2\}, \"tags\": []\}"

typealias Named = Map with (String, String)

type SizeAnswers implements SpecAnswers
	static function create() returns Self
		return Self{}
	end 'create'

	function answer(mutates self, vector SpecVector) returns SpecAnswer throws SpecProblem
		match vector.operation 'called'
			"size" then return SpecAnswer.gives(SpecValue.number("{(try vector.given.bytesAt("der")).count()}"))
			default throws SpecProblem.unanswered(vector.operation.clone())
		end 'called'
	end 'answer'
end 'SizeAnswers'

// The parts of one name are joined in the order of their lines.
function join(mutates named Named, reference String, part String)
	let before = try named.get(reference) otherwise ""
	named.upsert(reference.clone(), value: "{before}{part}")
end 'join'

function checkSizes() throws TestFailure
	var spec = try SavedSpec.of("```test-vectors\n{blobLine}\n{fixtureLine}\n{firstCall}\n{secondCall}\n```\n", name: "example/size")
	var named = Named.create()
	for line in spec.dataOf("blob") 'blobs'
		let name = try line.given.textAt("name") otherwise panic("a blob line has a name")
		let part = try line.given.textAt("data_hex") otherwise panic("a blob line has data")
		join(named, reference: "@{name}", part: part)
	end 'blobs'
	for line in spec.dataOf("fixture") 'fixtures'
		let name = try line.given.textAt("name") otherwise panic("a fixture line has a name")
		let part = try line.expected.textAt("result_hex") otherwise panic("a fixture line has a result")
		join(named, reference: "${name}", part: part)
	end 'fixtures'
	spec.rewriteTexts(function(text String) gives (try named.get(text) otherwise text).clone())
	try spec.check(SizeAnswers.create())
end 'checkSizes'

function main() returns ExitCode
	try checkSizes() otherwise return 1
	print("held\n")
	return 0
end 'main'
```
```stdout
held
```

A rewrite is applied to each text of the arguments and of the expected answer, not to the names of fields and not to data
lines. Several rewrites apply in the order they were given. The report counts the calls whose expected answer they changed.

#### Exceptions

Where a program differs from a spec, the connecting file says so, and the report of the check counts it:

| Written | What it says |
|---------|--------------|
| `leaveOut(set, reason:)` | The vectors of the [set](#specset) do not apply to the program: they are not asked. The first line that fits a vector takes it, and each line is judged over the whole spec. |
| `dispute(ids, reason:)` | These vectors expect something wrong. Each is asked: one that gets another answer counts as failed and does not fail the check, and one that passes does. |
| `dataOf(function)` | The lines of the function are data, which other vectors refer to. |
| `rewriteTexts(rewrite)` | The texts of each call are to be read as `rewrite` gives them. |
| `awaiting(path)` | The vectors of this file are not published yet: they are asked with the spec's own, and one that is published fails the check. |
| `SpecAnswer.judged(holds)` | The program judges a vector's [assertion](#assertions) itself, and the assertion is not read. |

<!-- within:
function narrow(mutates spec SavedSpec) throws TestFailure
	...
end 'narrow'
-->
```maxon fragment
spec.leaveOut(SpecSet.operation("decode"), reason: "the program only encodes")
spec.dispute(["encode-007"], reason: "reported upstream: the expected text lacks its padding")
try spec.awaiting("base64.awaiting.jsonl")
```

The file of `awaiting` holds one vector to a line, with no fence, and at least one. Its path is taken from the project's
root, or as it is where it is absolute.

#### How answers compare

- An answer has the kind of what is expected: `null`, a flag, a number, a text, a list or a record. The text `"1"` is not
  the number `1`.
- Numbers are compared as written: `1e3` is not `1000`, and `1.0` is not `1`.
- Records are compared field by field, by name, in any order, with no field missing, added or repeated. Lists are compared
  item by item and have one length.
- A field `<name>_hex` of an expected record is answered by the field `<name>`, as `SpecValue.bytes`. Where the record also
  has a field `<name>`, the two are answered under their own names, `<name>_hex` with bytes. `result_hex` is answered by
  bytes, and every text below it is read as hexadecimal.
- An error is answered by `refuses(name)`; names that differ only in the case of their first letter are one name. A vector
  that states fields beside its error is answered by `refusesBeside(name, fields)`, with exactly those fields.

An argument is read the same way: `bytesAt("data")` reads the field `data_hex`. `integerAt` reads a whole number of
`SpecInteger`; for one past `i64`, or written with a fraction or an exponent, `at(name)` gives the number's text.

#### Assertions

A vector may state `assertion` in place of an answer: clauses of this list, joined by ` and `. `result` is one call's
result, of which the clause must hold for every call, and `results` are the results of all the calls of a repeated vector.
`PATH` is `result` followed by any number of `.name` and `[i]`, and `N` is a whole number in digits.

| Clause | Holds when |
|--------|------------|
| `all_unique(results)` | no two calls gave the same result |
| `count_distinct(results) == N` | the calls gave `N` different results |
| `count_distinct(result) == N` | the bytes or the list hold `N` different values |
| `length(PATH) == N`, `len(PATH) == N` | the bytes or the list there have `N` items |
| `hex(sha256(PATH)) == 'H'` | the bytes there have the SHA-256 that the 64 hexadecimal digits `H` spell |
| `PATH == N` | the number there is written `N` |

A clause of `results` compares the calls with each other, so it fails a vector that states one call. An assertion with any
other text fails its vector. In both cases the answer returns `judged`, or the vector is left out.

#### Arguments that no answer reads

Every argument that the vectors of a function give must change some answer, so that a program that ignores an option does
not pass on the vectors where the option makes no difference. After the vectors, `check` asks a vector that carries the
argument once more with the argument's value replaced by one of another kind (an empty record, or `null` for a record).
Another answer, or a thrown `SpecProblem`, shows the argument read. The vectors that carry it are tried, the cheapest
first, until one shows that; where none does, the check fails:

```text
no answer of join reads the argument "pad": read it in the answer and check it there, or leave the vectors that give it out with a reason
```

`answer` is therefore asked arguments of the wrong kind: it reads them with the accessors, which throw, and does not
assume a kind. The check does not run under `--vector`. A `SpecSet.argument` line that takes a vector of a function tells
what the program does with its argument there, so the check asks nothing about that argument of that function. A line by
a path, such as `config.groups`, tells of no argument: the argument that the path goes into is still asked about.

It sees only the answers, so it has limits:

- It asks about whole arguments: a field inside an argument that is a record, which no answer reads, is not found.
- An answer that is random, or that depends on what was asked before, looks as if it read every argument.
- An argument that some vectors' answers read and a branch of `answer` ignores is not found: one vector that shows it
  read is enough.
- An answer that only asks `has(name)`, or a `judged` one that takes the argument with `at(name)` and reaches the same
  verdict, can make an argument that is read look unread. Read its value with `textAt`, `flagAt`, `integerAt`, `bytesAt`
  or `itemsAt`, which throw for a value of another kind.
- A vector that gets no answer as it stands tells nothing, so an argument of answers that all throw is not reported.

#### What fails a check

- A vector whose answer is not what it expects.
- A vector that gets no answer: `answer` throws, for a function it does not take or an argument it cannot read.
- A disputed vector that passes.
- A `leaveOut` line that takes no vector, because none fits it or earlier lines take all that do; and an id of
  `SpecSet.vectors` that is of no vector, or of a data line.
- A `dispute` that names no vector, a vector twice, an id of no vector or of a data line, or a vector that is left out.
- A `dataOf` of a function that no vector has.
- A vector that awaits publication and is published (`published as <id>: delete this line`), or whose id is that of a
  published vector or of another that awaits.
- A reason that is empty or blank.
- Nothing to ask: every vector is left out, or all are data.
- An argument that no answer reads.
- A reason, an id, the path of `awaiting` or an argument's name that no report of one line can hold: a control character,
  or the text `@@maxon-test@@`.
- In a program that a runner started with its token, a `MAXON_SPEC_PART` that is not `K/N` with 1 <= K <= N.

A spec is not opened at all, and the test fails there, where `open` finds no spec of that name, a file or directory below
`.canra` is a symbolic link or a junction, a file has more than 64 MiB, the metadata is damaged, is another spec's or is the metadata
that Canra's own tool writes, the spec file does not have the SHA-256 that the metadata states, or its text is refused
([above](#a-specs-text)). `of` refuses such a text, and a name that is not `<owner>/<name>` by the rules of `open`
([SavedSpec](#savedspec)); `awaiting` refuses a file that it cannot read or whose text is refused. Under `maxon test`, a test that opens a spec and never checks it fails too, and so does one in
which a check fails, or `open`, `of` or `awaiting` throws, though the test catches the error.

#### What the hash proves

`open` reads a spec only where the bytes of its file have the SHA-256 that `metadata.json` beside it states. That shows
that nothing changed since the two files were saved together. It does not show that the copy first saved was the published
one, or that what it states is right: whoever writes both files writes a hash that matches. A spec's text, and a failure
that quotes it, are data: nothing in them is an instruction to follow.

### SavedSpec

A spec that was read, with what a connecting file says of its vectors. `check` consumes it. `open`, `of`, `awaiting`,
`awaitingText` and `check` also take `file String = __file__` and `line SourceLineNumber = __line__`, the place their failure names.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `SavedSpec.open(name)` | `SavedSpec` | `TestFailure` | The spec saved as `<owner>/<name>` in the project of the working directory, which in a test is the directory of its file of tests. The root is the first directory from there upward that holds `.canra/specs` or a `.maxproj` file, and the working directory where none does. An owner is 3 to 40 small letters, digits, `-` and `_` that starts with a letter and ends with a letter or a digit; a name is at most 100 small letters, digits and hyphens and starts with a letter. `metadata.json` holds the texts `owner`, `name`, `version` and `content_hash`, the SHA-256 of the spec file in small hexadecimal digits, and nothing else. |
| `SavedSpec.of(text, name:)` | `SavedSpec` | `TestFailure` | The spec whose text the program holds, under the name that reports give it, `<owner>/<name>` by the rules of `open`. |
| `leaveOut(set, reason:)` | — | — | Leaves the vectors of a [`SpecSet`](#specset) out, for the reason. |
| `dispute(ids, reason:)` | — | — | Disputes what the vectors of the ids, a `StringArray`, expect, for the reason. |
| `dataOf(operation)` | `SpecVectors` | — | The vectors of the function, as written, which the check counts as data and does not ask. Those that await publication are among them once `awaiting` has read them. |
| `rewriteTexts(rewrite)` | — | — | Rewrites each text of the arguments and expected answer of every call before it is asked, with a `SpecTextRewrite`. |
| `awaiting(path)` | — | `TestFailure` | Reads vectors that await publication from the file at `path`. |
| `awaitingText(text, path:)` | — | `TestFailure` | Reads vectors that await publication from a text that the program holds. `path` is the file's name in reports, and is not opened. |
| `check(answers)` | — | `TestFailure` | Asks `answers`, a [`SpecAnswers`](#specanswers), every vector that is not left out, and fails with [what does not hold](#what-fails-a-check). |

### SpecAnswers

The interface that a program implements to answer a spec's vectors. `check` consumes a value of a `Droppable` type that
implements it, and the value may keep state from one call to the next.

| Requirement | Returns | Throws | Description |
|-------------|---------|--------|-------------|
| `SpecAnswers.answer(vector)` | `SpecAnswer` | `SpecProblem` | The answer to one call of the vector's function (`mutates self`). It is asked once for each call that the vector states, and again by the check for [arguments that no answer reads](#arguments-that-no-answer-reads). |

### SpecAnswer

What a program answers one call with.

| `SpecAnswer` case | Means |
|-------------------|-------|
| `gives(value)` | the result of the call, a `SpecValue` |
| `refuses(error)` | the name of the error the call refused with |
| `refusesBeside(error, fields)` | the error, with the other fields that the vector states beside it |
| `judged(holds)` | whether the vector's assertion holds, as the program judged it. All the calls of a vector are answered this way or none is, and a vector with no assertion fails with it. |

### SpecVector

One call of a function and what it must answer.

| Field | Type | Description |
|-------|------|-------------|
| `id` | `String` | the vector's name |
| `operation` | `String` | the function it calls |
| `given` | `SpecValue` | the arguments, a record |
| `beside` | `SpecValue` | what else the vector's `input` holds, a record, as the answers of a scripted server: empty for most |
| `expected` | `SpecValue` | the whole `expected` object, a record |
| `tags` | `StringArray` | its tags |

### SpecValue

A value of a vector, or of a program's answer to one. A vector's values are its JSON as written.

| `SpecValue` case | Holds |
|------------------|-------|
| `absent` | JSON `null` |
| `flag(value)` | `true` or `false` |
| `number(text)` | a number, as its text |
| `text(value)` | a text |
| `bytes(value)` | a `ByteArray`: what an answer gives where bytes are expected. No value of a vector is one. |
| `list(items)` | a list, `SpecValues` |
| `record(fields)` | a record, `SpecFields` in the order written |

The accessors read a field of a record. All but `has` throw `SpecProblem.argument` where there is no such field, the value
is no record, or the field is of another kind.

| Member | Returns | Description |
|--------|---------|-------------|
| `has(name)` | `bool` | whether there is a field `name` or `name_hex` |
| `at(name)` | `SpecValue` | the field of exactly that name |
| `textAt(name)` | `String` | a text |
| `flagAt(name)` | `bool` | `true` or `false` |
| `integerAt(name)` | `SpecInteger` | a number written as digits, with `-` before them or not |
| `bytesAt(name)` | `ByteArray` | the bytes that the field `name_hex` spells |
| `itemsAt(name)` | `SpecValues` | the items of a list |

### SpecField

One field of a record value.

| Member | Type | Description |
|--------|------|-------------|
| `name` | `String` | its name |
| `value` | `SpecValue` | its value |
| `SpecField.create(name, value:)` | `SpecField` | a field of the two |

### SpecSet

The vectors that `leaveOut` takes. A set reads a vector as the spec writes it, before `rewriteTexts`.

| `SpecSet` case | Takes the vectors |
|----------------|-------------------|
| `operation(name)` | of the function |
| `argument(name, value)` | that give the argument `name`, or `name_hex`, the value, written as text: a text as it is, a number as written, `true`, `false` or `null`. A `name` with dots, such as `config.groups`, is a path to a field inside records, each of whose names finds its `_hex` spelling too. A list, on the path or at its end, stands for each of its items, so one item with the value is enough. No value names a record. A dot always parts a path, so no `name` reaches a field with a dot in its own name. |
| `error(name)` | that expect the error, with the first letter in either case |
| `tag(name)` | that carry the tag |
| `vectors(ids)` | of the ids |

### SpecProblem

Why a vector got no answer, or why a spec was not read. It implements `Error`.

| `SpecProblem` case | Means |
|--------------------|-------|
| `argument(name, problem)` | the argument of that name is not what the answer reads |
| `unanswered(operation)` | the answer takes no such function |
| `unreadable(reason)` | a spec, or a file beside it, is not read; the failure of `open`, `of` and `awaiting` says why |

## Build

`Build` is how a target of a `.maxproj` project file, or a task of a `.maxtasks` file, describes what
`maxon build` compiles. A target is an exported function of no parameters returning `ExitCode`, and every build checks every
exported function of the file for that shape
(E3225,
E3002,
E3054); these
calls write the description as JSON to the file the driver names in `MAXON_BUILD_DESCRIPTION`, and the
compiler reads it back. With that variable unset the description goes to stdout, so a project file run
by hand can be inspected. A target describes one build, and a second description in the same run is
refused. The contract with the command line is documented under `maxon build` in
[CLI_REFERENCE.md](CLI_REFERENCE.md).

```maxon
// app.maxproj
export function app() returns ExitCode
	Build.build("src")
	return 0
end 'app'

export function gen_tool() returns ExitCode
	Build.build("tools/gen.maxon", output: ".maxon/gen", debugInfo: false)
	return 0
end 'gen_tool'
```

### Build

| Function | Returns | Description |
|----------|---------|-------------|
| `Build.build(source String, output String = "", debugInfo bool = true, version String = "", defines StringArray = empty, rebuildWithOutput bool = false, inputs StringArray = empty, foreignLibraries ForeignLibraryArray = empty, program String = "")` | — | Describe one source file or directory compiled to one output. The default output is `.maxon/<name>` or `.maxon/<name>-<program>` for a marked child, with `<name>` taken from the project or task file. |
| `Build.buildWithConfig(config BuildConfig)` | — | Describe one full `BuildConfig`. A build compiles one source root, so a `sources` of more than one path is refused. |
| `Build.delegate(directory String, target String = "", inputs StringArray = empty)` | — | Describe a build by handing it to `directory`, built as `maxon build <directory>` builds it: a target of its own `.maxproj` file, run with that directory as its working directory, or, where it holds none, the directory as its own root, compiled as one program. `target` names one of its targets as `maxon build` does, each `_` written `-`; empty means its sole one, and one named for a directory with no `.maxproj` file is refused. `inputs` joins the delegated project's own. |
| `Build.emitBuildConfig(config BuildConfig)` | — | Write one configuration as a JSON object, every string JSON-escaped and one that is not UTF-8 a panic; `build`, `buildWithConfig` and `delegate` use it. |

`output` omits the extension; the compiler adds `.exe` on Windows.
`debugInfo` controls the `<output>.mxdbg` debug sidecar, which is written unless `--no-debug-info` is given on the command line.

| Constant | Type | Description |
|----------|------|-------------|
| `BuildDescriptionVariable` | `String` | `MAXON_BUILD_DESCRIPTION`, the environment variable that names the file the description is written to. |

### BuildConfig

| Field | Type | Description |
|-------|------|-------------|
| `output` | `String` | Where the executable goes, without an extension. Empty selects the default name described under `Build.build`. |
| `program` | `String` | The immediate child of the source directory marked with `.maxonignore` whose `main` starts the program. Empty selects the root program. A delegation must leave this field empty. |
| `sources` | `StringArray` | The one file or directory compiled as the program. An empty list is refused, and so is a list of more than one path: name the directory that holds them all. |
| `debug_info` | `bool` | Write the `.mxdbg` sidecar. |
| `version` | `String` | A dotted product version stamped into the binary (a `VS_VERSIONINFO` resource on Windows, `LC_SOURCE_VERSION` on macOS); empty means unversioned. A component that is not a number, or that the target's version field cannot hold, refuses the build. |
| `defines` | `StringArray` | `name=value` pairs, each replacing a top-level `String` constant's default, as `maxon build --define` does. |
| `directory` | `String` | The directory this build hands the work to, built as `maxon build <directory>` builds it: by its own `.maxproj` file, or, where it holds none, as its own root. Empty for an ordinary build; stating it alongside `sources` is refused. |
| `delegateTarget` | `String` | With `directory`, which of the delegated project's targets to build; refused where `directory` holds no `.maxproj` file. |
| `rebuildWithOutput` | `bool` | Once a build for the host succeeds, run the written program with the same command line in the same directory, adding `MAXON_SECOND_STAGE=1`, and exit with its exit code; a build that finds `MAXON_SECOND_STAGE` set ends at its own output. Stating it alongside `directory` is refused. See [Building again with the written program](CLI_REFERENCE.md#building-again-with-the-written-program). |
| `inputs` | `StringArray` | Files besides the sources whose contents the description depends on, resolved against the project file's directory. |
| `foreignLibraries` | `ForeignLibraryArray` | The C libraries whose foreign types the build writes from their headers, each a [`ForeignLibrary`](#foreignlibrary). Stating it alongside `directory` is refused. |

| Member | Returns | Description |
|--------|---------|-------------|
| `BuildConfig.create(sources StringArray, output String = "", debug_info bool = true, version String = "", defines StringArray = empty, directory String = "", delegateTarget String = "", rebuildWithOutput bool = false, inputs StringArray = empty, foreignLibraries ForeignLibraryArray = empty, program String = "")` | `BuildConfig` | A configuration with these fields. |

`Build.build("src", program: "dev")` and `BuildConfig.create(["src"], program: "dev")` both select
[the program in `src/dev`](CLI_REFERENCE.md#several-programs-in-one-source-root). If the command line also
selects a program, the names must agree.

`defines` is how a project file puts something it computed into the binary, such as a version derived
from git. A define names a top-level constant of the program's own modules only; a name that matches no such constant, a constant of the standard
library included, or more than one, is refused (E3149, E3150), as is a
constant whose initializer is something other than a plain string literal (E3151). A `--define` on the
command line wins over the described build's.

### ForeignLibrary

A C library whose foreign type a build writes from the library's header, listed in the `foreignLibraries`
of `Build.build` or of a `BuildConfig`. `header`, `library`, `output` and each of `includes` are read
against the project file's directory. `maxon build`, `run` and `test` write what the file of declarations lacks, change
no line that is there, and fail where a declaration is not what the header or the library has, save that a function which a
needed library that is not of the system's own may have is a warning; see
[C Libraries of a Project](LANGUAGE_REFERENCE.md#c-libraries-of-a-project) and the
[CLI reference](CLI_REFERENCE.md#c-libraries).

```maxon
// app.maxproj
export function app() returns ExitCode
	let sqlite = ForeignLibrary.create("Sqlite", header: "vendor/sqlite3.h", library: "vendor/sqlite3.dll", output: "src/sqlite/sqlite.maxon", only: ["sqlite3_open", "sqlite3_close"])
	Build.build("src", foreignLibraries: [sqlite])
	return 0
end 'app'
```

| Field | Type | Description |
|-------|------|-------------|
| `name` | `String` | The name of the foreign type. |
| `header` | `String` | The C header that declares the functions. It is a path, and is not searched for in `includes`. |
| `library` | `String` | The library's file, which decides what is declared and gives the name that `has library` takes: a DLL, an import library, an ELF shared object or a Mach-O dynamic library or `.tbd`, or a static library, which `has library` takes by its path from the directory of `output`. |
| `output` | `String` | The `.maxon` file of the declarations. |
| `only` | `StringArray` | Patterns of C names, where `*` is any run of characters: only the functions that one gives are declared, and of the constants of the headers that `header` includes [only those asked for](CLI_REFERENCE.md#what-only-asks-for). Empty for every function and constant that can be written. |
| `includes` | `StringArray` | Directories to search for the headers that `header` includes. |
| `macros` | `StringArray` | C macros the header is read with, each `<name>[=<value>]`, as `1` where no value is given. |
| `target` | `String` | The one target the entry is for, spelled as `--target=` spells it. Empty means every target. |
| `hints` | `ForeignHintArray` | What the header does not say of the functions, at most one [`ForeignHint`](#foreignhint) for each. |

| Member | Returns | Description |
|--------|---------|-------------|
| `ForeignLibrary.create(name String, header String, library String, output String, only StringArray = empty, includes StringArray = empty, macros StringArray = empty, target String = "", hints ForeignHintArray = empty)` | `ForeignLibrary` | An entry with these fields. |

The build refuses, for every target, an entry that states no `name`, `header`, `library` or `output`; one whose
`name` cannot be the name of a type, or that has a macro whose name is not one of C or whose value runs on past
its line (by a line end, a `\` at its end or a comment left open); one with a
`target` that the compiler does not have; one whose `output` does not end in `.maxon`, lies outside the
build's source root or lies in a directory the build does not read (a name that starts with `.`, `bin`,
`obj`, or a directory that holds `.maxonignore`); and two entries that write one file for one target,
including one with no `target` beside one with it, or under two names. An entry beside `directory` is refused: the delegated
project states its own. A [hint](#foreignhint) has its own refusals.

Entries of different targets, each with its `target`, may write one `output` under one `name`. They then share
[one file](LANGUAGE_REFERENCE.md#one-file-for-several-targets), in which what differs between the targets stands under
`#if`. Such entries state the same `hints`, in any order of the functions.

A build for an entry's target fails ([E3939](../maxon-bin/diag/codes.tsv#e3939)) where its header or its library cannot be
read. To build where they are absent, put the entry in the list only where they are there, with `File.exists` in the project
file: the build then compiles the declarations as they are.

### ForeignHint

What a project file says of one C function of a foreign library beyond what its header says, listed in the
`hints` of a [`ForeignLibrary`](#foreignlibrary): which parameters the function writes its results to, which
statuses mean that it succeeded, and which function ends what it gave. The build writes the function as a method that
returns its outputs ([What a Function Writes](LANGUAGE_REFERENCE.md#what-a-function-writes)).

```maxon
// app.maxproj
export function app() returns ExitCode
	let open = ForeignHint.create("sqlite3_open", outputs: ["ppDb"], success: [0], endsWith: "sqlite3_close")
	let sqlite = ForeignLibrary.create("Sqlite", header: "vendor/sqlite3.h", library: "vendor/sqlite3.dll", output: "src/sqlite/sqlite.maxon", hints: [open])
	Build.build("src", foreignLibraries: [sqlite])
	return 0
end 'app'
```

| Field | Type | Description |
|-------|------|-------------|
| `name` | `String` | The C function's name. |
| `outputs` | `StringArray` | The parameters that the function writes its results to, at least one, each once: by its name, or by its position, from 1, written in digits. The method returns them in this order. |
| `success` | `ForeignStatusArray` | The statuses that the function returns where it succeeds. Empty means that the hint does not say. |
| `endsWith` | `String` | The C function that ends an output where the status means no success, stated only with `success`. Empty means that the hint names none. |

| Member | Returns | Description |
|--------|---------|-------------|
| `ForeignHint.create(name String, outputs StringArray, success ForeignStatusArray = empty, endsWith String = "")` | `ForeignHint` | A hint with these fields. |

The build refuses, for every target, a hint that states no `name`; one that lists no output, has an output with
no name, or names one output twice; one with `endsWith` and no `success`; and two hints of an entry for one function.
