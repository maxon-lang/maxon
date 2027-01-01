---
feature: foreign-layout
status: experimental
keywords: [foreign, layoutInC, ForeignLayout, record, offsets]
category: type-system
---

## Documentation

# C's Layout of a Record

A `type` that crosses to C has `Type.layoutInC`, a `ForeignLayout` of its layout in C for the target the program is
compiled for: `size`, `alignment`, and `offsets`, one for each field in the order of their declaration.

```text
type Reply
  export var code as CInt8
  export var length as CLong
end 'Reply'

let layout = Reply.layoutInC
print("{layout.size} {layout.alignment} [{layout.offsets.joined(separator: ", ")}]\n")
// Linux and macOS: 16 8 [0, 8]; Windows: 8 4 [0, 4]
```

## Tests

<!-- test: foreign-layout.plain -->
Each field is at the next multiple of its own alignment, and the size is a multiple of the largest.
```maxon
type Plain
	export var a as CInt8
	export var b as CInt32
	export var c as CInt16
	export var d as CInt64
	export var e as bool
	export var f as CDouble
	export var g as CFloat
end 'Plain'

function main() returns ExitCode
	let layout = Plain.layoutInC
	print("{layout.size} {layout.alignment} [{layout.offsets.joined(separator: ", ")}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
48 8 [0, 4, 8, 16, 24, 32, 40]
```

<!-- test: foreign-layout.nested-records -->
A record in a record has the size and the alignment of its own layout, and its offset is one number, whatever it holds.
```maxon
type Inner
	export var flag as CInt8
	export var value as CInt32
end 'Inner'

type Middle
	export var first as Inner
	export var tail as CInt8
end 'Middle'

type Outer
	export var head as CInt8
	export var inner as Inner
	export var mid as CInt8
	export var middle as Middle
	export var last as CInt64
end 'Outer'

function main() returns ExitCode
	let inner = Inner.layoutInC
	let outer = Outer.layoutInC
	print("{inner.size} {inner.alignment} [{inner.offsets.joined(separator: ", ")}]\n")
	print("{outer.size} {outer.alignment} [{outer.offsets.joined(separator: ", ")}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
8 4 [0, 4]
40 8 [0, 4, 12, 16, 32]
```

<!-- test: foreign-layout.fixed-arrays -->
A `FixedArray` field lies in the record, its elements one after another.
```maxon
typealias Units = FixedArray with 5 CUint16

type Inner
	export var flag as CInt8
	export var value as CInt32
end 'Inner'

typealias Inners = FixedArray with 3 Inner

type Holder
	export var a as CInt8
	export var units as Units
	export var count as CInt32
	export var inners as Inners
	export var tail as CUint8
end 'Holder'

function main() returns ExitCode
	let layout = Holder.layoutInC
	print("{layout.size} {layout.alignment} [{layout.offsets.joined(separator: ", ")}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
44 4 [0, 2, 12, 16, 40]
```

<!-- test: foreign-layout.enum-alias-fields -->
A typealias that implements a C type, as the constants of a C enum are written, is laid out as that type.
```maxon
typealias Kind = int(0 to 3) implements CUint8
typealias Mode = int(-1 to 100) implements CInt

type Entry
	export var tag as CInt8
	export var kind as Kind
	export var mode as Mode
	export var other as Kind
end 'Entry'

function main() returns ExitCode
	let layout = Entry.layoutInC
	print("{layout.size} {layout.alignment} [{layout.offsets.joined(separator: ", ")}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
12 4 [0, 1, 4, 8]
```

<!-- test: foreign-layout.text-and-pointer-fields -->
A text, a text that may be null and a pointer are each an address in the record.
```maxon
type Request
	export var a as CInt8
	export var name as String
	export var b as CInt8
	export var wide as WideText
	export var c as CInt8
	export var address as ForeignPointer
	export var maybe as ForeignMaybeNull with String
	export var d as CInt8
end 'Request'

function main() returns ExitCode
	let layout = Request.layoutInC
	print("{layout.size} {layout.alignment} [{layout.offsets.joined(separator: ", ")}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
64 8 [0, 8, 16, 24, 32, 40, 48, 56]
```

<!-- test: foreign-layout.c-long-by-target -->
C's `long` has 4 bytes on Windows and wasm32 and 8 on Linux and macOS.
```maxon
type Sizes
	export var a as CInt8
	export var signed as CLong
	export var b as CInt8
	export var unsigned as CUlong
	export var c as CInt8
	export var bytes as CSize
end 'Sizes'

function main() returns ExitCode
	let layout = Sizes.layoutInC
	print("{layout.size} {layout.alignment} [{layout.offsets.joined(separator: ", ")}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
48 8 [0, 8, 16, 24, 32, 40]
```
```Stdout:x64-windows
32 8 [0, 4, 8, 12, 16, 24]
```
```Stdout:wasm32-wasi
32 8 [0, 4, 8, 12, 16, 24]
```

