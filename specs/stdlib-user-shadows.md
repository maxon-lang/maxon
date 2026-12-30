---
feature: stdlib-user-shadows
status: stable
keywords: [stdlib, loading, shadowing, type-name, collision, ParseError, Clock, typealias]
category: system
---

# A user declaration versus a stdlib module's

## Documentation

A program can define its own type, interface or alias with the same name as a library declaration.
The bare name in the program selects the visible program declaration. A qualified name such as
`stdlib.StringArray` selects the library's declaration. Library code sees only its own declarations.

For example, the cases in `parsable-interface.md` declare a program's own `ParseError` while implementing
the library's `Parsable` interface.

### Resolving library references

A user enum named `ParseError` can coexist with the library's `ParseError`. The code for `int.fromString`
still uses the library's `invalidFormat` case, even when the user's enum lacks it.

### Calls and values across module boundaries

A program may define its own `Clock`. A call on that type selects its own `Clock.nowMs`. The language
reserves names beginning with `__` for internal use, so a user cannot write `__Clock.nowMs` to reach a
library declaration. A free function declared in the program, such as `sleep`, also takes precedence in
that program. The cases in `stdlib-loading.md` check which declaration supplies the result type.

The result of `Directory.currentPath()` remains a library `FilePath` even when the program declares a type
with the same name. Method calls on the result and reads of its fields use the members of the returned
type. The program's own declaration cannot change that type's layout or the methods available on it.

### Aliases and declarations in the same scope

A user record named `FullRangeInt` can coexist with the built-in integer alias. A program can also
declare a narrower `DurationMs`. The case `user-ranged-typealias-wins-over-a-listed-module` checks that
the range of the program's own alias governs a cast in its module.

The library and the program have separate scopes. Two declarations in the same scope still collide,
as the case `two-user-declarations-still-collide` checks.

## Tests

<!-- test: stdlib-user-shadows.user-ranged-typealias-wins-over-a-listed-module -->
The library declares `DurationMs` over `int(0 to u64.max)`. The program's own `DurationMs` ranges from 0 to
10, so the refusal of 50 identifies which declaration the program sees.
```maxon
typealias DurationMs = int(0 to 10)

function main() returns ExitCode
	let d = 50 as DurationMs
	return d
end 'main'
```
```maxoncstderr
error E3005: <fragment>:5:13: Value 50 is outside the range of 'DurationMs' (int(0 to 10))
```

<!-- test: stdlib-user-shadows.user-ranged-typealias-still-usable -->
The same declaration in force positively: a value INSIDE the user's range compiles and runs, so the
carve-out is not merely a suppressed diagnostic.
```maxon
typealias DurationMs = int(0 to 10)

function main() returns ExitCode
	let d = 5 as DurationMs
	return d
end 'main'
```
```exitcode
5
```

<!-- test: stdlib-user-shadows.user-enum-shadows-a-listed-module -->
```maxon
enum ParseError implements Error
	Invalid = 1
end 'ParseError'

function main() returns ExitCode
	let e = ParseError.Invalid
	return match e 'which'
		Invalid gives 5
	end 'which'
end 'main'
```
```exitcode
5
```

<!-- test: stdlib-user-shadows.user-type-shadows-a-listed-module -->
```maxon
type Clock
	export var x as Integer

	static function make() returns Clock
		return Clock{x: 9}
	end 'make'
end 'Clock'

function main() returns ExitCode
	let c = Clock.make()
	return try c.x as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
9
```

<!-- test: stdlib-user-shadows.user-union-shadows-a-listed-module -->
```maxon
union CursorError
	mine
	yours
end 'CursorError'

function main() returns ExitCode
	let e = CursorError.mine
	return match e 'which'
		mine gives 6
		yours gives 1
	end 'which'
end 'main'
```
```exitcode
6
```

<!-- test: stdlib-user-shadows.user-method-shadows-a-listed-modules-method -->
The program's `Clock.nowMs` belongs to its own `Clock`. A call on that type resolves to the user's method.
The free function cases in `stdlib-loading.md` check resolution without a receiver.
```maxon
type Clock
	export var x as Integer

	static function nowMs() returns ExitCode
		return 11
	end 'nowMs'
end 'Clock'

function main() returns ExitCode
	return Clock.nowMs()
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
11
```

<!-- test: stdlib-user-shadows.a-method-on-a-value-of-the-moved-declaration -->
⭐ **THE VALUE CROSSES THE FILE BOUNDARY THE NAME DOES NOT.** `Directory.currentPath()` hands user code a
`FilePath` — a `__FilePath` under this shadow — and `join`/`filename` are ordinary declared methods of that
moved declaration, so neither is refused as `E3004 … call to undefined function '__FilePath.join': the '__'
prefix names a compiler intrinsic`, about a callee the author never wrote. `"alpha.txt"` is 9 bytes, and
the user's own `FilePath` supplies the other 4.
```maxon
type FilePath
	export var tag as Integer

	static function make() returns FilePath
		return FilePath{tag: 4}
	end 'make'
end 'FilePath'

function main() returns ExitCode
	let child = (try Directory.currentPath() otherwise panic("no working directory")).join("alpha.txt")
	return try (FilePath.make().tag + (child.filename().byteLength() as Integer)) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
13
```

<!-- test: stdlib-user-shadows.both-declarations-serve-one-member-name-at-once -->
⭐⭐ **BOTH DIRECTIONS IN ONE PROGRAM, WHICH IS THE ONLY WAY TO OBSERVE THAT NEITHER DISPLACED THE OTHER.**
`filename()` is declared by the user's `FilePath` AND by the moved corpus one, and each receiver reaches its
own: the user's answers 7, the corpus's answers `"alpha.txt"`. A rule that resolved one name to one
declaration program-wide could not produce 16.
```maxon
type FilePath
	export var tag as Integer

	static function make() returns FilePath
		return FilePath{tag: 2}
	end 'make'

	function filename() returns ExitCode
		return 7
	end 'filename'
end 'FilePath'

function main() returns ExitCode
	let mine = FilePath.make()
	let child = (try Directory.currentPath() otherwise panic("no working directory")).join("alpha.txt")
	return try mine.filename() + (child.filename().byteLength() as ExitCode) otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
16
```

