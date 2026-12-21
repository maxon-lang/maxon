---
feature: bytearray-element-size
status: stable
keywords: [array, byte, bytearray, element-size, push, string, union]
category: memory
---
# ByteArray Element Size and Byte-Slice Correctness

## Documentation

An `Array with Byte` (`ByteArray`) built via `ByteArray.create(0)` + `push`
must have its backing `__ManagedMemory` `element_size = 1`. An 8-byte stride —
correct only for the pointer-width elements (int / float / string / struct) —
is wrong for a `Byte` element: every `push` would write 8 bytes apart, so
`String.from(out)` would read only every 8th byte and the reconstructed string
would be garbled.

Most spec tests round-trip strings through stdlib helpers and cannot see this;
a *self-compiled* compiler does: the type-resolver's `byteSliceToString`
(`ByteArray.create(0)` + per-byte `push`) is how a bare `Union.caseName` read is
split into `(unionName, caseName)`. A garbled slice makes every payload-free
boxed-union case read (e.g. `Environment.inherit` as a struct-literal field
initializer) fail to resolve — a spurious "unknown enum case" (E3034). The
cases below pin the byte-slice reconstruction and the shape that depends on it
(a bare union case as a struct-literal field init).

The array-*literal* twin of this hazard (`[a, b, c]`, `ByteArray from [...]`
built from non-constant narrow elements) is covered separately in
`array-literal-element-size.md`, where it is corrected in a post-TypeResolution
pass.

`__ManagedMemory` and `__ManagedFile` are library-tier: only a source file
under `stdlib/` or `runtime/` may name them (E3185 anywhere else). The cases below that build a buffer
directly, or receive one the library made, compile in the library tier
(`<!-- tier: stdlib -->`).

### Every write is exactly `element_size` bytes wide — including the ERASES

The stride is only half of it. An operation that VACATES a slot must erase
exactly that slot, and an erase is a write like any other: at `element_size = 1`
a slot is ONE byte, so erasing it with a machine word destroys the seven
elements that follow. `insert` is where this shows, because it erases the slot
its right-shift duplicated before writing the new element into it:

```text
function demo()
	var a = b"hey"
	a.insert(1, value: 88)   // -> b"hXey", NOT b"hX\0\0"
end 'demo'
```

The tail bytes `e` and `y` had already been copied one slot right when the erase
runs, so an over-wide erase silently overwrites live data and the array's own
`count()` still reports the correct length — a wrong answer with no diagnostic.

## Tests

<!-- test: bytearray-slice-roundtrip -->
### Byte-by-byte slice reconstructs the correct substring
Pushes a `[start, end)` byte slice of a source string into a fresh `ByteArray`
one byte at a time, then rebuilds a `String`. With a wrong 8-byte stride the
reconstruction is garbage and the equality check fails.
```maxon
function main() returns ExitCode
	let src = "Environment.inherit"
	let bytes = src.toByteArray()
	var out = ByteArray.create(0)
	var i = 12 as Count
	while i < bytes.count() 'copy'
		let b = bytes.get(i)
		out.push(b)
		i = i + 1
	end 'copy'
	let sliced = String.from(out)
	return 0 if sliced == "inherit" else 1
end 'main'
```
```exitcode
0
```

<!-- test: bytearray-slice-length -->
### Reconstructed byte-slice has the correct length and content
Rebuilds the whole source string byte-by-byte and returns its byte length. A
wrong stride would still push `count` bytes but pack them 8 apart, leaving a
`String` whose bytes decode to a different length than the original.
```maxon
function main() returns ExitCode
	let src = "hello world"
	let bytes = src.toByteArray()
	var out = ByteArray.create(0)
	for b in bytes 'copy'
		out.push(b)
	end 'copy'
	let rebuilt = String.from(out)
	return 0 if rebuilt == "hello world" else 1
end 'main'
```
```exitcode
0
```

<!-- test: bare-union-case-as-struct-field-init -->
### Bare payload-free boxed-union case read as a struct-literal field initializer
Mirrors `stdlib/Subprocess.maxon`'s `Configuration.create`: a boxed
(payload-bearing) union's payload-free case is read bare (`Env.inherit`) as a
struct-literal field initializer. Resolving that read runs the compiler's
byte-slice path; a mis-sized `ByteArray` there makes it spuriously unresolvable.
```maxon
union Env
	inherit
	set(vars StringArray)
end 'Env'

union In
	none
	bytes(data String)
end 'In'

type Cfg
	export var env as Env
	export var input as In

	static function create() returns Cfg
		return Cfg{env: Env.inherit, input: In.none}
	end 'create'
end 'Cfg'

function main() returns ExitCode
	let c = Cfg.create()
	let e = match c.env 'e'
		inherit gives 0
		set(v) gives v.count()
	end 'e'
	let i = match c.input 'i'
		none gives 0
		bytes(d) gives d.byteLength()
	end 'i'
	return try e + i otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: bytearray-insert-preserves-tail -->
### `insert` into a byte-string literal keeps the elements it shifted
`b"hey"` is immutable image data, so the insert runs on its `.clone()`, a writable array holding the literal's bytes;
the shift and the erase run against a 1-byte stride. The erase must clear
one byte. An 8-byte erase wipes the just-shifted `e` and `y` and the array reads
back `h X \0 \0` with `count() == 4` — corrupt data behind a successful exit.
```maxon
function main() returns ExitCode
	var bytes = b"hey".clone()
	bytes.insert(1, value: 88)
	if bytes.count() != 4 'cnt'
		return 1
	end 'cnt'
	return 0 if String.from(bytes) == "hXey" else 2
end 'main'
```
```exitcode
0
```

<!-- test: bytearray-insert-preserves-tail-heap-backed -->
### The same `insert`, on a `ByteArray` that was never a literal
The twin of the test above with the bytes pushed one at a time, so the buffer is
heap-owned from birth and no copy-on-write ever runs. It must give the identical
answer: the erase width follows `element_size`, not where the buffer came from.
```maxon
function main() returns ExitCode
	var bytes = ByteArray.create(0)
	bytes.push(104)
	bytes.push(101)
	bytes.push(121)
	bytes.insert(1, value: 88)
	if bytes.count() != 4 'cnt'
		return 1
	end 'cnt'
	return 0 if String.from(bytes) == "hXey" else 2
end 'main'
```
```exitcode
0
```

<!-- test: bytearray-insert-at-front-preserves-all -->
### `insert(0, ...)` shifts the whole array and keeps all of it
Inserting at the front shifts every element, so the erased slot is followed by
the maximum number of live neighbours — five here, so an over-wide erase loses
all five rather than the two `insert(1, ...)` loses.
```maxon
function main() returns ExitCode
	var bytes = b"axbxc".clone()
	bytes.insert(0, value: 90)
	if bytes.count() != 6 'cnt'
		return 1
	end 'cnt'
	return 0 if String.from(bytes) == "Zaxbxc" else 2
