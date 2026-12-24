---
feature: managed-file
status: experimental
keywords: [file, managed, __ManagedFile, linear, handle, readAppending]
category: type-system
---

# __ManagedFile

## Documentation

### Overview

`__ManagedFile` is the owned handle of an open file: a record of the library (`stdlib/system/file/managedFile.maxon`) over
the system's file descriptor or `HANDLE`. Its one destructor is `close`, so a value of it has no copy and no drop: every
path that opens one closes it or moves it on (E3919), and nothing closes a file but the program's own `close()`.

`__ManagedFile` is library-tier, like the `__ManagedMemory` values its path and buffer arguments are: only a
source file under `stdlib/` or `runtime/` may name the type or call its statics (E3185 anywhere else).
`File` is built on it, and a program uses `File`; the cases below that drive it directly compile in the library tier
(`<!-- tier: stdlib -->`, or `<!-- tier: stdlib/system/file -->` where the case names `ByteMemory`, the alias the library
declares beside `__ManagedFile`, since an unmarked declaration is visible to its own module).

### Static Methods

- `__ManagedFile.openRead(managed)` — Opens a file for reading. Throws `__ManagedFileError` on failure (notFound / accessDenied / openFailed).
- `__ManagedFile.openWrite(managed)` — Opens a file for writing (creates or overwrites). Throws `__ManagedFileError` on failure.
- `__ManagedFile.openWriteExecutable(managed)` — As openWrite, with 0755 on Unix. Throws on failure.
- `__ManagedFile.openCreateNew(managed)` — Creates a file and opens it for writing, refusing a path that already exists. Throws `__ManagedFileError` on failure: `alreadyExists` for an existing path.
- `__ManagedFile.openAppend(managed)` — Opens a file for writing at its end, making it where it is not there.

The path is a `__ManagedMemory with Byte`. Whether a file exists, and deleting, renaming and stating one, are `File`'s
(`File.exists`, `File.delete`, `File.rename`, `File.info`): the handle has no statics for them.

### Errors

`__ManagedFileError` has the cases `notFound`, `accessDenied`, `openFailed`, `readFailed`, `writeFailed`,
`sizeFailed`, `deleteFailed`, `statFailed`, `invalidStatBuffer`, `invalidStatIndex`, `closed`,
`alreadyExists` and `busy`. `alreadyExists` is `openCreateNew`'s refusal of an existing path; `busy` is a
file another process holds in a way that blocks the operation.

### Instance Methods

An instance method is called on a variable of type `__ManagedFile`. A read or a write takes the file `mutates`, so the
variable is a `var`:

- `size()` — Returns the file size in bytes. Throws on failure.
- `position()` — Returns where the next read or send starts. Throws on failure.
- `readAppending(managed, most:)` — Reads up to `most` bytes from the file into the buffer after its live length, and grows the length by the bytes read. Returns the bytes read, 0 at the end of the file. Throws `readFailed` if `length + most > capacity` or on I/O error.
- `write(managed)` — Writes the buffer's contents to the file. Returns the bytes written. Throws on failure.
- `close()` — Closes the file handle; it is closed whether or not this throws, and the call is the only thing that closes it.

### Usage Pattern