<!-- test: stdlib-user-shadows.a-field-of-a-value-of-the-moved-declaration -->
⚠ **THE CONTRAST THAT PINS THE RULE.** A FIELD read on a value of the moved declaration reads the
value's own layout and names nothing, so it has no minted callee for the reserved door to judge — pinned
here so a cure for the method case that disturbs the value's layout is caught. The cwd
is a directory, so `isDirectory` adds 1 to the user's own 5.
```maxon
type FileInfo
	export var tag as Integer

	static function make() returns FileInfo
		return FileInfo{tag: 5}
	end 'make'
end 'FileInfo'

function main() returns ExitCode
	let info = try File.info(try Directory.currentPath() otherwise panic("no working directory")) otherwise 'missing'
		return 90
	end 'missing'
	return try (FileInfo.make().tag + (1 if info.isDirectory else 0)) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
6
```

<!-- test: stdlib-user-shadows.error.the-mint-is-not-reachable-from-user-code -->
Even when the program defines `Clock`, it cannot spell a reserved name such as `__Clock.nowMs` to call a
library method. The receiver cases above exercise calls on actual values.
```maxon
type Clock
	export var y as Integer
end 'Clock'

function main() returns ExitCode
	return __Clock.nowMs() as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3004: <fragment>:7:17: call to undefined function '__Clock.nowMs': the '__' prefix names a compiler intrinsic, and no intrinsic of that name exists
```

<!-- test: stdlib-user-shadows.error.a-user-reserved-declaration-beside-a-shadow -->
A type declaration beginning with `__` must produce E2051 at the user's declaration. A user type named
`Clock` in the same file must not change that diagnostic.
```maxon
type __Clock
	export var x as Integer
end '__Clock'

type Clock
	export var y as Integer

	static function make() returns Clock
		return Clock{y: 6}
	end 'make'
end 'Clock'

function main() returns ExitCode
	return Clock.make().y as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E2051: <fragment>:2:6: identifier '__Clock' is reserved: declarations starting with '__' are reserved for compiler internals
```

<!-- test: stdlib-user-shadows.error.a-user-reserved-function-beside-a-shadow -->
⚠⚠ **AND THE OTHER HALF, WHICH THE RE-PROBE STRUCTURALLY CANNOT COVER: `requireUnreservedName` GUARDS EIGHT
DECLARATION KINDS AND THE CONTEST KNOWS ONLY TYPE NAMES.** A `function`/`let`/`var`/field/parameter/enum-case
named `__Clock` is invisible to `userDeclaredTypeNames`, so the mint for a shadowed `Clock` IS `__Clock` and
the reservation door has to be the one that says no — which it can, because a mint is only ever WRITTEN into
stdlib tokens, so a `__` name reaching that door from a user file was typed by the author. With the
door unscoped and the re-probe in place, this program would COMPILE and run, exit 9 — a user declaration
in the reserved space accepted silently, the exact hole `requireUnreservedName` exists to close.
```maxon
type Clock
	export var y as Integer

	static function make() returns Clock
		return Clock{y: 6}
	end 'make'
end 'Clock'

function __Clock() returns ExitCode
	return 3
end '__Clock'

function main() returns ExitCode
	return (Clock.make().y + __Clock()) as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E2051: <fragment>:10:10: identifier '__Clock' is reserved: declarations starting with '__' are reserved for compiler internals
```

<!-- test: stdlib-user-shadows.two-user-declarations-still-collide -->
```maxon
type Clock
	export var x as Integer
end 'Clock'

enum Clock
	red
end 'Clock'

function main() returns ExitCode
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3006: <fragment>:6:6: duplicate definition of 'Clock' — already declared as `type Clock`
```

<!-- test: stdlib-user-shadows.user-type-coexists-with-a-listed-modules-typealias -->
`FullRangeInt` denotes a built-in integer alias in library code. The program may declare a record with that
name and invoke its own factory.

The two declarations sit in two layers, so neither is a duplicate of the other: the user's file means its
own `type`, and the library file never sees it. The same program with the type named `UserFullRangeInt`
compiles and returns 7 — the name is the ONLY difference.
```maxon
typealias Value = int(0 to 200)

type FullRangeInt
	export let value as Value

	static function create(value Value) returns FullRangeInt
		return Self{value: value}
	end 'create'
end 'FullRangeInt'

function main() returns ExitCode
	let p = FullRangeInt.create(7)
	return p.value
end 'main'
```
```exitcode
7
```

<!-- test: stdlib-user-shadows.user-enum-coexists-with-a-listed-modules-typealias -->
The program's `RepeatCount` is an enum. The name resolves to that enum in its defining module.
```maxon
enum RepeatCount
	first = 1
	second = 7
end 'RepeatCount'

function main() returns ExitCode
	return RepeatCount.second.rawValue
end 'main'
```
```exitcode
7
```

<!-- test: stdlib-user-shadows.user-union-coexists-with-a-listed-modules-typealias -->
The program may declare a union named `PadWidth` and use its cases.
```maxon
union PadWidth
	narrow
	wide
end 'PadWidth'

function main() returns ExitCode
	let p = PadWidth.wide
	match p 'pick'
		narrow then return 1
		wide then return 7
	end 'pick'
end 'main'
```
```exitcode
7
```

<!-- test: stdlib-user-shadows.user-interface-coexists-with-a-listed-modules-typealias -->
The testing library declares `Tolerance` as a public float alias. A user can declare an interface of that name.
```maxon
interface Tolerance
	function score() returns ExitCode
end 'Tolerance'

type Fixed implements Tolerance
	static function create() returns Fixed
		return Self{}
	end 'create'

	function score() returns ExitCode
		return 7
	end 'score'
end 'Fixed'

function main() returns ExitCode
	let f = Fixed.create()
	return f.score()
end 'main'
```
```exitcode
7
```

