---
feature: array-declared-record
status: stable
keywords: [array, own declaration, library array, literal, member resolution, Equatable, Hashable]
category: types
---

# A program's own `type Array`

## Documentation

A program may declare its own `type Array`. It is an ordinary type, another than the library's `Array`: in the files of the
program the bare name means the program's declaration, and every array the library makes (`String.split`, `toByteArray`,
`b"…"`) and every literal (`[4, 5]`) is the library's. Two arrays in one program are two types.

- **A member resolves by the receiver's own declaration.** A member only the program's `Array` declares is not served on a
  value the library produced, and a member only the library's declares is not served on the program's own. A member both
  declare (`get`, `count`, `hash`, `equals`) answers for each receiver from its own declaration, with the types of that
  declaration.
- **A value is not shared between them.** The program's `Array with T` is refused where the library's is expected, and the
  other way round (E3005).
- **A program declares no container over the raw buffer.** No literal marker (`BuiltinArrayLiteral`) is declared, so a record
  that implements one, maxon's way of declaring a container of its own, is refused at the type's name (E3015); the raw
  buffer itself, `__ManagedMemory`, is library-tier surface (E3185 outside `stdlib/` and `runtime/`).

The cases below declare an `Array` whose fields are ordinary: a held element and a count stand in for the storage.

## Tests

<!-- test: error.a-literal-marker-is-no-interface-a-record-can-implement -->
A literal marker is no interface a program can implement: the clause names an interface that no module declares, and
the record that names it, whatever it is called and whatever it holds, is refused at the type's name.
```maxon
type Array uses Element implements BuiltinArrayLiteral
	var size as Count

	static function create() returns Self
		return Self{size: 0}
	end 'create'
end 'Array'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3015: <fragment>:2:6: type 'Array' implements unknown interface 'BuiltinArrayLiteral'
```

<!-- test: error.a-library-only-member-is-not-served-on-the-programs-own-array -->
`truncate` is declared on the library's `Array` and on nothing else in this program, so a value of the program's own
`Array` has no such member: the two arrays are two types.
```maxon
type Array uses Element where Element implements Copyable
	var held as Element
	var size as Count

	static function create(first Element) returns Self
		return Self{held: first.clone(), size: 1}
	end 'create'

	function count() returns Count
		return size
	end 'count'
end 'Array'

typealias MyBytes = Array with Byte

function main() returns ExitCode
	var mine = MyBytes.create(72)
	mine.truncate(0)
	return try mine.count() as ExitCode otherwise panic("a small count")
end 'main'
```
```maxoncstderr
error E4006: <fragment>:19:7: Type 'Array' has no method named 'truncate'
```

<!-- test: a-compiler-minted-literal-is-the-library-array -->
`b"Hi!"` and `[4, 5]` name no declaration, and the array they make is the library's even though the program declares an
`Array` of its own: `isEmpty` is declared on the library's array and on nothing in the program's, so it answers for both.
The program prints `false false` and exits 5.
```maxon
public type Array uses Element where Element implements Copyable
	var held as Element

	static function create(first Element) returns Self
		return Self{held: first.clone()}
	end 'create'
end 'Array'

function main() returns ExitCode
	let bytes = b"Hi!"
	let nums = [4, 5]
	print("{bytes.isEmpty()} {nums.isEmpty()}")
	return try (bytes.count() + nums.count()) as ExitCode otherwise panic("a small count")
end 'main'
```
```exitcode
5
```
```stdout
false false
```

<!-- test: a-minted-managed-element-literal-is-the-library-array-and-balances -->
The same with a managed element: `["a", "bb"]` is the library's `Array with String`, `contains` is served from the
library's declaration, and the two `String` records are freed once each (a leak exits 101).
```maxon
public type Array uses Element where Element implements Copyable
	var held as Element

	static function create(first Element) returns Self
		return Self{held: first.clone()}
	end 'create'
end 'Array'

function main() returns ExitCode
	let words = ["a", "bb"]
	print("{words.contains("bb")}")
	return try words.count() as ExitCode otherwise panic("a small count")
end 'main'
```
```exitcode
2
```
```stdout
true
```