end 'main'
```
```exitcode
0
```

### ⚠ AN ELEMENT MOVE IS NOT ONE LOOP — IT IS A RUN OF MACHINE WORDS AND A RUN OF BYTES, IN AN ORDER

`__managed_move_elems`' byte arm moves a WHOLE MACHINE WORD per trip and finishes the
`byteCount mod 8` left over one byte at a time. At a 1-byte stride that split is
reachable from ordinary source, and the three inserts above cannot see it: each shifts at
most five bytes, so the word run is EMPTY in all three and only the byte tail ever executes.
They pass with the word run deleted, with the two runs in either order, and with either run
walking the wrong way.

The two cases below shift TWENTY-ONE and TWENTY bytes across one buffer — the smallest sizes
at which the word run holds MORE THAN ONE chunk, the byte tail is non-empty, and the
destination overlaps the source. Each pins three separate facts at once: that the tail exists,
that each run walks in the direction the overlap needs, and that the two runs happen in the
right ORDER.

<!-- test: bytearray-insert-at-front-crosses-the-word-and-tail-boundary -->
### An `insert` that shifts two whole words AND a remainder, upward, onto itself
Twenty-one bytes shifted UP one is two machine words plus a five-byte remainder, and the
destination overlaps the source everywhere but its top byte. Three things have to be true and
each has its own way of going wrong:
* the remainder must be copied FIRST — it sits at the TOP of the range, and the highest word's
  store lands on `buffer[16]`, which is the remainder's own lowest source byte;
* the words must descend — the low word's store lands on `buffer[8]`, which the high word
  still has to read;
* the remainder must exist at all — without it the array keeps its old last five bytes.
```maxon
function main() returns ExitCode
	var bytes = b"abcdefghijklmnopqrstu".clone()
	bytes.insert(0, value: 90)
	if bytes.count() != 22 'cnt'
		return 1
	end 'cnt'
	return 0 if String.from(bytes) == "Zabcdefghijklmnopqrstu" else 2
end 'main'
```
```exitcode
0
```

<!-- test: bytearray-remove-at-front-crosses-the-word-and-tail-boundary -->
### The same crossing DOWNWARD — a `remove` that shifts twenty bytes onto their own source
`remove(0)` moves the surviving twenty bytes DOWN one: two machine words followed by a
four-byte remainder, overlapping the source the other way. Every clause above is mirrored —
the WORDS must move first, because the remainder's first store lands on `buffer[16]`, which
the high word has not read yet; and the words must ASCEND, because the high word's store lands
on `buffer[8]`, which the low word still has to read.
```maxon
function main() returns ExitCode
	var bytes = b"abcdefghijklmnopqrstu".clone()
	let gone = try bytes.remove(0) otherwise panic("test invariant: index 0 is in bounds")
	if gone != 97 'first'
		return 1
	end 'first'
	if bytes.count() != 20 'cnt'
		return 2
	end 'cnt'
	return 0 if String.from(bytes) == "bcdefghijklmnopqrstu" else 3
end 'main'
```
```exitcode
0
```
### A byte string and `Bytes.create(0)` are different types when `Byte` is wider than one byte

A `b"…"` literal is an array of the built-in byte, which strides one byte whatever `Byte` the program declares. An
`Array with Byte` of a program whose own `Byte` is wider is another type, so the two never meet at a call or an `append`,
and a value of one cannot read back another's elements.

<!-- test: a-byte-string-literal-is-not-an-array-of-the-programs-wider-byte -->
### A `b"…"` literal is the library's byte array, not an array of this program's `Byte`
This program's `Byte` is not one byte wide, so its `Bytes` is another type than the literal's: appending the literal to an
array of `Bytes` is refused at the call.
```maxon
typealias Byte = int(0 to 1000)

typealias Bytes = Array with Byte

function main() returns ExitCode
	var made = Bytes.create(0)
	made.push(65)
	made.append(b"CD")
	return try made.count() as ExitCode otherwise panic("a small count")
end 'main'
```
```maxoncstderr
error E3005: <fragment>:9:7: argument type mismatch for 'other': expected 'Bytes', got 'Array with stdlib.Byte'
```

<!-- test: error.a-byte-string-given-for-a-function-of-the-programs-byte-names-the-librarys-byte -->
### A `b"…"` literal given where a function of this program's `Byte` is expected
The function type writes this program's `Byte` and the literal is an array of the library's, so the literal's `Byte` is
named with its module, as it is beside an array of the program's own.
```maxon
typealias Byte = int(0 to 255)

typealias Step = function(Byte) returns Byte

function takesStep(f Step) returns Byte
	return 0
end 'takesStep'

function main() returns ExitCode
	let given = takesStep(b"ab")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/bytearray-element-size/error.a-byte-string-given-for-a-function-of-the-programs-byte-names-the-librarys-byte.maxon:11:14: argument type mismatch for 'f': expected 'Step', got 'Array with stdlib.Byte'
```

<!-- test: error.a-function-value-given-for-an-array-of-the-librarys-byte-names-the-librarys-byte -->
### A function of this program's `Byte` given where a byte string is held
The function value is of this program's `Byte` and the variable holds an array of the library's, so the variable's `Byte` is
named with its module.
```maxon
typealias Byte = int(0 to 255)

function same(b Byte) returns Byte
	return b
end 'same'

function main() returns ExitCode
	var bytes = b"ab"
	bytes = same
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/bytearray-element-size/error.a-function-value-given-for-an-array-of-the-librarys-byte-names-the-librarys-byte.maxon:10:2: cannot assign a value of type 'function' to variable 'bytes', which holds 'Array with stdlib.Byte': a function value is only usable where a function type declared with 'typealias' is expected
```

<!-- test: a-byte-string-global-is-accepted-when-byte-is-wider-than-one-byte -->
### A `b"…"` byte-string global is accepted when this program's `Byte` is wider than one byte
A `let`/`var` at file scope is folded to bytes and built at module initialization. The literal is an array of the library's
`Byte`, which is one byte whatever this program's own `Byte` is, so the global is accepted and its two bytes count.
```maxon
typealias Byte = int(0 to u64.max)

typealias Bytes = Array with Byte

let BUFFER = b"hi"

function main() returns ExitCode
	var made = Bytes.create(0)
	made.push(1)
	return try (made.count() + BUFFER.count()) as ExitCode otherwise panic("a small count")
end 'main'
```
```exitcode
3
```

<!-- test: a-byte-string-key-of-a-top-level-map-is-accepted-when-byte-is-wider-than-one-byte -->
### A byte-string KEY of a top-level map literal is accepted when this program's `Byte` is wider than one byte
A top-level `[b"…": v]` folds its key at module initialization. The key is an array of the library's `Byte`, whatever this
program's own `Byte` is, so the map is accepted and holds its one entry.
```maxon
typealias Byte = int(0 to u64.max)

typealias Bytes = Array with Byte

let KEYWORDS = [b"hi": 1]

function main() returns ExitCode
	var made = Bytes.create(0)
	made.push(1)
	return try (made.count() + KEYWORDS.count()) as ExitCode otherwise panic("a small count")
end 'main'
```
```exitcode
2
```
<!-- test: byte-string-literal-accepted-at-the-canonical-byte -->
### The canonical `Byte` keeps both producers agreeing, and they interoperate
`.create()` and `b"…"` both stride 1, so a literal appends into a heap-grown array — which is the whole
point of the unification, and the thing that aborted before it.
```maxon
typealias Byte = int(0 to u8.max)

typealias Bytes = Array with Byte

function main() returns ExitCode
	var made = Bytes.create(0)
	made.push(65)
	made.append(b"CD")
	return 0 if made.count() == 3 and (made.get(1)) == 67 and (made.get(2)) == 68 else 1
end 'main'
```
```exitcode
0
```

<!-- test: byte-string-literal-refused-when-a-byte-is-outside-the-elements-range -->
### A `b"…"` literal is refused when a byte does not fit this program's `Byte`
```maxon
typealias Byte = int(0 to 100)

typealias Bytes = Array with Byte

function takes(b Bytes) returns ExitCode
	return (try b.get(0) otherwise 0) as ExitCode
end 'takes'

function main() returns ExitCode
	return takes(b"\xdf")