<!-- test: stdlib-user-shadows.user-function-alias-coexists-with-a-listed-modules-ranged-typealias -->
The program gives `DecimalDigit` a function type. The alias must be callable where the program declares it.
```maxon
typealias DecimalDigit = function(ExitCode) returns ExitCode

function apply(f DecimalDigit, v ExitCode) returns ExitCode
	return f(v)
end 'apply'

function identity(value ExitCode) returns ExitCode
	return value
end 'identity'

function main() returns ExitCode
	return apply(identity, v: 7)
end 'main'
```
```exitcode
7
```

<!-- test: stdlib-user-shadows.the-listed-module-keeps-its-own-alias -->
The program constructs its own `FullRangeInt` record and prints a positive and a negative float. The output
checks that this declaration leaves the sign of each formatted value intact.
```maxon
typealias Value = int(0 to 200)

type FullRangeInt
	export let value as Value

	static function create(value Value) returns FullRangeInt
		return Self{value: value}
	end 'create'
end 'FullRangeInt'

function main() returns ExitCode
	let p = FullRangeInt.create(0)
	let x = 2.5
	print("{x}")
	print("{-x}")
	return p.value
end 'main'
```
```exitcode
0
```
```stdout
2.5-2.5
```

<!-- test: stdlib-user-shadows.a-user-container-over-the-shadowed-name -->
The program uses an array of its own `FullRangeInt` records and formats a float in the same function.
Reading the fields back checks the element type of `ValueBoxes`. The printed text checks that the same
name in the program leaves float formatting intact.
```maxon
typealias Value = int(0 to 200)

type FullRangeInt
	export let value as Value

	static function create(value Value) returns FullRangeInt
		return Self{value: value}
	end 'create'
end 'FullRangeInt'

typealias ValueBoxes = Array with FullRangeInt

function main() returns ExitCode
	var boxes = ValueBoxes.create(0)
	boxes.push(FullRangeInt.create(3))
	boxes.push(FullRangeInt.create(4))
	let x = 2.5
	print("{x}")
	var total = 0 as Value
	for b in boxes 'each'
		total = try total + b.value otherwise panic("out of range")
	end 'each'
	return total as ExitCode
end 'main'
```
```exitcode
7
```
```stdout
2.5
```

<!-- test: stdlib-user-shadows.the-format-spec-path-keeps-the-modules-alias -->
Integer formatting must preserve integer arguments even when the program defines a record named
`FullRangeInt`. This case exercises hexadecimal, binary, octal and decimal formats, including padding.

One case covers all four bases deliberately: they are not four features but one entry point, reached
through one lowering, so a fix that reached only the base the case happened to name would be a fix that
was never tested. The user's struct is live in the same program and answers for the exit code, so the
case also fails if the module's meaning wins in the other direction.
```maxon
typealias Value = int(0 to 200)

typealias Bits = int(0 to u64.max)

type FullRangeInt
	export let value as Value

	static function create(value Value) returns FullRangeInt
		return Self{value: value}
	end 'create'
end 'FullRangeInt'

function main() returns ExitCode
	let p = FullRangeInt.create(11)
	let n = 48879 as Bits
	print("{n:x}")
	print("|{n:X}")
	print("|{n:o}")
	print("|{n:b}")
	print("|{n:06x}")
	print("|{n:d}")
	return p.value
end 'main'
```
```exitcode
11
```
```stdout
beef|BEEF|137357|1011111011101111|00beef|48879
```

<!-- test: stdlib-user-shadows.the-format-spec-path-control-under-an-uncontested-name -->
The control uses the same format strings and values with a record named `UserFullRangeInt`. Both programs
must print the same text.
```maxon
typealias Value = int(0 to 200)

typealias Bits = int(0 to u64.max)

type UserFullRangeInt
	export let value as Value

	static function create(value Value) returns UserFullRangeInt
		return Self{value: value}
	end 'create'
end 'UserFullRangeInt'

function main() returns ExitCode
	let p = UserFullRangeInt.create(11)
	let n = 48879 as Bits
	print("{n:x}")
	print("|{n:X}")
	print("|{n:o}")
	print("|{n:b}")
	print("|{n:06x}")
	print("|{n:d}")
	return p.value
end 'main'
```
```exitcode
11
```
```stdout
beef|BEEF|137357|1011111011101111|00beef|48879
```

<!-- test: stdlib-user-shadows.a-library-file-is-unaffected-by-an-authors-same-named-export -->
A user exports `Byte` over `float`. The bytes returned by `String.toByteArray` retain the built-in range
`int(0 to u8.max)`.
```maxon
// --- file: wide/wide.maxon
export typealias Byte = float(0.0 to 1.0)

export function half(b Byte) returns Byte
	return try (b / 2.0) as Byte otherwise panic("out of range")
end 'half'

// --- file: main.maxon
function main() returns ExitCode
	let bytes = "hi".toByteArray()
	let quarter = wide.half(0.5)
	return try ((try bytes.get(1) otherwise 0) + (1 if quarter < 0.5 else 0)) as ExitCode otherwise panic("the value is not an exit code")
end 'main'
```
```exitcode
106
```

<!-- test: stdlib-user-shadows.a-library-file-is-unaffected-by-an-authors-same-named-type -->
A program exports a record named `FilePath` in a separate module. `Directory.currentPath` still returns the
library's path type, and the program reaches its own record by its qualified name.
```maxon
// --- file: lib/path.maxon
export type FilePath
	export var tag as ExitCode

	export static function make() returns FilePath
		return FilePath{tag: 4}
	end 'make'
end 'FilePath'

// --- file: app/main.maxon
function main() returns ExitCode
	let child = (try Directory.currentPath() otherwise panic("no working directory")).join("alpha.txt")
	let name = child.filename()
	return try lib.FilePath.make().tag + (name.byteLength() as ExitCode) otherwise panic("out of range")
end 'main'
```
```exitcode
13
```

