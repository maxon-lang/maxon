---
feature: managed-memory-shift-swap
status: stable
keywords: [managed-memory, buffer, swap, insert, remove, ownership, sort]
category: dev
---

# `__ManagedMemory` — `remove` and `swap`, and the slides of an array's `insert` and `remove`

## Documentation

Operations that RELOCATE elements inside a buffer rather than producing or consuming them. The array's
`insert(at, value:)` and `remove(at)` slide the elements above `at` one slot, and every sort exchanges slots
with `swap`, so the whole growable-array surface rests on them. `xs.managed` is the array seen as its buffer,
so the buffer's `remove` and the array's are one operation.

- `insert(at, value:)` — slide the elements of `[at, count)` UP one slot and store the value in slot `at`. The
  count grows first, so the slide lands on a slot that no element holds and releases nothing: every element is
  moved, none is copied or dropped. An `at` at or past the count is the end: the value is appended after the last
  live element, whatever room is reserved.
- `remove(at)` returns Element — load the element at `at`, slide the tail down one slot, ERASE the slot the slide
  vacated at the top, and decrement the count. The bound is the count, never the capacity; an `at` at or past it
  throws `indexOutOfBounds` and moves nothing. **No teardown runs**: the element is HANDED OUT, so it leaves
  owned by its receiver. The vacated top slot must still be erased, because it holds a duplicate of a pointer
  the array no longer owns.
- `swap(i, j:)` — exchange the raw `element_size` bytes of two slots with **NO refcount
  traffic**. Bound is the count; throws `indexOutOfBounds`.

An index is an `ElementIndex`, which holds no negative number. The bound checks compare it against the count
without forming a sum that can wrap, so the largest `ElementIndex` is refused by `remove` and is the end for
`insert`.

The cases that reach a buffer through `.managed`, which only a source file under `stdlib/` or `runtime/` may
write (E3185 anywhere else), compile in the library tier (`<!-- tier: stdlib -->`).

### Why `swap` cannot be `get` + `set`

⭐⭐ **A SWAP MOVES OWNERSHIP BETWEEN SLOTS; IT NEITHER CREATES NOR DESTROYS ONE.** Both
occupants stay live inside the container and both refcounts are unchanged. Routing it
through `get`+`set` instead makes `set` do what `set` correctly does for an OVERWRITE —
release the displaced occupant — while a borrowed copy of that very element is still
waiting to be stored into the other slot. The element is freed mid-swap and the other slot
is left pointing at reclaimed memory: the use-after-free that a sort of managed elements would
meet.

## Tests

