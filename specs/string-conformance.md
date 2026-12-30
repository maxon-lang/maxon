---
feature: string-conformance
keywords: [hashable, equatable, string, witness, where, generics, Hasher]
category: type-system
---

# String Interface Conformance

## Documentation

The managed concrete type `String` conforms to the `Hashable` and `Equatable` protocol interfaces WITHOUT a
user `implements` clause — the library declares its `hash()` and `equals(other)`, exactly as for the primitive `int`. So
`Box with String where T is Hashable and Equatable` is legal, and its calls on a `T` are calls of those two methods. This
is the prerequisite for String-keyed hash collections.

- `String.hash()` is `Hasher`'s hash over the String's bytes: the `finalize()` of a `Hasher.create()` that
  folds `s.toByteArray()` with `combineBytes`, a `HashValue` (`int(0 to u32.max)`). It starts from the process seed, so equal strings hash equal within a process
  and a hash value differs from one process to the next; the cases below pin relations, never a value.
- `String.equals(other)` is content equality: equal lengths and equal bytes — the same byte-compare
  that the `==` operator computes.

Inside a generic body the concrete type is unknown, so a call on a constrained parameter —
`self.item.hash()`, `self.item.equals(other)`, or the `==`/`!=` OPERATOR on a `T`-typed value — is checked against the
constraint. The generic is lowered once for each type argument it is given (monomorphization), so for a `String` argument
the call is a direct call of `String.hash` or `String.equals`. The receiver (`self.item`) and the `other` argument are
BORROWED: the container owns the `String` and drops it exactly once at scope exit, so hashing or comparing a
boxed `String` neither double-frees nor leaks it.

A direct `s.hash()` / `s.equals(t)` on a concrete `String` value is the same call, and so is a call through a constraint: there
is one body per method. `Set with String` keys probe through the same two methods, covered by
`set-string`; direct dispatch on a `Character` VALUE is not covered here.

⚠ **A PROGRAM'S OWN `String` OR `Character` IS NEVER THE LIBRARY'S.** The name `String` — or `Character` — written in a
program is the library's wherever it stands, so a user declaration binding either name is never the type of anything
written, and nothing live names it: it is refused as unused (`E3219`), so it can never stand in for the library's
`String.hash`. The two error cases at the end of this file pin both refusals.

## Tests

<!-- test: string-conformance.hash-values -->
A `String` argument's `Hashable` constraint is met by the library's `String.hash`, which `element.hash()` calls. Three
boxed Strings are constructed, hashed, and dropped at scope exit — the empty string, `"abc"` and `"hi"` —
and each answers what `hash()` answers on the same text called directly.
```maxon
type Box uses T where T implements Hashable
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function itemHash() returns HashValue
		return self.item.hash()
	end 'itemHash'
end 'Box'

typealias StringBox = Box with String

function main() returns ExitCode
	let e = StringBox.create("")
	if e.itemHash() != "".hash() 'p1'
		return 1
	end 'p1'
	let a = StringBox.create("abc")
	if a.itemHash() != "abc".hash() 'p2'
		return 2
	end 'p2'
	let h = StringBox.create("hi")
	if h.itemHash() != "hi".hash() 'p3'
		return 3
	end 'p3'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: string-conformance.equals-via-constraint -->
A `String` argument's `Equatable` constraint is met by the library's
`String.equals` — content equality. The boxed `String` and the two `other` arguments are borrowed, so `b`
stays live and droppable across both comparisons.
```maxon
type Box uses T where T implements Equatable
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function sameAs(other T) returns bool
		return self.item.equals(other)
	end 'sameAs'
end 'Box'

typealias StringBox = Box with String

function main() returns ExitCode
	let b = StringBox.create("abc")
	if not b.sameAs("abc") 'eq'
		return 1
	end 'eq'
	if b.sameAs("abd") 'ne'
		return 2
	end 'ne'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: string-conformance.hashable-and-equatable -->
