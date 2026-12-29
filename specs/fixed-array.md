---
feature: fixed-array
status: experimental
keywords: [fixed array, fixed size, collection, generic]
category: stdlib
---

# FixedArray

## Documentation

### Overview

`FixedArray` is a generic fixed-size collection. An integer element type that fits a byte, and an enum of at
most 256 cases, takes one byte per element; every other element, a `bool` among them, takes a word. The width is
transparent to the `get`/`set`/iterate API.

### Creating Fixed Arrays

Create a concrete fixed array type using `typealias` with element type and size:

```text
typealias Int = int(i64.min to i64.max)
typealias Vec3 = FixedArray with 3 Int
let v = Vec3.create()  // zero-initialized, 3 elements
```

The size is part of the type. A `FixedArray with 3 Int` is a different type from `FixedArray with 4 Int`.

### Creating from Array Literals

Fixed arrays implement `BuiltinArrayLiteral`, so you can initialize them from an array literal using `from`. `from` on a
typealias gives the array that alias's element type and size:

```text
typealias Int = int(i64.min to i64.max)
typealias Vec3 = FixedArray with 3 Int

function process(v Vec3) returns Int
  return v.get(0)
end 'process'

let v = Vec3 from [10, 20, 30]
process(v)
```

On the bare `FixedArray`, the element type and size are inferred from the literal, and the bare numbers keep their range as
the element type of that one literal: `FixedArray from [10, 20, 30]` is a `FixedArray with 3 int(10 to 30)`, which is not
a `Vec3` and refuses a write outside that range.

### Element Access

Access elements with `.get()` and modify them with `.set()`. An index the compiler can prove inside
the fixed array makes the access total: it cannot fail, so it is written bare, and a `try` on it is
refused (E3944).

```text
let value = v.get(0)
v.set(0, value: 42)
```

An index is proven when it is a known constant inside `0 to N-1` (a literal, a `let` bound to one, or
a folded expression such as `countof(Vec3) - 1`), or when its declared ranged type lies inside
`0 to N-1`:

```text
typealias Slot = int(0 to 2) implements ElementIndex

function middle(v Vec3, at Slot) returns Int
  return v.get(at)
end 'middle'
```

A constant index at or past the size is refused at compile time (E3005). Any other index — an
`ElementIndex` or `Count` parameter, a loop variable, a call result, an index inside a generic body over
`Self` — may be out of range at run time, so the access throws `ArrayError.indexOutOfBounds` and needs
`try` (E3057 without it):

```text
let value = try v.get(i) otherwise 0
try v.set(i, value: 42) otherwise ignore
```

### Size and Count

The `.count()` method always returns the fixed size of the fixed array:

```text
typealias Int = int(i64.min to i64.max)
typealias Vec4 = FixedArray with 4 Int
let v = Vec4.create()
let n = v.count()  // always 4
```

### Storage

A fixed array of a constant size that a function only reads and writes lives in the function's frame and allocates
nothing. Any other fixed array is a three-word record whose elements share its allocation up to 232 bytes of elements and
sit in an allocation of their own past that; the record is freed with its owner.

### Use Cases

Fixed arrays are ideal for:
- Small fixed-size collections (coordinates, colors, matrices)
- Performance-sensitive code where heap allocation is undesirable
- Types with a known compile-time size

```text
typealias Float = float(f64.min to f64.max)
typealias Byte = int(0 to u8.max)
typealias Point3D = FixedArray with 3 Float
typealias Color = FixedArray with 4 Byte      // RGBA
typealias Mat2x2 = FixedArray with 4 Float    // 2x2 matrix stored flat
```

### Iteration

Fixed arrays support `for-in` loops:

```text
typealias Int = int(i64.min to i64.max)
typealias Vec3 = FixedArray with 3 Int
var v = Vec3.create()
v.set(0, value: 10)
v.set(1, value: 20)
v.set(2, value: 30)

for elem in v 'loop'
  print("{elem}")
end 'loop'
```

## Tests

<!-- test: create-zero-initialized -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

function main() returns ExitCode
	let v = Vec3.create()
	return try v.get(0) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```
<!-- test: count -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec4 = FixedArray with 4 Int

function main() returns ExitCode
	let v = Vec4.create()
	return try v.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

<!-- test: set-and-get -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

function main() returns ExitCode
	var v = Vec3.create()
	v.set(0, value: 42)
	return try v.get(0) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```
<!-- test: set-all-elements -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

function main() returns ExitCode
	var v = Vec3.create()
	v.set(0, value: 10)
	v.set(1, value: 20)
	v.set(2, value: 30)
	let a = v.get(0)
	let b = v.get(1)
	let c = v.get(2)
	return try a + b + c otherwise panic("out of range")
end 'main'
```
```exitcode
60
```

<!-- test: get-out-of-bounds -->
Reading at an index beyond the fixed size that is only known at run time throws ArrayError.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec2 = FixedArray with 2 Int

function runtimeIndex(i ElementIndex) returns ElementIndex
	return i
end 'runtimeIndex'

function main() returns ExitCode
	var v = Vec2.create()
	v.set(0, value: 10)
	let result = try v.get(runtimeIndex(5)) otherwise -1
	print("{result}\n")
	return 0
end 'main'
```
```stdout
-1
```

<!-- test: error.get-at-a-constant-index-past-the-size-is-refused -->
A constant index beyond the fixed size is refused at compile time.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec2 = FixedArray with 2 Int

