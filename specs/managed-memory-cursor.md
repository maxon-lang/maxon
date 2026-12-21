---
feature: managed-memory-cursor
status: stable
keywords: [managed-memory, cursor, iterator, bytearray, ownership]
category: dev
---

# `__ManagedMemoryCursor`

## Documentation

`__ManagedMemory.createCursor()` hands back a `__ManagedMemoryCursor with Element` — a
navigable position inside the buffer. Navigation never moves it to an invalid position: every
navigation member (`advance`, `retreat`, `seek`, `peek`) is throwing and refuses rather than
moving. `createCursor()` itself throws on an EMPTY buffer, because there is no valid position to
start at.

`stdlib/Array.maxon`'s `ArrayIterator` is the only consumer and therefore the spec:
it stores one in a field and forwards all six members, re-labelling the buffer's failures
as `IterationError`. The type is library-tier surface, so every case here compiles as a
library-tier source (`<!-- tier: stdlib -->`).

### The cursor BORROWS its source

A cursor is a second reader of a buffer it does not own. It holds a borrow of the source until its scope
ends, so the source cannot be changed or moved while the cursor lives (E3186: a `push`, a `clear`), and a
source that ends with the statement that creates the cursor is refused (E3927): bind it to a variable first.
Because the source cannot change under a cursor, the cursor's position is always inside the live buffer.

⚠ A grown slot holds no element, so `setLength` of a buffer of an element that has no zero value (a `String`)
is refused (E3106) as `resize` is, and no cursor meets an empty slot.

## Tests

<!-- test: cursor-reads-the-first-element -->
<!-- tier: stdlib -->
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function main() returns ExitCode
	var arr = ByteArray.create(0)
	arr.push(10)
	arr.push(20)
	arr.push(30)
	let cursor = try arr.managed.createCursor() otherwise return 99
	return cursor.current()
end 'main'
```
```exitcode
10
```

<!-- test: cursor-advances-across-the-whole-buffer -->
<!-- tier: stdlib -->
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function main() returns ExitCode
	var arr = ByteArray.create(0)
	arr.push(10)
	arr.push(20)
	arr.push(30)
	var cursor = try arr.managed.createCursor() otherwise return 99
	var total = cursor.current()
	try cursor.advance() otherwise return 98
	total = try total + cursor.current() otherwise panic("out of range")
	try cursor.advance() otherwise return 97
	total = try total + cursor.current() otherwise panic("out of range")
	return total
end 'main'
```
```exitcode
60
```

<!-- test: cursor-index-reports-the-position -->
<!-- tier: stdlib -->
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function main() returns ExitCode
	var arr = ByteArray.create(0)
	arr.push(10)
	arr.push(20)
	arr.push(30)
	var cursor = try arr.managed.createCursor() otherwise return 99
	try cursor.advance() otherwise return 98
	try cursor.advance() otherwise return 97
	return try cursor.index() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: advancing-past-the-last-element-throws-and-does-not-move -->
<!-- tier: stdlib -->
The cursor is refused rather than moved, so `index()` still reports the last valid
position afterwards.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function main() returns ExitCode
	var arr = ByteArray.create(0)
	arr.push(10)
	arr.push(20)
	var cursor = try arr.managed.createCursor() otherwise return 99
	try cursor.advance() otherwise return 98
	try cursor.advance() otherwise 'atEnd'
		return try cursor.index() + cursor.current() otherwise panic("out of range")
	end 'atEnd'
	return 0
end 'main'
```
```exitcode
21
```

<!-- test: cursor-retreats -->
<!-- tier: stdlib -->
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function main() returns ExitCode
	var arr = ByteArray.create(0)
	arr.push(10)
	arr.push(20)
	arr.push(30)
	var cursor = try arr.managed.createCursor() otherwise return 99
	try cursor.advance() otherwise return 98
	try cursor.advance() otherwise return 97
	try cursor.retreat() otherwise return 96
	return cursor.current()
end 'main'
```
```exitcode
20
```

<!-- test: retreating-from-the-first-element-throws -->
<!-- tier: stdlib -->
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function main() returns ExitCode
	var arr = ByteArray.create(0)
	arr.push(10)
	arr.push(20)
	var cursor = try arr.managed.createCursor() otherwise return 99
	try cursor.retreat() otherwise return 5
	return 0
