---
feature: generic-opaque-element-borrow-liveness
status: selfhosted
keywords: [borrow, counted, generic, type parameter, opaque, element, use-after-free, liveness]
category: memory
---
# A read of an OPAQUE element is counted in a shared generic body

## Documentation

`specs/borrow-liveness.md` pins counted reads of a CONCRETE managed element. This file pins the same
rule over the element a shared generic body cannot name — a `typeParameter`. The body is compiled once
for every instantiation, and every `get` in it takes its own reference to the element it hands back, so
a later `set` that releases the slot's occupant leaves the value already read intact:

```text
let a = try managed.get(0) otherwise panic("oob")   // a holds its own reference to slot 0's record
let b = try managed.get(1) otherwise panic("oob")
try managed.set(0, value: b) otherwise panic("oob") // releases the slot's reference; a still holds one
try managed.set(1, value: a) otherwise panic("oob") // … and stores it
```

A swap, a rotate or a compaction built from `get` + `set` is therefore correct for a managed element
and for a trivial one alike.

The programs that declare the body of a library container over its raw `__ManagedMemory` are library-tier
cases. The rest are user programs: a write nested in another's arguments, and the generic `Box` bodies,
whose element reads reach an `Array with T` through its public methods.

## Tests

<!-- test: a-swap-through-get-and-set-keeps-both-elements -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
### A swap built from get + set keeps the element it is mid-way through moving
The first `set` releases the slot holding the record `a` read; `a` holds its own reference, so the
second `set` stores a live record.
```maxon
type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'

	function rotateFirstTwo()
		let a = try managed.get(0) otherwise panic("oob")
		let b = try managed.get(1) otherwise panic("oob")
		try managed.set(0, value: b) otherwise panic("oob")
		try managed.set(1, value: a) otherwise panic("oob")
	end 'rotateFirstTwo'
end 'Array'

typealias StrArray = Array with String

function main() returns ExitCode
	let a = StrArray.create(0)
	a.push("alpha {40 + 2} value long enough for a heap record")
	a.push("beta {40 + 2} value long enough for a heap record")
	a.rotateFirstTwo()
	print("{try a.get(0) otherwise "?"}\n")
	print("{try a.get(1) otherwise "?"}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
beta 42 value long enough for a heap record
alpha 42 value long enough for a heap record
```

<!-- test: a-three-way-rotate-through-get-and-set-keeps-every-element -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
### … and a three-way rotate is the same write, one slot further
Each of the first two writes releases a record that a later write stores.
```maxon
type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'

	function rotateThree()
		let a = try managed.get(0) otherwise panic("oob")
		let b = try managed.get(1) otherwise panic("oob")
		let c = try managed.get(2) otherwise panic("oob")
		try managed.set(0, value: c) otherwise panic("oob")
		try managed.set(1, value: a) otherwise panic("oob")
		try managed.set(2, value: b) otherwise panic("oob")
	end 'rotateThree'
end 'Array'

typealias StrArray = Array with String

function main() returns ExitCode
	let a = StrArray.create(0)
	a.push("alpha {40 + 2} value long enough for a heap record")
	a.push("beta {40 + 2} value long enough for a heap record")
	a.push("gamma {40 + 2} value long enough for a heap record")
	a.rotateThree()
	print("{try a.get(0) otherwise "?"}\n")
	print("{try a.get(1) otherwise "?"}\n")
	print("{try a.get(2) otherwise "?"}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
gamma 42 value long enough for a heap record
alpha 42 value long enough for a heap record
beta 42 value long enough for a heap record
```

<!-- test: an-element-displaced-by-a-set-stays-readable -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
### An element the write DISPLACES stays readable even when nothing stores it back
The value written comes from a DIFFERENT container; the write releases the slot's occupant, and the
`return` hands back the reference `a` took.
```maxon
type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'

	function readThenDisplace(other Self) returns Element
		let a = try managed.get(0) otherwise panic("oob")
		let v = try other.managed.get(0) otherwise panic("oob")
		try managed.set(0, value: v) otherwise panic("oob")
		return a
	end 'readThenDisplace'
end 'Array'

typealias StrArray = Array with String

function main() returns ExitCode
	let a = StrArray.create(0)
	a.push("alpha {40 + 2} value long enough for a heap record")
	let b = StrArray.create(0)
	b.push("beta {40 + 2} value long enough for a heap record")
	print("{a.readThenDisplace(b)}\n")
	print("{try a.get(0) otherwise "?"}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
alpha 42 value long enough for a heap record
beta 42 value long enough for a heap record
```

<!-- test: the-bare-spelling-swaps-the-same-way -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
### … and the BARE spelling is the same write, which is the spelling `stdlib/Array.maxon` uses
`get(0)` and `set(0, …)` with no receiver written at all count the element exactly as the
`managed.`-prefixed spelling does.
```maxon
type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'

	function rotateBare()
		let a = try get(0) otherwise panic("oob")
		let b = try get(1) otherwise panic("oob")
		try set(0, value: b) otherwise panic("oob")
		try set(1, value: a) otherwise panic("oob")
	end 'rotateBare'
end 'Array'

typealias StrArray = Array with String

function main() returns ExitCode
	let a = StrArray.create(0)
	a.push("alpha {40 + 2} value long enough for a heap record")
	a.push("beta {40 + 2} value long enough for a heap record")
	a.rotateBare()
	print("{try a.get(0) otherwise "?"}\n")
	print("{try a.get(1) otherwise "?"}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
beta 42 value long enough for a heap record
alpha 42 value long enough for a heap record
```

<!-- test: a-trivial-instantiation-of-the-swap-body-runs -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
### The same shared body at a trivial instantiation
`Array with <ranged int>` runs the body the `Array with String` instantiation runs; the element is a
bare word, and the swap answers the same way.
```maxon
typealias Small = int(0 to 100)

type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'

	function rotateFirstTwo()
		let a = try managed.get(0) otherwise panic("oob")
		let b = try managed.get(1) otherwise panic("oob")
		try managed.set(0, value: b) otherwise panic("oob")
		try managed.set(1, value: a) otherwise panic("oob")
	end 'rotateFirstTwo'
end 'Array'

typealias SmallArray = Array with Small

function main() returns ExitCode
	let a = SmallArray.create(0)
	a.push(7)
	a.push(9)
	a.rotateFirstTwo()
	print("{try a.get(0) otherwise 0} {try a.get(1) otherwise 0}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9 7
```