end 'main'
```
```maxoncstderr
error E3005: specs/bytearray-element-size/byte-string-literal-refused-when-a-byte-is-outside-the-elements-range.maxon:11:9: argument type mismatch for 'b': expected 'Bytes', got 'Array with stdlib.Byte'
```

<!-- test: byte-string-literal-checks-every-byte-not-only-the-first -->
### Every byte is checked, not just the first
The first byte fits and the second does not. A rule that looked at the blob's head — or at its WIDTH, which
`0xdf` passes since it is eight bits — reads this program as legal.
```maxon
typealias Byte = int(0 to 100)

typealias Bytes = Array with Byte

function takes(b Bytes) returns ExitCode
	return (try b.get(1) otherwise 0) as ExitCode
end 'takes'

function main() returns ExitCode
	return takes(b"\x41\xdf")
end 'main'
```
```maxoncstderr
error E3005: specs/bytearray-element-size/byte-string-literal-checks-every-byte-not-only-the-first.maxon:11:9: argument type mismatch for 'b': expected 'Bytes', got 'Array with stdlib.Byte'
```

<!-- test: byte-string-literal-accepted-at-the-elements-exact-maximum -->
### The element's exact maximum is IN range
The boundary is inclusive, and this is the case that separates `<=` from `<`.
```maxon
typealias Byte = int(0 to 100)

typealias Bytes = Array with Byte

function takes(b Bytes) returns ExitCode
	return (try b.get(0) otherwise 0)
end 'takes'

function main() returns ExitCode
	return 0 if takes(b"\x64") == 100 else 1
end 'main'
```
```exitcode
0
```

<!-- test: byte-string-literal-refused-one-past-the-elements-maximum -->
### …and one past it is not
```maxon
typealias Byte = int(0 to 100)

typealias Bytes = Array with Byte

function takes(b Bytes) returns ExitCode
	return (try b.get(0) otherwise 0) as ExitCode
end 'takes'

function main() returns ExitCode
	return takes(b"\x65")
end 'main'
```
```maxoncstderr
error E3005: specs/bytearray-element-size/byte-string-literal-refused-one-past-the-elements-maximum.maxon:11:9: argument type mismatch for 'b': expected 'Bytes', got 'Array with stdlib.Byte'
```

<!-- test: byte-string-literal-of-in-range-bytes-still-compiles -->
### A narrow `Byte` that genuinely admits the literal's bytes keeps compiling
`a`, `b` and `c` are 97, 98 and 99, all inside `int(0 to 100)`. A refusal derived from the element's TYPE
rather than from the literal's VALUES would reject this program, which is a wrong answer pointing the
other way.
```maxon
typealias Byte = int(0 to 100)

typealias Bytes = Array with Byte

function takes(b Bytes) returns ExitCode
	return (try b.get(2) otherwise 0)
end 'takes'

function main() returns ExitCode
	return 0 if takes(b"abc") == 99 else 1
end 'main'
```
```exitcode
0
```

<!-- test: an-empty-byte-string-literal-fits-any-byte-element -->
### An EMPTY literal has no byte to be out of range
The degenerate end of a per-value rule: nothing to check, so nothing to refuse.
```maxon
typealias Byte = int(0 to 100)

typealias Bytes = Array with Byte

function takes(b Bytes) returns ExitCode
	return try b.count() as ExitCode otherwise panic("out of range")
end 'takes'

function main() returns ExitCode
	return takes(b"")
end 'main'
```
```exitcode
0
```

<!-- test: a-byte-string-global-is-accepted-whatever-range-the-programs-byte-has -->
### A byte-string global is accepted whatever range this program's `Byte` has
`b"\xdf"` is a byte of the library's `Byte`, which holds every byte, so it is not read against the range of this program's own
`Byte` (0 to 100): the global is accepted and counts one byte.
```maxon
typealias Byte = int(0 to 100)

typealias Bytes = Array with Byte

let BUFFER = b"\xdf"

function main() returns ExitCode
	var made = Bytes.create(0)
	made.push(1)
	return try (made.count() + BUFFER.count()) as ExitCode otherwise panic("a small count")
end 'main'
```
```exitcode
2
```

<!-- test: a-byte-string-is-the-built-in-byte-in-each-file-whatever-the-files-byte-is -->
### A byte string reads as the built-in byte in a file whose `Byte` is narrower, and in one whose `Byte` is wider
`wide.maxon` declares a `Byte` of `int(0 to u8.max)` and `main.maxon` one of `int(0 to 100)`. A byte string in either file is
an array of the built-in byte, so `\xdf` is accepted in both, and each file's own `Byte` is the type of its own parameters.
```maxon
// --- file: wide/wide.maxon
typealias Byte = int(0 to u8.max)

export function anyByte(b Integer) returns Integer
	let a = b"\xdf"
	let raw = (try a.get(0) otherwise 0) as Integer

	return try raw - b otherwise panic("below the minimum")
end 'anyByte'

export typealias Integer = int(i64.min to i64.max)
// --- file: main.maxon
typealias Byte = int(0 to 100)

function narrow(b Byte) returns wide.Integer
	return b
end 'narrow'

function main() returns ExitCode
	let mine = b"\x41"
	let first = try mine.get(0) otherwise 0
	return try wide.anyByte(narrow(try first as Byte otherwise panic("a small byte"))) as ExitCode otherwise panic("a small value")
end 'main'
```
```exitcode
158
```

<!-- test: the-identical-byte-string-in-the-narrow-file-is-accepted-and-reads-the-same-byte -->
### …and the identical literal moved into the NARROW file reads the same byte
`\xdf` is 223, past the 100 of `main.maxon`'s own `Byte`. The literal is an array of the built-in byte, so the narrow file
accepts it and `wide.maxon`'s function reads the same byte from its own: their difference is 0.
```maxon
// --- file: wide/wide.maxon
typealias Byte = int(0 to u8.max)

export function anyByte(b Integer) returns Integer
	let a = b"\xdf"
	let raw = (try a.get(0) otherwise 0) as Integer
	return try raw - b otherwise panic("below the minimum")
end 'anyByte'

export typealias Integer = int(i64.min to i64.max)
// --- file: main.maxon
typealias Byte = int(0 to 100)

function main() returns ExitCode
	let mine = b"\xdf"
	let first = (try mine.get(0) otherwise 0) as wide.Integer
	return try wide.anyByte(first) as ExitCode otherwise panic("a small value")
end 'main'
```
```exitcode
0
```

<!-- test: byte-packed-alias-is-not-interchangeable-with-byte -->
### Two byte-packed aliases are still two types
```maxon
typealias Byte = int(0 to u8.max)

typealias Small = int(0 to 200)

typealias Bytes = Array with Byte

typealias Smalls = Array with Small

function takesBytes(b Bytes) returns ExitCode
	return try b.count() as ExitCode otherwise panic("out of range")
end 'takesBytes'

function main() returns ExitCode
	var s = Smalls.create(0)
	s.push(7)
	return takesBytes(s)
end 'main'
```
```maxoncstderr
error E3005: specs/bytearray-element-size/byte-packed-alias-is-not-interchangeable-with-byte.maxon:17:9: argument type mismatch for 'b': expected 'Bytes', got 'Smalls'
```

<!-- test: wide-byte-program-that-never-mentions-file-still-runs -->
### A wide `Byte` does not break a program that never touches the stdlib's byte buffers
```maxon
typealias Byte = int(0 to 1000)

typealias Bytes = Array with Byte

function main() returns ExitCode
	var made = Bytes.create(0)
	made.push(300)
	made.push(700)
	return 0 if made.count() == 2 and (made.get(1)) == 700 else 1