end 'main'
```
```exitcode
5
```

<!-- test: cursor-seeks-to-an-absolute-position -->
<!-- tier: stdlib -->
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function main() returns ExitCode
	var arr = ByteArray.create(0)
	arr.push(10)
	arr.push(20)
	arr.push(30)
	arr.push(40)
	var cursor = try arr.managed.createCursor() otherwise return 99
	try cursor.seek(3) otherwise return 98
	return try cursor.current() + cursor.index() otherwise panic("out of range")
end 'main'
```
```exitcode
43
```

<!-- test: seeking-out-of-range-throws -->
<!-- tier: stdlib -->
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function main() returns ExitCode
	var arr = ByteArray.create(0)
	arr.push(10)
	arr.push(20)
	var cursor = try arr.managed.createCursor() otherwise return 99
	try cursor.seek(2) otherwise return 5
	return 0
end 'main'
```
```exitcode
5
```

<!-- test: cursor-peeks-ahead-without-moving -->
<!-- tier: stdlib -->
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function main() returns ExitCode
	var arr = ByteArray.create(0)
	arr.push(10)
	arr.push(20)
	arr.push(30)
	let cursor = try arr.managed.createCursor() otherwise return 99
	let ahead = try cursor.peek(2) otherwise return 98
	return try ahead + cursor.index() otherwise panic("out of range")
end 'main'
```
```exitcode
30
```

<!-- test: peeking-past-the-end-throws -->
<!-- tier: stdlib -->
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function main() returns ExitCode
	var arr = ByteArray.create(0)
	arr.push(10)
	arr.push(20)
	let cursor = try arr.managed.createCursor() otherwise return 99
	let ahead = try cursor.peek(2) otherwise 5
	return ahead
end 'main'
```
```exitcode
5
```

<!-- test: a-cursor-over-an-empty-buffer-is-refused -->
<!-- tier: stdlib -->
There is no valid position to start at, so the cursor is never minted.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function main() returns ExitCode
	let arr = ByteArray.create(0)
	let cursor = try arr.managed.createCursor() otherwise return 5
	return cursor.current()
end 'main'
```
```exitcode
5
```

<!-- test: the-refused-cursor-strands-nothing -->
<!-- tier: stdlib -->
The empty question is asked BEFORE anything is allocated, so the refused path allocates
nothing and owes nothing: building the record, stamping every field and only then raising
would leave the throw EDGE holding a release, which leaks. This runs the refusal a hundred
times because a single stranded allocation is easy
to miss and a hundred are not; the leak gate is the assertion.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function main() returns ExitCode
	var refusals = 0 as Count
	for _ in 0 upto 100 'many'
		let arr = ByteArray.create(0)
		let cursor = try arr.managed.createCursor() otherwise 'empty'
			refusals = refusals + 1
			continue
		end 'empty'
		refusals = refusals + (cursor.current() as Count)
	end 'many'
	return try refusals as ExitCode otherwise panic("refusals is not an exit code")
end 'main'
```
```exitcode
100
```

<!-- test: a-cursor-over-a-word-element-strides-by-the-word -->
<!-- tier: stdlib -->
The stride is the RECORD's `element_size@24`, read live, so one cursor serves every
element width.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(1000)
	arr.push(2000)
	arr.push(3000)
	var cursor = try arr.managed.createCursor() otherwise return 99
	try cursor.seek(2) otherwise return 98
	return try (cursor.current() / 1000) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: a-cursor-over-strings-reads-each-element -->
<!-- tier: stdlib -->
`current()` takes its own reference to the element it reads, and releases it when the read value
is dropped. The buffer still owns every element, and the run is leak-gated.
```maxon
typealias StrArray = Array with String

function main() returns ExitCode
	var xs = StrArray.create(0)
	xs.push("alpha heap string long enough to require an allocation")
	xs.push("beta heap string long enough to require an allocation")
	var cursor = try xs.managed.createCursor() otherwise return 99
	print("{cursor.current()}\n")
	try cursor.advance() otherwise return 98
	print("{cursor.current()}\n")
	return try xs.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```stdout
alpha heap string long enough to require an allocation
beta heap string long enough to require an allocation
```
```exitcode
2
```

