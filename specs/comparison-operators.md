---
feature: comparison-operators
status: selfhosted
keywords: [operators, comparison, equals, not-equals, greater, less]
category: operators
---

# Comparison Operators

## Documentation

Comparison operators compare two integer values and yield a boolean (`i1`):

- `==` equal to
- `!=` not equal to
- `<` less than
- `>` greater than
- `<=` less than or equal to
- `>=` greater than or equal to

The comparisons bind LOOSER than the arithmetic
operators (below additive), so `x + 1 == 5` groups as `(x + 1) == 5`. A comparison
in the compiler exists to feed an `if`: the Std→x64 lowering FUSES the comparison with the
branch it feeds — `cmp reg, reg` + a signed `jcc` (`==`→JE, `<`→JL, `>=`→JGE, …) —
rather than materializing a boolean. See `specs/if-statements.md`.

## Tests

The first four cases test `==`, `!=`, `>`, and `<=`, each inside an `if`.

Each of those four takes its branch, so each asserts only the TRUE direction of one
operator — and a `jcc` that is wrong in a way that still lands on the same answer
would pass every one of them. `false-direction-and-boundary` is the companion that
closes it, and it is also the only test of `<` and `>=`.

<!-- test: equality -->
```maxon
function main() returns ExitCode
	let x = 42
	if x == 42 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: not-equal -->
```maxon
function main() returns ExitCode
	let x = 10
	if x != 20 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: greater-than -->
```maxon
function main() returns ExitCode
	if 5 > 3 'check'
		return 42
	end 'check'
	return 0
end 'main'
```
```exitcode
42
```

<!-- test: less-than-or-equal -->
```maxon
function main() returns ExitCode
	let a = 5
	let b = 10
	if a <= b 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: false-direction-and-boundary -->
Every test above takes its branch, and that is a hole: a comparison lowered to an
UNCONDITIONAL jump passes `not-equal`, `greater-than`, and `less-than-or-equal`
unchanged, and an off-by-one condition code — `>` emitted as `JGE`, `<=` as `JL` —
passes all four, because none of them compares a value against ITSELF. This test takes
the false direction of each operator and pins the boundary, `x` against `x`, where the
strict and non-strict forms disagree. It is also the only test of `<` and `>=`.

Each operator's outcome is a distinct BIT of the exit code, so a single mis-lowered
`jcc` flips exactly one bit and the exit code names the operator that moved. With
`x = 5`: `x == 6` is false (+0), `x != 5` is false (+0), `x > 5` is false (+0 — a `>`
lowered as `>=` would add 4), `x <= 5` is true (+8 — a `<=` lowered as `<` would drop
it), `x >= 5` is true (+16), and `x < 5` is false (+0 — a `<` lowered as `<=` would add
32). The result is `8 + 16 = 24`.
```maxon
function main() returns ExitCode
	let x = 5
	var r = 0 as ExitCode
	if x == 6 'eqFalse'
		r = r + 1
	end 'eqFalse'
	if x != 5 'neFalse'
		r = r + 2
	end 'neFalse'
	if x > 5 'gtBoundary'
		r = r + 4
	end 'gtBoundary'
	if x <= 5 'leBoundary'
		r = r + 8
	end 'leBoundary'
	if x >= 5 'geBoundary'
		r = r + 16
	end 'geBoundary'
	if x < 5 'ltFalse'
		r = r + 32
	end 'ltFalse'
	return r
end 'main'
```
```exitcode
24
```

<!-- test: fused-compare-is-highest-value -->
A compare whose boolean is consumed only by the branch that follows it, never out of a register, is the function's
highest-numbered value when nothing is created after it. This pins the shape: both `if` branches return an
already-bound value (`a`, `b`), so nothing is created after the `a < b` compare and the compare IS the top id,
which the code generator must still cover. With `a = 7`, `b = 3`, `7 < 3` is
false, so it falls through to `return a` and exits 7.
```maxon
function main() returns ExitCode
	let a = 7
	let b = 3
	if a < b 'lt'
		return b
	end 'lt'
	return a
