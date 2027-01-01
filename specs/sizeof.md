---
feature: sizeof
status: stable
keywords: sizeof, type size, memory, intrinsic
category: intrinsic
---
# sizeof

## Documentation

Returns the bytes that a value of a type takes by its declaration, the same on every target, as a compile-time integer constant: 1 for a `bool`; the 1, 2, 4 or 8 bytes that hold an integer alias's range or a `bits(n)`'s width, with `ExitCode` 4; 1 or 2 for an enum by its count of cases; 8 for a float; for a record or a tuple its parts at their natural alignment, in the order of their declaration, padding counted; for a union the value it is held as; and 8 for anything else, a `String` among them. It is an integer constant fitted where it is used, so a parameter of another alias takes it with no cast.

## Tests

<!-- test: sizeof.type-parameter -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Sizer uses T
	export var dummy as T

	static function create(dummy T) returns Self where T implements Copyable
		return Self{dummy: dummy.clone()}
	end 'create'

	function typeSize() returns Integer
		return sizeof(T)
	end 'typeSize'
end 'Sizer'

typealias BoolSizer = Sizer with bool

function main() returns ExitCode
	let s = BoolSizer.create(false)
	return try s.typeSize() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: sizeof.type-parameter-struct -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Pair
	export var a as Integer
	export var b as Integer

	static function create(a Integer, b Integer) returns Self
		return Self{a: a, b: b}
	end 'create'
end 'Pair'

type Sizer uses T
	export var dummy as T

	static function create(dummy T) returns Self where T implements Copyable
		return Self{dummy: dummy.clone()}
	end 'create'

	function typeSize() returns Integer
		return sizeof(T)
	end 'typeSize'
end 'Sizer'

typealias PairSizer = Sizer with Pair

function main() returns ExitCode
	let s = PairSizer.create(Pair.create(0, b: 0))
	return try s.typeSize() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
16
```

<!-- test: sizeof.concrete -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Pair
	export var a as Integer
	export var b as Integer

	static function create(a Integer, b Integer) returns Self
		return Self{a: a, b: b}
	end 'create'
end 'Pair'

function main() returns ExitCode
	return sizeof(bool) + sizeof(Integer) + sizeof(Pair)
end 'main'
```
```exitcode
25
```

<!-- test: sizeof.self-forward -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Sizer uses T
	export var dummy as T

	static function create(dummy T) returns Self where T implements Copyable
		return Self{dummy: dummy.clone()}
	end 'create'

	function directSize() returns Integer
		return sizeof(T)
	end 'directSize'

	function indirectSize() returns Integer
		return self.directSize()
	end 'indirectSize'
end 'Sizer'

typealias BoolSizer = Sizer with bool

function main() returns ExitCode
	let s = BoolSizer.create(false)
	return try s.indirectSize() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: sizeof.transitive-two-hop -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Pair
	export var a as Integer
	export var b as Integer

	static function create(a Integer, b Integer) returns Self
		return Self{a: a, b: b}
	end 'create'
end 'Pair'

type Sizer uses T
	export var dummy as T

	static function create(dummy T) returns Self where T implements Copyable
		return Self{dummy: dummy.clone()}
	end 'create'

	function level0() returns Integer
		return sizeof(T)
	end 'level0'

	function level1() returns Integer
		return self.level0()
	end 'level1'

	function level2() returns Integer
		return self.level1()
	end 'level2'
end 'Sizer'

typealias PairSizer = Sizer with Pair

function main() returns ExitCode
	let s = PairSizer.create(Pair.create(0, b: 0))
	return try s.level2() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
16
```

<!-- test: sizeof.int -->
```maxon
function main() returns ExitCode
	return sizeof(int)
end 'main'
```
```exitcode
8
```

<!-- test: sizeof.float -->
```maxon
function main() returns ExitCode
	return sizeof(float)
end 'main'
```
```exitcode
8
```

<!-- test: sizeof.bool -->
```maxon
function main() returns ExitCode
	return sizeof(bool)
end 'main'
```
```exitcode
1
```

<!-- test: error.sizeof-of-byte-names-no-type -->
There is no `byte` type, so `sizeof(byte)` names nothing: the refusal is the unknown type's, where the element of a
byte array is the `Byte` alias a program declares.
```maxon
function main() returns ExitCode
	return sizeof(byte)
end 'main'
```
```maxoncstderr
error E3011: <fragment>:3:16: Unknown type 'byte'
```

<!-- test: sizeof.struct -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer
	export var y as Integer
end 'Point'

function main() returns ExitCode
	return sizeof(Point)
end 'main'
```
```exitcode
16
```

<!-- test: sizeof.struct-three-fields -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Vec3
	export var x as Integer
	export var y as Integer
	export var z as Integer
end 'Vec3'

function main() returns ExitCode
	return sizeof(Vec3)
end 'main'
```
```exitcode
24
```

<!-- test: sizeof.enum -->
```maxon
enum Color
	red
	green
	blue
end 'Color'

function main() returns ExitCode
	return sizeof(Color)
end 'main'
```
```exitcode
1
```

<!-- test: sizeof.arithmetic -->
```maxon
function main() returns ExitCode
	return sizeof(int) + sizeof(bool)
end 'main'
```
```exitcode
9
```

<!-- test: sizeof.let-binding -->
```maxon
function main() returns ExitCode
	let size = sizeof(int)
	return size
end 'main'
```
```exitcode
8
```

<!-- test: sizeof-of-a-string-is-a-word -->
A `String` is held as the address of its box, so `sizeof(String)` is a word: 8.
```maxon
function main() returns ExitCode
	return sizeof(String) as ExitCode
end 'main'
```
```exitcode
8
```

<!-- test: a-raw-buffer-field-is-a-word -->
<!-- tier: stdlib -->
### A buffer field is one word

A field that holds a buffer holds the address of it, a word. The `bool` after it takes one byte, and the record is padded to the address's alignment: 16.
```maxon
type Plain
	var managed as __ManagedMemory with Byte
	var flag as bool
end 'Plain'

function main() returns ExitCode
	return sizeof(Plain) as ExitCode