<!-- test: foreign-layout.kept-and-compared -->
The layout is a value: a `let` keeps it, and its numbers compare as any others. The offsets are compared and written as
their joined text.
```maxon
type Padded
	export var a as CInt8
	export var b as CInt32
	export var c as CInt8
	export var d as CInt64
	export var e as CInt16

	static let shape = Padded.layoutInC
end 'Padded'

let kept = Padded.layoutInC

function main() returns ExitCode
	let layout = Padded.layoutInC
	let offsets = layout.offsets.joined(separator: ", ")
	if layout.size != 32 then panic("padded has {layout.size} bytes in C")
	if layout.alignment != 8 then panic("padded is at a multiple of {layout.alignment} in C")
	if offsets != "0, 4, 8, 16, 24" then panic("the fields of padded are at [{offsets}] in C")
	print("[{offsets}] {layout.offsets.count()} {kept.size} {Padded.shape.alignment}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[0, 4, 8, 16, 24] 5 32 8
```

<!-- test: foreign-layout.inside-the-type-and-its-extensions -->
The type's methods, its extensions and a generic function read the layout as any code does.
```maxon
type Pair
	export var left as CInt16
	export var right as CInt64

	static function bytes() returns CSize
		return Self.layoutInC.size
	end 'bytes'
end 'Pair'

extension Pair
	static function secondOffset() returns CSize
		return try Self.layoutInC.offsets.get(1) otherwise panic("a pair has two fields")
	end 'secondOffset'
end 'Pair'

typealias Word = int(0 to 100)
typealias Words = Array with Word

function sized(all Array with Element) uses Element returns CSize
	return try Pair.layoutInC.size + (all.count() as CSize) otherwise panic("a pair and a few words fit a size")
end 'sized'

function main() returns ExitCode
	print("{Pair.bytes()} {Pair.secondOffset()} {sized([3] as Words)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
16 8 17
```

<!-- test: foreign-layout.of-a-record-of-another-module -->
A record is laid out for the module that reads its layout, which need name no C type to read it.
```maxon
// --- file: main.maxon
function main() returns ExitCode
	let frame = shapes.Frame.layoutInC
	let holder = shapes.Holder.layoutInC
	print("{frame.size} [{frame.offsets.joined(separator: ", ")}]\n")
	print("{holder.size} [{holder.offsets.joined(separator: ", ")}]\n")
	return 0
end 'main'

// --- file: shapes/shapes.maxon
export type Frame
	export var flag as bool
	export var label as String
end 'Frame'

export type Holder
	export var frame as Frame
	export var mark as bool
end 'Holder'
```
```exitcode
0
```
```stdout
16 [0, 8]
24 [0, 16]
```

<!-- test: foreign-layout.is-the-layout-c-reads -->
<!-- unsupported-targets: wasm32-wasi -->
A record sent to C is read by C at the offsets its layout states: a function of a library reads fields past a `long`,
and reports the layout that its C compiler gave the same struct.
```maxon
#if os(Windows)
	let fieldsLibrary = "../tests/support/objects/fields.dll"
#elseif os(macOS)
	let fieldsLibrary = "../tests/support/objects/libfields-macho-arm64.dylib"
#elseif arch(arm64)
	let fieldsLibrary = "../tests/support/objects/libfields-elf-arm64.so"
#else
	let fieldsLibrary = "../tests/support/objects/libfields-elf-x64.so"
#endif

typealias Name = FixedArray with 5 CUint8
typealias Offsets = Array with CSize

type Reading
	export var flag as CInt8
	export var value as CInt

	static function of(value CInt) returns Self
		return Self{flag: 1, value: value}
	end 'of'
end 'Reading'

type Sample
	export var tag as CInt8
	export var wide as CLong
	export var reading as Reading
	export var name as Name
	export var text as String
	export var address as ForeignPointer
	export var last as CUint16

	static function make() returns Self
		var name = Name.create()
		name.set(4, value: 7)
		return Self{tag: 1, wide: -2, reading: Reading.of(123456), name: name, text: "M", address: ForeignPointer.none, last: 51234}
	end 'make'
end 'Sample'

foreign type Fields has library fieldsLibrary
	foreign function last(sample Sample) returns CUint16 has symbol "mx_last"
	foreign function readingValue(sample Sample) returns CInt has symbol "mx_reading_value"
	foreign function textByte(sample Sample) returns CInt has symbol "mx_text_byte"
	foreign function size() returns CSize has symbol "mx_size"
	foreign function alignment() returns CSize has symbol "mx_alignment"
	foreign function offset(field CInt) returns CSize has symbol "mx_offset"
end 'Fields'

function main() returns ExitCode
	var fields = try Fields.open() otherwise panic("the library of the fixtures cannot be opened")
	let sample = Sample.make()
	let last = try fields.last(sample) otherwise panic("mx_last failed")
	let value = try fields.readingValue(sample) otherwise panic("mx_reading_value failed")
	let letter = try fields.textByte(sample) otherwise panic("mx_text_byte failed")
	print("{last} {value} {letter}\n")

	let layout = Sample.layoutInC
	let size = try fields.size() otherwise panic("mx_size failed")
	let alignment = try fields.alignment() otherwise panic("mx_alignment failed")
	var inC = Offsets.create(0)
	for field in 0 upto 7 'fields'
		inC.push(try fields.offset(field as CInt) otherwise panic("mx_offset failed"))
	end 'fields'
	print("{layout.size} {layout.alignment} [{layout.offsets.joined(separator: ", ")}]\n")
	print("{size} {alignment} [{inC.joined(separator: ", ")}]\n")
	fields.close()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
51234 123456 77
56 8 [0, 8, 16, 24, 32, 40, 48]
56 8 [0, 8, 16, 24, 32, 40, 48]
```
```Stdout:x64-windows
51234 123456 77
48 8 [0, 4, 8, 16, 24, 32, 40]
48 8 [0, 4, 8, 16, 24, 32, 40]
```

