---
feature: array-init
status: stable
keywords: [array, __ManagedMemory, init, adoption, buffer, ownership]
category: memory-safety
---

# `Array.init(managed)` — a raw buffer becomes an array

## Documentation

`Array.init(managed)` is the static every `Array` has that makes an array of a raw buffer, a `__ManagedMemory with Element`. It
is the way back from a raw buffer to the container around it, and it takes the buffer: the parameter is `consumes`.

`__ManagedMemory` is library-tier: only a source file under `stdlib/` or `runtime/` may name it (E3185 anywhere else). A program
outside the library tiers reaches `init` with a buffer that the library hands out, as `"text".addressableBytes()` does; every case
below that builds or holds a raw buffer compiles in the library tier (`<!-- tier: stdlib -->`).

### The array is the buffer, uniquely owned

The result is the buffer itself, not a copy, so the bytes the array reaches are the bytes that were filled in, and a push through
the array grows the very record the buffer was.

Nothing else may still name the buffer: it is moved into the call. A write through the old name afterwards, or a second adoption
of it, is a use of a moved value (`E3102`); a closure that merely captures it only borrows it, so moving it there is `E3900`; and
an ordinary array is not a buffer at all, so it is refused at the call (`E3005`). The adopted array is therefore the sole owner and
frees the buffer when it drops, on every path, a throw included.

### The argument rule is SAME-INSTANCE, not "is a byte buffer"

The buffer's generic instance must EQUAL the receiver alias's. A rule that asked only for the element's width would accept
`IntArray.init(<a byte buffer>)`, an `Array with Integer` striding by 8 through a byte-packed allocation, reading whichever bytes fell
on the boundaries: a silent wrong answer, not an error. `error.a-buffer-of-the-wrong-element` is that refusal.

An alias is matched by instance, never by name, so a second alias over `Array with Byte` adopts the same buffer. A program's own
`Byte` is another type than the library's (E3005 names both), and the library's `Byte` buffers adopt into the library's
`ByteArray`.

| receiver alias | buffer | verdict |
|---|---|---|
| `Array with Byte` | `__ManagedMemory with Byte`, `elementSize: 1` | adopts |
| `Array with Integer` | `__ManagedMemory with Byte`, `elementSize: 1` | refused |
| `Array with Integer` | `__ManagedMemory with FullRangeInt`, `elementSize: 8` | refused, `Integer` is not `FullRangeInt` |

`Array with Integer` is a different instance from the one of a `FullRangeInt` buffer even where `Integer` spans the same range.

## Tests

<!-- test: count-agrees-with-the-buffers-length -->
<!-- tier: stdlib -->
The adopted array is the buffer, so its `count()` is the buffer's `length()` read before the adoption. The value is pinned as
well as the agreement: two readings of one length agree even when both are wrong.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias ByteMemory = __ManagedMemory with Byte

function main() returns ExitCode
	var mm = try ByteMemory.create(4, elementSize: 1) otherwise return 1
	mm.setLength(3)
	let length = mm.length()
	let a = ByteArray.init(mm)
	if a.count() != length 'disagree'
		return 4
	end 'disagree'
	return try a.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: written-through-the-buffer-read-through-the-array -->
<!-- tier: stdlib -->
Bytes stored through the BUFFER surface (`set`) read back through the ARRAY surface (`get`) once the buffer is adopted.
This is the whole purpose of the static: fill a raw buffer, then name it as the container.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias ByteMemory = __ManagedMemory with Byte

function main() returns ExitCode
	var mm = try ByteMemory.create(4, elementSize: 1) otherwise return 1
	mm.setLength(3)
	try mm.set(0, value: 7) otherwise return 3
	try mm.set(1, value: 9) otherwise return 3
	try mm.set(2, value: 11) otherwise return 3
	let a = ByteArray.init(mm)
	let v0 = try a.get(0) otherwise return 4
	let v1 = try a.get(1) otherwise return 4
	let v2 = try a.get(2) otherwise return 4
	return try (v0 + v1 + v2) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
