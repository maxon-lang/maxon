---
feature: array-slots
status: experimental
keywords: [array, slot, empty, managed, error]
category: memory-safety
---
# Array Slots - Empty Slot Detection

## Documentation

An `Array` is DENSE: every index in `[0, count())` holds an element. `resize` grows the live
range by exposing zero-initialized slots, and a zero is a real element only when the element is
stored INLINE and 0 is one of its values — an `int`, a `float`, a `bool`, a `byte`, a ranged typealias
whose range includes 0, a payload-free enum or union with a case whose raw value is 0. A MANAGED element (a struct, a `String`, a nested container, a boxed union) is
stored as a POINTER, so a zeroed slot is a NULL: an absence, not a value. Maxon has no default
constructor, so there is nothing correct for `resize` to put there.

`resize` on an array whose element type is managed is therefore **refused at compile time**
(**E3106**), naming the element type. Append with `push(value)`, or grow to a length in one call
with `growFilled(newLength, value:)` — both supply the element the type cannot invent.

The refusal covers the whole call, not only the growing half: which half a `resize(n)` is cannot
be known until it runs. Shrinking needs no element and stays available for every element type,
under a name that says the direction — `truncate(newLength)`.

Empty slots still exist one layer down. `__SlotArray` is the library's array whose slots below its count may be empty
(`create(n)` makes `n` of them, `fillSlot` fills one, `takeSlot` and `clearSlot` empty one); that is how a slot table whose
occupancy is tracked separately (`Map`, `Set`) is built. Reading such a slot back through `get` reports
**`ArrayError.emptySlot`** — a DIFFERENT error from `ArrayError.indexOutOfBounds`, because the
index is in range and it is the slot that is empty. Conflating the two turns "you never filled
this" into "you asked past the end", which sends the reader looking at the wrong thing. A `for` loop has no
error to report, so its element read of an empty slot PANICS with the empty-slot message rather than
handing the body a null. Where the element is held in place, an `int` or a record packed in a word, an empty slot is the
element 0 and nothing is empty. An `Array` has no empty slot below its count, so its `first` and `last` fail only on an array with
no element.

`__SlotArray` and `__ManagedMemory` are library-tier surface (E3185 outside `stdlib/` and `runtime/`), so
the cases that open an empty slot compile in the library tier
(`<!-- tier: stdlib -->`). A program's own `enum ArrayError` is its own declaration and leaves the library's untouched.

## Tests

<!-- test: error.resize-struct-element -->
### resize on a struct-element array is refused
A grown slot would hold NULL rather than a `Slot`, so `count()` would not agree with `get()`.
```maxon
typealias Integer = int(i64.min to i64.max)

type Slot
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Slot'

typealias SlotArray = Array with Slot

function main() returns ExitCode
	var arr = SlotArray.create(0)
	arr.push(Slot.create(10))
	arr.resize(3)
	return arr.count()
end 'main'
```
```maxoncstderr
error E3106: <fragment>:17:6: 'resize' is refused for an array of 'Slot': it may grow, and a grown slot holds NO element — Maxon has no default constructor — so 'count()' would not agree with 'get()'. Shrink with 'truncate(n)'; grow by appending with 'push(value)'
```

<!-- test: error.resize-string-element -->
### resize on a String-element array is refused
A `String` element is a pointer too — the refusal is about the element being MANAGED, not about
it being a struct.
```maxon
typealias StringArray = Array with String

function main() returns ExitCode
	var arr = StringArray.create(0)
	arr.resize(3)
	return arr.count()
end 'main'
```
```maxoncstderr
error E3106: <fragment>:6:6: 'resize' is refused for an array of 'String': it may grow, and a grown slot holds NO element — Maxon has no default constructor — so 'count()' would not agree with 'get()'. Shrink with 'truncate(n)'; grow by appending with 'push(value)'
```

<!-- test: error.resize-of-a-string-array-to-a-shorter-length-names-truncate -->
### resize that shortens a String array is refused as a resize, and the refusal names `truncate`
The compiler cannot know which half a `resize(n)` is, so the refusal is of the call and its words say both
directions: a shrink is `truncate(n)`.
```maxon
typealias StringArray = Array with String

function main() returns ExitCode
	var xs = StringArray.create(0)
	xs.push("alpha")
	xs.push("beta")
	xs.push("gamma")
	xs.resize(1)
	return xs.count()
end 'main'
```
```maxoncstderr
error E3106: <fragment>:9:5: 'resize' is refused for an array of 'String': it may grow, and a grown slot holds NO element — Maxon has no default constructor — so 'count()' would not agree with 'get()'. Shrink with 'truncate(n)'; grow by appending with 'push(value)'
```

