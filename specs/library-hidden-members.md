---
feature: library-hidden-members
status: stable
keywords: [visibility, stdlib, extension, method, lookup, conformance]
category: language
---

# A member the library hides leaves its name free

## Documentation

A member of a library type that a program cannot name does not exist for the program (`library-hidden-names.md`), so its name
is free there. In an extension of the type, a bare name that only such a member has is the program's own function, `let` or
type of that name. An extension may give the type a member of the name: a method, a static function, a static `let` or a
typealias. A method of the name that an extension of an interface adds is found on a value of the type.

The library goes on using its own member, whatever the program declares: in its calls, in the conformances it declares and
what is dispatched through them, in interpolation and in `==`. A conformance that the program declares is met by what the
program sees, so a hidden method of the library meets none of its requirements.

## Tests

<!-- test: a-bare-call-in-an-extension-is-the-programs-function -->
`StreamReader` has a method `fill` of its own, which refills its backlog as `readLine` runs.
```maxon
type Script implements ByteSource
	var left as Count

	static function make() returns Script
		return Script{left: 2}
	end 'make'

	function readSome(mutates self, most ReadCapacity) returns ByteArray throws StreamError
		if left == 0 or most < 9 then return ByteArray.create(0)
		left = left - 1
		return "one line\n".toByteArray()
	end 'readSome'
end 'Script'

typealias Reader = StreamReader with Script

function fill() returns String
	return "the program's fill"
end 'fill'

extension StreamReader
	function refill() returns String
		return fill()
	end 'refill'
end 'StreamReader'

function main() returns ExitCode
	var reader = Reader.over(Script.make())
	print("{reader.refill()}\n")
	let read = try reader.readLine() otherwise return 2
	match read 'read'
		line(text) then print("{text}\n")
		ended then return 3
	end 'read'
	print("{reader.refill()}\n")
	return 0
end 'main'
```
```stdout
the program's fill
one line
the program's fill
```

<!-- test: a-method-an-extension-of-an-interface-adds-is-found-on-the-type -->
```maxon
type Script implements ByteSource
	var left as Count

	static function make() returns Script
		return Script{left: 1}
	end 'make'

	function readSome(mutates self, most ReadCapacity) returns ByteArray throws StreamError
		if left == 0 or most < 9 then return ByteArray.create(0)
		left = left - 1
		return "one line\n".toByteArray()
	end 'readSome'
end 'Script'

typealias Reader = StreamReader with Script

interface Named
	function title() returns String
end 'Named'

extension Named
	function fill() returns String
		return "filled {title()}"
	end 'fill'
end 'Named'

extension StreamReader implements Named
	function title() returns String
		return "a reader"
	end 'title'
end 'StreamReader'

function describe(named Named) returns String
	return named.fill()
end 'describe'

function main() returns ExitCode
	var reader = Reader.over(Script.make())
	print("{reader.fill()}\n")
	print("{reader.unreadBytes()}\n")
	let read = try reader.readLine() otherwise return 2
	match read 'read'
		line(text) then print("{text}\n")
		ended then return 3
	end 'read'
	print("{describe(reader)}\n")
	return 0
end 'main'
```
```stdout
filled a reader
0
one line
filled a reader
```

<!-- test: a-method-an-extension-adds-under-the-name-is-the-programs -->
```maxon
type Script implements ByteSource
	var left as Count

	static function make() returns Script
		return Script{left: 1}
	end 'make'

	function readSome(mutates self, most ReadCapacity) returns ByteArray throws StreamError
		if left == 0 or most < 9 then return ByteArray.create(0)
		left = left - 1
		return "one line\n".toByteArray()
	end 'readSome'
end 'Script'

typealias Reader = StreamReader with Script

extension StreamReader
	function fill() returns String
		return "the program's fill"
	end 'fill'

	function refill() returns String
		return "{fill()}, {self.fill()}"
	end 'refill'
end 'StreamReader'

function main() returns ExitCode
	var reader = Reader.over(Script.make())
	print("{reader.fill()}\n{reader.refill()}\n")
	let read = try reader.readLine() otherwise return 2
	match read 'read'
		line(text) then print("{text}\n")
		ended then return 3
	end 'read'
	return 0
end 'main'
```
```stdout
the program's fill
the program's fill, the program's fill
one line
```

