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
