---
feature: raw-bit-patterns
status: stable
keywords: [bits, typealias, range-check, cast, unsigned, pattern, quantity]
category: types
---
# `bits(n)` — a raw bit pattern, and what separates it from a quantity

## Documentation

`typealias Hash = bits(64)` declares a **PATTERN**: a value is nothing but its bits, so every value
`n` bits can hold is one of its values. `typealias Count = int(0 to u64.max)` declares a **QUANTITY**
that happens to order unsigned. The two are the same VALUE SET and the same eight bytes, and they
differ in exactly one thing — **what a door does with a value that arrived from a SIGNED domain.**

- A quantity's door **refuses** it. A negative is not a quantity, whatever its bits would be read as,
  so `opaque(-1) as Count` fails (a cast that can fail needs a `try`) rather than becoming 18446744073709551615.
- A pattern's door **admits** it, because at 64 bits there is nothing to test. An address, a hash, a
  mask and a wrapped relocation displacement all legitimately set bit 63.

⭐ **THAT IS THE WHOLE REASON `bits(n)` EXISTS.** Without it, one spelling would mean both things and the
unguarded reading would win, so a quantity typed `int(0 to u64.max)` would silently absorb an underflow. The
two spellings are separate and each says which it is.

### The legal widths are 1, 2, 4, 8, 16, 32 and 64 — and they are not an arbitrary list

They are exactly the widths a slot or a sub-byte field can hold: 8/16/32/64 are the 1/2/4/8-byte
slots, and 1/2/4 are the widths that DIVIDE a byte. A width outside that set is **E3148**. An array of a
pattern holds one byte to an element when its values fit a byte (widths 1 to 8) and a word otherwise;
it is not packed narrower than a byte.

### `bits` is an ordinary identifier, not a keyword

The lexer is untouched — `bits` and `word` stay usable as variable names throughout a corpus. What
makes a declaration a raw pattern is the name followed by `(`, so a nominal `typealias X = bits` is
read as a name and refused as one.

### ⚠ The cast that is deliberately silent

`bits(64) as Integer` reinterprets: a bit-63 pattern READS as a negative number and nothing fails.
This is a decision, not a gap — the bits do not move, every 64-bit pattern is a legal signed number,
and a check would have nothing to reject. A quantity is different: `Count as Integer` is a checked cast, for
a value above `i64.max` is not an `Integer`, so it needs a `try` (`E3057`). Both are pinned below so the
decision is on the record.

## Tests

<!-- test: a-whole-word-pattern-cast-to-a-signed-alias-reinterprets -->
### `bits(64) as Integer` keeps the pattern and reads negative
The deliberate reinterpretation. `u64.max` and `-1` are one 64-bit pattern; naming it under a signed
alias changes what it is CALLED and not one bit of what it IS.
⚠ The claim is asked as a COMPARISON rather than as a printed digit string on purpose: how a value is
SPELLED is `string-interpolation.md`'s subject, and this case is about what the bits are.
```maxon
typealias Word = bits(64)

typealias Integer = int(i64.min to i64.max)

function opaque(n Integer) returns Integer
	return n
end 'opaque'

function main() returns ExitCode
	let w = u64.max as Word
	let minusOne = try opaque(0) - 1 otherwise panic("out of range")
	return 7 if (w as Integer) == minusOne else 1
end 'main'
```
```exitcode
7
```

<!-- test: error.an-unsigned-quantity-cast-to-a-signed-alias-is-refused-unless-it-fits -->
### `int(0 to u64.max) as Integer` is a checked cast
A quantity is not a pattern: `Integer` does not hold every value of `Count` (those above `i64.max`), so the cast may fail and needs a `try` (`E3057`), where `bits(64) as Integer` above reinterprets.
```maxon
typealias Count = int(0 to u64.max)

typealias Integer = int(i64.min to i64.max)

function opaque(n Integer) returns Integer
	return n
end 'opaque'

function main() returns ExitCode
	let c = u64.max as Count
	let minusOne = try opaque(0) - 1 otherwise panic("out of range")
	return 7 if (c as Integer) == minusOne else 1
end 'main'
```
```maxoncstderr
error E3057: <fragment>:13:17: the value may not fit Integer (-9223372036854775808 to 9223372036854775807); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: a-whole-word-pattern-reaches-an-unsigned-quantity-unguarded -->
### `bits(64) as int(0 to u64.max)` is free
Pattern → quantity crosses no signed domain and no width, so the quantity's door has nothing to test
even though it is a guarded door in general.
```maxon
typealias Word = bits(64)

typealias Count = int(0 to u64.max)

