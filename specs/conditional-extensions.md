---
feature: conditional-extensions
status: stable
keywords: [extension, where, conditional, constraint, generics]
category: type-system
---

# Conditional Extensions

## Documentation

### Conditional Extension Methods

Extensions can include a `where` clause to restrict which conforming types receive the extension methods. Only types whose associated type bindings satisfy the constraints will have the methods synthesized.

### Syntax

```text
extension Iterable where Element is Equatable
  function contains(element Element) returns bool
    for item in self 'loop'
      if item == element 'found'
        return true
      end 'found'
    end 'loop'
    return false
  end 'contains'
end 'Iterable'
```

The `where` clause follows the same syntax as type-level where clauses: `where TypeParam is Interface` with `and` for multiple interfaces and comma separation for multiple type parameters.

### Behavior

When a type conforms to the extended interface, the compiler checks whether the type's associated type bindings satisfy the where constraints. If they do, the extension methods are synthesized for that type. If they don't, the methods are silently skipped.

For example, `Array with Int` conforms to `Iterable with int`. Since `int` implements `Equatable`, the `contains` method is available on `Array with Int`. A hypothetical `Array with SomeNonEquatableType` would not receive the `contains` method.

### Multiple Constraints

Multiple constraints are supported:

```text
extension Container where Key is Hashable and Equatable
  // methods available only when Key is both Hashable and Equatable
end 'Container'
```

## Tests

### Basic conditional extension with Equatable constraint

<!-- test: conditional-extensions.basic-equatable -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface HasItems uses Element
	function current() returns Element
	function advance(mutates self) throws IterationError
end 'HasItems'

extension HasItems where Element implements Equatable
	function has(mutates self, target Element) returns bool
		for item in self 'loop'
			if item == target 'found'
				return true
			end 'found'
		end 'loop'
		return false
	end 'has'
end 'HasItems'

typealias IntegerArray = Array with Integer

type IntList implements HasItems with Integer
	let data as IntegerArray
	var idx as Integer

	function current() returns Integer
		return try data.get(try idx as ElementIndex otherwise panic("out of range")) otherwise panic("IntList.current: idx out of bounds")
	end 'current'

	function advance(mutates self) throws IterationError
		if (try idx + 1 otherwise panic("out of range")) >= (data.count() as Integer) 'done'
			throw IterationError.exhausted
		end 'done'
		idx = try idx + 1 otherwise panic("out of range")
	end 'advance'

	static function create(data IntegerArray) returns Self throws IterationError
		if data.count() == 0 'empty'
			throw IterationError.exhausted
		end 'empty'
		return Self{data: data.clone(), idx: 0}
	end 'create'
end 'IntList'

function main() returns ExitCode
	var list = try IntList.create([10, 20, 30]) otherwise return 2
	if list.has(20) 'yes'
		return 1
	end 'yes'
	return 0
end 'main'
```
```exitcode
1
```

### Conditional extension not available when constraint not met

When the associated type does not satisfy the where constraint, calling the method should produce a compile error.

<!-- test: conditional-extensions.constraint-not-met -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Holder uses Item
	function get() returns Item
end 'Holder'

extension Holder where Item implements Comparable
	function isGreater(other Item) returns bool where Item implements Droppable
		return self.get().compare(other) == Ordering.greaterThan
	end 'isGreater'
end 'Holder'

type NotComparable
	let x as Integer

	static function create(x Integer) returns Self
		return Self{x: x}
	end 'create'
end 'NotComparable'

type MyHolder implements Holder with NotComparable
	let item as NotComparable

	function get() returns NotComparable
		return item.clone()
	end 'get'

	static function create(item NotComparable) returns Self
		return Self{item: item.clone()}
	end 'create'
end 'MyHolder'

function main() returns ExitCode
	let h = MyHolder.create(NotComparable.create(5))
	// isGreater should not exist on MyHolder since NotComparable doesn't implement Comparable
	let r = h.isGreater(NotComparable.create(3))
	return 0
end 'main'
```
```maxoncstderr
error E4006: specs/conditional-extensions/conditional-extensions.constraint-not-met.maxon:38:12: Type 'MyHolder' has no field named 'isGreater' ('isGreater' is available as a conditional extension where Item implements Comparable, but 'NotComparable' does not implement 'Comparable')
```

### Conditional extension on a type (not an interface)

Extensions can target types directly, not just interfaces. This is useful when the method needs type-specific capabilities (e.g., `get()` on Array).

<!-- test: conditional-extensions.type-extension -->
```maxon
type Box uses Item
	export var item as Item

	static function create(item Item) returns Self where Item implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Box'

extension Box where Item implements Equatable
	function matches(other Item) returns bool
		return item == other
	end 'matches'
end 'Box'

typealias Int = int(i64.min to i64.max)

typealias IntBox = Box with Int

function main() returns ExitCode
	let b = IntBox.create(42)
	if b.matches(42) 'yes'
		return 1
	end 'yes'
	return 0
end 'main'
```
```exitcode
1
```

### Conditional extension on stdlib Array with contains

The real motivation: Array.contains requiring Element is Equatable.

<!-- test: conditional-extensions.array-contains -->
```maxon
function main() returns ExitCode
	let nums = [10, 20, 30, 40]
	if nums.containsSequence([20]) 'found'
		return 1
	end 'found'
	return 0
end 'main'
```
```exitcode
1
```

### Conditional extension with multiple constraints using and

<!-- test: conditional-extensions.multiple-constraints -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Bucket uses Element
	function current() returns Element
	function advance(mutates self) throws IterationError
end 'Bucket'

extension Bucket where Element implements Equatable and Hashable
	function lookup(mutates self, target Element) returns bool
		for item in self 'loop'
			if item == target 'found'
				return true
			end 'found'
		end 'loop'
		return false
	end 'lookup'
end 'Bucket'

type HashItem implements Equatable, Hashable
	export var v as Integer

	function equals(other HashItem) returns bool
		return v == other.v
	end 'equals'

	function hash() returns HashValue
		return try v as HashValue otherwise panic("out of range")
	end 'hash'

	static function create(v Integer) returns Self
		return Self{v: v}
	end 'create'
end 'HashItem'

typealias HashItemArray = Array with HashItem

type HashBucket implements Bucket with HashItem
	let items as HashItemArray
	var idx as Integer

	function current() returns HashItem
		return try items.get(try idx as ElementIndex otherwise panic("out of range")).clone() otherwise panic("HashBucket.current: idx out of bounds")
	end 'current'

	function advance(mutates self) throws IterationError
		if (try idx + 1 otherwise panic("out of range")) >= (items.count() as Integer) 'done'
			throw IterationError.exhausted
		end 'done'
		idx = try idx + 1 otherwise panic("out of range")
	end 'advance'

	static function create(items HashItemArray) returns Self throws IterationError
		if items.count() == 0 'empty'
			throw IterationError.exhausted
		end 'empty'
		return Self{items: items.clone(), idx: 0}
	end 'create'
end 'HashBucket'

function main() returns ExitCode
	var b = try HashBucket.create([HashItem.create(1), HashItem.create(2), HashItem.create(3)]) otherwise return 2
	if b.lookup(HashItem.create(2)) 'found'
		return 1
	end 'found'
	return 0