27
```

<!-- test: the-surface-flips -->
<!-- tier: stdlib -->
`push` is an `Array` member the buffer does not have. The adopted result answers on the array's roster, so it can grow where the
buffer it came from could not.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias ByteMemory = __ManagedMemory with Byte

function main() returns ExitCode
	var mm = try ByteMemory.create(4, elementSize: 1) otherwise return 1
	var a = ByteArray.init(mm)
	a.push(5)
	a.push(6)
	return try a.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: error.a-buffer-is-not-written-after-its-array-adopts-it -->
<!-- tier: stdlib -->
The adoption moves the buffer into the array: the array is the buffer, uniquely owned, so no second name reaches it. A write through
the old name after the adoption is refused where it is written, and a push through the array can never be seen by a stale
reader.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias ByteMemory = __ManagedMemory with Byte

function main() returns ExitCode
	var mm = try ByteMemory.create(4, elementSize: 1) otherwise return 1
	mm.setLength(2)
	var a = ByteArray.init(mm)
	a.push(4)
	try mm.set(0, value: 8) otherwise return 3
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:13:6: use of moved value 'mm': its ownership moved to parameter 'managed'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-differently-named-byte-alias-still-adopts -->
<!-- tier: stdlib -->
The receiver is matched by INSTANCE, never by alias NAME: a second alias over `Array with Byte` adopts the same buffer, and the
two names denote one type.
```maxon
typealias Byte = int(0 to u8.max)

typealias Bytes = Array with Byte

typealias ByteMemory = __ManagedMemory with Byte

function main() returns ExitCode
	var mm = try ByteMemory.create(4, elementSize: 1) otherwise return 1
	mm.setLength(2)
	try mm.set(0, value: 20) otherwise return 3
	try mm.set(1, value: 22) otherwise return 3
	let a = Bytes.init(mm)
	let v0 = try a.get(0) otherwise return 4
	let v1 = try a.get(1) otherwise return 4
	return try (v0 + v1) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: error.a-buffer-is-adopted-once -->
<!-- tier: stdlib -->
Two arrays over one buffer would be two owners of one record, each dropping it. The first adoption moves the buffer, so a second
adoption of the same name is a use after the move and is refused.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias ByteMemory = __ManagedMemory with Byte

function main() returns ExitCode
	var mm = try ByteMemory.create(8, elementSize: 1) otherwise return 1
	mm.setLength(4)
	let a = ByteArray.init(mm)
	let b = ByteArray.init(mm)
	if a.count() != b.count() 'disagree'
		return 3
	end 'disagree'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:12:25: use of moved value 'mm': its ownership moved to parameter 'managed'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: an-unbound-result-is-dropped-at-the-statement -->
<!-- tier: stdlib -->
The result of `init` bound to no name is a statement-scoped owned temporary, exactly as a `create()`'s is. It owns the buffer, so
it frees it when the statement ends: the program must not exit 101 for a leak.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias ByteMemory = __ManagedMemory with Byte

function main() returns ExitCode
	var mm = try ByteMemory.create(4, elementSize: 1) otherwise return 1
	mm.setLength(2)
	if ByteArray.init(mm).count() != 2 'badTempCount'
		return 3
	end 'badTempCount'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: the-array-outlives-the-buffer-binding -->
<!-- tier: stdlib -->
⭐ **THE HAND-OFF.** The buffer local is moved into the array in `build`, and the array is moved OUT and becomes the caller's sole
owner. This is the shape `String.toByteArray`'s `return ByteArray.init(ownBytes)` has.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias ByteMemory = __ManagedMemory with Byte

function build() returns ByteArray
	var mm = try ByteMemory.create(4, elementSize: 1) otherwise panic("create failed")
	mm.setLength(2)
	try mm.set(0, value: 6) otherwise panic("set failed")
	try mm.set(1, value: 7) otherwise panic("set failed")
	return ByteArray.init(mm)
end 'build'

function main() returns ExitCode
	let a = build()
	let v0 = try a.get(0) otherwise return 1
	let v1 = try a.get(1) otherwise return 1
	return try (v0 + v1) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