The hash-collection key shape — a parameter constrained with `where T is Hashable and Equatable` calls
BOTH methods on a `String` argument, `String.hash` and `String.equals`.
```maxon
type Key uses T where T implements Hashable and Equatable
	export var value as T

	static function create(value T) returns Self where T implements Copyable
		return Self{value: value.clone()}
	end 'create'

	function digest() returns HashValue
		return self.value.hash()
	end 'digest'

	function matches(other T) returns bool
		return self.value.equals(other)
	end 'matches'
end 'Key'

typealias StringKey = Key with String

function main() returns ExitCode
	let k = StringKey.create("hi")
	if k.digest() != "hi".hash() 'h'
		return 1
	end 'h'
	if not k.matches("hi") 'e1'
		return 2
	end 'e1'
	if k.matches("no") 'e2'
		return 3
	end 'e2'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: string-conformance.eq-with-equatable -->
The `==` OPERATOR on an Equatable-constrained type parameter calls the Equatable method — for a
`String` argument that is `String.equals`, so `b.eq("abc")` is true and the `if` returns 1.
```maxon
type Box uses T where T implements Equatable
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function eq(other T) returns bool
		return item == other
	end 'eq'
end 'Box'

typealias StringBox = Box with String

function main() returns ExitCode
	let b = StringBox.create("abc")
	if b.eq("abc") 'yes'
		return 1
	end 'yes'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: string-conformance.hash-in-loop-no-leak -->
A boxed `String` constructed, hashed through the `Hashable` constraint, and dropped every iteration of a
100-iteration loop — the standing leak/double-free probe. If the receiver were consumed rather than
borrowed the per-iteration drop would double-free the freed payload; if the box failed to drop it the run
would leak. Neither happens: `acc` reaches 100 and the leak gate stays green.
```maxon
type Box uses T where T implements Hashable
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function itemHash() returns HashValue
		return self.item.hash()
	end 'itemHash'
end 'Box'

typealias StringBox = Box with String

typealias Counter = int(0 to 1000)

function main() returns ExitCode
	let expected = "abc".hash()
	var i = 0 as Counter
	var acc = 0 as Counter
	while i < 100 'loop'
		let b = StringBox.create("abc")
		if b.itemHash() == expected 'ok'
			acc = try acc + 1 otherwise panic("out of range")
		end 'ok'
		i = i + 1
	end 'loop'
	if acc == 100 'all'
		return 0
	end 'all'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: string-conformance.direct-hash-on-a-concrete-string -->
### A concrete `String` value hashes directly
`s.hash()` on a String-typed value is an ordinary call of `String.hash` — the very method a constrained call on a
`T` that is a `String` reaches. The hash
reads the bytes and nothing else, so a literal and a heap String built at run time with the same bytes hash
equal: `""`, `"abc"` and `"hi"` against their interpolated twins.
```maxon
function main() returns ExitCode
	let middle = "b"
	let e = ""
	if e.hash() != "{""}".hash() 'p1'
		return 1
	end 'p1'
	let a = "abc"
	if a.hash() != "a{middle}c".hash() 'p2'
		return 2
	end 'p2'
	let h = "hi"
	if h.hash() != "h{"i"}".hash() 'p3'
		return 3
	end 'p3'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: string-conformance.direct-hash-agrees-with-the-witness -->
### The direct call and the constrained call reach ONE body
Both spellings in one program, over the same bytes. They must agree not because two implementations were
written to match, but because there is only one: the direct call and the call through the constraint both
call `String.hash`.
```maxon
type Box uses T where T implements Hashable
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function itemHash() returns HashValue
		return self.item.hash()
	end 'itemHash'
end 'Box'

typealias StringBox = Box with String

function main() returns ExitCode
	let s = "abc"
	let b = StringBox.create("abc")
	if s.hash() != b.itemHash() 'agree'
		return 1
	end 'agree'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: string-conformance.direct-equals-on-a-concrete-string -->
### A concrete `String` value compares DIRECTLY through `String.equals`
Content equality, both verdicts, plus the length-mismatch shortcut the impl opens with.
```maxon
function main() returns ExitCode
	let a = "ab"
	if not a.equals("ab") 'same'
		return 1
	end 'same'
	if a.equals("ac") 'differentByte'
		return 2
	end 'differentByte'
	if a.equals("abc") 'differentLength'
		return 3
	end 'differentLength'
	if not "".equals("") 'bothEmpty'
		return 4
	end 'bothEmpty'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: string-conformance.direct-call-borrows-both-operands -->
