---
feature: interfaces
status: stable
keywords: [interface, implements, with, uses, self, method, conformance]
category: type-system
---

# Interfaces

## Documentation

Interfaces define a set of methods that types can implement. They provide a form of interface-based polymorphism.

### Interface Declaration

Interfaces are declared with the `interface` keyword and contain method signatures:

```maxon
interface Hashable
	function hash() returns HashValue
end 'Hashable'
```

Method signatures in interfaces have an implicit `self` parameter of type `Self` (the conforming type). You don't declare `self` - it's automatic.

### Type Conformance

Types declare conformance to interfaces using the `implements` keyword:

```maxon
typealias Score = int(i64.min to i64.max)

type Point implements Hashable
	var x as Score
	var y as Score
end 'Point'
```

A type can conform to multiple interfaces:

```maxon
typealias Score = int(i64.min to i64.max)

type Point implements Hashable, Equatable
	var x as Score
	var y as Score
end 'Point'
```

### Method Implementation

Methods implementing interface requirements are defined **inside the type body** using `function methodName(params)` syntax. The interface prefix explicitly declares which interface the method implements. The `self` parameter is implicit:

```maxon
typealias Score = int(i64.min to i64.max)

type Point implements Hashable
	var x as Score
	var y as Score

	function hash() returns HashValue
		return x + y * 31
	end 'hash'
end 'Point'
```

Inside method bodies, you can access type fields directly without `self.` prefix:
- `x` resolves to `self.x`
- `y` resolves to `self.y`

You can still use `self.field` explicitly if needed, especially when a parameter shadows a field name.

