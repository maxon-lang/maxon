---
feature: primitive-hashable
status: stable
keywords: hash, equals, hashable, equatable, primitives
category: type-system
---
# Primitive Hashable and Equatable

## Documentation

Built-in numeric types (`int`, `float`, `byte`) implement the `Hashable` and `Equatable`
interfaces, allowing them to be used in hash-based collections like `Set` and `Map`.
`bool` implements `Equatable` and `Comparable`; the primitives that implement `Hashable` are the numeric
ones above.

## hash()

Returns an integer hash value for the primitive.

**Signatures:**
- `int.hash() -> int`
- `float.hash() -> int`
- `byte.hash() -> int`

**Example:**
```maxon
let x = 42

let h = x.hash() // the same for every 42 of one process

let f = 3.14

let fh = f.hash()
```

**Notes:**
- `int.hash()` and `float.hash()` fold the value's 64 bits, starting from the process's seed, and keep the low 32
  bits: the hash a `Hasher` finalizes after it has combined those bits. Each process draws a seed, so a number's
  hash differs between runs, and nobody can tell before a process runs which numbers share one
- Within a process, values with the same 64 bits hash alike, whatever integer type holds them
- `0.0.hash()` and `(-0.0).hash()` are equal, because `0.0 == -0.0` and equal values must hash alike

## equals(other)

Compares two values for equality.

**Signatures:**
- `int.equals(other int) -> bool`
- `float.equals(other float) -> bool`
- `byte.equals(other byte) -> bool`

**Example:**
```maxon
let a = 42
let b = 42
if a.equals(b) 'check'
	print("equal\n")
end 'check'
```

**Notes:**
- Float comparison follows IEEE semantics: `NaN.equals(NaN)` returns false

## Tests

<!-- test: int.hash -->
Two equal values hash alike. The hash is not the value: the process's seed makes 42 its own hash once in about
4 billion runs.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Integers = Array with Integer

function main() returns ExitCode
	let written = 42
	let held = Integers from [42]
	let read = try held.get(0) otherwise return 1
	let h = written.hash()
	if h != read.hash() 'differ'
		return 2
	end 'differ'
	if h == 42 'unhashed'
		return 3
	end 'unhashed'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: int.hash.chained -->
`hash()` returns a `HashValue`, and a `HashValue` IS an int — so a hash of a hash is an ordinary chained
dispatch, and so are `.equals`/`.compare` on a binding that holds one. `HashValue` is the stdlib's ranged
int alias (`stdlib/Interfaces.maxon`), so the receiver classifier reduces it to `int` through the alias
registry like any other ranged alias.
```maxon
typealias Integer = int(i64.min to i64.max)

function main() returns ExitCode
	let i = 42
	let once = i.hash()
	let twice = i.hash().hash()
	let number = once as Integer
	if twice != number.hash() 'chainDiffers'
		return 1
	end 'chainDiffers'
	if not once.equals(once) 'hashValueEquals'
		return 2
	end 'hashValueEquals'
	match once.compare(once) 'cmp'
		lessThan then return 3
		equalTo then return 0
		greaterThan then return 4
	end 'cmp'
end 'main'
```
```exitcode
0
```

<!-- test: int.hash.all-64-bits-decide -->
The hash folds all 64 bits of the value, so two values that agree in their low 32 bits are two values to it. Each
pair here shares a hash once in about 4 billion runs.
```maxon
typealias Integer = int(i64.min to i64.max)

function main() returns ExitCode
	let negative = -1 as Integer
	let top = 4294967295 as Integer
	let small = 42 as Integer
	let wide = 4294967338 as Integer
	let bottom = -4294967296 as Integer
	let zero = 0 as Integer
	if negative.hash() == top.hash() 'signLost'
		return 1
	end 'signLost'
	if small.hash() == wide.hash() 'highHalfLost'
		return 2
	end 'highHalfLost'
	if bottom.hash() == zero.hash() 'onlyHighHalf'
		return 3
	end 'onlyHighHalf'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: int.hash.a-wide-value-and-its-high-half-complement-hash-apart -->
`4294967303` is `2^32 + 7` and `-8589934585` is `-2^33 + 7`: the same low half, and high halves that are
complements of each other. A fold that took the magnitude of the high half would hash them alike. The two hash
alike, and `up` hashes as `7` does, each once in about 4 billion runs.
```maxon
function main() returns ExitCode
	let up = 4294967303
	let down = -8589934585
	if up.hash() == down.hash() 'twins'
		return 1
	end 'twins'
	let low = 7
	if up.hash() == low.hash() 'lowHalfOnly'
		return 2
	end 'lowHalfOnly'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: int.hash.negative -->
