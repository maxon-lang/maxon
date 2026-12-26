---
feature: library-tier-surface
status: stable
keywords: [library tier, raw memory, __Builtins, __ManagedMemory, managed, cstring, cstr, fromCString, Promise, inner, __ManagedFile, __ManagedDirectory, __ManagedSocket, E3185, stdlib, runtime]
category: memory-safety
---

# The raw surface is library-tier

## Documentation

Some of what the compiler offers reaches memory without the ownership model standing between the program
and the bytes: a runtime intrinsic, a container's raw buffer, a NUL-terminated pointer, a promise's
green-thread handle. The standard library is built on them, and they are usable ONLY from a source file
under `stdlib/` or `runtime/`. Every other file — a program, a test project, the compiler's own sources —
reaches the same facilities through the safe standard-library API, and naming the raw surface there is
**E3185**. There is no opt-in that lifts it.

| Raw surface | What a program uses instead |
|---|---|
| any `__Builtins.<member>(…)` call | the stdlib API over it — `Process.id()`, `Clock.nowNanos()`, `HeapStats.*`, `Scheduler.*`, `Math.bitsOf`, `Console.stdin().readBytes`, … |
| `value.managed` | the `Array` methods |
| the `__ManagedMemory` and `__ManagedMemoryCursor` types, their statics, and a method called on such a value | `Array`, `ByteArray`, `String` |
| `String.cstr()` and the `cstring` type | no public replacement |
| `promise.inner` | `promise.isComplete()`, or `await` |
| the `__ManagedFile`, `__ManagedDirectory`, `__ManagedSocket`, `__ManagedPages` and `__ManagedHandle` handle types and their statics | `File`, `Directory`, `TcpClient` and `TcpListener`; `DebugPort`, `ProcessTrace` and `SampleTimer` |

The refusal names the door and, where one exists, the replacement:

```text
call to '__Builtins.<member>' from outside the library tiers: '__Builtins' names a raw runtime intrinsic, callable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use '<replacement>'
'.<member>' read from outside the library tiers: <what it reaches> is reachable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — <replacement>
'<type>' named outside the library tiers: <what it is> is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — <replacement>
```

A surface with no public replacement says `it has no public replacement`. A static called on a raw type
is refused at the type it is called on, in the type's form. A body reports its first raw door, and every
other body and signature of the file reports its own.

`String.fromCString(…)` takes a `cstring`, which only the library tiers can produce, so it is unexported: a
program that calls it is refused at the call with E3008, whatever it passes, and it is not part of the E3185 surface.
A program that names `cstring` or calls `.cstr()` is refused at that door first, ahead of the `fromCString` call.

`__Raw` stays runtime-only (E3152), which is narrower: a `stdlib/` file may not name it either.

A spec case whose SUBJECT is the raw surface itself carries `<!-- tier: stdlib -->`, which compiles it as
a file under `stdlib/`. A refusal below is paired with such a twin wherever the same program means something in the
library tier: the same program, compiled there, builds and runs. The `fromCString` refusal has none, because the
library tier calls `fromCString` in every `cstr()` twin above.

## Tests

<!-- test: error.a-builtins-call-is-refused-outside-the-library-tiers -->
A `__Builtins` call outside `stdlib/` and `runtime/` is refused at the member it names, with the stdlib
API that replaces it.
```maxon
function main() returns ExitCode
	let pid = __Builtins.currentProcessId()
	print("{pid > 0}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3185: <fragment>:3:23: call to '__Builtins.currentProcessId' from outside the library tiers: '__Builtins' names a raw runtime intrinsic, callable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use 'Process.id()'
```

<!-- test: a-builtins-call-compiles-in-the-library-tier -->
<!-- tier: stdlib -->
The same program in the library tier.
```maxon
function main() returns ExitCode
	let pid = __Builtins.currentProcessId()
	print("{pid > 0}\n")
	return 0
end 'main'
```
```stdout
true
```
```exitcode
0
```

<!-- test: error.a-scalar-builtins-member-is-refused-too -->
The whole namespace is library-tier, not only the members that hand out memory: a clock read is refused the
same way, and the hint names the clock that replaces it.
```maxon
function main() returns ExitCode
	let now = __Builtins.currentTimeNanos()
	print("{now > 0}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3185: <fragment>:3:23: call to '__Builtins.currentTimeNanos' from outside the library tiers: '__Builtins' names a raw runtime intrinsic, callable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use 'Clock.nowNanos()'
```

<!-- test: a-scalar-builtins-member-compiles-in-the-library-tier -->
<!-- tier: stdlib -->
The same program in the library tier.
```maxon
function main() returns ExitCode
	let now = __Builtins.currentTimeNanos()
	print("{now > 0}\n")
	return 0
end 'main'
```
```stdout
true
```
```exitcode
0
```

<!-- test: error.a-managed-read-is-refused-outside-the-library-tiers -->
`.managed` hands out an array's raw buffer, whose members move elements without the ownership model's
bookkeeping. It is refused at the member.
```maxon
typealias Small = int(0 to 255)

typealias SmallArray = Array with Small

function main() returns ExitCode
	var xs = SmallArray.create(0)
	xs.push(10)
	xs.push(20)
	xs.push(30)
	try xs.managed.swap(0, j: 2) otherwise return 98
	for x in xs 'each'
		print("{x}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3185: specs/library-tier-surface/error.a-managed-read-is-refused-outside-the-library-tiers.maxon:11:9: '.managed' read from outside the library tiers: a value's raw '__ManagedMemory' buffer is reachable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use the 'Array' methods
```