<!-- test: foreign-layout.a-type-that-does-not-cross -->
<!-- unsupported-targets: wasm32-wasi -->
A type that does not cross is refused at the member, with what the crossing says of it.
```maxon
typealias Counts = Array with CInt
typealias Level = int(0 to 10)

type Listing
	export var items as Counts
end 'Listing'

type Ranged
	export var head as CInt
	export var level as Level
end 'Ranged'

type Holder
	export var ranged as Ranged
end 'Holder'

type Box uses Element
	export var value as Element
end 'Box'

typealias IntBox = Box with CInt

type Descriptor
	export var number as CInt

	function ended(destructs self)
	end 'ended'
end 'Descriptor'

typealias Pair = (CInt, CInt)

foreign type Lib has library "libc.so.6"
	foreign function abs(n CInt) returns CInt
end 'Lib'

function listing() returns CSize
	return Listing.layoutInC.size
end 'listing'

function ranged() returns CSize
	return Ranged.layoutInC.size
end 'ranged'

function holder() returns CSize
	return Holder.layoutInC.size
end 'holder'

function box() returns CSize
	return Box.layoutInC.size
end 'box'

function intBox() returns CSize
	return IntBox.layoutInC.size
end 'intBox'

function descriptor() returns CSize
	return Descriptor.layoutInC.size
end 'descriptor'

function pair() returns CSize
	return Pair.layoutInC.size
end 'pair'

function lib() returns CSize
	return Lib.layoutInC.size
end 'lib'

function main() returns ExitCode
	print("{listing()} {ranged()} {holder()} {box()} {intBox()} {descriptor()} {pair()} {lib()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3934: specs/foreign-layout/foreign-layout.a-type-that-does-not-cross.maxon:38:17: the field 'items' of 'Listing', of the type 'Array with CInt', does not cross to C: a record of C holds its array in itself, or an address: make it a 'FixedArray' with its count, as 'FixedArray with 32 CUint8' is 'uint8_t[32]', or a 'ForeignPointer'
error E3934: specs/foreign-layout/foreign-layout.a-type-that-does-not-cross.maxon:42:16: the field 'level' of 'Ranged', of the type 'Level', does not cross to C: a number crosses as the C type that its typealias names, and a range names none: declare a typealias of the range with 'implements' and one of CInt8, CInt16, CInt32, CInt64, CUint8, CUint16, CUint32, CUint64, CInt, CUint, CLong, CUlong, CSize, which hold it
error E3934: specs/foreign-layout/foreign-layout.a-type-that-does-not-cross.maxon:46:16: the field 'level' of the field 'ranged' of 'Holder', of the type 'Level', does not cross to C: a number crosses as the C type that its typealias names, and a range names none: declare a typealias of the range with 'implements' and one of CInt8, CInt16, CInt32, CInt64, CUint8, CUint16, CUint32, CUint64, CInt, CUint, CLong, CUlong, CSize, which hold it
error E3934: specs/foreign-layout/foreign-layout.a-type-that-does-not-cross.maxon:50:13: 'Box' does not cross to C: a record of C has one layout: declare a 'type' without type parameters
error E3934: specs/foreign-layout/foreign-layout.a-type-that-does-not-cross.maxon:54:16: 'Box with CInt' does not cross to C: a record of C has one layout: declare a 'type' without type parameters
error E3934: specs/foreign-layout/foreign-layout.a-type-that-does-not-cross.maxon:58:20: 'Descriptor' does not cross to C: C would get the bytes of a value that must be ended: pass a 'type' without a destructor
error E3934: specs/foreign-layout/foreign-layout.a-type-that-does-not-cross.maxon:62:14: '(CInt, CInt)' does not cross to C: what crosses is a number that names a C type, 'bool', a 'type' whose every field crosses, an 'Array' of these, a 'String', a 'WideText', a 'ForeignPointer' and a foreign pointer, and a 'ForeignMaybeNull' of a text, a record or a foreign pointer where C has null
error E3934: specs/foreign-layout/foreign-layout.a-type-that-does-not-cross.maxon:66:13: 'Lib' does not cross to C: what crosses is a number that names a C type, 'bool', a 'type' whose every field crosses, an 'Array' of these, a 'String', a 'WideText', a 'ForeignPointer' and a foreign pointer, and a 'ForeignMaybeNull' of a text, a record or a foreign pointer where C has null
```

