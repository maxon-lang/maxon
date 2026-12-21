---
feature: generic-opaque-element-borrow-liveness
status: selfhosted
keywords: [borrow, lend, generic, type parameter, opaque, element, use-after-free, liveness]
category: memory
---
# A read of an opaque element is lent in a shared generic body

## Documentation

`specs/borrow-liveness.md` pins reads of a CONCRETE managed element. This file pins the same rules over the element a shared
generic body cannot name, a type parameter. The body is checked once against its bounds, whatever it is instantiated with, and
`get` lends the element it hands back: the array cannot change while the lend lives (`E3186`), and a lent value cannot be moved
into a store or returned (`E3900`). A swap, a rotate or a compaction that writes a lent read back with `set`, a `push` of a lent
element and an element compared against a call that reassigns its owner are refused; an element read as a `.clone()` is an
independent value that survives every write.

A loop over an array holds the array while its body runs, so a body that clears it, directly or through a call, is refused
(`E3186`), in a method, in a `static function` over its parameters, and in a generic body that is never instantiated.

The programs that declare the body of a library container over its raw `__ManagedMemory` are library-tier cases, written as
`extension Array` over `self.managed`. The rest are user programs: the generic `Box` bodies, whose element reads reach an
`Array with T` through its public methods.

## Tests

<!-- test: a-swap-through-get-and-set-is-refused-while-both-reads-are-lent -->
<!-- tier: stdlib -->
### A swap built from get + set stores two elements that are lent from the array it writes
`a` and `b` are lent from `self`'s buffer, so each `set` that stores one of them is refused twice: the array cannot
change while a lend that the call also passes lives (`E3186`), and a lent value cannot be moved into the `value`
parameter (`E3900`).
```maxon
extension Array
	function rotateFirstTwo(mutates self) where Element implements Droppable
		let a = try self.managed.get(0) otherwise panic("oob")
		let b = try self.managed.get(1) otherwise panic("oob")
		try self.managed.set(0, value: b) otherwise panic("oob")
		try self.managed.set(1, value: a) otherwise panic("oob")
	end 'rotateFirstTwo'
end 'Array'

typealias StrArray = Array with String

function main() returns ExitCode
	var a = StrArray.create(0)
	a.push("alpha {40 + 2} value long enough for a heap record")
	a.push("beta {40 + 2} value long enough for a heap record")
	a.rotateFirstTwo()
	print("{try a.get(0) otherwise "?"}\n")
	print("{try a.get(1) otherwise "?"}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:6:12: 'self' is lent to 'b', and 'b' is passed to this call as well, so 'self' cannot be changed or moved here; change it after the last use of 'b'
error E3900: <fragment>:6:34: 'b' is borrowed, not owned, so it cannot be moved into parameter 'value'; use 'b.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3186: <fragment>:7:12: 'self' is lent to 'a', and 'a' is passed to this call as well, so 'self' cannot be changed or moved here; change it after the last use of 'a'
error E3900: <fragment>:7:34: 'a' is borrowed, not owned, so it cannot be moved into parameter 'value'; use 'a.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: an-element-displaced-by-a-set-and-returned-is-refused -->
<!-- tier: stdlib -->
### An element a write displaces cannot be read again by returning it
`a` is lent from `self`'s buffer and is still used by the `return` after a `set` replaces slot 0, so the `set` is refused
(`E3186`); the value written comes from a different array and is lent as well, so it cannot be moved into `value`, nor can
the lent `a` be returned (`E3900`).
```maxon
extension Array
	function readThenDisplace(mutates self, other Self) returns Element where Element implements Droppable
		let a = try self.managed.get(0) otherwise panic("oob")
		let v = try other.managed.get(0) otherwise panic("oob")
		try self.managed.set(0, value: v) otherwise panic("oob")
		return a
	end 'readThenDisplace'
end 'Array'

typealias StrArray = Array with String