13
```

<!-- test: a-declared-buffer-parameter-adopts -->
<!-- tier: stdlib -->
⭐ **A BUFFER HANDED IN AS A PARAMETER.** The buffer arrives as a `consumes` parameter declared `__ManagedMemory with Byte`, and the
array is handed straight back out: the callee owns the buffer, so the array it returns is its sole owner.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias ByteMemory = __ManagedMemory with Byte

function wrap(consumes managed __ManagedMemory with Byte) returns ByteArray
	return ByteArray.init(managed)
end 'wrap'

function main() returns ExitCode
	var mm = try ByteMemory.create(4, elementSize: 1) otherwise return 1
	mm.setLength(2)
	try mm.set(0, value: 20) otherwise return 3
	try mm.set(1, value: 22) otherwise return 3
	let a = wrap(mm)
	let v0 = try a.get(0) otherwise return 4
	let v1 = try a.get(1) otherwise return 4
	return try (v0 + v1) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: sixty-four-adoptions-of-one-buffer -->
<!-- tier: stdlib -->
The adoption and its drop have to balance every time round, not once: 64 buffers, each adopted into an array that is dropped at the
loop body's scope exit. An off-by-one either way is exit 101 or a use-after-free on the next iteration.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias ByteMemory = __ManagedMemory with Byte

function main() returns ExitCode
	var total = 0 as Count

	for i in 0 upto 64 'spin'
		var mm = try ByteMemory.create(4, elementSize: 1) otherwise return 1
		mm.setLength(3)
		let a = ByteArray.init(mm)
		total = try total + a.count() otherwise panic("overflow")
	end 'spin'

	if total != 192 'badTotal'
		return 3
	end 'badTotal'

	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-reallocating-grow-keeps-every-element-of-an-adopted-array -->
<!-- tier: stdlib -->
⭐ **THE ADOPTION IS OF THE RECORD, NOT OF THE BYTES.** A buffer made for two elements is adopted, then 200 `push`es through the
array reallocate its storage several times. The array reads all 200 back, the last one included: an adoption that copied anything at
`init` would read a stale buffer here.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias ByteMemory = __ManagedMemory with Byte

function main() returns ExitCode
	var mm = try ByteMemory.create(2, elementSize: 1) otherwise return 1
	var a = ByteArray.init(mm)

	for i in 0 upto 200 'fill'
		a.push(1)
	end 'fill'

	if a.count() != 200 'notAll'
		return 2
	end 'notAll'

	let last = a.get(199)
	return last as ExitCode
end 'main'
```
```exitcode
1
```

<!-- test: the-adopted-array-moves-into-a-struct-field -->
<!-- tier: stdlib -->
The adopted array is consumed by a static factory and stored in a field, while the buffer it came from was moved into the array in
`build`. The record then has exactly one owner, the struct, and reaches `main` alive.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias ByteMemory = __ManagedMemory with Byte

type Holder
	export var bytes as ByteArray

	static function create(consumes bytes ByteArray) returns Self
		return Self{bytes: bytes}
	end 'create'
end 'Holder'

function build() returns Holder
	var mm = try ByteMemory.create(4, elementSize: 1) otherwise panic("create failed")
	mm.setLength(2)
	try mm.set(0, value: 30) otherwise panic("set failed")
	try mm.set(1, value: 12) otherwise panic("set failed")
	return Holder.create(ByteArray.init(mm))
end 'build'

function main() returns ExitCode
	let h = build()
	let v0 = try h.bytes.get(0) otherwise return 1
	let v1 = try h.bytes.get(1) otherwise return 1
	return try (v0 + v1) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: error.an-ordinary-array-is-not-a-buffer-to-adopt -->
<!-- tier: stdlib -->
`init` takes a buffer. An ordinary array is not one, so it is refused at the call, naming the type the signature declares
(`__ManagedMemory with <element>`): no two names reach one array's record, whichever of them pushes.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function main() returns ExitCode
	var src = ByteArray.create(0)
	src.push(1)
	src.push(2)
	var b = ByteArray.init(src)
	b.push(3)
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:10:20: argument type mismatch for 'managed': expected '__ManagedMemory with Byte', got 'ByteArray'
```

<!-- test: error.a-captured-buffer-is-not-adopted-inside-a-closure -->
<!-- tier: stdlib -->
A closure borrows the buffer it captures, so it cannot move it into an array: two calls of the closure would adopt one buffer twice. The adoption is
refused where it is written.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias ByteMemory = __ManagedMemory with Byte

typealias Integer = int(i64.min to i64.max)

typealias Counter = function(Integer) returns Integer

function apply(f Counter, x Integer) returns Integer
	return f(x)
end 'apply'

function main() returns ExitCode
	var mm = try ByteMemory.create(4, elementSize: 1) otherwise return 1
	mm.setLength(2)
	let length = mm.length()
	let r = apply(function(n Integer) gives try (ByteArray.init(mm).count() as Integer) + n otherwise panic("overflow"), x: 5)
	return try (r * 10 + length as Integer) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3900: <fragment>:20:62: 'mm' is borrowed, not owned, so it cannot be moved into parameter 'managed'; use 'mm.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: an-opaque-element-array-adopts-and-becomes-the-last-owner -->
<!-- tier: stdlib -->
⭐⭐ **THE OPAQUE INSTANCE, AND THE ADOPTION AS SOLE OWNER.** A generic body adopts a buffer of its type parameter exactly as a
concrete one does. It is reachable through a nested `typealias ElementArray = Array with Element` whose own field supplies the same
instance. The adopted array then takes two Strings long enough to be heap boxes, so it is the LAST owner: its drop must free the
record AND destroy both Strings, and a wrong drop for the adopted value is exit 101 or a double free, neither of which is a wrong
count.
```maxon
typealias StringMemory = __ManagedMemory with String

