---
feature: for-destructuring-pattern
keywords: [for, destructuring, tuple, pattern, map, discard, diagnostics]
category: statements
---

# The `for` header's destructuring pattern

## Documentation

`for (key, value) in m` and `let (x, y) = t` spell **one pattern**: `_` discards a position in both, and both refuse a
one-name pattern where the grammar stops, since a pattern names at least two elements.

**What is NOT shared is the NOUNS the refusals are composed from**, and that is the whole subject
of this file. A `let` binding has a *binding*, an *initializer* and a *right-hand side*. A `for`
header has **none of the three**: it has a loop pattern and a source ELEMENT. Held to one
hard-coded set of nouns, `for (a, b) in xs` over an int array would report

> a destructuring **binding** of a 'int' **initializer** (only a TUPLE can be destructured —
> `let (x, y) = …` needs a **right-hand side** that is a tuple)

— a sentence describing a construct the author did not write, on the refusal a `for` header
reaches FIRST. The nouns are the caller's, exactly as `parseHashTableColumnArg` takes its
subject, and the cases below pin one sentence per construct so the two cannot collapse into
one.

### The `let` spellings are the control

`specs/tuples.md` pins the `let` spellings of both sentences
(`error.destructure-of-a-non-tuple`, `error.destructure-arity-mismatch`) — that is what makes them the
CONTROL for these. The `for` spelling of either, the
`for` arm of `requireDestructurableTuple`, is pinned only here.

## Tests

<!-- test: non-tuple-element -->
An `Array with int` yields an int per trip, and an int cannot be destructured. The refusal blames
the pattern and the source's ELEMENT — no binding, no initializer, no right-hand side — and it is
positioned on the `for` keyword, where the author decided how many names to write.
```maxon
function main() returns ExitCode
	let xs = [1, 2, 3]
	for (a, b) in xs 'each'
		print("{a} {b}")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/for-destructuring-pattern/non-tuple-element.maxon:4:2: Unsupported: a destructuring `for` of 'int(1 to 3)' elements (only a TUPLE can be destructured — `for (x, y) in …` needs a source whose elements are tuples)
```

<!-- test: arity-mismatch -->
A map's element is a `(key, value)` pair, so three names have nothing to bind. The refusal names the
`for` header and the tuples of its elements, and is anchored on the `for` keyword, as the non-tuple refusal is.
```maxon
function main() returns ExitCode
	let m = [1: 10, 2: 20]
	for (a, b, c) in m 'each'
		print("{a} {b} {c}")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/for-destructuring-pattern/arity-mismatch.maxon:4:2: Unsupported: a destructuring `for` of 3 names against tuples of 2 elements (every element must be named)
```

<!-- test: one-name-in-parens -->
A destructuring pattern names at least two elements, so a one-name pattern is refused by the grammar
where the parenthesis closes, as a malformed destructure and not as a type error about whatever follows. A
`for` header that wants one name omits the parens.
```maxon
function main() returns ExitCode
	let xs = [1, 2, 3]
	for (x) in xs 'each'
		print("{x}")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E2010: <fragment>:4:8: Expected ',' but got ')'
```

<!-- test: discard-a-position -->
`_` discards a position in a `for` header exactly as it does in a `let`, and a discarded position
binds no name at all — so it is exempt from the unused-binding check that `v` must satisfy. The
sum proves the surviving position still reads the pair's VALUE and not its key.
```maxon
function main() returns ExitCode
	let m = [1: 10, 2: 20]
	var total = 0 as ExitCode
	for (_, v) in m 'each'
		total = try total + v otherwise panic("out of range")
	end 'each'
	return total
end 'main'
```
```exitcode
30
```

<!-- test: from-and-to-are-names-of-a-pattern -->
`from` and `to` name a value, so a pattern declares them, a `let` or a `var` one and a `for` header's.

```maxon
typealias Count = int(0 to 100)

typealias Counts = Array with Count

function pair() returns (Count, Count)
	return (2, 10)
end 'pair'

function joined() returns Count
	var (to, from) = pair()
	to = try to + from otherwise panic("out of range")
	return to
end 'joined'

function walked(xs Counts) returns Count
	var total = 0 as Count
	for (from, to) in xs.enumerated() 'each'
		let at = try from as Count otherwise panic("out of range")
		total = try total + at + to otherwise panic("out of range")
	end 'each'
	return total
end 'walked'

function main() returns ExitCode
	let (from, to) = pair()
	let xs = Counts.filled(3, value: 5)
	let sum = from + to + joined() + walked(xs)
	return sum as ExitCode if sum <= 255 else 1
end 'main'
```
```exitcode
42
```
