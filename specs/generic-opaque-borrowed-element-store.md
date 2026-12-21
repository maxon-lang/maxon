---
feature: generic-opaque-borrowed-element-store
status: stable
keywords: [generics, type-parameter, ownership, clone, array, container]
category: type-system
---

# Storing a BORROWED opaque type parameter into a container

## Documentation

A store into a container hands the container a value it owns. A value the frame owns (a parameter the method `consumes`, a
fresh value) is moved in. A borrowed value, an element read from another container, a field read or a `for` element, is
not the frame's to give up, so the store takes its `clone()`, which a shared generic body may call only under the bound
`where Element implements Copyable`. The borrow's owner still owns and releases the original, and the container releases
the copy: the source may be dropped first, the container may be dropped first, and a loop may take N of them.

A trivial instantiation pays nothing for the copy.

A borrowed value of a CONCRETE type stored into an `Array with <type parameter>` in a shared generic body is refused
(E3005). The body is checked once for every instantiation, so a concrete type named there is claimed of every one of them,
and `items.push("text")` stays a positioned error rather than becoming a `Bag with Int` storing a String.

## Tests

### A borrowed element read from another container is stored

The straight-line shape. `other`'s element is a borrow — `other` still owns it, and still releases it
— so the store takes its own reference through the descriptor. Both containers are destroyed at the
end of `main` and the record is freed exactly once, which a missing retain turns into a double free
and a missing release turns into exit 101.

<!-- test: a-borrowed-element-read-from-another-container-is-stored -->
```maxon
typealias Idx = int(0 to u64.max) implements ElementIndex

typealias Strs = Array with String

type Bag uses Element
	export typealias Items = Array with Element
	export var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function count() returns Idx
		return items.count()
	end 'count'

	function takeFirstOf(mutates self, other Items) where Element implements Copyable
		let borrowed = try other.get(0) otherwise 'getErr'
			panic("Bag.takeFirstOf: get(0) OOB — the caller passed a non-empty container")
		end 'getErr'
		items.push(borrowed.clone())
	end 'takeFirstOf'

	function at(i Idx) returns Element throws ArrayError where Element implements Copyable
		return try items.get(i).clone()
	end 'at'
end 'Bag'

typealias StrBag = Bag with String

function main() returns ExitCode
	var b = StrBag.create()
	var source = Strs.create(0)
	source.push("a borrowed string long enough to force a heap allocation")
	b.takeFirstOf(source)
	let stored = try b.at(0) otherwise return 1
	let original = source.get(0)
	print("{stored}\n")
	print("{original}\n")
	return try b.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```
```stdout
a borrowed string long enough to force a heap allocation
a borrowed string long enough to force a heap allocation
```

### The loop form copies every borrowed element

`stdlib/Array.maxon`'s `appendMemory` is this program: read element `i` out of a source the callee
does not own, and push it. Each iteration takes its own reference and each slot releases one.

<!-- test: the-loop-form-copies-every-borrowed-element -->
```maxon
typealias Idx = int(0 to u64.max) implements ElementIndex

typealias Strs = Array with String

type Bag uses Element
	export typealias Items = Array with Element
	export var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function count() returns Idx
		return items.count()
	end 'count'

	function copyFrom(mutates self, other Items) where Element implements Copyable
		let n = other.count()
		for i in 0 upto n 'copy'
			let value = other.get(i)
			items.push(value.clone())
		end 'copy'
	end 'copyFrom'

	function at(i Idx) returns Element throws ArrayError where Element implements Copyable
		return try items.get(i).clone()
	end 'at'
end 'Bag'

typealias StrBag = Bag with String

function main() returns ExitCode
	var b = StrBag.create()
	var source = Strs.create(0)
	source.push("the first copied string, long enough to force a heap allocation")
	source.push("the second copied string, long enough to force a heap allocation")
	source.push("the third copied string, long enough to force a heap allocation")
	b.copyFrom(source)
	let first = try b.at(0) otherwise return 1
	let last = try b.at(2) otherwise return 1
	print("{first}\n")
	print("{last}\n")
	return try b.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```