<!-- test: a-bare-name-in-an-extension-is-the-programs-let -->
`Map` keeps a field `globalDepth`, by which it finds the table of a key.
```maxon
typealias Index = Map with (Count, Count)

let globalDepth = 42 as Count

extension Map
	function depth() returns Count
		return globalDepth
	end 'depth'

	function doubled() returns Count
		let globalDepth = 84 as Count
		return globalDepth
	end 'doubled'

	function deferred() returns Count
		let read = function() gives globalDepth
		return read()
	end 'deferred'
end 'Map'

function main() returns ExitCode
	var index = Index.create()
	for i in 0 upto 500 'fill'
		try index.insert(i, value: i) otherwise return 3
	end 'fill'
	let last = try index.get(499) otherwise return 2
	print("{index.depth()} {index.doubled()} {index.deferred()} {index.count()} {last}\n")
	return 0
end 'main'
```
```stdout
42 84 42 500 499
```

<!-- test: a-method-named-as-a-hidden-field-is-called-bare-and-on-a-value -->
```maxon
typealias Index = Map with (Count, Count)

extension Map
	function globalDepth() returns Count
		return 42
	end 'globalDepth'

	function depth() returns Count
		return try globalDepth() + self.globalDepth() otherwise 0 as Count
	end 'depth'
end 'Map'

function main() returns ExitCode
	var index = Index.create()
	for i in 0 upto 500 'fill'
		try index.insert(i, value: i) otherwise return 3
	end 'fill'
	let last = try index.get(499) otherwise return 2
	print("{index.globalDepth()} {index.depth()} {last}\n")
	return 0
end 'main'
```
```stdout
42 84 499
```

<!-- test: a-static-function-named-as-a-hidden-static-is-called -->
`Expect` writes its static `failureMarker` before each report of a check that fails.
```maxon
extension Expect
	static function failureMarker() returns String
		return "the program's marker"
	end 'failureMarker'

	static function marker() returns String
		return "{failureMarker()}, {Self.failureMarker()}"
	end 'marker'
end 'Expect'

function main() returns ExitCode
	print("{Expect.failureMarker()}\n{Expect.marker()}\n{stdlib.Expect.failureMarker()}\n")
	return 0
end 'main'
```
```stdout
the program's marker
the program's marker, the program's marker
the program's marker
```

<!-- test: every-kind-of-member-is-the-programs-in-the-program-and-the-librarys-in-the-library -->
```maxon
// --- stdlib-overlay: core/StringHash.maxon
public interface OverlayFills
	function fill() returns String
end 'OverlayFills'

public type OverlayTank implements OverlayFills
	typealias Slots = Array with Count

	static let mark = "library mark"
	static let count = 1

	var level as Count

	public static function make() returns OverlayTank
		return OverlayTank{level: 7}
	end 'make'

	function fill() returns String
		return "library fill"
	end 'fill'

	function toString() returns String
		return "library text"
	end 'toString'

	function equals(other OverlayTank) returns bool
		return level == other.level
	end 'equals'

	static function label() returns String
		return "library label"
	end 'label'

	public function report() returns String
		var slots = Slots.create(0)
		slots.push(3)
		let same = self == OverlayTank.make()
		return "{fill()}, {self.fill()}, {label()}, {OverlayTank.label()}, {mark}, {self}, {level}, {slots.count()}, {same}"
	end 'report'
end 'OverlayTank'

public function overlayFilled(tank OverlayFills) returns String
	return tank.fill()
end 'overlayFilled'

public function overlayFilledAs(tank T) uses T returns String where T implements OverlayFills
	return tank.fill()
end 'overlayFilledAs'
// --- file: main.maxon
typealias Tanks = Array with OverlayTank

extension OverlayTank
	typealias Slots = Array with String

	static let mark = "program mark"

	function fill() returns String
		return "program fill"
	end 'fill'

	function toString() returns String
		return "program text"
	end 'toString'

	function equals(other OverlayTank) returns bool
		return level() != other.level()
	end 'equals'

	function level() returns String
		return "program level"
	end 'level'

	static function label() returns String
		return "program label"
	end 'label'

	function told() returns String
		var slots = Slots.create(0)
		slots.push("a")
		let first = slots.first()
		let same = self == OverlayTank.make()
		return "{fill()}, {self.fill()}, {label()}, {OverlayTank.label()}, {mark}, {self}, {level()}, {first}, {same}"
	end 'told'
end 'OverlayTank'

function main() returns ExitCode
	let tank = OverlayTank.make()
	print("{tank.told()}\n{tank.report()}\n")
	print("{overlayFilled(tank)}, {overlayFilledAs(tank)}, {OverlayTank.mark}, {tank}\n")
	let boxed = tank as OverlayFills
	print("{boxed.fill()}\n")
	return 0
end 'main'
```
```stdout
program fill, program fill, program label, program label, program mark, program text, program level, a, false
library fill, library fill, library label, library label, library mark, library text, 7, 1, true
library fill, library fill, program mark, program text
library fill
```