### Both operands are BORROWED, so an OWNED temporary still drops
The receiver and the `other` argument are read and never consumed — `String.hash` walks the bytes and
`String.equals` compares them, freeing nothing — so an interpolated argument stays an ordinary pending temp
and drops at statement end. Run 100 times so a leaked or double-freed temp cannot hide; the leak gate is the
assertion.
```maxon
typealias Counter = int(0 to 1000)

function main() returns ExitCode
	var i = 0 as Counter
	var acc = 0 as Counter
	while i < 100 'loop'
		if "a1b".equals("a{1}b") 'eq'
			acc = try acc + 1 otherwise panic("out of range")
		end 'eq'
		if "a{1}b".hash() != "a1b".hash() 'neverTrue'
			return 1
		end 'neverTrue'
		i = i + 1
	end 'loop'
	if acc == 100 'all'
		return 0
	end 'all'
	return 2
end 'main'
```
```exitcode
0
```

<!-- test: string-conformance.hash-is-the-hasher-fold-of-its-bytes -->
<!-- env: MAXON_HASH_TIER=aes -->
### `String.hash` is `Hasher`'s hash of the bytes
`s.hash()` is the `finalize()` of a `Hasher.create()` that folds `s.toByteArray()` with `combineBytes`: one hash
in the library, reached from `Hasher` and from `Hashable`. Every length on either side of the hash's block
boundaries, the empty string included, and a String of multi-byte characters. The case pins the AES tier, under which a String of any length hashes as that fold; under the software tier a String of 1 to 15 bytes hashes as its two words instead, and a longer one as the fold.
```maxon
typealias LengthList = Array with Count

function textOf(length Count) returns String
	var bytes = ByteArray.create(0)
	for index in 0 upto length 'eachByte'
		let mixed = try ((index + length * 977 + 1) * 2654435761 + 12345) mod 4294967296 otherwise panic("out of range")
		bytes.push((0x40 + ((mixed shr 11) and 0x3F)) as Byte)
	end 'eachByte'
	return String.from(bytes)
end 'textOf'

function folded(bytes ByteArray) returns HashValue
	var hasher = Hasher.create()
	hasher.combineBytes(bytes)
	return hasher.finalize()
end 'folded'

function main() returns ExitCode
	let lengths = LengthList from [0, 1, 15, 16, 17, 31, 32, 33, 63, 64, 65, 127, 128, 129, 300]
	for length in lengths 'eachLength'
		let text = textOf(length)
		print("{length} {text.hash() == folded(text.toByteArray())}\n")
	end 'eachLength'
	let wide = "héllo, wörld — ✓ 🎉"
	print("utf-8 {wide.hash() == folded(wide.toByteArray())}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0 true
1 true
15 true
16 true
17 true
31 true
32 true
33 true
63 true
64 true
65 true
127 true
128 true
129 true
300 true
utf-8 true
```