end 'main'
```
```exitcode
0
```

<!-- test: wide-byte-program-still-round-trips-a-file -->
### The stdlib's own byte buffer stays byte-PACKED while the program's `Byte` is two bytes wide
x64-windows only, and it is the ONE case here that genuinely needs a file: it is the RUNTIME proof
that `stdlib/File.maxon`'s own read buffer strides 1 while the caller's `Byte` strides 2, so it has
to actually read one. `File.writeText` lowers to `__mf_open_write`, which has no x64-linux or
wasm32-wasi implementation — see `file-io.md`'s Targets section for the whole statement of that
gate and for what unblocks it.
```maxon
typealias Byte = int(0 to 1000)

typealias Bytes = Array with Byte

function main() returns ExitCode
	var made = Bytes.create(0)
	made.push(300)
	let path = FilePath from "test_widebyte_roundtrip.txt"
	try File.writeText(path, content: "Hello") otherwise 'writeErr'
		return 1
	end 'writeErr'
	let content = try File.readText(path) otherwise 'readErr'
		return 2
	end 'readErr'
	try File.delete(path) otherwise 'delErr'
		return 3
	end 'delErr'
	print("{content} {made.count()}")
	return 0 if content.count() == 5 else 4
end 'main'
```
```stdout
Hello 1
```
```exitcode
0
```

<!-- test: a-wide-byte-still-reads-a-compiler-synthesized-buffer -->
<!-- tier: stdlib -->
### A buffer the library minted answers to no file's `Byte` — not even the file that asked for it
The case above proves a STDLIB MODULE's buffer survives a wide `Byte`. This one proves the
harder half: a buffer that no source line of the program describes. `"/work/dir".addressableBytes()` is a
run of bytes whose stride is 1 in every program ever compiled, so there is nothing here for a declaration to decide, and it
wears the library's own `Byte` element for exactly that reason.

This program's own file declares a `Byte` of its own, which is another type than the library's, yet `String.init` takes the
buffer and builds a string from it, and the array of the file's own `Byte` stays an array of its own.
```maxon
typealias Byte = int(0 to 1000)

typealias Bytes = Array with Byte

function main() returns ExitCode
	var made = Bytes.create(0)
	made.push(300)
	let cwd = "/work/dir".addressableBytes()
	let cwdStr = String.init(cwd)
	return 0 if cwdStr.count() > 0 and made.count() == 1 else 2
end 'main'
```
```exitcode
0
```

<!-- test: a-byte-two-files-disagree-about-is-two-types -->
### Two ranges for one name are two element types, and they are not interchangeable
`ByteArray` is `stdlib/File.maxon`'s own `public typealias ByteArray = Array with Byte`, resolved
against the file that DECLARED it, so its element is the library's `Byte`, `int(0 to u8.max)`; `Bytes` is this file's
`int(0 to 1000)`. Two ranges, two element types, and the arrow between them does not exist.

⚠ **IT REACHES THE STDLIB'S BYTE ARRAY THROUGH THE *TYPE*, NOT THROUGH A FILE READ.** A
`File.readBinary(path)` spelling produces the same `Array_Byte$0_255`, but `File.writeText`/`readBinary`
lower to `__mf_open_write`/`__mf_open_read`, and the two `E3104`s that raises on wasm32-wasi would land
AHEAD of the E3005 in the captured stderr. The assertion here is a compile-time type identity, decided
long before lowering and identical on every target, so the case carries no `unsupported-targets:` marker
(`file-io.md`'s Targets section states that rule).
```maxon
typealias Byte = int(0 to 1000)

typealias Bytes = Array with Byte

function takesMine(b Bytes) returns ExitCode
	return try b.count() as ExitCode otherwise panic("out of range")
end 'takesMine'

function main() returns ExitCode
	var stdlibs = ByteArray.create(0)
	stdlibs.push(65)
	return takesMine(stdlibs)
end 'main'
```
```maxoncstderr
error E3005: specs/bytearray-element-size/a-byte-two-files-disagree-about-is-two-types.maxon:13:9: argument type mismatch for 'b': expected 'Bytes', got 'ByteArray'
```

<!-- test: an-agreeing-byte-keeps-the-bare-element-name -->
### One range for one name is one element type, under the bare name
```maxon
typealias Byte = int(0 to u8.max)

typealias Bytes = Array with Byte

function takesMine(b Bytes) returns ExitCode
	return try b.count() as ExitCode otherwise panic("out of range")
end 'takesMine'

function main() returns ExitCode
	return takesMine(7)
end 'main'
```
```maxoncstderr
error E3005: specs/bytearray-element-size/an-agreeing-byte-keeps-the-bare-element-name.maxon:11:9: argument type mismatch for 'b': expected 'Bytes', got 'int'
```

<!-- test: error.a-contested-alias-is-qualified-by-its-namespace -->
### Claimants in different directories: the NAMESPACE is the qualifier
`api/lib.maxon` and `app/main.maxon` each declare an unmarked `Bytes` over their own `Byte`, and those
are two element types. Neither file sees the other's declaration, so a value of one could reach the other
only through an exported surface, and the field `Holder.items` is such a surface: E3167 refuses it, naming
the field by its namespace `api` and the alias as `api/lib.maxon` wrote it. The value read from the field
still meets `app/main.maxon`'s own `Bytes` in an argument check, which E3005 refuses.
```maxon
// --- file: api/lib.maxon
typealias Byte = int(0 to 1000)

typealias Bytes = Array with Byte

export type Holder
	export var items as Bytes

	export static function make() returns Holder
		var b = Bytes.create(0)
		b.push(300)
		return Holder{items: b}
	end 'make'
end 'Holder'

// --- file: app/main.maxon
typealias Byte = int(0 to u8.max)

typealias Bytes = Array with Byte

function takesNarrow(b Bytes) returns ExitCode
	return try b.count() as ExitCode otherwise panic("out of range")
end 'takesNarrow'

function main() returns ExitCode
	return takesNarrow(api.Holder.make().items)
end 'main'
```
```maxoncstderr
error E3167: api/specs/bytearray-element-size/error.a-contested-alias-is-qualified-by-its-namespace.maxon:8:22: exported field 'api.Holder.items' names unexported typealias 'Bytes' in its type
error E3005: app/specs/bytearray-element-size/error.a-contested-alias-is-qualified-by-its-namespace.maxon:27:9: argument type mismatch for 'b': expected 'app.Bytes', got 'api.Bytes'
```

<!-- test: error.a-returned-bytes-answers-to-the-declaring-file-not-the-caller -->
### A RETURNED `ByteArray` is the callee's, not the caller's
⛔ **WITHOUT THIS REFUSAL THE PROGRAM COMPILES AND RUNS, AND ITS ANSWER IS WRONG.** `toByteArray()` builds
the library's byte-PACKED `ByteArray` (one-byte stride) holding `A`; read through a parameter declared over
`main.maxon`'s OWN `ByteArray`, an `Array with int(0 to 1000)` (two-byte stride), it would read two bytes
per element — on a program the whole element-identity family exists to refuse. Both other directions of
the same contest are refused (`a-byte-two-files-disagree-about-is-two-types`, and the case above), so
what this pins is not the RULE but the return door.

The callee is the library because no two AUTHOR declarations of one name can meet at a return: a function
another file calls has a return type at least as visible as itself, so the caller would see both
declarations, and that bare name is ambiguous. The library's `ByteArray` never takes part in that
ambiguity, so the caller's own `ByteArray` is what its bare name means.

The declaration sweep records `returns ByteArray` before any generic alias is interned, so it stores a
bare `named("ByteArray")`, which the CALLER's parse would resolve as ITS file means
(`Parser.resolveNamedAlias` asks `genericAliasInstanceFrom(name, readerFilePath: self.filePath)`).
`resolveRecordedGenericAliasTypes` re-resolves every recorded declared type against its own declaring
file — a struct FIELD, a union PAYLOAD, and a return type, which is a slot of the declaring FUNCTION
(`rewriteRecordedReturnTypes`); the rule is *the scope file is the SLOT's declaring file and never a
reader's*.
The caller sits in a module of its own so the refusal spells both sides apart.
```maxon
// --- file: app/main.maxon
typealias Byte = int(0 to 1000)