function main() returns ExitCode
	let w = u64.max as Word
	print("{w as Count}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
18446744073709551615
```

<!-- test: a-signed-negative-reaches-a-whole-word-pattern-unguarded -->
### `Integer as bits(64)` is free, and keeps the pattern
The direction that separates a pattern from a quantity most sharply: the SAME `-1` this file's next
case fails on is admitted here, because every pattern is one of `bits(64)`'s values.
```maxon
typealias Word = bits(64)

typealias Integer = int(i64.min to i64.max)

function opaque(n Integer) returns Integer
	return n
end 'opaque'

function main() returns ExitCode
	let laundered = try opaque(0) - 1 otherwise panic("out of range")
	let extreme = u64.max as Word
	return 7 if (laundered as Word) == extreme else 1
end 'main'
```
```exitcode
7
```

<!-- test: a-signed-negative-into-an-unsigned-quantity-fails -->
### ⭐ THE THESIS — a signed negative into an unsigned QUANTITY fails
The same value, the same value set, the same eight bytes as the case above, and the opposite verdict — because `Count` says it holds a QUANTITY. `opaque` launders the `-1` past the compile-time refusal so the cast is what answers: it fails into its `otherwise`.
```maxon
typealias Count = int(0 to u64.max)

typealias Integer = int(i64.min to i64.max)

function opaque(n Integer) returns Integer
	return n
end 'opaque'

function main() returns ExitCode
	let c = try opaque(-1) as Count otherwise 'refused'
		print("refused\n")
		return 0
	end 'refused'
	print("{c}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
refused
```

<!-- test: a-narrow-pattern-widens-with-no-check -->
### `bits(32) as bits(64)` is a widening
```maxon
typealias Half = bits(32)

typealias Word = bits(64)

function seed() returns Half
	return 0xDEADBEEF
end 'seed'

function main() returns ExitCode
	let h = seed()
	print("{h as Word}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3735928559
```

<!-- test: a-whole-word-pattern-narrowed-to-32-bits-fails -->
### `bits(64) as bits(32)` fails — the WIDTH is the door
Truncation is never implicit. A caller who wants the low 32 bits writes the mask.
⚠ The pattern is laundered through `opaque` so the value arrives at RUN TIME: a folded one is refused
before the program runs, which is a different rule (E3005) reported by a different case.
```maxon
typealias Word = bits(64)

typealias Half = bits(32)

typealias Integer = int(i64.min to i64.max)

function opaque(n Integer) returns Integer
	return n
end 'opaque'

function main() returns ExitCode
	let minusOne = try opaque(0) - 1 otherwise panic("out of range")
	let w = minusOne as Word
	let h = try w as Half otherwise 'refused'
		print("refused\n")
		return 0
	end 'refused'
	print("{h}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
refused
```

<!-- test: a-signed-negative-into-a-narrow-pattern-fails -->
### `Integer as bits(32)` fails — `-1` does not fit 32 bits
A pattern narrower than a word is checked like any other narrow range, so the freedom of `bits(64)` is a property of the WIDTH and not of the spelling.
```maxon
typealias Half = bits(32)

typealias Integer = int(i64.min to i64.max)

function opaque(n Integer) returns Integer
	return n
end 'opaque'

function main() returns ExitCode
	let h = try opaque(-1) as Half otherwise 'refused'
		print("refused\n")
		return 0
	end 'refused'
	print("{h}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
refused
```

<!-- test: a-whole-word-pattern-into-a-signed-nonnegative-alias-fails -->
### `bits(64)` into a range that stops at `i64.max` fails on bit 63
The control that a pattern is not waved into every target: `Small` genuinely excludes the value, and the ordinary containment check is what refuses it.
```maxon
typealias Word = bits(64)

typealias Small = int(0 to i64.max)

typealias Integer = int(i64.min to i64.max)

function opaque(n Integer) returns Integer
	return n
end 'opaque'

function main() returns ExitCode
	let minusOne = try opaque(0) - 1 otherwise panic("out of range")
	let w = minusOne as Word
	let s = try w as Small otherwise 'refused'
		print("refused\n")
		return 0
	end 'refused'
	print("{s}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
refused
```

<!-- test: an-unsigned-quantity-parameter-admits-an-unsigned-bit-63-value -->
### An unsigned QUANTITY carries a bit-63 value through a door
`Count`'s declared value set reaches `u64.max`, and `u64.max as Count` is accepted, because a written
`u64.max` carries no sign. A door cannot tell a laundered negative from a value above `i64.max` by
its 64 bits, so it decides by the value's STATIC type instead: a source whose type is signed is
checked for a negative, and a source whose type is already unsigned — `Count` itself here — is
admitted with nothing to test. A parameter's check therefore stands at the CALL, where the argument's
type is known, and not at the callee's entry.
```maxon
typealias Count = int(0 to u64.max)

function take(c Count) returns Count
	return c
end 'take'

function main() returns ExitCode
	let extreme = u64.max as Count
	print("{take(extreme)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
18446744073709551615
```

<!-- test: error.a-written-negative-into-a-pattern-is-refused -->
### A WRITTEN `-1` is still E3005, even where the pattern would hold it
The compile-time rule is about what the author wrote, not about what the bits would do: a declared
lower bound of 0 refuses a negative literal. `u64.max` and `0xFFFFFFFFFFFFFFFF` are how the same
pattern is spelled without writing a sign, and both are admitted.
⚠ The message names the alias's OWN spelling: `bits(64)`, not the `int(0 to 18446744073709551615)`
its stored bounds render as — a declaration the program does not contain.
```maxon
typealias Word = bits(64)

function main() returns ExitCode
	let w = -1 as Word
	print("{w}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/raw-bit-patterns/error.a-written-negative-into-a-pattern-is-refused.maxon:5:13: Value -1 is outside the range of 'Word' (bits(64))
```

<!-- test: error.an-illegal-width-is-refused -->
### E3148 — a width the language does not have
```maxon
typealias Odd = bits(5)

function main() returns ExitCode
	let x = 1 as Odd
	print("{x}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3148: specs/raw-bit-patterns/error.an-illegal-width-is-refused.maxon:2:22: 'bits(5)' is not a legal width: bits(n) takes 1, 2, 4, 8, 16, 32 or 64 — the widths a slot or a sub-byte packed field can hold
```

<!-- test: error.a-zero-width-is-refused -->
### E3148 — `bits(0)` holds no values at all
```maxon
typealias Nothing = bits(0)

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3148: specs/raw-bit-patterns/error.a-zero-width-is-refused.maxon:2:26: 'bits(0)' is not a legal width: bits(n) takes 1, 2, 4, 8, 16, 32 or 64 — the widths a slot or a sub-byte packed field can hold
```

<!-- test: error.a-width-past-the-machine-word-is-refused -->
### E3148 — `bits(128)` is wider than any slot
```maxon
typealias Huge = bits(128)

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3148: specs/raw-bit-patterns/error.a-width-past-the-machine-word-is-refused.maxon:2:23: 'bits(128)' is not a legal width: bits(n) takes 1, 2, 4, 8, 16, 32 or 64 — the widths a slot or a sub-byte packed field can hold
```

<!-- test: error.bare-bits-is-not-a-type -->
### `bits` alone denotes nothing
The half of "an ordinary identifier, not a keyword" that has to be pinned: without a width there is
no declaration here, so the name reaches the ordinary unknown-type path.
```maxon
function main() returns ExitCode
	let x = 1 as bits
	print("{x}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3011: specs/raw-bit-patterns/error.bare-bits-is-not-a-type.maxon:3:12: Unknown type 'bits'
```

<!-- test: a-cast-to-a-values-own-pattern-alias-is-accepted -->
### A cast to a value's own pattern alias is accepted
The compiler checks only the rules the generated code depends on, so a cast to the type the value already has (`E3010`) is accepted, for a pattern as for any alias.
```maxon
typealias Word = bits(64)

function main() returns ExitCode
	let w = 1 as Word
	print("{w as Word}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: a-width-up-to-eight-takes-a-byte-and-a-wider-one-a-word -->
<!-- tier: stdlib -->
### Storage follows the value set — one byte up to 8 bits, a word above
`bits(n)` adds no storage rule of its own: it lands where a ranged `int` of the same value set does. An element whose values fit a byte takes one byte (widths 1 to 8) and every other element takes a word (16, 32 and 64); no element is packed narrower than a byte, so `elementSize()` is never negative.
```maxon
typealias W64 = bits(64)

typealias W32 = bits(32)

typealias W16 = bits(16)

typealias W8 = bits(8)

typealias W4 = bits(4)

typealias W2 = bits(2)

typealias W1 = bits(1)

typealias A64 = Array with W64

typealias A32 = Array with W32

typealias A16 = Array with W16

typealias A8 = Array with W8

typealias A4 = Array with W4

typealias A2 = Array with W2

typealias A1 = Array with W1

function main() returns ExitCode
	let a64 = A64.create(0)
	let a32 = A32.create(0)
	let a16 = A16.create(0)
	let a8 = A8.create(0)
	let a4 = A4.create(0)
	let a2 = A2.create(0)
	let a1 = A1.create(0)
	print("{a64.managed.elementSize()} {a32.managed.elementSize()} {a16.managed.elementSize()} {a8.managed.elementSize()}\n")
	print("{a4.managed.elementSize()} {a2.managed.elementSize()} {a1.managed.elementSize()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
8 8 8 1
1 1 1
```

<!-- test: a-pattern-and-the-range-with-its-value-set-share-a-slot -->
<!-- tier: stdlib -->
### `bits(4)` and `int(0 to 15)` are one slot
The control for the case above: the layout is asked about the VALUE SET, so the two spellings cannot drift apart. What separates them is the door, and nothing else.
```maxon
typealias W4 = bits(4)

typealias N15 = int(0 to 15)

typealias A4 = Array with W4

typealias A15 = Array with N15

function main() returns ExitCode
	let a = A4.create(0)
	let b = A15.create(0)
	print("{a.managed.elementSize()} {b.managed.elementSize()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 1
```

<!-- test: a-compiler-minted-machine-word-reaches-an-unsigned-quantity-unguarded -->
### A word the COMPILER minted crosses the same door as one the SOURCE named
`bits(64) as int(0 to u64.max)` is free, and the case above pins it for a word a program declared. This
case asks it of the other kind of word: one no source line gave a type to, minted by the compiler as the
result of a `__Raw` machine-word operation. Pattern → quantity crosses no signed domain and no width
whichever end minted the value, so the quantity's door has nothing to test in either case.

`__Raw` may only be spelled inside a runtime-tier file, so the probe is staged as one; `main` is an
ordinary program and does not call it. Nothing reaches `probeLoadedCount`, so the case measures that the
program COMPILES: that the cast is accepted at all.
```maxon
// --- runtime-file: Probe.maxon
typealias ProbeCount = int(0 to u64.max)

let ProbeScratchBytes = 8

function probeLoadedCount() returns ProbeCount
	let addr = __Raw.frameBuffer(ProbeScratchBytes)
	__Raw.storeWord(addr, offset: 0, value: 7)
	return __Raw.loadWord(addr, offset: 0) as ProbeCount
end 'probeLoadedCount'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-word-sourced-value-is-free-at-a-return-door-and-at-a-binding -->
### The `bits(64)`-SOURCED route, one door at a time — the two that are FREE
`bits(64) as int(0 to u64.max)` is free, so a value that arrived through a `Word` reaches a `Count`
RETURN and a `Count` BINDING with nothing to test, bit 63 set and all. Both doors read the pattern the
`Word` already held and print it as the unsigned quantity it now denotes. The case below is the same
value at the remaining door.
```maxon
typealias Word = bits(64)

typealias Count = int(0 to u64.max)

typealias Integer = int(i64.min to i64.max)

function opaque(n Integer) returns Integer
	return n
end 'opaque'

function throughReturn(n Integer) returns Count
	let pattern = n as Word
	return pattern as Count
end 'throughReturn'

function throughBinding(n Integer) returns Count
	let pattern = n as Word
	let c = pattern as Count
	return c
end 'throughBinding'

function main() returns ExitCode
	let laundered = try opaque(0) - 3 otherwise panic("out of range")
	print("{throughReturn(laundered)}\n")
	print("{throughBinding(laundered)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
18446744073709551613
18446744073709551613
```

<!-- test: a-word-sourced-value-is-free-at-an-unsigned-quantity-parameter -->
### …and the ARGUMENT door is free too
The same route at a parameter. The argument's static type is `Count`, which is unsigned, so the call
has no sign to test and the value arrives as the quantity 18446744073709551613.
```maxon
typealias Word = bits(64)

typealias Count = int(0 to u64.max)

typealias Integer = int(i64.min to i64.max)

function opaque(n Integer) returns Integer
	return n
end 'opaque'

function show(c Count) returns Count
	return c
end 'show'

function main() returns ExitCode
	let laundered = try opaque(0) - 3 otherwise panic("out of range")
	let pattern = laundered as Word
	print("{show(pattern as Count)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
18446744073709551613
```

<!-- test: a-full-unsigned-quantity-parameter-admits-u64-max -->
### An unsigned source reaches an unsigned-quantity PARAMETER with nothing to test
```maxon
typealias WidePid = int(0 to u64.max)

function show(p WidePid) returns WidePid
	return p
end 'show'

function main() returns ExitCode
	print("{show(u64.max as WidePid)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
18446744073709551615
```

<!-- test: a-full-unsigned-quantity-return-admits-a-shifted-top-bit -->
### An unsigned shift result reaches an unsigned-quantity RETURN with nothing to test
```maxon
typealias Count = int(0 to u64.max)

function topBit(one Count) returns Count
	return try one shl 63 otherwise panic("out of range")
end 'topBit'

function main() returns ExitCode
	print("{topBit(1)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9223372036854775808
```

<!-- test: a-full-unsigned-quantity-store-admits-a-shifted-top-bit -->
### An unsigned shift result reaches an unsigned-quantity FIELD with nothing to test
```maxon
typealias Count = int(0 to u64.max)

type Tally
	export var total as Count

	static function create(one Count) returns Tally
		var t = Self{total: try one shl 62 otherwise panic("out of range")}
		t.total = try one shl 63 otherwise panic("out of range")
		return t
	end 'create'
end 'Tally'

function main() returns ExitCode
	print("{Tally.create(1).total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9223372036854775808
```

<!-- test: a-dynamic-shift-count-carries-an-unsigned-quantity-into-bit-63 -->
### A shift by a count the compiler cannot fold still lands an unsigned quantity in bit 63
The count is a parameter, so the shift is one `shl.u` that fails where the count leaves the type — and the result's domain
is the LEFT operand's, which the count cannot change.
```maxon
typealias Word = int(0 to u64.max)

function shifted(value Word, by Word) returns Word
	return try value shl by otherwise panic("out of range")
end 'shifted'

function main() returns ExitCode
	print("{shifted(0xAB, by: 56):x}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
ab00000000000000
```

<!-- test: a-product-and-an-or-reach-the-same-bit-63-unsigned-value -->
### A product and an `or` reach the same bit-63 value with nothing to test
The two controls for the shift above: the identical pattern, produced by two other operations closed
over the unsigned domain.
```maxon
typealias Word = int(0 to u64.max)

function multiplied(value Word, by Word) returns Word
	return try value * by otherwise panic("out of range")
end 'multiplied'

function orred(low Word, high Word) returns Word
	return low or high
end 'orred'

function main() returns ExitCode
	print("{multiplied(0xAB, by: 0x100000000000000):x}\n")
	print("{orred(1, high: 0x8000000000000000):x}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
ab00000000000000
8000000000000001
```

<!-- test: an-accumulation-in-a-loop-carries-a-bit-63-unsigned-value -->
### An accumulation inside a loop carries a bit-63 unsigned value out of it
```maxon
typealias Word = int(0 to u64.max)

typealias Lap = int(0 to 8)

function looped(seed Word, high Word, laps Lap) returns Word
	var word = seed
	for _ in 0 upto laps 'eachLap'
		word = word or high
	end 'eachLap'
	return word
end 'looped'

function main() returns ExitCode
	print("{looped(1, high: 0x8000000000000000, laps: 2):x}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
8000000000000001
```

<!-- test: bytes-assembled-in-a-loop-fill-an-unsigned-quantity-word -->
### Bytes assembled in a loop fill an unsigned-quantity word, top byte included
The shape any code building a machine word out of bytes has: a loop-carried accumulator, a shift by a
computed count, and a last byte at or above 0x80.
```maxon
typealias Word = int(0 to u64.max)

function packed(bytes ByteArray) returns Word
	var word = 0 as Word
	for (iter, value) in bytes.enumerated() 'eachByte'
		word = word or (try (value as Word) shl ((iter as Word) * 8) otherwise panic("out of range"))
	end 'eachByte'
	return word
end 'packed'

function main() returns ExitCode
	var bytes = ByteArray.create(0)
	for i in 1 upto 8 'eachLowByte'
		bytes.push(i as Byte)
	end 'eachLowByte'
	bytes.push(0xCC as Byte)
	print("{packed(bytes):x}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
cc07060504030201
```

<!-- test: error.a-shift-past-a-narrower-unsigned-ceiling-is-refused -->
### A shift past a narrower unsigned ceiling is refused
The admission is the FULL-unsigned range's alone. An alias with a real upper bound keeps both of its
checks, whichever operation produced the value: the shift may be above `Mask`'s maximum, so it is refused where it is written (`E3057`).
```maxon
typealias Mask = int(0 to 65535)

function shifted(value Mask, by Mask) returns Mask
	return value shl by
end 'shifted'

function main() returns ExitCode
	print("{shifted(1, by: 20)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:5:15: the result of 'shl' may be above the maximum of Mask, 65535; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.a-loop-carried-signed-accumulator-returned-as-an-unsigned-quantity-is-refused -->
### A loop-carried SIGNED accumulator is refused at an unsigned-quantity return
What the merge admits is decided by the domain it was DECLARED over, so a signed accumulator is refused at the return however many times the loop turns (`E3057`).
```maxon
typealias Word = int(0 to u64.max)

typealias Counter = int(i64.min to i64.max)

typealias Lap = int(0 to 4)

function drained(seed Counter, laps Lap) returns Word
	var total = seed
	for _ in 0 upto laps 'eachLap'
		total = try total - 1 otherwise panic("out of range")
	end 'eachLap'
	return total
end 'drained'

function main() returns ExitCode
	print("{drained(0, laps: 2)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:13:9: the value may not fit Word (0 to 18446744073709551615); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: a-signed-counter-argument-to-an-unsigned-quantity-parameter-is-refused -->
### A signed source still meets the underflow check, at the CALL
A counter between two literal bounds is a signed value with no alias, so it reaches a `Count` parameter
without a cast, and the call checks its whole interval at compile time.
```maxon
typealias Count = int(0 to u64.max)

function show(c Count) returns Count
	return c
end 'show'

function main() returns ExitCode
	for i in -2 upto 1 'each'
		print("{show(i)}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/raw-bit-patterns/a-signed-counter-argument-to-an-unsigned-quantity-parameter-is-refused.maxon:10:11: Value -2 is outside the range of 'Count' (int(0 to 18446744073709551615)) — 'Count' does not hold every value of 'int(-2 to 0)': cast it with 'as Count', which fails or converts a value outside 'Count', or give it a type that 'Count' holds
```

<!-- test: a-signed-counter-through-a-function-value-to-an-unsigned-quantity-parameter-is-refused -->
### …and at a call through a FUNCTION VALUE, where the call site checks it
A call through a function value checks its argument at the call, where the argument's domain is known, so
the entry of the callee takes no sign test that would refuse a large unsigned word.
```maxon
typealias Count = int(0 to u64.max)

function show(c Count) returns Count
	return c
end 'show'

function main() returns ExitCode
	let f = show
	for i in -2 upto 1 'each'
		print("{f(i)}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/raw-bit-patterns/a-signed-counter-through-a-function-value-to-an-unsigned-quantity-parameter-is-refused.maxon:11:12: Value -2 is outside the range of 'Count' (int(0 to 18446744073709551615)) — 'Count' does not hold every value of 'int(-2 to 0)': cast it with 'as Count', which fails or converts a value outside 'Count', or give it a type that 'Count' holds
```

<!-- test: a-narrower-unsigned-topped-parameter-still-refuses-below-its-floor -->
### A narrower unsigned-topped range still refuses below its floor
```maxon
typealias AboveTen = int(10 to u64.max)

function show(c AboveTen) returns AboveTen
	return c
end 'show'

function main() returns ExitCode
	print("{show(u64.max as AboveTen)}\n")
	for i in 5 upto 6 'each'
		print("{show(i)}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/raw-bit-patterns/a-narrower-unsigned-topped-parameter-still-refuses-below-its-floor.maxon:11:11: Value 5 is outside the range of 'AboveTen' (int(10 to 18446744073709551615)) — 'AboveTen' does not hold every value of 'int(5 to 5)': cast it with 'as AboveTen', which fails or converts a value outside 'AboveTen', or give it a type that 'AboveTen' holds
```

<!-- test: error.a-difference-of-an-unsigned-topped-range-with-a-floor-is-refused-at-the-call -->
### A narrower unsigned-topped range refuses a difference that wears it without proving it
`a - a` is a difference of `AboveTen`s, so it wears the alias and proves nothing about it; here it is `0`, below the floor. The call is refused where it is written (`E3057`), at the subtraction.
```maxon
typealias AboveTen = int(10 to u64.max)

function show(c AboveTen) returns AboveTen
	return c
end 'show'

function main() returns ExitCode
	let a = try (CommandLine.args().count() + 9) as AboveTen otherwise panic("out of range")
	print("{show(a - a)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:10:17: the result of '-' may be below the minimum of AboveTen, 10; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: a-signed-counter-through-an-interface-to-an-unsigned-quantity-parameter-is-refused -->
### …and at a call through an INTERFACE, where the call site checks it
```maxon
typealias Count = int(0 to u64.max)

interface Shower
	function show(c Count) returns Count
end 'Shower'

type Plain
	export var tag as Count

	static function create() returns Plain
		return Self{tag: 0}
	end 'create'
end 'Plain'

extension Plain implements Shower
	function show(c Count) returns Count
		return try c + self.tag otherwise panic("out of range")
	end 'show'
end 'Plain'

function drive(s Shower) returns ExitCode
	for i in -2 upto 1 'each'
		print("{s.show(i)}\n")
	end 'each'
	return 0
end 'drive'

function main() returns ExitCode
	return drive(Plain.create())
end 'main'
```
```maxoncstderr
error E3005: specs/raw-bit-patterns/a-signed-counter-through-an-interface-to-an-unsigned-quantity-parameter-is-refused.maxon:24:13: Value -2 is outside the range of 'Count' (int(0 to 18446744073709551615)) — 'Count' does not hold every value of 'int(-2 to 0)': cast it with 'as Count', which fails or converts a value outside 'Count', or give it a type that 'Count' holds
```

<!-- test: error.a-count-difference-through-an-interface-is-refused-at-the-call -->
### …and the call through an interface refuses a difference it cannot evaluate
```maxon
typealias Count = int(0 to u64.max)

interface Shower
	function show(c Count) returns Count
end 'Shower'

type Plain
	export var tag as Count

	static function create() returns Plain
		return Self{tag: 0}
	end 'create'
end 'Plain'

extension Plain implements Shower
	function show(c Count) returns Count
		return try c + self.tag otherwise panic("out of range")
	end 'show'
end 'Plain'

function drive(s Shower) returns ExitCode
	let n = CommandLine.args().count() as Count
	print("{s.show(n - 2)}\n")
	return 0
end 'drive'

function main() returns ExitCode
	return drive(Plain.create())
end 'main'
```
```maxoncstderr
error E3057: <fragment>:24:19: the result of '-' may be below the minimum of Count, 0; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: a-signed-counter-into-an-async-unsigned-quantity-parameter-is-refused -->
On wasm32-wasi this case's expected diagnostic is displaced by the E3104 its `async` call earns (wasm32-wasi has no green threads), so the lane is excluded.

### …and at an `async` call, where the call site checks it
```maxon
typealias Count = int(0 to u64.max)

typealias Integer = int(i64.min to i64.max)

function half(n Count) returns Integer
	sleep(1)
	return try (n shr 1) as Integer otherwise panic("out of range")
end 'half'

function main() returns ExitCode
	for i in -2 upto 1 'each'
		let p = async half(i)
		print("{await p}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/raw-bit-patterns/a-signed-counter-into-an-async-unsigned-quantity-parameter-is-refused.maxon:13:17: Value -2 is outside the range of 'Count' (int(0 to 18446744073709551615)) — 'Count' does not hold every value of 'int(-2 to 0)': cast it with 'as Count', which fails or converts a value outside 'Count', or give it a type that 'Count' holds
```

<!-- test: error.a-signed-counter-through-an-associated-type-to-an-unsigned-quantity-parameter-is-refused -->
### …and at a call through an interface whose formal is an ASSOCIATED TYPE
The value is held at `Shower with Count`, which says what `Shown` is, so the call takes a `Count` and the signed counter is refused where it is written.
```maxon
typealias Count = int(0 to u64.max)

interface Shower uses Shown
	function show(c Shown) returns Shown
end 'Shower'

type Plain implements Shower with Count
	export var tag as Count

	static function create() returns Plain
		return Self{tag: 0}
	end 'create'

	function show(c Count) returns Count
		return try c + self.tag otherwise panic("out of range")
	end 'show'
end 'Plain'

function drive(s Shower with Count) returns ExitCode
	for i in -2 upto 1 'each'
		print("{s.show(i)}\n")
	end 'each'
	return 0
end 'drive'

function main() returns ExitCode
	return drive(Plain.create())
end 'main'
```
```maxoncstderr
error E3005: <fragment>:22:13: Value -2 is outside the range of 'Count' (int(0 to 18446744073709551615)) — 'Count' does not hold every value of 'int(-2 to 0)': cast it with 'as Count', which fails or converts a value outside 'Count', or give it a type that 'Count' holds
```

<!-- test: error.a-folded-negative-argument-to-an-unsigned-quantity-parameter-is-refused-at-the-call -->
### A folded negative is a signed source, refused at the call
`0 - 1` folds to a constant, and a subtraction can go below 0, so the constant is the negative
number it denotes rather than the pattern `u64.max`: refused where it is written (`E3005`).
```maxon
typealias Count = int(0 to u64.max)

function show(c Count) returns Count
	return c
end 'show'

function main() returns ExitCode
	print("{show(0 - 1)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:9:10: Value -1 is outside the range of 'Count' (int(0 to 18446744073709551615))
```

<!-- test: error.a-folded-negative-from-a-local-to-an-unsigned-quantity-parameter-is-refused-at-the-call -->
### …and so is one folded through a local
```maxon
typealias Count = int(0 to u64.max)

function show(c Count) returns Count
	return c
end 'show'

function main() returns ExitCode
	let d = 2
	print("{show(d - 3)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:10:10: Value -1 is outside the range of 'Count' (int(0 to 18446744073709551615))
```

<!-- test: error.a-folded-negative-returned-as-an-unsigned-quantity-is-refused -->
### …and at a return
```maxon
typealias Count = int(0 to u64.max)

function below() returns Count
	let d = 2
	return d - 3
end 'below'

function main() returns ExitCode
	print("{below()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:6:2: Value -1 is outside the range of 'Count' (int(0 to 18446744073709551615))
```

<!-- test: error.a-folded-negative-stored-as-an-unsigned-quantity-is-refused -->
### …and at a store
```maxon
typealias Count = int(0 to u64.max)

type Tally
	export var total as Count

	static function create() returns Tally
		let d = 2
		return Self{total: d - 3}
	end 'create'
end 'Tally'

function main() returns ExitCode
	print("{Tally.create().total}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:9:15: Value -1 is outside the range of 'Count' (int(0 to 18446744073709551615))
```

<!-- test: error.a-folded-negative-into-an-async-unsigned-quantity-parameter-is-refused-at-the-call -->
### …and at an `async` call, where the call site refuses it
```maxon
typealias Count = int(0 to u64.max)

typealias Integer = int(i64.min to i64.max)

function half(n Count) returns Integer
	sleep(1)
	return try (n shr 1) as Integer otherwise panic("out of range")
end 'half'

function main() returns ExitCode
	let p = async half(0 - 1)
	print("{await p}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:12:16: Value -1 is outside the range of 'Count' (int(0 to 18446744073709551615))
```

<!-- test: folded-unsigned-constants-reach-an-unsigned-quantity-parameter -->
### A constant folded from unsigned operands is the unsigned value it names, at a PARAMETER
A folded constant takes its sign from how it was produced: unsigned operands give the exact unsigned
value, whatever its bit pattern. A literal written above `i64.max` takes part only once an alias that
admits it receives it, so each one here is cast to `Count`.
```maxon
typealias Count = int(0 to u64.max)

function take(c Count) returns Count
	return c
end 'take'

function main() returns ExitCode
	print("{take(u64.max - 1)}\n")
	print("{take(u64.max xor 1)}\n")
	print("{take((u64.max as Count) / 1)}\n")
	print("{take((0xA5A5A5A5A5A5A5A5 as Count) * 1)}\n")
	print("{take((0x8000000000000000 as Count) or 1)}\n")
	print("{take((0xA5A5A5A5A5A5A5A5 as Count) xor 5)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
18446744073709551614
18446744073709551614
18446744073709551615
11936128518282651045
9223372036854775809
11936128518282651040
```

<!-- test: folded-unsigned-constants-reach-an-unsigned-quantity-binding -->
### …at a BINDING
```maxon
typealias Count = int(0 to u64.max)

function main() returns ExitCode
	let a = (u64.max - 1) as Count
	let b = (u64.max xor 1) as Count
	let c = (u64.max as Count) / 1
	let d = (0xA5A5A5A5A5A5A5A5 as Count) * 1
	let e = (0x8000000000000000 as Count) or 1
	let h = (0xA5A5A5A5A5A5A5A5 as Count) xor 5
	print("{a} {b} {c}\n")
	print("{d} {e} {h}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
18446744073709551614 18446744073709551614 18446744073709551615
11936128518282651045 9223372036854775809 11936128518282651040
```

<!-- test: folded-unsigned-constants-reach-an-unsigned-quantity-field -->
### …at a STORE
```maxon
typealias Count = int(0 to u64.max)

type Tally
	export var a as Count
	export var b as Count
	export var c as Count
	export var d as Count
	export var e as Count
	export var h as Count

	static function create() returns Tally
		var t = Self{a: u64.max - 1, b: 0, c: 0, d: 0, e: 0, h: 0}
		t.b = u64.max xor 1
		t.c = (u64.max as Count) / 1
		t.d = (0xA5A5A5A5A5A5A5A5 as Count) * 1
		t.e = (0x8000000000000000 as Count) or 1
		t.h = (0xA5A5A5A5A5A5A5A5 as Count) xor 5
		return t
	end 'create'
end 'Tally'

function main() returns ExitCode
	let t = Tally.create()
	print("{t.a} {t.b} {t.c}\n")
	print("{t.d} {t.e} {t.h}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
18446744073709551614 18446744073709551614 18446744073709551615
11936128518282651045 9223372036854775809 11936128518282651040
```

<!-- test: unsigned-division-over-a-top-bit-variable-reaches-an-unsigned-quantity-parameter -->
### `/` over an unsigned value stays unsigned, at run time as at a fold
```maxon
typealias Count = int(0 to u64.max)

function take(c Count) returns Count
	return c
end 'take'

function top(one Count) returns Count
	return try one shl 63 otherwise panic("out of range")
end 'top'

function main() returns ExitCode
	let a = top(1)
	print("{take(a / 1)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9223372036854775808
```

<!-- test: xor-over-a-top-bit-variable-reaches-an-unsigned-quantity-parameter -->
### …and so does `xor`
```maxon
typealias Count = int(0 to u64.max)

function take(c Count) returns Count
	return c
end 'take'

function top(one Count) returns Count
	return try one shl 63 otherwise panic("out of range")
end 'top'

function main() returns ExitCode
	let a = top(1)
	print("{take(a xor 1)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9223372036854775809
```

<!-- test: error.a-bare-literal-product-that-wraps-is-refused-at-an-unsigned-quantity-parameter -->
### A product of two bare literals past the word is refused
`0x100000000 * 0x100000000` is signed arithmetic over bare literals, and signed arithmetic does not wrap: the product is past the 64-bit word, so the constant is refused where it is written (`E3005`).
```maxon
typealias Count = int(0 to u64.max)

function take(c Count) returns Count
	return c
end 'take'

function main() returns ExitCode
	print("{take(0x100000000 * 0x100000000)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:9:27: the constant expression overflows 64 bits
```

<!-- test: error.a-wrapping-unsigned-fold-is-refused -->
### A fold over full-width unsigned operands that wraps is refused
`+` and `-` over a full-width unsigned alias are checked at the operation, so a constant expression whose result
leaves the range is E3005. Arithmetic meant to wrap is written over `bits(64)`.
```maxon
typealias Count = int(0 to u64.max)

function take(c Count) returns Count
	return c
end 'take'

function main() returns ExitCode
	print("{take((0xFFFFFFFFFFFFFFFF as Count) + 1)}\n")
	print("{take(0 - (0xFFFFFFFFFFFFFFFF as Count))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/raw-bit-patterns/error.a-wrapping-unsigned-fold-is-refused.maxon:9:45: The result of 18446744073709551615 + 1 is outside the range of 'Count' (int(0 to 18446744073709551615))
error E3005: specs/raw-bit-patterns/error.a-wrapping-unsigned-fold-is-refused.maxon:10:17: The result of 0 - 18446744073709551615 is outside the range of 'Count' (int(0 to 18446744073709551615))
```

<!-- test: a-wrapping-sum-over-bits-64-reaches-an-unsigned-quantity-parameter -->
### The spelling for arithmetic that wraps is `bits(64)`
A sum over `bits(64)` patterns wraps, and the pattern converts to the quantity at the door.
```maxon
typealias Count = int(0 to u64.max)

typealias Word = bits(64)

function take(c Count) returns Count
	return c
end 'take'

function main() returns ExitCode
	let top = 0xFFFFFFFFFFFFFFFF as Word
	print("{take((top + 1) as Count)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0
```

<!-- test: a-signed-sum-past-i64-max-keeps-its-range-at-an-unsigned-quantity-parameter -->
### Two signed operands past `i64.max` make a value the unsigned parameter holds
`i64.max + 1` is signed arithmetic that does not wrap: it is the number 2^63, which `Count` holds, so the parameter takes it and the program prints it.
```maxon
typealias Count = int(0 to u64.max)

function take(c Count) returns Count
	return c
end 'take'

function main() returns ExitCode
	print("{take(i64.max + 1)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9223372036854775808
```

<!-- test: error.a-top-bit-literal-in-arithmetic-needs-an-alias -->
### E2011 — a top-bit literal beside another bare literal has no type to be
A literal above `i64.max` is legal only where a type that admits it receives it; a bare `2` admits
nothing, so `/` over the pair is refused rather than given a sign.
```maxon
typealias Count = int(0 to u64.max)

function take(c Count) returns Count
	return c
end 'take'

function main() returns ExitCode
	print("{take(0xFFFFFFFFFFFFFFFF / 2)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2011: specs/raw-bit-patterns/error.a-top-bit-literal-in-arithmetic-needs-an-alias.maxon:9:15: Integer literal '0xFFFFFFFFFFFFFFFF' is above i64.max, so it needs an alias whose range admits it: write '0xFFFFFFFFFFFFFFFF as <alias>'
```

<!-- test: an-unsigned-subtraction-without-a-borrow-reaches-every-unsigned-quantity-door -->
### An unsigned subtraction is refused only on a real borrow, and `u64.max - 1` has none
Both operands are unsigned, so `c - 1` is the unsigned difference: it is checked for a borrow
(`c < 1`, compared unsigned), never for the sign bit of its result.
```maxon
typealias Count = int(0 to u64.max)

type Tally
	export var total as Count

	static function create(c Count) returns Tally
		var t = Self{total: 0}
		t.total = try c - 1 otherwise panic("out of range")
		return t
	end 'create'
end 'Tally'

function take(c Count) returns Count
	return c
end 'take'

function viaParameter(c Count) returns Count
	return take(try c - 1 otherwise panic("out of range"))
end 'viaParameter'

function viaReturn(c Count) returns Count
	return try c - 1 otherwise panic("out of range")
end 'viaReturn'

function main() returns ExitCode
	print("{viaParameter(u64.max)}\n")
	print("{viaReturn(u64.max)}\n")
	print("{Tally.create(u64.max).total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
18446744073709551614
18446744073709551614
18446744073709551614
```

<!-- test: error.an-unsigned-subtraction-that-borrows-is-refused-at-a-return -->
### …and a real borrow is refused, at a return
```maxon
typealias Count = int(0 to u64.max)

function lessFive(c Count) returns Count
	return c - 5
end 'lessFive'

function main() returns ExitCode
	print("{lessFive(3)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:5:11: the result of '-' may be below the minimum of Count, 0; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```


<!-- test: error.an-unsigned-subtraction-that-borrows-is-refused-at-a-store -->
### …and a real borrow is refused, at a store
```maxon
typealias Count = int(0 to u64.max)

type Tally
	export var total as Count

	static function create(c Count) returns Tally
		var t = Self{total: 0}
		t.total = c - 5
		return t
	end 'create'
end 'Tally'

function main() returns ExitCode
	print("{Tally.create(3).total}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:9:15: the result of '-' may be below the minimum of Count, 0; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: an-unsigned-difference-without-a-borrow-is-admitted-folded-and-at-run-time -->
### A fold and the running program give an unsigned difference one verdict: no borrow, admitted
```maxon
typealias Count = int(0 to u64.max)

function take(c Count) returns Count
	return c
end 'take'

function difference(a Count, b Count) returns Count
	return take(try a - b otherwise panic("out of range"))
end 'difference'

function main() returns ExitCode
	print("{take((u64.max as Count) - (1 as Count))}\n")
	print("{difference(u64.max, b: 1)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
18446744073709551614
18446744073709551614
```

<!-- test: an-unsigned-difference-that-borrows-is-refused-when-folded -->
### …and a borrow is refused, folded
```maxon
typealias Count = int(0 to u64.max)

function take(c Count) returns Count
	return c
end 'take'

function main() returns ExitCode
	print("{take((0 as Count) - (1 as Count))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/raw-bit-patterns/an-unsigned-difference-that-borrows-is-refused-when-folded.maxon:9:28: The result of 0 - 1 is outside the range of 'Count' (int(0 to 18446744073709551615))
```

### A comparison that reads a pattern as a signed word says nothing of its number

<!-- test: error.a-pattern-compared-with-a-negative-constant-is-not-narrowed -->
A 64-bit pattern compared with a negative constant is read as a signed word, so the comparison says nothing of the number the
pattern is: `x >= 0 and x <= -1` holds of the pattern with only bit 63 set, and a cast that it would prove is held to its type.
```maxon
typealias Index = int(0 to 3)

function f(x Word64) returns Index
	if x >= 0 and x <= -1 then return x as Index
	return 0
end 'f'

function main() returns ExitCode
	print("{f(9223372036854775808 as Word64)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/raw-bit-patterns/error.a-pattern-compared-with-a-negative-constant-is-not-narrowed.maxon:5:38: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: a-pattern-compared-with-a-negative-constant-runs-each-branch-by-its-signed-reading -->
The same comparison, with its cast covered, takes the branch the signed reading gives, and a pattern bounded by non-negative
constants is narrowed by them.
```maxon
typealias Index = int(0 to 3)

function f(x Word64) returns Index
	if x >= 0 and x <= -1 then return try x as Index otherwise 3
	return 0
end 'f'

function g(x Word64) returns Index
	if x < 0 or x > 3 then return 0
	return x as Index
end 'g'

function main() returns ExitCode
	let p = 9223372036854775808 as Word64
	print("{f(p)} {f(2 as Word64)} {g(p)} {g(2 as Word64)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 0 0 2
```