<!-- test: string-conformance.hash-avalanches -->
### One flipped bit moves about half of the 32 hash bits
For every length on either side of the hash's block boundaries, six bits of each byte are flipped in turn
(the text stays ASCII): the hashes differ by at least 8 of 32 bits on average. A multiply-and-add walk moves
one bit for a flip in the last byte and fails here. Over the ~6,000 flips two 32-bit hashes collide by chance
about once in 10^6 runs, so one unmoved hash is allowed and two are a byte the hash did not read.
```maxon
typealias LengthList = Array with Count

function bytesOf(length Count) returns ByteArray
	var bytes = ByteArray.create(0)
	for index in 0 upto length 'eachByte'
		let mixed = try ((index + length * 977 + 1) * 2654435761 + 12345) mod 4294967296 otherwise panic("out of range")
		bytes.push((0x40 + ((mixed shr 11) and 0x3F)) as Byte)
	end 'eachByte'
	return bytes
end 'bytesOf'

function bitsSet(pattern HashValue) returns Count
	var rest = pattern
	var count = 0 as Count
	while rest != 0 'eachBit'
		count = try count + ((rest and 1) as Count) otherwise panic("out of range")
		rest = rest shr 1
	end 'eachBit'
	return count
end 'bitsSet'

function main() returns ExitCode
	let lengths = LengthList from [1, 15, 16, 17, 31, 32, 33, 63, 64, 65, 127, 128, 129, 300]
	let masks = ByteArray from [1, 2, 4, 8, 16, 32]
	for length in lengths 'eachLength'
		let bytes = bytesOf(length)
		let hash = String.from(bytes).hash()
		var moved = 0 as Count
		var flips = 0 as Count
		var unmoved = 0 as Count
		for index in 0 upto length 'eachByte'
			let original = try bytes.get(index) otherwise panic("the index is inside the text")
			for mask in masks 'eachMask'
				var flipped = bytes.clone()
				try flipped.set(index, value: original xor mask) otherwise panic("the index is inside the text")
				let distance = bitsSet(hash xor String.from(flipped).hash())
				moved = try moved + distance otherwise panic("out of range")
				flips = try flips + 1 otherwise panic("out of range")
				if distance == 0 'unchanged'
					unmoved = try unmoved + 1 otherwise panic("out of range")
				end 'unchanged'
			end 'eachMask'
		end 'eachByte'
		print("{length} mean>=8: {moved >= (try flips * 8 otherwise panic("out of range"))} at most one 0: {unmoved <= 1}\n")
	end 'eachLength'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 mean>=8: true at most one 0: true
15 mean>=8: true at most one 0: true
16 mean>=8: true at most one 0: true
17 mean>=8: true at most one 0: true
31 mean>=8: true at most one 0: true
32 mean>=8: true at most one 0: true
33 mean>=8: true at most one 0: true
63 mean>=8: true at most one 0: true
64 mean>=8: true at most one 0: true
65 mean>=8: true at most one 0: true
127 mean>=8: true at most one 0: true
128 mean>=8: true at most one 0: true
129 mean>=8: true at most one 0: true
300 mean>=8: true at most one 0: true
```

<!-- test: string-conformance.hash-differs-between-processes -->
### A String's hash differs from one process to the next
`String.hash` starts from the process seed, so a String-keyed `Map` or `Set` is laid out differently in every
run and no program can come to depend on one hash value. The program re-executes itself three times and each
child prints `"abc".hash()`; three 32-bit hashes that all agree are a chance of about 2^-64. Each child's
`MAXON_HASH_SEED` is set empty, which draws a seed: a harness that pins the case's own seed in the environment
would otherwise hand every child the one seed. Not on `wasm32-wasi`, where the subprocess band is refused at
compile time (`subprocess-unsupported.md`).
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function child() returns ExitCode
	print("{"abc".hash()}\n")
	return 0
end 'child'

function spawnChild(me FilePath) returns MxCollectedOutput
	var argv = StringArray.create(0)
	argv.push("child")
	var config = Configuration.create(Executable.path(me.clone()), deadline: childRunDeadlineMs)
	config.arguments = argv
	config.environment = Environment.inheritUpdating(["MAXON_HASH_SEED": ""])
	return try MxSubprocess.runConfiguration(config) otherwise panic("the child could not be spawned")
end 'spawnChild'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'iAmTheChild'
		return child()
	end 'iAmTheChild'
	let me = try Process.executablePath() otherwise return 2
	let first = spawnChild(me)
	let second = spawnChild(me)
	let third = spawnChild(me)
	print("children exit={codeOfExit(first.status)} {codeOfExit(second.status)} {codeOfExit(third.status)}\n")
	print("children printed a hash: {first.stdout.count() > 1 and second.stdout.count() > 1 and third.stdout.count() > 1}\n")
	print("not all equal: {not (first.stdout == second.stdout and second.stdout == third.stdout)}\n")
	return 0
end 'main'

// The code that a process which exited ended with.
function codeOfExit(status TerminationStatus) returns ExitInt
	match status 'status'
		exited(code) then return code
		signalled then panic("a signal ended the process")
	end 'status'