typealias ByteArray = Array with Byte

function takesWide(b ByteArray) returns ExitCode
	return try (try b.get(0) otherwise 0) as ExitCode otherwise panic("try b.get(0) otherwise 0 is not an exit code")
end 'takesWide'

function main() returns ExitCode
	return takesWide("A".toByteArray())
end 'main'
```
```maxoncstderr
error E3005: app/specs/bytearray-element-size/error.a-returned-bytes-answers-to-the-declaring-file-not-the-caller.maxon:12:9: argument type mismatch for 'b': expected 'app.ByteArray', got 'stdlib.ByteArray'
```

<!-- test: error.a-byte-string-is-the-built-in-byte-beside-a-wide-sibling-byte-too -->
### A wide `Byte` in a sibling file neither refuses a byte string nor becomes its element
`main.maxon` declares no `Byte`, and the one it sees is `wide.maxon`'s exported `int(0 to 1000)`. The byte string is accepted,
an array of the built-in byte, and mixing its byte with the sibling's `Byte` is refused as it is beside a narrow one.
```maxon
// --- file: wide.maxon
export typealias Byte = int(0 to 1000)

export function widen(b Byte) returns Integer
	return b
end 'widen'

export typealias Integer = int(i64.min to i64.max)
// --- file: main.maxon
function main() returns ExitCode
	var a = b"hi"
	let n = try a.get(0) otherwise 0
	return (n - (widen(56) as Byte)) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/bytearray-element-size/error.a-byte-string-is-the-built-in-byte-beside-a-wide-sibling-byte-too.maxon:14:12: operator '-' requires both operands to be the same type: 'stdlib.Byte' and 'Byte' are different typealiases — cast one side with 'as'
```

<!-- test: the-wide-files-own-byte-string-is-accepted-and-reads-the-same-byte -->
### …and the WIDE file's own `b"…"` is accepted too, in the same program
The other half of the case above: the identical literal in `wide.maxon`, whose own `Byte` holds up to 1000, is an array of
the built-in byte as well, so it is accepted and `widen` reads its first byte, 104.
```maxon
// --- file: wide.maxon
typealias Byte = int(0 to 1000)

function widen() returns Integer
	var a = b"hi"
	return try a.get(0) otherwise 0
end 'widen'

typealias Integer = int(i64.min to i64.max)
// --- file: main.maxon
function main() returns ExitCode
	return try widen() as ExitCode otherwise panic("a small byte")
end 'main'
```
```exitcode
104
```

<!-- test: a-buffer-field-strides-its-declaring-modules-byte -->
<!-- tier: stdlib -->
### A `__ManagedMemory` FIELD strides its DECLARING module's `Byte`, not its reader's
No `Byte` is declared in `holder.maxon`'s module, so `Holder.buf` holds the library's one-byte `Byte` for every reader, including
`app/main.maxon`, whose own `Byte` is two bytes wide and is another type. `first()` returning `a` is what says the record is read
at the stride it was written.
```maxon
// --- file: holder.maxon
public type Holder
	var buf as __ManagedMemory with Byte

	export static function ofText(t String) returns Holder
		return Holder{buf: t.addressableBytes()}
	end 'ofText'

	export function first() returns Integer
		return try self.buf.get(0) otherwise 0
	end 'first'
end 'Holder'

public typealias Integer = int(i64.min to i64.max)
// --- file: app/main.maxon
typealias Byte = int(0 to 1000)

function widen(b Byte) returns export.Integer
	return b
end 'widen'

function main() returns ExitCode
	let h = export.Holder.ofText("ab")
	return try (h.first() - widen(50)) as ExitCode otherwise panic("a small difference")
end 'main'
```
```exitcode
47
```

<!-- test: error.a-characters-byte-view-is-refused-where-another-modules-buffer-is-expected -->
<!-- tier: stdlib -->
### …and a buffer handed IN by another module is refused at the construction
The same two files with the buffer handed in rather than built inside `holder.maxon`: `c.bytes()` is a `ByteView` of the
built-in bytes, not a `__ManagedMemory with Byte`, whatever `Byte` `app/main.maxon` declares, so the record is refused at the
line that hands it over.
```maxon
// --- file: holder.maxon
public type Holder
	var buf as __ManagedMemory with Byte

	export static function of(consumes b __ManagedMemory with Byte) returns Holder
		return Holder{buf: b}
	end 'of'

	export function first() returns Integer
		return try self.buf.get(0) otherwise 0
	end 'first'
end 'Holder'

public typealias Integer = int(i64.min to i64.max)
// --- file: app/main.maxon
typealias Byte = int(0 to 1000)

function widen(b Byte) returns export.Integer
	return b
end 'widen'

function main() returns ExitCode
	let c = 'a'
	let h = export.Holder.of(c.bytes())
	return try (h.first() - widen(50)) as ExitCode otherwise panic("a small difference")
end 'main'
```
```maxoncstderr
error E3005: app/<fragment>:25:24: argument type mismatch for 'b': expected '__ManagedMemory with Byte', got 'ByteView'
```

<!-- test: a-contested-alias-is-quoted-as-source-spells-it -->
### The compile-time narrowing quotes the name the file declares
The program declares `Byte` over `int(0 to 1000)`, and the library declares its own over another range. The
refusal is about the RANGE, and names the declaration on line 1.
```maxon
typealias Byte = int(0 to 1000)

typealias Bytes = Array with Byte

function main() returns ExitCode
	var made = Bytes.create(0)
	made.push(2000)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/bytearray-element-size/a-contested-alias-is-quoted-as-source-spells-it.maxon:8:7: Value 2000 is outside the range of 'Byte' (int(0 to 1000))
```

<!-- test: error.a-contested-alias-is-refused-under-the-name-source-spells -->
### …and the refusal of a value that may not fit names the alias as source spells it
`push(v as Byte)` of a value that may be past `int(0 to 1000)` is refused naming `Byte`, the spelling of the program's
own declaration, since no run-time check is left to name it later.
```maxon
typealias Byte = int(0 to 1000)

typealias Bytes = Array with Byte

function feed(v Integer) returns Integer
	let made = Bytes.create(0)
	made.push(v as Byte)
	return try made.get(0) otherwise 0
end 'feed'

function main() returns ExitCode
	return try feed(2000) as ExitCode otherwise panic("a small value")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3057: <fragment>:8:14: the value may not fit Byte (0 to 1000); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: a-library-buffer-crosses-every-byte-buffer-door -->
