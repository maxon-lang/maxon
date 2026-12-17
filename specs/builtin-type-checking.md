---
feature: builtin-type-checking
status: experimental
keywords: [builtin, type-checking, __ManagedFile, __ManagedMemory, __ManagedDirectory, __ManagedSocket]
category: type-system
---

# Builtin Type Checking

## Documentation

### Overview

Compiler builtin methods on `__ManagedFile`, `__ManagedSocket`, `__ManagedDirectory`, `__ManagedMemory`, `__ManagedList`, and `__ManagedListNode` validate argument types at compile time, just like regular function calls.

The same type-checking applies to `__Builtins.*` runtime intrinsics: every
parameter is declared with a concrete type (`i64`, `cstring`,
`__ManagedMemory`), and the parser rejects arguments that don't match. This
catches the class of bug where a `__ManagedMemory` is passed to a runtime
helper that expects a NUL-terminated cstring — without the check, the
runtime would walk past the buffer end when the byte count fills the
allocated capacity.

Every one of these types, their statics, `cstring` and the whole `__Builtins` namespace is library-tier: only a
source file under `stdlib/` or `runtime/` may name them (E3185 anywhere else). A program reaches them
through `File`, `Directory`, `TcpClient` and the other public surfaces, so the cases below compile in the
library tier (`<!-- tier: stdlib -->`).

## Tests

<!-- test: builtin-type-checking.error-managed-file-open-read-int -->
<!-- tier: stdlib -->
```maxon
function main() returns ExitCode
	let result = __ManagedFile.openRead(0)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/builtin-type-checking/builtin-type-checking.error-managed-file-open-read-int.maxon:3:29: argument type mismatch for 'path': expected '__ManagedMemory with Byte', got 'int'
```

<!-- test: builtin-type-checking.error-managed-file-write-int -->
<!-- tier: stdlib -->
```maxon
enum TestFileError implements Error
	openFailed
end 'TestFileError'

type TestFile
	export var file as __ManagedFile

	static function open(path String) returns TestFile throws TestFileError
		let handle = try __ManagedFile.openRead(path.toByteArray().managed) otherwise 'f'
			throw TestFileError.openFailed
		end 'f'
		return TestFile{file: handle}
	end 'open'
end 'TestFile'

function main() returns ExitCode
	let f = try TestFile.open("test.txt") otherwise return 1
	let written = try f.file.write(42) otherwise return 2
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/builtin-type-checking/builtin-type-checking.error-managed-file-write-int.maxon:19:27: argument type mismatch for 'managed': expected '__ManagedMemory with Byte', got 'int'
```