<!-- test: a-set-fed-from-another-container-stores-a-live-record -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
### A write of ONE storage fed from ANOTHER
This is the shape `stdlib/Array.maxon:234`'s `appendMemory` is.
```maxon
type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'

	function setFrom(other Self)
		let v = try other.managed.get(0) otherwise panic("oob")
		try managed.set(0, value: v) otherwise panic("oob")
	end 'setFrom'
end 'Array'

typealias StrArray = Array with String

function main() returns ExitCode
	let a = StrArray.create(0)
	a.push("alpha {40 + 2} value long enough for a heap record")
	let b = StrArray.create(0)
	b.push("beta {40 + 2} value long enough for a heap record")
	a.setFrom(b)
	print("{try a.get(0) otherwise "?"}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
beta 42 value long enough for a heap record
```

<!-- test: an-opaque-element-stored-elsewhere-survives-its-source-shortened -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
### An element read, stored elsewhere, and then its source shortened
The element is read, used to write a DIFFERENT storage, and never named again before `managed`
itself is shortened.
```maxon
type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'

	function moveFirstInto(other Self)
		let a = try managed.get(0) otherwise panic("oob")
		try other.managed.set(0, value: a) otherwise panic("oob")
		try managed.setLength(0) otherwise panic("length")
	end 'moveFirstInto'
end 'Array'

typealias StrArray = Array with String

function main() returns ExitCode
	let a = StrArray.create(0)
	a.push("alpha {40 + 2} value long enough for a heap record")
	let b = StrArray.create(0)
	b.push("beta {40 + 2} value long enough for a heap record")
	a.moveFirstInto(b)
	print("{a.count()} {try b.get(0) otherwise "?"}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0 alpha 42 value long enough for a heap record
```

<!-- test: an-element-moved-down-to-a-lower-slot-stays-live -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
### The loop SORTING rests on — `set(w, value: get(i))` through a name
`stdlib/helpers/sort/driftQuicksort.maxon:59-61`, `:103-104` and every `mergeSort.maxon` merge
step are this loop: read the element at `i`, write it down to `w`. The read holds its own reference,
so even `w == i` stores a live record.
```maxon
typealias Small = int(0 to 100)

type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'

	function compactDown(hi Small)
		var w = 0 as Small
		var i = 0 as Small
		while i < hi 'scan'
			let v = try managed.get(i) otherwise panic("oob")
			try managed.set(w, value: v) otherwise panic("oob")
			w = w + 1
			i = i + 1
		end 'scan'
	end 'compactDown'
end 'Array'

typealias StrArray = Array with String

function main() returns ExitCode
	let a = StrArray.create(0)
	a.push("alpha {40 + 2} value long enough for a heap record")
	a.push("beta {40 + 2} value long enough for a heap record")
	a.compactDown(2)
	print("{try a.get(0) otherwise "?"} {try a.get(1) otherwise "?"}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
alpha 42 value long enough for a heap record beta 42 value long enough for a heap record
```

<!-- test: a-push-of-the-containers-own-element-keeps-both-slots-live -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
### … and so is appending an element the container already holds
`push` adds a slot and destroys nothing, so the array simply gains a second reference to what it
already owned. `stdlib/Array.maxon:235`'s `appendMemory` is this write.
```maxon
type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'

	function copyFirst()
		let a = try managed.get(0) otherwise panic("oob")
		push(a)
	end 'copyFirst'
end 'Array'

typealias StrArray = Array with String

function main() returns ExitCode
	let a = StrArray.create(0)
	a.push("alpha {40 + 2} value long enough for a heap record")
	a.copyFirst()
	print("{a.count()} {try a.get(1) otherwise "?"}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 alpha 42 value long enough for a heap record
```

<!-- test: a-write-nested-inside-another-writes-arguments -->
### A container write NESTED in another's arguments happens FIRST
The `pop` inside `set`'s argument list runs before the `set`, and the `set` releases the record
`borrowed` read, which `borrowed` still holds.
```maxon
function main() returns ExitCode
	var xs = ["alpha {40 + 2} value long enough for a heap record", "beta {40 + 2} value long enough for a heap record"]
	var ys = ["gamma {40 + 2} value long enough for a heap record"]
	let borrowed = (try xs.get(0) otherwise panic("oob")).clone()
	try xs.set(0, value: try ys.pop() otherwise "z") otherwise panic("oob")
	print("{borrowed}\n")
	print("{try xs.get(0) otherwise "?"} {ys.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
alpha 42 value long enough for a heap record
gamma 42 value long enough for a heap record 0
```

<!-- test: a-trivial-element-container-is-untouched -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
### The trivial-element control
An `Array with <ranged int>` element owns no heap, so an element read is a bare word that no write
can affect.
```maxon
typealias Small = int(0 to 100)

type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'
end 'Array'

typealias SmallArray = Array with Small

function main() returns ExitCode
	let a = SmallArray.create(0)
	a.push(7)
	a.push(9)
	let x = try a.get(0) otherwise 0
	let y = try a.get(1) otherwise 0
	try a.set(0, value: y) otherwise panic("oob")
	try a.set(1, value: x) otherwise panic("oob")
	print("{try a.get(0) otherwise 0}{try a.get(1) otherwise 0}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
97
```

<!-- test: an-opaque-element-argument-survives-the-callee-clearing-its-source -->
### An element read straight into an argument survives the callee clearing the array it came from
`clearThenKeep` empties `self.items` and then returns its parameter; the argument holds its own
reference to the element, so what comes back is the record that was read.
```maxon
type Box uses T
	export typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function add(mutates self, item T) where T implements Copyable
		items.push(item.clone())
	end 'add'

	function size() returns Count
		return items.count()
	end 'size'

	function clearThenKeep(mutates self, item T) returns T where T implements Copyable
		self.items.clear()
		return item.clone()
	end 'clearThenKeep'

	function firstAfterClear(mutates self) returns T where T implements Copyable
		return clearThenKeep((try self.items.get(0) otherwise panic("oob")).clone())
	end 'firstAfterClear'
end 'Box'

typealias StrBox = Box with String

function main() returns ExitCode
	var b = StrBox.create()
	b.add("alpha {40 + 2} value long enough for a heap record")
	let kept = b.firstAfterClear()
	print("[{kept}] {b.size()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[alpha 42 value long enough for a heap record] 0
```