<!-- test: a-cursor-over-a-temporary-source-is-refused -->
<!-- tier: stdlib -->
A cursor borrows its source and owns nothing, so a source that ends with the statement that creates the cursor
would leave the cursor reading a released record; the cursor of `makeBuffer().managed.createCursor()` is refused
(E3927), and the source is bound to a variable first.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function makeBuffer() returns ByteArray
	var arr = ByteArray.create(0)
	arr.push(4)
	arr.push(9)
	return arr
end 'makeBuffer'

function main() returns ExitCode
	let cursor = try makeBuffer().managed.createCursor() otherwise return 99
	var churn = 0 as Count
	for _ in 0 upto 500 'churn'
		let scratch = ByteArray.create(0)
		scratch.push(200)
		churn = try churn + scratch.count() otherwise panic("out of range")
	end 'churn'
	return try cursor.current() + (try cursor.peek(1) otherwise 0) otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3927: <fragment>:14:15: 'cursor' holds a borrow of a value that ends with this statement, or of one the compiler cannot follow here; bind what it borrows to a variable first, and make the value from that variable
```

<!-- test: error.the-cursor-roster-is-the-surface -->
<!-- tier: stdlib -->
The refusal RENDERS the roster the dispatch consults, so the sentence cannot claim a member
the arms do not serve — and a roster member with no arm reaches a panic naming the list
instead of being handed this sentence. Six members, and `advanceBy`/`retreatBy` are
deliberately not among them: they are `Iterator`/`BidirectionalIterator` extension methods
written in the corpus in terms of `advance`/`retreat`, so they never reach a compiler arm.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function main() returns ExitCode
	var arr = ByteArray.create(0)
	arr.push(10)
	let cursor = try arr.managed.createCursor() otherwise return 99
	return cursor.frobnicate()
end 'main'
```
```maxoncstderr
error E2015: specs/managed-memory-cursor/error.the-cursor-roster-is-the-surface.maxon:10:16: Unsupported: `__ManagedMemoryCursor` member 'frobnicate' — the compiler provides advance/clone/current/index/peek/retreat/seek; that list IS the surface, so nothing else is served here
```

<!-- test: clearing-the-source-under-a-live-cursor-is-refused -->
<!-- tier: stdlib -->
A cursor holds a borrow of its source until its scope ends, so `clear()` of the source, which would release
every element the cursor names, is refused (E3186).
```maxon
typealias StrArray = Array with String

function main() returns ExitCode
	var xs = StrArray.create(0)
	xs.push("alpha heap string long enough to require an allocation")
	xs.push("beta heap string long enough to require an allocation")
	let cursor = try xs.managed.createCursor() otherwise return 99
	xs.clear()
	print("{cursor.current()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:9:2: 'xs' is borrowed by 'cursor', which holds a borrow of it until its scope ends, so 'xs' cannot be changed or moved here; change it after that scope, or end the borrowing value in a block of its own
```

<!-- test: pushing-to-the-source-under-a-live-cursor-is-refused -->
<!-- tier: stdlib -->
Pushes to a source reallocate its buffer, which a cursor still names, so a `push` while a cursor holds a borrow
of the source is refused (E3186).
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function main() returns ExitCode
	var arr = ByteArray.create(0)
	arr.push(10)
	var cursor = try arr.managed.createCursor() otherwise return 99
	for _ in 0 upto 64 'grow'
		arr.push(20)
	end 'grow'
	let first = cursor.current()
	try cursor.advance() otherwise return 98
	return try first + cursor.current() otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3186: <fragment>:11:3: 'arr' is borrowed by 'cursor', which holds a borrow of it until its scope ends, so 'arr' cannot be changed or moved here; change it after that scope, or end the borrowing value in a block of its own
```

<!-- test: set-length-cannot-publish-slots-of-a-string-element -->
<!-- tier: stdlib -->
`setLength` publishes the slots between the length and the capacity, which nothing filled, and a `String` slot
holds no element until one is written, so growing a buffer of strings with `setLength` is refused (E3106) as
`resize` is: no cursor can meet an empty slot.
```maxon
typealias StrArray = Array with String