<!-- test: a-declared-get-keyed-by-a-string-is-the-declarations-own -->
The record declares `get` keyed by a `String`, which no element index can be, so the call reaches the declaration's own
body.
```maxon
typealias Num = int(0 to 1000)

type Array uses Element where Element implements Copyable
	var held as Element
	var size as Count

	static function create(first Element) returns Self
		return Self{held: first.clone(), size: 1}
	end 'create'

	function get(key String) returns Element
		return held.clone()
	end 'get'
end 'Array'

typealias NumArray = Array with Num

function main() returns ExitCode
	let a = NumArray.create(42)
	return try a.get("") as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: error.a-declared-get-keyed-by-a-string-refuses-an-index -->
The same declaration handed an integer is an argument of the wrong type for `key`.
```maxon
typealias Num = int(0 to 1000)

type Array uses Element where Element implements Copyable
	var held as Element
	var size as Count

	static function create(first Element) returns Self
		return Self{held: first.clone(), size: 1}
	end 'create'

	function get(key String) returns Element
		return held.clone()
	end 'get'
end 'Array'

typealias NumArray = Array with Num

function main() returns ExitCode
	let a = NumArray.create(42)
	return a.get(0) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: <fragment>:21:11: argument type mismatch for 'key': expected 'String', got 'int'
```

<!-- test: a-library-array-is-indexed-by-the-librarys-get-when-the-program-declares-another -->
The program's `get` is keyed by a `String`, and the library array `String.split` returns still takes an element index:
the index is judged against the library's own declaration.
```maxon
public type Array uses Element where Element implements Copyable
	var held as Element

	static function create(first Element) returns Self
		return Self{held: first.clone()}
	end 'create'

	function get(key String) returns Element
		return held.clone()
	end 'get'
end 'Array'

function main() returns ExitCode
	let parts = "ab,c".split(",")
	let first = try parts.get(0) otherwise "none"
	return try first.count() as ExitCode otherwise panic("a small count")
end 'main'
```
```exitcode
2
```

<!-- test: error.a-library-arrays-count-keeps-the-librarys-type-when-the-program-declares-another -->
The program's `count` answers `Small`, and the library array `String.split` returns still answers `Count`: a `Small`
parameter refuses it.
```maxon
typealias Small = int(0 to 1)

typealias Wide = int(0 to 1000)

type Array uses Element where Element implements Copyable
	var held as Element
	var size as Count

	static function create(first Element) returns Self
		return Self{held: first.clone(), size: 1}
	end 'create'

	function count() returns Small
		return 1
	end 'count'
end 'Array'

function takesSmall(n Small) returns Wide
	return n as Wide
end 'takesSmall'

function main() returns ExitCode
	let parts = "ab,c,d".split(",")
	return takesSmall(parts.count()) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: <fragment>:25:9: argument type mismatch for 'n': expected 'Small', got 'Count' — 'Small' does not hold every value of 'Count': cast it with 'as Small', which fails or converts a value outside 'Small', or give it a type that 'Small' holds
```

<!-- test: a-declared-get-keyed-by-an-enum-is-the-declarations-own -->
An enum is not an element index either, so a `get` keyed by one is the declaration's own.
```maxon
typealias Num = int(0 to 1000)

enum End
	front
	back
end 'End'

type Array uses Element where Element implements Copyable
	var held as Element
	var size as Count

	static function create(first Element) returns Self
		return Self{held: first.clone(), size: 1}
	end 'create'

	function get(side End) returns Element
		return held.clone()
	end 'get'
end 'Array'

typealias NumArray = Array with Num

function main() returns ExitCode
	let a = NumArray.create(42)
	return try a.get(End.front) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: error.a-declared-ranged-index-refuses-another-alias -->
A `get` declared over a ranged index alias takes that alias: another alias of the same range is refused.
```maxon
typealias Num = int(0 to 1000)

typealias Slot = int(0 to 100)

typealias Other = int(0 to 100)

type Array uses Element where Element implements Copyable
	var held as Element
	var size as Count

	static function create(first Element) returns Self
		return Self{held: first.clone(), size: 1}
	end 'create'

	function get(index Slot) returns Element
		return held.clone()
	end 'get'
end 'Array'

typealias NumArray = Array with Num

function main() returns ExitCode
	var a = NumArray.create(42)
	let at = 0 as Other
	return a.get(at) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: <fragment>:26:11: argument type mismatch for 'index': expected 'Slot', got 'Other' — cast the argument with 'as Slot'
```