<!-- test: an-opaque-for-element-survives-a-method-clearing-the-source -->
<!-- skip: language difference: a loop holds the collection it walks (README, Where it differs from Maxon: `for` loops) -->
### An opaque `for` element survives a method that clears the array the loop walks
The body clears `self.items` before it stores `item`; the element holds its own reference, and the
clear ends the loop, so only the first element is stored.
```maxon
type Box uses T
	export typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function add(item T)
		items.push(item)
	end 'add'

	function size() returns Count
		return items.count()
	end 'size'

	function wipe()
		self.items.clear()
	end 'wipe'

	function collectWhileWiping() returns Items
		let seen = Items.create(0)
		for item in self.items 'scan'
			wipe()
			seen.push(item)
		end 'scan'
		return seen
	end 'collectWhileWiping'
end 'Box'

typealias StrBox = Box with String

function main() returns ExitCode
	let b = StrBox.create()
	b.add("alpha {40 + 2} value long enough for a heap record")
	b.add("beta {40 + 2} value long enough for a heap record")
	let seen = b.collectWhileWiping()
	print("{seen.count()} [{try seen.get(0) otherwise "?"}] {b.size()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 [alpha 42 value long enough for a heap record] 0
```

<!-- test: an-opaque-for-element-in-a-static-survives-a-clear-of-its-source -->
<!-- skip: language difference: a loop holds the collection it walks (README, Where it differs from Maxon: `for` loops) -->
### An opaque `for` element in a `static function` survives a clear of the array the loop walks
A `static function` that does not return `Self` has no receiver, so the descriptor an opaque element is counted
through arrives from the call: `StrBox.moveWhileClearing` hands its instantiation's descriptor to the shared body.
The element holds its own reference, so the `clear` in the body does not free the record before `into.push(item)`
stores it, and the clear ends the loop after the first trip.
```maxon
type Box uses T
	export typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	static function moveWhileClearing(items Items, into Items) returns Count
		for item in items 'scan'
			items.clear()
			into.push(item)
		end 'scan'
		return into.count()
	end 'moveWhileClearing'
end 'Box'

typealias StrBox = Box with String

typealias Words = Array with String

function main() returns ExitCode
	let xs = Words.create(0)
	xs.push("alpha {40 + 2} value long enough for a heap record")
	xs.push("beta {40 + 2} value long enough for a heap record")
	let ys = Words.create(0)
	let moved = StrBox.moveWhileClearing(xs, into: ys)
	print("{moved} [{try ys.get(0) otherwise "?"}] {xs.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 [alpha 42 value long enough for a heap record] 0
```

<!-- test: an-opaque-element-read-in-a-static-survives-a-clear-of-its-source -->
### An opaque element read by `get` in a `static function` survives a clear of its array
`keepFirst` binds `items.get(0)`, clears `items`, and only then stores the binding, so the binding holds its own
reference through the descriptor the call passes.
```maxon
type Box uses T
	export typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	static function keepFirst(mutates items Items, mutates into Items) where T implements Copyable
		let first = (try items.get(0) otherwise panic("empty")).clone()
		items.clear()
		into.push(first.clone())
	end 'keepFirst'
end 'Box'

typealias StrBox = Box with String

typealias Words = Array with String

function main() returns ExitCode
	var xs = Words.create(0)
	xs.push("alpha {40 + 2} value long enough for a heap record")
	var ys = Words.create(0)
	StrBox.keepFirst(xs, into: ys)
	print("[{try ys.get(0) otherwise "?"}] {xs.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[alpha 42 value long enough for a heap record] 0
```

<!-- test: a-static-reaching-a-static-passes-the-descriptor-on -->
<!-- skip: language difference: a loop holds the collection it walks (README, Where it differs from Maxon: `for` loops) -->
### A `static function` that calls a sibling static hands it the descriptor it was given
`drainAndCount` holds no element itself; it calls `Self.moveWhileClearing`, which does, so it carries the descriptor
for its own caller to fill and forwards it.
```maxon
type Box uses T
	export typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	static function moveWhileClearing(items Items, into Items) returns Count
		for item in items 'scan'
			items.clear()
			into.push(item)
		end 'scan'
		return into.count()
	end 'moveWhileClearing'

	static function drainAndCount(items Items, into Items) returns Count
		let moved = Self.moveWhileClearing(items, into: into)
		return moved + into.count()
	end 'drainAndCount'
end 'Box'

typealias StrBox = Box with String

typealias Words = Array with String

function main() returns ExitCode
	let xs = Words.create(0)
	xs.push("alpha {40 + 2} value long enough for a heap record")
	xs.push("beta {40 + 2} value long enough for a heap record")
	let ys = Words.create(0)
	let counted = StrBox.drainAndCount(xs, into: ys)
	print("{counted} [{try ys.get(0) otherwise "?"}] {xs.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 [alpha 42 value long enough for a heap record] 0
```

<!-- test: a-static-reaching-a-static-through-an-instance-method-passes-the-descriptor-on -->
<!-- skip: language difference: a loop holds the collection it walks (README, Where it differs from Maxon: `for` loops) -->
### An instance method reaching a `static function` forwards the descriptor it carries
`relocate` is an instance method that calls `Self.moveWhileClearing`; its own receiver supplies the descriptor the
static needs, and a caller outside the type reaches the static through the alias directly.
```maxon
type Box uses T
	export typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	static function moveWhileClearing(items Items, into Items) returns Count
		for item in items 'scan'
			items.clear()
			into.push(item)
		end 'scan'
		return into.count()
	end 'moveWhileClearing'

	function add(item T)
		items.push(item)
	end 'add'

	function relocate(into Items) returns Count
		return Self.moveWhileClearing(self.items, into: into)
	end 'relocate'

	function size() returns Count
		return items.count()
	end 'size'
end 'Box'

typealias StrBox = Box with String

typealias Words = Array with String

function main() returns ExitCode
	let b = StrBox.create()
	b.add("alpha {40 + 2} value long enough for a heap record")
	b.add("beta {40 + 2} value long enough for a heap record")
	let ys = Words.create(0)
	let moved = b.relocate(ys)
	print("{moved} [{try ys.get(0) otherwise "?"}] {b.size()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 [alpha 42 value long enough for a heap record] 0
```