<!-- test: builtin-type-checking.error-managed-directory-open-search-int -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (docs/DIFFERENCES.md: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
```maxon
function main() returns ExitCode
	let result = __ManagedDirectory.openSearch(0)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/builtin-type-checking/builtin-type-checking.error-managed-directory-open-search-int.maxon:3:34: argument type mismatch for 'path': expected '__ManagedMemory', got 'int'
```

<!-- test: builtin-type-checking.error-managed-memory-set-length-string -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (docs/DIFFERENCES.md: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
```maxon
function main() returns ExitCode
	var managed = try __ManagedMemory.create(10, 8) otherwise panic("create failed")
	managed.setLength("hello")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/builtin-type-checking/builtin-type-checking.error-managed-memory-set-length-string.maxon:4:10: argument type mismatch for 'newLength': expected 'int', got 'String'
```

<!-- test: builtin-type-checking.error-managed-memory-append-int -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (docs/DIFFERENCES.md: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
```maxon
function main() returns ExitCode
	var managed = try __ManagedMemory.create(10, 8) otherwise panic("create failed")
	managed.append(42)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/builtin-type-checking/builtin-type-checking.error-managed-memory-append-int.maxon:4:10: argument type mismatch for 'other': expected '__ManagedMemory', got 'int'
```

<!-- test: builtin-type-checking.error-managed-socket-tcp-connect-int -->
<!-- tier: stdlib -->
```maxon
function main() returns ExitCode
	let result = __ManagedSocket.tcpConnect(0, port: 80)
	try result.close() otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/builtin-type-checking/builtin-type-checking.error-managed-socket-tcp-connect-int.maxon:3:31: argument type mismatch for 'host': expected '__ManagedMemory with Byte', got 'int'
```

### `cstring` parameters

`__Builtins.*` entries whose underlying runtime treats a buffer as a
NUL-terminated UTF-8 cstring (it strlens the pointer) declare the parameter
as `cstring`, not `__ManagedMemory`. The distinction matters because
`__ManagedMemory` is sized by its length header — its buffer is not
guaranteed to have a `\0` at `buffer[length]` when the byte count exactly
fills the allocated capacity. Passing a `__ManagedMemory` to a runtime that
strlens the pointer reads past the buffer end into adjacent heap.

Callers convert via `mm.toCString()`, which hands the buffer straight back
only when it can PROVE `buffer[length]` is already `\0` — a record with
spare capacity, or bytes in the immutable image — and copies otherwise,
including for the exactly-full record described above. The type check is
what makes the conversion mandatory at the source level.

⚠ **THE CONVERSION DOES NOT PROBE `buffer[length]` ON A RECORD THAT DOES
NOT OWN IT.** `buffer[length]` is one PAST the content, and the exactly-full
record this very section is about does not own it — nor does a VIEW. The
allocator may have handed that byte to the next request, so a probe would
accept somebody else's zero and an OS call such as `GetFileAttributesW`
would read on past the string's own end.

For a `String` the conversion has a name of its own: `s.cstr()`. It is the
whole of `mm.toCString()` with the buffer already in hand, and it is also the
spelling to reach for: `String` does not export its raw-buffer field, so
`toCString()` cannot be reached through that field.
Code that genuinely needs the bytes as a `__ManagedMemory` asks for
`s.toByteArray().managed`, which hands back an INDEPENDENT view — writing
through it cannot alter the string.

<!-- test: builtin-type-checking.error-subprocess-resolve-on-path-managed -->
<!-- tier: stdlib -->
⚠ **ONE SENTENCE FOR EVERY OPERAND REFUSAL**: one
wording for every `__Builtins.*` operand refusal, naming the callee and the two SOURCE types and anchoring on
the callee.

The TYPE RULE is the whole reason `cstring` is a `ValueTypeTag` rather than a
spelling of `integer`: a `cstring` parameter refuses an `int`, and an `i64` one refuses a `cstring`. Erased,
each door would accept the other's argument — an address made of an arbitrary number handed to a `strlen`.
```maxon
function main() returns ExitCode
	let s = "ls"
	// A `__ManagedMemory` reached through an independent `toByteArray()` view. It is still the wrong
	// TYPE here, which is the point of the test.
	_ = __Builtins.subprocessResolveOnPath(s.toByteArray().managed)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/builtin-type-checking/builtin-type-checking.error-subprocess-resolve-on-path-managed.maxon:6:17: '__Builtins.subprocessResolveOnPath' requires an argument of type cstring, but its argument is __ManagedMemory (the view of ByteArray)
```

<!-- test: builtin-type-checking.error-subprocess-resolve-on-path-int -->
<!-- tier: stdlib -->
The wording divergence is `error-subprocess-resolve-on-path-managed`'s, above.
```maxon
function main() returns ExitCode
	_ = __Builtins.subprocessResolveOnPath(42)
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:3:17: '__Builtins.subprocessResolveOnPath' requires an argument of type cstring, but its argument is int
```

<!-- test: builtin-type-checking.error-subprocess-get-pid-cstring -->
<!-- tier: stdlib -->
The wording divergence is `error-subprocess-resolve-on-path-managed`'s, above.
```maxon
function main() returns ExitCode
	let s = "abc"
	let cs = s.cstr()
	_ = __Builtins.subprocessGetPid(cs)
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:5:17: '__Builtins.subprocessGetPid' requires an argument of type FullRangeInt, but its argument is cstring
```

<!-- test: builtin-type-checking.subprocess-resolve-on-path-cstring -->
<!-- tier: stdlib -->
```maxon
function main() returns ExitCode
	// Routing the path through `String.cstr()` satisfies the cstring type
	// check for `subprocessResolveOnPath`; the call itself may or may not
	// resolve a real binary depending on the host PATH, which is irrelevant
	// to this test.
	let s = "__nonexistent_binary_for_type_check__"
	let result = __Builtins.subprocessResolveOnPath(s.cstr())
	let isNull = __Builtins.managedIsNull(result)
	// Convert isNull (0 or 1) into 0 regardless — the test just verifies the
	// call compiles and runs once `.cstr()` is in the path.
	if isNull == 0 'zero'
		return 0
	end 'zero'
	return 0
end 'main'
```
```exitcode
0
```