end 'main'
```
```exitcode
16
```

<!-- test: sizeof.through-a-Self-typed-parameter -->
### A `Self`-typed PARAMETER is a value of the enclosing type, and the descriptor forwards to it

`merge(other Self)` binds `other` to the same instance the receiver is, so `other.slotSize()`
reaches the same shared body `self.slotSize()` reaches and the caller forwards the descriptor
it already carries. The descriptor-need fixpoint records a parameter DECLARED `Self`, as it
does a local bound to a `Self{…}`, as a value of the enclosing type, so `pairWith` is reserved a
descriptor to forward; without that edge the call is refused — *"calling 'slotSize' … from a
function that carries no layout descriptor of its own to forward"*.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntBag = Bag with Int

type Bag uses Element
	typealias Items = Array with Element
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function slotSize() returns Int
		return sizeof(Element)
	end 'slotSize'

	function pairWith(other Self) returns Int
		return other.slotSize()
	end 'pairWith'
end 'Bag'

function main() returns ExitCode
	let a = IntBag.create()
	let b = IntBag.create()
	return try a.pairWith(b) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
8
```

<!-- test: sizeof-in-a-static-reads-the-descriptor-of-the-instance-the-call-names -->
`sizeof(T)` in statics, one through an alias (`ByteCell`, `WideCell`) and one through a bare generic base whose argument fixes the instance (`Cell.widthOf(true)`). `width` is reached directly, through `Self.width` from a sibling static, and each answers the size of the instance its call names.
```maxon
typealias Byte = int(0 to 255)

typealias Wide = int(i64.min to i64.max)

type Cell uses T where T implements Equatable
	export var v as T

	static function make(v T) returns Self where T implements Copyable
		return Self{v: v.clone()}
	end 'make'

	static function width(n Count) returns Count
		return try sizeof(T) + n otherwise panic("out of range")
	end 'width'

	static function widthOf(x T) returns Count where T implements Copyable
		let c = Self{v: x.clone()}
		let sum = try Self.width(0) + sizeof(T) otherwise panic("out of range")
		return sum + (0 if c.v == c.v else 0)
	end 'widthOf'
end 'Cell'

typealias ByteCell = Cell with bool

typealias WideCell = Cell with Wide

function main() returns ExitCode
	print("{sizeof(Byte)} {sizeof(Wide)} {sizeof(bool)} {sizeof(String)}\n")
	print("{ByteCell.width(0)} {WideCell.width(0)} {ByteCell.widthOf(true)} {WideCell.widthOf(1)} {Cell.widthOf(true)} {Cell.widthOf(1 as Wide)} {ByteCell.make(true).v} {WideCell.make(1).v}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 8 1 8
1 8 2 16 2 16 true 1
```

<!-- test: sizeof-in-a-closure-in-a-static-reads-the-call-sites-descriptor -->
`sizeof` of a type parameter in a closure written in a static reads the descriptor the static took from its call site.
```maxon
typealias Int = int(i64.min to i64.max)

type Cell uses T
	export var v as T

	static function create(v T) returns Self where T implements Copyable
		return Self{v: v.clone()}
	end 'create'

	static function sized(v T, n Int) returns Self where T implements Copyable
		let f = function() gives try (sizeof(T) as Int) + n otherwise panic("out of range")
		if f() != 9 'theSizeOfAnIntegerPlusOne'
			panic("the closure read the wrong size")
		end 'theSizeOfAnIntegerPlusOne'
		return Self{v: v.clone()}
	end 'sized'
end 'Cell'

typealias IntCell = Cell with Int

function main() returns ExitCode
	let c = IntCell.create(4)
	let d = IntCell.sized(2, n: 1)
	return try (d.v + c.v) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
6
```

<!-- test: sizeof-fits-the-parameter-of-another-alias -->
`sizeof` is an integer constant fitted where it is used, so a parameter of another alias takes it with no cast.
```maxon
typealias Score = int(0 to u64.max)

function show(v Score)
	print("{v}\n")
end 'show'

function main() returns ExitCode
	show(sizeof(int))
	return 0
end 'main'
```
```exitcode
0
```
```stdout
8
```

### `sizeof` of each parameter of a two-parameter generic

Each parameter's block of the descriptor holds that parameter's own size.

<!-- test: sizeof-of-each-parameter-of-a-two-parameter-generic -->
Each parameter's block of the descriptor holds that parameter's own size. The two arguments differ in size (a range of
0 to 65535 takes two bytes, a `bool` one), so reading the wrong parameter's block gives the wrong number.
```maxon
typealias Small = int(0 to 65535)

type Holder uses T, U
	var tag as T
	var held as U

	static function create(t T, u U) returns Self where T implements Copyable, U implements Copyable
		return Self{tag: t.clone(), held: u.clone()}
	end 'create'

	function sizeOfFirst() returns Count
		return sizeof(T)
	end 'sizeOfFirst'

	function sizeOfSecond() returns Count
		return sizeof(U)
	end 'sizeOfSecond'

	function bothSizes() returns Count
		let first = try sizeof(T) * 1000 otherwise panic("out of range")
		return try first + sizeof(U) otherwise panic("out of range")
	end 'bothSizes'
end 'Holder'

typealias SmallFlagHolder = Holder with (Small, bool)

function main() returns ExitCode
	let h = SmallFlagHolder.create(3, u: true)
	print("{h.sizeOfFirst()} {h.sizeOfSecond()} {h.bothSizes()} {sizeof(Small)} {sizeof(bool)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 1 2001 2 1
```

### `sizeof` of a two-parameter generic's parameter reached through forwarded descriptors

A sibling call forwards the whole descriptor, and a nested instance over a run of the caller's parameters forwards the block the run begins at.

<!-- test: sizeof-of-a-two-parameter-generic-through-forwarded-descriptors -->
A sibling call forwards the whole descriptor, and a nested instance over a run of the caller's parameters forwards the block the run begins at.
```maxon
typealias Small = int(0 to 65535)

type Probe uses A, B
	var a as A
	var b as B

	static function create(a A, b B) returns Self where A implements Copyable, B implements Copyable
		return Self{a: a.clone(), b: b.clone()}
	end 'create'

	function sizes() returns Count
		let first = try sizeof(A) * 1000 otherwise panic("out of range")
		return try first + sizeof(B) otherwise panic("out of range")
	end 'sizes'
end 'Probe'

type Holder uses T, U
	typealias Straight = Probe with (T, U)
	var straight as Straight

	static function create(t T, u U) returns Self where T implements Copyable, U implements Copyable
		return Self{straight: Straight.create(t, b: u)}
	end 'create'

	function sizeOfSecond() returns Count
		return sizeof(U)
	end 'sizeOfSecond'

	function viaSibling() returns Count
		return self.sizeOfSecond()
	end 'viaSibling'

	function viaNested() returns Count
		return self.straight.sizes()
	end 'viaNested'
end 'Holder'

typealias SmallFlagHolder = Holder with (Small, bool)

function main() returns ExitCode
	let h = SmallFlagHolder.create(3, u: true)
	print("{h.viaSibling()} {h.viaNested()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 2001
```