function main() returns ExitCode
	var a = StrArray.create(0)
	a.push("alpha {40 + 2} value long enough for a heap record")
	var b = StrArray.create(0)
	b.push("beta {40 + 2} value long enough for a heap record")
	print("{a.readThenDisplace(b)}\n")
	print("{try a.get(0) otherwise "?"}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:6:12: 'self' is lent to 'a', which is still used at line 7, so 'self' cannot be changed or moved here; change it after the last use of 'a'
error E3900: <fragment>:6:34: 'v' is borrowed, not owned, so it cannot be moved into parameter 'value'; use 'v.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:7:10: 'a' is borrowed, not owned, so it cannot be moved into the return value; use 'a.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: the-bare-spelling-of-the-swap-is-refused-the-same-way -->
<!-- tier: stdlib -->
### … and the bare spelling of the receiver is refused the same way
`get(0)` and `set(0, …)` with no receiver written are `self.get(0)` and `self.set(0, …)`: each `set` that stores a lent
element is refused as it is with the `managed.`-prefixed spelling, `E3186` and `E3900` at the column of the bare call.
```maxon
extension Array
	function rotateBare(mutates self) where Element implements Droppable
		let a = try get(0) otherwise panic("oob")
		let b = try get(1) otherwise panic("oob")
		try set(0, value: b) otherwise panic("oob")
		try set(1, value: a) otherwise panic("oob")
	end 'rotateBare'
end 'Array'

typealias StrArray = Array with String

function main() returns ExitCode
	var a = StrArray.create(0)
	a.push("alpha {40 + 2} value long enough for a heap record")
	a.push("beta {40 + 2} value long enough for a heap record")
	a.rotateBare()
	print("{try a.get(0) otherwise "?"}\n")
	print("{try a.get(1) otherwise "?"}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:6:7: 'self' is lent to 'b', and 'b' is passed to this call as well, so 'self' cannot be changed or moved here; change it after the last use of 'b'
error E3900: <fragment>:6:21: 'b' is borrowed, not owned, so it cannot be moved into parameter 'value'; use 'b.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3186: <fragment>:7:7: 'self' is lent to 'a', and 'a' is passed to this call as well, so 'self' cannot be changed or moved here; change it after the last use of 'a'
error E3900: <fragment>:7:21: 'a' is borrowed, not owned, so it cannot be moved into parameter 'value'; use 'a.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-trivial-instantiation-of-the-swap-body-runs -->
<!-- tier: stdlib -->
### The same swap at a trivial instantiation, reading clones
`Array with <ranged int>` runs a swap that reads each element as a `.clone()`: nothing is lent across the writes, so the
second `set` stores the value the first one displaced and the array prints `9 7`.
```maxon
typealias Small = int(0 to 100)

extension Array
	function rotateFirstTwo(mutates self) where Element implements Copyable
		let a = (try self.managed.get(0) otherwise panic("oob")).clone()
		let b = (try self.managed.get(1) otherwise panic("oob")).clone()
		try self.managed.set(0, value: b) otherwise panic("oob")
		try self.managed.set(1, value: a) otherwise panic("oob")
	end 'rotateFirstTwo'
end 'Array'

typealias SmallArray = Array with Small

function main() returns ExitCode
	var a = SmallArray.create(0)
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

<!-- test: a-set-fed-from-another-array-is-refused-for-the-lent-value -->
<!-- tier: stdlib -->
### A write of one array fed from another
`v` is lent from `other`'s buffer, so it cannot be moved into the `value` parameter of the `set` on `self` (`E3900`); no
lend of `self` is held, so nothing else is reported.
```maxon
extension Array
	function setFrom(mutates self, other Self) where Element implements Droppable
		let v = try other.managed.get(0) otherwise panic("oob")
		try self.managed.set(0, value: v) otherwise panic("oob")
	end 'setFrom'
end 'Array'

typealias StrArray = Array with String

function main() returns ExitCode
	var a = StrArray.create(0)
	a.push("alpha {40 + 2} value long enough for a heap record")
	var b = StrArray.create(0)
	b.push("beta {40 + 2} value long enough for a heap record")
	a.setFrom(b)
	print("{try a.get(0) otherwise "?"}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:5:34: 'v' is borrowed, not owned, so it cannot be moved into parameter 'value'; use 'v.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-compaction-by-set-of-a-lent-get-is-refused -->
<!-- tier: stdlib -->
### A compaction loop of `set(w, value: get(i))` through a name
The element read at `i` is lent from `self`'s buffer and written down to `w` in the same array, so the `set` is refused
for the lend it also passes (`E3186`) and for moving a lent value into `value` (`E3900`), whatever `w` and `i` are.
```maxon
extension Array
	function compactDown(mutates self, hi ElementIndex) where Element implements Droppable
		var w = 0 as ElementIndex
		var i = 0 as ElementIndex
		while i < hi 'scan'
			let v = try self.managed.get(i) otherwise panic("oob")
			try self.managed.set(w, value: v) otherwise panic("oob")
			w = try w + 1 otherwise panic("w")
			i = try i + 1 otherwise panic("i")
		end 'scan'
	end 'compactDown'
end 'Array'

typealias StrArray = Array with String

function main() returns ExitCode
	var a = StrArray.create(0)
	a.push("alpha {40 + 2} value long enough for a heap record")
	a.push("beta {40 + 2} value long enough for a heap record")
	a.compactDown(2)
	print("{try a.get(0) otherwise "?"} {try a.get(1) otherwise "?"}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:8:13: 'self' is lent to 'v', and 'v' is passed to this call as well, so 'self' cannot be changed or moved here; change it after the last use of 'v'
error E3900: <fragment>:8:35: 'v' is borrowed, not owned, so it cannot be moved into parameter 'value'; use 'v.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-push-of-the-arrays-own-lent-element-is-refused -->
<!-- tier: stdlib -->
### Appending an element the array already holds
`push` may move the buffer, and the lent `a` with it, so the array cannot change while the call also passes `a`
(`E3186`), and a lent value cannot be moved into `push`'s parameter (`E3900`).
```maxon
extension Array
	function copyFirst(mutates self) where Element implements Droppable
		let a = try self.managed.get(0) otherwise panic("oob")
		self.push(a)
	end 'copyFirst'
end 'Array'

typealias StrArray = Array with String

function main() returns ExitCode
	var a = StrArray.create(0)
	a.push("alpha {40 + 2} value long enough for a heap record")
	a.copyFirst()
	print("{a.count()} {try a.get(1) otherwise "?"}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:5:3: 'self' is lent to 'a', and 'a' is passed to this call as well, so 'self' cannot be changed or moved here; change it after the last use of 'a'
error E3900: <fragment>:5:13: 'a' is borrowed, not owned, so it cannot be moved into parameter 'value'; use 'a.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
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
### The trivial-element control
An `Array with <ranged int>` element owns no heap, so an element read is a bare word that no write
can affect.
```maxon
typealias Small = int(0 to 100)

typealias SmallArray = Array with Small

function main() returns ExitCode
	var a = SmallArray.create(0)
	a.push(7)
	a.push(9)
	let x = a.get(0)
	let y = a.get(1)
	a.set(0, value: y)
	a.set(1, value: x)
	print("{a.get(0)}{a.get(1)}\n")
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

<!-- test: a-method-call-that-clears-the-array-a-loop-walks-is-refused -->
### A method that clears the array the loop walks is refused at the call
The loop lends `self.items`'s elements while the body runs, so the body's call of `wipe()`, which clears `self.items`, is
refused (`E3186`).
```maxon
type Box uses T
	export typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function add(mutates self, consumes item T)
		items.push(item)
	end 'add'

	function size() returns Count
		return items.count()
	end 'size'

	function wipe(mutates self) where T implements Droppable
		self.items.clear()
	end 'wipe'

	function collectWhileWiping(mutates self) returns Items where T implements Copyable and Droppable
		var seen = Items.create(0)
		for item in self.items 'scan'
			wipe()
			seen.push(item.clone())
		end 'scan'
		return seen
	end 'collectWhileWiping'
end 'Box'

typealias StrBox = Box with String

function main() returns ExitCode
	var b = StrBox.create()
	b.add("alpha {40 + 2} value long enough for a heap record")
	b.add("beta {40 + 2} value long enough for a heap record")
	let seen = b.collectWhileWiping()
	print("{seen.count()} [{try seen.get(0) otherwise "?"}] {b.size()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:25:4: 'self' is borrowed by the enclosing loop over 'self.items', which lends its elements while the body runs; loop over a copy: 'for x in self.items.clone()', or change it after the loop
```

<!-- test: a-static-that-clears-the-array-parameter-its-loop-walks-is-refused -->
### A `static function` that clears the array parameter its loop walks
A `static function` that does not return `Self` has no receiver; the array the loop walks is its own parameter, and
`items.clear()` in the body is refused for the lend the loop holds (`E3186`).
```maxon
type Box uses T
	export typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	static function moveWhileClearing(mutates items Items, mutates into Items) returns Count where T implements Copyable
		for item in items 'scan'
			items.clear()
			into.push(item.clone())
		end 'scan'
		return into.count()
	end 'moveWhileClearing'
end 'Box'

typealias StrBox = Box with String

typealias Words = Array with String

function main() returns ExitCode
	var xs = Words.create(0)
	xs.push("alpha {40 + 2} value long enough for a heap record")
	xs.push("beta {40 + 2} value long enough for a heap record")
	var ys = Words.create(0)
	let moved = StrBox.moveWhileClearing(xs, into: ys)
	print("{moved} [{try ys.get(0) otherwise "?"}] {xs.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:12:4: 'items' is borrowed by the enclosing loop over 'items', which lends its elements while the body runs; loop over a copy: 'for x in items.clone()', or change it after the loop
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
### A `static function` that calls a sibling static hands it the descriptor it was given
`drainAndCount` holds no element itself; it calls `Self.moveWhileClearing`, which does, so it carries the descriptor
for its own caller to fill and forwards it. `moveWhileClearing` copies each element into `into` and clears `items`
after the loop, so both elements arrive, the second count adds them again, and the source ends empty.
```maxon
type Box uses T
	export typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	static function moveWhileClearing(mutates items Items, mutates into Items) returns Count where T implements Copyable
		for item in items 'scan'
			into.push(item.clone())
		end 'scan'
		items.clear()
		return into.count()
	end 'moveWhileClearing'

	static function drainAndCount(mutates items Items, mutates into Items) returns Count where T implements Copyable
		let moved = Self.moveWhileClearing(items, into: into)
		return try moved + into.count() otherwise panic("out of range")
	end 'drainAndCount'
end 'Box'

typealias StrBox = Box with String

typealias Words = Array with String

function main() returns ExitCode
	var xs = Words.create(0)
	xs.push("alpha {40 + 2} value long enough for a heap record")
	xs.push("beta {40 + 2} value long enough for a heap record")
	var ys = Words.create(0)
	let counted = StrBox.drainAndCount(xs, into: ys)
	print("{counted} [{try ys.get(0) otherwise "?"}] {xs.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4 [alpha 42 value long enough for a heap record] 0
```

<!-- test: a-static-reaching-a-static-through-an-instance-method-passes-the-descriptor-on -->
### An instance method reaching a `static function` forwards the descriptor it carries
`relocate` is an instance method that calls `Self.moveWhileClearing`; its own receiver supplies the descriptor the
static needs, and a caller outside the type reaches the static through the alias directly. The static copies each
element into `into` and clears the receiver's array after the loop, so the destination holds both and the box ends empty.
```maxon
type Box uses T
	export typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	static function moveWhileClearing(mutates items Items, mutates into Items) returns Count where T implements Copyable
		for item in items 'scan'
			into.push(item.clone())
		end 'scan'
		items.clear()
		return into.count()
	end 'moveWhileClearing'

	function add(mutates self, consumes item T)
		items.push(item)
	end 'add'

	function relocate(mutates self, mutates into Items) returns Count where T implements Copyable
		return Self.moveWhileClearing(self.items, into: into)
	end 'relocate'

	function size() returns Count
		return items.count()
	end 'size'
end 'Box'

typealias StrBox = Box with String

typealias Words = Array with String

function main() returns ExitCode
	var b = StrBox.create()
	b.add("alpha {40 + 2} value long enough for a heap record")
	b.add("beta {40 + 2} value long enough for a heap record")
	var ys = Words.create(0)
	let moved = b.relocate(ys)
	print("{moved} [{try ys.get(0) otherwise "?"}] {b.size()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 [alpha 42 value long enough for a heap record] 0
```

<!-- test: a-static-iterating-a-record-element-holds-it-across-a-clear -->
### The same static over a record element, whose reference is an incref and not a copy
`Tag` is a record, so the descriptor's reference is an incref of the shared box rather than a copy of bytes; the
elements are copied into the destination while the loop walks them, and the source is cleared after the loop, so the
destination holds both records and the source none.
```maxon
typealias Weight = int(0 to 1000)

type Tag
	var label as String
	var weight as Weight

	static function make(consumes label String, weight Weight) returns Tag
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

	static function moveWhileClearing(mutates items Items, mutates into Items) returns Count where T implements Copyable
		for item in items 'scan'
			into.push(item.clone())
		end 'scan'
		items.clear()
		return into.count()
	end 'moveWhileClearing'
end 'Box'

typealias TagBox = Box with Tag

typealias Tags = Array with Tag

function main() returns ExitCode
	var xs = Tags.create(0)
	xs.push(Tag.make("alpha {40 + 2} label long enough for a heap record", weight: 7))
	xs.push(Tag.make("beta {40 + 2} label long enough for a heap record", weight: 9))
	var ys = Tags.create(0)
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
2 [alpha 42 label long enough for a heap record/7] 0
```

<!-- test: a-static-iterating-a-trivial-element-needs-no-reference -->
### The same static over an `int` element, whose reference is nothing
The one body serves every instantiation: for an `int` element the descriptor's retain is inert, so each element is
stored as it stands, and the source is cleared after the loop.
```maxon
typealias Count8 = int(0 to 255)

type Box uses T
	export typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	static function moveWhileClearing(mutates items Items, mutates into Items) returns Count where T implements Copyable
		for item in items 'scan'
			into.push(item.clone())
		end 'scan'
		items.clear()
		return into.count()
	end 'moveWhileClearing'
end 'Box'

typealias SmallBox = Box with Count8

typealias Smalls = Array with Count8

function main() returns ExitCode
	var xs = Smalls.create(0)
	xs.push(7)
	xs.push(9)
	var ys = Smalls.create(0)
	let moved = SmallBox.moveWhileClearing(xs, into: ys)
	print("{moved} [{try ys.get(0) otherwise 0}] {xs.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 [7] 0
```

<!-- test: a-static-of-another-generic-reached-through-an-alias-over-the-callers-parameter-gets-the-callers-descriptor -->
### A static of one generic, called through an alias written over another generic's parameter
`Outer.relocate` reaches `Inner.keepLast` through `Inner with U`, an instance over its own parameter, so the descriptor
the static takes its references through is composed from the one `relocate` was handed. `keepLast` copies each element
into `into` and clears `items` after the loop.
```maxon
type Inner uses T
	export typealias Items = Array with T

	static function keepLast(mutates items Items, mutates into Items) where T implements Copyable
		for item in items 'scan'
			into.push(item.clone())
		end 'scan'
		items.clear()
	end 'keepLast'
end 'Inner'

type Outer uses U
	typealias InnerU = Inner with U
	typealias Us = Array with U
	var us as Us

	static function create() returns Self
		return Self{us: Us.create(0)}
	end 'create'

	function add(mutates self, consumes u U)
		us.push(u)
	end 'add'

	function relocate(mutates self, mutates into Us) returns Count where U implements Copyable
		InnerU.keepLast(self.us, into: into)
		return into.count()
	end 'relocate'
end 'Outer'

typealias StrOuter = Outer with String

typealias Words = Array with String

function main() returns ExitCode
	var o = StrOuter.create()
	o.add("alpha {40 + 2} value long enough for a heap record")
	o.add("beta {40 + 2} value long enough for a heap record")
	var ys = Words.create(0)
	let n = o.relocate(ys)
	print("{n} [{try ys.get(0) otherwise "?"}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 [alpha 42 value long enough for a heap record]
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
`Box.moveWhileClearing` names the generic base without type arguments, and its arguments `xs` and `ys` are an
`Array with String`, which fixes `Box with String` through the `Items` parameters. The static takes its
references through that instance's descriptor, exactly as `StrBox.moveWhileClearing` does. The first call copies the one
element into `ys` and clears `xs`; the second finds `xs` empty and copies nothing, so `ys` still holds one element.
```maxon
type Box uses T
	export typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	static function moveWhileClearing(mutates items Items, mutates into Items) returns Count where T implements Copyable
		for item in items 'scan'
			into.push(item.clone())
		end 'scan'
		items.clear()
		return into.count()
	end 'moveWhileClearing'
end 'Box'

typealias StrBox = Box with String

typealias Words = Array with String

function main() returns ExitCode
	var xs = Words.create(0)
	xs.push("alpha {40 + 2} value long enough for a heap record")
	var ys = Words.create(0)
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
The instance the arguments fix is a record type, whose `String` field the shared body retains and releases through the descriptor the call site builds for `Box with Entry`. The record is copied into `ys` and `xs` is cleared after the loop.
```maxon
typealias Small = int(0 to 1000)

type Entry
	export var name as String
	export var n as Small

	static function create(consumes name String, n Small) returns Self
		return Self{name: name, n: n}
	end 'create'
end 'Entry'

type Box uses T
	export typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	static function moveWhileClearing(mutates items Items, mutates into Items) returns Count where T implements Copyable
		for item in items 'scan'
			into.push(item.clone())
		end 'scan'
		items.clear()
		return into.count()
	end 'moveWhileClearing'
end 'Box'

typealias Entries = Array with Entry

function main() returns ExitCode
	var xs = Entries.create(0)
	xs.push(Entry.create("alpha {40 + 2} value long enough for a heap record", n: 5))
	var ys = Entries.create(0)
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

<!-- test: a-static-storing-a-borrowed-element-of-a-never-instantiated-generic-is-refused -->
No instantiation of `Box` exists and nothing calls `moveWhileClearing`, yet the generic body is checked once against its
bounds: the loop holds `items` while the body clears it (`E3186`), and the element it lends cannot be moved into `into`
(`E3900`).
```maxon
public type Box uses T
	export typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	static function moveWhileClearing(mutates items Items, mutates into Items) returns Count where T implements Droppable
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
```maxoncstderr
error E3186: <fragment>:12:4: 'items' is borrowed by the enclosing loop over 'items', which lends its elements while the body runs; 'Array with T' cannot be copied ('Array with T' holds 'T' as its elements; the type parameter 'T' is not known to be Copyable); add the bound 'where T implements Copyable', then loop over a copy: 'for x in items.clone()', or change it after the loop
error E3900: <fragment>:13:14: 'item' is borrowed, not owned, so it cannot be moved into parameter 'value'; use 'item.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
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
error E3162: specs/generic-opaque-element-borrow-liveness/error.a-static-building-an-opaque-array-called-through-a-bare-generic-base-is-refused.maxon:22:14: 'Box' is named without type arguments and nothing binds its parameter 'T', so 'Box.emptyCount' has no layout descriptor to be handed: the base has none, and neither does this function. Name the instance with a typealias, giving each of its parameters a type argument
```

<!-- test: a-field-read-compared-against-a-call-that-reassigns-the-field-is-refused -->
### A field read held as the left operand of `==` while a call reassigns the field
`replace()` reassigns the field the left operand was read from. The comparison holds `self.current` while its other
operand is evaluated, so the call is refused (`E3186`); the fix the message names is to compare a copy.
```maxon
type Slot uses T where T implements Equatable
	var current as T
	var spare as T
	var scrub as String

	static function create(first T, second T) returns Self where T implements Copyable
		return Self{current: first.clone(), spare: second.clone(), scrub: ""}
	end 'create'

	function replace(mutates self) returns T where T implements Copyable
		self.current = self.spare.clone()
		self.scrub = "zzzzz {40 + 2} value long enough for a heap record"
		return self.spare.clone()
	end 'replace'

	function run(mutates self) returns bool where T implements Copyable
		return self.current == replace()
	end 'run'
end 'Slot'

typealias StrSlot = Slot with String

function main() returns ExitCode
	var s = StrSlot.create("alpha {40 + 2} value long enough for a heap record", second: "alpha {40 + 2} value long enough for a heap record")
	print("{s.run()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:18:26: 'self' is borrowed by the operand 'self.current', which the enclosing comparison holds while its other operand is evaluated; compare a copy: 'self.current.clone()', or compute this first into a variable
```

<!-- test: a-bare-field-read-compared-against-a-call-that-reassigns-the-field-is-refused -->
### … and the bare spelling of the field is refused the same way
`current` with no receiver written is `self.current`; the comparison holds it across `replace()` exactly as the explicit
spelling does, and the same `E3186` is reported at the bare name's column.
```maxon
type Slot uses T where T implements Equatable
	var current as T
	var spare as T
	var scrub as String

	static function create(first T, second T) returns Self where T implements Copyable
		return Self{current: first.clone(), spare: second.clone(), scrub: ""}
	end 'create'

	function replace(mutates self) returns T where T implements Copyable
		self.current = self.spare.clone()
		self.scrub = "zzzzz {40 + 2} value long enough for a heap record"
		return self.spare.clone()
	end 'replace'

	function run(mutates self) returns bool where T implements Copyable
		return current == replace()
	end 'run'
end 'Slot'

typealias StrSlot = Slot with String

function main() returns ExitCode
	var s = StrSlot.create("alpha {40 + 2} value long enough for a heap record", second: "alpha {40 + 2} value long enough for a heap record")
	print("{s.run()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:18:21: 'self' is borrowed by the operand 'self.current', which the enclosing comparison holds while its other operand is evaluated; compare a copy: 'self.current.clone()', or compute this first into a variable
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

<!-- test: a-for-element-compared-against-a-call-that-wipes-its-source-is-refused -->
### A `for` element compared against a call that wipes its source
The element is the left operand of `==`; the right operand is `wipeAndGive(extra)`, which clears the array before it
returns. The loop holds `self.items` while the body runs, so the call is refused (`E3186`).
```maxon
type Bag uses T where T implements Equatable
	export typealias Items = Array with T
	var items as Items
	var scrub as String

	static function create() returns Self
		return Self{items: Items.create(0), scrub: ""}
	end 'create'

	function add(mutates self, consumes item T)
		items.push(item)
	end 'add'

	function wipeAndGive(mutates self, consumes extra T) returns T where T implements Droppable
		self.items.clear()
		self.scrub = "zzzzz {40 + 2} value long enough for a heap record"
		return extra
	end 'wipeAndGive'

	function matches(mutates self, consumes extra T) returns bool where T implements Droppable
		for item in self.items 'scan'
			return item == wipeAndGive(extra)
		end 'scan'
		return false
	end 'matches'
end 'Bag'

typealias StrBag = Bag with String

function main() returns ExitCode
	var b = StrBag.create()
	b.add("alpha {40 + 2} value long enough for a heap record")
	print("{b.matches("alpha {40 + 2} value long enough for a heap record")}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:23:19: 'self' is borrowed by the enclosing loop over 'self.items', which lends its elements while the body runs; 'Array with T' cannot be copied ('Array with T' holds 'T' as its elements; the type parameter 'T' is not known to be Copyable); add the bound 'where T implements Copyable', then loop over a copy: 'for x in self.items.clone()', or change it after the loop
```

<!-- test: error.an-opaque-value-has-no-interpolation-door -->
An opaque value has no conversion to text, so it is never an interpolation operand: the interpolation of `self.current` is
refused (`E3016`).
```maxon
type Slot uses T
	var current as T

	static function create(consumes first T) returns Self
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
error E3016: <fragment>:10:17: Type 'T' used in string interpolation must have a toString method
```

<!-- test: a-write-through-a-let-bound-element-read-is-refused -->
`first` is a `let` bound to the element that `rows.get(0)` lends, so it borrows part of what the call lends from and
`first.push(1)` is refused (`E2013`): the write has to go to a copy held in a `var`, or to the container itself.

```maxon
typealias Count = int(0 to 1000)

typealias Row = Array with Count

typealias Rows = Array with Row

function main() returns ExitCode
	var rows = Rows.create(0)
	rows.push(Row.create(0))
	let first = try rows.get(0) otherwise Row.create(0)
	first.push(1)
	return try ((try rows.get(0) otherwise Row.create(0)).count() as ExitCode) + (rows.count() as ExitCode) otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2013: <fragment>:12:2: 'first' borrows part of what the call it is bound to lends from and cannot be changed; change the subject itself instead of a binding of it, or copy it into a var first: 'var x = first.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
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

<!-- test: a-clear-of-the-array-field-of-a-self-typed-parameter-its-loop-walks-is-refused -->
### A `for` over the array field of a `Self`-typed parameter, whose body clears that array
`walk` iterates `other.items` and clears that very array while the loop's element is live; the loop holds the array, so the
`clear` is refused (`E3186`).
```maxon
type Bag uses T where T implements Equatable
	export typealias Items = Array with T
	var items as Items
	var seen as Count

	static function create() returns Self
		return Self{items: Items.create(0), seen: 0}
	end 'create'

	function add(mutates self, consumes item T)
		items.push(item)
	end 'add'

	function observe(mutates self, item T) returns Count
		if item == item 'same'
			self.seen = try self.seen + 1 otherwise panic("out of range")
		end 'same'
		return self.seen
	end 'observe'

	function walk(mutates self, mutates other Self) returns Count where T implements Droppable
		var total = 0 as Count
		for item in other.items 'scan'
			other.items.clear()
			total = try total + observe(item) otherwise panic("out of range")
		end 'scan'
		return total
	end 'walk'
end 'Bag'

typealias StrBag = Bag with String

function main() returns ExitCode
	var a = StrBag.create()
	var b = StrBag.create()
	b.add("alpha {40 + 2} value long enough for a heap record")
	b.add("beta {40 + 2} value long enough for a heap record")
	print("{a.walk(b)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:25:10: 'other.items' is borrowed by the enclosing loop over 'other.items', which lends its elements while the body runs; 'Array with T' cannot be copied ('Array with T' holds 'T' as its elements; the type parameter 'T' is not known to be Copyable); add the bound 'where T implements Copyable', then loop over a copy: 'for x in other.items.clone()', or change it after the loop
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