function main() returns ExitCode
	let xs = StrArray.create(0)
	xs.push("alpha heap string long enough to require an allocation")
	xs.reserve(3)
	try xs.managed.setLength(3) otherwise panic("setLength: capacity just reserved for 3")
	let cursor = try xs.managed.createCursor() otherwise return 99
	print("{cursor.current()}\n")
	try cursor.advance() otherwise return 98
	print("{cursor.current()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3106: specs/managed-memory-cursor/set-length-cannot-publish-slots-of-a-string-element.maxon:8:17: 'resize' is refused for an array of 'String': it may grow, and a grown slot holds NO element — Maxon has no default constructor — so 'count()' would not agree with 'get()'. Shrink with 'truncate(n)'; grow by appending with 'push(value)'
```

<!-- test: a-cursor-stored-in-a-generic-struct-field -->
<!-- tier: stdlib -->
⭐⭐ **THIS IS `stdlib/Array.maxon:490-531`'s `ArrayIterator`, AND IT IS WHY THIS TYPE EXISTS.**
Naming `__ManagedMemoryCursor with Element` inside a generic type, storing one in a field and
forwarding its members is the exact shape that module needs. The iterator owns the cursor, the cursor holds the source, and the whole chain
is released when the iterator goes out of scope — the leak gate is what says so.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

type SeqIterator uses Element
	export typealias ElementMemory = __ManagedMemory with Element
	typealias RawCursor = __ManagedMemoryCursor with Element
	var raw as RawCursor

	static function create(source ElementMemory) returns Self throws ArrayError
		let cursor = try source.createCursor() otherwise throw ArrayError.indexOutOfBounds
		return Self{raw: cursor}
	end 'create'

	function current() returns Element where Element implements Copyable
		return raw.current().clone()
	end 'current'

	function index() returns Integer
		return try raw.index() as Integer otherwise panic("out of range")
	end 'index'

	function advance(mutates self) throws ArrayError
		try raw.advance() otherwise throw ArrayError.indexOutOfBounds
	end 'advance'
end 'SeqIterator'

typealias ByteIter = SeqIterator with Byte

function main() returns ExitCode
	var arr = ByteArray.create(0)
	arr.push(10)
	arr.push(20)
	arr.push(30)
	var it = try ByteIter.create(arr.managed) otherwise return 99
	var total = 0 as Count
	total = total + (it.current() as Count)
	try it.advance() otherwise return 98
	total = total + (it.current() as Count)
	try it.advance() otherwise return 97
	total = total + (it.current() as Count)
	return try ((total as Integer) + it.index()) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
62
```

<!-- test: a-generic-iterator-over-a-managed-element -->
<!-- tier: stdlib -->
The same generic body instantiated at a MANAGED element. `current()` hands back its own
reference to each string, which the reader releases; a reference too few is a corrupted string
or a crash, and one too many is a leak at exit 101.
```maxon
typealias StrArray = Array with String

type SeqIterator uses Element
	export typealias ElementMemory = __ManagedMemory with Element
	typealias RawCursor = __ManagedMemoryCursor with Element
	var raw as RawCursor

	static function create(source ElementMemory) returns Self throws ArrayError
		let cursor = try source.createCursor() otherwise throw ArrayError.indexOutOfBounds
		return Self{raw: cursor}
	end 'create'

	function current() returns Element where Element implements Copyable
		return raw.current().clone()
	end 'current'

	function advance(mutates self) throws ArrayError
		try raw.advance() otherwise throw ArrayError.indexOutOfBounds
	end 'advance'
end 'SeqIterator'

typealias StrIter = SeqIterator with String

function main() returns ExitCode
	var xs = StrArray.create(0)
	xs.push("alpha heap string long enough to require an allocation")
	xs.push("beta heap string long enough to require an allocation")
	var it = try StrIter.create(xs.managed) otherwise return 99
	print("{it.current()}\n")
	try it.advance() otherwise return 98
	print("{it.current()}\n")
	return try xs.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```stdout
alpha heap string long enough to require an allocation
beta heap string long enough to require an allocation
```
```exitcode
2
```

<!-- test: a-cursor-in-a-loop-strands-nothing -->
<!-- tier: stdlib -->
One cursor per trip, each dropped at the loop body's scope exit. A missing release is a
leak the gate catches; a double release is a crash.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function main() returns ExitCode
	var arr = ByteArray.create(0)
	arr.push(1)
	arr.push(2)
	var total = 0 as Count
	for _ in 0 upto 200 'many'
		let cursor = try arr.managed.createCursor() otherwise return 99
		total = total + (cursor.current() as Count)
	end 'many'
	return (total / 200) as ExitCode
end 'main'
```
```exitcode
1
```

<!-- test: error.a-cursor-alias-cannot-be-created -->
<!-- tier: stdlib -->
### `Cur.create()` is REFUSED, never a compiler PANIC
⛔⛔ **A REFUSAL, NOT A STACK TRACE IN FRONT OF AN AUTHOR.** A cursor is
`ManagedMemoryCursorBuiltinBaseName`'s *"SECOND type no source can construct"* — only
`__ManagedMemory.createCursor()` mints one — so `ProgramSignatures.instanceHasBuiltinCreate` names it beside
the node handle as a builtin without a `create`. Admitted at that gate, this program would meet
`Parser.requireContainerColumnTypes`' *"a container admitted there owes an arm here"* **panic**, which a
cursor can never satisfy because it has no columns to gate.

⇒ The predicate names both uncreatable builtins, so the refusal is the one the node handle
gets: the sentence `containerStaticSurfaceSentence` owns, anchored on the member the author wrote.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Cur = __ManagedMemoryCursor with Int

function main() returns ExitCode
	var c = Cur.create()
	return 0
end 'main'
```
```maxoncstderr
error E2073: specs/managed-memory-cursor/error.a-cursor-alias-cannot-be-created.maxon:7:14: `__ManagedMemoryCursor` static method 'create' — a cursor has no static surface at all, not even `create()`: one exists only because a `__ManagedMemory` handed it out, and `createCursor()` is what mints one
```

<!-- test: error.a-cursor-alias-has-no-other-static-either -->
<!-- tier: stdlib -->
### The same sentence for a static that was never going to exist
The second half of the same defect, through the OTHER door: an unknown static reaches
`containerStaticSurfaceSentence` directly (`parseBuiltinContainerStaticCall`), and that router had no
cursor arm either — so this program met **its** panic rather than `Cur.create()`'s. Two doors, one missing
arm apiece, and neither could be reached from the other's fix.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Cur = __ManagedMemoryCursor with Int

function main() returns ExitCode
	var c = Cur.frobnicate()
	return 0
end 'main'
```
```maxoncstderr
error E2073: specs/managed-memory-cursor/error.a-cursor-alias-has-no-other-static-either.maxon:7:14: `__ManagedMemoryCursor` static method 'frobnicate' — a cursor has no static surface at all, not even `create()`: one exists only because a `__ManagedMemory` handed it out, and `createCursor()` is what mints one
```

<!-- test: error.a-cursor-alias-create-is-refused-as-a-value -->
<!-- tier: stdlib -->
The READ door asks the same roster as the call door, so `Cur.create` is the cursor's own refusal and never a
claim that `create` is a method.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Cur = __ManagedMemoryCursor with Int

function main() returns ExitCode
	let f = Cur.create
	return 0
end 'main'
```
```maxoncstderr
error E2073: specs/managed-memory-cursor/error.a-cursor-alias-create-is-refused-as-a-value.maxon:7:14: `__ManagedMemoryCursor` static method 'create' — a cursor has no static surface at all, not even `create()`: one exists only because a `__ManagedMemory` handed it out, and `createCursor()` is what mints one
```

<!-- test: error.a-cursor-alias-create-is-refused-as-a-store -->
<!-- tier: stdlib -->
The STORE door is the third reader of the roster.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Cur = __ManagedMemoryCursor with Int

function main() returns ExitCode
	Cur.create = 5
	return 0
end 'main'
```
```maxoncstderr
error E2073: specs/managed-memory-cursor/error.a-cursor-alias-create-is-refused-as-a-store.maxon:7:6: `__ManagedMemoryCursor` static method 'create' — a cursor has no static surface at all, not even `create()`: one exists only because a `__ManagedMemory` handed it out, and `createCursor()` is what mints one
```