### `sizeof` of a two-parameter generic's parameter through a permuted instance, a closure and a static

<!-- test: sizeof-of-a-two-parameter-generic-through-a-permutation-a-closure-and-a-static -->
```maxon
typealias Small = int(0 to 65535)

type Probe uses A, B
	var a as A
	var b as B

	static function create(a A, b B) returns Self where A implements Copyable, B implements Copyable
		return Self{a: a.clone(), b: b.clone()}
	end 'create'

	function sizes() returns Count
		let first = try sizeof(A) * 1000 otherwise panic("out of range")
		return try first + sizeof(B) otherwise panic("out of range")
	end 'sizes'
end 'Probe'

type Holder uses T, U
	typealias Swapped = Probe with (U, T)
	var swapped as Swapped

	static function create(t T, u U) returns Self where T implements Copyable, U implements Copyable
		return Self{swapped: Swapped.create(u, b: t)}
	end 'create'

	static function widthOfSecond(n Count) returns Count
		return try sizeof(U) + n otherwise panic("out of range")
	end 'widthOfSecond'

	function viaSwapped() returns Count
		return self.swapped.sizes()
	end 'viaSwapped'

	function viaClosure() returns Count
		let f = function() gives sizeof(U)
		return f()
	end 'viaClosure'
end 'Holder'

typealias SmallFlagHolder = Holder with (Small, bool)

function main() returns ExitCode
	let h = SmallFlagHolder.create(3, u: true)
	print("{h.viaSwapped()} {h.viaClosure()} {SmallFlagHolder.widthOfSecond(1)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1002 1 2
```

### `sizeof` read by a call chained on a method's result

<!-- test: sizeof-read-through-a-call-chained-on-a-result -->
```maxon
typealias Small = int(0 to 65535)

type Inner uses T
	var v as T

	static function create(x T) returns Self where T implements Copyable
		return Self{v: x.clone()}
	end 'create'

	function size() returns Count
		return sizeof(T)
	end 'size'
end 'Inner'

type Outer uses T
	typealias Held = Inner with T
	var held as Held

	static function create(x T) returns Self where T implements Copyable
		return Self{held: Held.create(x)}
	end 'create'

	function make() returns Held where T implements Copyable
		return held.clone()
	end 'make'

	function probe() returns Count where T implements Copyable
		return self.make().size()
	end 'probe'
end 'Outer'

typealias SmallOuter = Outer with Small

typealias BoolOuter = Outer with bool

function main() returns ExitCode
	let a = SmallOuter.create(7)
	let b = BoolOuter.create(true)
	print("{a.probe()} {b.probe()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 1
```

<!-- test: sizeof-read-through-a-methods-result -->
```maxon
type Left uses A
	var n as Count

	static function create() returns Self
		return Self{n: 1}
	end 'create'

	function size() returns Count
		return sizeof(A)
	end 'size'
end 'Left'

type Right uses B
	var n as Count

	static function create() returns Self
		return Self{n: 2}
	end 'create'

	function size() returns Count
		return sizeof(B)
	end 'size'
end 'Right'

type Inner uses T
	typealias L = Left with T
	typealias R = Right with T
	var n as Count

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	function pickLeft(_ Count) returns L
		return L.create()
	end 'pickLeft'

	function pickRight(_ bool) returns R
		return R.create()
	end 'pickRight'
end 'Inner'

type Outer uses T
	typealias Held = Inner with T
	var inner as Held

	static function create() returns Self
		return Self{inner: Held.create()}
	end 'create'

	function probe() returns Count
		let c = self.inner.pickLeft(1)
		return c.size()
	end 'probe'

	function probeOther() returns Count
		let c = self.inner.pickRight(true)
		return c.size()
	end 'probeOther'
end 'Outer'

typealias BoolOuter = Outer with bool

function main() returns ExitCode
	let o = BoolOuter.create()
	print("{o.probe()} {o.probeOther()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 1
```

### `sizeof` behind a method taken as a value, and read by a field default built from outside

<!-- test: sizeof.error.a-static-of-a-generic-type-is-not-a-function-value -->
A method of a generic type is not a function value, so no thunk is ever asked to call one without the descriptor it reads.
```maxon
type Box uses T
	var n as Count

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	static function width() returns Count
		return sizeof(T)
	end 'width'

	function viaValue() returns Count
		let f = Self.width
		return f()
	end 'viaValue'
end 'Box'

typealias Small = int(0 to 65535)

typealias SmallBox = Box with Small

function main() returns ExitCode
	let a = SmallBox.create()
	print("{a.viaValue()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2078: <fragment>:14:16: 'Self.width' is a method, and a method is not a function value: wrap the call in a closure, such as 'function(...) gives Self.width(...)'
```

<!-- test: sizeof-read-by-a-field-default-built-through-a-typealias -->
```maxon
type Box uses T
	export var n = sizeof(T) as Count

	static function create() returns Self
		return Self{}
	end 'create'
end 'Box'

typealias Small = int(0 to 65535)

typealias SmallBox = Box with Small

typealias FlagBox = Box with bool

function main() returns ExitCode
	let a = SmallBox.create()
	let b = FlagBox.create()
	print("{a.n} {b.n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 1
```

<!-- test: sizeof.error.a-static-of-a-generic-type-is-not-a-function-value-from-main -->
```maxon
type Box uses T
	var n as Count

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	static function width() returns Count
		return sizeof(T)
	end 'width'
end 'Box'

typealias Small = int(0 to 65535)

typealias SmallBox = Box with Small

function main() returns ExitCode
	let f = SmallBox.width
	print("{f()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2078: specs/sizeof/sizeof.error.a-static-of-a-generic-type-is-not-a-function-value-from-main.maxon:19:19: 'SmallBox.width' is a method, and a method is not a function value: wrap the call in a closure, such as 'function(...) gives SmallBox.width(...)'
```

