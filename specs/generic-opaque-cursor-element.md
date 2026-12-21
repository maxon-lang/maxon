---
feature: generic-opaque-cursor-element
status: stable
keywords: [generics, type-parameter, ownership, iterable, for-in, cursor, dictionary]
category: type-system
---

# A `for … in self` whose element is the enclosing type's own parameter

## Documentation

The library's `extension Iterable` gives every conformer methods such as `containsWhere`, written as `for item in self`. For a
generic conformer, a `type Bag uses Element implements Iterable with (Element, BagIter)`, the loop's element is `current()`'s
result, a bare type parameter that the trip owns: it is released before the next trip begins, on the early exit out of the
middle of the loop and on the fall-through alike. N trips over a `String` element take N references and give N back.

The cursor may be named directly (`returns BagIter`) or through a `typealias` of a generic instance
(`typealias BagIter = BagIterator with Element`, then `returns BagIter`). Both spellings answer alike.

A `for … in` over a parameter held at a parameterized interface, whose cursor is itself an interface instance, compiles in a
generic type's method.

## Tests

### `containsWhere` on a generic conformer

The program the library's `containsWhere` runs over a user's generic conformer. `isBig(30)` is true, so the loop takes the early-exit path out
of the middle of the body — the trip's release has to happen on that exit as well as on the fall-through.

<!-- test: contains-on-a-generic-conformer -->
```maxon
typealias Int = int(i64.min to i64.max)

export type BagIter uses Element implements Iterator with Element
	var slot as Element

	static function create(v Element) returns Self where Element implements Copyable
		return Self{slot: v.clone()}
	end 'create'

	export function current() returns borrowed Element
		return slot
	end 'current'

	export function advance(mutates self) throws IterationError
		throw IterationError.exhausted
	end 'advance'
end 'BagIter'

type Bag uses Element implements Iterable with (Element, BagIter) where Element implements Copyable
	var slot as Element

	static function create(v Element) returns Self where Element implements Copyable
		return Self{slot: v.clone()}
	end 'create'

	export function createIterator() returns BagIter throws IterationError
		return BagIter.create(slot)
	end 'createIterator'
end 'Bag'

typealias IntBag = Bag with Int

function isBig(n Int) returns bool
	return n > 10
end 'isBig'

function main() returns ExitCode
	let b = IntBag.create(30)
	if b.containsWhere(isBig) 'yes'
		return 1
	end 'yes'
	return 0
end 'main'
```
```exitcode
1
```

### The same `containsWhere`, with the cursor named through an alias

The program above with ONE thing changed: the cursor is reached through
`typealias BagIter = BagIterator with Element` instead of by its own name. Nothing about what the loop OWNS
differs — the element is `current()`'s bare type parameter and is released per trip — so this
case and the one above must answer identically. It is `stdlib/List.maxon`'s spelling, so every program
whose cone reaches `extension Iterable` depends on it.

<!-- test: contains-through-an-aliased-cursor -->
```maxon
typealias Int = int(i64.min to i64.max)

export type BagIterator uses Element implements Iterator with Element
	var slot as Element

	static function create(v Element) returns Self where Element implements Copyable
		return Self{slot: v.clone()}
	end 'create'

	export function current() returns borrowed Element
		return slot
	end 'current'

	export function advance(mutates self) throws IterationError
		throw IterationError.exhausted
	end 'advance'
end 'BagIterator'

type Bag uses Element implements Iterable with (Element, BagIter) where Element implements Copyable
	export typealias BagIter = BagIterator with Element
	var slot as Element

	static function create(v Element) returns Self where Element implements Copyable
		return Self{slot: v.clone()}
	end 'create'

	export function createIterator() returns BagIter throws IterationError
		return BagIter.create(slot)
	end 'createIterator'
end 'Bag'

typealias IntBag = Bag with Int

function isBig(n Int) returns bool
	return n > 10
end 'isBig'

function main() returns ExitCode
	let b = IntBag.create(30)
	if b.containsWhere(isBig) 'yes'
		return 1
	end 'yes'
	return 0
end 'main'
```
```exitcode
1
```

### An aliased cursor over a MANAGED element, every trip

The aliased spelling's half of the refcount arithmetic, and the half a wrong release cannot hide in: five
trips take five references and give five back, on the fall-through exit. A missing release is exit 101 and a
surplus one frees the `String` the bag still holds.

<!-- test: aliased-cursor-releases-every-trip -->
```maxon
typealias Count = int(0 to u32.max)

export type BagIterator uses Element implements Iterator with Element
	var slot as Element
	var remaining as Count

	static function create(v Element, remaining Count) returns Self where Element implements Copyable
		return Self{slot: v.clone(), remaining: remaining}
	end 'create'

	export function current() returns borrowed Element
		return slot
	end 'current'

	export function advance(mutates self) throws IterationError
		if remaining <= 1 'atTheLast'
			throw IterationError.exhausted
		end 'atTheLast'
		remaining = remaining - 1
	end 'advance'
end 'BagIterator'

type Bag uses Element implements Iterable with (Element, BagIter) where Element implements Copyable
	export typealias BagIter = BagIterator with Element
	var slot as Element
	let repeats as Count

	static function create(v Element, repeats Count) returns Self where Element implements Copyable
		return Self{slot: v.clone(), repeats: repeats}
	end 'create'

	export function createIterator() returns BagIter throws IterationError
		return BagIter.create(slot, remaining: repeats)
	end 'createIterator'
end 'Bag'

typealias StrBag = Bag with String

function isEmpty(s String) returns bool
	return s.byteLength() == 0
end 'isEmpty'

function main() returns ExitCode
	let b = StrBag.create("a string long enough to be heap allocated", repeats: 5)
	if b.containsWhere(isEmpty) 'found'
		return 1
	end 'found'
	print("none of 5\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
none of 5
```