<!-- test: a-conformance-the-program-declares-runs-the-programs-method -->
```maxon
// --- stdlib-overlay: core/StringHash.maxon
public interface OverlayPours
	function pour() returns String
end 'OverlayPours'

public type OverlayJug
	var level as Count

	public static function make() returns OverlayJug
		return OverlayJug{level: 7}
	end 'make'

	function pour() returns String
		return "library pour"
	end 'pour'

	public function report() returns String
		return pour()
	end 'report'
end 'OverlayJug'

public function overlayPoured(jug T) uses T returns String where T implements OverlayPours
	return jug.pour()
end 'overlayPoured'
// --- file: main.maxon
extension OverlayJug implements OverlayPours
	function pour() returns String
		return "program pour"
	end 'pour'
end 'OverlayJug'

function main() returns ExitCode
	let jug = OverlayJug.make()
	print("{overlayPoured(jug)}, {jug.pour()}, {jug.report()}\n")
	return 0
end 'main'
```
```stdout
program pour, program pour, library pour
```

<!-- test: error.a-hidden-method-meets-no-requirement-of-a-conformance-the-program-declares -->
```maxon
// --- stdlib-overlay: core/StringHash.maxon
public type OverlayJug
	var level as Count

	public static function make() returns OverlayJug
		return OverlayJug{level: 7}
	end 'make'

	function pour() returns String
		return "library pour"
	end 'pour'
end 'OverlayJug'
// --- file: main.maxon
interface Pours
	function pour() returns String
end 'Pours'

extension OverlayJug implements Pours
end 'OverlayJug'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/library-hidden-members/error.a-hidden-method-meets-no-requirement-of-a-conformance-the-program-declares.maxon:19:11: Partial interface implementation: type 'OverlayJug' is missing 1 method(s):
  - pour() returns String: 'OverlayJug' has a method 'pour' which its module does not export, and the extension can declare its own
```

<!-- test: a-method-written-in-the-extension-meets-the-requirement-a-hidden-method-does-not -->
```maxon
// --- stdlib-overlay: core/StringHash.maxon
public type OverlayJug
	var level as Count

	public static function make() returns OverlayJug
		return OverlayJug{level: 7}
	end 'make'

	function pour() returns String
		return "library pour"
	end 'pour'
end 'OverlayJug'
// --- file: main.maxon
interface Pours
	function pour() returns String
end 'Pours'

extension OverlayJug implements Pours
	function pour() returns String
		return "the program's pour"
	end 'pour'
end 'OverlayJug'

function poured(jug T) uses T returns String where T implements Pours
	return jug.pour()
end 'poured'

function main() returns ExitCode
	print("{poured(OverlayJug.make())}\n")
	return 0
end 'main'
```
```stdout
the program's pour
```