function main() returns ExitCode
	var v = Vec2.create()
	let result = try v.get(5) otherwise -1
	print("{result}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/fixed-array/error.get-at-a-constant-index-past-the-size-is-refused.maxon:8:25: Value 5 is outside the range of the indices of 'FixedArray with 2' (int(0 to 1))
```

<!-- test: set-out-of-bounds-throws -->
Writing at an index beyond the fixed size that is only known at run time throws ArrayError.indexOutOfBounds.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec2 = FixedArray with 2 Int

function runtimeIndex(i ElementIndex) returns ElementIndex
	return i
end 'runtimeIndex'

function main() returns ExitCode
	var v = Vec2.create()
	v.set(0, value: 10)
	try v.set(runtimeIndex(5), value: 99) otherwise 'oob'
		return 7
	end 'oob'
	return try v.get(0) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: error.set-at-a-constant-index-past-the-size-is-refused -->
A constant index beyond the fixed size is refused at compile time for a write too.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec2 = FixedArray with 2 Int

function main() returns ExitCode
	var v = Vec2.create()
	try v.set(5, value: 99) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/fixed-array/error.set-at-a-constant-index-past-the-size-is-refused.maxon:8:12: Value 5 is outside the range of the indices of 'FixedArray with 2' (int(0 to 1))
```

<!-- test: single-element -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec1 = FixedArray with 1 Int

function main() returns ExitCode
	var v = Vec1.create()
	v.set(0, value: 77)
	return try v.get(0) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
77
```

<!-- test: larger-fixed-array -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec10 = FixedArray with 10 Int

function main() returns ExitCode
	var v = Vec10.create()
	var i = 0 as Int
	while i < 10 'fill'
		v.set(i as ElementIndex, value: i * 10)
		i = i + 1
	end 'fill'
	let first = v.get(0)
	let last = v.get(9)
	return try first + last otherwise panic("out of range")
end 'main'
```
```exitcode
90
```

<!-- test: count-single -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec1 = FixedArray with 1 Int

function main() returns ExitCode
	let v = Vec1.create()
	return try v.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: overwrite-element -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

function main() returns ExitCode
	var v = Vec3.create()
	v.set(1, value: 10)
	v.set(1, value: 42)
	return try v.get(1) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: float-fixed-array -->
```maxon
typealias Float = float(f64.min to f64.max)

typealias Vec2F = FixedArray with 2 Float

function main() returns ExitCode
	var v = Vec2F.create()
	v.set(0, value: 2.5)
	v.set(1, value: 3.5)
	let a = v.get(0)
	let b = v.get(1)
	return try trunc(a + b) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
6
```

<!-- test: byte-fixed-array -->
```maxon

typealias Byte = int(0 to u8.max)

typealias ByteVec4 = FixedArray with 4 Byte

function main() returns ExitCode
	var v = ByteVec4.create()
	v.set(0, value: 10)
	v.set(1, value: 20)
	v.set(2, value: 30)
	v.set(3, value: 40)
	let a = v.get(0)
	let b = v.get(3)
	return try (a + b) as ExitCode otherwise panic("a + b is not an exit code")
end 'main'
```
```exitcode
50
```

<!-- test: pass-to-function -->
```maxon

typealias Integer = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Integer

function sum(v Vec3) returns Integer
	let a = v.get(0)
	let b = v.get(1)
	let c = v.get(2)
	return try a + b + c otherwise panic("out of range")
end 'sum'

function main() returns ExitCode
	var v = Vec3.create()
	v.set(0, value: 10)
	v.set(1, value: 20)
	v.set(2, value: 12)
	return try sum(v) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: return-from-function -->
```maxon

typealias Integer = int(i64.min to i64.max)

typealias Vec2 = FixedArray with 2 Integer

function makeVec(a Integer, b Integer) returns Vec2
	var v = Vec2.create()
	v.set(0, value: a)
	v.set(1, value: b)
	return v
end 'makeVec'

function main() returns ExitCode
	let v = makeVec(30, b: 12)
	let a = v.get(0)
	let b = v.get(1)
	return try a + b otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: iterate -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec4 = FixedArray with 4 Int

function main() returns ExitCode
	var v = Vec4.create()
	v.set(0, value: 1)
	v.set(1, value: 2)
	v.set(2, value: 3)
	v.set(3, value: 4)
	var sum = 0 as Int
	for elem in v 'loop'
		sum = try sum + elem otherwise panic("out of range")
	end 'loop'
	return try sum as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
10
```

<!-- test: let-fixed-array-read -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

function makeVec() returns Vec3
	var v = Vec3.create()
	v.set(0, value: 10)
	v.set(1, value: 20)
	v.set(2, value: 12)
	return v
end 'makeVec'

function main() returns ExitCode
	let v = makeVec()
	let a = v.get(0)
	let b = v.get(1)
	let c = v.get(2)
	return try a + b + c otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: from-array-literal -->
```maxon
function main() returns ExitCode
	let v = FixedArray from [10, 20, 30]
	return v.get(0)
end 'main'
```
```exitcode
10
```

<!-- test: from-array-literal-sum -->
```maxon
function main() returns ExitCode
	let v = FixedArray from [10, 20, 30]
	let a = v.get(0)
	let b = v.get(1)
	let c = v.get(2)
	return a + b + c
end 'main'
```
```exitcode
60
```

<!-- test: from-array-literal-float -->
```maxon
function main() returns ExitCode
	let v = FixedArray from [1.5, 2.5]
	let a = v.get(0)
	let b = v.get(1)
	return try trunc(a + b) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

<!-- test: from-array-literal-iterate -->
```maxon
function main() returns ExitCode
	let v = FixedArray from [1, 2, 3, 4]
	var sum = 0 as FullRangeInt
	for elem in v 'loop'
		sum = try sum + elem otherwise panic("out of range")
	end 'loop'
	return try sum as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
10
```

<!-- test: from-array-literal-single -->
```maxon
function main() returns ExitCode
	let v = FixedArray from [99]
	return v.get(0)
end 'main'
```
```exitcode
99
```

<!-- test: from-literal-typealias-compatible -->
The inferred type from a literal is compatible with a typealias of the same element type and size.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Integer

function sum(v Vec3) returns Integer
	let a = v.get(0)
	let b = v.get(1)
	let c = v.get(2)
	return try a + b + c otherwise panic("out of range")
end 'sum'

function main() returns ExitCode
	var v = Vec3.create()
	v.set(0, value: 10)
	v.set(1, value: 20)
	v.set(2, value: 12)
	return try sum(v) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: accumulate-sum -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec5 = FixedArray with 5 Int

function main() returns ExitCode
	var v = Vec5.create()
	v.set(0, value: 1)
	v.set(1, value: 2)
	v.set(2, value: 3)
	v.set(3, value: 4)
	v.set(4, value: 5)
	var sum = 0 as Int
	var i = 0 as Count
	while i < v.count() 'loop'
		sum = try sum + (v.get(i)) otherwise panic("out of range")
		i = i + 1
	end 'loop'
	return try sum as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
15
```

<!-- test: bool-fixed-array-cross-byte -->
```maxon
typealias Bits16 = FixedArray with 16 bool

function main() returns ExitCode
	var v = Bits16.create()
	v.set(0, value: true)
	v.set(3, value: true)
	v.set(8, value: true)
	v.set(15, value: true)
	var count = 0 as FullRangeInt
	var i = 0 as Count
	while i < v.count() 'scan'
		let bit = v.get(i)
		if bit 'isSet'
			count = try count + 1 otherwise panic("out of range")
		end 'isSet'
		i = i + 1
	end 'scan'
	return try count as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

<!-- test: bool-fixed-array-overwrite-clear -->
```maxon
typealias Bits8 = FixedArray with 8 bool

function main() returns ExitCode
	var v = Bits8.create()
	v.set(2, value: true)
	v.set(5, value: true)
	v.set(2, value: false)
	let a = v.get(2)
	let b = v.get(5)
	var r = 0 as FullRangeInt
	if not a 'cleared'
		r = r + 1
	end 'cleared'
	if b 'stillSet'
		r = r + 10
	end 'stillSet'
	return r
end 'main'
```
```exitcode
11
```

<!-- test: bool-fixed-array-from-literal -->
```maxon
function main() returns ExitCode
	let v = FixedArray from [true, false, true, true, false, true, false, false, true]
	var count = 0 as FullRangeInt
	for bit in v 'each'
		if bit 'isSet'
			count = try count + 1 otherwise panic("out of range")
		end 'isSet'
	end 'each'
	return try count as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

## The Size Is Part of the Type

A `FixedArray with 3 Int` and a `FixedArray with 4 Int` are two types, wherever they are reached from: a
declared alias, a field of a generic type, or a synthesized instance nothing has named.

<!-- test: capacity-is-part-of-instance-identity -->
The size is part of the type, so a generic type's capacity-4 field must keep that capacity
rather than adopting a declared `FixedArray with 3` alias that happens to share its element type.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

type Holder uses Element where Element implements Copyable
	typealias Slot = FixedArray with 4 Element
	var slot as Slot

	static function create(consumes value Element) returns Self
		return Self{slot: Slot.create(value: value)}
	end 'create'

	function size() returns Int
		return slot.count()
	end 'size'
end 'Holder'

typealias IntHolder = Holder with Int

function main() returns ExitCode
	let v = Vec3.create()
	let h = IntHolder.create(0)
	return try ((v.count() as Int) + h.size()) as ExitCode otherwise panic("a small value")
end 'main'
```
```exitcode
7
```

<!-- test: distinct-capacities-are-distinct-instances -->
Two generic types whose fields differ only in capacity must not collapse onto one instance,
even when nothing in the project declares a name for either.
```maxon
typealias Int = int(i64.min to i64.max)

type Holder4 uses Element where Element implements Copyable
	typealias Slot4 = FixedArray with 4 Element
	var quad as Slot4

	static function create(consumes value Element) returns Self
		return Self{quad: Slot4.create(value: value)}
	end 'create'

	function size() returns Int
		return quad.count()
	end 'size'
end 'Holder4'

type Holder7 uses Element where Element implements Copyable
	typealias Slot7 = FixedArray with 7 Element
	var septet as Slot7

	static function create(consumes value Element) returns Self
		return Self{septet: Slot7.create(value: value)}
	end 'create'

	function size() returns Int
		return septet.count()
	end 'size'
end 'Holder7'

typealias IntHolder4 = Holder4 with Int

typealias IntHolder7 = Holder7 with Int

function main() returns ExitCode
	let a = IntHolder4.create(0)
	let b = IntHolder7.create(0)
	return try (try a.size() * 10 + b.size() otherwise panic("a small size")) as ExitCode otherwise panic("a small value")
end 'main'
```
```exitcode
47
```

<!-- test: error.wrong-size-fixed-array-argument -->
The size is part of the type, so a differently-sized fixed array is not a widening — it is a different
type, and passing one where the other is declared is refused rather than silently accepted.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

typealias Vec4 = FixedArray with 4 Int

function wants4(v Vec4) returns Int
	return v.count()
end 'wants4'

function main() returns ExitCode
	var v = Vec3.create()
	return wants4(v)
end 'main'
```
```maxoncstderr
error E3005: specs/fixed-array/error.wrong-size-fixed-array-argument.maxon:14:9: argument type mismatch for 'v': expected 'Vec4', got 'Vec3'
```

<!-- test: error.same-size-aliases-are-two-brands -->
Two names for one size are one INSTANCE under two brands, and the brand is the type: a `Triple` does
not reach a `Vec3` parameter unasked (`nominal-generic-alias.md`).
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

typealias Triple = FixedArray with 3 Int

function first(v Vec3) returns Int
	return v.get(0)
end 'first'

function main() returns ExitCode
	var t = Triple.create()
	t.set(0, value: 21)
	let f = first(t)
	print("{f} {t.count()}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/fixed-array/error.same-size-aliases-are-two-brands.maxon:15:10: argument type mismatch for 'v': expected 'Vec3', got 'Triple'
```

<!-- test: same-size-aliases-cross-through-as -->
The legal twin: `t as Vec3` re-brands the same three slots, and separating the sizes has not separated
two spellings of one size.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

typealias Triple = FixedArray with 3 Int

function first(v Vec3) returns Int
	return v.get(0)
end 'first'

function main() returns ExitCode
	var t = Triple.create()
	t.set(0, value: 21)
	return try (first(t as Vec3) + (t.count() as Int)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
24
```

## Every Member Is The Declaration's, And A Member It Does Not Have Is Refused Off It

⭐⭐⭐ **THERE IS NO SYNTHESIZED ROSTER.** `create`, `count`, `get` and `set` are
`stdlib/FixedArray.maxon`'s, so there is no synthesized surface to render a sentence from, and a member a
`FixedArray` does not have is a METHOD MISS off the declaration (`E4006`), exactly as it is for a `List`
or a `Map`.

⛔⛔ **THE FIVE CASES BELOW PROBE A LANDMINE**: a fixed array with no dispatch arm of its own could fall
through to `dispatchArrayMethod` and be served the GROWABLE surface — *"a fixed-size container grown
through its own type, a WRONG ANSWER rather than a refusal"*. It is defused, and by construction rather
than by luck: `dispatchMethodOnReceiver`'s array arm tests `isArrayInstanceAt`, which reads the base NAME,
and a `FixedArray`'s base is not an `Array`'s. All five growth spellings are pinned.

<!-- test: error.push-is-refused-off-the-declaration -->
The spelling `W86` named first, and the one a hijacked receiver would have ANSWERED rather than refused.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

function main() returns ExitCode
	var v = Vec3.create()
	v.push(4)
	return v.count()
end 'main'
```
```maxoncstderr
error E4006: specs/fixed-array/error.push-is-refused-off-the-declaration.maxon:8:4: Type 'FixedArray' has no method named 'push'
```

<!-- test: error.resize-is-refused-off-the-declaration -->
The growth spelling that, served, would let `resize(9)` then `count()` answer **9** — a three-element
type grown to nine with no diagnostic.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

function main() returns ExitCode
	var v = Vec3.create()
	v.resize(9)
	return v.count()
end 'main'
```
```maxoncstderr
error E4006: specs/fixed-array/error.resize-is-refused-off-the-declaration.maxon:8:4: Type 'FixedArray' has no method named 'resize'
```

<!-- test: error.clear-is-refused-off-the-declaration -->
`clear` empties the record. A fixed-size container whose `count()` could reach 0 is not fixed.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

function main() returns ExitCode
	var v = Vec3.create()
	v.clear()
	return v.count()
end 'main'
```
```maxoncstderr
error E4006: specs/fixed-array/error.clear-is-refused-off-the-declaration.maxon:8:4: Type 'FixedArray' has no method named 'clear'
```

<!-- test: error.insert-is-refused-off-the-declaration -->
⚠ **`insert` AND `remove` ARE REFUSED WITHOUT BEING LISTED ANYWHERE.** Neither is declared, so neither
is served — no typed-out list of refused members exists to drift.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

function main() returns ExitCode
	var v = Vec3.create()
	try v.insert(0, value: 4) otherwise panic("insert")
	return v.count()
end 'main'
```
```maxoncstderr
error E4006: specs/fixed-array/error.insert-is-refused-off-the-declaration.maxon:8:8: Type 'FixedArray' has no method named 'insert'
```

<!-- test: error.remove-is-refused-off-the-declaration -->
The second of that pair, and the one that SHRINKS.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

function main() returns ExitCode
	var v = Vec3.create()
	return try v.remove(0) otherwise 0
end 'main'
```
```maxoncstderr
error E4006: specs/fixed-array/error.remove-is-refused-off-the-declaration.maxon:8:15: Type 'FixedArray' has no method named 'remove'
```

<!-- test: error.a-bare-growth-call-inside-an-extension-body-is-refused -->
⛔⛔ **THE SECOND ENTRANCE `W86`'s LANDMINE COULD HAVE COME IN BY, AND IT IS SHUT FOR A DIFFERENT REASON
FROM THE FIVE ABOVE.** `implicitSelfTakesTheArrayRoster` gives a BARE call inside a container's own body
the ARRAY roster, which is what makes `stdlib/Array.maxon`'s own `containsSequence(sequence)` reach `get`. Its gate
is `declarationIsTheManagedRecord` — the GROWABLE record's declaration and not
`declarationsValueIsTheManagedRecord`, which is the `or` that also admits the sized one — so an
`extension FixedArray` body does not take that roster and a bare `push` resolves as an ordinary sibling call to
a method nothing declares.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

extension FixedArray
	function grow() returns Int
		push(4)
		return 0
	end 'grow'
end 'FixedArray'

function main() returns ExitCode
	var v = Vec3.create()
	return try v.grow() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3004: specs/fixed-array/error.a-bare-growth-call-inside-an-extension-body-is-refused.maxon:8:3: call to undefined function 'push'
```

<!-- test: error.an-extension-of-a-fixed-array-has-no-buffer-to-push-onto -->
<!-- tier: stdlib -->
An `extension FixedArray` reaches no buffer: the bare `managed` is an unknown name, so nothing lengthens the fixed array from there.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

extension FixedArray
	function grow() returns Int
		managed.push(4)
		return 0
	end 'grow'
end 'FixedArray'

function main() returns ExitCode
	var v = Vec3.create()
	return try v.grow() as ExitCode otherwise panic("a small value")
end 'main'
```
```maxoncstderr
error E2004: <fragment>:8:3: Undefined variable 'managed'
```

## The Members Are Declared FUNCTIONS, Which Is A Thing A Dispatch Arm Cannot Be

⭐⭐⭐ **THE DIFFERING-DECLARATIONS CONTROL, IN THE SUITE.** A compiler-served dispatch arm for `count`,
`get` or `set` would give the same ANSWERS the declared members give, which makes a value-COMPARING
control impossible to write: both roads answer 42. What separates them is not the value but the KIND of
thing that produced it. A dispatch arm is reachable through
one syntax and nothing else; a declared method is a function of the program, and Maxon lets an instance
method be named statically with its receiver as the first argument (`Adder.bump(a)`, which
`parseQualifiedCall`'s header settles as legal). **`FixedArray.get(v, index: 1)` therefore cannot compile while
`get` is a dispatch arm — there is no such function to call — and it is a RUNTIME ANSWER rather than a
message text.**

⚠ It also exercises the corpus body end to end: sabotaging `stdlib/FixedArray.maxon`'s `get` to `throw
ArrayError.indexOutOfBounds` turns this case red where the intact declaration answers 42, which is the
control `stdlib-loading.md` runs for a stdlib module.

<!-- test: the-members-are-functions-and-answer-to-their-static-spelling -->
Both declared accessors, named statically, with the receiver passed as the first argument and the
declaration's own `index:`/`value:` labels on the rest. The index is not proven, so both calls reach the
declared bodies.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

function runtimeIndex(i ElementIndex) returns ElementIndex
	return i
end 'runtimeIndex'

function main() returns ExitCode
	var v = Vec3.create()
	try FixedArray.set(v, index: runtimeIndex(1), value: 41) otherwise panic("set")
	return try (try FixedArray.get(v, index: runtimeIndex(1)) otherwise 0) + 1 otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: the-static-spelling-at-a-proven-index-needs-no-try -->
The static spelling is the same call, so a proven index makes it total as well.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

function main() returns ExitCode
	var v = Vec3.create()
	FixedArray.set(v, index: 1, value: 41)
	return try FixedArray.get(v, index: 1) + 1 otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: the-count-is-a-function-too -->
The same for `count`, which had no arguments at all to tell the two roads apart by — so the static spelling
is the whole of the difference. Under the dispatch arm it folded to a literal at the CALL and `FixedArray.count`
named nothing.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec5 = FixedArray with 5 Int

function main() returns ExitCode
	let v = Vec5.create()
	return try FixedArray.count(v) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

## A `let` Fixed Array Is Not Written Through

`set` takes `mutates self`, so a write through a `let` is refused at the write, whether `create()` or a literal built it.
A `var` is written, and the write reaches the array.

<!-- test: a-write-through-a-let-fixed-array-reaches-the-record -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

function main() returns ExitCode
	var v = Vec3.create()
	v.set(0, value: 7)
	return try v.get(0) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: error.a-write-through-a-let-fixed-array-literal-is-refused-at-the-write -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

function main() returns ExitCode
	let v = Vec3 from [1, 2, 3]
	v.set(0, value: 7)
	return try v.get(0) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2013: <fragment>:8:2: 'v' cannot be changed because 'v' is a let; declare it with 'var'
```

## A Fixed Array Global Takes The Declared Generic's Road

⭐⭐ **THE DECLARED GENERIC'S ROAD, NOT THE BUILTIN ARM.** With `create` declared,
`instanceCreateIsDeclared` routes a top-level `var g = Vec3.create()` through
`requireDeclaredGenericGlobalCreate` rather than `containerCreateCall`'s BUILTIN arm (a runtime
`__managed_create_fixed` handed the strides it cannot look up, which sizes the
record). Its three premises are the ones
[top-level-factory-globals](top-level-factory-globals.md) pins for every declared generic: the `create()`
must EXIST, be NAMEABLE from its declaring file, and return `Self`. `__module_init` then emits a bare
`call FixedArray.create` with no stamps at all, and the record it hands back is already published.

## The Fixed Size Is The Bound

A fixed array of three elements refuses index 3 whichever way it was built: `create()` and a literal each state the size
in the type, so a write or a read at the size is refused at run time and `count()` stays 3.

<!-- test: a-write-past-the-fixed-size-is-refused-however-the-fixed-array-was-built -->
Both fixed arrays hold three elements and both refuse index 3. The index is laundered through a call so no
constant is in the compiler's hands at the write — what is under test is the RUNTIME bound, and a folded
index would be answering a different question.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

function runtimeIndex(n Int) returns Int
	return n
end 'runtimeIndex'

function main() returns ExitCode
	let at = try runtimeIndex(3) as ElementIndex otherwise panic("three is an index")
	var made = Vec3.create()
	var lit = (Vec3 from [1, 2, 3]).clone()
	var refused = 0 as Int
	try made.set(at, value: 99) otherwise 'madePastEnd'
		refused = refused + 1
	end 'madePastEnd'
	try lit.set(at, value: 99) otherwise 'litPastEnd'
		refused = refused + 1
	end 'litPastEnd'
	let madeRead = try made.get(at) otherwise -1
	print("refused={refused} madeRead={madeRead} madeCount={made.count()} litCount={lit.count()}\n")
	return refused as ExitCode
end 'main'
```
```exitcode
2
```
```stdout
refused=2 madeRead=-1 madeCount=3 litCount=3
```

## A Published Slot Must Be A Value At Every Instantiation

A `FixedArray with <N> <type parameter>` in a generic body is created once for every instantiation, and `create()` fills
every slot with zero. A generic body is checked once, so `create()` of such an array is refused (E3106) whatever the
instances are. A body that starts its fixed array with `create(value: v)` writes every slot, so it is admitted; the value comes
in as a `consumes` parameter, and the type parameter is bound by `Copyable` so that reads can `clone()` it. A concrete
managed or zero-excluding element is refused at its own `create()` (`error.a-concrete-managed-element-is-refused`).

<!-- test: a-fixed-array-field-in-a-generic-body-round-trips-its-elements -->
A generic body drives `set` and `get`: a written slot reads back, an unwritten slot reads back the value the holder was
created with, and the count is unchanged by the writes: `a=10 b=7 zero=0 count=4`, exit 17.
```maxon
typealias Int = int(i64.min to i64.max)

type Holder uses Element where Element implements Copyable
	typealias Slot = FixedArray with 4 Element
	var slot as Slot

	static function create(consumes value Element) returns Self
		return Self{slot: Slot.create(value: value)}
	end 'create'

	function put(mutates self, index Int, consumes value Element)
		let at = try index as ElementIndex otherwise panic("put")
		try slot.set(at, value: value) otherwise panic("put")
	end 'put'

	function at(index Int) returns Element
		let at = try index as ElementIndex otherwise panic("at")
		return (try slot.get(at) otherwise panic("at")).clone()
	end 'at'

	function size() returns Int
		return slot.count()
	end 'size'
end 'Holder'

typealias IntHolder = Holder with Int

function main() returns ExitCode
	var h = IntHolder.create(0)
	h.put(0, value: 10)
	h.put(3, value: 7)
	print("a={h.at(0)} b={h.at(3)} zero={h.at(1)} count={h.size()}\n")
	return try (try h.at(0) + h.at(3) otherwise panic("a small sum")) as ExitCode otherwise panic("a small value")
end 'main'
```
```exitcode
17
```
```stdout
a=10 b=7 zero=0 count=4
```

<!-- test: error.a-managed-instantiation-of-a-fixed-array-field-is-refused -->
A type parameter can be instantiated at a managed type, whose zero is not a value, so a `create()` over one is refused (E3106) at the `create()` that would publish its slots — not at the instantiation, and not at run time. A managed element starts from `create(n, value:)` instead.

⚠ **THE REFUSAL IS A STATED POSITION RATHER THAN AN OVERSIGHT.** A zeroed slot is a value for a trivial element and a NULL for a managed one, so the shared body's `create()` could publish an array whose `count()` answers 4 while every `get` reports an empty slot. This extends the position the compiler holds for a CONCRETE managed element (see `error.a-concrete-managed-element-is-refused` below) to the instantiated case, so the two arms of one rule agree.
```maxon
typealias Int = int(i64.min to i64.max)

type Holder uses Element
	typealias Slot = FixedArray with 4 Element
	var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.create()}
	end 'create'

	function size() returns Int
		return slot.count()
	end 'size'
end 'Holder'

typealias StrHolder = Holder with String

function main() returns ExitCode
	var h = StrHolder.create()
	return try h.size() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3106: specs/fixed-array/error.a-managed-instantiation-of-a-fixed-array-field-is-refused.maxon:9:21: 'FixedArray.create' cannot publish slots of a type parameter: 'Element' may be instantiated with a type that has no zero value (a managed type, an enum or union whose raw values include no 0, or a ranged alias that excludes 0), and every slot is zero. Create it with 'create(value: v)', or hold the elements in an 'Array' and append with 'push(value)'
```

<!-- test: error.an-enum-instantiation-whose-raw-values-exclude-zero-refuses-a-fixed-array-field -->
The shared body publishes zeroed slots for every instantiation, so an instantiation at an enum whose raw values exclude 0 refuses it as a concrete `FixedArray with 4 Level` is refused.
```maxon
typealias Int = int(i64.min to i64.max)

enum Level
	low = 10
	high = 20
end 'Level'

type Holder uses Element
	typealias Slot = FixedArray with 4 Element
	var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.create()}
	end 'create'

	function size() returns Int
		return slot.count()
	end 'size'
end 'Holder'

typealias LevelHolder = Holder with Level

function main() returns ExitCode
	var h = LevelHolder.create()
	return try h.size() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3106: specs/fixed-array/error.an-enum-instantiation-whose-raw-values-exclude-zero-refuses-a-fixed-array-field.maxon:14:21: 'FixedArray.create' cannot publish slots of a type parameter: 'Element' may be instantiated with a type that has no zero value (a managed type, an enum or union whose raw values include no 0, or a ranged alias that excludes 0), and every slot is zero. Create it with 'create(value: v)', or hold the elements in an 'Array' and append with 'push(value)'
```

<!-- test: error.a-zero-excluding-alias-instantiation-refuses-a-fixed-array-field -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias Percent = int(1 to 100)

type Holder uses Element
	typealias Slot = FixedArray with 4 Element
	var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.create()}
	end 'create'

	function size() returns Int
		return slot.count()
	end 'size'
end 'Holder'

typealias PercentHolder = Holder with Percent

function main() returns ExitCode
	var h = PercentHolder.create()
	return try h.size() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3106: specs/fixed-array/error.a-zero-excluding-alias-instantiation-refuses-a-fixed-array-field.maxon:11:21: 'FixedArray.create' cannot publish slots of a type parameter: 'Element' may be instantiated with a type that has no zero value (a managed type, an enum or union whose raw values include no 0, or a ranged alias that excludes 0), and every slot is zero. Create it with 'create(value: v)', or hold the elements in an 'Array' and append with 'push(value)'
```

<!-- test: an-enum-instantiation-with-a-zero-case-keeps-a-fixed-array-field -->
```maxon
typealias Int = int(i64.min to i64.max)

enum Gauge
	idle = 0
	busy = 5
end 'Gauge'

type Holder uses Element where Element implements Copyable
	typealias Slot = FixedArray with 4 Element
	var slot as Slot

	static function create(consumes value Element) returns Self
		return Self{slot: Slot.create(value: value)}
	end 'create'

	function size() returns Int
		return slot.count()
	end 'size'
end 'Holder'

typealias GaugeHolder = Holder with Gauge

function main() returns ExitCode
	let h = GaugeHolder.create(Gauge.idle)
	return try h.size() as ExitCode otherwise panic("a small value")
end 'main'
```
```exitcode
4
```

<!-- test: error.one-zero-excluding-instantiation-refuses-the-shared-body -->
The rule is existential here as it is for a managed instantiation: a trivial instantiation that admits 0 standing beside the enum does not buy the body back.
```maxon
typealias Int = int(i64.min to i64.max)

enum Level
	low = 10
	high = 20
end 'Level'

type Holder uses Element
	typealias Slot = FixedArray with 4 Element
	var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.create()}
	end 'create'

	function size() returns Int
		return slot.count()
	end 'size'
end 'Holder'

typealias IntHolder = Holder with Int

typealias LevelHolder = Holder with Level

function main() returns ExitCode
	var a = IntHolder.create()
	var b = LevelHolder.create()
	return try a.size() + b.size() otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3106: specs/fixed-array/error.one-zero-excluding-instantiation-refuses-the-shared-body.maxon:14:21: 'FixedArray.create' cannot publish slots of a type parameter: 'Element' may be instantiated with a type that has no zero value (a managed type, an enum or union whose raw values include no 0, or a ranged alias that excludes 0), and every slot is zero. Create it with 'create(value: v)', or hold the elements in an 'Array' and append with 'push(value)'
```

<!-- test: a-fixed-array-literal-publishes-no-zero-slot -->
A `FixedArray from [..]` writes every slot, so an enum whose raw values exclude 0 is accepted as its element, where `Level.create()` over the same element is refused.
```maxon
enum Level
	low = 10
	high = 20
end 'Level'

typealias Pair = FixedArray with 2 Level

function main() returns ExitCode
	let literal = FixedArray from [Level.low, Level.high]
	let named = Pair from [Level.high, Level.low]
	print("{literal.get(1).name} {named.get(0).name}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
high high
```