### The same body over a MANAGED element

`Bag with String` makes the per-trip `+1` a real reference. One retain per trip against one release per
trip is the whole of the contract: a missing release is exit 101, and a surplus one frees the `String` the
bag still holds.

<!-- test: contains-over-a-managed-element -->
```maxon
export type BagIter uses Element implements Iterator with Element
	var slot as Element

	static function create(v Element) returns Self where Element implements Copyable
		return Self{slot: v.clone()}
	end 'create'

	export function current() returns borrowed Element
		return slot
	end 'current'

	export function advance(mutates self) throws IterationError
		throw IterationError.exhausted
	end 'advance'
end 'BagIter'

type Bag uses Element implements Iterable with (Element, BagIter) where Element implements Copyable
	var slot as Element

	static function create(v Element) returns Self where Element implements Copyable
		return Self{slot: v.clone()}
	end 'create'

	export function createIterator() returns BagIter throws IterationError
		return BagIter.create(slot)
	end 'createIterator'
end 'Bag'

typealias StrBag = Bag with String

function isLong(s String) returns bool
	return s.byteLength() > 5
end 'isLong'

function main() returns ExitCode
	let b = StrBag.create("a string long enough to be heap allocated")
	if b.containsWhere(isLong) 'long'
		print("long\n")
		return 1
	end 'long'
	print("short\n")
	return 0
end 'main'
```
```exitcode
1
```
```stdout
long
```

### Every trip releases its own element

The arithmetic is the argument: N trips take N references and give N back, and the fall-through exit —
the one the early-return case above never reaches — is where the last of them is released. The predicate
matches nothing, so every trip runs.

<!-- test: every-trip-releases-its-own-element -->
```maxon
typealias Count = int(0 to u32.max)

export type BagIter uses Element implements Iterator with Element
	var slot as Element
	var remaining as Count

	static function create(v Element, remaining Count) returns Self where Element implements Copyable
		return Self{slot: v.clone(), remaining: remaining}
	end 'create'

	export function current() returns borrowed Element
		return slot
	end 'current'

	export function advance(mutates self) throws IterationError
		if remaining <= 1 'atTheLast'
			throw IterationError.exhausted
		end 'atTheLast'
		remaining = remaining - 1
	end 'advance'
end 'BagIter'

type Bag uses Element implements Iterable with (Element, BagIter) where Element implements Copyable
	var slot as Element
	let repeats as Count

	static function create(v Element, repeats Count) returns Self where Element implements Copyable
		return Self{slot: v.clone(), repeats: repeats}
	end 'create'

	export function createIterator() returns BagIter throws IterationError
		return BagIter.create(slot, remaining: repeats)
	end 'createIterator'
end 'Bag'

typealias StrBag = Bag with String

function isEmpty(s String) returns bool
	return s.byteLength() == 0
end 'isEmpty'

function main() returns ExitCode
	let b = StrBag.create("a string long enough to be heap allocated", repeats: 5)
	if b.containsWhere(isEmpty) 'found'
		return 1
	end 'found'
	print("none of 5\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
none of 5
```

### A `for … in` over a parameter held at a parameterized interface compiles

`source` is held at `Bag with (Element, Cursor with Element)`, a parameterized interface over the enclosing type's own
parameter, and the `for … in source` of `count` binds `current()`'s result, a bare type parameter. The declaration
compiles; the program never calls `count`, and prints the length of `items`.

<!-- test: a-cursor-over-a-parameter-held-at-a-parameterized-interface-runs -->

`count` loops over a parameter held at a parameterized interface, whose iterator is the interface `Cursor` with the same element type. A conformer of both is passed to it and `count` walks three elements through the witness tables, so the loop that the declaration alone only compiles runs.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Cursor uses Element
	function current() returns Element
	function advance(mutates self) throws IterationError
end 'Cursor'

interface Bag uses Element, Iter
	function createIterator() returns Iter throws IterationError
end 'Bag'

type Collector uses Element
	typealias ElementArray = Array with Element
	export typealias ElementCursor = Cursor with Element
	export typealias ElementBag = Bag with (Element, ElementCursor)
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function count(source ElementBag) returns Integer
		var n = 0 as Integer
		for item in source 'collect'
			n = try n + 1 otherwise panic("count overflow")
		end 'collect'
		return n
	end 'count'
end 'Collector'

type ThreeCursor implements Cursor with Integer
	var at as Integer

	static function create() returns Self
		return Self{at: 1}
	end 'create'

	function current() returns Integer
		return self.at
	end 'current'

	function advance(mutates self) throws IterationError
		if self.at == 3 'atTheLast'
			throw IterationError.exhausted
		end 'atTheLast'
		self.at = try self.at + 1 otherwise panic("cursor overflow")
	end 'advance'
end 'ThreeCursor'

type Three implements Bag with (Integer, ThreeCursor)
	static function create() returns Self
		return Self{}
	end 'create'

	function createIterator() returns ThreeCursor throws IterationError
		return ThreeCursor.create()
	end 'createIterator'
end 'Three'

typealias IntCollector = Collector with Integer

function main() returns ExitCode
	var c = IntCollector.create()
	c.items.push(7)
	print("{c.items.count()}\n")
	print("{c.count(Three.create())}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
3
```