<!-- test: error.of-several-missing-methods-those-that-the-type-hides-say-so -->
A method that the type's declaration, an extension of the type or an extension of an interface it implements keeps from the
program says so. One that nothing declares does not.
```maxon
// --- stdlib-overlay: core/StringHash.maxon
public interface OverlayHolds
	function level() returns Count
end 'OverlayHolds'

public extension OverlayHolds
	function sip() returns String
		return "library sip"
	end 'sip'
end 'OverlayHolds'

public type OverlayJug implements OverlayHolds
	var held as Count

	public static function make() returns OverlayJug
		return OverlayJug{held: 7}
	end 'make'

	public function level() returns Count
		return held
	end 'level'

	function pour() returns String
		return "library pour"
	end 'pour'
end 'OverlayJug'

extension OverlayJug
	function stir() returns String
		return "library stir"
	end 'stir'
end 'OverlayJug'
// --- file: main.maxon
interface Serves
	function drain() returns String
	function pour() returns String
	function stir() returns String
	function sip() returns String
	function level() returns Count
end 'Serves'

extension OverlayJug implements Serves
end 'OverlayJug'

interface Exposes
	function addressableBytes() returns ByteArray
end 'Exposes'

extension String implements Exposes
end 'String'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/library-hidden-members/error.of-several-missing-methods-those-that-the-type-hides-say-so.maxon:43:11: Partial interface implementation: type 'OverlayJug' is missing 4 method(s):
  - drain() returns String
  - pour() returns String: 'OverlayJug' has a method 'pour' which its module does not export, and the extension can declare its own
  - stir() returns String: 'OverlayJug' has a method 'stir' which its module does not export, and the extension can declare its own
  - sip() returns String: 'OverlayJug' has a method 'sip' which its module does not export, and the extension can declare its own
error E3016: specs/library-hidden-members/error.of-several-missing-methods-those-that-the-type-hides-say-so.maxon:50:11: Partial interface implementation: type 'String' is missing 1 method(s):
  - addressableBytes() returns ByteArray: 'String' has a method 'addressableBytes' which its module does not export, and the extension can declare its own
```

<!-- test: error.two-extensions-of-one-name-are-told-of-each-other-and-not-of-the-librarys -->
A name that two of the program's own extensions give a type is refused, whatever the library hides under it.
```maxon
extension StreamReader
	function fill() returns String
		return "one"
	end 'fill'
end 'StreamReader'

extension StreamReader
	function fill() returns String
		return "two"
	end 'fill'
end 'StreamReader'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3006: specs/library-hidden-members/error.two-extensions-of-one-name-are-told-of-each-other-and-not-of-the-librarys.maxon:9:11: Duplicate method 'fill' in type 'StreamReader', first declared at specs/library-hidden-members/error.two-extensions-of-one-name-are-told-of-each-other-and-not-of-the-librarys.maxon:3:11
```

<!-- test: error.a-method-the-library-shows-is-still-taken -->
```maxon
extension StreamReader
	function readLine() returns String
		return "one"
	end 'readLine'
end 'StreamReader'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3006: specs/library-hidden-members/error.a-method-the-library-shows-is-still-taken.maxon:3:11: Duplicate method 'readLine' in type 'StreamReader', first declared at stdlib/system/stream/Stream.maxon
```

<!-- test: error.a-call-through-the-librarys-conformance-waits-as-the-librarys-method-does -->
`overlayFilledAs` runs the library's `fill` on the tank, which awaits a service: that the program's `fill` waits for nothing
says nothing of the call.
```maxon
// --- stdlib-overlay: services/Ends.maxon
public interface OverlayFills
	function fill() returns String
end 'OverlayFills'

service OverlayClock has stopPolicy Drain
	var ticks as Count

	export static function create() returns Self
		return Self{ticks: 3}
	end 'create'

	export function tick() returns Count
		return ticks
	end 'tick'
end 'OverlayClock'

public type OverlayTank implements OverlayFills
	var level as Count

	public static function make() returns OverlayTank
		return OverlayTank{level: 7}
	end 'make'

	function fill() returns String
		let clock = spawn OverlayClock.create()
		let ticks = try await clock.tick() otherwise 0 as Count
		clock.stop()
		return "library fill {ticks}"
	end 'fill'
end 'OverlayTank'

public function overlayFilledAs(tank T) uses T returns String where T implements OverlayFills
	return tank.fill()
end 'overlayFilledAs'
// --- file: main.maxon
extension OverlayTank
	function fill() returns String
		return "program fill"
	end 'fill'
end 'OverlayTank'

service Asker has stopPolicy Drain
	var asked as Count

	static function create() returns Self
		return Self{asked: 0}
	end 'create'

	export function ask() returns String
		return overlayFilledAs(OverlayTank.make())
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let asker = spawn Asker.create()
	let told = try await asker.ask() otherwise return 2
	print("{told}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/library-hidden-members/error.a-call-through-the-librarys-conformance-waits-as-the-librarys-method-does.maxon:51:2: the message 'ask' may wait on another party while holding its own service: it calls 'OverlayTank.fill', which may wait on another party or call what the check cannot see; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-literal-runs-the-librarys-init -->
A literal of a library type, and a map literal, run the `init` that the library keeps to itself.
```maxon
extension HttpFieldName
	static function init(text String) returns HttpFieldName
		print("the program's init of {text}\n")
		return HttpFieldName from "x-other"
	end 'init'