type Container uses Element
	typealias ElementArray = Array with Element
	typealias ElementMemory = __ManagedMemory with Element
	export var items as ElementArray

	static function adopt(consumes memory ElementMemory) returns Self
		return Self{items: ElementArray.init(memory)}
	end 'adopt'
end 'Container'

typealias StrContainer = Container with String

function main() returns ExitCode
	var memory = try StringMemory.create(2, elementSize: 16) otherwise return 1
	var c = StrContainer.adopt(memory)
	c.items.push("ab {40 + 2} long enough heap string")
	c.items.push("cd {40 + 2} long enough heap string")
	return try c.items.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: an-inner-alias-adopts -->
<!-- tier: stdlib -->
An alias declared INSIDE a type body adopts as a top-level alias does. Here it is in the shape it will actually be written: a static
factory adopting its `__ManagedMemory` parameter straight into the type's own field.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteMemory = __ManagedMemory with Byte

type Holder
	typealias Inner = Array with Byte
	export var bytes as Inner

	static function wrap(consumes mm ByteMemory) returns Self
		return Self{bytes: Inner.init(mm)}
	end 'wrap'
end 'Holder'

function main() returns ExitCode
	var mm = try ByteMemory.create(4, elementSize: 1) otherwise return 1
	mm.setLength(2)
	try mm.set(0, value: 20) otherwise return 3
	try mm.set(1, value: 22) otherwise return 3
	let h = Holder.wrap(mm)
	let v0 = try h.bytes.get(0) otherwise return 4
	let v1 = try h.bytes.get(1) otherwise return 4
	return try (v0 + v1) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: the-adopted-array-drops-on-the-throw-edge -->
<!-- tier: stdlib -->
⭐ **RELEASE ON EVERY PATH, INCLUDING THE ONE THAT DOES NOT RETURN.** The adopted array is a bound owner when the function throws
past it. Its drop rides the unwind edge or it does not ride at all, and a missing one is invisible in a single call, so the pair
is run 8 times over both edges, thrown and returned, and the leak checker is the assertion.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias ByteMemory = __ManagedMemory with Byte

enum Boom implements Error
	bad
end 'Boom'

function adoptThenThrow(fail bool) returns Count throws Boom
	var mm = try ByteMemory.create(4, elementSize: 1) otherwise panic("create failed")
	mm.setLength(2)
	let a = ByteArray.init(mm)
	if fail 'boom'
		throw Boom.bad
	end 'boom'
	return a.count()
end 'adoptThenThrow'

function main() returns ExitCode
	var total = 0 as Count

	for i in 0 upto 8 'spin'
		total = try total + (try adoptThenThrow(true) otherwise 1) otherwise panic("overflow")
		total = try total + (try adoptThenThrow(false) otherwise 9) otherwise panic("overflow")
	end 'spin'

	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
24
```

<!-- test: an-unbound-adoption-is-dropped-when-the-callee-throws -->
<!-- tier: stdlib -->
The other half of the same question, one owner-kind over: the adoption is UNBOUND, a statement-scoped pending temporary lent to a
callee, and the callee throws before it ever reads it. The temporary's drop is owed by the statement, and the error edge leaves the
statement early. 8 rounds of both outcomes, each over a fresh buffer; the leak checker is the assertion.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias ByteMemory = __ManagedMemory with Byte

enum Boom implements Error
	bad
end 'Boom'

function eat(xs ByteArray, fail bool) returns Count throws Boom
	if fail 'boom'
		throw Boom.bad
	end 'boom'
	return xs.count()
end 'eat'

function main() returns ExitCode
	var total = 0 as Count

	for i in 0 upto 8 'spin'
		var first = try ByteMemory.create(4, elementSize: 1) otherwise return 1
		first.setLength(2)
		total = try total + (try eat(ByteArray.init(first), fail: true) otherwise 1) otherwise panic("overflow")
		var second = try ByteMemory.create(4, elementSize: 1) otherwise return 1
		second.setLength(2)
		total = try total + (try eat(ByteArray.init(second), fail: false) otherwise 9) otherwise panic("overflow")
	end 'spin'

	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
24
```