<!-- test: a-managed-read-compiles-in-the-library-tier -->
<!-- tier: stdlib -->
The same program in the library tier. `swap(0, j: 2)` exchanges the first and the last slot; the length stays 3.
```maxon
typealias Small = int(0 to 255)

typealias SmallArray = Array with Small

function main() returns ExitCode
	var xs = SmallArray.create(0)
	xs.push(10)
	xs.push(20)
	xs.push(30)
	try xs.managed.swap(0, j: 2) otherwise return 98
	for x in xs 'each'
		print("{x}\n")
	end 'each'
	return 0
end 'main'
```
```stdout
30
20
10
```
```exitcode
0
```

<!-- test: error.a-promise-inner-read-is-refused-outside-the-library-tiers -->
`.inner` is a promise's raw green-thread handle. A program asks `isComplete()` instead, or awaits.
```maxon
typealias Integer = int(i64.min to i64.max)

function work() returns Integer
	Scheduler.yield()
	return 7
end 'work'

function main() returns ExitCode
	let p = async work()
	let handle = p.inner
	print("{handle > 0}\n")
	return (await p) as ExitCode
end 'main'
```
```maxoncstderr
error E3185: <fragment>:11:17: '.inner' read from outside the library tiers: a promise's raw green-thread handle is reachable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use 'isComplete()' or 'await'
```

<!-- test: a-promise-inner-read-compiles-in-the-library-tier -->
<!-- tier: stdlib -->
The same program in the library tier.
```maxon
typealias Integer = int(i64.min to i64.max)

function work() returns Integer
	Scheduler.yield()
	return 7
end 'work'

function main() returns ExitCode
	let p = async work()
	let handle = p.inner
	print("{handle > 0}\n")
	return try (await p) as ExitCode otherwise panic("out of range")
end 'main'
```
```stdout
true
```
```exitcode
7
```

<!-- test: error.a-cstr-call-is-refused-outside-the-library-tiers -->
`String.cstr()` hands out a pointer into the String's bytes that outlives nothing the ownership model can
see. It is refused, and it has no public replacement.
```maxon
function main() returns ExitCode
	let s = "hello {40 + 2}"
	_ = s.cstr()
	return 0
end 'main'
```
```maxoncstderr
error E3185: specs/library-tier-surface/error.a-cstr-call-is-refused-outside-the-library-tiers.maxon:4:8: '.cstr()' read from outside the library tiers: a String's bytes are taken as a NUL-terminated 'cstring' only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — pass the String itself
```

<!-- test: a-cstr-call-compiles-in-the-library-tier -->
<!-- tier: stdlib -->
In the library tier the pointer is taken, and `String.fromCString` reads it back.
```maxon
function main() returns ExitCode
	let s = "hello {40 + 2}"
	let back = String.fromCString(s.cstr())
	print("{back}\n")
	return 0
end 'main'
```
```stdout
hello 42
```
```exitcode
0
```

<!-- test: error.a-managed-memory-type-is-refused-outside-the-library-tiers -->
Naming the buffer type in a declaration is refused at the type, before any value of it exists.
```maxon
typealias Integer = int(i64.min to i64.max)

function bufferLength(m __ManagedMemory with Byte) returns Integer
	return m.length()
end 'bufferLength'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3185: <fragment>:4:25: '__ManagedMemory' named outside the library tiers: the raw buffer type is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use 'Array'
```

<!-- test: a-managed-memory-type-compiles-in-the-library-tier -->
<!-- tier: stdlib -->
The same program in the library tier, with the element type the buffer type takes.
```maxon
typealias Integer = int(i64.min to i64.max)

function bufferLength(m __ManagedMemory with Byte) returns Integer
	return m.length()
end 'bufferLength'

function main() returns ExitCode
	let bytes = "abcd".toByteArray()
	print("{bufferLength(bytes.managed)}\n")
	return 0
end 'main'
```
```stdout
4
```
```exitcode
0
```

<!-- test: error.a-managed-memory-static-is-refused-outside-the-library-tiers -->
A static called on the raw buffer type is refused at the type it is called on, in the type's form.
```maxon
function main() returns ExitCode
	var buffer = try __ManagedMemory.create(16, 1) otherwise return 1
	print("{buffer.length()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3185: <fragment>:3:19: '__ManagedMemory' named outside the library tiers: the raw buffer type is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use 'Array'
```

<!-- test: a-managed-memory-static-compiles-in-the-library-tier -->
<!-- tier: stdlib -->
The same program in the library tier, with the element type the buffer type takes.
```maxon
typealias Buffer = __ManagedMemory with Byte

function main() returns ExitCode
	let buffer = try Buffer.create(16, 1) otherwise return 1
	print("{buffer.length()}\n")
	return 0
end 'main'
```
```stdout
0
```
```exitcode
0
```

<!-- test: error.a-cstring-type-is-refused-outside-the-library-tiers -->
The `cstring` type is refused the same way.
```maxon
typealias Integer = int(i64.min to i64.max)

function lengthOf(c cstring) returns Integer
	return String.fromCString(c).byteLength()
end 'lengthOf'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3185: specs/library-tier-surface/error.a-cstring-type-is-refused-outside-the-library-tiers.maxon:4:21: 'cstring' named outside the library tiers: the NUL-terminated pointer type is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use 'String'
```

<!-- test: a-cstring-type-compiles-in-the-library-tier -->
<!-- tier: stdlib -->
The same program in the library tier.
```maxon
typealias Integer = int(i64.min to i64.max)

function lengthOf(c cstring) returns Integer
	return String.fromCString(c).byteLength()
end 'lengthOf'

function main() returns ExitCode
	let s = "abc"
	print("{lengthOf(s.cstr())}\n")
	return 0
end 'main'
```
```stdout
3
```
```exitcode
0
```

<!-- test: error.a-user-call-to-string-from-cstring-is-refused -->
`String.fromCString` takes a `cstring`, which only the library tiers can produce, so it is declared
unexported: for a program `String` has no such static (E2073), whatever it passes.
```maxon
function main() returns ExitCode
	let back = String.fromCString(0)
	print("{back}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2073: specs/library-tier-surface/error.a-user-call-to-string-from-cstring-is-refused.maxon:3:20: 'String' has no static method named 'fromCString' — the compiler owns that type name, so a static of its own can only come from the module that declares it or from an `extension` of it, and no declaration of that name exists
```