end 'main'
```
```exitcode
1
```

### Conditional extension skipped for non-qualifying type but other extensions still work

<!-- test: conditional-extensions.partial-availability -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Seq uses Element
	function current() returns Element
	function advance(mutates self) throws IterationError
end 'Seq'

extension Seq
	function countItems(mutates self) returns Integer
		var n = 0 as Integer
		for _ in self 'loop'
			n = try n + 1 otherwise panic("out of range")
		end 'loop'
		return n
	end 'countItems'
end 'Seq'

extension Seq where Element implements Equatable
	function includes(mutates self, target Element) returns bool
		for item in self 'loop'
			if item == target 'yes'
				return true
			end 'yes'
		end 'loop'
		return false
	end 'includes'
end 'Seq'

type NotEq
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'NotEq'

typealias NotEqArray = Array with NotEq

type NotEqSeq implements Seq with NotEq
	let items as NotEqArray
	var idx as Integer

	function current() returns NotEq
		return try items.get(try idx as ElementIndex otherwise panic("out of range")).clone() otherwise panic("NotEqSeq.current: idx out of bounds")
	end 'current'

	function advance(mutates self) throws IterationError
		if (try idx + 1 otherwise panic("out of range")) >= (items.count() as Integer) 'done'
			throw IterationError.exhausted
		end 'done'
		idx = try idx + 1 otherwise panic("out of range")
	end 'advance'

	static function create(items NotEqArray) returns Self throws IterationError
		if items.count() == 0 'empty'
			throw IterationError.exhausted
		end 'empty'
		return Self{items: items.clone(), idx: 0}
	end 'create'
end 'NotEqSeq'

function main() returns ExitCode
	var s = try NotEqSeq.create([NotEq.create(1), NotEq.create(2)]) otherwise return 9
	return try s.countItems() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

### A conditional extension's verdict reads the binding's type, not the alias name two files share

Two files each declare an unmarked `Bag`, one over `Byte` and one over a type that is not `Equatable`. `Packed`
binds `Item` to the first file's `Bag`, a byte array, which is `Equatable`, so the conditional extension
reaches `Packed` and `witnessed()` returns 7. The name `Bag` alone denotes no one type, so a verdict decided
from the name withholds the method from `Packed`.

<!-- test: conditional-extensions.binding-over-an-alias-two-files-declare -->
```maxon
// --- file: holder/holder.maxon
export interface Holder uses Item
	function get() returns Item
end 'Holder'

extension Holder where Item implements Equatable
	export function witnessed() returns ExitCode
		return 7
	end 'witnessed'
end 'Holder'

// --- file: packed/packed.maxon
typealias Bag = Array with Byte

type Packed implements holder.Holder with Bag
	let tag as ExitCode

	static function create() returns Packed
		return Packed{tag: 0}
	end 'create'

	function get() returns Bag
		return Bag from [1, 2, 3]
	end 'get'
end 'Packed'

export function packedWitnessed() returns ExitCode
	return Packed.create().witnessed()
end 'packedWitnessed'

// --- file: loose/loose.maxon
type Opaque
	let tag as ExitCode
end 'Opaque'

typealias Bag = Array with Opaque

type Loose implements holder.Holder with Bag
	let tag as ExitCode

	static function create() returns Loose
		return Loose{tag: 0}
	end 'create'

	function get() returns Bag
		return Bag.create(0)
	end 'get'

	function size() returns ExitCode
		return try self.get().count() as ExitCode otherwise panic("out of range")
	end 'size'
end 'Loose'

export function looseSize() returns ExitCode
	return Loose.create().size()
end 'looseSize'

// --- file: main.maxon
function main() returns ExitCode
	return try packed.packedWitnessed() + loose.looseSize() otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

### An extension body's associated type is the conformer's binding, not a name read again in the extension's file

`Packed` and `Loose` each bind `Item` to the unmarked `Bag` of their own file, one over `Byte` and one over a
type that is not `Equatable`; the extension's file declares a third `Bag`, over `String`, and uses it for its
own local. `weigh(other Item)` takes the conformer's binding, so on `Packed` it takes the byte array and
`weigh` of a three-byte array returns 3. Reading the binding's name again in the extension's file would
type `other` as an array of strings.

<!-- test: conditional-extensions.associated-type-in-an-extension-body-over-an-alias-two-files-declare -->
Three files declare an alias `Bag`, and each means its own array. The body of the extension in `holder/` names `Bag` for its own `Array with String`, and takes an `other` of the conformer's `Item`, which for `Packed` is `packed/`'s `Bag`, an array of bytes, read through the bound alone (`Equatable`). `Loose` binds `Item` to an array of a type that is not `Equatable`, so the extension does not reach it. `1 + 0` and `0`.
```maxon
// --- file: holder/holder.maxon
typealias Bag = Array with String

export interface Holder uses Item
	function get() returns Item
end 'Holder'

extension Holder where Item implements Equatable
	export function weigh(other Item) returns ExitCode
		let names = Bag.create(0)
		let same = 1 if other == other else 0
		return try (same as ExitCode) + (names.count() as ExitCode) otherwise panic("out of range")
	end 'weigh'
end 'Holder'

// --- file: packed/packed.maxon
typealias Bag = Array with Byte

type Packed implements holder.Holder with Bag
	let tag as ExitCode

	static function create() returns Packed
		return Packed{tag: 0}
	end 'create'

	function get() returns Bag
		return Bag from [1, 2, 3]
	end 'get'
end 'Packed'

export function packedWeight() returns ExitCode
	return Packed.create().weigh(Bag from [1, 2, 3])
end 'packedWeight'

// --- file: loose/loose.maxon
type Opaque
	let tag as ExitCode
end 'Opaque'

typealias Bag = Array with Opaque

type Loose implements holder.Holder with Bag
	let tag as ExitCode

	static function create() returns Loose
		return Loose{tag: 0}
	end 'create'

	function get() returns Bag
		return Bag.create(0)
	end 'get'

	function size() returns ExitCode
		return try self.get().count() as ExitCode otherwise panic("out of range")
	end 'size'
end 'Loose'

export function looseSize() returns ExitCode
	return Loose.create().size()
end 'looseSize'

// --- file: main.maxon
function main() returns ExitCode
	return try packed.packedWeight() + loose.looseSize() otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

### An extension's where list stops at its first refused bound

<!-- test: error.an-extension-where-list-stops-at-the-first-bound-it-refuses -->
A `where` list is resolved in the order it is written and stops at the first bound that names no interface, as the list of
a function or of a type does: the bounds after it are not reported.
```maxon
typealias Number = int(0 to 10)

interface Tagged
end 'Tagged'

type Box uses T
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Box'

extension Box implements Tagged where T implements Missing, T implements Absent
end 'Box'