<!-- test: error.a-non-buffer-argument -->
An argument that is not a buffer at all is refused at the call, naming the type the SIGNATURE
declares (`__ManagedMemory with <element>`) rather than the `Array` spelling of the same instance.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function main() returns ExitCode
	let a = ByteArray.init(5)
	return a.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/array-init/error.a-non-buffer-argument.maxon:7:20: argument type mismatch for 'managed': expected '__ManagedMemory with Byte', got 'int'
```

<!-- test: error.a-buffer-of-the-wrong-element -->
<!-- tier: stdlib -->
⭐ **THE SILENT WRONG ANSWER THIS DOOR EXISTS TO STOP.** An `Array with Integer` over a BYTE buffer would stride by 8 through a
byte-packed allocation and read whichever bytes fell on the boundaries. The instances differ, so the call is refused.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

typealias Byte = int(0 to u8.max)

typealias ByteMemory = __ManagedMemory with Byte

function main() returns ExitCode
	var mm = try ByteMemory.create(16, elementSize: 1) otherwise return 1
	let a = IntArray.init(mm)
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:12:19: argument type mismatch for 'managed': expected '__ManagedMemory with Integer', got 'ByteMemory'
```

<!-- test: error.a-word-buffer-adopts-only-into-full-range-int-array -->
<!-- tier: stdlib -->
⚠ A buffer of words is a `__ManagedMemory with FullRangeInt`, and `Array with Integer` is a different instance even though
`Integer` spans the same range, so a WORD buffer is refused here.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

typealias WordMemory = __ManagedMemory with FullRangeInt

function main() returns ExitCode
	var mm = try WordMemory.create(3, elementSize: 8) otherwise return 1
	let a = IntArray.init(mm)
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:10:19: argument type mismatch for 'managed': expected '__ManagedMemory with Integer', got 'WordMemory'
```

<!-- test: error.an-unknown-array-static -->
The unknown-static refusal names what the type ACTUALLY provides, the statics its table declares (`create`, `filled`, `init`) — a
refusal's noun is the authority a reader trusts, so a stale one sends them looking elsewhere for a
mechanism the type has.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function main() returns ExitCode
	let a = ByteArray.nosuch()
	return 0
end 'main'
```
```maxoncstderr
error E2073: specs/array-init/error.an-unknown-array-static.maxon:7:20: `Array` static method 'nosuch' — the compiler provides `create(count)`, `create(count, zeroed)`, `filled(count, value)` and `init(managed)`
```

<!-- test: a-strings-raw-bytes-adopt-into-the-library-byte-array -->
<!-- tier: stdlib -->
⭐⭐ **THE BYTE-BUFFER BOUNDARY AT THIS DOOR.** A buffer the library hands out, here a String's raw bytes, is a buffer of the
library's own `Byte`, and the library's `ByteArray` adopts it: both stride one byte, and no byte value is lost.
```maxon
function main() returns ExitCode
	let a = ByteArray.init("hello".addressableBytes())
	if a.count() > 0 'adopted'
		return 7
	end 'adopted'
	return 2
end 'main'
```
```exitcode
7
```

<!-- test: error.a-strings-raw-bytes-are-refused-at-a-narrowed-byte -->
<!-- tier: stdlib -->
⛔ A program's own `Byte`, here `int(0 to 200)`, is not the library's `Byte`, whose buffers hold every byte value. The raw bytes of a
String are not adopted into an array of the narrowed type: the call is refused, naming both types, so no byte falls outside 200
without a diagnostic anywhere.
```maxon
typealias Byte = int(0 to 200)

typealias ByteArray = Array with Byte

function main() returns ExitCode
	let a = ByteArray.init("hello".addressableBytes())
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/array-init/error.a-strings-raw-bytes-are-refused-at-a-narrowed-byte.maxon:7:20: argument type mismatch for 'managed': expected '__ManagedMemory with Byte', got '__ManagedMemory with stdlib.Byte'
```