A negative `int` hashes apart from its positive and from the other negatives. Each of these six pairs shares a
hash once in about 4 billion runs.
```maxon
typealias Integer = int(i64.min to i64.max)

function main() returns ExitCode
	let minusOne = -1 as Integer
	let one = 1 as Integer
	let minusFive = -5 as Integer
	let five = 5 as Integer
	let wideNegative = -0x100000005 as Integer
	let wide = 0x100000005 as Integer
	if minusOne.hash() == one.hash() 'one'
		return 1
	end 'one'
	if minusFive.hash() == five.hash() 'five'
		return 2
	end 'five'
	if wideNegative.hash() == wide.hash() 'wide'
		return 3
	end 'wide'
	if minusOne.hash() == minusFive.hash() 'oneAndFive'
		return 4
	end 'oneAndFive'
	if minusOne.hash() == wideNegative.hash() 'oneAndWide'
		return 5
	end 'oneAndWide'
	if minusFive.hash() == wideNegative.hash() 'fiveAndWide'
		return 6
	end 'fiveAndWide'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: int.hash.at-the-edges-of-the-word -->
The bits of the word decide the hash, whatever alias holds them: the ends of the signed and the unsigned word, and a
pattern. Some two of the seven edges share a hash once in about 200 million runs.
```maxon
typealias Word = int(i64.min to i64.max)

typealias Words = Array with Word

typealias Full = int(0 to u64.max)

typealias Pattern = bits(64)

typealias Hashes = Set with HashValue

function main() returns ExitCode
	let edges = Words from [i64.min, i64.min + 1, i64.max, 4294967296, -4294967297, -2147483649, 1234567890123456789]
	var hashes = Hashes.create()
	for edge in edges 'eachEdge'
		hashes.insert(edge.hash())
	end 'eachEdge'
	if hashes.count() != edges.count() 'shared'
		return 1
	end 'shared'
	let minusOne = -1 as Word
	let top = u64.max as Full
	if top.hash() != minusOne.hash() 'unsignedTop'
		return 2
	end 'unsignedTop'
	let pattern = u64.max as Pattern
	if pattern.hash() != minusOne.hash() 'allOnes'
		return 3
	end 'allOnes'
	let bottom = i64.min as Word
	let half = 9223372036854775808 as Full
	if half.hash() != bottom.hash() 'signBit'
		return 4
	end 'signBit'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: hash.is-the-seeded-fold-of-all-64-bits -->
A number's `hash()` is the `Hasher` fold of its 64 bits: it starts from the process's seed, takes in every bit of
the value and keeps the low 32 bits of the result. `-0.0` folds as `0.0`.
```maxon
typealias Word = int(i64.min to i64.max)

typealias Words = Array with Word

typealias Reals = Array with FullRangeFloat

function folded(word HashDigest) returns HashValue
	var hasher = Hasher.create()
	hasher.combine(word)
	return hasher.finalize()
end 'folded'

function main() returns ExitCode
	for value in Words from [0, 1, -1, 42, 4294967296, -4294967297, i64.min, i64.max] 'eachWord'
		if value.hash() != folded(value as HashDigest) 'word'
			return 1
		end 'word'
	end 'eachWord'
	for real in Reals from [0.0, 1.5, -2.5, 5.0, 1.0e300] 'eachReal'
		if real.hash() != folded(Math.bitsOf(real) as HashDigest) 'real'
			return 2
		end 'real'
	end 'eachReal'
	let negativeZero = -0.0
	if negativeZero.hash() != folded(0) 'negativeZero'
		return 3
	end 'negativeZero'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: int.hash.map-keyed-by-packed-words -->
A `Map` whose keys differ only in their high word keeps every key reachable, and `contains` finds each one.
```maxon
typealias Key = int(0 to u64.max)

typealias Tally = int(0 to 1000000)

typealias Table = Map with (Key, Tally)

function main() returns ExitCode
	var table = Table.create()
	for i in 0 upto 4096 'eachKey'
		table.upsert(((i as Key) shl 32) or 2, value: i as Tally)
	end 'eachKey'
	var found = 0 as Tally
	for i in 0 upto 4096 'eachRead'
		if table.contains(((i as Key) shl 32) or 2) 'present'
			found = found + 1
		end 'present'
	end 'eachRead'
	if found != 4096 'allFound'
		return 1
	end 'allFound'
	if table.count() != 4096 'allKept'
		return 2
	end 'allKept'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: float.hash.nonzero -->
A float's hash is 0 once in about 4 billion runs.
```maxon
function main() returns ExitCode
	let f = 3.14
	let h = f.hash()
	if h != 0 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: float.hash.zero-normalization -->
```maxon
function main() returns ExitCode
	let pos = 0.0
	let neg = -0.0
	let h1 = pos.hash()
	let h2 = neg.hash()
	if h1 == h2 'eq'
		return 1
	end 'eq'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: int.equals.same -->
```maxon
function main() returns ExitCode
	let a = 42
	let b = 42
	if a.equals(b) 'eq'
		return 1
	end 'eq'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: int.equals.different -->
```maxon
function main() returns ExitCode
	let a = 42
	let b = 17
	if a.equals(b) 'eq'
		return 1
	end 'eq'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: float.equals -->
