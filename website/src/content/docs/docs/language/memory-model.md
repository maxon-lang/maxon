---
title: Memory Model
description: "Reference counting, read-only values, moves and sharing, threads, raw memory, stacks, cloning, heap statistics, and code generation."
sidebar:
  order: 16
---

## Memory Model

Maxon has no garbage collector and no manual `free`. A value is freed when its owner ends: a local at the end of its
scope, a field with its record, an element with its collection. Because each value has one owner, ordinary values need
no reference count. The values with a count of owners are frozen values, a service's record and function values, each
stepped by one atomic add.

`let` means the name is never rebound **and** the value is never changed through it; `var` allows both (see
[`let` Is a Read-Only Place](/docs/language/ownership-and-borrowing/#let-is-a-read-only-place)).

### Safety Guarantees

| Hazard | What Maxon does |
|--------|-----------------|
| Use after free, double free | One owner per value; a borrow cannot outlive what it borrows (**E3900**, **E3927**) |
| Use after move | Compile error (**E3102**) |
| Iterator invalidation | A loop or a lend holds its source; changing it meanwhile is **E3186** |
| Aliased writes, data races | No two names reach one place (**E3186**); mutable state shared by threads lives in a service |
| Out-of-range access | A compile error unless the range analysis proves the index inside, or a `try` handles the failure |
| Integer overflow, division by zero | A compile error unless proved impossible or handled with `try` (**E3057**); signed arithmetic never wraps |
| Raw memory | Reachable only from the library tier (**E3185**) |
| Forged values | No integer-to-enum or integer-to-union cast (**E3009**) |
| Null | There is none: every variable, field and element holds a value |
| Uninitialized memory | A field must be given in its struct literal (**E3086**), and a variable assigned before it is read (**E3902**) |
| Writing through read-only data | Compile error (**E2013**, **E3197**) |
| Forgotten cleanup | A value with a destructor must be ended or moved on (**E3919**) |
| Stack overflow | A guard page on every stack; the program stops with `panic: stack overflow` |

### Values and Records

- **Scalars** (integers, floats, `bool`, payload-free enums) are plain values, copied wherever they go.
- **A `String`** is two words: its bytes' address and its length with a few flag bits; a string of up to 15 bytes
  holds its bytes in the two words. A literal's bytes lie in the executable, an owned string's in a heap buffer of its
  own, and a view's in another string's.
- **A record of words**, whose every field is a scalar or such a record and which has no destructor, is held in place:
  as a local, a parameter, a result, a field or an array element it allocates nothing.
- **Other records, collections and unions held in a box** live in a heap box that their one owner frees. A union
  held as one word ([Representation](/docs/language/enums-unions/#representation)) has no box of its own: its owner frees the payload it holds.
- **An array a function only reads and writes**, and lends no further than calls that leave it where it is, lives in
  the function's frame and allocates nothing.

Where a value lies is the compiler's choice; there is no attribute that forces it (maxon's `@heap` is not taken).

### Scope Cleanup

When an owner ends, the value it owns is dropped with everything it owns: a collection drops each element, a record
each field. A value moved on (returned, stored, consumed) is not dropped by the place it left, and a field moved out
of a local is skipped by the local's drop.

```maxon
typealias TokenId = int(0 to 1000)

type Token
	export let id as TokenId

	static function create(id TokenId) returns Token
		return Token{id: id}
	end 'create'
end 'Token'

typealias TokenArray = Array with Token

function countTokens() returns Count
	var tokens = TokenArray.create(0)
	tokens.push(Token.create(1))
	tokens.push(Token.create(2))
	return tokens.count() // tokens, then both tokens it holds, are dropped here
end 'countTokens'
```

A type may contain itself whenever a value of it can exist ([Recursive Types](/docs/language/composite-types/#recursive-types)). A value has one
owner, so no cycle of owners can be built and every value is freed.

### Raw Memory and the Library Tier

Raw memory is reached only through `__Builtins` and the raw buffer types (`__ManagedMemory`, its cursor, and the raw
handle types such as `__ManagedFile`), which only source files in the `stdlib/`, `runtime/` or `maxon-bin/` found above the
running compiler may name. Anywhere else, a copy of those directories compiled by another compiler included,
they are **E3185**, and the message names the safe API that replaces the member, where there is one (`Process.id()` for
`__Builtins.currentProcessId`). `__Raw`, the runtime's machine-level floor, is reachable only from `runtime/`
(**E3152**).

Programs use the safe library types built on them: `Array`, `File`, `Directory`, the sockets, `Process`,
`Scheduler`, `Clock`, `Console`, `Math` and `HeapStats`.

A plain enum value comes from `Enum.fromRawValue(raw)`, which throws `noSuchRawValue` for a value no case carries,
and a union value from its case constructor; a cast from an integer is **E3009**. A value that may be absent is a
union with an absent case, such as the library's `Option`.

### Stacks

Each green thread takes a stack from a pool when it first runs: a 256 MB reserve that the system commits a page at a
time, with a guard page below it. Stacks never move, since a borrow may be an address in a frame. The main thread's
stack has the same size. Running past a stack's end stops the program with `panic: stack overflow`.

### Returning Memory to the Operating System

Freeing a value returns its slot to the allocator, not to the operating system, so the next allocation of that size
reuses it. `HeapStats.scavenge()` gives the slots the thread freed to every thread's use and its kept runs of large values back to the page heap, and decommits the
groups of free pages (the system's page, at least 16 KB) that were already free at the previous release pass, and returns the bytes decommitted. The first call after a burst of frees
therefore returns little; a caller that wants memory back after a burst calls it twice.

```maxon
function main() returns ExitCode
	// after a burst has been allocated and released
	_ = HeapStats.scavenge() // kept runs go back to the page heap
	let released = HeapStats.scavenge() // pages still free are decommitted
	print("{released}\n")
	return 0
end 'main'
```

Only the physical backing goes back; the address space stays reserved.

### Heap Statistics

`HeapStats` (module `heap`) reads what the heap counts: the allocations made, freed and live and their bytes, for the
calling green thread (`HeapStats.thread()`, `threadAllocations()`, `threadFrees()`, `threadBytes()`) and for the process
(`HeapStats.process()` and the like). A reading of the thread or the process is a `HeapActivity` with `allocations`,
`frees` and `bytes`. The runtime's own records are not counted, and neither are the records and arrays the compiler
keeps in place, so allocation counts are not something a program may rely on across compilers. Within one compiler they
are a function of the program's requests: a buffer that grows counts one allocation of its new size and one free of the
box it leaves, whether the heap grows it in place or moves it.

maxon's slab and census figures (`slab()`, `census(mode)`) have no counterpart.

### Leaks

A value has one owner and is dropped with it, so ordinary code does not leak. A program built with
`--count-allocations` (for development; `maxon test` and the corpus use it) checks when `main` returns that no heap box
is still live; if one is, it writes `leaked allocations: N` to standard error, then a line for each heap with the figures its count is made of,
and exits with **99** in place of `main`'s exit code. Such a program also exits with 99 when `main` returns leaving a green thread or a service's work live, once each green thread
that runs or is in a blocking call has finished or parked; while a blocking call lasts, events and timers still wake the others. A
message still queued as `main` returns never starts, and the program exits with 99. A
panic or a trap exits at once and skips the check.

## Code Generation

### Native Backend

- Maxon has its own code generator: no LLVM, no external assembler and no linker step.
- It writes each target's executable format directly, producing a standalone executable.
- The supported targets are listed under `--target` in the [CLI reference](/docs/cli/).

### Optimizations

The compiler's optimization passes include:

- constant folding and simplification of constant operands
- inlining of small functions and of functions called once
- common subexpression elimination and loop-invariant code motion
- loop unswitching and jump threading
- value-range analysis, which removes range and bounds checks that provably cannot fail
- strength reduction of division and `mod` by constants
- stack promotion of records that do not escape
- dead function and dead global elimination
- hot/cold code layout and jump tables for `match`
- register allocation

Optimizations never change a program's behaviour, including its panics and range checks.

### Runtime Library

- The runtime — memory management, the scheduler, string and arithmetic helpers — is written in Maxon and
  compiled into each program.
- There is no C runtime dependency and nothing to ship beside the executable.