<!-- test: error.the-cursor-type-is-refused-outside-the-library-tiers -->
`__ManagedMemoryCursor` is the raw buffer's cursor, which reads a slot without the `for` loop's count of
its source. Naming it is refused at the type.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntCursor = __ManagedMemoryCursor with Integer

typealias IntArray = Array with Integer

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3185: specs/library-tier-surface/error.the-cursor-type-is-refused-outside-the-library-tiers.maxon:4:23: '__ManagedMemoryCursor' named outside the library tiers: the raw buffer cursor type is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — walk an 'Array' with 'for'
```

<!-- test: the-cursor-type-compiles-in-the-library-tier -->
<!-- tier: stdlib -->
The same program in the library tier.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntCursor = __ManagedMemoryCursor with Integer

typealias IntArray = Array with Integer

function firstOf(c IntCursor) returns Integer
	return c.current()
end 'firstOf'

function main() returns ExitCode
	var xs = IntArray.create(0)
	xs.push(7)
	let c = try xs.managed.createCursor() otherwise return 1
	print("{firstOf(c)}\n")
	return 0
end 'main'
```
```stdout
7
```
```exitcode
0
```

<!-- test: error.a-cursor-member-is-refused-outside-the-library-tiers -->
A method called on a raw cursor is a door of its own. Here it is the first door in the file: the call
sits in `main`, above the function that hands the cursor out and the alias that names its type.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function main() returns ExitCode
	var xs = IntArray.create(0)
	xs.push(7)
	let c = cursorOf(xs)
	print("{c.current()}\n")
	return 0
end 'main'

function cursorOf(xs IntArray) returns IntCursor
	return try xs.managed.createCursor() otherwise panic("empty")
end 'cursorOf'

typealias IntCursor = __ManagedMemoryCursor with Integer
```
```maxoncstderr
error E3185: specs/library-tier-surface/error.a-cursor-member-is-refused-outside-the-library-tiers.maxon:10:12: '.current()' read from outside the library tiers: a raw '__ManagedMemoryCursor' is reachable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — walk an 'Array' with 'for'
error E3185: specs/library-tier-surface/error.a-cursor-member-is-refused-outside-the-library-tiers.maxon:15:16: '.managed' read from outside the library tiers: a value's raw '__ManagedMemory' buffer is reachable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use the 'Array' methods
error E3185: specs/library-tier-surface/error.a-cursor-member-is-refused-outside-the-library-tiers.maxon:18:23: '__ManagedMemoryCursor' named outside the library tiers: the raw buffer cursor type is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — walk an 'Array' with 'for'
```

<!-- test: a-cursor-member-compiles-in-the-library-tier -->
<!-- tier: stdlib -->
The same program in the library tier.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function main() returns ExitCode
	var xs = IntArray.create(0)
	xs.push(7)
	let c = cursorOf(xs)
	print("{c.current()}\n")
	return 0
end 'main'

function cursorOf(xs IntArray) returns IntCursor
	return try xs.managed.createCursor() otherwise panic("empty")
end 'cursorOf'

typealias IntCursor = __ManagedMemoryCursor with Integer
```
```stdout
7
```
```exitcode
0
```

<!-- test: error.a-buffer-member-is-refused-outside-the-library-tiers -->
A method called on a raw buffer is refused at the method, however the program came to hold the buffer.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function main() returns ExitCode
	var xs = IntArray.create(0)
	xs.push(7)
	xs.push(8)
	let m = bufferOf(xs)
	print("{m.length()}\n")
	return 0
end 'main'

function bufferOf(xs IntArray) returns IntBuffer
	return xs.managed
end 'bufferOf'

typealias IntBuffer = __ManagedMemory with Integer
```
```maxoncstderr
error E3185: specs/library-tier-surface/error.a-buffer-member-is-refused-outside-the-library-tiers.maxon:11:12: '.length()' read from outside the library tiers: a raw '__ManagedMemory' buffer is reachable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use the 'Array' methods
error E3185: specs/library-tier-surface/error.a-buffer-member-is-refused-outside-the-library-tiers.maxon:16:12: '.managed' read from outside the library tiers: a value's raw '__ManagedMemory' buffer is reachable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use the 'Array' methods
error E3185: specs/library-tier-surface/error.a-buffer-member-is-refused-outside-the-library-tiers.maxon:19:23: '__ManagedMemory' named outside the library tiers: the raw buffer type is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use 'Array'
```

<!-- test: a-buffer-member-compiles-in-the-library-tier -->
<!-- tier: stdlib -->
The same program in the library tier.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function main() returns ExitCode
	var xs = IntArray.create(0)
	xs.push(7)
	xs.push(8)
	let m = bufferOf(xs)
	print("{m.length()}\n")
	return 0
end 'main'

function bufferOf(xs IntArray) returns IntBuffer
	return xs.clone().managed
end 'bufferOf'

typealias IntBuffer = __ManagedMemory with Integer
```
```stdout
2
```
```exitcode
0
```

<!-- test: error.an-async-builtins-call-is-refused-outside-the-library-tiers -->
`async` is a second call door, and it asks the same question at the member it names.
```maxon
function main() returns ExitCode
	let p = async __Builtins.currentProcessId()
	print("{(await p) > 0}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3185: <fragment>:3:27: call to '__Builtins.currentProcessId' from outside the library tiers: '__Builtins' names a raw runtime intrinsic, callable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use 'Process.id()'
```