`__ManagedFile` is used as a field of wrapper types (like `File`'s), which are linear in turn:

```text
type FileWrapper
  export var file as __ManagedFile

  static function open(path String) returns FileWrapper throws FileError
    let result = try __ManagedFile.openRead(path.toByteArray().managed) otherwise throw FileError.notFound
    return FileWrapper{file: result}
  end
end
```

## Tests

<!-- test: managed-file.open-read-nonexistent -->
<!-- tier: stdlib -->
```maxon
function main() returns ExitCode
	let file = try __ManagedFile.openRead("nonexistent_file_xyz_98765.txt".toByteArray().managed) otherwise 'notFound'
		print("not found")
		return 42
	end 'notFound'
	try file.close() otherwise panic("close")
	return 0
end 'main'
```
```exitcode
42
```
```stdout
not found
```

<!-- test: managed-file.write-and-read -->
<!-- tier: stdlib/system/file -->
```maxon
enum TestFileError implements Error
	openFailed
end 'TestFileError'

type TestFile
	export var file as __ManagedFile

	static function openWrite(path __ManagedMemory with Byte) returns TestFile throws TestFileError
		let handle = try __ManagedFile.openWrite(path) otherwise 'fail'
			throw TestFileError.openFailed
		end 'fail'
		return TestFile{file: handle}
	end 'openWrite'

	static function openRead(path __ManagedMemory with Byte) returns TestFile throws TestFileError
		let handle = try __ManagedFile.openRead(path) otherwise 'fail'
			throw TestFileError.openFailed
		end 'fail'
		return TestFile{file: handle}
	end 'openRead'
end 'TestFile'

function main() returns ExitCode
	let path = "test_managed_file_rw.txt"
	// Write a file
	var wf = try TestFile.openWrite(path.toByteArray().managed) otherwise 'writeFail'
		print("write open failed")
		return 1
	end 'writeFail'
	let content = "Hello Managed"
	_ = try wf.file.write(content.toByteArray().managed) otherwise 'wErr'
		try wf.file.close() otherwise panic("close")
		return 3
	end 'wErr'
	try wf.file.close() otherwise panic("close")
	// Read it back
	var rf = try TestFile.openRead(path.toByteArray().managed) otherwise 'readFail'
		print("read open failed")
		return 2
	end 'readFail'
	let size = try rf.file.size() otherwise 'sizeErr'
		try rf.file.close() otherwise panic("close")
		return 8
	end 'sizeErr'
	var buffer = try ByteMemory.create(try size + 1 otherwise panic("out of range"), 1) otherwise 'allocFail'
		try rf.file.close() otherwise panic("close")
		return 5
	end 'allocFail'
	_ = try rf.file.readAppending(buffer, most: size as Count) otherwise 'rErr'
		try rf.file.close() otherwise panic("close")
		return 9
	end 'rErr'
	try rf.file.close() otherwise panic("close")
	let readContent = String.init(buffer)
	print("{readContent}")
	// Clean up
	try File.delete(FilePath from "test_managed_file_rw.txt") otherwise 'delErr'
		return 4
	end 'delErr'
	return 42
end 'main'
```
```exitcode
42
```
```stdout
Hello Managed
```

<!-- test: managed-file.exists -->
<!-- tier: stdlib -->
`File.exists` is false for a path nothing made, true once a handle has made the file, and the file goes with `File.delete`.
```maxon
enum TestFileError implements Error
	openFailed
end 'TestFileError'

type TestFile
	export var file as __ManagedFile

	static function openWrite(path __ManagedMemory with Byte) returns TestFile throws TestFileError
		let handle = try __ManagedFile.openWrite(path) otherwise 'fail'
			throw TestFileError.openFailed
		end 'fail'
		return TestFile{file: handle}
	end 'openWrite'
end 'TestFile'

function createEmptyFile(path String) throws TestFileError
	var f = try TestFile.openWrite(path.toByteArray().managed)
	try f.file.close() otherwise panic("close")
end 'createEmptyFile'

function main() returns ExitCode
	// Non-existent file
	let e1 = File.exists(FilePath from "nonexistent_xyz_managed_12345.txt")
	if e1 'check1'
		return 1
	end 'check1'
	// Create a file, check exists, delete it
	let path = "test_managed_exists.txt"
	try createEmptyFile(path) otherwise 'createFail'
		return 10
	end 'createFail'
	let e2 = File.exists(FilePath from "test_managed_exists.txt")
	if not e2 'check2'
		return 2
	end 'check2'
	try File.delete(FilePath from "test_managed_exists.txt") otherwise 'delErr'
		return 4
	end 'delErr'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: managed-file.delete-nonexistent -->
<!-- tier: stdlib -->
```maxon
function main() returns ExitCode
	try File.delete(FilePath from "nonexistent_delete_xyz.txt") otherwise 'checkFail'
		print("delete failed as expected")
		return 42
	end 'checkFail'
	return 0
end 'main'
```
```exitcode
42
```
```stdout
delete failed as expected
```

<!-- test: managed-file.open-read-not-found-variant -->
<!-- tier: stdlib -->

The errno→variant mapping ensures that opening a path that does not exist
routes to the `notFound` arm (rather than the catch-all `openFailed`).
Backed by `gt->io_error_code` populated by the runtime sync worker
(Win32 ERROR_FILE_NOT_FOUND=2 / POSIX ENOENT=2).

```maxon
function main() returns ExitCode
	var result = 0 as ExitCode
	if let opened = try __ManagedFile.openRead("nonexistent_phaseB_open_xyz.txt".toByteArray().managed) 'opened'
		try opened.close() otherwise ignore
	end 'opened' else (e) 'h'
		match e 'k'
			notFound then result = 42
			default panic("expected notFound")
		end 'k'
	end 'h'
	return result
end 'main'
```
```exitcode
42
```

<!-- test: managed-file.delete-not-found-variant -->
<!-- tier: stdlib -->
```maxon
function main() returns ExitCode
	var result = 0 as ExitCode
	try File.delete(FilePath from "nonexistent_phaseB_delete_xyz.txt") otherwise (e) 'h'
		match e 'k'
			notFound then result = 42
			default panic("expected notFound")
		end 'k'
	end 'h'
	return result
end 'main'
```
```exitcode
42
```

<!-- test: managed-file.stat-not-found-variant -->
<!-- tier: stdlib -->
```maxon
function main() returns ExitCode
	let info = try File.info(FilePath from "nonexistent_phaseB_stat_xyz.txt") otherwise (e) 'h'
		match e 'k'
			notFound then return 42
			default panic("expected notFound")
		end 'k'
	end 'h'
	print("{info.size}")
	return 0
end 'main'
```
```exitcode
42
```

<!-- test: managed-file.error-direct-construction -->
A program outside the library tiers cannot name the type at all, so the construction is refused at the name.
```maxon
function main() returns ExitCode
	let f = __ManagedFile{_handle: 0}
	return 0
end 'main'
```
```maxoncstderr
error E3185: <fragment>:3:10: '__ManagedFile' named outside the library tiers: the raw OS file handle type is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use 'File'
```

<!-- test: managed-file.error-direct-construction-in-the-library-tier -->
<!-- tier: stdlib -->
Library code may name the type, and still cannot build one from a literal: a handle comes only from an
`open*` static.
```maxon
function main() returns ExitCode
	let f = __ManagedFile{_handle: 0}
	return 0
end 'main'
```
```maxoncstderr
error E3072: <fragment>:3:24: '__ManagedFile' is a compiler builtin type and cannot be constructed directly
```

<!-- test: managed-file.unknown-instance-method-is-refused-by-name -->
<!-- tier: stdlib -->
A method the handle does not have is refused by name at the call. The probe is `seek`, the name an author reaching
for a file offset would write: `__ManagedFile` has no such method.

It is a compile-time case on purpose: it needs no file to exist in the runner's working directory.
```maxon
function main() returns ExitCode
	let f = try __ManagedFile.openRead("nonexistent_unknown_method_xyz.txt".toByteArray().managed) otherwise 'nf'
		return 1
	end 'nf'
	let n = f.seek(0)
	return 0
end 'main'
```
```maxoncstderr
error E4006: <fragment>:6:12: Type '__ManagedFile' has no method named 'seek'
```

<!-- test: managed-file.rename-round-trip -->
<!-- tier: stdlib -->
A file written through a handle and closed, then renamed with `File.rename`, has moved: the old name no longer exists
and the new one does. Either half alone would pass against a rename that did nothing to one of the two names.
```maxon
function main() returns ExitCode
	let oldPath = "test_managed_rename_src.txt"
	var f = try __ManagedFile.openWrite(oldPath.toByteArray().managed) otherwise 'openFail'
		return 1
	end 'openFail'
	_ = try f.write("rename me".toByteArray().managed) otherwise 'writeFail'
		try f.close() otherwise panic("close")
		return 2
	end 'writeFail'
	try f.close() otherwise panic("close")
	try File.rename(FilePath from "test_managed_rename_src.txt", to: FilePath from "test_managed_rename_dst.txt") otherwise 'renameFail'
		return 3
	end 'renameFail'
	if File.exists(FilePath from "test_managed_rename_src.txt") 'oldStillThere'
		return 4
	end 'oldStillThere'
	if not File.exists(FilePath from "test_managed_rename_dst.txt") 'newMissing'
		return 5
	end 'newMissing'
	try File.delete(FilePath from "test_managed_rename_dst.txt") otherwise 'deleteFail'
		return 6
	end 'deleteFail'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: managed-file.open-create-new-refuses-an-existing-path -->
<!-- tier: stdlib -->
`openCreateNew` creates a file that does not exist, and a second `openCreateNew` of the same path throws and
leaves the first file's bytes in place.
```maxon
function createsNew(path String) returns bool
	var file = try __ManagedFile.openCreateNew(path.toByteArray().managed) otherwise return false
	try file.close() otherwise panic("close")
	return true
end 'createsNew'

function main() returns ExitCode
	let path = "test_managed_create_new.txt"
	var first = try __ManagedFile.openCreateNew(path.toByteArray().managed) otherwise 'firstFail'
		return 1
	end 'firstFail'
	_ = try first.write("first".toByteArray().managed) otherwise 'writeFail'
		try first.close() otherwise panic("close")
		return 2
	end 'writeFail'
	try first.close() otherwise panic("close")
	let refused = not createsNew(path)
	var reader = try __ManagedFile.openRead(path.toByteArray().managed) otherwise 'readFail'
		return 3
	end 'readFail'
	let size = try reader.size() otherwise 'sizeFail'
		try reader.close() otherwise panic("close")
		return 4
	end 'sizeFail'
	try reader.close() otherwise panic("close")
	try File.delete(FilePath from "test_managed_create_new.txt") otherwise 'deleteFail'
		return 5
	end 'deleteFail'
	if refused and size == 5 'createdOnce'
		return 42
	end 'createdOnce'
	return 6
end 'main'
```
```exitcode
42
```

<!-- test: managed-file.open-create-new-of-an-existing-path-throws-already-exists -->
<!-- tier: stdlib -->
The refusal of an existing path is the `alreadyExists` case, not the catch-all `openFailed`.
```maxon
function main() returns ExitCode
	let path = "test_managed_create_new_exists.txt"
	var first = try __ManagedFile.openCreateNew(path.toByteArray().managed) otherwise 'firstFail'
		return 1
	end 'firstFail'
	try first.close() otherwise panic("close")
	var answer = 2 as ExitCode
	var second = try __ManagedFile.openCreateNew(path.toByteArray().managed) otherwise (e) 'refused'
		answer = 42 if e == __ManagedFileError.alreadyExists else 3
		try File.delete(FilePath from "test_managed_create_new_exists.txt") otherwise return 4
		return answer
	end 'refused'
	try second.close() otherwise panic("close")
	try File.delete(FilePath from "test_managed_create_new_exists.txt") otherwise return 5
	return answer
end 'main'
```
```exitcode
42
```

<!-- test: managed-file.read-appending-continues-after-the-live-length -->
<!-- tier: stdlib/system/file -->
Two `readAppending` calls fill one buffer end to end: the second lands after the bytes the first left, and
each grows the buffer's length by what it read.
```maxon
function main() returns ExitCode
	let path = "test_managed_read_appending.txt"
	var w = try __ManagedFile.openWrite(path.toByteArray().managed) otherwise return 1
	_ = try w.write("hello world".toByteArray().managed) otherwise 'writeFail'
		try w.close() otherwise panic("close")
		return 2
	end 'writeFail'
	try w.close() otherwise panic("close")
	var r = try __ManagedFile.openRead(path.toByteArray().managed) otherwise return 3
	var buffer = try ByteMemory.create(32, 1) otherwise 'createFail'
		try r.close() otherwise panic("close")
		return 4
	end 'createFail'
	let first = try r.readAppending(buffer, most: 5) otherwise 'firstFail'
		try r.close() otherwise panic("close")
		return 5
	end 'firstFail'
	let second = try r.readAppending(buffer, most: 20) otherwise 'secondFail'
		try r.close() otherwise panic("close")
		return 6
	end 'secondFail'
	let third = try r.readAppending(buffer, most: 20) otherwise 'thirdFail'
		try r.close() otherwise panic("close")
		return 7
	end 'thirdFail'
	try r.close() otherwise panic("close")
	try File.delete(FilePath from "test_managed_read_appending.txt") otherwise return 8
	let head = try buffer.byteAt(0) otherwise return 9
	let joint = try buffer.byteAt(5) otherwise return 10
	let tail = try buffer.byteAt(10) otherwise return 11
	print("{first} {second} {third} {buffer.length()} {head} {joint} {tail}\n")
	return 42
end 'main'
```
```exitcode
42
```
```stdout
5 6 0 11 104 32 100
```

<!-- test: managed-file.read-appending-past-the-capacity-is-refused -->
<!-- tier: stdlib/system/file -->
A `readAppending` whose bytes would run past the buffer's capacity is `readFailed`, and reads nothing.
```maxon
function main() returns ExitCode
	let path = "test_managed_read_appending_over.txt"
	var w = try __ManagedFile.openWrite(path.toByteArray().managed) otherwise return 1
	_ = try w.write("abcdef".toByteArray().managed) otherwise 'writeFail'
		try w.close() otherwise panic("close")
		return 2
	end 'writeFail'
	try w.close() otherwise panic("close")
	var r = try __ManagedFile.openRead(path.toByteArray().managed) otherwise return 3
	var buffer = try ByteMemory.create(4, 1) otherwise 'createFail'
		try r.close() otherwise panic("close")
		return 4
	end 'createFail'
	let first = try r.readAppending(buffer, most: 3) otherwise 'firstFail'
		try r.close() otherwise panic("close")
		return 5
	end 'firstFail'
	var answer = 6 as ExitCode
	if let over = try r.readAppending(buffer, most: 2) 'read'
		answer = try (10 + over) as ExitCode otherwise panic("out of range")
	end 'read' else (e) 'refused'
		answer = 42 if e == __ManagedFileError.readFailed and (buffer.length() as FileSize) == first else 7
	end 'refused'
	try r.close() otherwise panic("close")
	try File.delete(FilePath from "test_managed_read_appending_over.txt") otherwise return 8
	return answer
end 'main'
```
```exitcode
42
```

<!-- test: managed-file.a-buffer-passed-through-a-function-value-keeps-its-surface-for-a-builtin -->
<!-- tier: stdlib/system/file -->
A buffer that a function value has been given is the same buffer afterwards: the file's `readAppending` fills it, and its own members report the filled length.
```maxon
typealias Integer = int(i64.min to i64.max)

function observe(held __ManagedMemory with Byte, step Integer)
	print("{held.length()} {step}\n")
end 'observe'

function advance(mutates dest Integer, step Integer)
	dest = try dest + step otherwise panic("out of range")
end 'advance'

function main() returns ExitCode
	let path = "test_managed_read_appending_by_reference.txt"
	var w = try __ManagedFile.openWrite(path.toByteArray().managed) otherwise return 1
	_ = try w.write("abcdef".toByteArray().managed) otherwise 'writeFail'
		try w.close() otherwise panic("close")
		return 2
	end 'writeFail'
	try w.close() otherwise panic("close")
	var r = try __ManagedFile.openRead(path.toByteArray().managed) otherwise return 3
	var buffer = try ByteMemory.create(8, 1) otherwise 'createFail'
		try r.close() otherwise panic("close")
		return 4
	end 'createFail'
	let look = observe
	look(buffer, 1)
	let got = try r.readAppending(buffer, most: 6) otherwise 'readFail'
		try r.close() otherwise panic("close")
		return 5
	end 'readFail'
	look(buffer, 2)
	var total = 0 as Integer
	advance(total, step: buffer.length() as Integer)
	try r.close() otherwise panic("close")
	try File.delete(FilePath from "test_managed_read_appending_by_reference.txt") otherwise return 8
	print("{got} {total}\n")
	return 0
end 'main'
```
```stdout
0 1
6 2
6 6
```
```exitcode
0
```

<!-- test: error.managed-file.read-appending-into-a-buffer-of-wider-elements-is-refused -->
<!-- tier: stdlib/system/file -->
`readAppending` grows the buffer's length by the bytes it read, and a length counts elements, so only a byte
buffer is accepted: a buffer of wider elements is refused where it is passed.
```maxon
function main() returns ExitCode
	var r = try __ManagedFile.openRead("test_managed_read_appending_wide.txt".toByteArray().managed) otherwise return 1
	var buffer = try WideMemory.create(4, 8) otherwise return 2
	let got = try r.readAppending(buffer, most: 8) otherwise return 3
	try r.close() otherwise panic("close")
	return got as ExitCode
end 'main'

typealias WideWord = int(i64.min to i64.max)

typealias WideMemory = __ManagedMemory with WideWord
```
```maxoncstderr
error E3005: <fragment>:5:18: argument type mismatch for 'managed': expected '__ManagedMemory with Byte', got '__ManagedMemory with WideWord'
```

<!-- test: managed-file.a-file-held-open-for-reading-can-be-rewritten-and-deleted -->
<!-- tier: stdlib/system/file -->
A read handle shares the file with every other open: while one is held, the same path can be opened for
writing, written, and deleted.
```maxon
function main() returns ExitCode
	let path = "test_managed_held_open_for_reading.txt"
	var first = try __ManagedFile.openWrite(path.toByteArray().managed) otherwise return 1
	_ = try first.write("held".toByteArray().managed) otherwise 'firstFail'
		try first.close() otherwise panic("close")
		return 2
	end 'firstFail'
	try first.close() otherwise panic("close")
	var held = try __ManagedFile.openRead(path.toByteArray().managed) otherwise return 3
	var answer = 42 as ExitCode
	if let rewrite = try __ManagedFile.openWrite(path.toByteArray().managed) 'rewritten'
		var w = rewrite
		let written = try w.write("rewritten".toByteArray().managed) otherwise 0 as FileSize
		if written == 0 'unwritten'
			answer = 4
		end 'unwritten'
		try w.close() otherwise panic("close")
	end 'rewritten' else (e) 'refused'
		answer = try (10 + e.ordinal) as ExitCode otherwise panic("out of range")
	end 'refused'
	try File.delete(FilePath from "test_managed_held_open_for_reading.txt") otherwise (e) 'undeleted'
		answer = try (30 + e.ordinal) as ExitCode otherwise panic("out of range")
	end 'undeleted'
	try held.close() otherwise panic("close")
	return answer
end 'main'
```
```exitcode
42
```

<!-- test: managed-file.stat-round-trip -->
<!-- tier: stdlib -->
`File.info` of a file a handle wrote and closed gives its size, its attributes as booleans, and timestamps, and of a
directory it says `isDirectory`.

What the case pins, and why each half is here rather than one of them:
- **the size** is 5, from a 5-byte write;
- **the attributes** are `false` for a file a program just wrote, and `isDirectory` is `true` for `.`, the other half
  of the bit that `File.exists` reads as its whole answer;
- **the timestamps** are Unix seconds in a plausibility window, which is the strongest stable assertion available
  for a clock, and a real one: a time that skipped the epoch subtraction reads ~1.3e10 s, and one that skipped the
  division from the system's units reads ~1.7e16, both far outside it.
```maxon
function implausible(stamp Timestamp) returns Count
	if stamp.seconds < 1577836800 or stamp.seconds > 4102444800 'window'
		return 1
	end 'window'
	return 0
end 'implausible'

function main() returns ExitCode
	let path = "test_managed_stat_round_trip.txt"
	var f = try __ManagedFile.openWrite(path.toByteArray().managed) otherwise 'openFail'
		return 1
	end 'openFail'
	_ = try f.write("abcde".toByteArray().managed) otherwise 'writeFail'
		try f.close() otherwise panic("close")
		return 2
	end 'writeFail'
	try f.close() otherwise panic("close")
	let info = try File.info(FilePath from "test_managed_stat_round_trip.txt") otherwise 'statFail'
		return 3
	end 'statFail'
	print("size={info.size} isDirectory={info.isDirectory} isReadOnly={info.isReadOnly}\n")
	var count = implausible(info.modifiedTime)
	count = try count + implausible(info.accessedTime) otherwise panic("out of range")
	let created = match info.createdTime 'created'
		time(stamp) gives implausible(stamp)
		notReported gives 0
	end 'created'
	count = try count + created otherwise panic("out of range")
	print("implausibleTimestamps={count}\n")
	let directory = try File.info(FilePath from ".") otherwise 'dirStatFail'
		return 4
	end 'dirStatFail'
	print("dirIsDirectory={directory.isDirectory}\n")
	try File.delete(FilePath from "test_managed_stat_round_trip.txt") otherwise 'deleteFail'
		return 5
	end 'deleteFail'
	return 42
end 'main'
```
```exitcode
42
```
```stdout
size=5 isDirectory=false isReadOnly=false
implausibleTimestamps=0
dirIsDirectory=true
```

<!-- test: managed-file.open-read-without-try -->
<!-- tier: stdlib -->

⭐ **E3057 MUST NAME THE CONSTRUCT THE AUTHOR WROTE (D12).** `openRead` throws, so a bare call branches on
nothing and its error flag is discarded — the same defect `managed-directory.next-without-try` pins for the
sibling family, and it gets the same sentence, quoting the author's own spelling rather than the
`__mf_open_read` they have never heard of. Before D12 it read `throwing array accessor requires try: …`:
the right code, naming a construct this program does not contain.

⚠ Compile-time on purpose — it needs no file to exist in the runner's working directory.
```maxon
function main() returns ExitCode
	_ = __ManagedFile.openRead("nonexistent_open_read_without_try_xyz.txt".toByteArray().managed)
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/managed-file/managed-file.open-read-without-try.maxon:3:6: throwing function requires try: 'openRead'
```

<!-- test: managed-file.open-write-executable-without-try -->
<!-- tier: stdlib -->

⭐⭐ **THE CALLEE NAMES THE METHOD THAT WAS WRITTEN.** A POSIX lane makes the 0755 bit OBSERVABLE — an
executable written without it exists, holds the right bytes and cannot be run — so `openWriteExecutable` has
an entry point of its own (`__mf_open_write_exec`, and `StdOp.osFileOpenWriteExecutable` behind it), the map
from callee to source method is injective, and the diagnostic names exactly the method the program contains.
What the case pins is that E3057 quotes a SOURCE METHOD and never a runtime callee.
```maxon
function main() returns ExitCode
	_ = __ManagedFile.openWriteExecutable("nonexistent_open_write_exec_without_try_xyz.txt".toByteArray().managed)
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/managed-file/managed-file.open-write-executable-without-try.maxon:3:6: throwing function requires try: 'openWriteExecutable'
```

<!-- test: managed-file.a-read-into-a-slice-fills-the-copy-and-leaves-the-parent-unchanged -->
<!-- tier: stdlib/system/file -->
A slice of a buffer is a copy that owns its bytes, so a `readAppending` into it fills the copy and never the array it
was cut from: two bytes fit the emptied copy and land there, 24 do not fit its capacity and are refused, and the parent
is read back afterwards to show nothing was written through to it.
```maxon
enum TestFileError implements Error
	openFailed
end 'TestFileError'

type TestFile
	export var file as __ManagedFile

	static function openWrite(path __ManagedMemory with Byte) returns TestFile throws TestFileError
		let handle = try __ManagedFile.openWrite(path) otherwise throw TestFileError.openFailed
		return TestFile{file: handle}
	end 'openWrite'

	static function openRead(path __ManagedMemory with Byte) returns TestFile throws TestFileError
		let handle = try __ManagedFile.openRead(path) otherwise throw TestFileError.openFailed
		return TestFile{file: handle}
	end 'openRead'
end 'TestFile'

function main() returns ExitCode
	let path = "test_mf_read_non_owned.txt"
	var wf = try TestFile.openWrite(path.toByteArray().managed) otherwise panic("openWrite: the runner's working directory is writable")
	_ = try wf.file.write("ZZZZZZZZZZZZZZZZZZZZZZZZ".toByteArray().managed) otherwise panic("write: 24 bytes to a freshly opened file")
	try wf.file.close() otherwise panic("close")
	var arr = ByteArray.create(0)
	arr.push(65)
	arr.push(66)
	arr.push(67)
	arr.push(68)
	var window = try arr.managed.slice(0, 4) otherwise panic("slice: 0..4 of a length-4 array")
	window.clear()
	var rf = try TestFile.openRead(path.toByteArray().managed) otherwise panic("openRead: the file just written")
	let within = try rf.file.readAppending(window, most: 2) otherwise 999
	let over = try rf.file.readAppending(window, most: 24) otherwise 999
	try rf.file.close() otherwise panic("close")
	let copied = try window.byteAt(0) otherwise panic("byteAt: offset 0 of a 2-byte live range")
	let p0 = arr.get(0)
	let p3 = arr.get(3)
	try File.delete(FilePath from "test_mf_read_non_owned.txt") otherwise panic("delete: the file this case created")
	print("within={within} over={over} copy={copied} parent={p0},{p3}")
	return 42
end 'main'
```
```exitcode
42
```
```stdout
within=2 over=999 copy=90 parent=65,68
```

<!-- test: managed-file.read-bound-is-the-owned-capacity -->
<!-- tier: stdlib/system/file -->
A `readAppending` of exactly the capacity succeeds and puts the file's bytes in the buffer, and one byte above it
throws instead of clamping: "throws `readFailed` past the capacity" is satisfied just as well by a guard that throws on
every buffer, so the in-capacity read is pinned beside it.

The file holds 10 bytes and each buffer 4, so the at-capacity read is bounded by the buffer and not by the file: `48`
is `'0'`, the first byte written.
```maxon
enum TestFileError implements Error
	openFailed
end 'TestFileError'

type TestFile
	export var file as __ManagedFile

	static function openWrite(path __ManagedMemory with Byte) returns TestFile throws TestFileError
		let handle = try __ManagedFile.openWrite(path) otherwise throw TestFileError.openFailed
		return TestFile{file: handle}
	end 'openWrite'

	static function openRead(path __ManagedMemory with Byte) returns TestFile throws TestFileError
		let handle = try __ManagedFile.openRead(path) otherwise throw TestFileError.openFailed
		return TestFile{file: handle}
	end 'openRead'
end 'TestFile'

function main() returns ExitCode
	let path = "test_mf_read_owned_bound.txt"
	var wf = try TestFile.openWrite(path.toByteArray().managed) otherwise panic("openWrite: the runner's working directory is writable")
	_ = try wf.file.write("0123456789".toByteArray().managed) otherwise panic("write: 10 bytes to a freshly opened file")
	try wf.file.close() otherwise panic("close")
	var rf = try TestFile.openRead(path.toByteArray().managed) otherwise panic("openRead: the file just written")
	var mm = try ByteMemory.create(4, elementSize: 1) otherwise panic("create: a 4-byte owned buffer")
	var spare = try ByteMemory.create(4, elementSize: 1) otherwise panic("create: a second 4-byte owned buffer")
	let atCapacity = try rf.file.readAppending(mm, most: 4) otherwise 999
	let overCapacity = try rf.file.readAppending(spare, most: 5) otherwise 999
	try rf.file.close() otherwise panic("close")
	let first = try mm.byteAt(0) otherwise panic("byteAt: offset 0 of a 4-byte live range")
	try File.delete(FilePath from "test_mf_read_owned_bound.txt") otherwise panic("delete: the file this case created")
	print("at={atCapacity} first={first} over={overCapacity} spare={spare.length()}")
	return 42
end 'main'
```
```exitcode
42
```
```stdout
at=4 first=48 over=999 spare=0
```

<!-- test: error.a-managed-memory-parameter-mismatch-names-managed-memory -->
<!-- tier: stdlib -->
A `__ManagedMemory with stdlib.Byte` parameter holds the library's `Byte`. A buffer over a `Byte` the program declares
is another type, and the refusal names the parameter's side as `__ManagedMemory` over `stdlib.Byte`, not
through any alias the program wrote for its own buffer.
```maxon
function open(path __ManagedMemory with stdlib.Byte) returns ExitCode
	return try path.length() as ExitCode otherwise 1
end 'open'

typealias Byte = int(0 to u8.max)

typealias Bytes = Array with Byte

function main() returns ExitCode
	var b = Bytes.create(0)
	b.push(1)
	return open(b.managed)
end 'main'
```
```maxoncstderr
error E3005: specs/managed-file/error.a-managed-memory-parameter-mismatch-names-managed-memory.maxon:13:9: argument type mismatch for 'path': expected '__ManagedMemory with stdlib.Byte', got '__ManagedMemory (the view of Bytes)'
```