<!-- test: grow-filled-managed-element -->
### growFilled is the grow that supplies the element
```maxon
typealias Integer = int(i64.min to i64.max)

type Slot
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Slot'

typealias SlotArray = Array with Slot

function main() returns ExitCode
	var arr = SlotArray.create(0)
	arr.growFilled(3, value: Slot.create(14))
	var total = 0 as Integer
	for s in arr 'sum'
		total = try total + s.value otherwise panic("out of range")
	end 'sum'
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: get-valid-slot-not-empty -->
### Get on a populated slot works fine
Getting an element from a slot that was populated via push should work without error.
```maxon
typealias Integer = int(i64.min to i64.max)

type Slot
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Slot'

typealias SlotArray = Array with Slot

function main() returns ExitCode
	var arr = SlotArray.create(0)
	arr.push(Slot.create(42))
	let result = arr.get(0)
	return try result.value as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: int-array-zero-not-empty -->
### Int array containing zero does NOT throw emptySlot
Primitive arrays store values inline. A zero value is a valid element, not an empty slot, so
`resize` stays available for them.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(0)
	arr.push(5)
	arr.resize(4)
	let val = try arr.get(0) otherwise -1
	let val2 = try arr.get(2) otherwise -1
	return try val + val2 otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: raw-open-slot-reports-empty-slot -->
<!-- tier: stdlib -->
### An empty slot of a slot array reports emptySlot
`__SlotArray.create(n)` is the layer where an unwritten slot is a defined state. Read back
through `get`, a slot that holds a `String` is `emptySlot` — NOT `indexOutOfBounds`, which would blame an index that
is perfectly in range.
```maxon
typealias Names = __SlotArray with String

function main() returns ExitCode
	var arr = Names.create(2)
	try arr.get(0) otherwise (e) 'handler'
		match e 'check'
			emptySlot then return 42
			indexOutOfBounds then return 99
		end 'check'
	end 'handler'
	arr.dropEmpty()
	return 0
end 'main'
```
```exitcode
42
```

<!-- test: past-the-end-reports-index-out-of-bounds -->
### An index past the end still reports indexOutOfBounds
The other half of the same distinction: this one really IS out of bounds.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntegerArray = Array with Integer

function main() returns ExitCode
	var arr = IntegerArray.create(0)
	arr.push(1)
	arr.push(2)
	try arr.get(5) otherwise (e) 'handler'
		match e 'check'
			emptySlot then return 42
			indexOutOfBounds then return 99
		end 'check'
	end 'handler'
	return 0
end 'main'
```
```exitcode
99
```

<!-- test: error.negative-index-is-refused-at-the-door -->
### A NEGATIVE index never reaches the distinction at all
`get`'s failure is decided from the live range, and "below the length" is true of `-1` on every signed
comparison, so a negative index that reached it would be reported as a slot that was never filled. It
never reaches it: `ElementIndex` stops at `i64.max`, so a negative is refused at `get`'s door and no
`ArrayError` of either name is ever minted. A literal is refused at compile time.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntegerArray = Array with Integer

function main() returns ExitCode
	var arr = IntegerArray.create(0)
	arr.push(1)
	arr.push(2)
	try arr.get(-1) otherwise (e) 'handler'
		match e 'check'
			emptySlot then return 42
			indexOutOfBounds then return 99
		end 'check'
	end 'handler'
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/array-slots/error.negative-index-is-refused-at-the-door.maxon:10:10: Value -1 is outside the range of 'ElementIndex' (int(0 to 18446744073709551615))
```

<!-- test: a-laundered-negative-index-fails-the-cast-to-an-element-index -->
### The same refusal when the compiler cannot fold the index
A negative the compiler cannot see is refused by the cast to `ElementIndex` at run time instead, as an `ArithmeticError`. `get` never
runs, so the result is neither `ArrayError`: both `match` arms are still written, both would return, and neither does.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntegerArray = Array with Integer

function launder(n Integer) returns Integer
	return n
end 'launder'