<!-- test: a-static-iterating-a-record-element-holds-it-across-a-clear -->
<!-- skip: language difference: a loop holds the collection it walks (README, Where it differs from Maxon: `for` loops) -->
### The same static over a record element, whose reference is an incref and not a copy
`Tag` is a record, so the descriptor's reference is an incref of the shared box rather than a copy of bytes; the
element read before the `clear` is the record the destination stores.
```maxon
typealias Weight = int(0 to 1000)

type Tag
	var label as String
	var weight as Weight

	static function make(label String, weight Weight) returns Tag
		return Tag{label: label, weight: weight}
	end 'make'

	function describe() returns String
		return "{self.label}/{self.weight}"
	end 'describe'
end 'Tag'

type Box uses T
	export typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	static function moveWhileClearing(items Items, into Items) returns Count
		for item in items 'scan'
			items.clear()
			into.push(item)
		end 'scan'
		return into.count()
	end 'moveWhileClearing'
end 'Box'

typealias TagBox = Box with Tag

typealias Tags = Array with Tag

function main() returns ExitCode
	let xs = Tags.create(0)
	xs.push(Tag.make("alpha {40 + 2} label long enough for a heap record", weight: 7))
	xs.push(Tag.make("beta {40 + 2} label long enough for a heap record", weight: 9))
	let ys = Tags.create(0)
	let moved = TagBox.moveWhileClearing(xs, into: ys)
	let first = try ys.get(0) otherwise panic("empty")
	print("{moved} [{first.describe()}] {xs.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 [alpha 42 label long enough for a heap record/7] 0
```

<!-- test: a-static-iterating-a-trivial-element-needs-no-reference -->
<!-- skip: language difference: a loop holds the collection it walks (README, Where it differs from Maxon: `for` loops) -->
### The same static over an `int` element, whose reference is nothing
The one body serves every instantiation: for an `int` element the descriptor's retain is inert, so the element is
stored as it stands.
```maxon
typealias Count8 = int(0 to 255)

type Box uses T
	export typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	static function moveWhileClearing(items Items, into Items) returns Count
		for item in items 'scan'
			items.clear()
			into.push(item)
		end 'scan'
		return into.count()
	end 'moveWhileClearing'
end 'Box'

typealias SmallBox = Box with Count8

typealias Smalls = Array with Count8

function main() returns ExitCode
	let xs = Smalls.create(0)
	xs.push(7)
	xs.push(9)
	let ys = Smalls.create(0)
	let moved = SmallBox.moveWhileClearing(xs, into: ys)
	print("{moved} [{try ys.get(0) otherwise 0}] {xs.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 [7] 0
```

<!-- test: a-static-of-another-generic-reached-through-an-alias-over-the-callers-parameter-gets-the-callers-descriptor -->
<!-- skip: language difference: a loop holds the collection it walks (README, Where it differs from Maxon: `for` loops) -->
### A static of one generic, called through an alias written over another generic's parameter
`Outer.relocate` reaches `Inner.keepLast` through `Inner with U`, an instance over its own parameter, so the descriptor
the static takes its references through is composed from the one `relocate` was handed.
```maxon
type Inner uses T
	export typealias Items = Array with T

	static function keepLast(items Items, into Items)
		for item in items 'scan'
			into.push(item)
			items.clear()
		end 'scan'
	end 'keepLast'
end 'Inner'

type Outer uses U
	typealias InnerU = Inner with U
	typealias Us = Array with U
	var us as Us

	static function create() returns Self
		return Self{us: Us.create(0)}
	end 'create'

	function add(u U)
		us.push(u)
	end 'add'

	function relocate(into Us) returns Count
		InnerU.keepLast(self.us, into: into)
		return into.count()
	end 'relocate'
end 'Outer'

typealias StrOuter = Outer with String

typealias Words = Array with String

function main() returns ExitCode
	let o = StrOuter.create()
	o.add("alpha {40 + 2} value long enough for a heap record")
	o.add("beta {40 + 2} value long enough for a heap record")
	let ys = Words.create(0)
	let n = o.relocate(ys)
	print("{n} [{try ys.get(0) otherwise "?"}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 [alpha 42 value long enough for a heap record]
```

<!-- test: a-throwing-static-over-an-opaque-element-passes-the-descriptor-to-its-try-call -->
### A throwing `static function` receives the descriptor through a `try` call as well
`keepFirst` throws on an empty source; the descriptor travels with the checked call exactly as it does with a plain
one, so the second, failing call is caught and the first call's element survives the clear.
```maxon
enum BoxError implements Error
	empty
end 'BoxError'

type Box uses T
	export typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	static function keepFirst(mutates items Items, mutates into Items) throws BoxError where T implements Copyable
		if items.isEmpty() 'none'
			throw BoxError.empty
		end 'none'
		let first = (items.get(0)).clone()
		items.clear()
		into.push(first.clone())
	end 'keepFirst'
end 'Box'

typealias StrBox = Box with String

typealias Words = Array with String

function main() returns ExitCode
	var xs = Words.create(0)
	xs.push("alpha {40 + 2} value long enough for a heap record")
	var ys = Words.create(0)
	try StrBox.keepFirst(xs, into: ys) otherwise return 3
	try StrBox.keepFirst(xs, into: ys) otherwise 'second'
		print("second call refused\n")
	end 'second'
	print("[{try ys.get(0) otherwise "?"}] {xs.count()} {ys.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
second call refused
[alpha 42 value long enough for a heap record] 0 1
```

<!-- test: a-static-reached-through-a-bare-generic-base-takes-the-descriptor-of-the-instance-its-arguments-fix -->
<!-- skip: language difference: a loop holds the collection it walks (README, Where it differs from Maxon: `for` loops) -->
`Box.moveWhileClearing` names the generic base without type arguments, and its arguments `xs` and `ys` are an
`Array with String`, which fixes `Box with String` through the `Items` parameters. The static takes its
references through that instance's descriptor, exactly as `StrBox.moveWhileClearing` does.
```maxon
type Box uses T
	export typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	static function moveWhileClearing(items Items, into Items) returns Count
		for item in items 'scan'
			items.clear()
			into.push(item)
		end 'scan'
		return into.count()
	end 'moveWhileClearing'
end 'Box'

typealias StrBox = Box with String

typealias Words = Array with String

function main() returns ExitCode
	let xs = Words.create(0)
	xs.push("alpha {40 + 2} value long enough for a heap record")
	let ys = Words.create(0)
	let moved = Box.moveWhileClearing(xs, into: ys)
	let named = StrBox.moveWhileClearing(xs, into: ys)
	print("{moved} {named} {xs.count()} {try ys.get(0) otherwise "?"}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 1 0 alpha 42 value long enough for a heap record
```