<!-- test: stdlib-user-shadows.an-authors-array-beside-an-extension-alias-leaves-the-librarys-alias-the-librarys -->
The program declares its own `Array` and a nested `SortComparator` in an extension. The library's sorting
methods keep the comparator declared on the library's `Array`.
```maxon
// --- file: arr.maxon
type Array
	var n as Digit

	static function create() returns Self
		return Self{n: 0}
	end 'create'
end 'Array'

typealias Digit = int(0 to 9)

// --- file: ext.maxon
extension Array
	typealias SortComparator = function(Digit, Digit) returns Ordering

	function ordered(cmp SortComparator) returns bool
		return cmp(self.n, self.n) == Ordering.equalTo
	end 'ordered'
end 'Array'

// --- file: main.maxon
function main() returns ExitCode
	if Array.create().ordered(function(a, b) gives a.compare(b)) 'ok'
		return 0
	end 'ok'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: stdlib-user-shadows.error.a-throw-mismatch-names-the-library-type-as-written -->
A diagnostic names a moved library type as the author writes it, `stdlib.ParseError`, never by the
`__ParseError` the shadow moved it to: `parse` throws the program's own `ParseError` where it declares the library's.
```maxon

enum ParseError implements Error
	bad
end 'ParseError'

function parse() returns ExitCode throws stdlib.ParseError
	throw ParseError.bad
end 'parse'

function check() throws ParseError
	throw ParseError.bad
end 'check'

function main() returns ExitCode
	try check() otherwise ignore
	return try parse() otherwise 1
end 'main'
```
```maxoncstderr
error E3059: specs/stdlib-user-shadows/stdlib-user-shadows.error.a-throw-mismatch-names-the-library-type-as-written.maxon:8:2: type mismatch: 'throw of 'ParseError' but the enclosing function throws 'stdlib.ParseError' — the caller decodes the error flag against 'stdlib.ParseError', so one enum's ordinals would be read as another's tags, and a payload-carrying union arriving where a scalar is expected leaks its box; throw a 'stdlib.ParseError' case, or declare 'throws ParseError''
```

<!-- test: stdlib-user-shadows.error.an-argument-at-the-moved-library-type-is-named-as-written -->
The same respelling in an argument mismatch: the parameter's type is quoted `stdlib.FileInfo` and the user's
own `FileInfo` bare. A message keeps an author-written `__Clock` as written — the respelling skips any mint
the reporting file's own tokens spell, which is why `error.the-mint-is-not-reachable-from-user-code` and
`error.a-user-reserved-function-beside-a-shadow` quote it.
```maxon

type FileInfo
	var size = 0 as Num

	static function make() returns Self
		return Self{}
	end 'make'
end 'FileInfo'

typealias Num = int(0 to 9)

function measure(info stdlib.FileInfo) returns Num
	return 1
end 'measure'

function main() returns ExitCode
	return measure(FileInfo.make())
end 'main'
```
```maxoncstderr
error E3005: specs/stdlib-user-shadows/stdlib-user-shadows.error.an-argument-at-the-moved-library-type-is-named-as-written.maxon:18:9: argument type mismatch for 'info': expected 'stdlib.FileInfo', got 'FileInfo'
```

<!-- test: stdlib-user-shadows.a-member-typealias-after-a-method-stays-a-member -->
The member typealias after a method is the type's `Holder.Range`, and the program's bare `Range` is still the library's.
```maxon
typealias Small = int(0 to 50)

type Holder
	let n as Small

	static function make() returns Holder
		return Holder{n: 3}
	end 'make'

	function held() returns Small
		return self.n
	end 'held'
	typealias Range = int(0 to 9)

	function widened() returns Range
		return try self.n as Holder.Range otherwise panic("out of range")
	end 'widened'
end 'Holder'

function main() returns ExitCode
	let span = Range.create(1, finish: 4)
	var total = 0 as ExitCode
	for v in span 'each'
		total = try total + (v as ExitCode) otherwise panic("out of range")
	end 'each'
	return try total + (Holder.make().widened() as ExitCode) + (Holder.make().held() as ExitCode) otherwise panic("out of range")
end 'main'
```
```exitcode
16
```

<!-- test: stdlib-user-shadows.a-moved-library-frame-is-named-as-written-in-a-backtrace -->
A backtrace through a method of a library type the program shadows names the library's function by its module, so that it is
not taken for one of the program's own `Range`, on every lane.
```maxon
type Range
	let n as ExitCode

	static function make() returns Range
		return Range{n: 1}
	end 'make'

	function value() returns ExitCode
		return self.n
	end 'value'
end 'Range'

typealias Small = int(0 to 100)

function main() returns ExitCode
	let bound = stdlib.Range.create(1, finish: 4)
	let doubled = bound.map(function(x) gives try (x * 1000) as Small otherwise panic("does not fit"))
	return try Range.make().value() + doubled.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```
```stderr
panic at stdlib-user-shadows.a-moved-library-frame-is-named-as-written-in-a-backtrace.test:18: does not fit
Stack trace:
  in export::main$fn0
  in stdlib.core::extension stdlib.core::Iterable.map[stdlib.collections.range::Range, RangeBound=int(-9223372036854775808 to 9223372036854775807), stdlib.collections.range::RangeIterator]
  in export::main
```

<!-- test: stdlib-user-shadows.error.a-type-the-library-keeps-private-is-unknown-bare -->
The unmarked `ParentComponentRule` enum in the file path module is invisible to a program. Its bare name is
an unknown type.
```maxon
function bare(r ParentComponentRule) returns ExitCode
	return 1
end 'bare'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3011: specs/stdlib-user-shadows/stdlib-user-shadows.error.a-type-the-library-keeps-private-is-unknown-bare.maxon:2:17: Unknown type 'ParentComponentRule'
```

<!-- test: stdlib-user-shadows.error.a-type-the-library-keeps-private-is-unknown-qualified -->
Written with `stdlib`, the same name is one the library does not declare.
```maxon
function qualified(r stdlib.ParentComponentRule) returns ExitCode
	return 2