<!-- test: sizeof-of-each-integer-alias-and-bit-pattern -->
An integer alias takes the first of 1, 2, 4 and 8 bytes that holds both its bounds, with no sign where the lower bound is 0 or more, and a `bits(n)` the bytes of its width.
```maxon
typealias Byte8 = int(0 to 255)

typealias Signed8 = int(-128 to 127)

typealias Half = int(0 to 65535)

typealias SignedHalf = int(-32768 to 32767)

typealias Word32 = int(0 to u32.max)

typealias Signed32 = int(i32.min to i32.max)

typealias Unsigned = int(0 to u64.max)

typealias Wide = int(i64.min to i64.max)

typealias Past8 = int(0 to 256)

typealias Under0 = int(-129 to 0)

typealias Past16 = int(0 to 65536)

typealias Both = int(-1 to 255)

typealias Narrow = int(1000 to 1001)

typealias Past32 = int(0 to 4294967296)

typealias Bits1 = bits(1)

typealias Bits2 = bits(2)

typealias Bits4 = bits(4)

typealias Bits8 = bits(8)

typealias Bits16 = bits(16)

typealias Bits32 = bits(32)

typealias Bits64 = bits(64)

function main() returns ExitCode
	print("{sizeof(Byte8)} {sizeof(Signed8)} {sizeof(Half)} {sizeof(SignedHalf)} {sizeof(Word32)} {sizeof(Signed32)} {sizeof(Unsigned)} {sizeof(Wide)}\n")
	print("{sizeof(Past8)} {sizeof(Under0)} {sizeof(Past16)} {sizeof(Both)} {sizeof(Narrow)} {sizeof(Past32)}\n")
	print("{sizeof(Bits1)} {sizeof(Bits2)} {sizeof(Bits4)} {sizeof(Bits8)} {sizeof(Bits16)} {sizeof(Bits32)} {sizeof(Bits64)}\n")
	print("{sizeof(bool)} {sizeof(ExitCode)} {sizeof(float)} {sizeof(int)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 1 2 2 4 4 8 8
2 2 4 2 2 8
1 1 1 1 2 4 8
1 4 8 8
```

<!-- test: sizeof-of-records-and-tuples-counts-their-padding -->
A record or a tuple is its parts in the order they are declared, each at a multiple of its alignment, padded to the largest one. A record held in another counts by its own parts, a String or an array is 8, and a record with no fields is 8.
```maxon
typealias Byte8 = int(0 to 255)

typealias Signed8 = int(-128 to 127)

typealias Half = int(0 to 65535)

typealias SignedHalf = int(-32768 to 32767)

typealias Word32 = int(0 to u32.max)

typealias Signed32 = int(i32.min to i32.max)

typealias Unsigned = int(0 to u64.max)

typealias Wide = int(i64.min to i64.max)

typealias Halves = Array with Half

typealias Two = (Byte8, Word32)

typealias Three = (Byte8, Byte8, bool)

type Padded
	export var a as Byte8
	export var b as Word32
	export var c as Byte8
end 'Padded'

type Close
	export var a as Byte8
	export var b as Half
	export var c as Byte8
end 'Close'

type Flags
	export var a as bool
	export var b as bool
	export var c as bool
end 'Flags'

type Inner
	export var a as Byte8
	export var b as Byte8
end 'Inner'

type Outer
	export var inner as Inner
	export var tail as Half
end 'Outer'

type Empty
end 'Empty'

type Named
	export var a as Byte8
	export var name as String
end 'Named'

type Listed
	export var items as Halves
	export var count as Half
end 'Listed'

function main() returns ExitCode
	print("{sizeof(Padded)} {sizeof(Close)} {sizeof(Flags)} {sizeof(Outer)} {sizeof(Empty)} {sizeof(Named)} {sizeof(Listed)}\n")
	print("{sizeof(Two)} {sizeof(Three)} {sizeof(String)} {sizeof(Halves)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
12 6 3 4 8 16 16
8 3 8 8
```

<!-- test: sizeof-of-a-record-in-another-counts-its-parts-whatever-they-hold -->
A record in a record or in a tuple counts by its own parts where it holds a String, an array or a function too, each of which is 8, or a union of numbers, which has its own bytes, and at any depth. A record that leads back to itself does so through a union, an array or a function, which is 8.
```maxon
typealias Byte8 = int(0 to 255)

typealias Word32 = int(0 to u32.max)

typealias Bytes = Array with Byte8

typealias Action = function(Byte8) returns Byte8

union Either
	left(value Byte8)
	right(value Word32)
	neither
end 'Either'

type Texted
	export var a as Word32
	export var text as String
	export var b as Word32
end 'Texted'

type Listed
	export var a as Byte8
	export var items as Bytes
	export var b as Byte8
end 'Listed'

type Called
	export var a as Byte8
	export var action as Action
	export var b as Byte8
end 'Called'

type Chosen
	export var a as Byte8
	export var either as Either
	export var b as Byte8
end 'Chosen'

type AroundText
	export var inner as Texted
	export var tail as Byte8
end 'AroundText'

type AroundList
	export var head as Byte8
	export var inner as Listed
end 'AroundList'

type AroundCall
	export var inner as Called
end 'AroundCall'

type AroundChoice
	export var inner as Chosen
	export var tail as Byte8
end 'AroundChoice'

type Deep
	export var head as Byte8
	export var inner as AroundText
	export var tail as Byte8
end 'Deep'

typealias Tagged = (Byte8, String)

type AroundTuple
	export var inner as Tagged
	export var tail as Byte8
end 'AroundTuple'

typealias Digit = int(0 to 7)

type Digits
	export var value as Digit
end 'Digits'

typealias Signed = int(-160 to 250)

typealias Sample = int(-1 to 32767)

typealias DigitBetween = (Signed, Digits, Sample)

typealias TextFirst = (Texted, Byte8)

typealias ListLast = (Byte8, AroundList)

union Link
	some(node Node)
	none
end 'Link'

type Node
	export var value as Byte8
	export var next as Link
end 'Node'

type AroundNode
	export var head as Byte8
	export var node as Node
	export var tail as Byte8
end 'AroundNode'

typealias Branches = Array with Branch

type Tree
	export var branches as Branches
	export var value as Byte8
end 'Tree'

type Branch
	export var tree as Tree
	export var value as Byte8
end 'Branch'

type AroundBranch
	export var head as Byte8
	export var branch as Branch
end 'AroundBranch'

function main() returns ExitCode
	print("{sizeof(Texted)} {sizeof(Listed)} {sizeof(Called)} {sizeof(Chosen)}\n")
	print("{sizeof(AroundText)} {sizeof(AroundList)} {sizeof(AroundCall)} {sizeof(AroundChoice)} {sizeof(Deep)}\n")
	print("{sizeof(Tagged)} {sizeof(AroundTuple)} {sizeof(TextFirst)} {sizeof(ListLast)} {sizeof(DigitBetween)}\n")
	print("{sizeof(Node)} {sizeof(AroundNode)} {sizeof(Tree)} {sizeof(Branch)} {sizeof(AroundBranch)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
24 24 24 16
32 32 24 20 48
16 24 32 40 6
16 32 16 24 32
```