function main() returns ExitCode
	var arr = IntegerArray.create(0)
	arr.push(1)
	arr.push(2)
	let index = try launder(-1) as ElementIndex otherwise return 7
	try arr.get(index) otherwise (e) 'handler'
		match e 'check'
			emptySlot then return 42
			indexOutOfBounds then return 99
		end 'check'
	end 'handler'
	return 0
end 'main'
```
```exitcode
7
```

<!-- test: error.set-length-cannot-publish-slots-of-a-record-element -->
<!-- tier: stdlib -->
### setLength is refused for a record element that has no zero
A record has no default value, so the slots `setLength` publishes between the length and the capacity would hold no element and `first()` or `last()` would read one. The buffer layer refuses it as `resize` does.
```maxon
typealias Integer = int(i64.min to i64.max)

type Slot
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Slot'

typealias SlotArray = Array with Slot

function main() returns ExitCode
	var arr = SlotArray.create(0)
	arr.reserve(3)
	try arr.managed.setLength(3) otherwise panic("setLength: capacity just reserved for 3")
	let result = try arr.first() otherwise Slot.create(77)
	return result.value
end 'main'
```
```maxoncstderr
error E3106: specs/array-slots/error.set-length-cannot-publish-slots-of-a-record-element.maxon:17:18: 'resize' is refused for an array of 'Slot': it may grow, and a grown slot holds NO element — Maxon has no default constructor — so 'count()' would not agree with 'get()'. Shrink with 'truncate(n)'; grow by appending with 'push(value)'
```

<!-- test: for-over-an-empty-slot-panics -->
<!-- tier: stdlib -->
### A `for` element read of an empty slot panics
The loop reads element 0, then meets the slot `clearSlot` emptied. It panics with
the empty-slot message instead of dereferencing the null the slot holds. A `String` is held by reference, so the
empty slot of a `__SlotArray` of them is a null a `for` must not read.
```maxon
typealias Names = __SlotArray with String

function main() returns ExitCode
	var arr = Names.create(0)
	arr.push("ada")
	arr.push("bob")
	try arr.clearSlot(1) otherwise panic("a slot inside the array")

	for s in arr 'walk'
		print("{s}\n")
	end 'walk'

	return 0
end 'main'
```
```exitcode
2
```
```stdout
ada
```
```stderr
panic at for-over-an-empty-slot-panics.test:10: empty slot: element 1 of the array was never filled
Stack trace:
  in export::main
```

<!-- test: for-over-an-empty-slot-in-a-generic-body-panics -->
<!-- tier: stdlib -->
### A `for` element read of an empty slot panics in a body compiled once for every element type
`Bag` is generic, so `visit` is one compiled body for every `Element`, and its loop cannot ask at compile time
whether the element owns a record. The slot array's own record says so at run time: `create` makes `Bag with String` over
slots nothing wrote, and the loop panics at element 0 with the empty-slot message instead of taking a reference
to the null the slot holds.
```maxon
typealias Integer = int(i64.min to i64.max)

type Bag uses Element
	typealias ElementSlots = __SlotArray with Element
	var items as ElementSlots

	static function create(n Integer) returns Self
		return Self{items: ElementSlots.create(try n as ElementIndex otherwise panic("a count"))}
	end 'create'

	function visit() returns Integer
		var seen = 0 as Integer

		for e in self.items 'each'
			seen = try seen + 1 otherwise panic("a few slots")
		end 'each'

		return seen
	end 'visit'
end 'Bag'

typealias NameBag = Bag with String

function main() returns ExitCode
	let bag = NameBag.create(2)
	print("visited {bag.visit()}\n")
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at for-over-an-empty-slot-in-a-generic-body-panics.test:15: empty slot: element 0 of the array was never filled
Stack trace:
  in (export::Bag with String).visit
  in export::main
```

<!-- test: a-zero-is-an-element-in-a-generic-body-over-scalars -->
<!-- tier: stdlib -->
The twin: the same body instantiated at `Integer`, where a slot nothing wrote is the element 0 and nothing is empty, so the
loop visits both.
```maxon
typealias Integer = int(i64.min to i64.max)

type Bag uses Element
	typealias ElementSlots = __SlotArray with Element
	var items as ElementSlots

	static function create(n Integer) returns Self
		return Self{items: ElementSlots.create(try n as ElementIndex otherwise panic("a count"))}
	end 'create'

	function visit() returns Integer
		var seen = 0 as Integer

		for e in self.items 'each'
			seen = try seen + 1 otherwise panic("a few slots")
		end 'each'

		return seen
	end 'visit'