end 'main'
```
```exitcode
7
```

<!-- test: compare-against-a-literal-keeps-the-operand-width -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
⚠ **A WINDOWS-LANE READING.** `return 4000000000` is E3005 on every other target —
`ExitCode` is `int(0 to 255)` there — so those lanes cannot express this program, which is what the
`unsupported-targets:` restriction says.

⭐⭐ **A COMPARE AGAINST A LITERAL IS A DIFFERENT INSTRUCTION, AND IT MUST NOT BE A DIFFERENT
QUESTION.** `e > 100` compares with an immediate, and the immediate form must carry the compare's operand TYPE.
`ExitCode` is an unsigned 32-bit value here, so a width taken from anywhere else would make this a 32-bit SIGNED
compare of a number whose top bit is set: `gt` is the answer, and `le` the wrong one.

The companion is the SAME comparison against a non-constant, which never folds: printing both is the
assertion, because a fix that widened only one of the two forms leaves the
pair disagreeing, and a case with a single reading cannot see that. `4000000000` exceeds `i32.max` and
fits `u32.max` — exactly the band where a signed and an unsigned reading disagree.
```maxon
function big() returns ExitCode
	return 4000000000
end 'big'

function hundred() returns ExitCode
	return 100
end 'hundred'

function main() returns ExitCode
	let e = big()
	if e > 100 'literalForm'
		print("literal=gt\n")
	end 'literalForm' else 'literalNot'
		print("literal=le\n")
	end 'literalNot'
	if e > hundred() 'valueForm'
		print("value=gt\n")
	end 'valueForm' else 'valueNot'
		print("value=le\n")
	end 'valueNot'
	return 0
end 'main'
```
```stdout
literal=gt
value=gt
```
```exitcode
0
```

<!-- test: float-comparison -->
```maxon
function main() returns ExitCode
	let x = 3.5
	let y = 2.1
	if x > y 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```


<!-- test: wide-unsigned-ordering -->
Two operands whose DECLARED ranges reach past `i64.max` order by their VALUES, not by the sign bit
of their patterns. `u64.max` is `0xFFFF…FFFF`, which a signed compare reads as `-1` — so before the
ordering-comparison signedness rule this answered `three > big`, exactly backwards, in both
compilers. The two calls are what keep the operands out of the constant folder: the rule reads
DECLARED types, and this case is about a value only known at run time.

```maxon
typealias Wide = bits(64)

function wide(n Wide) returns Wide
	return n
end 'wide'

function main() returns ExitCode
	let big = wide(u64.max)
	let three = wide(3)
	if three < big 'ordered'
		return 42
	end 'ordered'
	return 1
end 'main'
```
```exitcode
42
```


<!-- test: wide-unsigned-ordering-against-a-narrow-range -->
One operand reaching past `i64.max` is enough to decide the pair: the other's `int(0 to 100)` admits
no negative, so every value either can hold orders the same way under the unsigned reading. This is
the half a ONE-SIDED optimal type would get wrong in the other direction — see
`a-plain-int-operand-keeps-the-signed-reading`.

```maxon
typealias Wide = bits(64)

typealias Narrow = int(0 to 100)

function wide(n Wide) returns Wide
	return n
end 'wide'

function narrow(n Narrow) returns Narrow
	return n
end 'narrow'

function main() returns ExitCode
	let big = wide(u64.max)
	let small = narrow(3)
	if big > (small as Wide) 'ordered'
		return 42
	end 'ordered'
	return 1
end 'main'
```
```exitcode
42
```


<!-- test: compared-against-the-unsigned-extreme -->
`u64.max` written in EXPRESSION position is the largest value the domain has, so nothing exceeds it.
It rides as the wrapped `-1`, so a compiler that reads its PATTERN rather than what the source wrote
answers this `true` — which is the shape this case exists to refuse.

```maxon
typealias Wide = bits(64)

function wide(n Wide) returns Wide
	return n
end 'wide'

function main() returns ExitCode
	let three = wide(3)
	if three > u64.max 'impossible'
		return 1
	end 'impossible'
	return 42
end 'main'
```
```exitcode
42
```


<!-- test: a-negative-literal-is-not-the-unsigned-extreme -->
The negative control for the case above, and the reason `u64.max` is recognised by what the source
WROTE rather than by the value it folded to: a literal `-1` is the SAME 64 bits and is a genuinely
negative operand, so a non-negative value is above it. Read as `u64.max` this would answer `false`.

```maxon
typealias Wide = bits(64)