<!-- test: sizeof-of-a-generic-at-a-record-that-holds-a-string -->
`sizeof` of an instance counts an argument that is a record by its parts, in a field of the parameter's type and in one that is an instance over the parameter, and it is the same in a file-scope `let`, in a constant of the instance and in the generic body.
```maxon
typealias Byte8 = int(0 to 255)

typealias Word32 = int(0 to u32.max)

type Texted
	export var a as Word32
	export var text as String
	export var b as Word32
end 'Texted'

type Cell uses T
	static let BYTES = sizeof(T)
	static let OWN = sizeof(Cell with T)
	export var value as T
	export var mark as Byte8

	static function sizes() returns (Count, Count)
		return (sizeof(T), sizeof(Self))
	end 'sizes'
end 'Cell'

type Wrap uses T
	static let OWN = sizeof(Wrap with T)
	export var cell as Cell with T
	export var mark as Byte8

	static function sizes() returns (Count, Count)
		return (sizeof(Cell with T), sizeof(Self))
	end 'sizes'
end 'Wrap'

typealias TextCell = Cell with Texted

typealias ByteCell = Cell with Byte8

typealias TextWrap = Wrap with Texted

typealias ByteWrap = Wrap with Byte8

let cellBytes = sizeof(TextCell)

let wrapBytes = sizeof(TextWrap)

function main() returns ExitCode
	print("{sizeof(TextCell)} {sizeof(ByteCell)} {sizeof(TextWrap)} {sizeof(ByteWrap)}\n")
	print("{cellBytes} {wrapBytes} {TextCell.BYTES} {TextCell.OWN} {TextWrap.OWN} {ByteCell.OWN} {ByteWrap.OWN}\n")
	let text = TextCell.sizes()
	let textWrap = TextWrap.sizes()
	let byteWrap = ByteWrap.sizes()
	print("{text.0} {text.1} {textWrap.0} {textWrap.1} {byteWrap.0} {byteWrap.1}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
32 2 40 3
32 40 24 32 40 2 3
24 32 32 40 2 3
```

<!-- test: sizeof-of-an-enum-and-of-each-form-of-a-union -->
An enum takes what its count of cases needs, whatever its raw values. A union of numbers takes the payload's bytes where it has one payload whose bytes have a pattern to spare for each empty case; 16 where a number is too wide for one word beside the case's index; and otherwise the index and then the payload, twice the bytes of the widest of them, at a multiple of that width. A union of two byte payloads takes 2. Any other union with a payload is 8.
```maxon
typealias Byte8 = int(0 to 255)

typealias Signed8 = int(-128 to 127)

typealias Half = int(0 to 65535)

typealias SignedHalf = int(-32768 to 32767)

typealias Word32 = int(0 to u32.max)

typealias Signed32 = int(i32.min to i32.max)

typealias Unsigned = int(0 to u64.max)

typealias Wide = int(i64.min to i64.max)

typealias Spared = int(0 to 254)

enum Colour
	red
	green
	blue
end 'Colour'

enum Code
	low = 1
	high = 100000
end 'Code'

type Point
	export var x as Byte8
	export var y as Byte8
end 'Point'

union Blank
	first
	second
end 'Blank'

union SparedByte
	some(value Spared)
	none
end 'SparedByte'

union FullByte
	some(value Byte8)
	none
end 'FullByte'

union FullSigned
	some(value Signed8)
	none
end 'FullSigned'

union FullHalf
	some(value Half)
	none
end 'FullHalf'

union FullWord
	some(value Word32)
	none
end 'FullWord'

union Truth
	some(value bool)
	none
end 'Truth'

typealias Late = int(1000 to 65535)

type BesideWord
	export var word as FullWord
	export var late as Late
end 'BesideWord'

union Painted
	some(value Colour)
	none
end 'Painted'

union Placed
	some(value Point)
	none
end 'Placed'

union Either
	left(value Byte8)
	right(value Byte8)
end 'Either'

union Said
	some(value String)
	none
end 'Said'

function main() returns ExitCode
	print("{sizeof(Colour)} {sizeof(Code)} {sizeof(Blank)}\n")
	print("{sizeof(SparedByte)} {sizeof(FullByte)} {sizeof(FullSigned)} {sizeof(FullHalf)} {sizeof(FullWord)}\n")
	print("{sizeof(Truth)} {sizeof(Painted)} {sizeof(Placed)} {sizeof(Either)} {sizeof(Said)} {sizeof(BesideWord)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 1 1
1 2 2 4 8
1 1 8 2 8 12
```