end 'qualified'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2073: specs/stdlib-user-shadows/stdlib-user-shadows.error.a-type-the-library-keeps-private-is-unknown-qualified.maxon:2:22: module <stdlib> declares no 'ParentComponentRule'
```

<!-- test: stdlib-user-shadows.a-method-outranks-a-library-function-the-program-cannot-see -->
`stdlib/system/process/InterruptWatch.maxon` declares a function `maskOf` with no visibility mark, and the program reaches its
module through `ProcessPriority`. A declaration the program cannot see is never a candidate for a bare name, so the bare call
`maskOf(4)` inside the extension names the method of the enclosing type, as it would if the library had no such function.
```maxon
type Gen
	var n as Count

	static function make() returns Gen
		return Gen{n: 3}
	end 'make'
end 'Gen'

extension Gen
	function maskOf(k Count) returns Count
		return n or k
	end 'maskOf'

	function twice() returns Count
		return maskOf(4)
	end 'twice'
end 'Gen'

function main() returns ExitCode
	let g = Gen.make()
	let level = ProcessPriority.normal
	print("{g.twice()} {level.ordinal}\n")
	return 0
end 'main'
```
```stdout
7 2
```
```exitcode
0
```

<!-- test: stdlib-user-shadows.error.a-bare-call-only-a-hidden-library-function-has-is-unknown -->
Where nothing the program sees has the name, the bare call is a call of an undefined function, whether or not the program
reaches the module that declares the hidden one.
```maxon
function main() returns ExitCode
	let level = ProcessPriority.normal
	let mask = maskOf(level)
	print("{mask}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3004: specs/stdlib-user-shadows/stdlib-user-shadows.error.a-bare-call-only-a-hidden-library-function-has-is-unknown.maxon:4:13: call to undefined function 'maskOf'
```

<!-- test: stdlib-user-shadows.error.a-bare-call-in-a-method-only-a-hidden-library-function-has-is-unknown -->
Inside a type's method the bare call is the type's method first; where the type has none of that name and nothing else the
program sees has it, the call is a call of an undefined function, as it is outside a type.
```maxon
type Gen
	var n as Count

	function twice() returns Count
		return maskOf(n)
	end 'twice'

	static function make() returns Gen
		return Gen{n: 3}
	end 'make'
end 'Gen'

function main() returns ExitCode
	let g = Gen.make()
	print("{g.twice()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3004: specs/stdlib-user-shadows/stdlib-user-shadows.error.a-bare-call-in-a-method-only-a-hidden-library-function-has-is-unknown.maxon:6:10: call to undefined function 'maskOf'
```

<!-- test: stdlib-user-shadows.an-extension-method-beside-a-library-one-the-program-cannot-see-is-not-ambiguous -->
`stdlib/text/characterset/CharacterSet.maxon` extends `String` with a method `trimBounds` it keeps short of public, and the
program reaches its module through `CharacterSet`. A method the program cannot see is never a candidate, so the program's own
extension method of that name is the one its call names, not one of two.
```maxon
extension String
	function trimBounds() returns Count
		return 7
	end 'trimBounds'
end 'String'

function main() returns ExitCode
	let trimmed = " ab ".trim(CharacterSet.whitespaces)
	print("{trimmed} {"xyz".trimBounds()}\n")
	return 0
end 'main'
```
```stdout
ab 7
```
```exitcode
0
```

<!-- test: stdlib-user-shadows.another-files-private-function-leaves-the-library-one-visible -->
A declaration a file cannot see never counts: `a/`'s unmarked `round` answers its own call, and `b/`'s bare `round` is the library's.
```maxon
// --- file: a/a.maxon
typealias Real = float(f64.min to f64.max)

function round(x Real) returns Real
	return x
end 'round'

export function runA()
	print("a {round(2.5)}\n")
end 'runA'

// --- file: b/b.maxon
export function runB()
	let x = 3.7
	print("b {try trunc(round(x)) otherwise panic("out of range")}\n")
end 'runB'

// --- file: main.maxon
function main() returns ExitCode
	a.runA()
	b.runB()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a 2.5
b 4
```

<!-- test: stdlib-user-shadows.two-files-private-functions-each-shadow-the-library-one-for-their-own-file -->
Each directory's unmarked `round` answers its own file's calls, and the root file, which sees neither, calls the library's.
```maxon
// --- file: a/a.maxon
typealias Real = float(f64.min to f64.max)

function round(x Real) returns Real
	return x
end 'round'

export function runA()
	print("a {round(2.5)}\n")
end 'runA'

// --- file: b/b.maxon
typealias Real = float(f64.min to f64.max)

function round(x Real) returns Real
	return x + 1.0
end 'round'

export function runB()
	print("b {round(2.5)}\n")
end 'runB'

// --- file: main.maxon
function main() returns ExitCode
	a.runA()
	b.runB()
	print("main {try trunc(round(3.7)) otherwise panic("out of range")}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a 2.5
b 3.5
main 4
```

<!-- test: stdlib-user-shadows.a-cast-of-a-library-float-alias-to-the-programs-own-alias-of-that-name-is-not-unneeded -->
`Math.pow` answers the library's `FullRangeFloat`, and this file's `FullRangeFloat` is a different declaration of that name, so the cast between them is a conversion rather than an unneeded cast.
```maxon
typealias FullRangeFloat = float(f64.min to f64.max)

function half(x FullRangeFloat) returns FullRangeFloat
	return x / 2.0
end 'half'

function main() returns ExitCode
	let cube = Math.pow(2.0, exponent: 3.0) as FullRangeFloat
	print("{half(cube)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4.0
```

<!-- test: stdlib-user-shadows.a-masked-count-cast-to-the-programs-own-count-is-not-unneeded -->
A masked `count()` keeps the library's `Count`, and this file's `Count` is a different declaration of that name, so the cast between them is a conversion rather than an unneeded cast.
```maxon
typealias Count = int(0 to u64.max)

function main() returns ExitCode
	let xs = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]
	let low = (xs.count() and 7) as Count
	print("{low}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
```

<!-- test: stdlib-user-shadows.arithmetic-between-the-librarys-real-and-the-programs-own-real-is-refused -->
`Math.pow` answers the library's `FullRangeFloat` and `mine` is this file's `FullRangeFloat`. They share a spelling and a range but are two declarations, so `+` refuses the pair, quoting the library's as `stdlib.FullRangeFloat`.
```maxon
typealias FullRangeFloat = float(f64.min to f64.max)

function main() returns ExitCode
	let mine = 2.0 as FullRangeFloat
	let sum = Math.pow(2.0, exponent: 3.0) + mine
	print("{sum}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:6:41: operator '+' requires both operands to be the same type: 'stdlib.FullRangeFloat' and 'FullRangeFloat' are different typealiases — cast one side with 'as'
```

<!-- test: stdlib-user-shadows.a-librarys-count-and-the-programs-own-count-do-not-mix -->
`count()` answers the library's `Count` and `mine` is this file's `Count`, declared with the same range, so `+` refuses the pair.
```maxon
typealias Count = int(0 to u64.max)

function main() returns ExitCode
	let xs = [1, 2, 3]
	let mine = 3 as Count
	let total = xs.count() + mine
	print("{total}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/stdlib-user-shadows/stdlib-user-shadows.a-librarys-count-and-the-programs-own-count-do-not-mix.maxon:7:25: operator '+' requires both operands to be the same type: 'stdlib.Count' and 'Count' are different typealiases — cast one side with 'as'
```

<!-- test: stdlib-user-shadows.an-async-spawn-reaches-a-shadowed-library-type-by-its-qualified-name -->
A program that declares its own `Range` spawns a static of the library's `Range` by writing `stdlib.Range`,
the same spelling the synchronous call accepts.
```maxon
type Range
	export var y as Count

	static function make() returns Range
		return Range{y: 1}
	end 'make'
end 'Range'

function main() returns ExitCode
	let bound = await async stdlib.Range.create(1, finish: 4)
	let doubled = bound.map(function(x) gives try x * 2 otherwise panic("out of range"))
	let own = Range.make()
	return 0 if doubled.count() > 0 and own.y == 1 else 1
end 'main'
```
```exitcode
0
```

<!-- test: stdlib-user-shadows.a-spawn-reaches-a-shadowed-library-type-by-its-qualified-name -->
A program that declares its own `RunEnd` spawns the library's `RunEnd` as a service by writing
`stdlib.RunEnd`, the spelling a direct call and an `async` spawn accept.
```maxon
public service RunEnd has stopPolicy Drain
	export var y as Count
end 'RunEnd'

function main() returns ExitCode
	let h = spawn stdlib.RunEnd.create()
	h.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: stdlib-user-shadows.error.a-missing-method-on-a-shadowed-library-type-is-named-as-written -->
A method the library's `Range` does not declare, called on a value of it in a program that shadows
`Range`, is refused as a missing method of `stdlib.Range`, as it would be of an unshadowed type.
```maxon
type Range
	export var y as Count
end 'Range'

function main() returns ExitCode
	let bound = stdlib.Range.create(1, finish: 4)
	return bound.count() as ExitCode
end 'main'
```
```maxoncstderr
error E4006: specs/stdlib-user-shadows/stdlib-user-shadows.error.a-missing-method-on-a-shadowed-library-type-is-named-as-written.maxon:8:15: Type 'Range' has no method named 'count'
```

<!-- test: stdlib-user-shadows.error.a-missing-static-on-a-shadowed-library-type-is-named-as-written -->
A static the library's `Range` does not declare, called through `stdlib.Range` in a program that shadows
`Range`, is refused as a missing member of `stdlib.Range`.
```maxon
type Range
	export var y as Count
end 'Range'

function main() returns ExitCode
	return stdlib.Range.nosuch() as ExitCode
end 'main'
```
```maxoncstderr
error E4006: <fragment>:7:22: Type 'stdlib.Range' has no method named 'nosuch'
```

<!-- test: stdlib-user-shadows.error.a-missing-static-spawned-async-on-a-shadowed-library-type-is-named-as-written -->
The same missing static, spawned with `async`, is refused the same way.
```maxon
type Range
	export var y as Count
end 'Range'

function main() returns ExitCode
	let n = await async stdlib.Range.nosuch()
	return n as ExitCode
end 'main'
```
```maxoncstderr
error E4006: <fragment>:7:35: Type 'stdlib.Range' has no method named 'nosuch'
```

<!-- test: stdlib-user-shadows.a-library-file-names-a-library-type-by-its-qualified-name -->
A library file reaches another library type through `stdlib.Range`, the spelling an author file writes, and
the call resolves to the library's `Range` exactly as the bare name would.
```maxon
// --- stdlib-overlay: text/json/utf8.maxon
public function overlayProbe() returns Count
	let bound = stdlib.Range.create(1, finish: 4)
	return bound.map(function(x) gives try x * 2 otherwise panic("out of range")).count()
end 'overlayProbe'
// --- file: main.maxon
function main() returns ExitCode
	return try overlayProbe() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

<!-- test: stdlib-user-shadows.an-author-file-names-a-library-type-by-its-qualified-name -->
With no author declaration of `Range`, `stdlib.Range` in an author file is the library's `Range`, exactly
as the bare name would be.
```maxon
function main() returns ExitCode
	let bound = stdlib.Range.create(1, finish: 4)
	return try bound.map(function(x) gives try x * 2 otherwise panic("out of range")).count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

<!-- test: stdlib-user-shadows.a-library-file-names-a-shadowed-library-alias-by-its-qualified-name -->
A library file names the library's `Count` alias as `stdlib.Count` in a signature, and the program's own `Count`
type leaves that signature the library's: the program's literal argument reaches it and its answer casts back.
```maxon
// --- stdlib-overlay: core/Interfaces.maxon
public function overlayCount(n stdlib.Count) returns stdlib.Count
	return n
end 'overlayCount'
// --- file: main.maxon
type Count
	let y as ExitCode

	static function make() returns Count
		return Count{y: 0}
	end 'make'

	function offset() returns ExitCode
		return self.y
	end 'offset'
end 'Count'

function main() returns ExitCode
	return try (overlayCount(3) as ExitCode) + Count.make().offset() otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: stdlib-user-shadows.error.a-result-declared-as-the-librarys-count-does-not-land-in-the-programs-own-count -->
A function in a file that declares its own `Count` returns `stdlib.Count`. Its result is the library's `Count`,
so assigning it to a variable of the file's own `Count` needs a cast.
```maxon
typealias Count = int(0 to 3)

function sizeOf(words StringArray) returns stdlib.Count
	return words.count()
end 'sizeOf'

function main() returns ExitCode
	let words = "a b c d e f g".split(" ")
	var mine = 0 as Count
	mine = sizeOf(words)
	return mine as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/stdlib-user-shadows/stdlib-user-shadows.error.a-result-declared-as-the-librarys-count-does-not-land-in-the-programs-own-count.maxon:11:2: cannot assign a value of type 'stdlib.Count' to variable 'mine', which holds 'Count'
```

<!-- test: stdlib-user-shadows.a-generic-function-binds-the-librarys-byte-in-a-file-declaring-its-own -->
A generic function in a file that declares its own `Byte` is called with a byte read from a string. Its type
parameter binds the library's `Byte`, so the result goes where `stdlib.Byte` is declared, and a call with the
file's own `Byte` binds that one and keeps a value past the library's range.
```maxon
typealias Byte = int(0 to 60000)

function pick(value T) uses T returns T where T implements Copyable
	return value.clone()
end 'pick'

function same(left stdlib.Byte, right stdlib.Byte) returns bool
	return left == right
end 'same'

function main() returns ExitCode
	let bytes = "AB".toByteArray()
	let first = try bytes.get(0) otherwise 0
	let mine = 50000 as Byte
	print("{same(pick(first), right: first)} {pick(mine)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true 50000
```

<!-- test: stdlib-user-shadows.a-field-declared-as-the-librarys-byte-keeps-the-librarys-range -->
A field declared `stdlib.Byte` in a file whose own `Byte` is wider holds the library's `Byte`: the field of the
file's own `Byte` takes a value past 255, and a value past 255 stored into the other does not fit, so
the guarded store takes its `otherwise`.
```maxon
typealias Byte = int(0 to 60000)

typealias Tally = int(0 to 100000)

type Cell
	export var tiny as stdlib.Byte
	export var mine as Byte

	static function create(tiny stdlib.Byte, mine Byte) returns Cell
		return Cell{tiny: tiny, mine: mine}
	end 'create'
end 'Cell'

function main() returns ExitCode
	let bytes = "AB".toByteArray()
	let first = try bytes.get(0) otherwise 0
	var cell = Cell.create(first, mine: 9)
	cell.mine = try cell.mine + 300 otherwise panic("does not fit Byte")
	cell.tiny = try (cell.tiny as Tally + 130) as stdlib.Byte otherwise panic("does not fit stdlib.Byte")
	print("{cell.mine}\n")
	cell.tiny = try cell.tiny + 100 otherwise 'wide'
		print("does not fit stdlib.Byte\n")
		return 0
	end 'wide'
	return 1
end 'main'
```
```exitcode
0
```
```stdout
309
does not fit stdlib.Byte
```

<!-- test: stdlib-user-shadows.a-library-method-calls-the-librarys-function-past-an-authors-extension-method-of-that-name -->
A program extends `String` with a method named `scanIsAscii`, the name of a free function the library's `isAscii` calls bare.
A library file never sees an author's declaration, so `isAscii` still calls the library's function and answers for each
string, and the program's own method answers its own value.
```maxon
typealias Tally = int(0 to 1000)

extension String
	function scanIsAscii() returns Tally
		return 7
	end 'scanIsAscii'
end 'String'

function main() returns ExitCode
	let plain = "abc"
	let broken = "a\rb"
	let accented = "né"
	print("{plain.isAscii()} {broken.isAscii()} {accented.isAscii()} {plain.scanIsAscii()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true true false 7
```

<!-- test: stdlib-user-shadows.a-library-method-keeps-the-librarys-answer-past-an-authors-extension-method-of-the-same-signature -->
A program extends `String` with a method named `needleOccursIn` that takes what the library's free function of that
name takes and answers otherwise. `contains` calls that function bare and keeps the library's answer; the program's
method answers its own when the program calls it.
```maxon
extension String
	public function needleOccursIn(haystack String, len BytePos, needle String) returns bool
		return len > haystack.byteLength() + needle.byteLength()
	end 'needleOccursIn'
end 'String'

function main() returns ExitCode
	let word = "abc"
	print("{word.contains("b")} {word.contains("z")} {word.needleOccursIn(word, len: 3, needle: "b")}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true false false
```

<!-- test: stdlib-user-shadows.a-library-static-calls-the-librarys-function-past-an-authors-static-extension-method-of-that-name -->
A program extends `CivilDate` with a static method named `daysInMonth`, the name of a free function the library's
`CivilDate.create` calls bare. `create` still asks the library's function, so it accepts February 29 in a leap year
and refuses it in a common one, and the program's own static answers its own value.
```maxon
typealias Tally = int(0 to 1000)

extension CivilDate
	static function daysInMonth(year CivilYear, month CivilMonth) returns Tally
		return 31 if year > 0 and month > 0 else 30
	end 'daysInMonth'
end 'CivilDate'

function leapDayOf(year CivilYear) returns String
	let made = try CivilDate.create(year, month: 2, day: 29) otherwise return "refused"
	return "day {made.day}"
end 'leapDayOf'

function main() returns ExitCode
	let made = try CivilDate.create(2024, month: 1, day: 31) otherwise return 1
	print("{leapDayOf(2024)}, {leapDayOf(2023)}, {CivilDate.daysInMonth(2023, month: 2)}, {made.month}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
day 29, refused, 31, 1
```

<!-- test: stdlib-user-shadows.a-library-method-keeps-the-librarys-answer-past-an-authors-static-extension-method-of-the-same-signature -->
A program extends `String` with a static method named `hashString` that takes what the library's free function of
that name takes and answers otherwise. `hash()` calls that function bare and keeps the library's answer, which tells two
strings apart; the program's static answers its own when the program calls it.
```maxon
extension String
	public static function hashString(text String) returns HashValue
		return 99 if text.isEmpty() else 98
	end 'hashString'
end 'String'

function main() returns ExitCode
	let word = "abc"
	print("{word.hash() == "abc".hash()} {word.hash() == "abd".hash()} {String.hashString("q")}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true false 98
```

<!-- test: stdlib-user-shadows.a-library-extension-reads-the-librarys-alias-past-an-authors-member-alias-of-that-name -->
A program extends `Array` with a member typealias named `ElementIndex`, the name of an alias the library's own `Array`
extensions spell bare. A library file never sees an author's declaration, so the library's sort keeps indexing with
the library's `ElementIndex` and sorts an array longer than the program's alias could index.
```maxon
typealias Tally = int(0 to 1000)

typealias TallyArray = Array with Tally

extension Array
	public typealias ElementIndex = int(0 to 5)
end 'Array'

function main() returns ExitCode
	var items = TallyArray from [3, 1, 2, 9, 4, 7, 5, 8, 6, 0, 11, 15, 12, 14, 13, 10]
	items.sort()
	let first = try items.get(0) otherwise 99
	let last = try items.get(15) otherwise 99
	print("{first} {last}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0 15
```

<!-- test: stdlib-user-shadows.error.a-hash-on-a-library-enum-is-a-member-the-compiler-supplies -->
A program extends the library enum `ParseError` with a `hash` method of its own. The compiler supplies `hash` to every
payload-free enum, and a layer above the one that declares the enum may not declare a member the compiler supplies to
it, so the declaration is refused at its name.
```maxon
extension ParseError
	function hash() returns HashValue
		return 777
	end 'hash'
end 'ParseError'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3006: specs/stdlib-user-shadows/stdlib-user-shadows.error.a-hash-on-a-library-enum-is-a-member-the-compiler-supplies.maxon:3:11: Duplicate method 'hash': `ParseError.hash` is already a built-in method; give the method a name of its own
```

<!-- test: stdlib-user-shadows.error.a-mismatched-hash-on-a-library-enum-is-the-same-refusal-not-e3130 -->
The refusal does not depend on the member's signature: a `hash` that returns a `String` is refused for being a member
the compiler supplies, not for failing the requirement the enum's own layer would be held to.
```maxon
extension ParseError
	function hash() returns String
		return "x"
	end 'hash'
end 'ParseError'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3006: specs/stdlib-user-shadows/stdlib-user-shadows.error.a-mismatched-hash-on-a-library-enum-is-the-same-refusal-not-e3130.maxon:3:11: Duplicate method 'hash': `ParseError.hash` is already a built-in method; give the method a name of its own
```

<!-- test: stdlib-user-shadows.error.a-clone-on-a-library-struct-is-a-member-the-compiler-supplies -->
The compiler supplies `clone` to every struct, so an extension that makes the library struct `CivilDate` `Cloneable`
by declaring `clone` is refused at the method's name.
```maxon
extension CivilDate implements Cloneable
	function clone() returns CivilDate
		return self
	end 'clone'
end 'CivilDate'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3006: specs/stdlib-user-shadows/stdlib-user-shadows.error.a-clone-on-a-library-struct-is-a-member-the-compiler-supplies.maxon:3:11: 'clone' is built in for every type; name the method something else
```

<!-- test: stdlib-user-shadows.an-enum-the-program-declares-may-declare-its-own-hash -->
The refusal is about a layer above the type's own: an enum the program declares may declare `hash` itself, and its direct
call and its use as a `Map` key both read that method.
```maxon
enum Color
	red
	green
end 'Color'

extension Color
	function hash() returns HashValue
		return 5
	end 'hash'
end 'Color'

typealias SeenColors = Map with (Color, HashValue)

function main() returns ExitCode
	var seen = SeenColors.create()
	seen.upsert(Color.green, value: 7)
	let found = try seen.get(Color.green) otherwise 0
	print("{Color.green.hash()} {found}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5 7
```

<!-- test: stdlib-user-shadows.error.an-interface-extension-may-not-declare-the-clone-the-compiler-supplies -->
`clone` is built in for every type, so the program's `extension Iterable` may not declare one: the compiler
supplies it to the library type `ByteView` and to the program's own `Bag` alike, and the extension is refused where it
declares the member.
```maxon
type Bag implements Iterable with (RangeBound, RangeIterator)
	let finish as RangeBound

	static function create(finish RangeBound) returns Self
		return Self{finish: finish}
	end 'create'

	function createIterator() returns RangeIterator throws IterationError
		return try RangeIterator.create(1, last: self.finish)
	end 'createIterator'
end 'Bag'

extension Iterable
	function clone() returns Self
		return self
	end 'clone'
end 'Iterable'

function main() returns ExitCode
	_ = Bag.create(3).clone()
	return 0
end 'main'
```
```maxoncstderr
error E3006: <fragment>:15:11: 'clone' is built in for every type; name the method something else
```

<!-- test: stdlib-user-shadows.error.an-enums-own-mismatched-hash-is-e3130 -->
A layer is held to the requirement for the member of a type it declares itself: an enum the program declares, with a
`hash` that does not return `HashValue`, is the requirement's own diagnostic rather than the refusal a layer above the
enum's gets.
```maxon
enum Color
	red
	green
end 'Color'

extension Color
	function hash() returns String
		return "x"
	end 'hash'
end 'Color'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3130: <fragment>:8:11: `enum Color` conforms to 'Hashable' automatically — an enum without associated values is `Hashable` and `Equatable` with no `implements` clause — and its 'hash' is declared hash() returns String, which does not implement hash() returns HashValue. That member is what a `Map`/`Set` keyed by 'Color' hashes and compares through, so it must implement the requirement; rename it if it means something else
```