<!-- test: remove-from-a-buffer-of-bytes -->
<!-- tier: stdlib -->
`remove` on the BUFFER surface, whose bound is the same `length` the `Array` spelling uses.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function main() returns ExitCode
	var arr = ByteArray.create(0)
	arr.push(10)
	arr.push(20)
	arr.push(30)
	let gone = try arr.managed.remove(1) otherwise return 99
	return try ((gone as Count) + arr.managed.length()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
22
```

<!-- test: remove-out-of-range-is-index-out-of-bounds -->
<!-- tier: stdlib -->
The bound is `length`, so an index at `length` is refused even though the slot is inside
capacity.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function main() returns ExitCode
	var arr = ByteArray.create(0)
	arr.push(10)
	arr.reserve(16)
	let gone = try arr.managed.remove(1) otherwise 7
	return gone
end 'main'
```
```exitcode
7
```

<!-- test: remove-hands-the-string-out-and-erases-the-slot -->
<!-- tier: stdlib -->
The removed element is HANDED OUT, so nothing is torn down here — and the slot the tail
slide vacated still holds a duplicate of a pointer this record no longer owns, so it must
be erased. A leak or a double free is the failure; the run is leak-gated.
```maxon
typealias StrArray = Array with String

function main() returns ExitCode
	var xs = StrArray.create(0)
	xs.push("first heap string long enough to require an allocation")
	xs.push("second heap string long enough to require an allocation")
	xs.push("third heap string long enough to require an allocation")
	let gone = try xs.managed.remove(0) otherwise return 99
	let first = xs.get(0)
	let second = xs.get(1)
	print("{gone}\n")
	print("{first}\n")
	print("{second}\n")
	return try xs.managed.length() as ExitCode otherwise panic("out of range")
end 'main'
```
```stdout
first heap string long enough to require an allocation
second heap string long enough to require an allocation
third heap string long enough to require an allocation
```
```exitcode
2
```

<!-- test: insert-at-the-front-of-strings-moves-each-string-once -->
`insert(0, …)` over three live strings slides every one of them up a slot and writes the new string into
slot 0. The slide moves each string and creates no second owner of any: teardown releases each of the four
exactly once. A duplicate left behind by the slide would be released twice, and a string the slide
dropped would leak, which the leak gate reports.
```maxon
typealias StrArray = Array with String

function main() returns ExitCode
	var xs = StrArray.create(0)
	xs.push("alpha {40 + 2} heap string one")
	xs.push("beta {40 + 2} heap string two")
	xs.push("gamma {40 + 2} heap string three")
	xs.insert(0, value: "delta {40 + 2} heap string four")
	print("{xs.count()}\n")
	for s in xs 'each'
		print("{s}\n")
	end 'each'
	return 0
end 'main'
```
```stdout
4
delta 42 heap string four
alpha 42 heap string one
beta 42 heap string two
gamma 42 heap string three
```
```exitcode
0
```

<!-- test: an-index-at-the-top-of-its-range-is-refused-by-remove-and-appends-for-insert -->
⭐ **THE RANGE CHECK CANNOT BE WRAPPED.** An index at the very top of `ElementIndex` is past every count. A check
that added one to it in a word of that width would wrap to 0 and pass. `remove` refuses it with
`indexOutOfBounds` and moves nothing, and `insert` takes it as an index past the end and appends.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntegerArray = Array with Integer

function main() returns ExitCode
	var xs = IntegerArray.create(0)
	xs.push(1)
	xs.push(2)
	xs.push(3)
	xs.push(4)
	let top = 18446744073709551615 as ElementIndex
	try xs.remove(top) otherwise (e) 'refused'
		print("remove: {e.name}\n")
	end 'refused'
	xs.insert(top, value: 5)
	for x in xs 'each'
		print("{x}\n")
	end 'each'
	return 0
end 'main'
```
```stdout
remove: indexOutOfBounds
1
2
3
4
5
```
```exitcode
0
```

<!-- test: an-insert-at-or-past-the-live-end-appends-over-strings-and-moves-nothing -->
The live end is the count, never the capacity: an `insert` at the count, or at an index past it, writes the new
string after the last live one even with room reserved, and slides nothing. Every string stays in its slot and
teardown releases each once, so the run ends clean.
```maxon
typealias StrArray = Array with String

function main() returns ExitCode
	var xs = StrArray.create(0)
	xs.push("alpha {40 + 2} heap string one")
	xs.push("beta {40 + 2} heap string two")
	xs.push("gamma {40 + 2} heap string three")
	xs.reserve(8)
	xs.insert(3, value: "delta {40 + 2} heap string four")
	xs.insert(7, value: "epsilon {40 + 2} heap string five")
	print("{xs.count()}\n")
	for s in xs 'each'
		print("{s}\n")
	end 'each'
	return 0
end 'main'
```
```stdout
5
alpha 42 heap string one
beta 42 heap string two
gamma 42 heap string three
delta 42 heap string four
epsilon 42 heap string five
```
```exitcode
0
```

<!-- test: remove-is-bounded-by-the-count-not-the-capacity -->
<!-- tier: stdlib -->
`remove` is bounded by the count, not the capacity. With three live bytes and room for sixteen, the index
of the first reserved slot, and the index that is the whole capacity, are both `indexOutOfBounds`, and a
refusal moves nothing.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function main() returns ExitCode
	var arr = ByteArray.create(0)
	arr.push(10)
	arr.push(20)
	arr.push(30)
	arr.reserve(16)
	let capacity = try arr.managed.capacity() as ElementIndex otherwise panic("a capacity is an index")
	try arr.remove(arr.count()) otherwise (e) 'pastCount'
		print("past the count: {e.name}\n")
	end 'pastCount'
	try arr.remove(capacity) otherwise (e) 'wholeCapacity'
		print("the whole capacity: {e.name}\n")
	end 'wholeCapacity'
	for b in arr 'each'
		print("{b}\n")
	end 'each'
	return 0
end 'main'
```
```stdout
past the count: indexOutOfBounds
the whole capacity: indexOutOfBounds
10
20
30
```
```exitcode
0
```

<!-- test: removing-the-last-string-slides-nothing -->
`remove` of the last index has no element above it to slide down. The string is handed out, every other string
stays in its slot, and teardown releases each once: the leak gate is the assertion.
```maxon
typealias StrArray = Array with String

function main() returns ExitCode
	var xs = StrArray.create(0)
	xs.push("alpha {40 + 2} heap string one")
	xs.push("beta {40 + 2} heap string two")
	xs.push("gamma {40 + 2} heap string three")
	let gone = xs.remove(2)
	print("{xs.count()}\n")
	for s in xs 'each'
		print("{s}\n")
	end 'each'
	print("{gone}\n")
	return 0
end 'main'
```
```stdout
2
alpha 42 heap string one
beta 42 heap string two
gamma 42 heap string three
```
```exitcode
0
```

<!-- test: swap-two-byte-slots -->
<!-- tier: stdlib -->
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function main() returns ExitCode
	var arr = ByteArray.create(0)
	arr.push(10)
	arr.push(20)
	arr.push(30)
	try arr.managed.swap(0, j: 2) otherwise return 99
	return try ((arr.get(0)) * 2 + (arr.get(2))) as ExitCode otherwise panic("(arr.get(0)) * 2 + (arr.get(2)) is not an exit code")
end 'main'
```
```exitcode
70
```

<!-- test: swap-a-slot-with-itself-is-a-no-op -->
<!-- tier: stdlib -->
`i == j` returns before touching the buffer. Under a byte-exchange loop that read both
slots first it would still be correct; under a get+set implementation it would decref the
element and store the pointer it just released.
```maxon
typealias StrArray = Array with String

function main() returns ExitCode
	var xs = StrArray.create(0)
	xs.push("only heap string long enough to require an allocation")
	try xs.managed.swap(0, j: 0) otherwise return 99
	let only = xs.get(0)
	print("{only}\n")
	return try xs.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```stdout
only heap string long enough to require an allocation
```
```exitcode
1
```

<!-- test: swap-out-of-range-is-index-out-of-bounds -->
<!-- tier: stdlib -->
Both indices are bounded by `length`, not capacity.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function main() returns ExitCode
	var arr = ByteArray.create(0)
	arr.push(10)
	arr.reserve(16)
	try arr.managed.swap(0, j: 4) otherwise return 5
	return 0
end 'main'
```
```exitcode
5
```

<!-- test: swap-managed-elements-keeps-both-alive -->
<!-- tier: stdlib -->
⭐⭐ **THE CASE THE CORPUS COMMENT NAMES.** Under a `get`+`set` implementation the `set`
into slot 0 releases the string it displaces while the borrowed copy of that string is
still in flight toward slot 1 — so slot 1 ends up holding reclaimed memory and printing it
is a use-after-free. With a raw byte exchange both refcounts are untouched and both
strings print. A wrong answer here is a corrupted string; a double free is exit 101.
```maxon
typealias StrArray = Array with String

function main() returns ExitCode
	var xs = StrArray.create(0)
	xs.push("alpha heap string long enough to require an allocation")
	xs.push("beta heap string long enough to require an allocation")
	try xs.managed.swap(0, j: 1) otherwise return 99
	let first = xs.get(0)
	let second = xs.get(1)
	print("{first}\n")
	print("{second}\n")
	return try xs.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```stdout
beta heap string long enough to require an allocation
alpha heap string long enough to require an allocation
```
```exitcode
2
```

<!-- test: swapping-managed-elements-through-a-whole-reversal -->
<!-- tier: stdlib -->
A reversal is the sort's inner move, and it runs the swap once per pair. Every element is
relocated and none is created or destroyed, so the element count at teardown must be
exactly what was pushed — the leak gate is the assertion.
```maxon
typealias StrArray = Array with String

function main() returns ExitCode
	var xs = StrArray.create(0)
	xs.push("one heap string long enough to require an allocation")
	xs.push("two heap string long enough to require an allocation")
	xs.push("three heap string long enough to require an allocation")
	xs.push("four heap string long enough to require an allocation")
	var lo = 0 as Count
	var hi = xs.count() - 1
	while lo < hi 'reverse'
		try xs.managed.swap(lo, j: hi) otherwise return 99
		lo = lo + 1
		hi = hi - 1
	end 'reverse'
	for s in xs 'each'
		print("{s}\n")
	end 'each'
	return try xs.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```stdout
four heap string long enough to require an allocation
three heap string long enough to require an allocation
two heap string long enough to require an allocation
one heap string long enough to require an allocation
```
```exitcode
4
```

<!-- test: swap-bit-packed-bool-slots -->
<!-- tier: stdlib -->
A swap of two `bool` slots exchanges the two values and leaves the third slot as it was.
```maxon
typealias Flags = Array with bool

function main() returns ExitCode
	var flags = Flags.create(0)
	flags.push(true)
	flags.push(false)
	flags.push(false)
	try flags.managed.swap(0, j: 1) otherwise return 99
	let atZero = flags.get(0)
	let atOne = flags.get(1)
	var total = 0 as ExitCode
	if atZero 'zero'
		total = total + 1
	end 'zero'
	if atOne 'one'
		total = total + 2
	end 'one'
	return total
end 'main'
```
```exitcode
2
```