<!-- test: sizeof-of-a-union-of-numbers-of-any-count-of-cases -->
A union whose cases each carry at most one number, one of them wider than four bytes, is the number and then the case's index, 16 bytes at a multiple of 8, whatever its count of cases, unless it has one number, whose bytes have spare patterns for every empty case. The second line is a record of each and a `bool`.
```maxon
typealias Level = int(0 to 1000)

typealias Total = int(0 to u64.max)

typealias Whole = int(0 to i64.max)

typealias Real = float(-1000.0 to 1000.0)

union Reading
	value(n Level)
	sum(n Total)
	missing
end 'Reading'

union Wanted
	some(v Total)
	missing
	unknown
end 'Wanted'

union Mixed
	a(x Real)
	b(n Whole)
	none
end 'Mixed'

union Alone
	only(v Total)
end 'Alone'

union Wide
	c0
	c1
	c2
	c3
	c4
	c5
	c6
	c7
	c8
	big(n Total)
end 'Wide'

// A number whose bytes have a spare pattern for each empty case is that number alone.
union Spared
	some(v Whole)
	missing
	unknown
end 'Spared'

union Narrow
	value(n Level)
	missing
	unknown
end 'Narrow'

type ReadingBeside
	export var a as Reading
	export var b as bool
end 'ReadingBeside'

type SparedBeside
	export var a as Spared
	export var b as bool
end 'SparedBeside'

function main() returns ExitCode
	print("{sizeof(Reading)} {sizeof(Wanted)} {sizeof(Mixed)} {sizeof(Alone)} {sizeof(Wide)} {sizeof(Spared)} {sizeof(Narrow)}\n")
	print("{sizeof(ReadingBeside)} {sizeof(SparedBeside)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
16 16 16 8 16 8 2
24 16
```

<!-- test: sizeof-of-a-union-of-an-integer-at-each-border-of-what-it-holds-itself -->
A union of an integer and an empty case is no box where the integer's bounds, over every system, fit in 4 bytes: it is the integer, in its bytes, where they have a pattern to spare, and the case index and the integer, in twice as many, where they have none. An integer of 8 bytes is held itself where its lower bound is from -2147483647 to 2147483647 and its upper bound at most `i64.max`; a union of any other range is the integer and then the case's index, 16 bytes at a multiple of 8. The second number of each is a record of such a union and a `bool`.
```maxon
typealias FromLeast = int(i32.min to i32.max)

typealias AboveLeast = int(-2147483647 to i32.max)

typealias LeastToZero = int(i32.min to 0)

typealias AboveToZero = int(-2147483647 to 0)

typealias Unsigned32 = int(0 to u32.max)

typealias LastStart = int(2147483647 to u32.max)

typealias PastStart = int(2147483648 to u32.max)

typealias FarStart = int(3000000000 to u32.max)

typealias AllSigned = int(0 to i64.max)

typealias PastUnsigned = int(3000000000 to 5000000000)

typealias LeastWide = int(-2147483648 to 9223372036854775807)

typealias PastSigned = int(0 to u64.max)

union MaybeFromLeast
	some(value FromLeast)
	none
end 'MaybeFromLeast'

type BesideFromLeast
	export var held as MaybeFromLeast
	export var on as bool
end 'BesideFromLeast'

union MaybeAboveLeast
	some(value AboveLeast)
	none
end 'MaybeAboveLeast'

type BesideAboveLeast
	export var held as MaybeAboveLeast
	export var on as bool
end 'BesideAboveLeast'

union MaybeLeastToZero
	some(value LeastToZero)
	none
end 'MaybeLeastToZero'

type BesideLeastToZero
	export var held as MaybeLeastToZero
	export var on as bool
end 'BesideLeastToZero'

union MaybeAboveToZero
	some(value AboveToZero)
	none
end 'MaybeAboveToZero'

type BesideAboveToZero
	export var held as MaybeAboveToZero
	export var on as bool
end 'BesideAboveToZero'

union MaybeUnsigned32
	some(value Unsigned32)
	none
end 'MaybeUnsigned32'

type BesideUnsigned32
	export var held as MaybeUnsigned32
	export var on as bool
end 'BesideUnsigned32'

union MaybeLastStart
	some(value LastStart)
	none
end 'MaybeLastStart'

type BesideLastStart
	export var held as MaybeLastStart
	export var on as bool
end 'BesideLastStart'

union MaybePastStart
	some(value PastStart)
	none
end 'MaybePastStart'

type BesidePastStart
	export var held as MaybePastStart
	export var on as bool
end 'BesidePastStart'

union MaybeFarStart
	some(value FarStart)
	none
end 'MaybeFarStart'

type BesideFarStart
	export var held as MaybeFarStart
	export var on as bool
end 'BesideFarStart'

union MaybeAllSigned
	some(value AllSigned)
	none
end 'MaybeAllSigned'

type BesideAllSigned
	export var held as MaybeAllSigned
	export var on as bool
end 'BesideAllSigned'

union MaybePastUnsigned
	some(value PastUnsigned)
	none
end 'MaybePastUnsigned'

type BesidePastUnsigned
	export var held as MaybePastUnsigned
	export var on as bool
end 'BesidePastUnsigned'

union MaybeLeastWide
	some(value LeastWide)
	none
end 'MaybeLeastWide'

type BesideLeastWide
	export var held as MaybeLeastWide
	export var on as bool
end 'BesideLeastWide'

union MaybePastSigned
	some(value PastSigned)
	none
end 'MaybePastSigned'

type BesidePastSigned
	export var held as MaybePastSigned
	export var on as bool
end 'BesidePastSigned'

union MaybeExit
	some(value ExitCode)
	none
end 'MaybeExit'

type BesideExit
	export var held as MaybeExit
	export var on as bool
end 'BesideExit'

function main() returns ExitCode
	print("{sizeof(MaybeFromLeast)} {sizeof(BesideFromLeast)} {sizeof(MaybeAboveLeast)} {sizeof(BesideAboveLeast)} {sizeof(MaybeLeastToZero)} {sizeof(BesideLeastToZero)}\n")
	print("{sizeof(MaybeAboveToZero)} {sizeof(BesideAboveToZero)} {sizeof(MaybeUnsigned32)} {sizeof(BesideUnsigned32)} {sizeof(MaybeLastStart)} {sizeof(BesideLastStart)}\n")
	print("{sizeof(MaybePastStart)} {sizeof(BesidePastStart)} {sizeof(MaybeFarStart)} {sizeof(BesideFarStart)} {sizeof(MaybeAllSigned)} {sizeof(BesideAllSigned)}\n")
	print("{sizeof(MaybePastUnsigned)} {sizeof(BesidePastUnsigned)} {sizeof(MaybeLeastWide)} {sizeof(BesideLeastWide)} {sizeof(MaybePastSigned)} {sizeof(BesidePastSigned)}\n")
	print("{sizeof(MaybeExit)} {sizeof(BesideExit)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
8 12 4 8 4 8
4 8 8 12 4 8
4 8 4 8 8 16
16 24 16 24 16 24
8 12
```