<!-- test: error.a-contested-alias-instantiation-that-excludes-zero-refuses-a-fixed-array-field -->
`Count` is the standard library's `int(0 to u64.max)`, which admits 0, and this program declares its own `Count` that does not. The program's instantiation means its own declaration, so the body is refused although the library's declaration of the name admits 0.
```maxon
typealias Count = int(1 to 9)

type Holder uses Element
	typealias Slot = FixedArray with 4 Element
	var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.create()}
	end 'create'

	function size() returns Count
		return 4
	end 'size'
end 'Holder'

typealias CountHolder = Holder with Count

function main() returns ExitCode
	var h = CountHolder.create()
	return h.size() as ExitCode
end 'main'
```
```maxoncstderr
error E3106: specs/fixed-array/error.a-contested-alias-instantiation-that-excludes-zero-refuses-a-fixed-array-field.maxon:9:21: 'FixedArray.create' cannot publish slots of a type parameter: 'Element' may be instantiated with a type that has no zero value (a managed type, an enum or union whose raw values include no 0, or a ranged alias that excludes 0), and every slot is zero. Create it with 'create(value: v)', or hold the elements in an 'Array' and append with 'push(value)'
```

<!-- test: error.a-library-tier-fixed-array-field-is-refused-for-a-zero-excluding-instantiation -->
<!-- tier: stdlib -->
The refusal of a `FixedArray with N <type parameter>` field holds in every tier.
```maxon
typealias Int = int(i64.min to i64.max)

enum Level
	low = 10
	high = 20
end 'Level'

type Holder uses Element
	typealias Slot = FixedArray with 4 Element
	var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.create()}
	end 'create'

	function size() returns Int
		return slot.count()
	end 'size'
end 'Holder'

typealias LevelHolder = Holder with Level

function main() returns ExitCode
	var h = LevelHolder.create()
	return try h.size() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3106: specs/fixed-array/error.a-library-tier-fixed-array-field-is-refused-for-a-zero-excluding-instantiation.maxon:14:21: 'FixedArray.create' cannot publish slots of a type parameter: 'Element' may be instantiated with a type that has no zero value (a managed type, an enum or union whose raw values include no 0, or a ranged alias that excludes 0), and every slot is zero. Create it with 'create(value: v)', or hold the elements in an 'Array' and append with 'push(value)'
```

<!-- test: error.a-nested-generic-instantiation-refuses-the-inner-fixed-array-field -->
`Outer` holds a `Holder with T` and is itself instantiated at `Level`; the only `Holder` row that exists is the one `Outer with Level` substitutes into its inner alias, which no author wrote.
```maxon
typealias Int = int(i64.min to i64.max)

enum Level
	low = 10
	high = 20
end 'Level'

type Holder uses Element
	typealias Slot = FixedArray with 4 Element
	var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.create()}
	end 'create'

	function size() returns Int
		return slot.count()
	end 'size'
end 'Holder'

type Outer uses Item
	typealias Inner = Holder with Item
	var inner as Inner

	static function create() returns Self
		return Self{inner: Inner.create()}
	end 'create'

	function size() returns Int
		return inner.size()
	end 'size'
end 'Outer'

typealias LevelOuter = Outer with Level

function main() returns ExitCode
	var o = LevelOuter.create()
	return try o.size() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3106: specs/fixed-array/error.a-nested-generic-instantiation-refuses-the-inner-fixed-array-field.maxon:14:21: 'FixedArray.create' cannot publish slots of a type parameter: 'Element' may be instantiated with a type that has no zero value (a managed type, an enum or union whose raw values include no 0, or a ranged alias that excludes 0), and every slot is zero. Create it with 'create(value: v)', or hold the elements in an 'Array' and append with 'push(value)'
```

<!-- test: error.one-managed-instantiation-refuses-the-shared-body -->
The body is compiled ONCE and serves every instantiation, so the rule is EXISTENTIAL: one managed
instantiation refuses it, and a trivial instantiation standing beside it does not buy it back.
```maxon
typealias Int = int(i64.min to i64.max)

type Holder uses Element
	typealias Slot = FixedArray with 4 Element
	var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.create()}
	end 'create'

	function size() returns Int
		return slot.count()
	end 'size'
end 'Holder'

typealias IntHolder = Holder with Int

typealias StrHolder = Holder with String

function main() returns ExitCode
	var a = IntHolder.create()
	var b = StrHolder.create()
	return try a.size() + b.size() otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3106: specs/fixed-array/error.one-managed-instantiation-refuses-the-shared-body.maxon:9:21: 'FixedArray.create' cannot publish slots of a type parameter: 'Element' may be instantiated with a type that has no zero value (a managed type, an enum or union whose raw values include no 0, or a ranged alias that excludes 0), and every slot is zero. Create it with 'create(value: v)', or hold the elements in an 'Array' and append with 'push(value)'
```

<!-- test: error.a-managed-instantiation-another-file-reaches-refuses-the-shared-body-holder-first -->
The same rule when the managed instantiation is written nowhere: `Holder with String` exists only because a
SECOND file builds an `Outer with String`, whose field is a `Holder` over `Outer`'s own parameter. The body is
refused whichever file is parsed first — an instantiation is a fact about the program, not about the files
parsed before the body.
```maxon
// --- file: a_holder.maxon
export typealias Int = int(i64.min to i64.max)

export type Holder uses T
	typealias Slot = FixedArray with 4 T
	var slot as Slot

	export static function create() returns Self
		return Self{slot: Slot.create()}
	end 'create'

	export function size() returns Int
		return slot.count()
	end 'size'
end 'Holder'

export type Outer uses T
	var holder as Holder

	export static function create() returns Self
		return Self{holder: Holder.create()}
	end 'create'

	export function size() returns Int
		return holder.size()
	end 'size'
end 'Outer'

// --- file: b_use.maxon
typealias StrOuter = Outer with String

function main() returns ExitCode
	var o = StrOuter.create()
	return try o.size() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3106: specs/fixed-array/error.a-managed-instantiation-another-file-reaches-refuses-the-shared-body-holder-first.maxon:10:21: 'FixedArray.create' cannot publish slots of a type parameter: 'T' may be instantiated with a type that has no zero value (a managed type, an enum or union whose raw values include no 0, or a ranged alias that excludes 0), and every slot is zero. Create it with 'create(value: v)', or hold the elements in an 'Array' and append with 'push(value)'
```

<!-- test: error.a-managed-instantiation-another-file-reaches-refuses-the-shared-body-use-first -->
```maxon
// --- file: a_use.maxon
typealias StrOuter = Outer with String

function main() returns ExitCode
	var o = StrOuter.create()
	return try o.size() as ExitCode otherwise panic("out of range")
end 'main'

// --- file: b_holder.maxon
export typealias Int = int(i64.min to i64.max)

export type Holder uses T
	typealias Slot = FixedArray with 4 T
	var slot as Slot

	export static function create() returns Self
		return Self{slot: Slot.create()}
	end 'create'

	export function size() returns Int
		return slot.count()
	end 'size'
end 'Holder'

export type Outer uses T
	var holder as Holder

	export static function create() returns Self
		return Self{holder: Holder.create()}
	end 'create'

	export function size() returns Int
		return holder.size()
	end 'size'
end 'Outer'
```
```maxoncstderr
error E3106: specs/fixed-array/error.a-managed-instantiation-another-file-reaches-refuses-the-shared-body-use-first.maxon:18:21: 'FixedArray.create' cannot publish slots of a type parameter: 'T' may be instantiated with a type that has no zero value (a managed type, an enum or union whose raw values include no 0, or a ranged alias that excludes 0), and every slot is zero. Create it with 'create(value: v)', or hold the elements in an 'Array' and append with 'push(value)'
```

<!-- test: a-fixed-array-in-an-extension-body-over-an-associated-type -->
The construct reached from its third position, which sources its layout
descriptor differently from the other two: an `extension` body has no `uses` clause of its own and is
scanned in its target's scope, so the descriptor a `Slot.create(value: seed)` reads there is reserved through the
interface's parameter rather than a struct's. The refusal above is a REFUSAL, and a refusal that fires
everywhere proves only that nothing works — this is the capability half, at the position the two cases
above do not stand in. `Element` is `Copyable`, which `create(value:)` asks for, and no requirement of `Sized`
returns it by value, so it stands only for types that hold no borrow, as `FixedArray`'s element does: `4 + 1`.
```maxon
typealias Int = int(i64.min to i64.max)

interface Sized uses Element where Element implements Copyable
	typealias Slot = FixedArray with 4 Element
	function tally() returns Int
end 'Sized'

extension Sized
	function tallyTwice(seed Element) returns Int
		let v = Slot.create(value: seed.clone())
		return try (v.count() as Int) + tally() otherwise panic("out of range")
	end 'tallyTwice'
end 'Sized'

type Bag uses Element implements Sized with Element where Element implements Copyable
	typealias Slot = FixedArray with 4 Element
	var n as Int

	static function create() returns Self
		return Self{n: 1}
	end 'create'

	function tally() returns Int
		return n
	end 'tally'
end 'Bag'

typealias IntBag = Bag with Int

function main() returns ExitCode
	let b = IntBag.create()
	return try b.tallyTwice(9) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: error.a-concrete-managed-element-is-refused -->
The CONCRETE half of the same invariant. A `String` has no zero value, so `Vec2.create()` over `FixedArray with 2 String` is E3106 and the array starts from `create(value: v)` instead.
```maxon
typealias Vec2 = FixedArray with 2 String

function main() returns ExitCode
	var v = Vec2.create()
	return v.count()
end 'main'
```
```maxoncstderr
error E3106: <fragment>:5:10: 'FixedArray.create' cannot publish slots of 'String': every slot is zero and zero is not a value of 'String'
```

<!-- test: error.a-service-handle-element-is-refused -->
A `<Service>.handle` is a pointer to a cown box, so `Slots.create()` would publish null handles that a send dereferences. It is refused as a `String` is, and the array starts from `create(value: h)` instead.
```maxon
typealias Digit = int(0 to 9)

service Worker has stopPolicy Drain
	static function create() returns Self
		return Self{}
	end 'create'

	export function ping() returns Digit
		return 3
	end 'ping'
end 'Worker'

typealias Slots = FixedArray with 2 Worker.handle

function main() returns ExitCode
	let worker = spawn Worker.create()
	let slots = Slots.create()
	let reply = try await worker.ping() otherwise 9
	return (reply + slots.count()) as ExitCode
end 'main'
```
```maxoncstderr
error E3106: <fragment>:18:14: 'FixedArray.create' cannot publish slots of 'Worker.handle': every slot is zero and zero is not a value of 'Worker.handle'
```

<!-- test: a-service-handle-fixed-array-starts-from-a-value -->
Every slot starts as the one handle, so a send through any slot reaches the service.
```maxon
typealias Digit = int(0 to 9)

service Worker has stopPolicy Drain
	static function create() returns Self
		return Self{}
	end 'create'

	export function ping() returns Digit
		return 3
	end 'ping'
end 'Worker'

typealias Slots = FixedArray with 2 Worker.handle

function main() returns ExitCode
	let worker = spawn Worker.create()
	let slots = Slots.create(value: worker)
	let picked = slots.get(1)
	let reply = try await picked.ping() otherwise 9
	worker.stop()
	return 0 if reply == 3 else 1
end 'main'
```
```exitcode
0
```

<!-- test: error.a-handle-of-a-type-nothing-spawns-is-an-unknown-fixed-array-element -->
Without a `spawn` there is no `Worker.handle` to hold, so the element is an unknown type and not a type judged for a zero value.
```maxon
export typealias Digit = int(0 to 9)

type Worker
	static function create() returns Self
		return Self{}
	end 'create'

	export function ping() returns Digit
		return 3
	end 'ping'
end 'Worker'

typealias Slots = FixedArray with 2 Worker.handle

function main() returns ExitCode
	let slots = Slots.create()
	return slots.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3011: specs/fixed-array/error.a-handle-of-a-type-nothing-spawns-is-an-unknown-fixed-array-element.maxon:14:37: Unknown type 'Worker.handle': 'Worker' is no service, so nothing spawns it
```

<!-- test: error.a-fixed-array-of-an-element-with-no-zero-value-is-refused-at-create -->
Every slot of a fixed array starts as zero. A `Promise` has no zero value, so the alias over it is accepted and its `create()` is E3106.
```maxon
typealias Count = int(0 to 100)

typealias Waits = FixedArray with 2 Promise with Count

function main() returns ExitCode
	let waits = Waits.create()
	return waits.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3106: <fragment>:7:14: 'FixedArray.create' cannot publish slots of 'Promise with Count': every slot is zero and zero is not a value of 'Promise with Count'
```

## A Fixed Array Can Start From A Value, And Be Overwritten In Place

`create(n, value: v)` builds a runtime-sized fixed array whose every element starts as `v`, and a type-sized alias takes the same `value:` argument with no length (`Pair.create(value: v)`). Because every slot is written before anything can read it, the value form is legal for an element whose zero is not a value (a ranged alias that excludes 0, an enum whose raw values include no 0, a managed element such as a `String` or a record), which the plain `create` refuses with E3106. `refill(value)` writes `value` into every element of an existing fixed array and changes neither its length nor its identity.

<!-- test: create-with-a-value-fills-every-slot -->
Every slot of the four starts as `7`: `4 28`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Buf = FixedArray with Int

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function main() returns ExitCode
	let buf = Buf.create(launder(4), value: 7)
	var sum = 0 as Int
	for x in buf 'each'
		sum = try sum + x otherwise panic("out of range")
	end 'each'
	print("{buf.count()} {sum}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4 28
```

<!-- test: create-with-a-value-admits-a-ranged-element-that-excludes-zero -->
`Level` has no zero, so `Levels.create(n)` is E3106; with a value every slot is a `Level` from the start: `3 15`.
```maxon
typealias Level = int(1 to 9)

typealias Levels = FixedArray with Level

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function main() returns ExitCode
	let levels = Levels.create(launder(3), value: 5)
	var sum = 0 as Count
	for level in levels 'each'
		sum = try sum + (level as Count) otherwise panic("out of range")
	end 'each'
	print("{levels.count()} {sum}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 15
```

<!-- test: create-with-a-value-admits-an-enum-whose-raw-values-exclude-zero -->
No `Tier` has the raw value 0, and all three slots read back `high`: `3 3`.
```maxon
enum Tier
	low = 1
	high = 2
end 'Tier'

typealias Tiers = FixedArray with Tier

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function main() returns ExitCode
	let tiers = Tiers.create(launder(3), value: Tier.high)
	var highs = 0 as Count
	for tier in tiers 'each'
		if tier == Tier.high 'isHigh'
			highs = try highs + 1 otherwise panic("out of range")
		end 'isHigh'
	end 'each'
	print("{tiers.count()} {highs}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 3
```

<!-- test: a-type-sized-create-takes-a-value-and-no-length -->
The count is the type's, so only `value:` is written, and the proven indices need no `try`: `2 8`.
```maxon
typealias Level = int(1 to 9)

typealias Pair = FixedArray with 2 Level

function main() returns ExitCode
	let pair = Pair.create(value: 4)
	print("{pair.count()} {pair.get(0) + pair.get(1)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 8
```

<!-- test: create-with-a-value-packs-bools -->
Eleven bools, which cross a byte boundary, all start `true`: `11 11`.
```maxon
typealias Flags = FixedArray with bool

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function main() returns ExitCode
	let flags = Flags.create(launder(11), value: true)
	var set = 0 as Count
	for flag in flags 'each'
		if flag 'isSet'
			set = try set + 1 otherwise panic("out of range")
		end 'isSet'
	end 'each'
	print("{flags.count()} {set}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
11 11
```