```stdout
the first copied string, long enough to force a heap allocation
the third copied string, long enough to force a heap allocation
```

### A hundred borrowed stores, so an unpaired retain is a hundred records

One borrowed element, a hundred slots. A reference taken per store and released per slot balances at
any N; one taken and never released is a hundred leaked records and exit 101, and one released twice
faults on the poison byte.

<!-- test: a-hundred-borrowed-stores-balance -->
```maxon
typealias Idx = int(0 to u64.max) implements ElementIndex

typealias Strs = Array with String

type Bag uses Element
	export typealias Items = Array with Element
	export var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function count() returns Idx
		return items.count()
	end 'count'

	function fillFrom(mutates self, other Items, times Idx) where Element implements Copyable
		var n = 0 as Idx
		while n < times 'fill'
			let value = try other.get(0) otherwise 'getErr'
				panic("Bag.fillFrom: get(0) OOB — the caller passed a non-empty container")
			end 'getErr'
			items.push(value.clone())
			n = n + 1
		end 'fill'
	end 'fillFrom'

	function at(i Idx) returns Element throws ArrayError where Element implements Copyable
		return try items.get(i).clone()
	end 'at'
end 'Bag'

typealias StrBag = Bag with String

function main() returns ExitCode
	var b = StrBag.create()
	var source = Strs.create(0)
	source.push("a repeated borrowed string long enough to force a heap allocation")
	b.fillFrom(source, times: 100)
	let middle = try b.at(50) otherwise return 1
	print("{middle}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a repeated borrowed string long enough to force a heap allocation
```

### A container dropped straight after the store releases what it took

The container is a LOCAL of the shared body and dies at the method's exit, before the borrow's owner
does. The reference it took is released by its own element walk there — so the source is intact
afterwards, and the record is freed once when the source itself goes.

<!-- test: a-container-dropped-after-the-store-releases-what-it-took -->
```maxon
typealias Idx = int(0 to u64.max)

typealias Strs = Array with String

type Bag uses Element
	export typealias Items = Array with Element
	export var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	// The scratch container never leaves this frame: it takes a reference at the store and releases it
	// at the method's exit, so the count it reports is the only thing that survives.
	function scratchCountOf(other Items) returns Idx where Element implements Copyable
		var scratch = Items.create(0)
		let borrowed = try other.get(0) otherwise 'getErr'
			panic("Bag.scratchCountOf: get(0) OOB — the caller passed a non-empty container")
		end 'getErr'
		scratch.push(borrowed.clone())
		return scratch.count()
	end 'scratchCountOf'
end 'Bag'

typealias StrBag = Bag with String

function main() returns ExitCode
	let b = StrBag.create()
	var source = Strs.create(0)
	source.push("a scratch-stored string long enough to force a heap allocation")
	let n = b.scratchCountOf(source)
	let survivor = source.get(0)
	print("{survivor}\n")
	return try n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```
```stdout
a scratch-stored string long enough to force a heap allocation
```

### A borrowed opaque FIELD read is stored

The other spelling the refusal named: a bare `T` field the record still owns. The record releases its
field and the container releases the slot, and they are two references to one String.

<!-- test: a-borrowed-opaque-field-read-is-stored -->
```maxon
typealias Idx = int(0 to u64.max) implements ElementIndex

type Bag uses Element
	typealias Items = Array with Element
	export var items as Items
	export var saved as Element

	static function of(value Element) returns Self where Element implements Copyable
		return Self{items: Items.create(0), saved: value.clone()}
	end 'of'

	function count() returns Idx
		return items.count()
	end 'count'

	function keepSaved(mutates self) where Element implements Copyable
		items.push(saved.clone())
	end 'keepSaved'

	function at(i Idx) returns Element throws ArrayError where Element implements Copyable
		return try items.get(i).clone()
	end 'at'
end 'Bag'

typealias StrBag = Bag with String

function main() returns ExitCode
	var b = StrBag.of("a saved field string long enough to force a heap allocation")
	b.keepSaved()
	b.keepSaved()
	let stored = try b.at(1) otherwise return 1
	print("{stored}\n")
	return try b.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```