end 'Bag'

typealias NumberBag = Bag with Integer

function main() returns ExitCode
	let bag = NumberBag.create(2)
	print("visited {bag.visit()}\n")
	return 0
end 'main'
```
```stdout
visited 2
```
```exitcode
0
```

<!-- test: a-static-generic-body-clones-the-elements-of-a-loop-through-the-call-sites-descriptor -->
A `static function` that does not return `Self` has no instance, so the layout descriptor it takes a reference
through arrives from its call. The loop reads a borrowed element and the `push` stores a clone of it, so the
kept array holds a live record of its own while the source stays whole.
```maxon
typealias Integer = int(i64.min to i64.max)

type Bag uses Element
	typealias ElementArray = Array with Element
	var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	static function keepCopies(items ElementArray) returns Integer where Element implements Copyable
		var kept = ElementArray.create(0)

		for e in items 'each'
			kept.push(e.clone())
		end 'each'

		return kept.count() as Integer
	end 'keepCopies'
end 'Bag'

typealias NameBag = Bag with String

typealias NameArray = Array with String

function main() returns ExitCode
	var names = NameArray.create(0)
	names.push("a {names.count()}")
	let kept = NameBag.keepCopies(names)
	print("{kept} {names.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 1
```

<!-- test: a-program-may-declare-an-array-error-of-its-own -->
### A program's `ArrayError` is its own, and the array's errors keep their meaning
The cases above discriminate the library's `ArrayError`. A program's module is its own namespace, so an
`enum ArrayError` of its own contests nothing: its cases are its own, and `try arr.get(5)` still reports
`indexOutOfBounds` through the library's enum.
```maxon
enum ArrayError
	somethingElse
	another
end 'ArrayError'

typealias Integer = int(i64.min to i64.max)

typealias IntegerArray = Array with Integer

function ownCase() returns ArrayError
	return ArrayError.another
end 'ownCase'

function main() returns ExitCode
	var arr = IntegerArray.create(0)
	arr.push(1)
	try arr.get(5) otherwise (e) 'handler'
		match e 'check'
			emptySlot then return 42
			indexOutOfBounds then return 99
		end 'check'
	end 'handler'
	match ownCase() 'own'
		somethingElse then return 1
		another then return 2
	end 'own'
	return 0
end 'main'
```
```exitcode
99
```

<!-- test: error.set-length-cannot-publish-slots-of-an-enum-whose-raw-values-exclude-zero -->
<!-- tier: stdlib -->
`setLength` is refused for an enum element whose raw values exclude 0 as it is for a ranged alias: the unwritten slot is zero, which names no case.
```maxon
enum Level
	low = 10
	high = 20
end 'Level'

typealias LevelArray = Array with Level

function main() returns ExitCode
	var levels = LevelArray.create(0)
	levels.reserve(1)
	try levels.managed.setLength(1) otherwise panic("setLength: capacity just reserved for 1")
	return levels.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3106: specs/array-slots/error.set-length-cannot-publish-slots-of-an-enum-whose-raw-values-exclude-zero.maxon:12:21: 'resize' is refused for an array of 'Level': it may grow, and the grown slots are zero and zero is not a value of 'Level'. Shrink with 'truncate(n)'; grow with 'push(value)' or 'growFilled(n, value:)'
```

<!-- test: error.set-length-cannot-publish-slots-of-an-element-that-excludes-zero -->
<!-- tier: stdlib -->
`setLength` publishes the slots between the length and the capacity, and a slot nothing wrote is zero, which is not a `NonZero`. The buffer layer refuses it as `resize` does, so no read hands out a `NonZero` that is zero.
```maxon
typealias NonZero = int(1 to i64.max)

typealias NonZeroArray = Array with NonZero

function main() returns ExitCode
	var xs = NonZeroArray.create(0)
	xs.reserve(1)
	try xs.managed.setLength(1) otherwise panic("setLength: capacity just reserved for 1")
	let d = try xs.get(0) otherwise 1
	return 100 / d
end 'main'
```
```maxoncstderr
error E3106: specs/array-slots/error.set-length-cannot-publish-slots-of-an-element-that-excludes-zero.maxon:9:17: 'resize' is refused for an array of 'NonZero': it may grow, and the grown slots are zero and zero is not a value of 'NonZero'. Shrink with 'truncate(n)'; grow with 'push(value)' or 'growFilled(n, value:)'
```