<!-- test: create-with-a-value-of-count-zero-is-empty -->
A length of zero that is only known at run time builds an empty fixed array: `0`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Buf = FixedArray with Int

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function main() returns ExitCode
	let buf = Buf.create(launder(0), value: 9)
	print("{buf.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0
```

<!-- test: create-with-a-value-and-a-constant-length-is-sized -->
A constant length gives the sized type, so the proven indices are written without `try`: `4 7 7`.
```maxon
typealias Level = int(1 to 9)

typealias Levels = FixedArray with Level

function main() returns ExitCode
	let levels = Levels.create(4, value: 7)
	print("{levels.count()} {levels.get(0)} {levels.get(3)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4 7 7
```

<!-- test: error.a-value-label-inside-a-braced-argument-is-not-a-value-fill -->
A `value:` that sits inside a struct literal in the length argument labels a field, not the fill, so the plain `create` rule applies: `Level` has no zero and `Levels.create(n)` is E3106.
```maxon
typealias Level = int(1 to 9)

typealias Levels = FixedArray with Level

type Cell
	export var value as ElementIndex
	export var n as ElementIndex

	static function slots(n ElementIndex) returns Count
		let levels = Levels.create(Cell{value: 3, n: n}.n)
		return levels.count()
	end 'slots'
end 'Cell'

function main() returns ExitCode
	return try Cell.slots(2) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3106: specs/fixed-array/error.a-value-label-inside-a-braced-argument-is-not-a-value-fill.maxon:11:16: 'FixedArray.create' cannot publish slots of 'Level': every slot is zero and zero is not a value of 'Level'
```

<!-- test: error.a-value-label-inside-a-braced-argument-is-not-a-type-sized-value-fill -->
A type-sized alias states its length, so a length argument is E3194 however the argument is written, and a braced `value:` is not the fill; `Level` has no zero, so the plain `create` rule is asked first and refuses with E3106.
```maxon
typealias Level = int(1 to 9)

typealias Pair = FixedArray with 2 Level

type Cell
	export var value as ElementIndex
	export var n as ElementIndex

	static function slots(n ElementIndex) returns Count
		let pair = Pair.create(Cell{value: 1, n: n}.n)
		return pair.count()
	end 'slots'
end 'Cell'

function main() returns ExitCode
	return try Cell.slots(2) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3106: specs/fixed-array/error.a-value-label-inside-a-braced-argument-is-not-a-type-sized-value-fill.maxon:11:14: 'FixedArray.create' cannot publish slots of 'Level': every slot is zero and zero is not a value of 'Level'
```

<!-- test: refill-overwrites-every-element-in-place -->
Slots written one by one are all replaced, and the length is unchanged: `5 35`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Buf = FixedArray with Int

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function main() returns ExitCode
	var buf = Buf.create(launder(5))
	for i in 0 upto buf.count() 'fill'
		buf.set(i, value: i as Int)
	end 'fill'
	buf.refill(7)
	var sum = 0 as Int
	for x in buf 'each'
		sum = try sum + x otherwise panic("out of range")
	end 'each'
	print("{buf.count()} {sum}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5 35
```

<!-- test: refill-writes-a-value-that-is-not-zero-into-a-type-sized-array -->
`refill` reaches a type-sized fixed array too, and the new value may be any element: `3 6`.
```maxon
typealias Level = int(1 to 9)

typealias Trio = FixedArray with 3 Level

function main() returns ExitCode
	var trio = Trio.create(value: 1)
	trio.refill(2)
	print("{trio.count()} {trio.get(0) + trio.get(1) + trio.get(2)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 6
```

<!-- test: refill-of-an-empty-fixed-array-does-nothing -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias Buf = FixedArray with Int

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function main() returns ExitCode
	var buf = Buf.create(launder(0))
	buf.refill(3)
	print("{buf.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0
```

<!-- test: refill-packs-bools -->
Overwriting a fixed array of ten bools writes every one: `10 0`.
```maxon
typealias Flags = FixedArray with bool

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function main() returns ExitCode
	var flags = Flags.create(launder(10), value: true)
	flags.refill(false)
	var set = 0 as Count
	for flag in flags 'each'
		if flag 'isSet'
			set = try set + 1 otherwise panic("out of range")
		end 'isSet'
	end 'each'
	print("{flags.count()} {set}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10 0
```

<!-- test: create-with-a-value-holds-a-heap-string-in-every-slot -->
The value is built at run time, so a literal's immortality cannot hide a missing retain: every slot holds its own reference to the one string, and the program ends with nothing leaked: `3 name7,name7,name7,`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Names = FixedArray with String

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function label(n Int) returns String
	return "name{n}"
end 'label'

function main() returns ExitCode
	let names = Names.create(launder(3), value: label(7))
	var joined = ""
	for name in names 'each'
		joined = "{joined}{name},"
	end 'each'
	print("{names.count()} {joined}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 name7,name7,name7,
```

<!-- test: a-managed-element-reads-back-through-get -->
`get` hands back an element that stays valid after the slot is overwritten, because the read holds its own reference: `name1 name9`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Names = FixedArray with String

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function label(n Int) returns String
	return "name{n}"
end 'label'

function main() returns ExitCode
	var names = Names.create(launder(3), value: label(1))
	let held = (try names.get(1) otherwise "missing").clone()
	try names.set(1, value: label(9)) otherwise panic("set")
	let current = try names.get(1) otherwise "missing"
	print("{held} {current}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
name1 name9
```

<!-- test: set-over-a-live-managed-element-releases-it-once -->
Each `set` releases the element it displaces and keeps the new one, whether the displaced string is still shared with other slots or was the last holder: `name4 name5 name1 name1`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Names = FixedArray with String

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function label(n Int) returns String
	return "name{n}"
end 'label'

function main() returns ExitCode
	var names = Names.create(launder(4), value: label(1))
	try names.set(0, value: label(2)) otherwise panic("set")
	try names.set(0, value: label(3)) otherwise panic("set")
	try names.set(0, value: label(4)) otherwise panic("set")
	try names.set(1, value: label(5)) otherwise panic("set")
	let a = try names.get(0) otherwise "missing"
	let b = try names.get(1) otherwise "missing"
	let c = try names.get(2) otherwise "missing"
	let d = try names.get(3) otherwise "missing"
	print("{a} {b} {c} {d}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
name4 name5 name1 name1
```

<!-- test: refill-releases-every-old-managed-element -->
`refill` replaces every slot with the new value and releases each old one; an element read before the refill is still valid after it: `name1 name2 name2 name2`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Names = FixedArray with String

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function label(n Int) returns String
	return "name{n}"
end 'label'

function main() returns ExitCode
	var names = Names.create(launder(3), value: label(1))
	let held = (try names.get(0) otherwise "missing").clone()
	names.refill(label(2))
	var joined = ""
	for name in names 'each'
		joined = "{joined} {name}"
	end 'each'
	print("{held}{joined}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
name1 name2 name2 name2
```

<!-- test: refill-of-an-empty-managed-fixed-array-does-nothing -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias Names = FixedArray with String

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function label(n Int) returns String
	return "name{n}"
end 'label'

function main() returns ExitCode
	var names = Names.create(launder(0), value: label(1))
	names.refill(label(2))
	print("{names.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0
```

<!-- test: clone-of-a-managed-fixed-array-is-independent -->
The clone owns its own references, so writing one array leaves the other alone and each is released exactly once: `name1 name1 name8 name1`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Names = FixedArray with String

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function label(n Int) returns String
	return "name{n}"
end 'label'

function main() returns ExitCode
	let names = Names.create(launder(2), value: label(1))
	var copy = names.clone()
	try copy.set(0, value: label(8)) otherwise panic("set")
	let a = try names.get(0) otherwise "missing"
	let b = try names.get(1) otherwise "missing"
	let c = try copy.get(0) otherwise "missing"
	let d = try copy.get(1) otherwise "missing"
	print("{a} {b} {c} {d}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
name1 name1 name8 name1
```

<!-- test: a-clone-outlives-the-managed-fixed-array-it-came-from -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias Names = FixedArray with String

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function label(n Int) returns String
	return "name{n}"
end 'label'

function duplicate(n ElementIndex) returns Names
	let original = Names.create(n, value: label(6))
	return original.clone()
end 'duplicate'

function main() returns ExitCode
	let copy = duplicate(launder(2))
	print("{copy.count()} {try copy.get(1) otherwise "missing"}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 name6
```

<!-- test: with-iterator-walks-a-managed-fixed-array -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias Names = FixedArray with String

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function label(n Int) returns String
	return "name{n}"
end 'label'

function main() returns ExitCode
	var names = Names.create(launder(3), value: label(1))
	try names.set(2, value: label(3)) otherwise panic("set")
	var joined = ""
	for (iter, name) in names.enumerated() 'each'
		joined = "{joined}{iter}={name} "
	end 'each'
	print("{joined}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0=name1 1=name1 2=name3 
```

<!-- test: a-managed-fixed-array-of-count-zero-is-empty -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias Names = FixedArray with String

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function label(n Int) returns String
	return "name{n}"
end 'label'

function main() returns ExitCode
	let names = Names.create(launder(0), value: label(1))
	var seen = 0 as Int
	for _ in names 'each'
		seen = try seen + 1 otherwise panic("out of range")
	end 'each'
	print("{names.count()} {seen} {names.clone().count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0 0 0
```

<!-- test: a-type-sized-managed-fixed-array-takes-a-value-and-no-length -->
The count is the type's, so the proven indices need no `try`: `3 name4 name4 name5`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Trio = FixedArray with 3 String

function label(n Int) returns String
	return "name{n}"
end 'label'

function main() returns ExitCode
	var trio = Trio.create(value: label(4))
	trio.set(2, value: label(5))
	print("{trio.count()} {trio.get(0)} {trio.get(1)} {trio.get(2)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 name4 name4 name5
```

<!-- test: a-type-sized-managed-fixed-array-refills-and-clones -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias Trio = FixedArray with 3 String

function label(n Int) returns String
	return "name{n}"
end 'label'

function main() returns ExitCode
	var trio = Trio.create(value: label(1))
	let copy = trio.clone()
	trio.refill(label(2))
	print("{trio.get(0)} {trio.get(2)} {copy.get(0)} {copy.get(2)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
name2 name2 name1 name1
```

<!-- test: a-managed-fixed-array-literal-holds-heap-strings -->
Both literal heads build a managed fixed array whose elements are released when it dies: `2 name1 name2 3`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Pair = FixedArray with 2 String

function label(n Int) returns String
	return "name{n}"
end 'label'

function main() returns ExitCode
	let bare = FixedArray from [label(1), label(2)]
	let named = Pair from [label(3), label(4)]
	print("{bare.count()} {bare.get(0)} {bare.get(1)} {try named.get(0).byteLength() - 2 otherwise panic("out of range")}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 name1 name2 3
```

<!-- test: a-record-element-is-shared-and-released-with-the-array -->
A record element is held once per slot, so a field read through one slot sees the same record the others hold: `3 name5 name5 7`.
```maxon
typealias Int = int(i64.min to i64.max)

type Tag
	export var text as String
	export var weight as Int

	static function make(n Int) returns Tag
		return Tag{text: "name{n}", weight: try n + 2 otherwise panic("out of range")}
	end 'make'
end 'Tag'

typealias Tags = FixedArray with Tag

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function main() returns ExitCode
	var tags = Tags.create(launder(3), value: Tag.make(5))
	let first = (try tags.get(0) otherwise Tag.make(0)).clone()
	let last = (try tags.get(2) otherwise Tag.make(0)).clone()
	print("{tags.count()} {first.text} {last.text} {last.weight}\n")
	try tags.set(0, value: Tag.make(1)) otherwise panic("set")
	try tags.set(2, value: Tag.make(2)) otherwise panic("set")
	print("{first.text} {last.text} {(try tags.get(0) otherwise Tag.make(0)).text}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 name5 name5 7
name5 name5 name1
```

<!-- test: an-array-element-is-held-by-a-fixed-array -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias Row = Array with Int

typealias Grid = FixedArray with Row

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function makeRow(n Int) returns Row
	var row = Row.create(0)
	row.push(n)
	row.push(try n + 1 otherwise panic("out of range"))
	return row
end 'makeRow'

function main() returns ExitCode
	var grid = Grid.create(launder(2), value: makeRow(4))
	try grid.set(1, value: makeRow(8)) otherwise panic("set")
	let top = try grid.get(0) otherwise makeRow(0)
	let bottom = try grid.get(1) otherwise makeRow(0)
	print("{top.count()} {try top.get(1) otherwise 0} {try bottom.get(0) otherwise 0}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 5 8
```

<!-- test: a-union-element-is-held-by-a-fixed-array -->
```maxon
typealias Int = int(i64.min to i64.max)

union Shape
	named(label String)
	sized(width Int, height Int)
end 'Shape'

typealias Shapes = FixedArray with Shape

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function describe(shape Shape) returns String
	return match shape 'which'
		named(label) gives label.clone()
		sized(width, height) gives "{width}x{height}"
	end 'which'
end 'describe'

function main() returns ExitCode
	var shapes = Shapes.create(launder(2), value: Shape.named("sq{launder(4)}"))
	try shapes.set(1, value: Shape.sized(3, height: 4)) otherwise panic("set")
	let a = describe(try shapes.get(0) otherwise Shape.sized(0, height: 0))
	let b = describe(try shapes.get(1) otherwise Shape.sized(0, height: 0))
	print("{a} {b}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
sq4 3x4
```

<!-- test: a-managed-fixed-array-field-is-released-with-its-owner -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias Names = FixedArray with String

function label(n Int) returns String
	return "name{n}"
end 'label'

type Roster
	var names as Names

	static function build(n ElementIndex) returns Roster
		return Roster{names: Names.create(n, value: label(5))}
	end 'build'

	function rename(mutates self, index ElementIndex, to String)
		try names.set(index, value: to.clone()) otherwise panic("rename")
	end 'rename'

	function nameAt(index ElementIndex) returns String
		return (try names.get(index) otherwise "missing").clone()
	end 'nameAt'
end 'Roster'

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function main() returns ExitCode
	var roster = Roster.build(launder(3))
	roster.rename(1, to: label(6))
	print("{roster.nameAt(0)} {roster.nameAt(1)} {roster.nameAt(2)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
name5 name6 name5
```

<!-- test: a-managed-fixed-array-is-returned-and-passed-on -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias Names = FixedArray with String

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function label(n Int) returns String
	return "name{n}"
end 'label'

function build(n ElementIndex) returns Names
	var names = Names.create(n, value: label(1))
	try names.set(0, value: label(2)) otherwise panic("set")
	return names
end 'build'

function first(names Names) returns String
	return (try names.get(0) otherwise "missing").clone()
end 'first'

function main() returns ExitCode
	let names = build(launder(2))
	print("{first(names)} {names.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
name2 2
```

<!-- test: a-constant-fixed-array-of-string-literals-is-read-cloned-and-dropped -->
A `let` fixed array of string literals is image data, in a module-level `let` and in a `static let` alike. Reading it allocates nothing, and its `clone()` is a real heap copy that owns its elements: writing and refilling the clone changes none of the image, and dropping the clone frees the heap strings it was given and releases nothing the image owns. Leak-gated and poisoned against a double free: `ab cde changed2 k2 f zzz 2` then `r2 r2 r2 3`.
```maxon
typealias Trio = FixedArray with 3 String

let Names = Trio from ["ab", "cde", "f"]

type Registry
	static let words = Trio from ["x", "yy", "zzz"]

	static function lengthOfSecond() returns Count
		return Registry.words.get(1).byteLength()
	end 'lengthOfSecond'

	static function wordsCopy() returns Trio
		return Registry.words.clone()
	end 'wordsCopy'
end 'Registry'

function main() returns ExitCode
	let n = Registry.lengthOfSecond()
	var copy = Names.clone()
	let other = Registry.wordsCopy()
	copy.set(0, value: "changed{n}")
	copy.set(1, value: "k{n}")
	print("{Names.get(0)} {Names.get(1)} {copy.get(0)} {copy.get(1)} {copy.get(2)} {other.get(2)} {n}\n")
	copy.refill("r{n}")
	print("{copy.get(0)} {copy.get(1)} {copy.get(2)} {Names.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
ab cde changed2 k2 f zzz 2
r2 r2 r2 3
```

<!-- test: a-proven-get-in-a-generic-body-holds-a-managed-element -->
A shared generic body reads slot 0 of its fixed array at a proven index and hands the element back. The caller gets a reference of its own, so reading it more often than the ring has slots, allocating, reading again and dropping the ring leaves nothing freed twice and nothing leaked: the four reads print `abc1` and the last line is `def2 abc1`.
```maxon
type Ring uses Element
	typealias Slots = FixedArray with 3 Element
	var slots as Slots

	static function create(seed Element) returns Self where Element implements Copyable
		return Self{slots: Slots.create(value: seed.clone())}
	end 'create'

	function first() returns Element where Element implements Copyable
		return slots.get(0).clone()
	end 'first'
end 'Ring'

typealias NameRing = Ring with String

function main() returns ExitCode
	let r = NameRing.create("abc{1}")
	print("{r.first()}\n")
	print("{r.first()}\n")
	print("{r.first()}\n")
	print("{r.first()}\n")
	let other = "def{2}"
	print("{other} {r.first()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
abc1
abc1
abc1
abc1
def2 abc1
```

<!-- test: a-counted-loop-get-in-a-generic-body-holds-each-managed-element -->
The index of a `for i in 0 upto 3` loop is proven inside the three slots of a shared generic body, so each read is a proven `get` of an element the body cannot name: `abc1 abc1 abc1`.
```maxon
type Ring uses Element
	typealias Slots = FixedArray with 3 Element
	var slots as Slots

	static function create(seed Element) returns Self where Element implements Copyable
		return Self{slots: Slots.create(value: seed.clone())}
	end 'create'

	function at(index ElementIndex) returns Element where Element implements Copyable
		var found = slots.get(0)
		for i in 0 upto 3 'each'
			if i == index 'wanted'
				found = slots.get(i)
			end 'wanted'
		end 'each'
		return found.clone()
	end 'at'
end 'Ring'

typealias NameRing = Ring with String

function main() returns ExitCode
	let r = NameRing.create("abc{1}")
	print("{r.at(0)} {r.at(1)} {r.at(2)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
abc1 abc1 abc1
```

<!-- test: a-proven-set-in-a-generic-body-replaces-a-managed-element -->
A shared generic body writes slot 1 at a proven index over a live managed element: the old element is released once and the new one is kept, and a ring built from a value drops cleanly: `abc1 xyz2 abc1`.
```maxon
type Ring uses Element
	typealias Slots = FixedArray with 3 Element
	var slots as Slots

	static function create(seed Element) returns Self where Element implements Copyable
		return Self{slots: Slots.create(value: seed.clone())}
	end 'create'

	function replaceSecond(mutates self, value Element) where Element implements Copyable
		slots.set(1, value: value.clone())
	end 'replaceSecond'

	function at(index ElementIndex) returns Element where Element implements Copyable
		return try slots.get(index).clone() otherwise panic("at")
	end 'at'
end 'Ring'

typealias NameRing = Ring with String

function main() returns ExitCode
	var r = NameRing.create("abc{1}")
	r.replaceSecond("xyz{2}")
	print("{r.at(0)} {r.at(1)} {r.at(2)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
abc1 xyz2 abc1
```

<!-- test: a-generic-body-fills-a-fixed-array-with-a-managed-instantiation -->
A shared generic body starts its fixed array from a value, so a `String` instantiation never needs a zero: it keeps what it was handed through `set`, `get` and `refill`: `name1 name2 name9`.
```maxon
typealias Int = int(i64.min to i64.max)

type Ring uses Element
	typealias Slots = FixedArray with 3 Element
	var slots as Slots

	static function create(seed Element) returns Self where Element implements Copyable
		return Self{slots: Slots.create(value: seed.clone())}
	end 'create'

	function put(mutates self, index ElementIndex, value Element) where Element implements Copyable
		try slots.set(index, value: value.clone()) otherwise panic("put")
	end 'put'

	function reset(mutates self, value Element) where Element implements Copyable
		slots.refill(value.clone())
	end 'reset'

	function at(index ElementIndex) returns Element where Element implements Copyable
		return try slots.get(index).clone() otherwise panic("at")
	end 'at'
end 'Ring'

typealias NameRing = Ring with String

function label(n Int) returns String
	return "name{n}"
end 'label'

function main() returns ExitCode
	var ring = NameRing.create(label(1))
	ring.put(1, value: label(2))
	ring.put(2, value: label(3))
	let before = ring.at(0)
	let second = ring.at(1)
	ring.reset(label(9))
	print("{before} {second} {ring.at(2)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
name1 name2 name9
```

<!-- test: error.a-type-sized-managed-element-has-no-zero -->
```maxon
typealias Trio = FixedArray with 3 String

function main() returns ExitCode
	let trio = Trio.create()
	return trio.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3106: <fragment>:5:13: 'FixedArray.create' cannot publish slots of 'String': every slot is zero and zero is not a value of 'String'
```

<!-- test: error.a-value-form-needs-a-length-on-a-runtime-sized-alias -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias Buf = FixedArray with Int

function main() returns ExitCode
	let buf = Buf.create(value: 3)
	return buf.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3194: specs/fixed-array/error.a-value-form-needs-a-length-on-a-runtime-sized-alias.maxon:7:16: 'Buf' states no length in its type, so 'create' needs one: write 'Buf.create(n)'
```

## A Fixed Array Has No Buffer To Reach

`FixedArray` is a built-in array's box, not a library record over a raw buffer, so an `extension FixedArray` has no
`managed` to read: the bare name is unknown (E2004), `self.managed` is no field (E3018), and `ElementMemory` is no type
(E3011). Nothing in an extension can change the length a fixed array's type states, and the growable array's buffer still
changes its own.

<!-- test: error.an-extension-of-a-fixed-array-has-no-buffer-to-clear -->
<!-- tier: stdlib -->
An `extension FixedArray` reaches no buffer to clear: the bare `managed` is an unknown name, so the fixed array's count stays its type's.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

extension FixedArray
	function bust()
		managed.clear()
	end 'bust'
end 'FixedArray'

function main() returns ExitCode
	var v = Vec3.create()
	v.bust()
	return try v.count() as ExitCode otherwise panic("a small count")
end 'main'
```
```maxoncstderr
error E2004: <fragment>:8:3: Undefined variable 'managed'
```

<!-- test: error.an-extension-of-a-fixed-array-has-no-buffer-to-relength -->
<!-- tier: stdlib -->
An `extension FixedArray` reaches no buffer to give another length: the bare `managed` is an unknown name.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

extension FixedArray
	function stretch()
		try managed.setLength(2) otherwise ignore
	end 'stretch'
end 'FixedArray'

function main() returns ExitCode
	var v = Vec3.create()
	v.stretch()
	return try v.count() as ExitCode otherwise panic("a small count")
end 'main'
```
```maxoncstderr
error E2004: <fragment>:8:7: Undefined variable 'managed'
```

<!-- test: error.an-extension-of-a-fixed-array-has-no-buffer-to-remove-from -->
<!-- tier: stdlib -->
An `extension FixedArray` reaches no buffer to remove an element from: the bare `managed` is an unknown name.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

extension FixedArray
	function drop()
		try managed.remove(0) otherwise ignore
	end 'drop'
end 'FixedArray'

function main() returns ExitCode
	var v = Vec3.create()
	v.drop()
	return try v.count() as ExitCode otherwise panic("a small count")
end 'main'
```
```maxoncstderr
error E2004: <fragment>:8:7: Undefined variable 'managed'
```

<!-- test: error.an-extension-of-a-fixed-array-has-no-buffer-to-append-to -->
<!-- tier: stdlib -->
An `extension FixedArray` reaches no buffer to append to: each bare `managed`, the receiver and the argument, is an unknown name, at its own line and column.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

extension FixedArray
	function double()
		try managed.append(managed) otherwise ignore
	end 'double'
end 'FixedArray'

function main() returns ExitCode
	var v = Vec3.create()
	v.double()
	return try v.count() as ExitCode otherwise panic("a small count")
end 'main'
```
```maxoncstderr
error E2004: <fragment>:8:7: Undefined variable 'managed'
error E2004: <fragment>:8:22: Undefined variable 'managed'
```

<!-- test: error.a-fixed-array-has-no-managed-field-to-reach-through-self -->
<!-- tier: stdlib -->
`self.managed` in an `extension FixedArray` is refused as a field a fixed array does not have.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

extension FixedArray
	function bust()
		self.managed.clear()
	end 'bust'
end 'FixedArray'

function main() returns ExitCode
	var v = Vec3.create()
	v.bust()
	return try v.count() as ExitCode otherwise panic("a small count")
end 'main'
```
```maxoncstderr
error E3018: <fragment>:8:8: type 'FixedArray with Element' has no field named 'managed'
```

<!-- test: error.an-extension-of-a-fixed-array-has-no-buffer-to-bind-to-a-local -->
<!-- tier: stdlib -->
Binding the buffer to a local first changes nothing: the bare `managed` it would bind is an unknown name.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

extension FixedArray
	function bust()
		var m = managed
		m.clear()
	end 'bust'
end 'FixedArray'

function main() returns ExitCode
	var v = Vec3.create()
	v.bust()
	return try v.count() as ExitCode otherwise panic("a small count")
end 'main'
```
```maxoncstderr
error E2004: <fragment>:8:11: Undefined variable 'managed'
```

<!-- test: error.an-extension-of-a-fixed-array-names-no-buffer-type-to-return -->
An `extension FixedArray` has no buffer to hand out: `ElementMemory` is no type, so a function that declares it as its result is refused at the signature.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

extension FixedArray
	function buf() returns ElementMemory
		return managed
	end 'buf'
end 'FixedArray'

function main() returns ExitCode
	var v = Vec3.create()
	return try v.count() as ExitCode otherwise panic("a small count")
end 'main'
```
```maxoncstderr
error E3011: <fragment>:7:25: Unknown type 'ElementMemory'
```

<!-- test: the-growable-arrays-buffer-still-changes-its-length -->
<!-- tier: stdlib -->
⭐⭐ **THE UNDER-REACH CONTROL — THE GROWABLE `Array`'s BUFFER KEEPS ALL FOUR, and this one cannot be
faked green, because `stdlib/Array.maxon` itself calls `managed.setLength` five times,
`managed.remove` twice and `managed.clear` once. A refusal that reached the growable record would fail
the STDLIB BUILD before it ever reached this case.** An `Array`'s count IS its record's length, so
moving the length is not a disagreement there — it is the operation.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Ints = Array with Int

function main() returns ExitCode
	var a = Ints.create(0)
	a.push(1)
	a.push(2)
	a.push(3)
	a.managed.setLength(2)
	try a.managed.remove(0) otherwise ignore
	let afterRemove = a.managed.length()
	a.managed.clear()
	return try ((afterRemove * 10) + a.managed.length()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
10
```

<!-- test: error.an-extension-of-a-fixed-array-has-no-buffer-to-pass-to-a-helper -->
`wipe(managed)` passes a buffer the fixed array does not have: the bare `managed` is an unknown name, and the helper's `ElementMemory` parameter names no type.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

extension FixedArray
	function bust()
		wipe(managed)
	end 'bust'

	function wipe(m ElementMemory)
		m.clear()
	end 'wipe'
end 'FixedArray'

function main() returns ExitCode
	var v = Vec3.create()
	v.bust()
	return try v.count() as ExitCode otherwise panic("a small count")
end 'main'
```
```maxoncstderr
error E2004: <fragment>:8:8: Undefined variable 'managed'
error E3011: <fragment>:11:18: Unknown type 'ElementMemory'
```

## No Buffer Leaves An Extension Of A Fixed Array By Any Door

Each route a buffer could take out of an `extension FixedArray`, as a returned value, a helper's argument, a container's
element, a tuple slot, a field or a generic's argument, is refused where it first names the buffer: the bare `managed` is
unknown (E2004) and `ElementMemory` is no type (E3011).

<!-- test: error.an-extension-of-a-fixed-array-has-no-buffer-type-for-a-containers-element -->
An array of buffers cannot be spelled in an `extension FixedArray`: `ElementMemory` is no type, so the element type of the alias is refused.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

extension FixedArray
	typealias Bufs = Array with ElementMemory

	function bust() returns Int
		var b = Bufs.create(0)
		b.push(managed)
		var got = try b.get(0) otherwise panic("no element")
		got.clear()
		return managed.length() as Int
	end 'bust'
end 'FixedArray'

function main() returns ExitCode
	var v = Vec3.create()
	return try v.bust() as ExitCode otherwise panic("a small value")
end 'main'
```
```maxoncstderr
error E3011: <fragment>:7:30: Unknown type 'ElementMemory'
```

<!-- test: error.an-extension-of-a-fixed-array-has-no-buffer-to-put-in-a-tuple -->
A tuple slot cannot hold the fixed array's buffer: the bare `managed` inside the tuple is an unknown name.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

extension FixedArray
	function bust() returns Int
		let t = (managed, 1)
		t.0.clear()
		return (managed.length() as Int) + t.1
	end 'bust'
end 'FixedArray'

function main() returns ExitCode
	var v = Vec3.create()
	return try v.bust() as ExitCode otherwise panic("a small value")
end 'main'
```
```maxoncstderr
error E2004: <fragment>:8:12: Undefined variable 'managed'
```

<!-- test: error.a-user-extension-cannot-read-a-fixed-arrays-buffer-to-store-it-in-a-field -->
**ROUTE H — THE RECORD ASSIGNED INTO A GROWABLE `Array`'s OWN `managed` FIELD.** The growable record's
buffer carries no sized mark, so every length writer would be served on it. The assignment names a
library-only field in `a.managed`. Its right-hand side also names an unknown variable, `managed`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

extension FixedArray
	typealias Arr = Array with Element

	function bust() returns Int
		var a = Arr.create(0)
		a.managed = managed
		a.managed.clear()
		return managed.length() as Int
	end 'bust'
end 'FixedArray'

function main() returns ExitCode
	var v = Vec3.create()
	return try v.bust() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3185: specs/fixed-array/error.a-user-extension-cannot-read-a-fixed-arrays-buffer-to-store-it-in-a-field.maxon:11:5: '.managed' read from outside the library tiers: a value's raw '__ManagedMemory' buffer is reachable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use the 'Array' methods
error E2004: <fragment>:11:15: Undefined variable 'managed'
```

<!-- test: error.an-extension-of-a-fixed-array-has-no-buffer-to-hand-to-a-generic -->
A user's own generic cannot take the fixed array's buffer: `Box with ElementMemory` names no type, and the bare `managed` handed to its `create` is an unknown name.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

type Box uses T where T implements Copyable
	var held as T

	static function create(consumes held T) returns Self
		return Self{held: held}
	end 'create'

	function get() returns T
		return held.clone()
	end 'get'
end 'Box'

extension FixedArray
	typealias BufBox = Box with ElementMemory

	function bust() returns Int
		let b = BufBox.create(managed)
		let got = b.get()
		got.clear()
		return managed.length() as Int
	end 'bust'
end 'FixedArray'

function main() returns ExitCode
	var v = Vec3.create()
	return try v.bust() as ExitCode otherwise panic("a small value")
end 'main'
```
```maxoncstderr
error E3011: <fragment>:19:30: Unknown type 'ElementMemory'
error E2004: <fragment>:22:25: Undefined variable 'managed'
```

## A Conditional And A `try` Fallback Reach No Buffer Either

A conditional or the fallback of a `try` reads the buffer through the same bare `managed`, which is unknown (E2004) in an
`extension FixedArray`.

<!-- test: error.an-extension-of-a-fixed-array-has-no-buffer-to-choose-by-a-conditional -->
<!-- tier: stdlib -->
Choosing the buffer through a conditional changes nothing: the bare `managed` in it is an unknown name.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

extension FixedArray
	function bust(flag bool) returns Int
		var m = managed if flag else managed
		m.clear()
		return managed.length() as Int
	end 'bust'
end 'FixedArray'

function main() returns ExitCode
	var v = Vec3.create()
	return try v.bust(true) as ExitCode otherwise panic("a small value")
end 'main'
```
```maxoncstderr
error E2004: <fragment>:8:11: Undefined variable 'managed'
```

<!-- test: error.an-extension-of-a-fixed-array-has-no-buffer-to-reach-through-a-try-fallback -->
<!-- tier: stdlib -->
Reaching the buffer through the fallback of a `try` changes nothing: the bare `managed` in it is an unknown name.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

extension FixedArray
	function bust() returns Int
		var m = try managed.slice(0, 99) otherwise managed
		m.clear()
		return managed.length() as Int
	end 'bust'
end 'FixedArray'

function main() returns ExitCode
	var v = Vec3.create()
	return try v.bust() as ExitCode otherwise panic("a small value")
end 'main'
```
```maxoncstderr
error E2004: <fragment>:8:15: Undefined variable 'managed'
```

<!-- test: error.an-array-is-moved-by-binding-its-managed-buffer -->
<!-- tier: stdlib -->
An array's `.managed` is the array itself seen as a buffer, owned as the array is, so binding it moves the array: the array's
own count read afterward is a use of a moved value.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Ints = Array with Int

function main() returns ExitCode
	var a = Ints.create(0)
	a.push(1)
	a.push(2)
	let flag = a.count() > 0
	var m = a.managed if flag else a.managed
	m.setLength(1)
	return try a.count() as ExitCode otherwise panic("a small count")
end 'main'
```
```maxoncstderr
error E3102: <fragment>:13:13: use of moved value 'a': its ownership moved to the result of a conditional or match
```

<!-- test: a-merged-buffer-takes-the-buffer-roster -->
<!-- tier: stdlib -->
The merged value here is an ordinary growable buffer: it comes out on the BUFFER roster, which is the roster a value
spelled `__ManagedMemory` is on, not the `Array` roster, where `setLength` and `length` would both be refused as unknown
`Array` members. The exit code proves it: the length really moved to 1 through the merge.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Ints = Array with Int

function main() returns ExitCode
	var a = Ints.create(0)
	a.push(1)
	a.push(2)
	let flag = a.count() > 0
	var m = a.managed if flag else a.managed
	m.setLength(1)
	return try m.length() as ExitCode otherwise panic("a small length")
end 'main'
```
```exitcode
1
```

<!-- test: an-extension-walks-its-own-fixed-array -->
<!-- tier: stdlib -->
An extension walks its own fixed array with `for _ in self`. The exit code is the count of the walk.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

extension FixedArray
	function walkedTwoWays() returns Int
		var viaSelf = 0 as Int
		for _ in self 'eachOwn'
			viaSelf = try viaSelf + 1 otherwise panic("a small count")
		end 'eachOwn'
		return viaSelf
	end 'walkedTwoWays'
end 'FixedArray'

function main() returns ExitCode
	let v = Vec3.create()
	return try v.walkedTwoWays() as ExitCode otherwise panic("a small count")
end 'main'
```
```exitcode
3
```

<!-- test: fixed-array.an-array-element-may-hold-a-union-carrying-a-fixed-array -->
A record whose field is a union with a `FixedArray` payload is an ordinary array element: pushing it and
reading it back copies nothing a `slice` would, so an array of such records is legal.
```maxon
typealias Flags = FixedArray with 4 bool

typealias CellArray = Array with Cell

union Content
	empty
	marked(flags Flags)
end 'Content'

type Cell
	var content as Content

	static function create(content Content) returns Self
		return Self{content: content.clone()}
	end 'create'

	function firstFlag() returns bool
		return match self.content 'kind'
			empty gives false
			marked(flags) gives flags.get(0)
		end 'kind'
	end 'firstFlag'
end 'Cell'

function main() returns ExitCode
	var flags = Flags.create()
	flags.set(0, value: true)
	var cells = CellArray.create(0)
	cells.push(Cell.create(Content.marked(flags)))
	for cell in cells 'each'
		print("{cell.firstFlag()}\n")
	end 'each'
	return 0
end 'main'
```
```stdout
true
```

<!-- test: fixed-array.a-slice-deep-copies-a-fixed-array-held-in-a-field-and-in-a-union-payload -->
A `FixedArray`'s record is an `Array`'s, so `slice` copies it like one: writing the original cells after the
slice — replacing the union and setting a flag in the fixed array field — leaves the copies as they were.
```maxon
typealias Flags = FixedArray with 4 bool

typealias CellArray = Array with Cell

union Content
	empty
	marked(flags Flags)
end 'Content'

type Cell
	var content as Content
	var mask as Flags

	static function create(content Content) returns Self
		return Self{content: content.clone(), mask: Flags.create()}
	end 'create'

	function firstFlag() returns bool
		return match self.content 'kind'
			empty gives false
			marked(flags) gives flags.get(0)
		end 'kind'
	end 'firstFlag'

	function secondMaskBit() returns bool
		return self.mask.get(1)
	end 'secondMaskBit'

	function overwrite(mutates self)
		self.content = Content.empty
		self.mask.set(1, value: true)
	end 'overwrite'
end 'Cell'

function main() returns ExitCode
	var flags = Flags.create()
	flags.set(0, value: true)
	var cells = CellArray.create(0)
	cells.push(Cell.create(Content.marked(flags.clone())))
	cells.push(Cell.create(Content.marked(flags)))
	let copies = cells.slice(0, endIndex: 2).toArray()
	for mutates cell in cells 'overwriteOriginals'
		cell.overwrite()
	end 'overwriteOriginals'
	for cell in cells 'eachOriginal'
		print("original {cell.firstFlag()} {cell.secondMaskBit()}\n")
	end 'eachOriginal'
	for cell in copies 'eachCopy'
		print("copy {cell.firstFlag()} {cell.secondMaskBit()}\n")
	end 'eachCopy'
	return 0
end 'main'
```
```stdout
original false true
original false true
copy true false
copy true false
```

<!-- test: fixed-array.a-record-holding-fixed-arrays-crosses-to-a-service-and-back -->
A service boundary walks a `FixedArray` as it walks an `Array`: a record holding one in a field and one in a union
payload crosses at the `spawn` and as a call argument, and a record the handler builds comes back as the reply.
```maxon
typealias Flags = FixedArray with 4 bool

union Content
	empty
	marked(flags Flags)
end 'Content'

type Cell
	export var content as Content
	export var mask as Flags

	static function create(content Content, mask Flags) returns Self
		return Self{content: content.clone(), mask: mask.clone()}
	end 'create'

	function describe() returns String
		let first = match self.content 'kind'
			empty gives false
			marked(flags) gives flags.get(0)
		end 'kind'
		let second = self.mask.get(1)
		return "{first} {second}"
	end 'describe'
end 'Cell'

service Svc has stopPolicy Drain
	var held as Cell

	static function create(consumes held Cell) returns Self
		return Self{held: held}
	end 'create'

	export function report(consumes other Cell) returns Cell
		print("held {self.held.describe()}\n")
		print("argument {other.describe()}\n")
		return Cell.create(Content.empty, mask: flagsOf(false, second: true))
	end 'report'
end 'Svc'

function flagsOf(first bool, second bool) returns Flags
	var flags = Flags.create()
	flags.set(0, value: first)
	flags.set(1, value: second)
	return flags
end 'flagsOf'

function main() returns ExitCode
	let h = spawn Svc.create(Cell.create(Content.marked(flagsOf(true, second: false)), mask: Flags.create()))
	let reply = try await h.report(Cell.create(Content.marked(flagsOf(true, second: false)), mask: flagsOf(false, second: true))) otherwise 'hEnded'
		h.stop()
		return 1
	end 'hEnded'
	print("reply {reply.describe()}\n")
	h.stop()
	return 0
end 'main'
```
```stdout
held true false
argument true true
reply false true
```
```exitcode
0
```

<!-- test: error.a-fixed-array-from-head-another-file-keeps-private-is-refused -->
A `FixedArray` instance alias at the head of `from […]` is a type name, and another directory's unexported one is
refused.
```maxon
// --- file: probe/probe.maxon
typealias Pair = FixedArray with 2 ExitCode

export function probePair() returns ExitCode
	let v = Pair from [1, 2]
	print("{v.count()}")
	return 0
end 'probePair'

// --- file: main.maxon
function main() returns ExitCode
	let v = Pair from [3, 4]
	print("{v.count()}")
	return probePair()
end 'main'
```
```maxoncstderr
error E3008: specs/fixed-array/error.a-fixed-array-from-head-another-file-keeps-private-is-refused.maxon:13:10: 'Pair' is not exported from module probe: mark it 'export' to use it from the project root
```

<!-- test: a-let-fixed-array-read-is-range-known -->
A `FixedArray from […]` bound by `let` is a constant, so a value read from it carries the range of the elements written.
```maxon
typealias Small = int(0 to 100)

function take(v Small) returns Small
	return v
end 'take'

function main() returns ExitCode
	let v = FixedArray from [10, 20, 30]
	let a = v.get(1)
	print("{take(a)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
20
```

<!-- test: error.a-let-fixed-array-read-outside-a-narrower-alias -->
The range a `let` fixed array's elements carry is checked at the use, and the reachable extreme is named.
```maxon
typealias Small = int(0 to 100)

function take(v Small) returns Small
	return v
end 'take'

function main() returns ExitCode
	let v = FixedArray from [10, 2000]
	let a = v.get(0)
	let b = take(a)
	return b as ExitCode
end 'main'
```
```maxoncstderr
error E3005: <fragment>:11:10: Value 2000 is outside the range of 'Small' (int(0 to 100)) — 'Small' does not hold every value of 'int(10 to 2000)': cast it with 'as Small', which fails or converts a value outside 'Small', or give it a type that 'Small' holds
```

<!-- test: error.a-let-fixed-array-mutation-is-refused -->
A `let` fixed array literal is immutable, so a write through it is refused as a `let` array's is.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

function main() returns ExitCode
	let v = Vec3 from [10, 20, 30]
	v.set(0, value: 99)
	return try v.count() as ExitCode otherwise panic("a small count")
end 'main'
```
```maxoncstderr
error E2013: <fragment>:8:2: 'v' cannot be changed because 'v' is a let; declare it with 'var'
```

<!-- test: error.the-name-vector-is-not-a-builtin -->
The fixed-size type is `FixedArray`. `Vector` names no builtin, so `Vector with 3 Int` does not parse as
a sized instance: the size `3` stands where a type argument is expected.
```maxon
typealias Int = int(i64.min to i64.max)

typealias V = Vector with 3 Int

function main() returns ExitCode
	var v = V.create()
	return v.count() as ExitCode
end 'main'
```
```maxoncstderr
error E2010: specs/fixed-array/error.the-name-vector-is-not-a-builtin.maxon:4:27: Expected 'a type' but got '3'
```

## A Fixed Array Beside Counted Records

A `FixedArray` holds scalars only, so a write into one never releases a record, and a read from one is never a record to hold. What these cases pin is that its being an array record does not change the verdict on the records around it: a record read out of an `Array` is still kept alive across the array's overwrite of that slot, whatever fixed arrays are written between the read and the use. Each exits 0, and a leak would exit 101.

<!-- test: a-record-read-from-an-array-survives-its-slots-overwrite-between-fixed-array-writes -->
`held` is the record in slot 0 of `nodes`. The overwrite of that slot releases the record `nodes` owned, and `held` is read after it between two writes to a fixed array: `7 1 2`.
```maxon
typealias Tally = int(0 to 1000)

type Node
	export var weight as Tally

	static function create(weight Tally) returns Node
		return Node{weight: weight}
	end 'create'
end 'Node'

typealias Nodes = Array with Node

typealias Marks = FixedArray with 2 Tally

function main() returns ExitCode
	var nodes = Nodes.create(0)
	nodes.push(Node.create(7))
	var marks = Marks.create()
	let held = (nodes.get(0)).clone()
	marks.set(0, value: 1)
	nodes.set(0, value: Node.create(9))
	marks.set(1, value: 2)
	print("{held.weight} {marks.get(0)} {marks.get(1)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 1 2
```

<!-- test: a-record-read-through-a-field-survives-its-slots-overwrite-beside-a-fixed-array-field -->
The same read through a record that holds both containers as fields, so the read is a chain of a field hop and an element hop, and the fixed array it sits beside is a field of the same holder: `7 1 2`.
```maxon
typealias Tally = int(0 to 1000)

type Node
	export var weight as Tally

	static function create(weight Tally) returns Node
		return Node{weight: weight}
	end 'create'
end 'Node'

typealias Nodes = Array with Node

typealias Marks = FixedArray with 2 Tally

type Ledger
	export var nodes as Nodes
	export var marks as Marks

	static function create() returns Ledger
		return Ledger{nodes: Nodes.create(0), marks: Marks.create()}
	end 'create'
end 'Ledger'

function main() returns ExitCode
	var ledger = Ledger.create()
	ledger.nodes.push(Node.create(7))
	let held = (ledger.nodes.get(0)).clone()
	ledger.marks.set(0, value: 1)
	ledger.nodes.set(0, value: Node.create(9))
	ledger.marks.set(1, value: 2)
	print("{held.weight} {ledger.marks.get(0)} {ledger.marks.get(1)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 1 2
```

<!-- test: a-generic-fixed-array-slot-write-keeps-the-element-it-replaced -->
A fixed array over a type parameter has elements the generic body cannot name, so the body is compiled for any element: the slot's old value is read, the slot is overwritten with the replacement, and the old value is returned. At `Int` the swaps answer `0 5`.
```maxon
typealias Int = int(i64.min to i64.max)

type Ring uses Element where Element implements Copyable
	typealias Slots = FixedArray with 4 Element
	var slots as Slots

	static function create(consumes value Element) returns Self
		return Self{slots: Slots.create(value: value)}
	end 'create'

	function swapFirst(mutates self, consumes replacement Element) returns Element
		let old = slots.get(0).clone()
		slots.set(0, value: replacement)
		return old
	end 'swapFirst'
end 'Ring'

typealias IntRing = Ring with Int

function main() returns ExitCode
	var ring = IntRing.create(0)
	let before = ring.swapFirst(5)
	let after = ring.swapFirst(8)
	print("{before} {after}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0 5
```

## A Runtime-Sized Fixed Array Takes Its Length At `create`

A `FixedArray with T` that states no count is a fixed array whose length is chosen when it is built: `Buf.create(n)` makes one heap allocation of `n` zeroed elements, and the length never changes afterwards. Its length is a fact about the value and not about the type, so `count()` and the bound of `get` and `set` read the record, and an index is never proven inside it: `get` and `set` need `try` (E3057 without it). A length that is a compile-time constant gives the type `FixedArray with n T` instead, so every property of a sized fixed array follows from it.

<!-- test: runtime-sized-create-holds-n-zeros -->
`launder` makes the length a value the compiler cannot fold. The array holds five elements, every one zero: `5 5`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Buf = FixedArray with Int

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function main() returns ExitCode
	let buf = Buf.create(launder(5))
	var zeros = 0 as Int
	for x in buf 'each'
		if x == 0 'zero'
			zeros = try zeros + 1 otherwise panic("out of range")
		end 'zero'
	end 'each'
	print("{buf.count()} {zeros}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5 5
```

<!-- test: runtime-sized-set-and-get-round-trip -->
Every slot is written and read back through `try`, and the last slot is the fourth: `10 40`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Buf = FixedArray with Int

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function main() returns ExitCode
	var buf = Buf.create(launder(4))
	var i = 0 as Int
	while i < 4 'fill'
		try buf.set(i as ElementIndex, value: (i + 1) * 10) otherwise panic("fill")
		i = i + 1
	end 'fill'
	let first = try buf.get(0) otherwise panic("first")
	let last = try buf.get(3) otherwise panic("last")
	print("{first} {last}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10 40
```

<!-- test: runtime-sized-get-past-the-length-throws -->
The buffer under the array may be larger than three elements, and the bound is the length: the read at 3 throws.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Buf = FixedArray with Int

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function main() returns ExitCode
	let buf = Buf.create(launder(3))
	let missed = try buf.get(launder(3)) otherwise -1
	print("{missed}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
-1
```

<!-- test: runtime-sized-set-past-the-length-throws -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias Buf = FixedArray with Int

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function main() returns ExitCode
	var buf = Buf.create(launder(3))
	try buf.set(launder(3), value: 99) otherwise 'oob'
		return 7
	end 'oob'
	return 0
end 'main'
```
```exitcode
7
```

<!-- test: error.a-runtime-sized-bare-get-requires-try -->
No index is proven inside a length the type does not state, so a bare `get` is E3057.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Buf = FixedArray with Int

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function main() returns ExitCode
	let buf = Buf.create(launder(3))
	let first = buf.get(0)
	print("{first}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/fixed-array/error.a-runtime-sized-bare-get-requires-try.maxon:12:21: 'buf.get(0)' needs 0 < buf.count(), which is not known here: guard it with 'if 0 < buf.count()', or check it with 'try buf.get(0) otherwise …'
```

<!-- test: runtime-sized-runtime-zero-length -->
A length of zero known only at run time is legal: the array is empty, a read throws and a `for` runs no iteration.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Buf = FixedArray with Int

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function main() returns ExitCode
	let buf = Buf.create(launder(0))
	var seen = 0 as Int
	for _ in buf 'each'
		seen = try seen + 1 otherwise panic("out of range")
	end 'each'
	let missed = try buf.get(0) otherwise -1
	print("{buf.count()} {seen} {missed}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0 0 -1
```

<!-- test: runtime-sized-bool-packs-across-a-byte -->
Slots 0 and 16 of seventeen `bool` elements are set, and the walk finds exactly those two: `17 2 true false`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Flags = FixedArray with bool

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function main() returns ExitCode
	var flags = Flags.create(launder(17))
	try flags.set(0, value: true) otherwise panic("set 0")
	try flags.set(16, value: true) otherwise panic("set 16")
	var ones = 0 as Int
	for flag in flags 'each'
		if flag 'on'
			ones = try ones + 1 otherwise panic("out of range")
		end 'on'
	end 'each'
	let last = try flags.get(16) otherwise panic("get 16")
	let before = try flags.get(15) otherwise panic("get 15")
	print("{flags.count()} {ones} {last} {before}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
17 2 true false
```

<!-- test: runtime-sized-float -->
```maxon
typealias Real = float(f64.min to f64.max)

typealias Samples = FixedArray with Real

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function main() returns ExitCode
	var samples = Samples.create(launder(3))
	try samples.set(1, value: 2.5) otherwise panic("set")
	try samples.set(2, value: 4.0) otherwise panic("set")
	var total = 0.0 as Real
	for sample in samples 'each'
		total = total + sample
	end 'each'
	print("{samples.count()} {total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 6.5
```

<!-- test: runtime-sized-as-field-and-parameter -->
A runtime-sized array is a field of a record and a parameter of a function, and in both places its length is the value's: `3 12`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Buf = FixedArray with Int

type Ledger
	export var cells as Buf

	static function create(size ElementIndex) returns Ledger
		return Ledger{cells: Buf.create(size)}
	end 'create'

	function record(mutates self, value Int)
		try self.cells.set(0, value: value) otherwise panic("record")
		try self.cells.set(2, value: value) otherwise panic("record")
	end 'record'
end 'Ledger'

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function total(cells Buf) returns Int
	var sum = 0 as Int
	for cell in cells 'each'
		sum = try sum + cell otherwise panic("out of range")
	end 'each'
	return sum
end 'total'

function main() returns ExitCode
	var ledger = Ledger.create(launder(3))
	ledger.record(6)
	print("{ledger.cells.count()} {total(ledger.cells)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 12
```

<!-- test: runtime-sized-in-a-generic-body -->
The generic body is compiled once for every element. It builds the array over its own type parameter at a length the caller chose, and the length comes back through `count()`: `4 7`.
```maxon
typealias Int = int(i64.min to i64.max)

type Ring uses Element where Element implements Copyable
	typealias Slots = FixedArray with Element
	var slots as Slots

	static function create(size ElementIndex, consumes value Element) returns Self
		return Self{slots: Slots.create(size, value: value)}
	end 'create'

	function put(mutates self, at ElementIndex, consumes value Element) throws ArrayError
		try slots.set(at, value: value)
	end 'put'

	function take(at ElementIndex) returns Element throws ArrayError
		return (try slots.get(at)).clone()
	end 'take'

	function size() returns Count
		return slots.count()
	end 'size'
end 'Ring'

typealias IntRing = Ring with Int

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function main() returns ExitCode
	var ring = IntRing.create(launder(4), value: 0)
	try ring.put(3, value: 7) otherwise panic("put")
	let got = try ring.take(3) otherwise panic("take")
	print("{ring.size()} {got}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4 7
```

<!-- test: an-extension-reading-countof-Self-answers-the-record-length -->
`countof(Self)` inside `extension FixedArray` is the receiver's count. For a runtime-sized receiver the count is not in the type, so the call site passes the record's length: `6`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Buf = FixedArray with Int

extension FixedArray
	function slots() returns Count
		return countof(Self)
	end 'slots'
end 'FixedArray'

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function main() returns ExitCode
	let buf = Buf.create(launder(6))
	print("{buf.slots()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
6
```

<!-- test: error.a-type-sized-create-takes-no-length -->
The length is in the type, so `create` takes no argument.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

function main() returns ExitCode
	let v = Vec3.create(3)
	return v.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3194: specs/fixed-array/error.a-type-sized-create-takes-no-length.maxon:7:15: 'Vec3' states its length in its type (FixedArray with 3 Int), so 'create' takes no length: write 'Vec3.create()' or 'Vec3.create(value: v)'
```

<!-- test: error.a-runtime-sized-create-needs-a-length -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias Buf = FixedArray with Int

function main() returns ExitCode
	let buf = Buf.create()
	return buf.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3194: specs/fixed-array/error.a-runtime-sized-create-needs-a-length.maxon:7:16: 'Buf' states no length in its type, so 'create' needs one: write 'Buf.create(n)'
```

<!-- test: error.a-runtime-sized-create-takes-no-zeroed-argument -->
A fixed array is always zeroed and never grows, so there is no `zeroed:` argument; the growable `Array` has the unpublished buffer.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Buf = FixedArray with Int

function main() returns ExitCode
	let buf = Buf.create(4, zeroed: false)
	return buf.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3194: specs/fixed-array/error.a-runtime-sized-create-takes-no-zeroed-argument.maxon:7:16: 'Buf.create' takes a length and an optional 'value:': a fixed array never grows. Use 'Array.create(n, zeroed: false)' for a growable buffer
```

<!-- test: error.push-is-refused-on-a-runtime-sized-fixed-array -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias Buf = FixedArray with Int

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function main() returns ExitCode
	var buf = Buf.create(launder(2))
	buf.push(4)
	return 0
end 'main'
```
```maxoncstderr
error E4006: specs/fixed-array/error.push-is-refused-on-a-runtime-sized-fixed-array.maxon:12:6: Type 'FixedArray' has no method named 'push'
```

<!-- test: error.a-zero-excluding-element-under-create-n -->
The slots of `create(n)` are zero, and zero is not a value of `Positive`.
```maxon
typealias Positive = int(1 to 100)

typealias Buf = FixedArray with Positive

function main() returns ExitCode
	let buf = Buf.create(4)
	return buf.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3106: specs/fixed-array/error.a-zero-excluding-element-under-create-n.maxon:7:12: 'FixedArray.create' cannot publish slots of 'Positive': every slot is zero and zero is not a value of 'Positive'
```

<!-- test: error.an-enum-element-whose-raw-values-exclude-zero-under-create-n -->
The slots of `create(n)` are zero, and zero names no case of `Level`.
```maxon
enum Level
	low = 10
	high = 20
end 'Level'

typealias Buf = FixedArray with Level

function main() returns ExitCode
	let buf = Buf.create(4)
	return buf.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3106: <fragment>:10:12: 'FixedArray.create' cannot publish slots of 'Level': every slot is zero and zero is not a value of 'Level'
```

<!-- test: an-enum-element-with-a-zero-case-under-create-n -->
```maxon
enum Gauge
	idle = 0
	busy = 5
end 'Gauge'

typealias Buf = FixedArray with Gauge

function main() returns ExitCode
	let buf = Buf.create(4, value: Gauge.idle)
	let gauge = buf.get(3)
	print("{gauge.name}\n")
	return try buf.count() as ExitCode otherwise panic("a small count")
end 'main'
```
```exitcode
4
```
```stdout
idle
```

<!-- test: error.a-managed-element-under-create-n -->
```maxon
typealias Names = FixedArray with String

function main() returns ExitCode
	let names = Names.create(4)
	return names.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3106: <fragment>:5:14: 'FixedArray.create' cannot publish slots of 'String': every slot is zero and zero is not a value of 'String'
```

<!-- test: error.a-length-of-another-integer-type-names-the-cast -->
A length that may be negative is not an `ElementIndex` until a cast proves it, as for `Array.create(n)`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Buf = FixedArray with Int

function main() returns ExitCode
	var wanted = 5 as FullRangeInt
	wanted = wanted - 10
	let buf = Buf.create(wanted)
	return buf.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/fixed-array/error.a-length-of-another-integer-type-names-the-cast.maxon:9:16: argument type mismatch for 'count': expected 'ElementIndex', got 'FullRangeInt' — 'ElementIndex' does not hold every value of 'FullRangeInt': cast it with 'as ElementIndex', which fails or converts a value outside 'ElementIndex', or give it a type that 'ElementIndex' holds
```

<!-- test: a-constant-length-create-is-the-sized-type -->
`Buf.create(4)` is a `FixedArray with 4 Int`, unbranded, so it is accepted where the `Vec4` alias is declared, its bare `set` and `get` at proven indices need no `try`, and `count()` is the constant: `4 5`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec4 = FixedArray with 4 Int

typealias Buf = FixedArray with Int

function sumOf(v Vec4) returns Int
	return try v.get(0) + v.get(1) + v.get(2) + v.get(3) otherwise panic("out of range")
end 'sumOf'

function main() returns ExitCode
	var v = Buf.create(4)
	v.set(2, value: 5)
	print("{v.count()} {sumOf(v)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4 5
```

<!-- test: a-let-bound-a-top-level-let-and-a-countof-fold-are-constant-lengths -->
A `let` bound to a constant, a top-level `let` and a folded `countof` expression are all constants, so each array has its length in its type and its last element is read bare: `2 3 4`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

typealias Buf = FixedArray with Int

let Width = 3

function main() returns ExitCode
	let local = 2
	let a = Buf.create(local)
	let b = Buf.create(Width)
	let c = Buf.create(countof(Vec3) + 1)
	print("{a.count()} {b.count()} {c.count()} {try a.get(1) + b.get(2) + c.get(3) otherwise panic("out of range")}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 3 4 0
```

<!-- test: a-var-length-is-the-constant-it-holds-where-it-is-read -->
A `var` that is reassigned only after the `create` still holds the known constant where the `create` reads it, so its array has the length in its type and a bare `get` at a proven index is legal: `3 0 4`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Buf = FixedArray with Int

function main() returns ExitCode
	var n = 3 as ElementIndex
	let buf = Buf.create(n)
	n = n + 1
	print("{buf.count()} {try buf.get(0) otherwise panic("out of range")} {n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 0 4
```

<!-- test: a-loop-counter-length-is-runtime-sized -->
A loop counter is no constant, so each array is runtime-sized and `try` on its `get` is required, not refused: `6 0`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Buf = FixedArray with Int

function main() returns ExitCode
	var total = 0 as Int
	var firsts = 0 as Int
	for n in 1 to 3 'each'
		let buf = Buf.create(n)
		total = try total + (buf.count() as Int) otherwise panic("out of range")
		firsts = try firsts + (try buf.get(0) otherwise -100) otherwise panic("out of range")
	end 'each'
	print("{total} {firsts}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
6 0
```

<!-- test: error.try-on-a-proven-index-of-a-constant-length-create -->
The array is a `FixedArray with 4 Int`, so slot 0 is proven and the `try` is E3944, exactly as on a `Vec4`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Buf = FixedArray with Int

function main() returns ExitCode
	let buf = Buf.create(4)
	let first = try buf.get(0) otherwise -1
	return try first as ExitCode otherwise panic("a small value")
end 'main'
```
```maxoncstderr
error E3944: <fragment>:8:14: 'buf.get(0)' cannot fail here: its index is proven inside the collection, so this 'try' handles a failure that never happens; remove the 'try' and its handler
```

<!-- test: error.a-constant-index-past-a-constant-length -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias Buf = FixedArray with Int

function main() returns ExitCode
	let buf = Buf.create(4)
	let last = buf.get(4)
	return last as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/fixed-array/error.a-constant-index-past-a-constant-length.maxon:8:21: Value 4 is outside the range of the indices of 'FixedArray with 4' (int(0 to 3))
```

<!-- test: error.a-constant-length-of-zero -->
A fixed array of zero constant length has nothing to hold: it is E2069, as `FixedArray with 0 Int` is.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Buf = FixedArray with Int

function main() returns ExitCode
	let buf = Buf.create(0)
	return buf.count() as ExitCode
end 'main'
```
```maxoncstderr
error E2069: specs/fixed-array/error.a-constant-length-of-zero.maxon:7:23: A `FixedArray` element count runs from 1 to 4294967295, and create's length is the constant 0
```

<!-- test: a-top-level-let-of-a-constant-length-create-is-sized -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias Buf = FixedArray with Int

let table = Buf.create(4)

function main() returns ExitCode
	print("{table.count()} {table.get(3)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4 0
```

<!-- test: a-sized-fixed-array-widens-to-runtime-sized -->
A `Vec3` is accepted where a `Buf` is declared: the record's length is the 3 the type states, so nothing converts. The callee sees a runtime-sized array, so its `get` needs `try`: `14`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

typealias Buf = FixedArray with Int

function describe(buf Buf) returns Int
	let last = try buf.get(2) otherwise -1
	return try (buf.count() as Int) * 3 + last otherwise panic("out of range")
end 'describe'

function main() returns ExitCode
	var v = Vec3.create()
	v.set(2, value: 5)
	print("{describe(v)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
14
```

<!-- test: a-literal-through-a-runtime-sized-alias-is-sized -->
`Buf from [...]` writes its length, so it is a `FixedArray with 3 Int` and its bare `get` at 2 is proven: `3 30`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Buf = FixedArray with Int

function main() returns ExitCode
	let buf = Buf from [10, 20, 30]
	print("{buf.count()} {buf.get(2)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 30
```

<!-- test: error.a-runtime-sized-value-where-a-sized-one-is-declared -->
The widening runs one way. A runtime-sized value has no length in its type to satisfy a `Vec3`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

typealias Buf = FixedArray with Int

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function takes(v Vec3) returns Int
	return v.get(0)
end 'takes'

function main() returns ExitCode
	let buf = Buf.create(launder(3))
	return takes(buf) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/fixed-array/error.a-runtime-sized-value-where-a-sized-one-is-declared.maxon:18:9: argument type mismatch for 'v': expected 'Vec3', got 'Buf'
```

<!-- test: error.fixed-array-with-a-constant-name-as-count -->
The count of a `FixedArray with` spelling is an integer literal. A name before the element type is not part of the spelling, so the parser stops at the element type that follows it.
```maxon
typealias Int = int(i64.min to i64.max)

let K = 3

typealias Vec = FixedArray with K Int

function main() returns ExitCode
	return K as ExitCode
end 'main'
```
```maxoncstderr
error E2010: <fragment>:6:35: Expected the end of the line but got 'Int'
```

<!-- test: error.fixed-array-with-a-negative-count -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec = FixedArray with -3 Int

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2069: <fragment>:4:33: A `FixedArray` element count runs from 1 to 4294967295, and the element count of a `FixedArray` type is an integer literal, not `-3`
```

<!-- test: error.fixed-array-with-a-float-count -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec = FixedArray with 3.5 Int

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2010: <fragment>:4:33: Expected 'Self', 'export', 'int', '(' or a name but got '3.5'
```

<!-- test: runtime-sized-as-an-array-element -->
A runtime-sized array is an element of a growable `Array`, and a sized one pushed there widens to the element type. Each element answers its own length when it is read back and written through: `2 4 7`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Buf = FixedArray with Int

typealias Bufs = Array with Buf

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function main() returns ExitCode
	var bufs = Bufs.create(0)
	bufs.push(Buf.create(launder(2)))
	bufs.push(Buf.create(4))
	var second = (bufs.get(1)).clone()
	try second.set(3, value: 7) otherwise panic("set")
	let first = bufs.get(0)
	let written = try second.get(3) otherwise panic("get")
	print("{first.count()} {second.count()} {written}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 4 7
```

<!-- test: runtime-sized-in-a-closure -->
A closure reads a runtime-sized array it captured, and the length it sees is the record's: `14`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Buf = FixedArray with Int

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function main() returns ExitCode
	var buf = Buf.create(launder(5))
	try buf.set(4, value: 9) otherwise panic("set")
	let probe = function() gives try (try buf.get(4) otherwise -1) + (buf.count() as Int) otherwise panic("out of range")
	print("{probe()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
14
```

<!-- test: error.a-runtime-sized-alias-is-not-built-by-a-struct-literal -->
A runtime-sized alias is built by `create(n)` alone. A struct literal of it is the refusal every record gets.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Buf = FixedArray with Int

function main() returns ExitCode
	let buf = Buf{}
	return buf.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3076: specs/fixed-array/error.a-runtime-sized-alias-is-not-built-by-a-struct-literal.maxon:7:12: type 'Buf' can only be constructed from within its own methods; use a static factory method instead
```

<!-- test: error.an-inner-runtime-sized-alias-literal-states-no-length -->
Inside the type that declares the alias, `Cells{}` would be an empty container for a growable `Array`; for a runtime-sized fixed array there is no length to build it at.
```maxon
typealias Int = int(i64.min to i64.max)

type Holder
	typealias Cells = FixedArray with Int

	static function make() returns Int
		let cells = Cells{}
		return cells.count() as Int
	end 'make'
end 'Holder'

function main() returns ExitCode
	return try Holder.make() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3194: <fragment>:8:15: 'Cells' states no length in its type, so 'create' needs one: write 'Cells.create(n)'
```

<!-- test: runtime-sized-reached-through-a-witness-reads-its-record-length -->
An interface conformance declared on `extension FixedArray` is dispatched through a witness table. The table's adapter passes the count the impl reads, and for a runtime-sized instance that count is the receiver's record length: `6`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Buf = FixedArray with Int

interface Measured
	function measure() returns Count
end 'Measured'

extension FixedArray implements Measured
	function measure() returns Count
		return countof(Self)
	end 'measure'
end 'FixedArray'

type Probe uses Item where Item implements Measured
	var item as Item

	static function create(item Item) returns Self where Item implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function measured() returns Count
		return self.item.measure()
	end 'measured'
end 'Probe'

typealias BufProbe = Probe with Buf

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function main() returns ExitCode
	let probe = BufProbe.create(Buf.create(launder(6)))
	print("{probe.measured()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
6
```

<!-- test: error.a-static-witness-reading-countof-Self-through-a-runtime-sized-alias -->
A `static` requirement is not dispatchable through a type parameter at all, so a witness table can never hand a runtime-sized instance a count that only a record could answer: the call is refused before any table is read.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Buf = FixedArray with Int

interface Counting
	static function slots() returns Count
end 'Counting'

extension FixedArray implements Counting
	static function slots() returns Count
		return countof(Self)
	end 'slots'
end 'FixedArray'

type Probe uses Item where Item implements Counting
	var item as Item

	static function create(item Item) returns Self where Item implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function slots() returns Count
		return Item.slots()
	end 'slots'
end 'Probe'

typealias BufProbe = Probe with Buf

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function main() returns ExitCode
	let probe = BufProbe.create(Buf.create(launder(6)))
	print("{probe.slots()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3116: specs/fixed-array/error.a-static-witness-reading-countof-Self-through-a-runtime-sized-alias.maxon:24:15: 'Item.slots' is a `static` requirement, and a `static` member has no receiver to dispatch on — so the type parameter 'Item' cannot reach it. Call a `static` member on a concrete type
```

<!-- test: a-conditional-joins-a-sized-and-a-runtime-sized-fixed-array-in-either-order -->
The two arms meet in a type that holds either, which is the runtime-sized one whichever arm is written first. Both results are runtime-sized, so `get` needs `try`: `8 8 0 0`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

typealias Buf = FixedArray with Int

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function main() returns ExitCode
	let flag = launder(1) == 1
	let first = Vec3.create() if flag else Buf.create(launder(5))
	let second = Buf.create(launder(5)) if flag else Vec3.create()
	let a = try first.get(0) otherwise -1
	let b = try second.get(0) otherwise -1
	print("{first.count() + second.count()} {second.count() + first.count()} {a} {b}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
8 8 0 0
```

<!-- test: a-generic-type-built-from-a-sized-and-a-runtime-sized-fixed-array-in-either-order -->
A generic factory takes the type argument from its arguments. A sized and a runtime-sized fixed array give the runtime-sized one whichever is written first: `8 8`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

typealias Buf = FixedArray with Int

type Pair uses T
	export var left as T
	export var right as T

	static function create(left T, right T) returns Self where T implements Copyable
		return Self{left: left.clone(), right: right.clone()}
	end 'create'
end 'Pair'

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function main() returns ExitCode
	let sizedFirst = Pair.create(Vec3.create(), right: Buf.create(launder(5)))
	let runtimeFirst = Pair.create(Buf.create(launder(5)), right: Vec3.create())
	print("{sizedFirst.left.count() + sizedFirst.right.count()} {runtimeFirst.left.count() + runtimeFirst.right.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
8 8
```

<!-- test: a-sized-fixed-array-widens-on-a-return-and-on-a-field-store -->
A `Vec3` returned from a function declared to return a `Buf`, written into a `Buf` field by a struct literal and stored into it by a later assignment: `3 3 3`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

typealias Buf = FixedArray with Int

type Holder
	export var cells as Buf

	static function create() returns Holder
		return Holder{cells: Vec3.create()}
	end 'create'
end 'Holder'

function make() returns Buf
	return Vec3.create()
end 'make'

function main() returns ExitCode
	let made = make()
	var holder = Holder.create()
	let first = holder.cells.count()
	holder.cells = Vec3.create()
	print("{made.count()} {first} {holder.cells.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 3 3
```

<!-- test: a-literal-through-an-inner-runtime-sized-alias-is-sized -->
`Cells from [...]` inside the type that declares the alias writes its length, so the result is a `FixedArray with 3 Int` and a bare `get` at 2 is proven: `3 6`.
```maxon
typealias Int = int(i64.min to i64.max)

type Holder
	typealias Cells = FixedArray with Int

	static function make() returns Int
		let cells = Cells from [4, 5, 6]
		return try (cells.count() as Int) * 100 + cells.get(2) otherwise panic("out of range")
	end 'make'
end 'Holder'

function main() returns ExitCode
	print("{Holder.make()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
306
```

<!-- test: error.a-constant-length-above-the-largest-count -->
A constant length past `4294967295` cannot be a type's count either: it is E2069.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Buf = FixedArray with Int

function main() returns ExitCode
	let buf = Buf.create(4294967296)
	return buf.count() as ExitCode
end 'main'
```
```maxoncstderr
error E2069: specs/fixed-array/error.a-constant-length-above-the-largest-count.maxon:7:23: A `FixedArray` element count runs from 1 to 4294967295, and create's length is the constant 4294967296
```

<!-- test: a-negative-runtime-length-panics-at-its-cast -->
A length that is negative at run time is not an `ElementIndex`: the cast that proves it is a `try` whose `otherwise` panics.
```maxon
typealias Signed = int(i64.min to i64.max)

typealias Buf = FixedArray with Signed

function launder(n Signed) returns Signed
	return n
end 'launder'

function main() returns ExitCode
	let length = try launder(-1) as ElementIndex otherwise panic("a negative length")
	let buf = Buf.create(length)
	return try buf.count() as ExitCode otherwise panic("a small count")
end 'main'
```
```exitcode
2
```
```stderr
panic at a-negative-runtime-length-panics-at-its-cast.test:11: a negative length
Stack trace:
  in export::main
```

<!-- test: error.a-negative-constant-length-is-one-diagnostic -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias Buf = FixedArray with Int

function main() returns ExitCode
	let buf = Buf.create(-1)
	return buf.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/fixed-array/error.a-negative-constant-length-is-one-diagnostic.maxon:7:16: Value -1 is outside the range of 'ElementIndex' (int(0 to 18446744073709551615))
```

<!-- test: error.an-interface-parameter-a-requirement-returns-is-refused-by-a-borrow-free-generic-for-the-reason -->
A parameter that an interface's `where` bounds and a requirement returns by value may be bound to a type that holds a borrow,
as `Iterable`'s iterator is, so a `FixedArray` of it, which stands only for types that hold none, is refused, and the refusal
says why: it is not the parameter that holds a borrow.
```maxon
typealias Int = int(i64.min to i64.max)

interface Sized uses Element where Element implements Copyable
	typealias Slot = FixedArray with 4 Element
	function tally() returns Int
	function first() returns Element
end 'Sized'

type Bag uses Element implements Sized with Element where Element implements Copyable
	typealias Slot = FixedArray with 4 Element
	var n as Int
	var head as Element

	function tally() returns Int
		return n
	end 'tally'

	function first() returns Element
		return head.clone()
	end 'first'
end 'Bag'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/fixed-array/error.an-interface-parameter-a-requirement-returns-is-refused-by-a-borrow-free-generic-for-the-reason.maxon:5:19: 'Element' may stand for a type that holds a borrow, because a requirement of the interface 'Sized', or of one it extends, returns it by value, and 'FixedArray' stands only for types that hold none, so it cannot stand for the type parameter 'Element', whose code may store, return or box its values; keep the value in a local and pass it to the functions that use it, or walk the collection with 'for'
```

<!-- test: runtime-sized-reached-through-a-witness-table-that-also-holds-a-static-requirement -->
A conformance whose interface also declares a `static` requirement reading the count builds a table with a slot for each. The instance slot reads the record's length; the static slot is never dispatched through the type parameter, so the table needs no receiver for it: `6`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Buf = FixedArray with Int

interface Measured
	function measure() returns Count
	static function slots() returns Count
end 'Measured'

extension FixedArray implements Measured
	function measure() returns Count
		return countof(Self)
	end 'measure'

	static function slots() returns Count
		return countof(Self)
	end 'slots'
end 'FixedArray'

type Probe uses Item where Item implements Measured
	var item as Item

	static function create(item Item) returns Self where Item implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function measured() returns Count
		return self.item.measure()
	end 'measured'
end 'Probe'

typealias BufProbe = Probe with Buf

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function main() returns ExitCode
	let probe = BufProbe.create(Buf.create(launder(6)))
	print("{probe.measured()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
6
```

<!-- test: a-sized-fixed-array-minted-in-two-files-is-one-type -->
`Buf.create(4)` in one file and `Buf from [...]` in another each build a `FixedArray with 4 Int` while their bodies are parsed. Both are the one instance the `Vec4` alias names, so each value crosses to a `Vec4` parameter in the other file: `9 4`.
```maxon
// --- file: lib/types.maxon
typealias Int = int(i64.min to i64.max)

typealias Vec4 = FixedArray with 4 Int

typealias Buf = FixedArray with Int

// --- file: lib/a.maxon
function fromA() returns Vec4
	return Buf.create(4)
end 'fromA'

function lastOf(v Vec4) returns Int
	return v.get(3)
end 'lastOf'

// --- file: lib/b.maxon
function sumB(v Vec4) returns Int
	let own = Buf from [1, 2, 3, 4]
	return try v.get(3) + lastOf(own) otherwise panic("out of range")
end 'sumB'

// --- file: lib/main.maxon
function main() returns ExitCode
	var v = fromA()
	v.set(3, value: 5)
	print("{sumB(v)} {try lastOf(Buf.create(4)) + 4 otherwise panic("out of range")}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9 4
```

<!-- test: a-try-otherwise-joins-a-sized-and-a-runtime-sized-fixed-array-in-either-order -->
The call's result and its fallback meet in the runtime-sized type whichever of them is the sized one, as the arms of a conditional do. Each result is runtime-sized, so `get` needs `try`, and each keeps the length of the array that reached the merge: `5 5 3 3 0 0`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

typealias Buf = FixedArray with Int

enum ProbeError implements Error
	failed
end 'ProbeError'

function sizedOrFail(fail bool) returns Vec3 throws ProbeError
	if fail 'failing'
		throw ProbeError.failed
	end 'failing'
	return Vec3.create()
end 'sizedOrFail'

function runtimeOrFail(fail bool, n ElementIndex) returns Buf throws ProbeError
	if fail 'failing'
		throw ProbeError.failed
	end 'failing'
	return Buf.create(n)
end 'runtimeOrFail'

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function main() returns ExitCode
	let first = try sizedOrFail(true) otherwise Buf.create(launder(5))
	let second = try runtimeOrFail(false, n: launder(5)) otherwise Vec3.create()
	let third = try sizedOrFail(false) otherwise Buf.create(launder(5))
	let fourth = try runtimeOrFail(true, n: launder(5)) otherwise Vec3.create()
	let a = try first.get(0) otherwise -1
	let b = try third.get(0) otherwise -1
	print("{first.count()} {second.count()} {third.count()} {fourth.count()} {a} {b}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5 5 3 3 0 0
```

## A Sized Fixed Array Reads Back Every Element At Every Width

Every element a fixed array is given reads back through `get`, `for` and `clone`, at every element width and through a generic body.

<!-- test: a-sized-fixed-array-reads-back-every-element-at-every-width -->
<!-- tier: stdlib -->
A fixed array whose type states its length keeps every element it is given at each element width: a `Byte` or a `bits(8)`, a 16-bit element, a 32-bit one, a `bool`, an `int(0 to 3)` and an `int(0 to 15)`. Every element written through `set` reads back through `get`, through `for` and through a `clone`.
```maxon
typealias Half = int(0 to 65535)

typealias Wide = int(0 to u32.max)

typealias Octet = bits(8)

typealias Lane = bits(16)

typealias Crumb = int(0 to 3)

typealias Nibble = int(0 to 15)

typealias Bytes = FixedArray with 300 Byte

typealias Halves = FixedArray with 300 Half

typealias Wides = FixedArray with 300 Wide

typealias Octets = FixedArray with 300 Octet

typealias Lanes = FixedArray with 300 Lane

typealias Flags = FixedArray with 301 bool

typealias Crumbs = FixedArray with 301 Crumb

typealias Nibbles = FixedArray with 301 Nibble

function bytes() returns String
	var cells = Bytes.create()
	for at in 0 upto 300 'write'
		cells.set(at, value: (at mod 251) as Byte)
	end 'write'
	var viaGet = 0 as Count
	for at in 0 upto 300 'readEach'
		viaGet = try viaGet + (cells.get(at) as Count) otherwise panic("a small sum")
	end 'readEach'
	var viaFor = 0 as Count
	for cell in cells 'walk'
		viaFor = try viaFor + (cell as Count) otherwise panic("a small sum")
	end 'walk'
	var viaClone = 0 as Count
	let copy = cells.clone()
	for cell in copy 'walkCopy'
		viaClone = try viaClone + (cell as Count) otherwise panic("a small sum")
	end 'walkCopy'
	return "byte {viaGet} {viaFor} {viaClone}"
end 'bytes'

function halves() returns String
	var cells = Halves.create()
	for at in 0 upto 300 'write'
		cells.set(at, value: ((at * 217) mod 65536) as Half)
	end 'write'
	var viaGet = 0 as Count
	for at in 0 upto 300 'readEach'
		viaGet = try viaGet + (cells.get(at) as Count) otherwise panic("a small sum")
	end 'readEach'
	var viaFor = 0 as Count
	for cell in cells 'walk'
		viaFor = try viaFor + (cell as Count) otherwise panic("a small sum")
	end 'walk'
	var viaClone = 0 as Count
	let copy = cells.clone()
	for cell in copy 'walkCopy'
		viaClone = try viaClone + (cell as Count) otherwise panic("a small sum")
	end 'walkCopy'
	return "half {viaGet} {viaFor} {viaClone}"
end 'halves'

function wides() returns String
	var cells = Wides.create()
	for at in 0 upto 300 'write'
		cells.set(at, value: ((at * 16777259) mod 4294967296) as Wide)
	end 'write'
	var viaGet = 0 as Count
	for at in 0 upto 300 'readEach'
		viaGet = try viaGet + (cells.get(at) as Count) otherwise panic("a small sum")
	end 'readEach'
	var viaFor = 0 as Count
	for cell in cells 'walk'
		viaFor = try viaFor + (cell as Count) otherwise panic("a small sum")
	end 'walk'
	var viaClone = 0 as Count
	let copy = cells.clone()
	for cell in copy 'walkCopy'
		viaClone = try viaClone + (cell as Count) otherwise panic("a small sum")
	end 'walkCopy'
	return "wide {viaGet} {viaFor} {viaClone}"
end 'wides'

function octets() returns String
	var cells = Octets.create()
	for at in 0 upto 300 'write'
		cells.set(at, value: (at mod 251) as Octet)
	end 'write'
	var viaGet = 0 as Count
	for at in 0 upto 300 'readEach'
		viaGet = try viaGet + (cells.get(at) as Count) otherwise panic("a small sum")
	end 'readEach'
	var viaFor = 0 as Count
	for cell in cells 'walk'
		viaFor = try viaFor + (cell as Count) otherwise panic("a small sum")
	end 'walk'
	var viaClone = 0 as Count
	let copy = cells.clone()
	for cell in copy 'walkCopy'
		viaClone = try viaClone + (cell as Count) otherwise panic("a small sum")
	end 'walkCopy'
	return "octet {viaGet} {viaFor} {viaClone}"
end 'octets'

function lanes() returns String
	var cells = Lanes.create()
	for at in 0 upto 300 'write'
		cells.set(at, value: ((at * 217) mod 65536) as Lane)
	end 'write'
	var viaGet = 0 as Count
	for at in 0 upto 300 'readEach'
		viaGet = try viaGet + (cells.get(at) as Count) otherwise panic("a small sum")
	end 'readEach'
	var viaFor = 0 as Count
	for cell in cells 'walk'
		viaFor = try viaFor + (cell as Count) otherwise panic("a small sum")
	end 'walk'
	var viaClone = 0 as Count
	let copy = cells.clone()
	for cell in copy 'walkCopy'
		viaClone = try viaClone + (cell as Count) otherwise panic("a small sum")
	end 'walkCopy'
	return "lane {viaGet} {viaFor} {viaClone}"
end 'lanes'

function flags() returns String
	var cells = Flags.create()
	for at in 0 upto 301 'write'
		cells.set(at, value: at mod 3 == 0)
	end 'write'
	var viaGet = 0 as Count
	for at in 0 upto 301 'readEach'
		if cells.get(at) 'set'
			viaGet = try viaGet + 1 otherwise panic("a small sum")
		end 'set'
	end 'readEach'
	var viaFor = 0 as Count
	for cell in cells 'walk'
		if cell 'set'
			viaFor = try viaFor + 1 otherwise panic("a small sum")
		end 'set'
	end 'walk'
	var viaClone = 0 as Count
	let copy = cells.clone()
	for cell in copy 'walkCopy'
		if cell 'set'
			viaClone = try viaClone + 1 otherwise panic("a small sum")
		end 'set'
	end 'walkCopy'
	return "flag {viaGet} {viaFor} {viaClone}"
end 'flags'

function crumbs() returns String
	var cells = Crumbs.create()
	for at in 0 upto 301 'write'
		cells.set(at, value: (at mod 4) as Crumb)
	end 'write'
	var viaGet = 0 as Count
	for at in 0 upto 301 'readEach'
		viaGet = try viaGet + (cells.get(at) as Count) otherwise panic("a small sum")
	end 'readEach'
	var viaFor = 0 as Count
	for cell in cells 'walk'
		viaFor = try viaFor + (cell as Count) otherwise panic("a small sum")
	end 'walk'
	var viaClone = 0 as Count
	let copy = cells.clone()
	for cell in copy 'walkCopy'
		viaClone = try viaClone + (cell as Count) otherwise panic("a small sum")
	end 'walkCopy'
	return "crumb {viaGet} {viaFor} {viaClone}"
end 'crumbs'

function nibbles() returns String
	var cells = Nibbles.create()
	for at in 0 upto 301 'write'
		cells.set(at, value: (at mod 16) as Nibble)
	end 'write'
	var viaGet = 0 as Count
	for at in 0 upto 301 'readEach'
		viaGet = try viaGet + (cells.get(at) as Count) otherwise panic("a small sum")
	end 'readEach'
	var viaFor = 0 as Count
	for cell in cells 'walk'
		viaFor = try viaFor + (cell as Count) otherwise panic("a small sum")
	end 'walk'
	var viaClone = 0 as Count
	let copy = cells.clone()
	for cell in copy 'walkCopy'
		viaClone = try viaClone + (cell as Count) otherwise panic("a small sum")
	end 'walkCopy'
	return "nibble {viaGet} {viaFor} {viaClone}"
end 'nibbles'

function main() returns ExitCode
	print("{bytes()}\n")
	print("{halves()}\n")
	print("{wides()}\n")
	print("{octets()}\n")
	print("{lanes()}\n")
	print("{flags()}\n")
	print("{crumbs()}\n")
	print("{nibbles()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
byte 32551 32551 32551
half 9732450 9732450 9732450
wide 563481505126 563481505126 563481505126
octet 32551 32551 32551
lane 9732450 9732450 9732450
flag 101 101 101
crumb 450 450 450
nibble 2238 2238 2238
```

<!-- test: a-second-type-parameter-holds-and-reads-back-its-own-instantiation -->
<!-- tier: stdlib -->
A generic type holding a fixed array over its SECOND parameter keeps the elements of that parameter's instantiation, whatever the first parameter is: a `Byte` beside an `Integer`, a `bool` beside a `String`. Every element reads back through `get` and through `for`.
```maxon
typealias Integer = int(i64.min to i64.max)

type Two uses A, B where B implements Copyable
	typealias Cells = FixedArray with 8 B
	var tag as A
	var cells as Cells

	static function create(consumes tag A, consumes fill B) returns Self
		return Self{tag: tag, cells: Cells.create(value: fill)}
	end 'create'

	function put(mutates self, at ElementIndex, consumes value B)
		try cells.set(at, value: value) otherwise panic("put")
	end 'put'

	function take(at ElementIndex) returns B
		return (try cells.get(at) otherwise panic("take")).clone()
	end 'take'

	function walked() returns Count
		var walked = 0 as Count
		for _ in cells 'walk'
			walked = try walked + 1 otherwise panic("a small count")
		end 'walk'
		return walked
	end 'walked'

end 'Two'

typealias ByteTwo = Two with (Integer, Byte)

typealias FlagTwo = Two with (String, bool)

function main() returns ExitCode
	var bytes = ByteTwo.create(7, fill: 0)
	var flags = FlagTwo.create("flags", fill: false)
	for at in 0 upto 8 'write'
		bytes.put(at, value: (at * 31) as Byte)
		flags.put(at, value: at mod 3 == 0)
	end 'write'
	var byteSum = 0 as Count
	var flagCount = 0 as Count
	for at in 0 upto 8 'read'
		byteSum = byteSum + (bytes.take(at) as Count)
		if flags.take(at) 'set'
			flagCount = flagCount + 1
		end 'set'
	end 'read'
	print("byte {byteSum} {bytes.walked()}\n")
	print("flag {flagCount} {flags.walked()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
byte 868 8
flag 3 8
```

<!-- test: a-nested-generic-passes-its-instantiation-to-the-fixed-array-it-holds-and-reads-back -->
<!-- tier: stdlib -->
A generic `Outer uses T` holding an `Inner with T`, whose `create` builds a `FixedArray with 6 T`, reaches that array through its instantiation: the elements read back at `T`'s own type, a `Byte` and a `bool`.
```maxon
type Inner uses T where T implements Copyable
	typealias Slots = FixedArray with 6 T
	var slots as Slots

	static function create(consumes fill T) returns Self
		return Self{slots: Slots.create(value: fill)}
	end 'create'

	function put(mutates self, at ElementIndex, consumes value T)
		try slots.set(at, value: value) otherwise panic("put")
	end 'put'

	function take(at ElementIndex) returns T
		return (try slots.get(at) otherwise panic("take")).clone()
	end 'take'

end 'Inner'

type Outer uses T where T implements Copyable
	typealias Held = Inner with T
	var inner as Held

	static function create(consumes fill T) returns Self
		return Self{inner: Held.create(fill)}
	end 'create'

	function put(mutates self, at ElementIndex, consumes value T)
		inner.put(at, value: value)
	end 'put'

	function take(at ElementIndex) returns T
		return inner.take(at)
	end 'take'

end 'Outer'

typealias ByteOuter = Outer with Byte

typealias FlagOuter = Outer with bool

function main() returns ExitCode
	var bytes = ByteOuter.create(0)
	var flags = FlagOuter.create(false)
	for at in 0 upto 6 'write'
		bytes.put(at, value: (at * 41) as Byte)
		flags.put(at, value: at mod 2 == 1)
	end 'write'
	var byteSum = 0 as Count
	var flagCount = 0 as Count
	for at in 0 upto 6 'read'
		byteSum = byteSum + (bytes.take(at) as Count)
		if flags.take(at) 'set'
			flagCount = flagCount + 1
		end 'set'
	end 'read'
	print("byte {byteSum}\n")
	print("flag {flagCount}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
byte 615
flag 3
```

<!-- test: a-user-generic-over-a-bool-and-a-small-range-reads-back-every-element -->
<!-- tier: stdlib -->
A user generic over a `bool` and over an `int(0 to 3)` writes forty elements through its own body, and every element reads back through it.
```maxon
typealias Crumb = int(0 to 3)

type Bits uses T where T implements Copyable
	typealias Cells = FixedArray with 40 T
	var cells as Cells

	static function create(consumes fill T) returns Self
		return Self{cells: Cells.create(value: fill)}
	end 'create'

	function put(mutates self, at ElementIndex, consumes value T)
		try cells.set(at, value: value) otherwise panic("put")
	end 'put'

	function take(at ElementIndex) returns T
		return (try cells.get(at) otherwise panic("take")).clone()
	end 'take'

end 'Bits'

typealias FlagBits = Bits with bool

typealias CrumbBits = Bits with Crumb

function main() returns ExitCode
	var flags = FlagBits.create(false)
	var crumbs = CrumbBits.create(0)
	for at in 0 upto 40 'write'
		flags.put(at, value: at mod 5 == 0)
		crumbs.put(at, value: (at mod 4) as Crumb)
	end 'write'
	var flagCount = 0 as Count
	var crumbSum = 0 as Count
	for at in 0 upto 40 'read'
		if flags.take(at) 'set'
			flagCount = flagCount + 1
		end 'set'
		crumbSum = crumbSum + (crumbs.take(at) as Count)
	end 'read'
	print("flag {flagCount}\n")
	print("crumb {crumbSum}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
flag 8
crumb 60
```