<!-- test: sizeof-of-a-union-of-a-float-at-each-precision -->
A union of a float32 and an empty case is the case index and the float32, in 8 bytes at a multiple of 4, whatever its range: only the whole range of float32 fills its bytes, and the union does not use the patterns outside a narrower one. A union of a float is the float and then the case's index, 16 bytes at a multiple of 8. The second number of each is a record of such a union and a `bool`.
```maxon
typealias Unit = float32(0.0 to 1.0)

typealias Ratio = float(0.0 to 1.0)

union MaybeAny
	some(value FullRangeFloat32)
	none
end 'MaybeAny'

type BesideAny
	export var held as MaybeAny
	export var on as bool
end 'BesideAny'

union MaybeUnit
	some(value Unit)
	none
end 'MaybeUnit'

type BesideUnit
	export var held as MaybeUnit
	export var on as bool
end 'BesideUnit'

union MaybeRatio
	some(value Ratio)
	none
end 'MaybeRatio'

type BesideRatio
	export var held as MaybeRatio
	export var on as bool
end 'BesideRatio'

function main() returns ExitCode
	print("{sizeof(MaybeAny)} {sizeof(BesideAny)} {sizeof(MaybeUnit)} {sizeof(BesideUnit)} {sizeof(MaybeRatio)} {sizeof(BesideRatio)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
8 12 8 12 16 24
```

<!-- test: sizeof-of-a-union-of-a-number-of-a-word-and-nothing -->
A union of a `bits(64)`, or of a generic argument that is a number of a word, and an empty case is 16 bytes, and a record that holds one and a `bool` is 24. A union whose payload is such a union is a box, whose address is 8 bytes.
```maxon
typealias Pattern = bits(64)

typealias Unsigned = int(0 to u64.max)

union Maybe uses T
	some(value T)
	none
end 'Maybe'

typealias MaybePattern = Maybe with Pattern

typealias MaybeUnsigned = Maybe with Unsigned

typealias MaybeFloat = Maybe with FullRangeFloat

typealias MaybeMaybe = Maybe with MaybeUnsigned

type Holder uses T
	export var held as Maybe with T
	export var on as bool
end 'Holder'

typealias UnsignedHolder = Holder with Unsigned

function main() returns ExitCode
	print("{sizeof(MaybePattern)} {sizeof(MaybeUnsigned)} {sizeof(MaybeFloat)} {sizeof(MaybeMaybe)} {sizeof(UnsignedHolder)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
16 16 16 8 24
```

<!-- test: sizeof-of-a-generic-argument-and-of-a-constant -->
`sizeof` of an instance lays out its arguments, `sizeof` of a type parameter is that of its argument, and a file-scope `let` takes it as any constant. `ExitCode` is 4 on every target, however many bytes a target stores it in.
```maxon
typealias Byte8 = int(0 to 255)

typealias Signed8 = int(-128 to 127)

typealias Half = int(0 to 65535)

typealias SignedHalf = int(-32768 to 32767)

typealias Word32 = int(0 to u32.max)

typealias Signed32 = int(i32.min to i32.max)

typealias Unsigned = int(0 to u64.max)

typealias Wide = int(i64.min to i64.max)

type Slot uses T
	export var value as T
	export var on as bool

	static function held() returns Count
		return sizeof(T)
	end 'held'
end 'Slot'

type Pairing uses T, U
	export var first as T
	export var second as U

	static function parts() returns (Count, Count)
		return (sizeof(T), sizeof(U))
	end 'parts'
end 'Pairing'

union Maybe uses T
	some(value T)
	none
end 'Maybe'

typealias MaybeByte = Maybe with Byte8

typealias ByteSlot = Slot with Byte8

typealias WordSlot = Slot with Word32

typealias HalfSlot = Slot with Half

typealias Mixed = Pairing with (Byte8, Word32)

typealias ExitSlot = Slot with ExitCode

let slotBytes = sizeof(WordSlot)

let exitBytes = sizeof(ExitCode)

function main() returns ExitCode
	print("{sizeof(ByteSlot)} {sizeof(WordSlot)} {sizeof(HalfSlot)} {sizeof(Mixed)} {sizeof(MaybeByte)}\n")
	let parts = Mixed.parts()
	print("{ByteSlot.held()} {WordSlot.held()} {HalfSlot.held()} {parts.0} {parts.1}\n")
	print("{slotBytes} {slotBytes * 3}\n")
	print("{sizeof(ExitSlot)} {ExitSlot.held()} {exitBytes}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 8 4 8 2
1 4 2 1 4
8 24
8 4 4
```