<!-- test: a-static-reached-through-a-bare-generic-base-takes-the-descriptor-of-a-record-its-arguments-fix -->
<!-- skip: language difference: a loop holds the collection it walks (README, Where it differs from Maxon: `for` loops) -->
The instance the arguments fix is a record type, whose `String` field the shared body retains and releases through the descriptor the call site builds for `Box with Entry`.
```maxon
typealias Small = int(0 to 1000)

type Entry
	export var name as String
	export var n as Small

	static function create(name String, n Small) returns Self
		return Self{name: name, n: n}
	end 'create'
end 'Entry'

type Box uses T
	export typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	static function moveWhileClearing(items Items, into Items) returns Count
		for item in items 'scan'
			items.clear()
			into.push(item)
		end 'scan'
		return into.count()
	end 'moveWhileClearing'
end 'Box'

typealias Entries = Array with Entry

function main() returns ExitCode
	let xs = Entries.create(0)
	xs.push(Entry.create("alpha {40 + 2} value long enough for a heap record", n: 5))
	let ys = Entries.create(0)
	let moved = Box.moveWhileClearing(xs, into: ys)
	let first = try ys.get(0) otherwise panic("empty")
	print("{moved} {xs.count()} {first.name} {first.n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 0 alpha 42 value long enough for a heap record 5
```

<!-- test: a-static-storing-a-borrowed-element-of-a-never-instantiated-generic-compiles -->
<!-- skip: language difference: a loop holds the collection it walks (README, Where it differs from Maxon: `for` loops) -->
No instantiation of `Box` exists, so no call can hand `moveWhileClearing` a descriptor and nothing runs the body. The declaration is legal: no descriptor is reserved and the program compiles.
```maxon
public type Box uses T
	export typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	static function moveWhileClearing(items Items, into Items) returns Count
		for item in items 'scan'
			items.clear()
			into.push(item)
		end 'scan'
		return into.count()
	end 'moveWhileClearing'
end 'Box'

function main() returns ExitCode
	print("declared\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
declared
```

<!-- test: a-static-building-an-opaque-array-with-no-type-parameter-value-takes-the-call-sites-descriptor -->
The static takes no value written over `T`, and builds an opaque `Array` of it. A call names its instance through the alias, so the descriptor comes from `StrBox` and from `IntBox` alike.
```maxon
type Box uses T
	export typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	static function emptyCount(n Count) returns Count where T implements Droppable
		let scratch = Items.create(0)
		return try scratch.count() + n otherwise panic("out of range")
	end 'emptyCount'
end 'Box'

typealias StrBox = Box with String

typealias IntBox = Box with Count

function main() returns ExitCode
	print("{StrBox.emptyCount(1)} {IntBox.emptyCount(2)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 2
```

<!-- test: error.a-static-building-an-opaque-array-called-through-a-bare-generic-base-is-refused -->
<!-- positions: moved -->
The same static reached through the bare `Box`: no argument fixes `T`, so the call names no instance to read a descriptor from and is refused at the call.
```maxon
type Box uses T
	export typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	static function emptyCount(n Count) returns Count where T implements Droppable
		var scratch = Items.create(0)
		return try scratch.count() + n otherwise panic("out of range")
	end 'emptyCount'
end 'Box'

typealias StrBox = Box with String

typealias IntBox = Box with Count

function main() returns ExitCode
	print("{StrBox.emptyCount(1)} {IntBox.emptyCount(2)}\n")
	print("{Box.emptyCount(3)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3162: <fragment>:21:14: 'Box' is named without type arguments and nothing binds its parameter 'T', so 'Box.emptyCount' has no layout descriptor to be handed: the base has none, and neither does this function. Name the instance with a typealias, giving each of its parameters a type argument
```

<!-- test: a-field-read-binary-operand-survives-a-later-call-releasing-its-owner -->
<!-- skip: language difference: a place passed mutates, consumes or sets overlaps nothing else the call or the statement holds, where maxon shares the place by a reference count (README, Where it differs from Maxon: No two names reach one place in a call) -->
### A field read held as the left operand of `==` survives the call that follows it
`replace()` reassigns the field the left operand was read from, which frees the record the operand names, and then
allocates a record of the same size. The comparison still sees the record that was read.
```maxon
type Slot uses T where T implements Equatable
	var current as T
	var spare as T
	var scrub as String

	static function create(first T, second T) returns Self
		return Self{current: first, spare: second, scrub: ""}
	end 'create'

	function replace() returns T
		self.current = self.spare
		self.scrub = "zzzzz {40 + 2} value long enough for a heap record"
		return self.spare
	end 'replace'

	function run() returns bool
		return self.current == replace()
	end 'run'
end 'Slot'

typealias StrSlot = Slot with String

function main() returns ExitCode
	let s = StrSlot.create("alpha {40 + 2} value long enough for a heap record", second: "alpha {40 + 2} value long enough for a heap record")
	print("{s.run()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true
```

<!-- test: a-bare-field-read-binary-operand-survives-a-later-call-releasing-its-owner -->
<!-- skip: language difference: a place passed mutates, consumes or sets overlaps nothing else the call or the statement holds, where maxon shares the place by a reference count (README, Where it differs from Maxon: No two names reach one place in a call) -->
### … and the bare spelling of the field is the same read
`current` with no receiver written is `self.current`; it is held across `replace()` exactly as the explicit spelling is.
```maxon
type Slot uses T where T implements Equatable
	var current as T
	var spare as T
	var scrub as String

	static function create(first T, second T) returns Self
		return Self{current: first, spare: second, scrub: ""}
	end 'create'

	function replace() returns T
		self.current = self.spare
		self.scrub = "zzzzz {40 + 2} value long enough for a heap record"
		return self.spare
	end 'replace'

	function run() returns bool
		return current == replace()
	end 'run'
end 'Slot'

typealias StrSlot = Slot with String

function main() returns ExitCode
	let s = StrSlot.create("alpha {40 + 2} value long enough for a heap record", second: "alpha {40 + 2} value long enough for a heap record")
	print("{s.run()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true
```