<!-- tier: stdlib -->
### One library buffer, through six byte-buffer doors
The program declares no `Byte` of its own, so every door that names `__ManagedMemory with Byte` takes the bytes of
`"/work/dir".addressableBytes()`: a return, a reassignment, an `otherwise`, a `match` arm, a field store and a type
argument. The assertions are on lengths; the failure this case guards is a refusal to compile.
```maxon
typealias Mem = __ManagedMemory with Byte

type Holder
	export var mem as __ManagedMemory with Byte

	static function create() returns Holder
		return Holder{mem: "/work/dir".addressableBytes()}
	end 'create'
end 'Holder'

type Box uses T
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Box'

typealias MemBox = Box with Mem

function cwd() returns __ManagedMemory with Byte
	return "/work/dir".addressableBytes()
end 'cwd'

function owned() returns __ManagedMemory with Byte
	return try Mem.create(4, elementSize: 1) otherwise panic("owned: create")
end 'owned'

function alwaysFails() returns __ManagedMemory with Byte throws FileAccessError
	throw FileAccessError.notFound
end 'alwaysFails'

function sizeOf(m __ManagedMemory with Byte) returns Integer
	return m.length()
end 'sizeOf'

function main() returns ExitCode
	let viaReturn = cwd()
	var viaReassign = try Mem.create(4, elementSize: 1) otherwise return 1
	viaReassign = "/work/dir".addressableBytes()
	let rawForOtherwise = "/work/dir".addressableBytes()
	let viaOtherwise = try alwaysFails() otherwise rawForOtherwise
	let rawForMatch = "/work/dir".addressableBytes()
	let pick = 1
	let viaMatchArm = match pick 'arm'
		0 gives owned()
		default gives rawForMatch
	end 'arm'
	let viaFieldStore = Holder.create()
	let rawForBox = "/work/dir".addressableBytes()
	let viaTypeArgument = MemBox.create(rawForBox)
	return 0 if sizeOf(viaReturn) > 0 and sizeOf(viaReassign) > 0 and sizeOf(viaOtherwise) > 0 and sizeOf(viaMatchArm) > 0 and sizeOf(viaFieldStore.mem) > 0 and sizeOf(viaTypeArgument.item) > 0 else 2
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```

<!-- test: a-narrow-byte-does-not-admit-a-compiler-synthesized-buffer -->
<!-- tier: stdlib -->
### A one-byte slot that cannot hold 255 is refused at the boundary
```maxon
typealias Byte = int(0 to 200)

typealias Bytes = Array with Byte

function takes(b Bytes) returns ExitCode
	return (try b.get(0) otherwise 0)
end 'takes'

function main() returns ExitCode
	let cwd = "/work/dir".addressableBytes()
	return takes(cwd)
end 'main'
```
```maxoncstderr
error E3005: specs/bytearray-element-size/a-narrow-byte-does-not-admit-a-compiler-synthesized-buffer.maxon:12:9: argument type mismatch for 'b': expected 'Bytes', got '__ManagedMemory with stdlib.Byte'
```
### A byte view and a file's bytes are the built-in bytes, so a narrow `Byte` of the program does not touch them

`Character.bytes()` is a `ByteView` of the built-in bytes, which hold every value a byte has, so reading them is not
narrowed by the `Byte` a program declares. A `String`'s bytes are the library's `ByteArray`, whose element is the library's
`Byte`, so a program's own `Byte` is neither its element nor convertible to it.
<!-- test: a-character-bytes-view-reads-every-byte-whatever-byte-the-program-declares -->
<!-- tier: stdlib -->
### A character's `bytes()` is a view of the built-in bytes, so a narrow `Byte` of the program does not touch it
The view yields the built-in bytes of `'ß'`, 195 and 159, whatever range this program's own `Byte` has, so reading them
through it is accepted where `Byte` holds only 0 to 100.
```maxon
typealias Byte = int(0 to 100)

function last(b ByteView) returns ExitCode
	var seen = 0 as ExitCode
	for each in b 'bytes'
		seen = each as ExitCode
	end 'bytes'
	return seen
end 'last'

function main() returns ExitCode
	let c = 'ß'
	return last(c.bytes())
end 'main'
```
```exitcode
159
```

<!-- test: error.the-two-string-spellings-name-their-own-corpus-types -->
### The two `String` spellings are refused too — at the TYPE, and each names its own corpus return
⚠ **THE TWO `String` SPELLINGS ARE TWO THINGS.** `toByteArray()` copies into a `ByteArray` and
`bytes()` hands back a LAZY `ByteView` holding the String (both declared in `stdlib/String.maxon`). So the
refusal comes at the TYPE, and the two halves differ in exactly the way that is worth reading — the
message names which one you wrote.

⭐ **The raw-fill reading is refused, which is the load-bearing half**: the silent **195** this section
opens with cannot be reached through either spelling, and it needs no rule of its own to say so.
```maxon
typealias Byte = int(0 to 100)

typealias Bytes = Array with Byte

function takesArray(b Bytes) returns ExitCode
	return try b.get(0) otherwise 0
end 'takesArray'

function main() returns ExitCode
	let viaCopy = takesArray("ß".toByteArray())
	let viaView = takesArray("ß".bytes())
	return viaCopy + viaView
end 'main'
```
```maxoncstderr
error E3005: specs/bytearray-element-size/error.the-two-string-spellings-name-their-own-corpus-types.maxon:11:16: argument type mismatch for 'b': expected 'Bytes', got 'ByteArray'
error E3005: specs/bytearray-element-size/error.the-two-string-spellings-name-their-own-corpus-types.maxon:12:16: argument type mismatch for 'b': expected 'Bytes', got 'ByteView'
```

<!-- test: a-byte-view-is-accepted-at-the-canonical-byte -->
### The canonical `Byte` holds every byte, so the view is untouched
This file's `Byte` has the library's range, so it holds every byte and the view needs no refusal. It is
still this file's own declaration, so `Bytes` and `stdlib/String.maxon`'s `ByteArray` are two types: the
`as Bytes` cast makes the conversion, and without it the argument is refused (the case below).
```maxon
typealias Byte = int(0 to u8.max)

typealias Bytes = Array with Byte

function takes(b Bytes) returns ExitCode
	return (try b.get(0) otherwise 0)
end 'takes'

function main() returns ExitCode
	return takes("abc".toByteArray() as Bytes)
end 'main'
```
```exitcode
97
```

<!-- test: error.a-library-byte-array-is-not-an-authors-byte-array -->
### Equal ranges do not make the library's `ByteArray` the author's `Bytes`
The author's `Byte` has exactly the library's range, but it is the author's declaration, so `Array with
Byte` here is an instance over a different element type from the library's `ByteArray`. Without the cast
the case above writes, the argument is refused.
```maxon
typealias Byte = int(0 to u8.max)

typealias Bytes = Array with Byte

function takes(b Bytes) returns ExitCode
	return (try b.get(0) otherwise 0)
end 'takes'

function main() returns ExitCode
	return takes("hi".toByteArray())
end 'main'
```
```maxoncstderr
error E3005: specs/bytearray-element-size/error.a-library-byte-array-is-not-an-authors-byte-array.maxon:11:9: argument type mismatch for 'b': expected 'Bytes', got 'ByteArray'
```

<!-- test: error.an-authors-byte-array-is-not-a-library-byte-array-parameter -->
The other direction: the author's `Bytes` handed to a library parameter declared `ByteArray`.
```maxon
typealias Byte = int(0 to u8.max)

typealias Bytes = Array with Byte