<!-- test: foreign-layout.a-record-with-a-field-another-module-keeps -->
C reads every field, so a module that may not name one has no layout of the record.
```maxon
// --- file: main.maxon
function main() returns ExitCode
	print("{shapes.Half.layoutInC.size}\n")
	print("{shapes.Half.bytes()}\n")
	return 0
end 'main'

// --- file: shapes/shapes.maxon
export type Half
	export var x as CInt
	var y as CInt

	export static function bytes() returns CSize
		return Half.layoutInC.size
	end 'bytes'
end 'Half'
```
```maxoncstderr
error E3934: specs/foreign-layout/foreign-layout.a-record-with-a-field-another-module-keeps.maxon:4:22: the field 'y' of 'Half', of the type 'CInt', does not cross to C: C reads and writes every field of a record, and 'Half.y' is not exported from module shapes: mark it 'export' to use it from the project root
```

<!-- test: foreign-layout.a-member-of-the-name-on-a-type-that-crosses -->
The name is the compiler's on a type that crosses: a field, a method, a static function, a static let, a typealias and
what an extension adds are each refused.
```maxon
type Field
	export var layoutInC as CInt
end 'Field'

type Method
	export var n as CInt

	function layoutInC() returns CInt
		return n
	end 'layoutInC'
end 'Method'

type Static
	export var n as CInt

	static function layoutInC() returns CInt
		return 1
	end 'layoutInC'
end 'Static'

type Constant
	export var n as CInt

	static let layoutInC = 1
end 'Constant'

type Aliased
	export var n as CInt

	typealias layoutInC = int(0 to 1)
end 'Aliased'

type Extended
	export var n as CInt
end 'Extended'

extension Extended
	static function layoutInC() returns CInt
		return 1
	end 'layoutInC'
end 'Extended'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3006: specs/foreign-layout/foreign-layout.a-member-of-the-name-on-a-type-that-crosses.maxon:3:13: 'layoutInC' is built in for every record that C lays out; name the field something else
error E3006: specs/foreign-layout/foreign-layout.a-member-of-the-name-on-a-type-that-crosses.maxon:9:11: 'layoutInC' is built in for every record that C lays out; name the method something else
error E3006: specs/foreign-layout/foreign-layout.a-member-of-the-name-on-a-type-that-crosses.maxon:17:18: 'layoutInC' is built in for every record that C lays out; name the static function something else
error E3006: specs/foreign-layout/foreign-layout.a-member-of-the-name-on-a-type-that-crosses.maxon:25:13: 'layoutInC' is built in for every record that C lays out; name the static let something else
error E3006: specs/foreign-layout/foreign-layout.a-member-of-the-name-on-a-type-that-crosses.maxon:31:12: 'layoutInC' is built in for every record that C lays out; name the typealias something else
error E3006: specs/foreign-layout/foreign-layout.a-member-of-the-name-on-a-type-that-crosses.maxon:39:18: 'layoutInC' is built in for every record that C lays out; name the static function something else
```

<!-- test: foreign-layout.a-member-of-the-name-on-a-type-that-does-not-cross -->
A type that does not cross keeps a member of the name as any other, and so does an enum.
```maxon
typealias Counts = Array with CInt
typealias Level = int(0 to 10)

type Listing
	export var items as Counts
	export var layoutInC as CInt

	static function of() returns Self
		return Self{items: Counts.create(0), layoutInC: 4}
	end 'of'
end 'Listing'

type Ranged
	export var level as Level

	static let layoutInC = 7
end 'Ranged'

type Owner
	export var items as Counts

	static function layoutInC() returns CInt
		return 9
	end 'layoutInC'
end 'Owner'

enum Kind
	layoutInC
end 'Kind'

function main() returns ExitCode
	let listing = Listing.of()
	print("{listing.layoutInC} {Ranged.layoutInC} {Owner.layoutInC()} {Kind.layoutInC}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4 7 9 layoutInC
```