<!-- test: a-field-read-call-operand-survives-a-later-argument-releasing-its-owner -->
### A field read passed as an argument survives the call in the next argument
`glue`'s first argument is read from `current`; evaluating its second argument runs `replace()`, which frees that record.
```maxon
type Slot uses T
	var current as T
	var spare as T
	var scrub as String

	static function create(first T, second T) returns Self where T implements Copyable
		return Self{current: first.clone(), spare: second.clone(), scrub: ""}
	end 'create'

	function glue(mutates self, kept T, other T) returns T where T implements Copyable
		self.spare = other.clone()
		return kept.clone()
	end 'glue'

	function replace(mutates self) returns T where T implements Copyable
		self.current = self.spare.clone()
		self.scrub = "zzzzz {40 + 2} value long enough for a heap record"
		return self.spare.clone()
	end 'replace'

	function run(mutates self) returns T where T implements Copyable
		return glue(self.current.clone(), other: replace())
	end 'run'
end 'Slot'

typealias StrSlot = Slot with String

function main() returns ExitCode
	var s = StrSlot.create("alpha {40 + 2} value long enough for a heap record", second: "beta {40 + 2} value long enough for a heap record")
	print("{s.run()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
alpha 42 value long enough for a heap record
```

<!-- test: a-bare-field-read-in-a-method-with-no-other-opaque-signal-is-counted -->
### A bare field read bound to a name, and a bare field read passed on, are counted
Neither `look` nor `lookSelf` stores, reassigns or moves an element, so the field read is the only reason either owes a layout
descriptor.
```maxon
type Slot uses T where T implements Equatable
	var current as T
	var seen as Count

	static function create(first T) returns Self where T implements Copyable
		return Self{current: first.clone(), seen: 0}
	end 'create'

	function observe(mutates self, item T) returns Count
		if item == item 'same'
			self.seen = try self.seen + 1 otherwise panic("out of range")
		end 'same'
		return self.seen
	end 'observe'

	function look(mutates self) returns Count where T implements Copyable
		let held = current.clone()
		return observe(held)
	end 'look'

	function pass(mutates self) returns Count where T implements Copyable
		return observe(current.clone())
	end 'pass'

	function lookSelf(mutates self) returns Count where T implements Copyable
		let held = self.current.clone()
		return observe(held)
	end 'lookSelf'
end 'Slot'

typealias StrSlot = Slot with String

function main() returns ExitCode
	var s = StrSlot.create("alpha {40 + 2} value long enough for a heap record")
	print("{s.look()} {s.pass()} {s.lookSelf()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 2 3
```

<!-- test: an-opaque-for-element-in-a-method-with-no-other-opaque-signal-is-counted -->
<!-- skip: language difference: a loop holds the collection it walks (README, Where it differs from Maxon: `for` loops) -->
### A `for` element survives a call that wipes its source, in a method that needs no descriptor for anything else
`walk` stores nothing and moves nothing out, so the loop element is the only reason it owes a layout descriptor. `wipe` clears the
array and allocates a record of the size it freed; the element holds its own reference, and the clear ends the loop.
```maxon
type Bag uses T where T implements Equatable
	export typealias Items = Array with T
	var items as Items
	var scrub as String
	var seen as Count

	static function create() returns Self
		return Self{items: Items.create(0), scrub: "", seen: 0}
	end 'create'

	function add(item T)
		items.push(item)
	end 'add'

	function wipe()
		self.items.clear()
		self.scrub = "zzzzz {40 + 2} value long enough for a heap record"
	end 'wipe'

	function observe(item T) returns Count
		if item == item 'same'
			self.seen = self.seen + 1
		end 'same'
		return self.seen
	end 'observe'

	function walk() returns Count
		var total = 0 as Count
		for item in self.items 'scan'
			wipe()
			total = total + observe(item)
		end 'scan'
		return total
	end 'walk'
end 'Bag'

typealias StrBag = Bag with String

function main() returns ExitCode
	let b = StrBag.create()
	b.add("alpha {40 + 2} value long enough for a heap record")
	b.add("beta {40 + 2} value long enough for a heap record")
	print("{b.walk()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: an-opaque-for-element-binary-operand-survives-a-call-releasing-its-source -->
<!-- skip: language difference: a loop holds the collection it walks (README, Where it differs from Maxon: `for` loops) -->
### A `for` element compared against a call that wipes its source
The element is the left operand of `==`; the right operand is `wipeAndGive(extra)`, which clears the array before it returns.
```maxon
type Bag uses T where T implements Equatable
	export typealias Items = Array with T
	var items as Items
	var scrub as String

	static function create() returns Self
		return Self{items: Items.create(0), scrub: ""}
	end 'create'

	function add(item T)
		items.push(item)
	end 'add'

	function wipeAndGive(extra T) returns T
		self.items.clear()
		self.scrub = "zzzzz {40 + 2} value long enough for a heap record"
		return extra
	end 'wipeAndGive'

	function matches(extra T) returns bool
		for item in self.items 'scan'
			return item == wipeAndGive(extra)
		end 'scan'
		return false
	end 'matches'
end 'Bag'

typealias StrBag = Bag with String