end 'HttpFieldName'

typealias Table = Map with (String, Count)

extension Map
	static function init(keys Count, values Count) returns Count
		return try keys + values otherwise 0 as Count
	end 'init'
end 'Map'

typealias Names = Array with HttpFieldName

function main() returns ExitCode
	let name = HttpFieldName from "x-one"
	var names = Names.create(0)
	names.push(name)
	let one = try HttpFieldName.of("X-One") otherwise return 2
	print("{names.contains(one)}\n")
	let other = HttpFieldName.init("x-two")
	names.push(other)
	let made = try HttpFieldName.of("X-Other") otherwise return 3
	print("{names.contains(made)}\n")
	let table = ["a": 3, "b": 4] as Table
	print("{table.count()}\n{Table.init(3, values: 4)}\n")
	return 0
end 'main'
```
```stdout
true
the program's init of x-two
true
2
7
```

<!-- test: comparing-arrays-runs-the-librarys-comparison-of-their-elements -->
`==` of two arrays whose elements declare their own `equals` runs a method of the library.
```maxon
type Point implements Hashable, Equatable
	var x as Count

	static function make(x Count) returns Point
		return Point{x: x}
	end 'make'

	function equals(other Point) returns bool
		return x == other.x
	end 'equals'
	function hash() returns HashValue
		return x.hash()
	end 'hash'
end 'Point'

typealias Points = Array with Point

extension Array
	function equalsByElements(other Self) returns bool
		print("the program's\n")
		return other.count() == 9
	end 'equalsByElements'
end 'Array'

function main() returns ExitCode
	var a = Points.create(0)
	a.push(Point.make(1))
	var b = Points.create(0)
	b.push(Point.make(1))
	print("{a == b} {a.equals(b)}\n")
	print("{a.equalsByElements(b)}\n")
	return 0
end 'main'
```
```stdout
true true
the program's
false
```

<!-- test: an-async-call-of-a-built-in-runs-the-librarys-function -->
```maxon
extension String
	static function fromCoroutine(bytes ByteArray) returns String
		return "the program's {bytes.count()}"
	end 'fromCoroutine'
end 'String'

function main() returns ExitCode
	let bytes = "abc".toByteArray()
	let p = async String.from(bytes)
	print("{await p}\n{String.fromCoroutine(bytes)}\n")
	return 0
end 'main'
```
```stdout
abc
the program's 3
```

<!-- test: a-hidden-typealias-makes-no-send-error-generic -->
The library hides a typealias of its generic type that names the element. The program's own, of the same name, names
none, so the send of a message that takes it has one error for every instance.
```maxon
// --- stdlib-overlay: core/StringHash.maxon
public type OverlayShelf uses Element
	typealias Held = Array with Element

	var held as Held
end 'OverlayShelf'
// --- file: main.maxon
typealias Label = int(0 to 9)
typealias Tag = int(0 to 5)

extension OverlayShelf
	typealias Held = int(0 to 9)
end 'OverlayShelf'

type Parcel
	var code as Tag

	static function create(code Tag) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Parcel'

service Courier uses T has stopPolicy Drain
	typealias Shelf = OverlayShelf with T

	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	export function carry(mutates self, consumes parcel Parcel, x Shelf.Held)
		print("carried {x}\n")
		parcel.fin()
	end 'carry'
end 'Courier'

function relay(h Courier.handle with Tag) throws Courier.carry.sendError with Label
	try h.carry(Parcel.create(2), x: 3)
end 'relay'

function main() returns ExitCode
	let c = spawn Courier.create(1 as Tag)
	try relay(c.handle) otherwise (e) 'refused'
		match consumes e 'why'
			serviceStopped(parcel, _) then parcel.fin()
			cancelled(parcel, _) then parcel.fin()
		end 'why'
	end 'refused'
	c.stop()
	return 0
end 'main'
```
```stdout
carried 3
fin 2
```