Non-interface methods (methods that don't implement any interface) use simple `function methodName(params)` syntax without a prefix:

```maxon
typealias Score = int(i64.min to i64.max)

type Point
	var x as Score
	var y as Score

	export function getX() returns Score
		return x
	end 'getX'
end 'Point'
```

### Calling Methods

Methods are called using the method call syntax - `instance.method()`:

```maxon
let p = Point.create(10, y: 20)

let h = p.hash()
```

The method receives the instance as an implicit first parameter. Fields are accessed directly by name within the method body.

### Self Type

The `Self` type in interface signatures represents the conforming type:

```maxon
typealias Score = int(i64.min to i64.max)

interface Cloneable
	function clone() returns Self
end 'Cloneable'

type Point implements Cloneable
	let x as Score
	let y as Score

	function clone() returns Point
		return Point{x: x, y: y}
	end 'clone'
end 'Point'
```

### Associated Types

Interfaces can declare associated types with `uses`. Structs bind concrete types with `with`:

```maxon
typealias Score = int(i64.min to i64.max)

interface Container uses Element
	function get(index Score) returns Element
end 'Container'

typealias Int = int(i64.min to i64.max)

typealias InternalIntArray = Array with Int

type IntArray implements Container with Score
	let data as InternalIntArray

	function get(index Score) returns Score
		return try data.get(index) otherwise 0
	end 'get'
end 'IntArray'
```

See the [Associated Types](associated-types.md) spec for full documentation.

### Partial Implementation Error

A type must implement **all** methods from interfaces it conforms to. Partial implementation is an error:

```maxon
typealias Score = int(i64.min to i64.max)

interface TwoMethods
	function first() returns Score
	function second() returns Score
end 'TwoMethods'

type Incomplete implements TwoMethods
	function first() returns Score
		return 1
	end 'first'
// Missing: TwoMethods.second()
end 'Incomplete'
```

This produces a compiler error listing all missing methods.

### Standard Library Interfaces

The standard library (`stdlib/interfaces.maxon`) defines commonly used interfaces that are automatically imported when referenced:

- **Hashable** - Types that can be hashed to an integer: `returns int`
- **Equatable** - Types that can be compared for equality: `returns bool`
- **Comparable** - Types that can be ordered: `returns Ordering`
- **Cloneable** - Types that can be copied: `returns Self`
- **Iterable** - Types that can be iterated over (used by for-in loops):
  - Uses `Element` associated type
  - `returns Element throws IterationError`

The `Iterator` type in `stdlib/iter/iterator.maxon` conforms to `Iterable` and is used by `for` loops with `range()`.

### Example

```maxon
typealias Score = int(i64.min to i64.max)

type Point implements Hashable
	var x as Score
	var y as Score

	function hash() returns HashValue
		return x + y * 31
	end 'hash'

	static function create(x Score, y Score) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

function main() returns ExitCode
	let p = Point.create(10, y: 20)
	let h = p.hash()
	print("{h}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
630
```


## Tests

<!-- test: basic-interface -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Point implements Hashable
	var x as Integer
	var y as Integer

	function hash() returns HashValue
		return try x + y * 31 otherwise panic("out of range")
	end 'hash'

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

function main() returns ExitCode
	let p = Point.create(10, y: 20)
	print("{p.hash()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
630
```


<!-- test: multiple-methods -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Describable
	function describe() returns Integer
	function value() returns Integer
end 'Describable'

type Counter implements Describable
	let count as Integer

	function describe() returns Integer
		return try 50 + count otherwise panic("out of range")
	end 'describe'

	function value() returns Integer
		return count
	end 'value'

	static function create(count Integer) returns Self
		return Self{count: count}
	end 'create'
end 'Counter'

function main() returns ExitCode
	let c = Counter.create(12)
	return try c.describe() + c.value() otherwise panic("out of range")
end 'main'
```
```exitcode
74
```


<!-- test: method-with-params -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Calculator
	function add(n Integer) returns Integer
end 'Calculator'

type Accumulator implements Calculator
	let total as Integer

	function add(n Integer) returns Integer
		return try total + n otherwise panic("out of range")
	end 'add'

	static function create(total Integer) returns Self
		return Self{total: total}
	end 'create'
end 'Accumulator'

function main() returns ExitCode
	let acc = Accumulator.create(10)
	return try acc.add(5) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
15
```


<!-- test: multiple-interfaces -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Point implements Hashable, Equatable
	var x as Integer
	var y as Integer

	function hash() returns HashValue
		return try x + y otherwise panic("out of range")
	end 'hash'

	function equals(other Point) returns bool
		if x == other.x and y == other.y 'c1'
			return true
		end 'c1'
		return false
	end 'equals'

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

function main() returns ExitCode
	let p1 = Point.create(3, y: 4)
	let p2 = Point.create(3, y: 4)
	print("{p1.hash()} {p1.equals(p2)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 true
```

<!-- test: self-return-type -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Movable
	function move(dx Integer, dy Integer) returns Self
end 'Movable'

type Point implements Movable
	export var x as Integer
	export var y as Integer

	function move(dx Integer, dy Integer) returns Point
		return Point{x: try x + dx otherwise panic("out of range"), y: try y + dy otherwise panic("out of range")}
	end 'move'

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

function main() returns ExitCode
	let p = Point.create(10, y: 20)
	let p2 = p.move(5, dy: 10)
	return try p2.x + p2.y otherwise panic("out of range")
end 'main'
```
```exitcode
45
```


<!-- test: method-call-syntax -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Incrementable
	function inc() returns Integer
end 'Incrementable'

type Value implements Incrementable
	let n as Integer

	function inc() returns Integer
		return try n + 1 otherwise panic("out of range")
	end 'inc'

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Value'

function main() returns ExitCode
	let v = Value.create(41)
	return try v.inc() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: partial-implementation-error -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface ThreeMethods
	function one() returns Integer
	function two() returns Integer
	function three() returns Integer
end 'ThreeMethods'

type Incomplete implements ThreeMethods
	let value as Integer

	function one() returns Integer
		return 1
	end 'one'
end 'Incomplete'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/interfaces/partial-implementation-error.maxon:11:6: Partial interface implementation: type 'Incomplete' is missing 2 method(s):
  - two() returns Integer
  - three() returns Integer
```


<!-- test: non-interface-method -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Calculator
	var value as Integer

	function double() returns Integer
		return try value * 2 otherwise panic("out of range")
	end 'double'

	function triple() returns Integer
		return try value * 3 otherwise panic("out of range")
	end 'triple'

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Calculator'

function main() returns ExitCode
	let c = Calculator.create(7)
	return try c.double() + c.triple() otherwise panic("out of range")
end 'main'
```
```exitcode
35
```


<!-- test: transitive-interface-validation -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface BaseInterface
	function baseMethod() returns Integer
end 'BaseInterface'

interface DerivedInterface extends BaseInterface
	function derivedMethod() returns Integer
end 'DerivedInterface'

// IncompleteType is missing baseMethod from BaseInterface
type IncompleteType implements DerivedInterface
	let value as Integer

	function derivedMethod() returns Integer
		return value
	end 'derivedMethod'
end 'IncompleteType'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/interfaces/transitive-interface-validation.maxon:14:6: Partial interface implementation: type 'IncompleteType' is missing 1 method(s):
  - baseMethod() returns Integer (from BaseInterface)
```


<!-- test: transitive-interface-complete -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface BaseInterface
	function baseMethod() returns Integer
end 'BaseInterface'

interface DerivedInterface extends BaseInterface
	function derivedMethod() returns Integer
end 'DerivedInterface'

// CompleteType implements all methods from both interfaces
type CompleteType implements DerivedInterface
	let value as Integer

	function baseMethod() returns Integer
		return value
	end 'baseMethod'

	function derivedMethod() returns Integer
		return try value * 2 otherwise panic("out of range")
	end 'derivedMethod'

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'CompleteType'

function main() returns ExitCode
	let t = CompleteType.create(21)
	return try t.baseMethod() + t.derivedMethod() otherwise panic("out of range")
end 'main'
```
```exitcode
63
```

### A conformance argument in parentheses is a USE of the alias it names

`implements I with (A)` and `implements I with A` are the same binding written two ways, so both
must count as a reference for the unused-typealias check. They did not: the parenthesized arm was
read by a brace-skipper while the bare arm went through the type-reference reader that records the
use, so an alias named ONLY inside the parentheses was reported unused and a legal program was
refused. `stdlib/helpers/string/views.maxon` uses the parenthesized form three times.

Here `Slot` is named nowhere but the conformance argument.

<!-- test: parenthesized-conformance-arg-is-a-use -->
```maxon
typealias Index = int(0 to 100)

typealias Slot = int(0 to 100)

interface Container uses Element
	function size() returns Index
end 'Container'

type Holder implements Container with (Slot)
	export var n as Index

	static function create(n Index) returns Self
		return Self{n: n}
	end 'create'

	function size() returns Index
		return self.n
	end 'size'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create(7)
	return h.size()
end 'main'
```
```exitcode
7
```

<!-- test: error.mismatched-interface-end-label -->
A label written after `end` must repeat the interface's name.
```maxon
typealias Coord = int(0 to 100)

interface Sized
	function size() returns Coord
end 'Size'

type Box implements Sized
	export var n as Coord

	static function create(n Coord) returns Self
		return Self{n: n}
	end 'create'

	function size() returns Coord
		return n
	end 'size'
end 'Box'

function main() returns ExitCode
	let b = Box.create(7)
	return b.size()
end 'main'
```
```maxoncstderr
error E2008: <fragment>:6:1: Mismatched end label: expected 'Sized', got 'Size'
```

<!-- test: a-struct-literal-stores-a-conformer-into-an-interface-typed-field -->
A field declared at an interface type is filled straight from a conformer's value: the struct literal is
the widening site, so the stored value carries the conformer's witness and dispatches through it.
```maxon
typealias Tally = int(0 to u64.max)

interface Shape
	function area() returns Tally
end 'Shape'

type Square implements Shape
	var side as Tally

	static function create(side Tally) returns Self
		return Self{side: side}
	end 'create'

	function area() returns Tally
		return try self.side * self.side otherwise panic("out of range")
	end 'area'
end 'Square'

type Holder
	export var shape as Shape

	static function create(side Tally) returns Self
		return Self{shape: Square.create(side)}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let holder = Holder.create(3)
	print("{holder.shape.area()}\n")
	return 0
end 'main'
```
```stdout
9
```

<!-- test: an-assignment-replaces-an-interface-typed-field-with-another-conformer -->
An assignment is a widening site too, and it may store a DIFFERENT conformer than the one the field held:
the old value is released through its own witness and the new one dispatches through its own.
```maxon
typealias Tally = int(0 to u64.max)

interface Shape
	function area() returns Tally
end 'Shape'

type Square implements Shape
	var side as Tally

	static function create(side Tally) returns Self
		return Self{side: side}
	end 'create'

	function area() returns Tally
		return try self.side * self.side otherwise panic("out of range")
	end 'area'
end 'Square'

type Strip implements Shape
	var length as Tally

	static function create(length Tally) returns Self
		return Self{length: length}
	end 'create'

	function area() returns Tally
		return self.length
	end 'area'
end 'Strip'

type Holder
	export var shape as Shape

	static function create(side Tally) returns Self
		return Self{shape: Square.create(side)}
	end 'create'

	function useStrip(mutates self, length Tally)
		self.shape = Strip.create(length)
	end 'useStrip'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.create(3)
	print("{holder.shape.area()}\n")
	holder.useStrip(5)
	print("{holder.shape.area()}\n")
	return 0
end 'main'
```
```stdout
9
5
```