function main() returns ExitCode
	let b = StrBag.create()
	b.add("alpha {40 + 2} value long enough for a heap record")
	print("{b.matches("alpha {40 + 2} value long enough for a heap record")}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true
```

<!-- test: error.an-opaque-value-has-no-interpolation-door -->
<!-- skip: language difference: maxon refuses the program for one of its implementation limits (E2015), which this compiler's layout does not share: its argument slots, type arguments, byte strings, struct backings, try blocks and generic dispatch have no such bound (README, Where it differs from Maxon) -->
An opaque value has no conversion to text, so it is never an interpolation operand: there is no read at that door to count.
```maxon
type Slot uses T
	var current as T

	static function create(first T) returns Self
		return Self{current: first}
	end 'create'

	function describe() returns String
		return "{self.current}"
	end 'describe'
end 'Slot'

typealias StrSlot = Slot with String

function main() returns ExitCode
	let s = StrSlot.create("alpha {40 + 2} value long enough for a heap record")
	print("{s.describe()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2015: <fragment>:10:12: Unsupported: interpolating a value of type 'type parameter' — no conversion to text exists for it
```

<!-- test: a-let-read-of-an-element-record-is-written-through -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (README, Where it differs from Maxon: A value has one owner) -->
The counted element read of the cases above does not make the element read-only: `first` is a `let` naming the
record the container holds in slot 0, and a `let` forbids reassigning `first`, not writing the record, so the
write reaches the record slot 0 holds.

```maxon
typealias Count = int(0 to 1000)

typealias Row = Array with Count

typealias Rows = Array with Row

function main() returns ExitCode
	let rows = Rows.create(0)
	rows.push(Row.create(0))
	let first = try rows.get(0) otherwise Row.create(0)
	first.push(1)
	return ((try rows.get(0) otherwise Row.create(0)).count() as ExitCode) + (rows.count() as ExitCode)
end 'main'
```
```exitcode
2
```

<!-- test: a-field-read-through-a-bare-nested-instance-field-is-counted -->
### The same read with the nested field spelled by its bare name
```maxon
type Slot uses T where T implements Equatable
	export var current as T
	var seen as Count

	static function create(first T) returns Self where T implements Copyable
		return Self{current: first.clone(), seen: 0}
	end 'create'
end 'Slot'

type Wrapper uses T where T implements Equatable
	export typealias Inner = Slot with T
	var inner as Inner
	var seen as Count

	static function create(first T) returns Self where T implements Copyable
		return Self{inner: Inner.create(first), seen: 0}
	end 'create'

	function observe(mutates self, item T) returns Count
		if item == item 'same'
			self.seen = try self.seen + 1 otherwise panic("out of range")
		end 'same'
		return self.seen
	end 'observe'

	function bareHead(mutates self) returns Count where T implements Copyable
		let held = inner.current.clone()
		return observe(held)
	end 'bareHead'
end 'Wrapper'

typealias StrWrapper = Wrapper with String

function main() returns ExitCode
	var w = StrWrapper.create("alpha {40 + 2} value long enough for a heap record")
	print("{w.bareHead()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: a-field-read-through-a-local-bound-to-a-nested-instance-is-counted -->
### The same read through a local bound to the nested instance
```maxon
type Slot uses T where T implements Equatable
	export var current as T
	var seen as Count

	static function create(first T) returns Self where T implements Copyable
		return Self{current: first.clone(), seen: 0}
	end 'create'
end 'Slot'

type Wrapper uses T where T implements Equatable
	export typealias Inner = Slot with T
	var inner as Inner
	var seen as Count

	static function create(first T) returns Self where T implements Copyable
		return Self{inner: Inner.create(first), seen: 0}
	end 'create'

	function observe(mutates self, item T) returns Count
		if item == item 'same'
			self.seen = try self.seen + 1 otherwise panic("out of range")
		end 'same'
		return self.seen
	end 'observe'

	function viaLocal(mutates self) returns Count where T implements Copyable
		let via = self.inner.clone()
		let held = via.current
		return observe(held)
	end 'viaLocal'
end 'Wrapper'

typealias StrWrapper = Wrapper with String

function main() returns ExitCode
	var w = StrWrapper.create("alpha {40 + 2} value long enough for a heap record")
	print("{w.viaLocal()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: a-field-read-through-a-nested-instance-field-is-counted -->
### A type-parameter field read through a field holding an instance over the same parameter is counted
`Wrapper.nestedLook` reads `Slot.current` through `self.inner`, a `Slot with T`; the read is the only reason it owes a layout descriptor.
```maxon
type Slot uses T where T implements Equatable
	export var current as T
	var seen as Count

	static function create(first T) returns Self where T implements Copyable
		return Self{current: first.clone(), seen: 0}
	end 'create'
end 'Slot'

type Wrapper uses T where T implements Equatable
	export typealias Inner = Slot with T
	var inner as Inner
	var seen as Count

	static function create(first T) returns Self where T implements Copyable
		return Self{inner: Inner.create(first), seen: 0}
	end 'create'

	function observe(mutates self, item T) returns Count
		if item == item 'same'
			self.seen = try self.seen + 1 otherwise panic("out of range")
		end 'same'
		return self.seen
	end 'observe'

	function nestedLook(mutates self) returns Count where T implements Copyable
		let held = self.inner.current.clone()
		return observe(held)
	end 'nestedLook'

	function nestedPass(mutates self) returns Count where T implements Copyable
		return observe(self.inner.current.clone())
	end 'nestedPass'
end 'Wrapper'

typealias StrWrapper = Wrapper with String

function main() returns ExitCode
	var w = StrWrapper.create("alpha {40 + 2} value long enough for a heap record")
	print("{w.nestedLook()} {w.nestedPass()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 2
```

<!-- test: a-field-read-through-a-parameter-declared-at-a-nested-instance-is-counted -->
### The same read through a parameter declared at the nested instance's alias
```maxon
type Slot uses T where T implements Equatable
	export var current as T
	var seen as Count

	static function create(first T) returns Self where T implements Copyable
		return Self{current: first.clone(), seen: 0}
	end 'create'
end 'Slot'

type Wrapper uses T where T implements Equatable
	export typealias Inner = Slot with T
	var inner as Inner
	var seen as Count

	static function create(first T) returns Self where T implements Copyable
		return Self{inner: Inner.create(first), seen: 0}
	end 'create'

	function observe(mutates self, item T) returns Count
		if item == item 'same'
			self.seen = try self.seen + 1 otherwise panic("out of range")
		end 'same'
		return self.seen
	end 'observe'

	function viaParam(mutates self, c Inner) returns Count where T implements Copyable
		let held = c.current.clone()
		return observe(held)
	end 'viaParam'
end 'Wrapper'

typealias StrWrapper = Wrapper with String

typealias StrSlot = Slot with String

function main() returns ExitCode
	var w = StrWrapper.create("alpha {40 + 2} value long enough for a heap record")
	let s = StrSlot.create("beta {40 + 2} value long enough for a heap record")
	print("{w.viaParam(s)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: a-field-read-through-a-self-typed-parameters-nested-instance-is-counted -->
### The same read through the nested field of a `Self`-typed parameter
```maxon
type Slot uses T where T implements Equatable
	export var current as T
	var seen as Count

	static function create(first T) returns Self where T implements Copyable
		return Self{current: first.clone(), seen: 0}
	end 'create'
end 'Slot'

type Wrapper uses T where T implements Equatable
	export typealias Inner = Slot with T
	var inner as Inner
	var seen as Count

	static function create(first T) returns Self where T implements Copyable
		return Self{inner: Inner.create(first), seen: 0}
	end 'create'

	function observe(mutates self, item T) returns Count
		if item == item 'same'
			self.seen = try self.seen + 1 otherwise panic("out of range")
		end 'same'
		return self.seen
	end 'observe'

	function viaPeer(mutates self, other Self) returns Count where T implements Copyable
		let held = other.inner.current.clone()
		return observe(held)
	end 'viaPeer'
end 'Wrapper'

typealias StrWrapper = Wrapper with String

function main() returns ExitCode
	var w = StrWrapper.create("alpha {40 + 2} value long enough for a heap record")
	let o = StrWrapper.create("beta {40 + 2} value long enough for a heap record")
	print("{w.viaPeer(o)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: a-field-read-two-nested-instances-deep-is-counted -->
### The same read two nested instances deep
```maxon
type Slot uses T where T implements Equatable
	export var current as T
	var seen as Count

	static function create(first T) returns Self where T implements Copyable
		return Self{current: first.clone(), seen: 0}
	end 'create'
end 'Slot'

type Middle uses T where T implements Equatable
	export typealias Inner = Slot with T
	export var inner as Inner

	static function create(first T) returns Self where T implements Copyable
		return Self{inner: Inner.create(first)}
	end 'create'
end 'Middle'

type Outer uses T where T implements Equatable
	export typealias Mid = Middle with T
	var mid as Mid
	var seen as Count

	static function create(first T) returns Self where T implements Copyable
		return Self{mid: Mid.create(first), seen: 0}
	end 'create'

	function observe(mutates self, item T) returns Count
		if item == item 'same'
			self.seen = try self.seen + 1 otherwise panic("out of range")
		end 'same'
		return self.seen
	end 'observe'

	function deepLook(mutates self) returns Count where T implements Copyable
		let held = self.mid.inner.current.clone()
		return observe(held)
	end 'deepLook'
end 'Outer'

typealias StrOuter = Outer with String

function main() returns ExitCode
	var o = StrOuter.create("alpha {40 + 2} value long enough for a heap record")
	print("{o.deepLook()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: a-for-loop-over-the-array-field-of-a-self-typed-parameter-holds-its-element -->
<!-- skip: language difference: a loop holds the collection it walks (README, Where it differs from Maxon: `for` loops) -->
### A `for` over the array field of a `Self`-typed parameter holds its element across a call that wipes the source
`walk` iterates `other.items` and `wipe` clears that very array while the loop's element is live; the loop owes the element a reference of its own.
```maxon
type Bag uses T where T implements Equatable
	export typealias Items = Array with T
	var items as Items
	var seen as Count

	static function create() returns Self
		return Self{items: Items.create(0), seen: 0}
	end 'create'

	function add(item T)
		items.push(item)
	end 'add'

	function observe(item T) returns Count
		if item == item 'same'
			self.seen = self.seen + 1
		end 'same'
		return self.seen
	end 'observe'

	function walk(other Self) returns Count
		var total = 0 as Count
		for item in other.items 'scan'
			other.items.clear()
			total = total + observe(item)
		end 'scan'
		return total
	end 'walk'
end 'Bag'

typealias StrBag = Bag with String

function main() returns ExitCode
	let a = StrBag.create()
	let b = StrBag.create()
	b.add("alpha {40 + 2} value long enough for a heap record")
	b.add("beta {40 + 2} value long enough for a heap record")
	print("{a.walk(b)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: a-parenthesized-field-read-is-counted -->
### A field read inside parentheses, bare and through `self`, is counted
```maxon
type Slot uses T where T implements Equatable
	var current as T
	var seen as Count

	static function create(first T) returns Self where T implements Copyable
		return Self{current: first.clone(), seen: 0}
	end 'create'

	function observe(mutates self, item T) returns Count
		if item == item 'same'
			self.seen = try self.seen + 1 otherwise panic("out of range")
		end 'same'
		return self.seen
	end 'observe'

	function groupedLook(mutates self) returns Count where T implements Copyable
		let held = (current.clone())
		return observe(held)
	end 'groupedLook'

	function groupedSelfPass(mutates self) returns Count where T implements Copyable
		return observe((self.current.clone()))
	end 'groupedSelfPass'
end 'Slot'

typealias StrSlot = Slot with String

function main() returns ExitCode
	var s = StrSlot.create("alpha {40 + 2} value long enough for a heap record")
	print("{s.groupedLook()} {s.groupedSelfPass()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 2
```

<!-- test: a-self-typed-parameters-field-read-bound-to-a-name-is-counted -->
### A field read off a `Self`-typed parameter, bound to a name, is counted
`peerLook` stores, reassigns and moves nothing and reads no field of `self`, so the field of its `other` parameter is the only reason it
owes a layout descriptor.
```maxon
type Slot uses T where T implements Equatable
	var current as T
	var seen as Count

	static function create(first T) returns Self where T implements Copyable
		return Self{current: first.clone(), seen: 0}
	end 'create'

	function observe(mutates self, item T) returns Count
		if item == item 'same'
			self.seen = try self.seen + 1 otherwise panic("out of range")
		end 'same'
		return self.seen
	end 'observe'

	function peerLook(mutates self, other Self) returns Count where T implements Copyable
		let held = other.current.clone()
		return observe(held)
	end 'peerLook'
end 'Slot'

typealias StrSlot = Slot with String

function main() returns ExitCode
	var s = StrSlot.create("alpha {40 + 2} value long enough for a heap record")
	let t = StrSlot.create("beta {40 + 2} value long enough for a heap record")
	print("{s.peerLook(t)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: a-self-typed-parameters-field-read-passed-on-is-counted -->
### A field read off a `Self`-typed parameter, passed on, is counted
```maxon
type Slot uses T where T implements Equatable
	var current as T
	var seen as Count

	static function create(first T) returns Self where T implements Copyable
		return Self{current: first.clone(), seen: 0}
	end 'create'

	function observe(mutates self, item T) returns Count
		if item == item 'same'
			self.seen = try self.seen + 1 otherwise panic("out of range")
		end 'same'
		return self.seen
	end 'observe'

	function peerPass(mutates self, other Self) returns Count
		return observe(other.current)
	end 'peerPass'
end 'Slot'

typealias StrSlot = Slot with String

function main() returns ExitCode
	var s = StrSlot.create("alpha {40 + 2} value long enough for a heap record")
	let t = StrSlot.create("beta {40 + 2} value long enough for a heap record")
	print("{s.peerPass(t)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```
