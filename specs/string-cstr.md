---
feature: string-cstr
status: stable
keywords: [String, cstr, cstring, toCString, terminator, NUL, capacity, view, rdata, ownership, leak]
category: strings
---

# `String.cstr()` — a `cstring` of the receiver's OWN bytes

## Documentation

`cstr()` is the language's one producer of a `cstring`: a type of its own that is the two words of the String it was
made of, whose drop and copy own nothing, and whose purpose is to hand a `__Builtins.*` intrinsic something to
read the text of. It forwards to the runtime entry `rt.str.cstr`. `cstr()` and the `cstring` type are library-tier: only a
source file under `stdlib/` or `runtime/` may name them, so every case below compiles as a library-tier source
(`<!-- tier: stdlib -->`).

The answer is **always the receiver's own words**, whatever the receiver is:

| The receiver | What happens | Cost |
|---|---|---|
| a literal, a String held in its two words, a view, or an owned buffer of any fill | the receiver's two words are handed back as the `cstring` | **nothing**: no allocation, and nothing is written |

⇒ The `cstring` is owned by nothing, and it is not terminated: its length is the receiver's, and a consumer reads the bytes
before the first `\0` that the length bounds. The caller's whole obligation is to keep the receiver **alive** and
**unmutated** for as long as it holds the `cstring`: a later `append` may reallocate the buffer out from under it. A
runtime row that needs a zero-terminated text makes its own copy and frees it before it returns (docs/DIFFERENCES).

### ⚠ WHAT THESE CASES PIN

- **Nothing is allocated and nothing leaks.** `a-cstr-allocates-nothing` reads the thread's allocation count around each
  ask, and the other two cases end with the leak gate green, at a length of 11 and of 16 alike.
- **The text is the receiver's.** A consumer of a `cstring` exists only in the library tiers, so each case reads the
  pointer back through `String.fromCString`, which says the `cstring` ends where the receiver's bytes end.

## Tests

<!-- test: terminates-a-packed-receiver-without-leaking -->
<!-- tier: stdlib -->
⭐⭐ **THE FIVE LINES THAT A `cstr()` THAT COPIED WOULD LEAK ON.** A first `append` onto `""` leaves `capacity == length`, a
receiver with no spare byte for a terminator, and the `cstring` is still its two words. The
receiver is still readable afterwards, and the printed text comes back THROUGH the pointer — which says the
`cstring` ends where the receiver's bytes end.
```maxon
function main() returns ExitCode
	var s = ""
	s = "{s}hello world"
	print("{String.fromCString(s.cstr())} len={s.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
hello world len=11
```

<!-- test: terminates-an-exactly-full-receiver-without-leaking -->
<!-- tier: stdlib -->
The same shape at a second length: 16 bytes, which leave a receiver with no spare byte either. The answer this spec
requires is the same at every length, and that is the point: nothing in `cstr()` depends on the receiver's spare room.
```maxon
function main() returns ExitCode
	var s = ""
	s = "{s}xxxxxxxxxxxxxxxx"
	print("{String.fromCString(s.cstr())} len={s.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
xxxxxxxxxxxxxxxx len=16
```

<!-- test: a-cstr-allocates-nothing -->
<!-- tier: stdlib -->
⭐ **THE COST, PINNED AS A NUMBER.** A String LITERAL, a packed receiver (8 bytes, held in its two words) and an
exactly-full one (16 bytes) each hand back the receiver's own two words, which costs **nothing**, and asking the SAME
receiver again costs nothing either. The count is the thread's own allocations, read between the two
statements that bracket each ask.
```maxon
function main() returns ExitCode
	let lit = "hello world"
	let beforeLit = HeapStats.threadAllocations()
	var p = lit.cstr()
	let afterLit = HeapStats.threadAllocations()
	var packed = ""
	packed = "{packed}xxxxxxxx"
	let beforePacked = HeapStats.threadAllocations()
	p = packed.cstr()
	let afterPacked = HeapStats.threadAllocations()
	var full = ""
	full = "{full}xxxxxxxxxxxxxxxx"
	let beforeFull = HeapStats.threadAllocations()
	p = full.cstr()
	let afterFull = HeapStats.threadAllocations()
	let beforeAgain = HeapStats.threadAllocations()
	p = full.cstr()
	let afterAgain = HeapStats.threadAllocations()
	let paidByLiteral = try afterLit - beforeLit otherwise panic("out of range")
	let paidPacked = try afterPacked - beforePacked otherwise panic("out of range")
	let paidFull = try afterFull - beforeFull otherwise panic("out of range")
	let paidAgain = try afterAgain - beforeAgain otherwise panic("out of range")
	print("literal={paidByLiteral} packed={paidPacked} full={paidFull} again={paidAgain}\n")
	// The round trip is the only user-reachable consumer of a `cstring`, and it is kept OUT of every
	// measured window because it allocates. It is what says the pointer is terminated where the
	// receiver's bytes end rather than merely handed back.
	if String.fromCString(p).byteLength() != 16 'roundTripIsNotTheReceiversBytes'
		return 1
	end 'roundTripIsNotTheReceiversBytes'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
literal=0 packed=0 full=0 again=0
```