<!-- test: error.a-declared-ranged-index-refuses-a-string -->
A `String` is no index at all, whatever alias the declaration names.
```maxon
typealias Num = int(0 to 1000)

typealias Slot = int(0 to 100)

type Array uses Element where Element implements Copyable
	var held as Element
	var size as Count

	static function create(first Element) returns Self
		return Self{held: first.clone(), size: 1}
	end 'create'

	function get(index Slot) returns Element
		return held.clone()
	end 'get'
end 'Array'

typealias NumArray = Array with Num

function main() returns ExitCode
	var a = NumArray.create(42)
	return a.get("") as ExitCode
end 'main'
```
```maxoncstderr
error E3005: <fragment>:23:11: argument type mismatch for 'index': expected 'Slot', got 'String'
```

<!-- test: error.the-library-arrays-index-refuses-a-string -->
The library `Array`'s `get` refuses a `String` index the same way.
```maxon
typealias Num = int(0 to 1000)

typealias NumArray = Array with Num

function main() returns ExitCode
	var a = NumArray.create(0)
	a.push(42 as Num)
	return (try a.get("") otherwise 7) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/array-declared-record/error.the-library-arrays-index-refuses-a-string.maxon:9:16: argument type mismatch for 'index': expected 'ElementIndex', got 'String'
```

<!-- test: a-user-array-keeps-its-own-hash-and-equals -->
A program's own `type Array` that declares `hash` and `equals` is served by them, method and operator alike.
```maxon
typealias Num = int(0 to 1000)

type Array uses Element implements Equatable, Hashable where Element implements Copyable
	var held as Element
	var size as Count

	static function create(first Element) returns Self
		return Self{held: first.clone(), size: 1}
	end 'create'

	function count() returns Count
		return size
	end 'count'

	function hash() returns HashValue
		return 7
	end 'hash'

	function equals(other Self) returns bool
		return other.count() >= 0
	end 'equals'
end 'Array'

typealias NumArray = Array with Num

function main() returns ExitCode
	let a = NumArray.create(9)
	let b = NumArray.create(0)
	print("{a.hash()} {a.equals(b)} {a == b}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 true true
```

<!-- test: a-library-string-array-key-beside-a-user-array -->
A library `StringArray` is a working `Map` key in a program that declares its own `type Array`.
```maxon
public type Array uses Element where Element implements Copyable
	var held as Element

	static function create(first Element) returns Self
		return Self{held: first.clone()}
	end 'create'
end 'Array'

typealias Integer = int(i64.min to i64.max)

typealias Index = Map with (StringArray, Integer)

function main() returns ExitCode
	var m = Index.create()
	try m.insert("a,b".split(","), value: 7) otherwise ignore
	let found = try m.get("a,b".split(",")) otherwise 0
	print("{found}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```

<!-- test: a-library-string-array-key-is-not-hashed-by-a-user-array -->
The library `StringArray` key hashes and compares through the library's own conformance, never through the `hash` and
`equals` a program's own `type Array` declares.
```maxon
public type Array uses Element implements Hashable, Equatable where Element implements Copyable
	var held as Element

	static function create(first Element) returns Self
		return Self{held: first.clone()}
	end 'create'

	function hash() returns HashValue
		return 7
	end 'hash'

	function equals(other Self) returns bool
		return true
	end 'equals'
end 'Array'

typealias Integer = int(i64.min to i64.max)

typealias Index = Map with (StringArray, Integer)

function main() returns ExitCode
	var m = Index.create()
	try m.insert("a,b".split(","), value: 7) otherwise ignore
	let found = try m.get("c,d".split(",")) otherwise 0
	print("{found}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0
```