function main() returns ExitCode
	let b = Box.create(3 as Number)
	print("{b.item}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3011: <fragment>:15:52: Unknown type 'Missing'
```

### An extension whose where list is refused declares no conformance

<!-- test: error.an-extension-whose-where-bound-is-refused-reports-no-missing-method -->
An extension's conformance holds under its `where` list, so one whose list is refused is not declared, and the interface's
methods it would have had to meet are not reported missing.
```maxon
typealias Number = int(0 to 10)

interface Named
	function label() returns String
end 'Named'

type Box uses T
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Box'

extension Box implements Named where T implements Missing
end 'Box'

function main() returns ExitCode
	let b = Box.create(3 as Number)
	print("{b.item}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3011: <fragment>:16:51: Unknown type 'Missing'
```

### A typealias and a static let see the extension's `where`

<!-- test: conditional-extensions.typealiases-and-static-lets-see-the-where -->
What a conditional extension's typealiases and static lets write is checked under its `where`, as its methods are: an
instance, a function type, a tuple and a nested instance over them, a static let's type, and a parameter's default
that names one. They are used in the extension, through an instance alias, and by generic code whose bounds meet it.
```maxon
typealias Count = int(0 to 1000)

type Wrapper uses T
	var value as T

	static function make(consumes value T) returns Self
		return Self{value: value}
	end 'make'
end 'Wrapper'

extension Wrapper where T implements Hashable and Equatable and Copyable and Cloneable and Droppable
	typealias Values = Array with T
	typealias Table = Map with (T, Values)
	typealias Keys = Set with T
	typealias Deep = Array with (Array with Keys)
	typealias Pair = (Set with T, Count)
	typealias Measure = function(Keys) returns Count

	static let empty = Deep.create(0)
	static let width = sizeof(Keys)

	function keys() returns Keys
		var found = Keys.create()
		found.insert(self.value.clone())
		return found
	end 'keys'

	function filled() returns Count
		var table = Table.create()
		var values = Values.create(0)
		values.push(self.value.clone())
		try table.insert(self.value.clone(), value: values) otherwise panic("a new table has no such key")
		return try table.count() as Count otherwise 0
	end 'filled'

	function pair() returns Pair
		return (self.keys(), 2)
	end 'pair'

	function measured(measure Measure, from Keys = Keys.create()) returns Count
		return try measure(self.keys()) + measure(from) otherwise 0
	end 'measured'

	function statics() returns Count
		let same = sizeof(Keys) == Self.width
		return try Self.empty.count() as Count otherwise 100 if same else 50
	end 'statics'
end 'Wrapper'

typealias Names = Wrapper with String

type Holder uses U
	typealias Held = Wrapper with U

	var item as U

	static function make(consumes item U) returns Self
		return Self{item: item}
	end 'make'

	function measure() returns Count where U implements Hashable and Equatable and Copyable and Cloneable and Droppable
		var keys = Held.Keys.create()
		keys.insert(self.item.clone())
		return try (keys.count() as Count) + (Held.empty.count() as Count) otherwise 0
	end 'measure'
end 'Holder'

typealias NameHolder = Holder with String

function counted(keys Names.Keys) returns Count
	return try keys.count() as Count otherwise 0
end 'counted'

function main() returns ExitCode
	let w = Names.make("a")
	var keys = Names.Keys.create()
	keys.insert("x")
	keys.insert("y")
	let pair = w.pair()
	let measured = w.measured(function(k Names.Keys) gives try k.count() as Count otherwise 0)
	print("{counted(keys)} {w.filled()} {pair.0.count()} {pair.1} {measured}\n")
	print("{w.statics()} {Names.empty.count()} {Names.width > 0} {NameHolder.make("z").measure()}\n")
	return 0
end 'main'
```
```stdout
2 1 1 2 1
0 0 true 1
```
```exitcode
0
```

### A member that needs the `where` is refused where the `where` does not hold

<!-- test: error.a-member-that-needs-the-where-is-named-only-where-the-where-holds -->
A typealias or a static let that checks only under the `where` is refused where a call of a method of the extension
would be: in a type, at the head of an expression, in a record literal, from the type's own body and another extension
by their bare names, and through an instance whose type arguments fail a condition. A method whose own `where` gives
the conditions names them.
```maxon
typealias Count = int(0 to 1000)

type Wrapper uses T
	var value as T

	static function make(consumes value T) returns Self
		return Self{value: value}
	end 'make'

	function takes(keys Keys) returns Count
		return 1
	end 'takes'

	function builds() returns Count
		var keys = Keys.create()
		return try keys.count() as Count otherwise 0
	end 'builds'

	function sized() returns Count
		return try sizeof(Keys) as Count otherwise 0
	end 'sized'

	function reads() returns Count
		return try Self.empty.count() as Count otherwise 0
	end 'reads'

	function literal() returns Count
		let lists = Lists{}
		return try lists.count() as Count otherwise 0
	end 'literal'

	function held() returns Count where T implements Hashable and Equatable and Copyable
		var keys = Keys.create()
		return try keys.count() as Count otherwise 0
	end 'held'
end 'Wrapper'

extension Wrapper where T implements Hashable and Equatable and Copyable
	typealias Keys = Set with T
	typealias Lists = Array with Keys
	typealias Pair = (Keys, Count)
	typealias Measure = function(Keys) returns Count

	static let empty = Lists.create(0)
end 'Wrapper'

extension Wrapper
	function other(keys Keys) returns Count
		return 1
	end 'other'
end 'Wrapper'

type Plain
	var n as Count

	static function make() returns Self
		return Self{n: 1}
	end 'make'
end 'Plain'

typealias Plains = Wrapper with Plain

typealias Held = Array with Plains.Keys

type Keeper
	var pair as Plains.Pair

	static function make(consumes pair Plains.Pair) returns Self
		return Self{pair: pair}
	end 'make'
end 'Keeper'

function takes(measure Plains.Measure) returns Count
	return 1
end 'takes'

function head() returns Count
	var keys = Plains.Keys.create()
	return 1
end 'head'

function static_() returns Count
	let n = Plains.empty.count()
	return 1
end 'static_'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E4006: <fragment>:11:22: Type 'Wrapper' has no field named 'Keys' ('Keys' is available as a conditional extension where T implements Hashable and Equatable and Copyable, but 'T' does not implement 'Hashable')
error E4006: <fragment>:16:14: Type 'Wrapper' has no field named 'Keys' ('Keys' is available as a conditional extension where T implements Hashable and Equatable and Copyable, but 'T' does not implement 'Hashable')
error E4006: <fragment>:21:21: Type 'Wrapper' has no field named 'Keys' ('Keys' is available as a conditional extension where T implements Hashable and Equatable and Copyable, but 'T' does not implement 'Hashable')
error E4006: <fragment>:25:19: Type 'Wrapper' has no field named 'empty' ('empty' is available as a conditional extension where T implements Hashable and Equatable and Copyable, but 'T' does not implement 'Hashable')
error E4006: <fragment>:29:15: Type 'Wrapper' has no field named 'Lists' ('Lists' is available as a conditional extension where T implements Hashable and Equatable and Copyable, but 'T' does not implement 'Hashable')
error E4006: <fragment>:49:22: Type 'Wrapper' has no field named 'Keys' ('Keys' is available as a conditional extension where T implements Hashable and Equatable and Copyable, but 'T' does not implement 'Hashable')
error E4006: <fragment>:64:29: Type 'Wrapper' has no field named 'Keys' ('Keys' is available as a conditional extension where T implements Hashable and Equatable and Copyable, but 'Plain' does not implement 'Hashable')
error E4006: <fragment>:67:14: Type 'Wrapper' has no field named 'Pair' ('Pair' is available as a conditional extension where T implements Hashable and Equatable and Copyable, but 'Plain' does not implement 'Hashable')
error E4006: <fragment>:69:37: Type 'Wrapper' has no field named 'Pair' ('Pair' is available as a conditional extension where T implements Hashable and Equatable and Copyable, but 'Plain' does not implement 'Hashable')
error E4006: <fragment>:74:24: Type 'Wrapper' has no field named 'Measure' ('Measure' is available as a conditional extension where T implements Hashable and Equatable and Copyable, but 'Plain' does not implement 'Hashable')
error E4006: <fragment>:79:13: Type 'Wrapper' has no field named 'Keys' ('Keys' is available as a conditional extension where T implements Hashable and Equatable and Copyable, but 'Plain' does not implement 'Hashable')
error E3017: <fragment>:79:25: 'Plain' must be Equatable for 'Element': declare 'type Plain implements stdlib.core.Equatable' and add the method(s) equals
error E3017: <fragment>:79:25: 'Plain' must be Hashable for 'Element': declare 'type Plain implements stdlib.core.Hashable' and add the method(s) hash
error E4006: <fragment>:84:17: Type 'Wrapper' has no field named 'empty' ('empty' is available as a conditional extension where T implements Hashable and Equatable and Copyable, but 'Plain' does not implement 'Hashable')
```

### A member that checks without the `where` is there for every instance

<!-- test: conditional-extensions.a-member-that-needs-no-where-is-named-through-every-instance -->
A scalar typealias, an instance or a static let that checks without the `where` is named through an instance that fails
it, beside `Keys`, which needs it.
```maxon
typealias Count = int(0 to 1000)

type Wrapper uses T
	var value as T

	static function make(consumes value T) returns Self
		return Self{value: value}
	end 'make'
end 'Wrapper'

extension Wrapper where T implements Hashable and Equatable and Droppable
	typealias Small = int(0 to 9)
	typealias Words = Array with String
	typealias Items = Array with T
	typealias Keys = Set with T

	static let limit = 7 as Count
	static let width = sizeof(T)
	static let constant = function(x T) returns Count gives 1

	function keys() returns Count
		var keys = Keys.create()
		return try keys.count() as Count otherwise 0
	end 'keys'
end 'Wrapper'

type Plain
	var n as Count

	static function make(n Count) returns Self
		return Self{n: n}
	end 'make'
end 'Plain'

typealias Plains = Wrapper with Plain

typealias Names = Wrapper with String

function main() returns ExitCode
	let small = 9 as Plains.Small
	var words = Plains.Words.create(0)
	words.push("w")
	var items = Plains.Items.create(0)
	items.push(Plain.make(5))
	let constant = Plains.constant
	print("{small} {words.count()} {items.get(0).n} {Wrapper.limit} {Plains.width > 0} {constant(Plain.make(1))} {Names.make("a").keys()}\n")
	return 0
end 'main'
```
```stdout
9 1 5 7 true 1 0
```
```exitcode
0
```

### The `implements` and `where` clauses see the `where`

<!-- test: conditional-extensions.the-implements-and-where-clauses-see-the-where -->
An argument of the interface that a conditional conformance names, and one of a bound, may be a type that only the
`where` allows, over the extension's parameters or a second one.
```maxon
typealias Count = int(0 to 1000)

typealias Words = Set with String

interface Holding uses Item
	function count(of Item) returns Count
end 'Holding'

interface Producer uses Item
	function produce() returns Count
end 'Producer'

type Wrapper uses T
	var value as T

	static function make(consumes value T) returns Self
		return Self{value: value}
	end 'make'
end 'Wrapper'

extension Wrapper implements Holding with Keys where T implements Hashable and Equatable
	typealias Keys = Set with T

	function count(of Keys) returns Count
		return try of.count() as Count otherwise 0
	end 'count'
end 'Wrapper'

type Pair uses A, B
	var first as A
	var second as B

	static function make(consumes first A, consumes second B) returns Self
		return Self{first: first, second: second}
	end 'make'
end 'Pair'

extension Pair where B implements Hashable and Equatable, A implements Producer with (Set with B)
	function produced() returns Count
		return self.first.produce()
	end 'produced'
end 'Pair'

type Source implements Producer with Words
	var n as Count

	static function make() returns Self
		return Self{n: 3}
	end 'make'

	function produce() returns Count
		return self.n
	end 'produce'
end 'Source'

typealias Names = Wrapper with String

typealias Sources = Pair with (Source, String)

function measure(holder H, words Words) uses H returns Count where H implements Holding with Words
	return holder.count(words)
end 'measure'

function main() returns ExitCode
	var words = Words.create()
	words.insert("a")
	print("{measure(Names.make("x"), words: words)} {Sources.make(Source.make(), second: "b").produced()}\n")
	return 0
end 'main'
```
```stdout
1 3
```
```exitcode
0
```

### A method's signature sees its `where`

<!-- test: conditional-extensions.a-method-signature-sees-the-method-where -->
A parameter and a result may name a type that only the `where` of the method, or of its extension, allows.
```maxon
typealias Count = int(0 to 1000)

typealias Words = Set with String

type Wrapper uses T
	var value as T

	static function make(consumes value T) returns Self
		return Self{value: value}
	end 'make'

	function count(of Set with T) returns Count where T implements Hashable and Equatable
		return try of.count() as Count otherwise 0
	end 'count'
end 'Wrapper'

extension Wrapper where T implements Hashable and Equatable
	function both(left Set with T, right Set with T) returns (Count, Count)
		return (self.count(left), self.count(right))
	end 'both'
end 'Wrapper'

typealias Names = Wrapper with String

function main() returns ExitCode
	var words = Words.create()
	words.insert("a")
	let both = Names.make("x").both(words, right: Words.create())
	print("{both.0} {both.1}\n")
	return 0
end 'main'
```
```stdout
1 0
```
```exitcode
0
```

### An interface extension's typealias is judged at the conformer's binding

<!-- test: conditional-extensions.an-interface-extension-member-is-judged-at-the-conformers-binding -->
`Boxes` needs the `where` over the associated type `Item`, so it is named through a conformer whose binding meets it,
a generic conformer's at the instance's argument among them.
```maxon
typealias Count = int(0 to 1000)

interface Keyed
	function key() returns String
end 'Keyed'

interface Source uses Item
	function first() returns Item
end 'Source'

type Box uses K where K implements Keyed
	var item as K

	static function make(consumes item K) returns Self
		return Self{item: item}
	end 'make'
end 'Box'

type Name implements Keyed
	var text as String

	static function make(text String) returns Self
		return Self{text: text.clone()}
	end 'make'

	function key() returns String
		return self.text.clone()
	end 'key'
end 'Name'

extension Source where Item implements Keyed
	typealias Boxes = Array with (Box with Item)

	function boxed(consumes item Item) returns Boxes
		var all = Boxes.create(0)
		all.push(Box.make(item))
		return all
	end 'boxed'
end 'Source'

type Names implements Source with Name
	var n as Count

	static function make() returns Self
		return Self{n: 1}
	end 'make'

	function first() returns Name
		return Name.make("first")
	end 'first'
end 'Names'

type Holder uses X implements Source with X
	var item as X

	static function make(consumes item X) returns Self
		return Self{item: item}
	end 'make'

	function first() returns X
		panic("a Holder is never asked")
	end 'first'
end 'Holder'

typealias Named = Holder with Name

function main() returns ExitCode
	var boxes = Names.Boxes.create(0)
	boxes.push(Box.make(Name.make("a")))
	var held = Named.Boxes.create(0)
	held.push(Box.make(Name.make("b")))
	let names = Names.make()
	let gathered = names.boxed(names.first())
	print("{boxes.get(0).item.key()} {held.get(0).item.key()} {gathered.count()}\n")
	return 0
end 'main'
```
```stdout
a b 1
```
```exitcode
0
```

### A conformer whose binding fails the `where` has no such typealias

<!-- test: error.an-interface-extension-member-is-refused-at-a-conformer-whose-binding-fails-the-where -->
An extension of the interface with no `where` names `Boxes` nowhere either, since its `Item` is not known to be `Keyed`.
```maxon
typealias Count = int(0 to 1000)

interface Keyed
	function key() returns String
end 'Keyed'

interface Source uses Item
	function first() returns Item
end 'Source'

type Box uses K where K implements Keyed
	var item as K

	static function make(consumes item K) returns Self
		return Self{item: item}
	end 'make'
end 'Box'

type Nameless
	static function make() returns Self
		return Self{}
	end 'make'
end 'Nameless'

extension Source where Item implements Keyed
	typealias Boxes = Array with (Box with Item)
end 'Source'

extension Source
	function unbounded() returns Count
		var all = Boxes.create(0)
		return try all.count() as Count otherwise 0
	end 'unbounded'
end 'Source'

type Others implements Source with Nameless
	var n as Count

	static function make() returns Self
		return Self{n: 1}
	end 'make'

	function first() returns Nameless
		return Nameless.make()
	end 'first'
end 'Others'

type Holder uses X implements Source with X
	var item as X

	static function make(consumes item X) returns Self
		return Self{item: item}
	end 'make'

	function first() returns X
		panic("a Holder is never asked")
	end 'first'
end 'Holder'

typealias Unnamed = Holder with Nameless

typealias Kept = Array with Others.Boxes

function main() returns ExitCode
	var boxes = Unnamed.Boxes.create(0)
	print("{boxes.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E4006: <fragment>:32:13: Type 'Source' has no field named 'Boxes' ('Boxes' is available as a conditional extension where Item implements Keyed, but 'Item' does not implement 'Keyed')
error E4006: <fragment>:63:29: Type 'Others' has no field named 'Boxes' ('Boxes' is available as a conditional extension where Item implements Keyed, but 'Nameless' does not implement 'Keyed')
error E4006: <fragment>:66:14: Type 'Holder with Nameless' has no field named 'Boxes' ('Boxes' is available as a conditional extension where Item implements Keyed, but 'Nameless' does not implement 'Keyed')
```

### Members of conditional extensions across modules

<!-- test: conditional-extensions.members-of-conditional-extensions-across-modules -->
`adds` extends another module's type under a `where` of its own, and `main` names the members of both.
```maxon
// --- file: shapes/shapes.maxon
export interface Keyed
	function key() returns String
end 'Keyed'

export type Wrapper uses T
	export var value as T

	export static function make(consumes value T) returns Self
		return Self{value: value}
	end 'make'
end 'Wrapper'

export type Holder uses K where K implements Keyed
	export var item as K

	export static function make(consumes item K) returns Self
		return Self{item: item}
	end 'make'
end 'Holder'

extension Wrapper where T implements Keyed
	export typealias Table = Array with (Holder with T)
	export typealias Items = Array with T
end 'Wrapper'

export type Name implements Keyed
	var text as String

	export static function make(text String) returns Self
		return Self{text: text.clone()}
	end 'make'

	export function key() returns String
		return self.text.clone()
	end 'key'
end 'Name'

export type Nameless
	var text = "n"

	export static function make() returns Self
		return Self{}
	end 'make'
end 'Nameless'

export typealias Names = Wrapper with Name

export typealias Namelesses = Wrapper with Nameless

// --- file: adds/adds.maxon
extension shapes.Wrapper where T implements shapes.Keyed
	export typealias Held = shapes.Holder with T
	export typealias Holders = Array with Held

	export function holding(consumes item T) returns Holders
		var all = Holders.create(0)
		all.push(Held.make(item))
		return all
	end 'holding'
end 'Wrapper'

export function loaded() returns String
	return "adds"
end 'loaded'

// --- file: main.maxon
function main() returns ExitCode
	var table = shapes.Names.Table.create(0)
	table.push(shapes.Holder.make(shapes.Name.make("a")))
	var items = shapes.Namelesses.Items.create(0)
	items.push(shapes.Nameless.make())
	var holding = shapes.Names.make(shapes.Name.make("b")).holding(shapes.Name.make("c"))
	var more = shapes.Names.Holders.create(0)
	more.push(shapes.Holder.make(shapes.Name.make("d")))
	print("{table.count()} {items.count()} {holding.count()} {more.count()} {adds.loaded()}\n")
	return 0
end 'main'
```
```stdout
1 1 1 1 adds
```
```exitcode
0
```

### Another module's member is refused through an instance that fails its `where`

<!-- test: error.a-member-of-another-modules-conditional-extension-is-refused-through-a-failing-instance -->
Every place that names one of them through `Namelesses` is refused.
```maxon
// --- file: shapes/shapes.maxon
export interface Keyed
	function key() returns String
end 'Keyed'

export type Wrapper uses T
	export var value as T

	export static function make(consumes value T) returns Self
		return Self{value: value}
	end 'make'
end 'Wrapper'

export type Holder uses K where K implements Keyed
	export var item as K

	export static function make(consumes item K) returns Self
		return Self{item: item}
	end 'make'
end 'Holder'

extension Wrapper where T implements Keyed
	export typealias Table = Array with (Holder with T)
	export typealias Items = Array with T
end 'Wrapper'

export type Name implements Keyed
	var text as String

	export static function make(text String) returns Self
		return Self{text: text.clone()}
	end 'make'

	export function key() returns String
		return self.text.clone()
	end 'key'
end 'Name'

export type Nameless
	var text = "n"

	export static function make() returns Self
		return Self{}
	end 'make'
end 'Nameless'

export typealias Names = Wrapper with Name

export typealias Namelesses = Wrapper with Nameless

// --- file: adds/adds.maxon
extension shapes.Wrapper where T implements shapes.Keyed
	export typealias Held = shapes.Holder with T
	export typealias Holders = Array with Held

	export function holding(consumes item T) returns Holders
		var all = Holders.create(0)
		all.push(Held.make(item))
		return all
	end 'holding'
end 'Wrapper'

export function loaded() returns String
	return "adds"
end 'loaded'

// --- file: main.maxon
typealias Tables = Array with shapes.Namelesses.Table

function takes(held shapes.Namelesses.Held) returns String
	return adds.loaded()
end 'takes'

function main() returns ExitCode
	var table = shapes.Namelesses.Table.create(0)
	var holders = shapes.Namelesses.Holders.create(0)
	return 0
end 'main'
```
```maxoncstderr
error E4006: <fragment>:69:31: Type 'Wrapper' has no field named 'Table' ('Table' is available as a conditional extension where T implements Keyed, but 'Nameless' does not implement 'Keyed')
error E4006: <fragment>:71:21: Type 'Wrapper' has no field named 'Held' ('Held' is available as a conditional extension where T implements Keyed, but 'Nameless' does not implement 'Keyed')
error E4006: <fragment>:76:14: Type 'Wrapper' has no field named 'Table' ('Table' is available as a conditional extension where T implements Keyed, but 'Nameless' does not implement 'Keyed')
error E4006: <fragment>:77:16: Type 'Wrapper' has no field named 'Holders' ('Holders' is available as a conditional extension where T implements Keyed, but 'Nameless' does not implement 'Keyed')
```

### A static let is put in an interface value by the conditional conformance

<!-- test: conditional-extensions.a-static-let-boxes-by-a-conditional-conformance -->
`framed` puts a `Self{}` in a `Shown` value, a conformance that the `where` gives, and its value is built with it.
```maxon
interface Keyed
	function key() returns String
end 'Keyed'

interface Shown extends Copyable
	function show() returns String
end 'Shown'

type Name implements Keyed
	var text = "n"

	static function make() returns Self
		return Self{}
	end 'make'

	function key() returns String
		return self.text.clone()
	end 'key'
end 'Name'

type Wrapper uses T
	var held = "boxed"

	static function make() returns Self
		return Self{}
	end 'make'
end 'Wrapper'

type Frame
	var shown as Shown

	static function create(consumes shown Shown) returns Self
		return Self{shown: shown}
	end 'create'
end 'Frame'

extension Wrapper implements Shown where T implements Keyed
	static let framed = Frame.create(Self{})

	function show() returns String
		return self.held.clone()
	end 'show'
end 'Wrapper'

typealias Names = Wrapper with Name

function main() returns ExitCode
	print("{Names.framed.shown.show()}\n")
	return 0
end 'main'
```
```stdout
boxed
```
```exitcode
0
```

### Such a static let is refused through an instance that fails the `where`

<!-- test: error.a-static-let-that-boxes-by-a-conditional-conformance-is-refused-where-it-does-not-hold -->
`Count` implements nothing, so `Wrapper with Count` has no `framed`.
```maxon
interface Keyed
	function key() returns String
end 'Keyed'

interface Shown extends Copyable
	function show() returns String
end 'Shown'

type Name implements Keyed
	var text = "n"

	static function make() returns Self
		return Self{}
	end 'make'

	function key() returns String
		return self.text.clone()
	end 'key'
end 'Name'

type Wrapper uses T
	var held = "boxed"

	static function make() returns Self
		return Self{}
	end 'make'
end 'Wrapper'

type Frame
	var shown as Shown

	static function create(consumes shown Shown) returns Self
		return Self{shown: shown}
	end 'create'
end 'Frame'

extension Wrapper implements Shown where T implements Keyed
	static let framed = Frame.create(Self{})

	function show() returns String
		return self.held.clone()
	end 'show'
end 'Wrapper'

typealias Names = Wrapper with Count

typealias Count = int(0 to 1000)

function main() returns ExitCode
	print("{Names.framed.shown.show()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E4006: <fragment>:51:16: Type 'Wrapper' has no field named 'framed' ('framed' is available as a conditional extension where T implements Keyed, but 'Count' does not implement 'Keyed')
```

### A refused `where` is reported once

<!-- test: error.a-refused-where-reports-nothing-again-for-its-typealiases -->
Neither the typealias nor the static let written under it adds a refusal of its own.
```maxon
typealias Count = int(0 to 1000)

type Wrapper uses T
	var value as T

	static function make(consumes value T) returns Self
		return Self{value: value}
	end 'make'
end 'Wrapper'

extension Wrapper where T implements Count
	typealias Keys = Set with T

	static let width = sizeof(Keys)
end 'Wrapper'

typealias Counts = Wrapper with Count

function main() returns ExitCode
	print("{Counts.width}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3907: <fragment>:12:38: 'Count' is not an interface, and only an interface can be a bound or be implemented
```

### Stored code is judged under its own `where`

<!-- test: conditional-extensions.stored-code-is-judged-under-its-own-where-whatever-order-it-is-written-in -->
A parameter's default is judged under the bounds of its function and type, and a static let's value under the
extension's `where`, to copy and to drop as well as to type: a method written before or after gives it nothing.
```maxon
typealias Count = int(0 to 1000)

type First uses T
	var held = "w"

	static function make() returns Self
		return Self{}
	end 'make'
end 'First'

type Second uses T
	var held = "w"

	static function make() returns Self
		return Self{}
	end 'make'
end 'Second'

type Third uses T
	var held = "w"

	static function make() returns Self
		return Self{}
	end 'make'

	static function size(k Array with T) returns Count
		return try k.count() as Count otherwise 0
	end 'size'

	function own(n Count = Self.size(Array.create(0))) returns Count where T implements Droppable
		return n
	end 'own'
end 'Third'

extension First where T implements Droppable
	typealias Items = Array with T

	function dflt(n bool = Self.none(Items.create(0))) returns bool
		return n
	end 'dflt'

	static function none(k Items) returns bool
		return k.count() == 0
	end 'none'
end 'First'

extension Second where T implements Droppable
	typealias Items = Array with T

	static function none(k Items) returns bool
		return k.count() == 0
	end 'none'

	function dflt(n bool = Self.none(Items.create(0))) returns bool
		return n
	end 'dflt'
end 'Second'

extension Third where T implements Equatable and Hashable and Copyable and Droppable
	typealias Items = Array with T
	typealias Keys = Set with T

	static let none = Items.create(0)
	static let same = Self.none == Self.none

	function copied(consumes n Items = Self.none.clone()) returns Items
		return n
	end 'copied'

	function read(consumes n Items = Self.none) returns Items
		return n
	end 'read'

	function keyed(n Count = Self.counted(Keys.create())) returns Count
		return n
	end 'keyed'

	static function counted(k Keys) returns Count
		return try k.count() as Count otherwise 0
	end 'counted'
end 'Third'

typealias Firsts = First with String

typealias Seconds = Second with String

typealias Thirds = Third with String

function main() returns ExitCode
	let third = Thirds.make()
	print("{Firsts.make().dflt()} {Seconds.make().dflt()} {Thirds.same}\n")
	print("{third.copied().count()} {third.read().count()} {third.keyed()} {third.own()}\n")
	return 0
end 'main'
```
```stdout
true true true
0 0 0 0
```
```exitcode
0
```

### A closure in a static let's value does not see the extension's `where`

<!-- test: error.a-closure-written-in-a-static-let-is-judged-without-the-extensions-where -->
It reads no member that needs the `where`, meets no bound with it and calls nothing through it: it has the type's
bounds alone.
```maxon
typealias Count = int(0 to 1000)

type Wrapper uses T
	var held = "w"

	static function make() returns Self
		return Self{}
	end 'make'
end 'Wrapper'

function sized(k Set with X) uses X returns Count where X implements Hashable and Equatable
	return try k.count() as Count otherwise 0
end 'sized'

extension Wrapper where T implements Hashable and Equatable and Copyable and Droppable
	typealias Items = Array with T
	typealias Keys = Set with T

	static let none = Items.create(0)
	static let give = function(x T) returns Items gives Self.none
	static let width = function() returns Count gives try sizeof(Keys) as Count otherwise 0
	static let count = function() returns Count gives sized(Keys.create())
	static let same = function(a T, b T) returns bool gives a == b
end 'Wrapper'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E4006: <fragment>:21:59: Type 'Wrapper' has no field named 'none' ('none' is available as a conditional extension where T implements Hashable and Equatable and Copyable and Droppable, but 'T' does not implement 'Hashable')
error E4006: <fragment>:22:63: Type 'Wrapper' has no field named 'Keys' ('Keys' is available as a conditional extension where T implements Hashable and Equatable and Copyable and Droppable, but 'T' does not implement 'Hashable')
error E3017: <fragment>:23:52: the type parameter 'T' is not known to be Equatable, which the type argument for 'X' must be: add the bound, 'T implements Equatable'
error E3017: <fragment>:23:52: the type parameter 'T' is not known to be Hashable, which the type argument for 'X' must be: add the bound, 'T implements Hashable'
error E4006: <fragment>:23:58: Type 'Wrapper' has no field named 'Keys' ('Keys' is available as a conditional extension where T implements Hashable and Equatable and Copyable and Droppable, but 'T' does not implement 'Hashable')
error E3005: <fragment>:24:60: Operator '==' requires type parameter 'T' to be constrained with 'where T is Equatable'
```

### A static let whose value names the parameter through an alias is one for each instance

<!-- test: conditional-extensions.a-static-let-that-names-the-parameter-through-an-alias-is-one-per-instance -->
A literal of a typealias of the type at its own parameters, and an operand of a comparison, name them as `Self{}`
does: the value is built for the instance that reads it, with that instance's conformances.
```maxon
typealias Count = int(0 to 1000)

interface Keyed
	function key() returns String
end 'Keyed'

interface Shown extends Copyable
	function show() returns String
end 'Shown'

type Frame
	export var shown as Shown

	static function create(consumes shown Shown) returns Self
		return Self{shown: shown}
	end 'create'
end 'Frame'

type Name implements Keyed
	var n = 1 as Count

	static function make() returns Self
		return Self{}
	end 'make'

	function key() returns String
		return "s"
	end 'key'
end 'Name'

type Wrapper uses T
	var held = "w"

	static function make() returns Self
		return Self{}
	end 'make'
end 'Wrapper'

extension Wrapper implements Shown where T implements Keyed
	typealias Me = Wrapper with T

	static let framed = Frame.create(Me{})

	function show() returns String
		return self.held.clone()
	end 'show'

	function reads() returns String
		return framed.shown.show()
	end 'reads'
end 'Wrapper'

type Typed uses T implements Shown where T implements Keyed
	typealias Me = Typed with T

	var held = "t"

	static let framed = Frame.create(Me{})

	static function make() returns Self
		return Self{}
	end 'make'

	function show() returns String
		return self.held.clone()
	end 'show'

	function reads() returns String
		return framed.shown.show()
	end 'reads'
end 'Typed'

type Arrays uses T
	var held = "a"

	static function make() returns Self
		return Self{}
	end 'make'
end 'Arrays'

extension Arrays where T implements Equatable and Hashable and Copyable and Droppable
	typealias Items = Array with T

	static let same = Items.create(0) == Items.create(0)
end 'Arrays'

typealias Names = Wrapper with Name

typealias Typeds = Typed with Name

typealias Strs = Arrays with String

function main() returns ExitCode
	print("{Names.make().reads()} {Names.framed.shown.show()} {Typeds.make().reads()} {Strs.same}\n")
	return 0
end 'main'
```
```stdout
w w t true
```
```exitcode
0
```

### A static let that is one for each instance is read through an instance that meets the `where`

<!-- test: error.a-static-let-that-is-one-per-instance-is-read-through-an-instance-that-meets-the-where -->
Through the type's own name nothing says which instance, and through one that fails the `where` there is none.
```maxon
typealias Count = int(0 to 1000)

interface Keyed
	function key() returns String
end 'Keyed'

interface Shown extends Copyable
	function show() returns String
end 'Shown'

type Frame
	export var shown as Shown

	static function create(consumes shown Shown) returns Self
		return Self{shown: shown}
	end 'create'
end 'Frame'

type Plain
	var n = 1 as Count

	static function make() returns Self
		return Self{}
	end 'make'
end 'Plain'

type Wrapper uses T
	var held = "w"

	static function make() returns Self
		return Self{}
	end 'make'
end 'Wrapper'

extension Wrapper implements Shown where T implements Keyed
	typealias Me = Wrapper with T

	static let framed = Frame.create(Me{})

	function show() returns String
		return self.held.clone()
	end 'show'
end 'Wrapper'

type Arrays uses T
	var held = "a"
end 'Arrays'

extension Arrays where T implements Equatable and Hashable and Copyable and Droppable
	typealias Items = Array with T

	static let same = Items.create(0) == Items.create(0)
end 'Arrays'

typealias Plains = Wrapper with Plain

function ofType() returns String
	return Wrapper.framed.shown.show()
end 'ofType'

function compared() returns bool
	return Arrays.same
end 'compared'

function failing() returns String
	return Plains.framed.shown.show()
end 'failing'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2056: <fragment>:59:9: 'Wrapper.framed' is one for each instance of 'Wrapper', since its value names the type's parameters, and nothing here says which: read it through an instance, as 'Items.framed' after `typealias Items = Wrapper with ...`
error E2056: <fragment>:63:9: 'Arrays.same' is one for each instance of 'Arrays', since its value names the type's parameters, and nothing here says which: read it through an instance, as 'Items.same' after `typealias Items = Arrays with ...`
error E4006: <fragment>:67:16: Type 'Wrapper' has no field named 'framed' ('framed' is available as a conditional extension where T implements Keyed, but 'Plain' does not implement 'Keyed')
```

### A static let that drops what only the `where` makes droppable needs the `where`

<!-- test: error.a-static-let-that-drops-what-only-the-where-makes-droppable-is-named-only-where-it-holds -->
`one` builds an array of `T` and drops it, which `Droppable` alone allows, and `again` names it.
```maxon
typealias Count = int(0 to 1000)

type Ticket
	var n = 1 as Count

	static function make() returns Self
		return Self{}
	end 'make'

	function close(destructs self)
		print("closed {self.n}\n")
	end 'close'
end 'Ticket'

type Wrapper uses T
	var held = "w"

	static function make() returns Self
		return Self{}
	end 'make'
end 'Wrapper'

extension Wrapper where T implements Droppable
	typealias Items = Array with T

	static let one = (Items.create(0), 1 as Count).1
	static let again = one
end 'Wrapper'

typealias Strs = Wrapper with String

typealias Tickets = Wrapper with Ticket

function main() returns ExitCode
	print("{Strs.one} {Strs.again}\n")
	print("{Tickets.one} {Tickets.again}\n")
	return 0
end 'main'
```
```maxoncstderr
error E4006: <fragment>:37:18: Type 'Wrapper' has no field named 'one' ('one' is available as a conditional extension where T implements Droppable, but 'Ticket' does not implement 'Droppable')
error E4006: <fragment>:37:32: Type 'Wrapper' has no field named 'again' ('again' is available as a conditional extension where T implements Droppable, but 'Ticket' does not implement 'Droppable')
```

### A call through an interface extension on a conformer whose conformance does not hold

<!-- test: error.a-call-on-a-conformer-that-fails-the-where-is-refused-as-the-conformance-is -->
The conformance that binds the associated type holds only under its `where`, so the refusal is that of the
conformance.
```maxon
typealias Count = int(0 to 1000)

interface Keyed
	function key() returns String
end 'Keyed'

type Box uses K where K implements Keyed
	export var item as K

	static function make(consumes item K) returns Self
		return Self{item: item}
	end 'make'

	function word() returns String
		return self.item.key()
	end 'word'
end 'Box'

type Name implements Keyed
	var text = "n"

	static function make() returns Self
		return Self{}
	end 'make'

	function key() returns String
		return self.text.clone()
	end 'key'
end 'Name'

type Plain
	var n = 1 as Count

	static function make() returns Self
		return Self{}
	end 'make'
end 'Plain'

type Wrapper uses T
	var held = "w"

	static function make() returns Self
		return Self{}
	end 'make'
end 'Wrapper'

typealias Names = Wrapper with Name
typealias Plains = Wrapper with Plain
interface Assoc uses I
	function get(n Count) returns I
end 'Assoc'

extension Wrapper implements Assoc with T where T implements Keyed
	function get(n Count) returns T
		panic("x")
	end 'get'
end 'Wrapper'

extension Assoc
	function its() returns Count
		return 1
	end 'its'
end 'Assoc'

function main() returns ExitCode
	let h = Plains.make().its()
	return 0
end 'main'
```
```maxoncstderr
error E3017: <fragment>:67:24: 'Wrapper with Plain' must be Assoc for 'Self', but the extension that says 'Wrapper' implements Assoc says it only where its type arguments meet its 'where', and those of 'Wrapper with Plain' do not: give it type arguments that do, or wrap it in a type of your own that implements Assoc
```

### Statics of extensions of several modules run at the conformances of the module that reads them

<!-- test: conditional-extensions.statics-run-at-the-conformances-of-the-module-that-reads-them -->
`two` and `three` each say `Plain` is `Keyed` in their own way, and each reads statics that the other modules
declare.
```maxon
// --- file: one/one.maxon
export typealias Count = int(0 to 1000)

export interface Keyed
	function key() returns String
end 'Keyed'

export type Box uses K where K implements Keyed
	export var item as K

	export static function make(consumes item K) returns Self
		return Self{item: item}
	end 'make'

	export function word() returns String
		return self.item.key()
	end 'word'
end 'Box'

export type Plain
	export var n = 1 as Count

	export static function make() returns Self
		return Self{}
	end 'make'
end 'Plain'

export type Wrapper uses T
	export var held = "w"

	export static function make() returns Self
		return Self{}
	end 'make'
end 'Wrapper'

extension Wrapper where T implements Keyed
	export typealias Direct = Box with T

	export static let w1 = sizeof(Direct)
	export static let say = function(b Direct) returns String gives b.word()
end 'Wrapper'

export typealias Plains = Wrapper with Plain

// --- file: two/two.maxon
extension one.Wrapper where T implements one.Keyed
	export typealias Second = Array with Direct

	export static let w2 = Self.w1
	export static let w5 = Self.say

	function count(s Second) returns one.Count
		return try s.count() as one.Count otherwise 0
	end 'count'
end 'Wrapper'

extension one.Plain implements one.Keyed
	function key() returns String
		return "two"
	end 'key'
end 'Plain'

export function f() returns String
	var s = one.Plains.Second.create(0)
	s.push(one.Box.make(one.Plain.make()))
	let say = one.Plains.w5
	return "{s.get(0).word()} {one.Plains.w2 > 0} {say(one.Box.make(one.Plain.make()))}"
end 'f'

// --- file: three/three.maxon
extension one.Plain implements one.Keyed
	function key() returns String
		return "three"
	end 'key'
end 'Plain'

extension one.Wrapper where T implements one.Keyed
	export static let mine = Self.say
end 'Wrapper'

export function f() returns String
	let say = one.Plains.mine
	let say2 = one.Plains.say
	return "{say(one.Box.make(one.Plain.make()))} {say2(one.Box.make(one.Plain.make()))}"
end 'f'

// --- file: main.maxon
function main() returns ExitCode
	print("{two.f()}\n{three.f()}\n")
	return 0
end 'main'
```
```stdout
two true two
three three
```
```exitcode
0
```

### A conformer binds the associated type to an instance that conforms conditionally

<!-- test: conditional-extensions.a-conformer-binds-an-associated-type-to-a-conditional-conformer -->
`Two` binds `Src`'s type to `Wrapper with P`, which is `Keyed` where `P` is, so the extension of `Src` over a
`Keyed` type is there for `Two with Name`.
```maxon
typealias Count = int(0 to 1000)

interface Keyed
	function key() returns String
end 'Keyed'

type Box uses K where K implements Keyed
	export var item as K

	static function make(consumes item K) returns Self
		return Self{item: item}
	end 'make'

	function word() returns String
		return self.item.key()
	end 'word'
end 'Box'

type Name implements Keyed
	var text = "n"

	static function make() returns Self
		return Self{}
	end 'make'

	function key() returns String
		return self.text.clone()
	end 'key'
end 'Name'

type Plain
	var n = 1 as Count

	static function make() returns Self
		return Self{}
	end 'make'
end 'Plain'

type Wrapper uses T
	var held = "w"

	static function make() returns Self
		return Self{}
	end 'make'
end 'Wrapper'

typealias Names = Wrapper with Name
typealias Plains = Wrapper with Plain
interface Src uses I
	function first() returns I
end 'Src'

extension Src where I implements Keyed
	typealias Bs = Array with (Box with I)
end 'Src'

extension Wrapper implements Src with T where T implements Keyed
	function first() returns T
		panic("no")
	end 'first'
end 'Wrapper'

type Two uses P implements Src with (Wrapper with P)
	var n = 1 as Count

	static function make() returns Self
		return Self{}
	end 'make'

	function first() returns Wrapper with P
		return Wrapper.make()
	end 'first'
end 'Two'

extension Wrapper implements Keyed where T implements Keyed
	function key() returns String
		return "wk"
	end 'key'
end 'Wrapper'

typealias TN = Two with Name
typealias TP = Two with Plain

function main() returns ExitCode
	var a = Names.Bs.create(0)
	a.push(Box.make(Name.make()))
	var c = TN.Bs.create(0)
	c.push(Box.make(Names.make()))
	print("{a.get(0).word()} {c.get(0).word()}\n")
	return 0
end 'main'
```
```stdout
n wk
```
```exitcode
0
```

### Typealiases of nested instances under a `where`

<!-- test: conditional-extensions.every-kind-of-type-argument-under-a-where -->
Arguments that name no parameter, an enum, a tuple, an interface and a nested conditional conformer among them,
stand beside ones that do, and each is used through an instance that fails the `where` where it needs none of it.
```maxon
typealias Count = int(0 to 1000)

interface Keyed
	function key() returns String
end 'Keyed'

type Plain
	var n = 1 as Count

	static function make() returns Self
		return Self{}
	end 'make'
end 'Plain'

type Wrapper uses T
	var held = "w"

	static function make() returns Self
		return Self{}
	end 'make'
end 'Wrapper'

typealias Plains = Wrapper with Plain
enum Color
	red
	blue
end 'Color'

interface Shown extends Copyable
	function show() returns String
end 'Shown'

type Pt implements Shown, Hashable, Equatable, Comparable
	var n = 1 as Count

	static function make() returns Self
		return Self{}
	end 'make'

	function show() returns String
		return "pt"
	end 'show'

	function hash() returns HashValue
		return 7
	end 'hash'

	function equals(other Pt) returns bool
		return n == other.n
	end 'equals'

	function compare(other Pt) returns Ordering
		return Ordering.equalTo
	end 'compare'
end 'Pt'

type Cv uses V where V implements Copyable
	export var v as Array with V

	static function make() returns Self
		return Self{v: Array.create(0)}
	end 'make'
end 'Cv'

type Frame
	var shown as Shown

	static function create(consumes shown Shown) returns Self
		return Self{shown: shown}
	end 'create'
end 'Frame'

type Late uses L where L implements Keyed
	var n = 1 as Count

	static function make() returns Self
		return Self{}
	end 'make'
end 'Late'

extension Wrapper where T implements Keyed
	typealias A1 = Set with (Array with String)
	typealias A2 = Set with Color
	typealias A3 = Map with (Pt, T)
	typealias A4 = Map with (Color, Array with T)
	typealias A5 = Set with Count
	typealias A7 = Cv with Color
	typealias A8 = Cv with (Array with String)
	typealias B1 = Late with Kid
	typealias B2 = Late with (Late with Kid)
	typealias B3 = Cv with Shown
	typealias B4 = Set with Pt
	typealias Tp = (String, Count)
	typealias B5 = Cv with Tp
	typealias B7 = Set with (Array with Color)

	static let s1 = sizeof(A1)
	static let s3 = Array.create(0) as Array with Color
	static let s4 = Color.red
	static let fr = Frame.create(Pt.make())
end 'Wrapper'

type Kid
	var n = 1 as Count
end 'Kid'

extension Kid implements Keyed
	function key() returns String
		return "kid"
	end 'key'
end 'Kid'

extension Late implements Keyed where L implements Keyed
	function key() returns String
		return "late"
	end 'key'
end 'Late'

function main() returns ExitCode
	var a1 = Plains.A1.create()
	var a2 = Plains.A2.create()
	var a3 = Plains.A3.create()
	var a4 = Plains.A4.create()
	var a5 = Plains.A5.create()
	var b4 = Plains.B4.create()
	var b7 = Plains.B7.create()
	let mA7 = Plains.A7.make()
	let mA8 = Plains.A8.make()
	let b1 = Plains.B1.make()
	let b2 = Plains.B2.make()
	let mB3 = Plains.B3.make()
	let mB5 = Plains.B5.make()
	print("{a1.count()} {a2.count()} {a3.count()} {a4.count()} {a5.count()} {b1.key()} {b2.key()} {b4.count()}{b7.count()} {mA7.v.count()}{mA8.v.count()}{mB3.v.count()}{mB5.v.count()}\n")
	return 0
end 'main'
```
```stdout
0 0 0 0 0 late late 00 0000
```
```exitcode
0
```