<!-- test: sizeof-of-a-union-of-one-number-and-empty-cases-is-the-number-s -->
A union of any count of cases, one of which carries a number whose bytes have a spare pattern for each of the others, takes the number's bytes: one of an integer to 1000, of a signed byte, of a `bool`, of an enum, of an integer of 8 bytes and of one whose least value leaves as many patterns as there are empty cases. With one pattern too few it keeps the case's index beside the number, which takes twice the number's bytes: `ExitCode` fills its bytes on Windows, so the union takes 8 on every target. A union of one case takes its number's bytes. The last line is records of such unions.
```maxon
typealias Level = int(0 to 1000)

typealias Step = int(-5 to 5)

typealias Digit = int(1 to 255)

typealias AboveFive = int(5 to 255)

typealias Whole = int(0 to i64.max)

typealias Word32 = int(0 to u32.max)

typealias Share = float32(-8.0 to 8.0)

typealias Real = float(-1000.0 to 1000.0)

typealias Total = int(0 to u64.max)

enum Color
	red
	green
	blue
end 'Color'

union Levels
	value(n Level)
	missing
	unknown
end 'Levels'

union Steps
	left
	step(d Step)
	right
end 'Steps'

union Flags
	off
	broken
	on(b bool)
end 'Flags'

union Colors
	solid(c Color)
	none
	mixed
end 'Colors'

union Wholes
	whole(n Whole)
	none
	blank
end 'Wholes'

union Exits
	code(c ExitCode)
	none
	blank
end 'Exits'

union Digits
	digit(n Digit)
	none
	blank
end 'Digits'

union Fives
	five(n AboveFive)
	f0
	f1
	f2
	f3
	f4
end 'Fives'

union Words
	word(n Word32)
	none
	blank
end 'Words'

union Shares
	share(r Share)
	none
	blank
end 'Shares'

union OneLevel
	only(n Level)
end 'OneLevel'

union OneExit
	code(c ExitCode)
end 'OneExit'

union OneShare
	share(r Share)
end 'OneShare'

union OneReal
	real(x Real)
end 'OneReal'

union OneTotal
	total(n Total)
end 'OneTotal'

type BesideLevels
	export var a as Levels
	export var b as bool
end 'BesideLevels'

type BesideSteps
	export var a as Steps
	export var b as Flags
	export var c as Colors
end 'BesideSteps'

type BesideWholes
	export var a as Wholes
	export var b as bool
end 'BesideWholes'

function main() returns ExitCode
	print("{sizeof(Levels)} {sizeof(Steps)} {sizeof(Flags)} {sizeof(Colors)} {sizeof(Wholes)} {sizeof(Fives)}\n")
	print("{sizeof(Exits)} {sizeof(Digits)} {sizeof(Words)} {sizeof(Shares)}\n")
	print("{sizeof(OneLevel)} {sizeof(OneExit)} {sizeof(OneShare)} {sizeof(OneReal)} {sizeof(OneTotal)}\n")
	print("{sizeof(BesideLevels)} {sizeof(BesideSteps)} {sizeof(BesideWholes)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 1 1 1 8 1
8 2 8 8
2 4 4 8 8
4 3 16
```

<!-- test: sizeof-of-a-union-of-numbers-of-four-bytes-at-most-is-the-index-and-the-payload -->
A union of numbers of at most four bytes that is not one number with a spare pattern for each empty case is the index of its case and then the payload, at one offset for every case: it takes twice the bytes of the widest of the index and the payloads, and lies at a multiple of that width. A union of more than 256 cases has an index of two bytes. The second line is a record of each and a `bool`.
```maxon
typealias Byte8 = int(0 to 255)

typealias Tiny = int(-128 to 127)

typealias Half = int(0 to 65535)

typealias Word32 = int(0 to u32.max)

typealias Signed32 = int(i32.min to i32.max)

typealias Share = float32(-8.0 to 8.0)

typealias Digit = int(1 to 255)

enum Color
	red
	green
	blue
end 'Color'

union Channel
	left(v Byte8)
	right(v Byte8)
	mute
end 'Channel'

union Port
	off
	port(n Half)
	delta(d Tiny)
end 'Port'

union Number
	whole(n Word32)
	share(x Share)
	none
end 'Number'

union Flag
	on(b bool)
	tint(c Color)
	plain
end 'Flag'

union Offset
	back(n Signed32)
	ahead(n Word32)
end 'Offset'

union Digits
	none
	digit(n Digit)
	blank
end 'Digits'

union Many
	first(n Byte8)
	c1
	c2
	c3
	c4
	c5
	c6
	c7
	c8
	c9
	c10
	c11
	c12
	c13
	c14
	c15
	c16
	c17
	c18
	c19
	c20
	c21
	c22
	c23
	c24
	c25
	c26
	c27
	c28
	c29
	c30
	c31
	c32
	c33
	c34
	c35
	c36
	c37
	c38
	c39
	c40
	c41
	c42
	c43
	c44
	c45
	c46
	c47
	c48
	c49
	c50
	c51
	c52
	c53
	c54
	c55
	c56
	c57
	c58
	c59
	c60
	c61
	c62
	c63
	c64
	c65
	c66
	c67
	c68
	c69
	c70
	c71
	c72
	c73
	c74
	c75
	c76
	c77
	c78
	c79
	c80
	c81
	c82
	c83
	c84
	c85
	c86
	c87
	c88
	c89
	c90
	c91
	c92
	c93
	c94
	c95
	c96
	c97
	c98
	c99
	c100
	c101
	c102
	c103
	c104
	c105
	c106
	c107
	c108
	c109
	c110
	c111
	c112
	c113
	c114
	c115
	c116
	c117
	c118
	c119
	c120
	c121
	c122
	c123
	c124
	c125
	c126
	c127
	c128
	c129
	c130
	c131
	c132
	c133
	c134
	c135
	c136
	c137
	c138
	c139
	c140
	c141
	c142
	c143
	c144
	c145
	c146
	c147
	c148
	c149
	c150
	c151
	c152
	c153
	c154
	c155
	c156
	c157
	c158
	c159
	c160
	c161
	c162
	c163
	c164
	c165
	c166
	c167
	c168
	c169
	c170
	c171
	c172
	c173
	c174
	c175
	c176
	c177
	c178
	c179
	c180
	c181
	c182
	c183
	c184
	c185
	c186
	c187
	c188
	c189
	c190
	c191
	c192
	c193
	c194
	c195
	c196
	c197
	c198
	c199
	c200
	c201
	c202
	c203
	c204
	c205
	c206
	c207
	c208
	c209
	c210
	c211
	c212
	c213
	c214
	c215
	c216
	c217
	c218
	c219
	c220
	c221
	c222
	c223
	c224
	c225
	c226
	c227
	c228
	c229
	c230
	c231
	c232
	c233
	c234
	c235
	c236
	c237
	c238
	c239
	c240
	c241
	c242
	c243
	c244
	c245
	c246
	c247
	c248
	c249
	c250
	c251
	c252
	c253
	c254
	c255
	last(n Byte8)
end 'Many'

type Channeled
	export var held as Channel
	export var flag as bool
end 'Channeled'

type Ported
	export var held as Port
	export var flag as bool
end 'Ported'

type Numbered
	export var held as Number
	export var flag as bool
end 'Numbered'

type Manied
	export var held as Many
	export var flag as bool
end 'Manied'

function main() returns ExitCode
	print("{sizeof(Channel)} {sizeof(Port)} {sizeof(Number)} {sizeof(Flag)} {sizeof(Offset)} {sizeof(Digits)} {sizeof(Many)}\n")
	print("{sizeof(Channeled)} {sizeof(Ported)} {sizeof(Numbered)} {sizeof(Manied)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 4 8 2 8 2 4
3 6 12 6
```