end 'codeOfExit'
```
```exitcode
0
```
```stdout
children exit=0 0 0
children printed a hash: true
not all equal: true
```

<!-- test: error.direct-equals-rejects-a-non-string-argument -->
### `equals` declares `other Self`, so its argument must be a `String`
`String.equals` walks bytes off a pointer, so an `int` actual would be DEREFERENCED — the mirror of the
wrong answer `int.equals` gives a String actual, and refused by the same `Self`-formal check.
```maxon
function main() returns ExitCode
	let a = "ab"
	if a.equals(3) 'notAString'
		return 1
	end 'notAString'
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/string-conformance/error.direct-equals-rejects-a-non-string-argument.maxon:4:7: argument type mismatch for 'other': expected 'String', got 'int'
```

<!-- test: string-conformance.the-conformance-method-may-be-named-statically -->
### `String.hash(s)` is the corpus's own method named statically, and it agrees with `s.hash()`
`String.hash` is the library's own method, named statically here: naming an instance
method statically is legal — `Adder.bump(a)` IS `a.bump()` — so this program is one of those.

⛔ **A REFUSAL HERE WOULD BE A WRONG ANSWER.** The library declares `String.hash`, so the static spelling names a method
that exists. An error that read *"E3004 call to undefined function 'String.hash': the `__` prefix names a compiler
intrinsic, and no intrinsic of that name exists"* would be the wrong sentence AND the wrong verdict, about a method the
library declares, in a program that prints `true`.
```maxon
function main() returns ExitCode
	let s = "a"
	print("{String.hash(s) == s.hash()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true
```

<!-- test: error.a-declaration-of-the-name-String-is-never-named -->
### A declaration of `String` is never named
The name `String` written in a program is the library's wherever it stands, so a program's own `type String` is
never the type of anything written: its statics cannot be reached and its `hash()` serves no value. Nothing live names
the declaration, and it is refused as unused (`E3219`), so it can never stand in for the library's `String.hash`.
```maxon
type String
	export var value as ExitCode

	function hash() returns HashValue
		return 7
	end 'hash'
end 'String'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3219: <fragment>:2:6: unused type: 'String' is not exported and nothing live in its directory names it; delete it
```

<!-- test: error.a-declaration-of-the-name-Character-is-never-named -->
### A declaration of `Character` is never named
`Character` is the library's on the same footing: a program's `enum Character` is never named by what the program
writes, and it is refused as unused (`E3219`).
```maxon
enum Character
	first
	second
end 'Character'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3219: <fragment>:2:6: unused enum: 'Character' is not exported and nothing live in its directory names it; delete it
```

<!-- test: a-programs-own-builtinstringliteral-leaves-the-librarys-untouched -->
### A program's `interface BuiltinStringLiteral` is its own
The literal marker interfaces of the library are the library's: a program's interface of the same name is a different
one, and a string literal is still the library's `String`.
```maxon
interface BuiltinStringLiteral
	function tag() returns ExitCode
end 'BuiltinStringLiteral'

type Marker implements BuiltinStringLiteral
	export var n as ExitCode

	static function create(n ExitCode) returns Self
		return Self{n: n}
	end 'create'

	function tag() returns ExitCode
		return n
	end 'tag'
end 'Marker'

function main() returns ExitCode
	let marker = Marker.create(4)
	print("hi {marker.tag()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
hi 4
```

<!-- test: a-programs-own-builtincharliteral-leaves-the-librarys-untouched -->
### A program's `interface BuiltinCharLiteral` is its own
A program's interface named for the library's character marker is a different interface, and a character literal is
still the library's `Character`.
```maxon
interface BuiltinCharLiteral
	function tag() returns ExitCode
end 'BuiltinCharLiteral'

type Marker implements BuiltinCharLiteral
	export var n as ExitCode

	static function create(n ExitCode) returns Self
		return Self{n: n}
	end 'create'

	function tag() returns ExitCode
		return n
	end 'tag'
end 'Marker'

function main() returns ExitCode
	let marker = Marker.create(4)
	let c = 'x'
	print("{c} {marker.tag()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
x 4
```

<!-- test: a-programs-own-builtinarrayliteral-leaves-the-librarys-untouched -->
### A program's `interface BuiltinArrayLiteral` is its own
A program's interface named for the library's array marker is a different interface, and an array literal is still the
library's `Array`.
```maxon
interface BuiltinArrayLiteral
	function tag() returns ExitCode
end 'BuiltinArrayLiteral'

type Marker implements BuiltinArrayLiteral
	export var n as ExitCode

	static function create(n ExitCode) returns Self
		return Self{n: n}
	end 'create'

	function tag() returns ExitCode
		return n
	end 'tag'
end 'Marker'

function main() returns ExitCode
	let marker = Marker.create(4)
	let values = [1, 2, 3]
	print("{values.count()} {marker.tag()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 4
```