function wide(n Wide) returns Wide
	return n
end 'wide'

function main() returns ExitCode
	let three = wide(3)
	if three > -1 'aboveNegativeOne'
		return 42
	end 'aboveNegativeOne'
	return 1
end 'main'
```
```exitcode
42
```


<!-- test: a-plain-int-operand-keeps-the-signed-reading -->
An operand that admits negatives REFUSES the unsigned reading for the pair, whatever the other one
declares. A one-sided rule — "take the first ranged type either operand offers", which is what the
arithmetic family does — would let the non-negative side impose an unsigned reading here and answer
this backwards.

```maxon
typealias Signed = int(i64.min to i64.max)

function signed(n Signed) returns Signed
	return n
end 'signed'

function main() returns ExitCode
	let three = signed(3)
	let minusOne = signed(-1)
	if three > minusOne 'ordered'
		return 42
	end 'ordered'
	return 1
end 'main'
```
```exitcode
42
```


<!-- test: a-wide-domain-orders-unsigned -->
⭐⭐ **A VALUE ABOVE `i64.max` COMPARED AGAINST A SMALL CONSTANT** — pinned here as the unsigned answer.

A folded constant that FITS the signed domain does not veto the unsigned reading: `big > 100` read signed
would answer **false** for a `big` of `u64.max`. The declaration is evidence because an `int(...)` alias is
a checked QUANTITY: a value that arrived from a signed domain and is negative is refused at that alias's own
door rather than arriving intact, whatever its upper bound. So a zero-low-bound declaration cannot be
carrying a sentinel (an absent key throws rather than answering `-1`), and `100` — which says nothing
about which reading its author meant — does not override it.

```maxon
typealias Wide = bits(64)

function wide(n Wide) returns Wide
	return n
end 'wide'

function main() returns ExitCode
	let big = wide(u64.max as Wide)
	if big > 100 'aboveHundred'
		return 42
	end 'aboveHundred'
	return 1
end 'main'
```
```exitcode
42
```


<!-- test: an-honest-signed-sentinel-still-decodes -->
**A SENTINEL IS WRITTEN IN A RANGE THAT ADMITS IT** — which is what lets the rule believe a
declaration at all.

`int(-1 to 4095)` says `-1` is a value this function returns. That declaration does two things at
once: it is narrow enough that the return door GUARDS it, so an out-of-range slot could not escape;
and it admits a negative, which refuses the unsigned reading for the whole pair — one gate before the
question of whether the two readings could disagree is even asked. Declared `int(0 to u64.max)`
instead, the `-1` could not be returned at all: that alias is a quantity, and its return door refuses
a signed negative.

```maxon
typealias Slot = int(-1 to 4095)

function findSlot(key Slot) returns Slot
	if key == 7 'found'
		return 3
	end 'found'
	return -1
end 'findSlot'

function main() returns ExitCode
	let slot = findSlot(9)
	if slot >= 0 'wronglyFound'
		return 1
	end 'wronglyFound'
	return 42
end 'main'
```
```exitcode
42
```


<!-- test: a-value-outside-a-narrowed-alias-never-reaches-a-comparison -->
The other half of the sentinel rule: a value that would contradict a non-negative declaration cannot
ARRIVE. `stdlib`'s
`ElementIndex = int(0 to i64.max)` is narrow enough to be checked, so a laundered `-1` fails at its own cast
to `ElementIndex`, before `Array.get` and any comparison inside `Array` reads it. The
`otherwise 99` arm of `get` is written and does not run, which is the proof this is the range check of the
cast rather than an `ArrayError`.

This is the load-bearing dependency of the rule above, pinned live in this file by name so that
widening `ElementIndex` reddens the comparison spec and not only the array one.

```maxon
typealias Signed = int(i64.min to i64.max)

function launder(n Signed) returns Signed
	return n
end 'launder'

function main() returns ExitCode
	let arr = [10, 20, 30]
	let index = try launder(-1) as ElementIndex otherwise panic("out of range")
	let val = try arr.get(index) otherwise 99
	return val
end 'main'
```
```exitcode
2
```
```stderr
panic at a-value-outside-a-narrowed-alias-never-reaches-a-comparison.test:10: out of range
Stack trace:
  in export::main
```