```maxon
function main() returns ExitCode
	let a = 3.14
	let b = 3.14
	if a.equals(b) 'eq'
		return 1
	end 'eq'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: float.hash.chained -->
`float.hash()` returns a `HashValue` exactly as `int.hash()` does, so a hash of a hash is an ordinary
chained dispatch that leaves the float domain after the first hop: the second `.hash()` dispatches
`int.hash`, and answers the hash of the same number held in a variable.
```maxon
typealias Integer = int(i64.min to i64.max)

function main() returns ExitCode
	let f = 3.14
	let once = f.hash()
	let twice = f.hash().hash()
	let number = once as Integer
	if twice != number.hash() 'chainDiffers'
		return 1
	end 'chainDiffers'
	if not once.equals(once) 'hashValueEquals'
		return 2
	end 'hashValueEquals'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: float.hash.high-half-contributes -->
⭐ **THE HIGH HALF OF THE BIT PATTERN REACHES THE HASH.** `2.5` is `0x4004000000000000` and `5.0` is
`0x4014000000000000`: both low halves are ZERO, as they are for every small integer-valued or half-integer
float a program is likely to key a map with. The whole pattern is folded, so the two hash apart, except once in
about 4 billion runs.
```maxon
function main() returns ExitCode
	let small = 2.5
	let large = 5.0
	if small.hash() == large.hash() 'collide'
		return 1
	end 'collide'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: float.hash.equal-values-equal-hashes -->
The `Hashable` contract: two values that `equals` must hash alike. `3.0 / 2.0` is computed at run time
by a `divsd` and `1.5` is loaded from `.rdata`, so the two hashes are reached by different routes and
agree only because the bit patterns do.
```maxon
function main() returns ExitCode
	let a = 1.5
	let b = 3.0 / 2.0
	if a.hash() != b.hash() 'differ'
		return 1
	end 'differ'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: float.hash.negative -->
⭐ **A NEGATIVE FLOAT DOES NOT HASH TO ITS POSITIVE TWIN'S VALUE.** IEEE-754's sign is bit 63, and the hash
folds the whole pattern, so `-3.14` and `3.14` hash apart, except once in about 4 billion runs.
```maxon
function main() returns ExitCode
	let pos = 3.14
	let neg = -3.14
	if neg.hash() == pos.hash() 'signLost'
		return 1
	end 'signLost'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: float.hash.nan -->
⭐ **NaN IS DELIBERATELY NOT NORMALIZED — only `-0.0` is — and the reason is that `float.equals` is
plain IEEE.** `NaN.equals(NaN)` is FALSE, so no two `equals`-equal values can differ in hash however a
NaN hashes, and the `Hashable` contract is untouched. NaN is built by overflow rather than `0.0 / 0.0` for
`primitive-comparable`'s reason: a literal zero divisor is a compile error.
```maxon
function main() returns ExitCode
	let inf = 1.0e308 * 10.0
	let nan = inf - inf
	let h = nan.hash()
	if nan.equals(nan) 'ieeeEquals'
		return 1
	end 'ieeeEquals'
	if h != nan.hash() 'unstable'
		return 2
	end 'unstable'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: error.float-type-argument-still-refused -->
⚠ **MAKING `float` CONFORM TO `Hashable` DOES NOT OPEN THE GENERIC DOOR, AND THIS CASE IS WHAT KEEPS
THE TWO APART.** `float.hash` ships as a DIRECT dispatch on a concrete value, and a float element of an
`Array` reaches the witness form only through the array's own `equals`, `contains` and `hash`, which pass
the element to the slot as a machine word. A user's generic type is a different door: a float TYPE ARGUMENT
there is E2062, because a type parameter is one opaque 8-byte general-purpose slot under the compiler's
dictionary-passing and a float travels in a floating-point register. `float` conforms, so E2062 is the only
thing standing between a user's `where T is Hashable` and a witness slot that could not carry its receiver,
so the refusal is pinned here rather than left resting on `generic-types.md` alone.
```maxon
type Box uses T where T implements Hashable
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias FloatBox = Box with float

function main() returns ExitCode
	let b = FloatBox.create(1.5)
	return 0
end 'main'
```
```maxoncstderr
error E2062: specs/primitive-hashable/error.float-type-argument-still-refused.maxon:10:31: Cannot use bare type 'float' as a type argument; use FullRangeFloat for the whole range, or a ranged typealias instead (e.g. typealias MyType = float(...))
```

<!-- test: bool.equatable-and-comparable -->
`bool` meets the library's `Equatable` and `Comparable`, so `contains` and `sort` serve an array of them.
```maxon
typealias Flags = Array with bool

function main() returns ExitCode
	var flags = Flags from [true, false, true]
	let found = flags.contains(false)
	flags.sort()
	let first = try flags.get(0) otherwise return 3
	print("{found} {first}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true false
```