function main() returns ExitCode
	var b = Bytes.create(0)
	b.push(104)
	let s = String.from(b)
	print("{s}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/bytearray-element-size/error.an-authors-byte-array-is-not-a-library-byte-array-parameter.maxon:9:17: argument type mismatch for 'bytes': expected 'ByteArray', got 'Bytes'
```

<!-- test: error.an-element-of-a-library-byte-array-is-not-an-authors-byte -->
An element read from the library's `ByteArray` is the library's `Byte`, whatever `Byte` the reader declares.
```maxon
typealias Byte = int(0 to u8.max)

function takeByte(b Byte) returns ExitCode
	return b as ExitCode
end 'takeByte'

function main() returns ExitCode
	var a = "hi".toByteArray()
	let n = try a.get(0) otherwise 0
	return takeByte(n)
end 'main'
```
```maxoncstderr
error E3005: specs/bytearray-element-size/error.an-element-of-a-library-byte-array-is-not-an-authors-byte.maxon:11:9: argument type mismatch for 'b': expected 'Byte', got 'stdlib.Byte'
```

<!-- test: error.a-bits-byte-and-the-librarys-int-byte-are-two-types -->
The same door with the author's `Byte` spelled as a raw pattern, `bits(8)`. Its value set is the library
`Byte`'s, but an alias's identity is its declaration, so the library's element does not reach it.
```maxon
typealias Byte = bits(8)

function takeByte(b Byte) returns ExitCode
	return b as ExitCode
end 'takeByte'

function main() returns ExitCode
	var a = "hi".toByteArray()
	let n = try a.get(0) otherwise 0
	return takeByte(n)
end 'main'
```
```maxoncstderr
error E3005: specs/bytearray-element-size/error.a-bits-byte-and-the-librarys-int-byte-are-two-types.maxon:11:9: argument type mismatch for 'b': expected 'Byte', got 'stdlib.Byte'
```

<!-- test: error.a-library-byte-array-is-not-an-authors-byte-array-field -->
A struct field declared with the author's `Bytes` refuses the library's `ByteArray`.
```maxon
typealias Byte = int(0 to u8.max)

typealias Bytes = Array with Byte

type Holder
	export var items as Bytes

	static function create() returns Self
		return Self{items: "hi".toByteArray()}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create()
	return try h.items.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3005: specs/bytearray-element-size/error.a-library-byte-array-is-not-an-authors-byte-array-field.maxon:10:15: cannot assign a value of type 'ByteArray' to field 'items' of 'Holder', which holds 'Bytes'
```

<!-- test: error.a-library-byte-array-is-not-assignable-to-an-authors-byte-array-variable -->
A variable that holds the author's `Bytes` refuses the library's `ByteArray`.
```maxon
typealias Byte = int(0 to u8.max)

typealias Bytes = Array with Byte

function main() returns ExitCode
	var b = Bytes.create(0)
	b.push(1)
	b = "hi".toByteArray()
	return b.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/bytearray-element-size/error.a-library-byte-array-is-not-assignable-to-an-authors-byte-array-variable.maxon:9:2: cannot assign a value of type 'ByteArray' to variable 'b', which holds 'Bytes'
```

<!-- test: a-character-bytes-view-of-two-bytes-is-read-under-a-wide-byte -->
<!-- tier: stdlib -->
### A character's `bytes()` view holds its two bytes under a wide `Byte` of the program
The view is of the built-in bytes whatever this program's own `Byte` holds: `'ß'` is two bytes, the last of them 159.
```maxon
typealias Byte = int(0 to 1000)

function takes(b ByteView) returns ExitCode
	var last = 0 as ExitCode
	for each in b 'bytes'
		last = each as ExitCode
	end 'bytes'
	return 0 if b.count() == 2 and last == 159 else 1
end 'takes'

function main() returns ExitCode
	let c = 'ß'
	return takes(c.bytes())
end 'main'
```
```exitcode
0
```

<!-- test: a-byte-view-round-trips-through-string-from -->
### A program that declares no `Byte` round-trips a String through its bytes
```maxon
function main() returns ExitCode
	print(String.from("hi".toByteArray()))
	return 0
end 'main'
```
```stdout
hi
```
```exitcode
0
```

<!-- test: error.a-file-read-takes-only-a-buffer-of-the-librarys-byte -->
<!-- tier: stdlib -->
### `__ManagedFile.readAppending` stores a file's raw bytes, so it takes a buffer of the library's `Byte`
The third raw-byte fill, and the one with no String and no literal in it: `readAppending` writes whatever is in the file into the
caller's buffer, and that buffer is `__ManagedMemory with Byte` over the LIBRARY's `Byte`. A buffer over this file's own
`Byte`, a narrower range, is another type, so the call is refused as a type mismatch, and the two sides, which print alike, are
named with their modules (`stdlib.Byte` and this file's bare). `write` is not gated beside it: it reads the buffer OUT and stores nothing.

⚠ **NO `unsupported-targets:` MARKER.** `__ManagedFile` has no wasm32-wasi implementation, so a wasm compile of this program
normally reports `E3104`s. It reports NONE here: the refusal is a parse-time `ParseError`, which lands before the target-support
pass runs, so this stderr is byte-identical on every target. The path literal is UPPERCASE for the literal's range rule, not for
style: `b"data.bin"` holds `t` (116), which this file's `Byte` does not.
```maxon
typealias Byte = int(0 to 100)

typealias Mem = __ManagedMemory with Byte

function takes(b Mem) returns ExitCode
	return (try b.get(0) otherwise 0) as ExitCode
end 'takes'

function main() returns ExitCode
	var f = try __ManagedFile.openRead(b"DATA.BIN".managed) otherwise return 3
	var buf = try Mem.create(8, elementSize: 1) otherwise return 1
	_ = try f.readAppending(buf, most: 4) otherwise return 4
	f.close()
	return takes(buf)
end 'main'
```
```maxoncstderr
error E3005: <fragment>:13:12: argument type mismatch for 'managed': expected '__ManagedMemory with stdlib.Byte', got '__ManagedMemory with Byte'
```

<!-- test: a-narrow-byte-refuses-a-synthesized-buffer-appended-to-it -->
<!-- tier: stdlib -->
### A narrow `Byte` refuses a synthesized buffer appended into its array
A buffer the library makes, here the bytes of a `String`, stores whole bytes of its own; a `Byte` of this program that holds
fewer than 256 values is another type than the library's, so appending that buffer to the array is refused at the call.
```maxon
typealias Byte = int(0 to 100)

typealias Bytes = Array with Byte

function takes(b Bytes) returns ExitCode
	return (try b.get(0) otherwise 0) as ExitCode
end 'takes'

function main() returns ExitCode
	var b = Bytes.create(0)
	b.push(1)
	let cwd = "/work/dir".addressableBytes()
	b.append(cwd)
	return takes(b)
end 'main'
```
```maxoncstderr
error E3005: specs/bytearray-element-size/a-narrow-byte-refuses-a-synthesized-buffer-appended-to-it.maxon:14:4: argument type mismatch for 'other': expected 'Bytes', got '__ManagedMemory with stdlib.Byte'
```

<!-- test: a-byte-that-holds-every-byte-still-appends-a-synthesized-buffer -->
<!-- tier: stdlib -->
### A library buffer is appended to an array of the library's `Byte` with `appendMemory`
A program with no `Byte` of its own appends a library buffer with `appendMemory` to an array of the library's `Byte`, so
the array holds the buffer's bytes; the assertion is on a length.
```maxon
typealias Bytes = Array with Byte

function main() returns ExitCode
	var b = Bytes.create(0)
	b.push(65)
	let cwd = "/work/dir".addressableBytes()
	b.appendMemory(cwd)
	return 0 if b.count() > 1 else 2
end 'main'
```
```exitcode
0
```

<!-- test: error.a-library-buffer-takes-no-array-appended-to-it -->
<!-- tier: stdlib -->
### An array is not a buffer, so it is not appended to a library buffer
A `__ManagedMemory with Byte` appends a buffer of its own element; an `Array with Byte` is another type, so appending it to
the buffer is refused at the call.
```maxon
typealias Bytes = Array with Byte

function main() returns ExitCode
	var b = Bytes.create(0)
	b.push(65)
	var cwd = "/work/dir".addressableBytes()
	let before = cwd.length()
	cwd.append(b)
	return 0 if cwd.length() == before + 1 else 2
end 'main'
```
```maxoncstderr
error E3005: <fragment>:9:6: argument type mismatch for 'other': expected '__ManagedMemory with Byte', got 'Bytes'
```

<!-- test: error.a-library-buffer-takes-no-array-of-a-narrower-byte-of-the-programs-own -->
<!-- tier: stdlib -->
### …and an array of a narrower `Byte` of the program's own is another type than the library buffer's element
The program's `Byte` of `int(0 to 100)` is not the library's, so `Bytes` is neither the buffer's type nor an array of its
element: appending it to a library buffer is refused at the call.
```maxon
typealias Byte = int(0 to 100)

typealias Bytes = Array with Byte

function main() returns ExitCode
	var b = Bytes.create(0)
	b.push(65)
	var cwd = "/work/dir".addressableBytes()
	let before = cwd.length()
	cwd.append(b)
	return 0 if cwd.length() == before + 1 else 2
end 'main'
```
```maxoncstderr
error E3005: specs/bytearray-element-size/error.a-library-buffer-takes-no-array-of-a-narrower-byte-of-the-programs-own.maxon:11:6: argument type mismatch for 'other': expected '__ManagedMemory with stdlib.Byte', got 'Bytes'
```

<!-- test: a-buffer-of-one-byte-elements-is-not-made-for-a-byte-wider-than-one-byte -->
<!-- tier: stdlib -->
### `__ManagedMemory.create(n, elementSize: 1)` fails where the element takes more than one byte
An `elementSize` other than the bytes an element takes fails `__ManagedMemoryError.invalidAllocation`: this program's `Byte`
holds up to 1000, takes two bytes, so a buffer of one-byte elements is not made and the `otherwise` runs.
```maxon
typealias Byte = int(0 to 1000)

typealias Mem = __ManagedMemory with Byte

function main() returns ExitCode
	var buf = try Mem.create(8, elementSize: 1) otherwise return 11
	buf.setLength(4)
	try buf.set(0, value: 300) otherwise return 3
	return 0
end 'main'
```
```exitcode
11
```

<!-- test: a-buffer-of-one-byte-elements-is-built-and-read-at-the-canonical-byte -->
<!-- tier: stdlib -->
### The canonical `Byte` takes one byte, so a buffer of one-byte elements is built and read
The acceptance half: `elementSize: 1` is the bytes an element of `int(0 to 255)` takes, so the buffer is made, written and
read back.
```maxon
typealias Byte = int(0 to u8.max)

typealias Mem = __ManagedMemory with Byte

function takes(b Mem) returns ExitCode
	return (try b.get(0) otherwise 0)
end 'takes'

function main() returns ExitCode
	var buf = try Mem.create(8, elementSize: 1) otherwise return 1
	buf.setLength(4)
	try buf.set(0, value: 200) otherwise return 3
	return 0 if takes(buf) == 200 else 1
end 'main'
```
```exitcode
0
```

<!-- test: a-word-buffer-is-untouched-by-a-wide-byte -->
<!-- tier: stdlib -->
### A MACHINE-WORD buffer in the same wide-`Byte` program is untouched
The buffer of a machine-word element takes `elementSize: 8`, which is the bytes its element takes whatever `Byte` was declared
to be, so it is built, written and read beside an array of the wide `Byte`.
```maxon
typealias Byte = int(0 to 1000)

typealias Bytes = Array with Byte

typealias Wide = int(i64.min to i64.max)

typealias WordMem = __ManagedMemory with Wide

function main() returns ExitCode
	var buf = try WordMem.create(2, elementSize: 8) otherwise return 1
	buf.setLength(1)
	try buf.set(0, value: 300) otherwise return 3
	var made = Bytes.create(0)
	made.push(300)
	return 0 if (try buf.get(0) otherwise 0) == 300 and made.get(0) == 300 else 4
end 'main'
```
```exitcode
0
```

<!-- test: error.a-byte-string-literal-is-not-the-sibling-files-byte-so-mixing-them-is-refused -->
### A `b"…"` is an array of the built-in byte, not of the `Byte` its bare name reaches
`main.maxon` declares no `Byte`, and the one it sees is `sibling.maxon`'s. A byte string holds the built-in byte whatever
`Byte` the file names, so subtracting the sibling's `Byte` from one of its bytes meets two different typealiases.
```maxon
// --- file: sibling.maxon
typealias Byte = int(0 to 200)

function widen(b Byte) returns Integer
	return b
end 'widen'

typealias Integer = int(i64.min to i64.max)
// --- file: main.maxon
function main() returns ExitCode
	let a = b"hi"
	let n = try a.get(0) otherwise 0
	return (n - (widen(56) as Byte)) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/bytearray-element-size/error.a-byte-string-literal-is-not-the-sibling-files-byte-so-mixing-them-is-refused.maxon:14:12: operator '-' requires both operands to be the same type: 'stdlib.Byte' and 'Byte' are different typealiases — cast one side with 'as'
```

<!-- test: error.a-byte-string-does-not-reach-a-parameter-of-the-sibling-files-byte-array -->
### A `b"…"` does not reach a parameter declared as an array of the sibling file's `Byte`
`main.maxon` declares no `Byte`; its bare `Byte` is `types.maxon`'s. The byte string is an array of the built-in byte, which
is another type than `Array with Byte` there, so passing it to `describe` is refused at the call.
```maxon
// --- file: types.maxon
typealias Byte = int(0 to 255)

// --- file: main.maxon
typealias Bytes = Array with Byte

function describe(xs Bytes) returns ExitCode
	let h = try xs.get(0) otherwise 0
	print("{h} {xs.count()}\n")
	return 0
end 'describe'

function main() returns ExitCode
	let a = b"hi"
	return describe(a)
end 'main'
```
```maxoncstderr
error E3005: <fragment>:16:9: argument type mismatch for 'xs': expected 'Bytes', got 'Array with stdlib.Byte'
```

<!-- test: error.a-byte-string-element-is-named-bare-when-nothing-contests-byte -->
Nothing in this program declares `Byte`, so the library's is the only one and the message names it bare.
```maxon
typealias Small = int(0 to 200)

function takeSmall(s Small) returns ExitCode
	return s as ExitCode
end 'takeSmall'

function main() returns ExitCode
	let a = b"hi"
	let n = try a.get(0) otherwise 0
	return takeSmall(n)
end 'main'
```
```maxoncstderr
error E3005: <fragment>:11:9: argument type mismatch for 's': expected 'Small', got 'Byte' — 'Small' does not hold every value of 'Byte': cast it with 'as Small', which fails or converts a value outside 'Small', or give it a type that 'Small' holds
```

<!-- test: a-byte-string-literal-beside-an-authors-type-named-byte -->
A `b"…"` literal's element follows the file's bare `Byte` only when that names an integer alias. Here the
bare `Byte` names a nominal `type Byte`, which cannot be a byte element, so the literal's element is the
library's `Byte`.
```maxon
// --- file: a/byte.maxon
export type Byte
	export let v as ExitCode

	export static function make() returns Byte
		return Byte{v: 1}
	end 'make'
end 'Byte'

// --- file: app/main.maxon
function main() returns ExitCode
	let bytes = b"hi"
	let h = try bytes.get(0) otherwise 0
	return try (h as ExitCode) - 100 + a.Byte.make().v otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: a-byte-string-literal-writes-no-bare-byte-so-two-sibling-bytes-do-not-make-it-ambiguous -->
The literal is an array of the library's `Byte`, so two sibling files that each export a `Byte` leave a bare `Byte` ambiguous only
where the program writes it: `b"hi"` writes none, and the program is accepted.
```maxon
// --- file: alpha/byte.maxon
export typealias Byte = int(0 to 255)

// --- file: beta/byte.maxon
export typealias Byte = int(0 to 200)

// --- file: app/main.maxon
function main() returns ExitCode
	let low = 1 as alpha.Byte
	let high = 2 as beta.Byte
	var bytes = b"hi"
	let h = try bytes.get(0) otherwise 0
	return try (h as ExitCode) - 100 + (low as ExitCode) + (high as ExitCode) otherwise panic("a small value")
end 'main'
```
```exitcode
7
```