```stdout
a saved field string long enough to force a heap allocation
```

### A trivial element's borrowed store is inert

The identical body at `Bag with Num`. `retainFunc@64` and `destroyFunc@40` are both the zero word for
an argument that owns no record, so the store costs a load and the container's walk releases nothing
— and the answer is the element that was copied across.

<!-- test: a-trivial-elements-borrowed-store-is-inert -->
```maxon
typealias Idx = int(0 to u64.max) implements ElementIndex

typealias Num = int(0 to 1000)

typealias Nums = Array with Num

type Bag uses Element
	export typealias Items = Array with Element
	export var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function count() returns Idx
		return items.count()
	end 'count'

	function copyFrom(mutates self, other Items) where Element implements Copyable
		let n = other.count()
		for i in 0 upto n 'copy'
			let value = other.get(i)
			items.push(value.clone())
		end 'copy'
	end 'copyFrom'

	function at(i Idx) returns Element throws ArrayError where Element implements Copyable
		return try items.get(i).clone()
	end 'at'
end 'Bag'

typealias NumBag = Bag with Num

function main() returns ExitCode
	var b = NumBag.create()
	var source = Nums.create(0)
	source.push(4 as Num)
	source.push(7 as Num)
	b.copyFrom(source)
	let second = try b.at(1) otherwise return 1
	return try second as ExitCode otherwise panic("second is not an exit code")
end 'main'
```
```exitcode
7
```

### The borrow's owner may be destroyed first

The source container is dropped before the bag is. The reference the store took is the bag's own, so
the element survives its original owner and prints after it is gone.

<!-- test: the-borrows-owner-may-be-destroyed-first -->
```maxon
typealias Idx = int(0 to u64.max) implements ElementIndex

typealias Strs = Array with String

type Bag uses Element
	export typealias Items = Array with Element
	export var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function count() returns Idx
		return items.count()
	end 'count'

	function takeFirstOf(mutates self, other Items) where Element implements Copyable
		let borrowed = try other.get(0) otherwise 'getErr'
			panic("Bag.takeFirstOf: get(0) OOB — the caller passed a non-empty container")
		end 'getErr'
		items.push(borrowed.clone())
	end 'takeFirstOf'

	function at(i Idx) returns Element throws ArrayError where Element implements Copyable
		return try items.get(i).clone()
	end 'at'
end 'Bag'

typealias StrBag = Bag with String

function filled() returns StrBag
	var b = StrBag.create()
	var source = Strs.create(0)
	source.push("an outliving string long enough to force a heap allocation")
	b.takeFirstOf(source)
	return b
end 'filled'

function main() returns ExitCode
	let b = filled()
	let stored = try b.at(0) otherwise return 1
	print("{stored}\n")
	return try b.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```
```stdout
an outliving string long enough to force a heap allocation
```

### A borrowed CONCRETE value is refused

A concrete value stored into the container of a shared body is refused as a TYPE answer rather than an
ownership one: the body is checked once for every instantiation, so the String literal written in it is claimed of every
`Bag`, though a `Bag with Int` would store it.

<!-- test: error.a-borrowed-concrete-value-is-refused -->
```maxon
typealias Idx = int(0 to u64.max)

type Bag uses Element
	typealias Items = Array with Element
	export var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function count() returns Idx
		return items.count()
	end 'count'

	function pushLiteral()
		items.push("a concrete literal written inside a shared generic body")
	end 'pushLiteral'
end 'Bag'

typealias StrBag = Bag with String

function main() returns ExitCode
	var b = StrBag.create()
	b.pushLiteral()
	return try b.count() as ExitCode otherwise panic("a small count")
end 'main'
```
```maxoncstderr
error E3005: <fragment>:17:9: argument type mismatch for 'value': expected 'Element', got 'String': one body serves every instantiation, so a concrete type named here is claimed of every 'with' in the program — true of at most one of them. Pass a value of the parameter's own type, or make the call from a concrete instantiation, where the type argument is known
```