<!-- test: error.a-library-array-is-refused-for-a-declared-own-array-parameter -->
A value of the library's array handed where the program's own `Array with String` is declared is refused: the two are two types, and `String.split` makes the library's.
```maxon
type Array uses Element where Element implements Copyable
	var held as Element
	var size as Count

	static function create(first Element) returns Self
		return Self{held: first.clone(), size: 1}
	end 'create'

	function count() returns Count
		return size
	end 'count'
end 'Array'

typealias MyStrings = Array with String

function takesMine(parts MyStrings) returns Count
	return parts.count()
end 'takesMine'

function main() returns ExitCode
	let s = "a,b,c"
	return try takesMine(s.split(",")) as ExitCode otherwise panic("a small count")
end 'main'
```
```maxoncstderr
error E3005: <fragment>:23:13: argument type mismatch for 'parts': expected 'MyStrings', got 'StringArray'
```

<!-- test: error.a-declared-own-array-is-refused-for-a-library-parameter -->
The same crossing the other way: `String.from(bytes ByteArray)` is declared over the library's `Array with Byte`, and the argument is the program's own.
```maxon
type Array uses Element where Element implements Copyable
	var held as Element
	var size as Count

	static function create(first Element) returns Self
		return Self{held: first.clone(), size: 1}
	end 'create'

	function count() returns Count
		return size
	end 'count'
end 'Array'

typealias MyBytes = Array with Byte

function main() returns ExitCode
	let mine = MyBytes.create(72)
	let s = String.from(mine)
	return try s.byteLength() as ExitCode otherwise panic("a small length")
end 'main'
```
```maxoncstderr
error E3005: <fragment>:19:17: argument type mismatch for 'bytes': expected 'ByteArray', got 'MyBytes'
```

<!-- test: error.for-in-over-a-declared-array-needs-the-cursor-protocol -->
`for … in` walks the library's array by its cursor; the program's own `Array` declares no cursor protocol (`current()` and `advance()`), so it is refused.
```maxon
type Array uses Element where Element implements Copyable
	var held as Element
	var size as Count

	static function create(first Element) returns Self
		return Self{held: first.clone(), size: 1}
	end 'create'

	function count() returns Count
		return size
	end 'count'
end 'Array'

typealias NumArray = Array with Count

function main() returns ExitCode
	let mine = NumArray.create(4)
	var total = 0 as Count
	for part in "a,bb,ccc".split(",") 'librarysLoop'
		total = try total + part.byteLength() otherwise panic("a small total")
	end 'librarysLoop'
	for n in mine 'ownLoop'
		total = try total + n otherwise panic("a small total")
	end 'ownLoop'
	return try total as ExitCode otherwise panic("a small total")
end 'main'
```
```maxoncstderr
error E2015: <fragment>:23:2: Unsupported: `for … in` over a `Array with Count` value — the compiler iterates an `Array`, a `FixedArray`, a `List`, a `Map`'s `(key, value)` entries, a `String`'s grapheme clusters, the counted ranges `<lo> to <hi>` / `<lo> upto <hi>`, and any type declaring the cursor protocol `current()` + `advance() throws IterationError`
```

<!-- test: error.a-program-only-member-is-not-served-on-a-library-array -->
`at` is declared in this program's own `type Array`, and `s.split(",")` is not a value of it: the library's array has no such member.
```maxon
type Array uses Element where Element implements Copyable
	var held as Element
	var size as Count

	static function create(first Element) returns Self
		return Self{held: first.clone(), size: 1}
	end 'create'

	function at(i Count) returns Element
		return held.clone()
	end 'at'
end 'Array'

function main() returns ExitCode
	let parts = "a,b,c".split(",")
	print(parts.at(1))
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/array-declared-record/error.a-program-only-member-is-not-served-on-a-library-array.maxon:17:14: Unsupported: `stdlib.Array` member 'at' — the compiler provides append/appendString/appendWord16/appendWord32/appendWord64/awaitAll/awaitAllSettled/awaitAny/awaitAnySuccess/capacity/clear/clone/contains/containsSequence/containsWhere/count/createIterator/cursor/dropEmpty/equals/filter/first/get/growFilled/hash/insert/isEmpty/last/map/pop/push/readWord16/readWord32/readWord64/refill/remove/reserve/resize/set/slice/swapRemove/truncate/writeWord16/writeWord32/writeWord64; that list IS the surface, so nothing else is served here
```