<!-- test: an-async-builtins-call-in-the-library-tier-runs-in-its-coroutine -->
<!-- tier: stdlib -->
In the library tier the door lets the call through, and the coroutine makes the call, in which the
intrinsic is lowered in place as in any other.
```maxon
function main() returns ExitCode
	let p = async __Builtins.currentProcessId()
	print("{(await p) > 0}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true
```

<!-- test: error.a-bare-managed-in-a-user-array-extension-is-refused -->
Inside an `extension Array`, `managed` names the receiver's buffer field without a `self.`; it is the same
door as `.managed`.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

extension Array
	function rawLength() returns Count
		return managed.length()
	end 'rawLength'
end 'Array'

function main() returns ExitCode
	var xs = IntArray.create(0)
	xs.push(7)
	xs.push(8)
	print("{xs.rawLength()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3185: specs/library-tier-surface/error.a-bare-managed-in-a-user-array-extension-is-refused.maxon:8:10: '.managed' read from outside the library tiers: a value's raw '__ManagedMemory' buffer is reachable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use the 'Array' methods
```

<!-- test: a-bare-managed-in-an-array-extension-compiles-in-the-library-tier -->
<!-- tier: stdlib -->
The same program in the library tier, where the receiver's buffer may be read.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

extension Array
	function rawLength() returns Count
		return managed.length()
	end 'rawLength'
end 'Array'

function main() returns ExitCode
	var xs = IntArray.create(0)
	xs.push(7)
	xs.push(8)
	print("{xs.rawLength()}\n")
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: error.the-first-raw-door-in-source-order-is-the-one-reported -->
A body reports its first raw door, and the file's other doors follow in source order. The `__Builtins` call in
`main` comes first and is the one named for that body; the `__ManagedMemory` read inside `main` is not
reported, because the body is abandoned at its first door, and the signature of `lengthOf` is reported
beside it.
```maxon
typealias Integer = int(i64.min to i64.max)

function main() returns ExitCode
	let pid = __Builtins.currentProcessId()
	print("{pid > 0} {lengthOf("abcd".toByteArray().managed)}\n")
	return 0
end 'main'

function lengthOf(m __ManagedMemory with Byte) returns Integer
	return m.length()
end 'lengthOf'
```
```maxoncstderr
error E3185: <fragment>:5:23: call to '__Builtins.currentProcessId' from outside the library tiers: '__Builtins' names a raw runtime intrinsic, callable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use 'Process.id()'
error E3185: <fragment>:10:21: '__ManagedMemory' named outside the library tiers: the raw buffer type is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use 'Array'
```

<!-- test: several-raw-doors-compile-in-the-library-tier -->
<!-- tier: stdlib -->
The same program in the library tier.
```maxon
typealias Integer = int(i64.min to i64.max)

function main() returns ExitCode
	let pid = __Builtins.currentProcessId()
	print("{pid > 0} {lengthOf("abcd".toByteArray().managed)}\n")
	return 0
end 'main'

function lengthOf(m __ManagedMemory with Byte) returns Integer
	return m.length()
end 'lengthOf'
```
```stdout
true 4
```
```exitcode
0
```

<!-- test: error.a-managed-directory-static-is-refused-outside-the-library-tiers -->
`__ManagedDirectory`, `__ManagedFile` and `__ManagedSocket` are the runtime's OS handles, and their
statics hand out raw `__ManagedMemory` buffers. Calling one is refused at the type it is called on, with
the public API that replaces it.
```maxon
function main() returns ExitCode
	let cwd = try __ManagedDirectory.currentPath() otherwise return 1
	print("{cwd.length() > 0}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3185: specs/library-tier-surface/error.a-managed-directory-static-is-refused-outside-the-library-tiers.maxon:3:16: '__ManagedDirectory' named outside the library tiers: the raw OS directory type is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use 'Directory' or 'FilePath'
```

<!-- test: a-managed-directory-static-compiles-in-the-library-tier -->
<!-- tier: stdlib -->
The library tier calls the one static the library declares of the raw OS directory type, `resolve`, which throws for a path
that names nothing.
```maxon
function main() returns ExitCode
	let physical = try __ManagedDirectory.resolve(b"no-such-directory-for-this-case".managed) otherwise (e) 'missing'
		print("missing\n")
		return 0
	end 'missing'
	print("{physical.length()}\n")
	return 0
end 'main'
```
```stdout
missing
```
```exitcode
0
```

<!-- test: error.a-managed-directory-static-that-the-library-does-not-declare-is-undefined-in-the-library-tier -->
<!-- tier: stdlib -->
The same program as the refusal above, in the library tier: `currentPath` is not a static of the type there.
```maxon
function main() returns ExitCode
	let cwd = try __ManagedDirectory.currentPath() otherwise return 1
	print("{cwd.length() > 0}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:35: call to undefined function '__ManagedDirectory.currentPath': the '__' prefix names a compiler intrinsic, and no intrinsic of that name exists
```

<!-- test: error.the-managed-directory-type-is-refused-outside-the-library-tiers -->
Naming the handle type in a signature is refused at the type.
```maxon
function nameLength(d __ManagedDirectory) returns Count
	return d.filename().length()
end 'nameLength'

function main() returns ExitCode
	print("declared\n")
	return 0
end 'main'
```
```maxoncstderr
error E3185: specs/library-tier-surface/error.the-managed-directory-type-is-refused-outside-the-library-tiers.maxon:2:23: '__ManagedDirectory' named outside the library tiers: the raw OS directory type is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use 'Directory' or 'FilePath'
```

<!-- test: the-managed-directory-type-compiles-in-the-library-tier -->
<!-- tier: stdlib -->
The library tier names the handle type in a signature.
```maxon
public function nameLength(d __ManagedDirectory) returns Count
	return 0
end 'nameLength'

function main() returns ExitCode
	print("declared\n")
	return 0
end 'main'
```
```stdout
declared
```
```exitcode
0
```

<!-- test: error.a-managed-directory-method-that-the-library-does-not-declare-is-undefined-in-the-library-tier -->
<!-- tier: stdlib -->
The same program as the refusal above, in the library tier: `filename` is not a method of the type there.
```maxon
public function nameLength(d __ManagedDirectory) returns Count
	return d.filename().length()
end 'nameLength'

function main() returns ExitCode
	print("declared\n")
	return 0
end 'main'
```
```maxoncstderr
error E4006: <fragment>:3:11: Type '__ManagedDirectory' has no method named 'filename'
```

<!-- test: error.a-managed-file-static-is-refused-outside-the-library-tiers -->
```maxon
function main() returns ExitCode
	let opened = try __ManagedFile.openRead(b"no-such-file-for-this-case.bin".managed) otherwise (e) 'missing'
		print("missing\n")
		return 0
	end 'missing'
	try opened.close() otherwise ignore
	print("opened\n")
	return 0
end 'main'
```
```maxoncstderr
error E3185: <fragment>:3:19: '__ManagedFile' named outside the library tiers: the raw OS file handle type is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use 'File'
```

<!-- test: a-managed-file-static-compiles-in-the-library-tier -->
<!-- tier: stdlib -->
The same program in the library tier.
```maxon
function main() returns ExitCode
	let opened = try __ManagedFile.openRead(b"no-such-file-for-this-case.bin".managed) otherwise (e) 'missing'
		print("missing\n")
		return 0
	end 'missing'
	try opened.close() otherwise ignore
	print("opened\n")
	return 0
end 'main'
```
```stdout
missing
```
```exitcode
0
```

<!-- test: error.the-managed-file-type-is-refused-outside-the-library-tiers -->
A field of the handle type is refused at the field's type, the first door in the file, and the handle's error at
each `throws` clause that writes it.
```maxon
type Reader
	let file as __ManagedFile

	static function open(path ByteArray) returns Self throws __ManagedFileError
		return Self{file: try __ManagedFile.openRead(path.managed)}
	end 'open'

	function close(destructs self) throws __ManagedFileError
		try self.file.close()
	end 'close'
end 'Reader'

function opens(path ByteArray) returns bool
	let reader = try Reader.open(path) otherwise return false
	try reader.close() otherwise return false
	return true
end 'opens'

function main() returns ExitCode
	print("{opens(b"no-such-file-for-this-case.bin")}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3185: <fragment>:3:14: '__ManagedFile' named outside the library tiers: the raw OS file handle type is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use 'File'
error E3185: <fragment>:5:59: '__ManagedFileError' named outside the library tiers: a name that starts with '__' is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — it has no public replacement
error E3185: <fragment>:9:40: '__ManagedFileError' named outside the library tiers: a name that starts with '__' is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — it has no public replacement
```

<!-- test: the-managed-file-type-compiles-in-the-library-tier -->
<!-- tier: stdlib -->
The same program in the library tier.
```maxon
type Reader
	let file as __ManagedFile

	static function open(path ByteArray) returns Self throws __ManagedFileError
		return Self{file: try __ManagedFile.openRead(path.managed)}
	end 'open'

	function close(destructs self) throws __ManagedFileError
		try self.file.close()
	end 'close'
end 'Reader'

function opens(path ByteArray) returns bool
	let reader = try Reader.open(path) otherwise return false
	try reader.close() otherwise return false
	return true
end 'opens'

function main() returns ExitCode
	print("{opens(b"no-such-file-for-this-case.bin")}\n")
	return 0
end 'main'
```
```stdout
false
```
```exitcode
0
```

<!-- test: error.a-managed-socket-static-is-refused-outside-the-library-tiers -->
```maxon
function main() returns ExitCode
	let listener = try __ManagedSocket.bindListener(b"127.0.0.1".managed, port: 0) otherwise return 1
	let port = try listener.boundPort() otherwise 'closedExit1'
		try listener.close() otherwise ignore
		return 2
	end 'closedExit1'
	print("{port > 0}\n")
	try listener.close() otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3185: specs/library-tier-surface/error.a-managed-socket-static-is-refused-outside-the-library-tiers.maxon:3:21: '__ManagedSocket' named outside the library tiers: the raw OS socket type is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use 'TcpClient' or 'TcpListener'
```

<!-- test: a-managed-socket-static-compiles-in-the-library-tier -->
<!-- tier: stdlib -->
The same program in the library tier: it binds a listener on a port the kernel picks.
```maxon
function main() returns ExitCode
	let listener = try __ManagedSocket.bindListener(b"127.0.0.1".managed, port: 0) otherwise return 1
	let port = try listener.boundPort() otherwise 'listenerEnded'
		try listener.close() otherwise ignore
		return 2
	end 'listenerEnded'
	print("{port > 0}\n")
	try listener.close() otherwise ignore
	return 0
end 'main'
```
```stdout
true
```
```exitcode
0
```

<!-- test: error.the-managed-socket-type-is-refused-outside-the-library-tiers -->
```maxon
function isLate(s __ManagedSocket) returns bool
	return s.timedOut()
end 'isLate'

function main() returns ExitCode
	print("declared\n")
	return 0
end 'main'
```
```maxoncstderr
error E3185: specs/library-tier-surface/error.the-managed-socket-type-is-refused-outside-the-library-tiers.maxon:2:19: '__ManagedSocket' named outside the library tiers: the raw OS socket type is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use 'TcpClient' or 'TcpListener'
```

<!-- test: the-managed-socket-type-compiles-in-the-library-tier -->
<!-- tier: stdlib -->
The same program in the library tier.
```maxon
public function isLate(s __ManagedSocket) returns bool
	return s.timedOut()
end 'isLate'

function main() returns ExitCode
	print("declared\n")
	return 0
end 'main'
```
```stdout
declared
```
```exitcode
0
```

<!-- test: error.a-self-managed-read-in-an-array-extension-is-refused-at-the-field -->
An `extension Array` in a program file is not the standard library: `self.managed` is the raw buffer, and the refusal
lands on the field itself, not on a later member.

```maxon
extension Array
	function probe() returns bool
		let m = self.managed
		return m.length() > 0
	end 'probe'
end 'Array'

function main() returns ExitCode
	let bytes = b"hello".clone()
	return 1 if bytes.probe() else 0
end 'main'
```
```maxoncstderr
error E3185: <fragment>:4:16: '.managed' read from outside the library tiers: a value's raw '__ManagedMemory' buffer is reachable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use the 'Array' methods
```

<!-- test: a-self-managed-read-in-an-array-extension-compiles-in-the-library-tier -->
<!-- tier: stdlib -->
The same read in the library tier, used in place: the buffer is not kept in a binding there.

```maxon
extension Array
	function probe() returns bool
		return self.managed.length() > 0
	end 'probe'
end 'Array'

function main() returns ExitCode
	let bytes = b"hello".clone()
	return 1 if bytes.probe() else 0
end 'main'
```
```exitcode
1
```

<!-- test: error.a-self-managed-read-bound-in-an-array-extension-is-refused-in-the-library-tier -->
<!-- tier: stdlib -->
The same program as the refusal outside the library tiers, with its binding: the buffer is the array seen as one, so a name
cannot take it from the borrowed receiver. The refused move leaves the local with nothing to drop.
```maxon
extension Array
	function probe() returns bool
		let m = self.managed
		return m.length() > 0
	end 'probe'
end 'Array'

function main() returns ExitCode
	let bytes = b"hello".clone()
	return 1 if bytes.probe() else 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:4:11: 'self' is borrowed, not owned, so it cannot be moved into variable 'm'; use 'self.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-self-managed-call-in-an-array-extension-is-refused-at-the-field -->
A member call on `self.managed` is refused at `managed`, the first raw door in source order, and not at the member.

```maxon
extension Array
	function rawLength() returns Count
		return self.managed.count()
	end 'rawLength'
end 'Array'

function main() returns ExitCode
	let bytes = b"hello".clone()
	return try bytes.rawLength() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3185: <fragment>:4:15: '.managed' read from outside the library tiers: a value's raw '__ManagedMemory' buffer is reachable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use the 'Array' methods
```

<!-- test: error.a-bare-managed-read-in-an-array-extension-is-refused-at-the-field -->
The bare spelling of the same field.


```maxon
extension Array
	function rawLength() returns Count
		let m = managed
		return m.count()
	end 'rawLength'
end 'Array'

function main() returns ExitCode
	let bytes = b"hello".clone()
	return try bytes.rawLength() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3185: specs/library-tier-surface/error.a-bare-managed-read-in-an-array-extension-is-refused-at-the-field.maxon:4:11: '.managed' read from outside the library tiers: a value's raw '__ManagedMemory' buffer is reachable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use the 'Array' methods
```

<!-- test: error.a-self-managed-read-in-a-string-extension-names-no-field -->
A `String` has no raw buffer field to read, so `self.managed` names no field.


```maxon
extension String
	function probe() returns bool
		let m = self.managed
		return m.length() > 0
	end 'probe'
end 'String'

function main() returns ExitCode
	let s = "hello"
	return 1 if s.probe() else 0
end 'main'
```
```maxoncstderr
error E3018: <fragment>:4:16: type 'String' has no field named 'managed'
```

<!-- test: an-array-extension-that-uses-only-the-public-methods-compiles -->
The twin that needs no raw surface: an extension that reads through `get`.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

extension Array
	function second() returns Element throws ArrayError where Element implements Copyable
		return try self.get(1).clone()
	end 'second'
end 'Array'

function main() returns ExitCode
	var items = IntArray.create(0)
	items.push(3)
	items.push(9)
	let value = try items.second() otherwise return 1
	return try value as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
9
```

<!-- test: error.a-managed-pages-static-is-refused-outside-the-library-tiers -->
```maxon
function main() returns ExitCode
	let pages = __ManagedPages.reserve(0x1000)
	print("{pages.base() != 0}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3185: <fragment>:3:14: '__ManagedPages' named outside the library tiers: the raw page-reservation handle type is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — it has no public replacement
```

<!-- test: a-managed-pages-static-compiles-in-the-library-tier -->
<!-- tier: stdlib -->
The same program in the library tier.
```maxon
function main() returns ExitCode
	let pages = __ManagedPages.reserve(0x1000)
	print("{pages.base() != 0}\n")
	return 0
end 'main'
```
```stdout
true
```
```exitcode
0
```

<!-- test: error.the-managed-pages-type-is-refused-outside-the-library-tiers -->
```maxon
function isHeld(pages __ManagedPages) returns bool
	return pages.base() != 0
end 'isHeld'

function main() returns ExitCode
	print("declared\n")
	return 0
end 'main'
```
```maxoncstderr
error E3185: <fragment>:2:23: '__ManagedPages' named outside the library tiers: the raw page-reservation handle type is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — it has no public replacement
```

<!-- test: the-managed-pages-type-compiles-in-the-library-tier -->
<!-- tier: stdlib -->
The same program in the library tier.
```maxon
public function isHeld(pages __ManagedPages) returns bool
	return pages.base() != 0
end 'isHeld'

function main() returns ExitCode
	print("declared\n")
	return 0
end 'main'
```
```stdout
declared
```
```exitcode
0
```

<!-- test: error.a-managed-handle-static-is-refused-outside-the-library-tiers -->
```maxon
function main() returns ExitCode
	let held = __ManagedHandle.adopting(0)
	print("{held.handle() == 0}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3185: <fragment>:3:13: '__ManagedHandle' named outside the library tiers: the raw OS handle type is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — it has no public replacement
```

<!-- test: error.the-managed-handle-type-is-refused-outside-the-library-tiers -->
```maxon
function isHeld(timer __ManagedHandle) returns bool
	return timer.handle() != 0
end 'isHeld'

function main() returns ExitCode
	print("declared\n")
	return 0
end 'main'
```
```maxoncstderr
error E3185: <fragment>:2:23: '__ManagedHandle' named outside the library tiers: the raw OS handle type is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — it has no public replacement
```

<!-- test: the-managed-handle-type-compiles-in-the-library-tier -->
<!-- tier: stdlib -->
The same program in the library tier.
```maxon
public function isHeld(timer __ManagedHandle) returns bool
	return timer.handle() != 0
end 'isHeld'

function main() returns ExitCode
	print("declared\n")
	return 0
end 'main'
```
```stdout
declared
```
```exitcode
0
```

<!-- test: a-managed-handle-static-compiles-in-the-library-tier -->
<!-- tier: stdlib -->
The same program in the library tier.
```maxon
function main() returns ExitCode
	let held = __ManagedHandle.adopting(0)
	print("{held.handle() == 0}\n")
	return 0
end 'main'
```
```stdout
true
```
```exitcode
0
```

<!-- test: error.a-static-call-of-a-library-type-with-no-row-is-refused -->
A name that starts with `__` is the library's and the compiler's own, whether or not the raw surface names it: a
program that calls a static function of such a type is refused at the type.
```maxon
function main() returns ExitCode
	print("{__SpecCopy.isName("x")}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3185: <fragment>:3:10: '__SpecCopy' named outside the library tiers: a name that starts with '__' is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — it has no public replacement
```

<!-- test: a-static-call-of-a-library-type-with-no-row-compiles-in-the-library-tier -->
<!-- tier: stdlib -->
The same program in the library tier.
```maxon
function main() returns ExitCode
	print("{__SpecCopy.isName("x")}\n")
	return 0
end 'main'
```
```stdout
false
```
```exitcode
0
```

<!-- test: error.a-case-of-a-builtin-error-is-refused -->
A case named on such a type is refused at the type.
```maxon
function main() returns ExitCode
	let held = __HeldDirectoryError.busy
	print("{held.name}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3185: <fragment>:3:13: '__HeldDirectoryError' named outside the library tiers: a name that starts with '__' is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — it has no public replacement
```

<!-- test: a-case-of-a-builtin-error-compiles-in-the-library-tier -->
<!-- tier: stdlib -->
The same program in the library tier.
```maxon
function main() returns ExitCode
	let held = __HeldDirectoryError.busy
	print("{held.name}\n")
	return 0
end 'main'
```
```stdout
busy
```
```exitcode
0
```

<!-- test: error.a-library-type-with-no-row-is-refused-in-every-type-position -->
Each place that writes the type is refused, by its bare name or through its module: a type argument, a field and a parameter.
```maxon
typealias Copies = Array with __SpecCopy
typealias Saved = Array with stdlib.__SavedState

union Held
	changes(kept __SpecChanges)
	nothing
end 'Held'

function main() returns ExitCode
	var copies = Copies.create(0)
	var saved = Saved.create(0)
	let held = Held.nothing
	match held 'h'
		changes(kept) then print("{kept.added.count()}\n")
		nothing then print("{copies.count() + saved.count()}\n")
	end 'h'
	return 0
end 'main'
```
```maxoncstderr
error E3185: <fragment>:2:31: '__SpecCopy' named outside the library tiers: a name that starts with '__' is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — it has no public replacement
error E3185: <fragment>:3:30: '__SavedState' named outside the library tiers: a name that starts with '__' is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — it has no public replacement
error E3185: <fragment>:6:15: '__SpecChanges' named outside the library tiers: a name that starts with '__' is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — it has no public replacement
```

<!-- test: a-library-type-with-no-row-is-written-in-every-type-position-in-the-library-tier -->
<!-- tier: stdlib -->
The same program in the library tier.
```maxon
typealias Copies = Array with __SpecCopy
typealias Saved = Array with stdlib.__SavedState

union Held
	changes(kept __SpecChanges)
	nothing
end 'Held'

function main() returns ExitCode
	var copies = Copies.create(0)
	var saved = Saved.create(0)
	let held = Held.nothing
	match held 'h'
		changes(kept) then print("{kept.added.count()}\n")
		nothing then print("{copies.count() + saved.count()}\n")
	end 'h'
	return 0
end 'main'
```
```stdout
0
```
```exitcode
0
```

<!-- test: error.an-extension-of-a-library-type-is-refused -->
An extension names the type it extends.
```maxon
extension __SpecCopy
	public function shout()
		print("x\n")
	end 'shout'
end '__SpecCopy'

function main() returns ExitCode
	print("extended\n")
	return 0
end 'main'
```
```maxoncstderr
error E3185: <fragment>:2:11: '__SpecCopy' named outside the library tiers: a name that starts with '__' is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — it has no public replacement
```

<!-- test: error.a-throws-clause-that-names-a-reserved-error-is-refused -->
A `throws` clause names the error.
```maxon
function holds() throws __HeldDirectoryError
	print("held\n")
end 'holds'

function main() returns ExitCode
	try holds() otherwise return 1
	return 0
end 'main'
```
```maxoncstderr
error E3185: <fragment>:2:25: '__HeldDirectoryError' named outside the library tiers: a name that starts with '__' is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — it has no public replacement
```

<!-- test: error.every-reserved-name-the-library-declares-is-refused -->
The rule is the prefix, for whatever the library declares with it: an interface, a constant, a function, called or
taken as a value, and a member whose own name has it, on a type a program does name. Each use is refused.
```maxon
// --- stdlib-overlay: core/StringHash.maxon
public interface __Marked
	function mark() returns String
end '__Marked'

public let __limit = 3

public function __helper() returns Count
	return 1
end '__helper'

public union __OverlayFault implements Error
	jammed
end '__OverlayFault'

public type OverlayVault
	public static let __depth = 4

	public var __seen as Count

	public static function __open() returns OverlayVault
		return OverlayVault{__seen: 7}
	end '__open'

	public function __peek() returns Count
		return __seen
	end '__peek'

	public static function make() returns OverlayVault
		return OverlayVault.__open()
	end 'make'

	public function jams() throws __OverlayFault
		throw __OverlayFault.jammed
	end 'jams'
end 'OverlayVault'
// --- file: main.maxon
type Stamp implements __Marked
	var number as Count

	static function make() returns Stamp
		return Stamp{number: 0}
	end 'make'

	function mark() returns String
		return "stamped"
	end 'mark'
end 'Stamp'

function main() returns ExitCode
	let vault = OverlayVault.make()
	let step = __helper
	print("{__helper()} {step()} {__limit} {OverlayVault.__depth}\n")
	print("{vault.__seen} {vault.__peek()} {OverlayVault.__open().__seen}\n")
	print("{Stamp.make().mark()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3185: <fragment>:39:23: '__Marked' named outside the library tiers: a name that starts with '__' is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — it has no public replacement
error E3185: <fragment>:53:13: '__helper' named outside the library tiers: a name that starts with '__' is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — it has no public replacement
error E3185: <fragment>:54:10: '__helper' named outside the library tiers: a name that starts with '__' is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — it has no public replacement
error E3185: <fragment>:54:32: '__limit' named outside the library tiers: a name that starts with '__' is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — it has no public replacement
error E3185: <fragment>:54:55: '__depth' named outside the library tiers: a name that starts with '__' is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — it has no public replacement
error E3185: <fragment>:55:16: '__seen' named outside the library tiers: a name that starts with '__' is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — it has no public replacement
error E3185: <fragment>:55:31: '__peek' named outside the library tiers: a name that starts with '__' is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — it has no public replacement
error E3185: <fragment>:55:55: '__open' named outside the library tiers: a name that starts with '__' is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — it has no public replacement
error E3185: <fragment>:55:64: '__seen' named outside the library tiers: a name that starts with '__' is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — it has no public replacement
```

<!-- test: every-reserved-name-the-library-declares-is-named-in-the-library-tier -->
<!-- tier: stdlib -->
The same program in the library tier.
```maxon
// --- stdlib-overlay: core/StringHash.maxon
public interface __Marked
	function mark() returns String
end '__Marked'

public let __limit = 3

public function __helper() returns Count
	return 1
end '__helper'

public union __OverlayFault implements Error
	jammed
end '__OverlayFault'

public type OverlayVault
	public static let __depth = 4

	public var __seen as Count

	public static function __open() returns OverlayVault
		return OverlayVault{__seen: 7}
	end '__open'

	public function __peek() returns Count
		return __seen
	end '__peek'

	public static function make() returns OverlayVault
		return OverlayVault.__open()
	end 'make'

	public function jams() throws __OverlayFault
		throw __OverlayFault.jammed
	end 'jams'
end 'OverlayVault'
// --- file: main.maxon
type Stamp implements __Marked
	var number as Count

	static function make() returns Stamp
		return Stamp{number: 0}
	end 'make'

	function mark() returns String
		return "stamped"
	end 'mark'
end 'Stamp'

function main() returns ExitCode
	let vault = OverlayVault.make()
	let step = __helper
	print("{__helper()} {step()} {__limit} {OverlayVault.__depth}\n")
	print("{vault.__seen} {vault.__peek()} {OverlayVault.__open().__seen}\n")
	print("{Stamp.make().mark()}\n")
	return 0
end 'main'
```
```stdout
1 1 3 4
7 7 7
stamped
```
```exitcode
0
```

<!-- test: an-error-of-a-reserved-type-is-caught-and-matched-without-naming-it -->
A value whose type has a reserved name is the program's to use: an error a public function throws is bound and
matched by its cases, none of which writes the type.
```maxon
// --- stdlib-overlay: core/StringHash.maxon
public interface __Marked
	function mark() returns String
end '__Marked'

public let __limit = 3

public function __helper() returns Count
	return 1
end '__helper'

public union __OverlayFault implements Error
	jammed
end '__OverlayFault'

public type OverlayVault
	public static let __depth = 4

	public var __seen as Count

	public static function __open() returns OverlayVault
		return OverlayVault{__seen: 7}
	end '__open'

	public function __peek() returns Count
		return __seen
	end '__peek'

	public static function make() returns OverlayVault
		return OverlayVault.__open()
	end 'make'

	public function jams() throws __OverlayFault
		throw __OverlayFault.jammed
	end 'jams'
end 'OverlayVault'
// --- file: main.maxon
function main() returns ExitCode
	let vault = OverlayVault.make()
	try vault.jams() otherwise (fault) 'jam'
		match fault 'which'
			jammed then print("jammed\n")
		end 'which'
	end 'jam'
	return 0
end 'main'
```
```stdout
jammed
```
```exitcode
0
```

<!-- test: the-reserved-names-given-to-programs-are-written -->
The names the documentation gives to programs have the prefix and are theirs: `__DebugStream`, the error
`__EnumLookupError` of a built-in lookup, which an interface's requirement writes, and the caller's `__file__` and
`__line__`.
```maxon
interface Parsed
	static function fromName(name String) returns Self throws __EnumLookupError
end 'Parsed'

enum Color implements Parsed
	red
	green
end 'Color'

function located(file String = __file__, line SourceLineNumber = __line__) returns bool
	return file.byteLength() > 0 and line > 1
end 'located'

function main() returns ExitCode
	let color = try Color.fromName("green") otherwise panic("no green")
	print("{color.name} {located()} {__DebugStream.enabled()}\n")
	return 0
end 'main'
```
```stdout
green true false
```
```exitcode
0
```
