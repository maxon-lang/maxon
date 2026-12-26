---
feature: file-io
status: experimental
keywords: [file, io, read, write, text, binary]
category: stdlib
---

# File I/O

## Documentation

File I/O operations using the `File` type. All File methods take a `FilePath` parameter.

### Error Types

Reading and inspecting a file throw one error type, `FileAccessError`; deleting, writing and
renaming throw types of their own:

```maxon
enum FileAccessError implements Error
	notFound
	accessDenied
	busy
	failed
end 'FileAccessError'

enum FileWriteError implements Error
	failed
	notFound
	accessDenied
	alreadyExists
	busy
	partialFileLeft
end 'FileWriteError'

enum FileRenameError implements Error
	failed
	notFound
	accessDenied
	busy
	alreadyExists
end 'FileRenameError'

enum FileFailure
	notFound
	accessDenied
	alreadyExists
	busy
	failed
end 'FileFailure'
```

Each error type has a `failure()` method returning a `FileFailure`, so a caller can judge every `File`
error in one place. `busy` is a file another process holds open in a way that blocks the operation;
`partialFileLeft` is `File.createText`'s, and its `failure()` is `FileFailure.failed`.

### File.readText

Read the entire contents of a text file as a UTF-8 encoded string. It reads to the end of the file,
whatever size the file reports.

**Signature:** `static function readText(path FilePath) returns String throws FileAccessError`

**Parameters:**
- `path`: File path

**Returns:** File contents as a string

**Throws:** `FileAccessError` — `notFound`, `accessDenied`, `busy` or `failed`

**Example:**

```maxon
function main() returns ExitCode
	let content = try File.readText(FilePath from "example.txt") otherwise 'err'
		print("Could not read file\n")
		return 0
	end 'err'
	print("File content: {content}\n")
	return 1
end 'main'
```
```exitcode
0
```
```stdout
Could not read file
```

### File.writeText

Write a string to a text file using UTF-8 encoding.

**Signature:** `static function writeText(path FilePath, content String) throws FileWriteError`

**Parameters:**
- `path`: File path
- `content`: Text content to write

**Throws:** `FileWriteError` — `notFound`, `accessDenied`, `busy` or `failed`

### File.createText

Create a new file holding a string, UTF-8 encoded. The file must not exist.

**Signature:** `static function createText(path FilePath, content String) throws FileWriteError`

**Parameters:**
- `path`: File path
- `content`: Text content to write

**Throws:** `FileWriteError.alreadyExists` when the path already exists. A failed write deletes the file
it created and throws the write's error; when that delete fails too it throws
`FileWriteError.partialFileLeft`.

### File.readBinary

Read the entire contents of a file as raw bytes. It reads to the end of the file, whatever size the
file reports.

**Signature:** `static function readBinary(path FilePath) returns ByteArray throws FileAccessError`

where `type ByteArray implements Array with Byte`

**Parameters:**
- `path`: File path

**Returns:** File contents as a byte array

**Throws:** `FileAccessError` — `notFound`, `accessDenied`, `busy` or `failed`

**Example:**

```maxon
function main() returns ExitCode
	let bytes = try File.readBinary(FilePath from "data.bin") otherwise 'err'
		print("Could not read file\n")
		return 0
	end 'err'
	print("Read {bytes.count()} bytes\n")
	return 1
end 'main'
```

### File.writeBinary

Write binary data to a file.

**Signature:** `static function writeBinary(path FilePath, content ByteArray) throws FileWriteError`

where `type ByteArray implements Array with Byte`

**Parameters:**
- `path`: File path
- `content`: Binary data as a byte array

**Throws:** `FileWriteError` — `notFound`, `accessDenied`, `busy` or `failed`

### File.exists

Check if a file or a directory exists at the given path. A link is followed: one whose target is gone is not there.

**Signature:** `static function exists(path FilePath) returns bool`

**Parameters:**
- `path`: File path

**Returns:** `true` if a file or a directory exists, `false` otherwise

**Example:**

```maxon
function main() returns ExitCode
	if File.exists(FilePath from "temp/output.txt") 'check'
		print("File exists")
	end 'check' else 'nofile'
		print("File does not exist")
	end 'nofile'
	return 0
end 'main'
```

### File.delete

Delete the file at the given path. A link is deleted by `Link.delete` and a directory by `Directory.delete`.

**Signature:** `static function delete(path FilePath) throws FileDeleteError`

**Parameters:**
- `path`: File path

**Throws:** `FileDeleteError` — `notFound`, `accessDenied`, `busy`, `isLink`, `isDirectory` or `failed`

**Example:**

```maxon
function main() returns ExitCode
	try File.delete(FilePath from "temp/old_file.txt") otherwise 'err'
		print("Could not delete file")
		return 1
	end 'err'
	print("File deleted")
	return 0
end 'main'
```
```exitcode
1
```
```stdout
Could not delete file
```

## Targets — the one statement of the FILESYSTEM gate

<!-- unsupported-targets: wasm32-wasi -->
this file, in `file-info.md`, and the one filesystem case in `bytearray-element-size.md` carries.**
Those cases point HERE rather than restating it, so the reason exists once and cannot drift into
fourteen versions of itself. It is `async-scheduler.md`'s Targets section applied to a SECOND
substrate, and it is deliberately not folded into that one: the green-thread gate is about a
hand-written context switch, this one is about file descriptors, and a marker that named the wrong
reason would be worse than none.

**IT IS A RUNTIME-SUBSTRATE GATE, AND THE COMPILER — NOT THE MARKER — IS WHAT DECIDES IT.**
`File.readText` / `writeText` / `readBinary` / `writeBinary` / `exists` / `delete` / `rename` / `info`
lower to the runtime entries `__mf_open_read`, `__mf_open_write`, `__mf_exists`, `__mf_delete`,
`__mf_rename` and `__mf_stat`, which every lane but **wasm32-wasi** implements. The POSIX lanes go over
`open`/`creat`/`read`/`write`/`close`/`fstat`/`unlink`/`rename` — `openat`/`unlinkat`/`renameat` as raw
syscalls where there is no libc — and each puts the errno→Win32 translation inside its own runtime, so
the errno classification above them is one graph for all of them.
`SemanticCheck.requireTargetSupportsCallee` refuses every reachable one on wasm32-wasi with **E3104**,
naming the entry and the target:

```
error E3104: ...: 'File.writeText' lowers to the runtime entry '__mf_open_write', which has no
wasm32-wasi implementation
```

A pass elsewhere is not a thing that could be had, and the marker only spares the runner a compile
whose answer is already known.

⚠ **IT IS NOT A PER-TARGET OPT-IN, AND THE TEST OF THAT IS WHAT CARRIES NO MARKER.** Anything
decided BEFORE lowering is target-neutral and runs everywhere. `bytearray-element-size`'s
`a-byte-two-files-disagree-about-is-two-types` asserts an **E3005** and was rewritten to reach it
without touching the filesystem rather than given a marker — a marker there would have been hiding a
green lane, not describing a red one.

⚠ **UN-GATE THE MOMENT A WASI `__mf_*` SUBSTRATE LANDS. A stale gate is indistinguishable from a
real one.** What unblocks every case in this file on wasm32-wasi is one thing: WASI Preview2
implementations of the `__mf_*` entries.

## Tests

<!-- test: read-text-file -->
```maxon
function main() returns ExitCode
	// Try to read a nonexistent file - this tests the error path
	let content = try File.readText(FilePath from "nonexistent_file_xyz.txt") otherwise 'err'
		print("File not found")
		return 42
	end 'err'
	print("Content:{content}\n")
	return 0
end 'main'
```
```exitcode
42
```
```stdout
File not found
```

<!-- test: read-nonexistent-file -->
```maxon
function main() returns ExitCode
	let content = try File.readText(FilePath from "nonexistent.txt") otherwise 'err'
		print("File not found")
		return 0
	end 'err'
	print("Unexpected: {content}\n")
	return 1
end 'main'
```
```exitcode
0
```
```stdout
File not found
```

<!-- test: file-exists -->
```maxon
function main() returns ExitCode
	// Test File.exists on a nonexistent file (returns false)
	if File.exists(FilePath from "nonexistent_xyz_12345.txt") 'check'
		return 1
	end 'check'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: read-binary-nonexistent -->
```maxon
function main() returns ExitCode
	let bytes = try File.readBinary(FilePath from "nonexistent_binary_file.bin") otherwise 'err'
		print("File not found")
		return 42
	end 'err'
	print("Unexpected read: {bytes.count()} bytes")
	return 1
end 'main'
```
```exitcode
42
```
```stdout
File not found
```

<!-- test: write-and-read-text -->
```maxon
function main() returns ExitCode
	let path = FilePath from "test_readtext.txt"
	// Write a text file
	try File.writeText(path, content: "Hello World") otherwise 'write_err'
		print("Write failed")
		return 1
	end 'write_err'
	// Read it back with readText
	let content = try File.readText(path) otherwise 'read_err'
		print("Read failed")
		return 2
	end 'read_err'
	// Clean up
	try File.delete(path) otherwise 'del_err'
		print("Delete failed")
	end 'del_err'
	// Verify content
	print("{content}")
	if content.count() != 11 'len_check'
		print("\nWrong length: {content.count()}")
		return 3
	end 'len_check'
	return 42
end 'main'
```
```exitcode
42
```
```stdout
Hello World
```

<!-- test: create-text-of-an-existing-file-throws-already-exists -->
The refusal is `FileWriteError.alreadyExists`, which is what tells a caller that somebody else made the file
from every other reason a create can fail.
```maxon
function main() returns ExitCode
	let path = FilePath from "test_create_text_exists.txt"
	try File.createText(path, content: "first") otherwise 'createFailed'
		return 1
	end 'createFailed'
	var answer = 2 as ExitCode
	try File.createText(path, content: "second") otherwise (e) 'refused'
		answer = 42 if e == FileWriteError.alreadyExists else 3
	end 'refused'
	try File.delete(path) otherwise return 4
	return answer
end 'main'
```
```exitcode
42
```

<!-- test: write-text-over-the-running-executable-throws-busy -->
<!-- unsupported-targets: arm64-macos -->
A file a running program's image keeps from being written — which Windows refuses with a sharing violation and
Linux with `ETXTBSY` — is `FileWriteError.busy`, distinct from a permission refusal. The program writes over a COPY
of itself that it keeps running, so a host that lets the write through truncates only the copy. macOS lets it
through, so it does not run there.

Windows keeps a program's image locked for a moment after the program has exited, and nothing the case can read
says when it lets go, so the copy's deletion there is retried for as long as it is refused: an image that is never
released is a TIMEOUT, and no budget of attempts has to outlast how long the host takes.
```maxon
#if os(Windows)
	let CopyDeleteWaitsForTheImage = true
#else
	let CopyDeleteWaitsForTheImage = false
#endif

let CopyDeleteRetryMs = 50

function main() returns ExitCode
	if CommandLine.args().count() > 1 'theRunningCopy'
		print("running\n")
		var input = Console.stdin()
		_ = try input.readLine() otherwise return 0
		return 0
	end 'theRunningCopy'
	let executable = try Process.executablePath() otherwise return 1
	let image = try File.readBinary(executable) otherwise return 2
	let copy = (FilePath from "test_write_over_a_running_copy.exe").resolve(try Directory.currentPath() otherwise panic("no working directory"))
	try File.writeBinary(copy, content: image, mode: FilePermission.executable) otherwise 'unwritten'
		return 3 if deleteTheCopy(copy) else 7
	end 'unwritten'
	let verdict = verdictOverARunningCopy(copy)
	if not deleteTheCopy(copy) 'copyLeftBehind'
		return 7
	end 'copyLeftBehind'
	return verdict
end 'main'

function verdictOverARunningCopy(copy FilePath) returns ExitCode
	var argv = StringArray.create(0)
	argv.push("hold")
	var running = try StreamingSubprocess.spawn(Executable.path(copy.clone()), arguments: argv) otherwise return 4
	let verdict = verdictWhileItRuns(running, copy: copy)
	running.closeStdin()
	let ended = endedCleanly(running)
	running.release()
	return verdict if ended else 6
end 'verdictOverARunningCopy'

function verdictWhileItRuns(mutates running StreamingSubprocess, copy FilePath) returns ExitCode
	var output = try running.takeStdout() otherwise return 5
	_ = try output.readLine() otherwise return 5
	try File.writeText(copy, content: "") otherwise (e) 'refused'
		return 42 if e == FileWriteError.busy else (try (10 + e.ordinal) as ExitCode otherwise panic("out of range"))
	end 'refused'
	return 2
end 'verdictWhileItRuns'

function endedCleanly(running StreamingSubprocess) returns bool
	_ = try running.wait() otherwise return false
	return true
end 'endedCleanly'

function deleteTheCopy(copy FilePath) returns bool
	while true 'eachAttempt'
		try File.delete(copy) otherwise (e) 'refused'
			if e == FileDeleteError.notFound 'nothingToDelete'
				return true
			end 'nothingToDelete'
			if not CopyDeleteWaitsForTheImage 'noWaitingHere'
				return false
			end 'noWaitingHere'
			sleep(CopyDeleteRetryMs)
			continue
		end 'refused'
		return true
	end 'eachAttempt'
end 'deleteTheCopy'
```
```exitcode
42
```

<!-- test: read-text-of-a-missing-file-throws-not-found -->
A file that is not there is `FileAccessError.notFound`, distinct from a read that failed for another reason.
```maxon
function main() returns ExitCode
	let text = try File.readText(FilePath from "test_missing_read_text.txt") otherwise (e) 'unread'
		return 42 if e == FileAccessError.notFound else 1
	end 'unread'
	return try text.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: create-text-refuses-an-existing-file -->
`File.createText` writes a file that does not exist yet, and refuses one that does without touching it.
```maxon
function main() returns ExitCode
	let path = FilePath from "test_create_text.txt"
	try File.createText(path, content: "first") otherwise 'createFailed'
		return 1
	end 'createFailed'
	var refused = false
	try File.createText(path, content: "second") otherwise 'secondRefused'
		refused = true
	end 'secondRefused'
	let content = try File.readText(path) otherwise 'readFailed'
		return 2
	end 'readFailed'
	try File.delete(path) otherwise 'deleteFailed'
		return 3
	end 'deleteFailed'
	print(content)
	if refused 'refusedTheSecond'
		return 42
	end 'refusedTheSecond'
	return 4
end 'main'
```
```exitcode
42
```
```stdout
first
```

<!-- test: read-text-of-a-file-that-reports-no-size -->
<!-- unsupported-targets: x64-windows, arm64-macos -->
A Linux `/proc` file reports a size of 0 and still holds text, so `File.readText` reads to the end of the file
rather than stopping at the size it was told. `/proc/self/smaps` is longer than one 4096-byte read, so the
whole file arrives only when the read continues past the first chunk: its last line is the last mapping's
`VmFlags:` line.
```maxon
let OneReadChunkBytes = 4096

function main() returns ExitCode
	let path = FilePath from "/proc/self/smaps"
	let text = try File.readText(path) otherwise 'readFailed'
		return 1
	end 'readFailed'
	if text.byteLength() <= OneReadChunkBytes 'withinOneChunk'
		return 2
	end 'withinOneChunk'
	let lines = text.trimEnd().split("\n")
	let last = try lines.get(lines.count() - 1) otherwise return 3
	if last.startsWith("VmFlags:") 'theWholeFile'
		return 42
	end 'theWholeFile'
	return 4
end 'main'
```
```exitcode
42
```

<!-- test: write-and-read-binary -->
```maxon

function main() returns ExitCode
	let path = FilePath from "test_binary.bin"
	// Create a byte array with known values
	var data = ByteArray.create(0)
	data.push(65 as Byte)
	data.push(66 as Byte)
	data.push(67 as Byte)
	// Write binary file
	try File.writeBinary(path, content: data) otherwise 'write_err'
		print("Write failed")
		return 1
	end 'write_err'
	// Read it back
	let readData = try File.readBinary(path) otherwise 'read_err'
		print("Read failed")
		return 2
	end 'read_err'
	// Clean up the temp file
	try File.delete(path) otherwise 'del_err'
		print("Delete failed")
	end 'del_err'
	// Verify count
	if readData.count() != 3 'count_check'
		print("Wrong count: {readData.count()}")
		return 3
	end 'count_check'
	// Verify first value
	let b0 = readData.get(0)
	if b0 != 65 as Byte 'check0'
		print("Wrong value")
		return 20
	end 'check0'
	print("Binary read/write OK")
	return 42
end 'main'
```
```exitcode
42
```
```stdout
Binary read/write OK
```

<!-- test: bytes-written-before-close-are-the-files-content-after -->
```maxon
function main() returns ExitCode
	let path = FilePath from "test_file_writer.bin"
	var first = ByteArray.create(0)
	first.push(65 as Byte)
	first.push(66 as Byte)
	var second = ByteArray.create(0)
	second.push(67 as Byte)
	var writer = try FileWriter.open(path) otherwise 'open_err'
		print("Open failed")
		return 1
	end 'open_err'
	try writer.write(first) otherwise 'first_err'
		print("First write failed")
		try writer.close() otherwise ignore
		return 2
	end 'first_err'
	try writer.write(second) otherwise 'second_err'
		print("Second write failed")
		try writer.close() otherwise ignore
		return 3
	end 'second_err'
	try writer.close() otherwise panic("out of range")
	let content = try File.readBinary(path) otherwise 'read_err'
		print("Read failed")
		return 4
	end 'read_err'
	try File.delete(path) otherwise 'del_err'
		print("Delete failed")
	end 'del_err'
	if content.count() != 3 'count_check'
		print("Wrong count: {content.count()}")
		return 5
	end 'count_check'
	let last = content.get(2)
	if last != 67 as Byte 'check_last'
		print("Wrong value")
		return 20
	end 'check_last'
	print("Written bytes survive close")
	return 42
end 'main'
```
```exitcode
42
```
```stdout
Written bytes survive close
```

### File.rename

Atomically rename (move) a file, replacing the destination if it already
exists. Backed by `MoveFileEx` (Windows), `rename(2)` (POSIX), and
`descriptor.rename-at` (WASI).

**Signature:** `static function rename(from FilePath, to FilePath) throws FileRenameError`

<!-- test: write-rename-and-read -->
```maxon

function main() returns ExitCode
	let src = FilePath from "test_rename_src.bin"
	let dst = FilePath from "test_rename_dst.bin"
	var data = ByteArray.create(0)
	data.push(70 as Byte)
	data.push(71 as Byte)
	try File.writeBinary(src, content: data) otherwise 'write_err'
		print("Write failed")
		return 1
	end 'write_err'
	// Rename src -> dst.
	try File.rename(src, to: dst) otherwise 'rename_err'
		print("Rename failed")
		return 2
	end 'rename_err'
	// Source is gone, destination carries the bytes.
	if File.exists(src) 'src_remains'
		print("Source still exists")
		return 3
	end 'src_remains'
	let readData = try File.readBinary(dst) otherwise 'read_err'
		print("Read failed")
		return 4
	end 'read_err'
	if readData.count() != 2 'count_check'
		print("Wrong count: {readData.count()}")
		return 5
	end 'count_check'
	// Rename over an existing destination replaces it.
	try File.writeBinary(src, content: data) otherwise 'rewrite_err'
		print("Rewrite failed")
		return 6
	end 'rewrite_err'
	try File.rename(src, to: dst) otherwise 'replace_err'
		print("Replace rename failed")
		return 7
	end 'replace_err'
	try File.delete(dst) otherwise 'del_err'
		print("Delete failed")
	end 'del_err'
	print("Rename OK")
	return 42
end 'main'
```
```exitcode
42
```
```stdout
Rename OK
```

<!-- test: rename-of-a-missing-file-throws-not-found -->
A source that is not there is `FileRenameError.notFound`, distinct from a rename that failed for another reason.
```maxon
function main() returns ExitCode
	let src = FilePath from "test_rename_missing_src.bin"
	let dst = FilePath from "test_rename_missing_dst.bin"
	try File.rename(src, to: dst) otherwise (e) 'unmoved'
		return 42 if e == FileRenameError.notFound else (try (10 + e.ordinal) as ExitCode otherwise panic("out of range"))
	end 'unmoved'
	return 1
end 'main'
```
```exitcode
42
```

### File.renameNew

Atomically rename (move) a file to a name that is not taken. It never replaces an existing destination:
when `to` already exists it throws and leaves both files as they were, so the destination either does
not exist or holds the whole source.

**Signature:** `static function renameNew(from FilePath, to FilePath) throws FileRenameError`

<!-- test: rename-new-moves-a-file-to-a-free-name -->
```maxon
function main() returns ExitCode
	let src = FilePath from "test_rename_new_free_src.txt"
	let dst = FilePath from "test_rename_new_free_dst.txt"
	try File.delete(dst) otherwise ignore
	try File.writeText(src, content: "moved") otherwise return 2
	try File.renameNew(src, to: dst) otherwise 'refused'
		try File.delete(src) otherwise ignore
		return 3
	end 'refused'
	let sourceRemains = File.exists(src)
	let text = try File.readText(dst) otherwise "(unreadable)"
	try File.delete(src) otherwise ignore
	try File.delete(dst) otherwise ignore
	print("source exists {sourceRemains}\n")
	print("destination holds {text}\n")
	return 0
end 'main'
```
```stdout
source exists false
destination holds moved
```
```exitcode
0
```

<!-- test: rename-new-refuses-an-existing-destination -->
```maxon
function main() returns ExitCode
	let src = FilePath from "test_rename_new_taken_src.txt"
	let dst = FilePath from "test_rename_new_taken_dst.txt"
	try File.writeText(src, content: "source") otherwise return 2
	try File.writeText(dst, content: "destination") otherwise return 3
	var refused = false
	try File.renameNew(src, to: dst) otherwise 'taken'
		refused = true
	end 'taken'
	let sourceText = try File.readText(src) otherwise "(gone)"
	let destinationText = try File.readText(dst) otherwise "(gone)"
	try File.delete(src) otherwise ignore
	try File.delete(dst) otherwise ignore
	print("refused {refused}\n")
	print("source holds {sourceText}\n")
	print("destination holds {destinationText}\n")
	return 0
end 'main'
```
```stdout
refused true
source holds source
destination holds destination
```
```exitcode
0
```

<!-- test: rename-new-refuses-a-missing-source -->
```maxon
function main() returns ExitCode
	let src = FilePath from "test_rename_new_missing_src.txt"
	let dst = FilePath from "test_rename_new_missing_dst.txt"
	try File.delete(src) otherwise ignore
	try File.delete(dst) otherwise ignore
	var refused = false
	try File.renameNew(src, to: dst) otherwise 'unmoved'
		refused = true
	end 'unmoved'
	let destinationCreated = File.exists(dst)
	try File.delete(dst) otherwise ignore
	print("refused {refused}\n")
	print("destination exists {destinationCreated}\n")
	return 0
end 'main'
```
```stdout
refused true
destination exists false
```
```exitcode
0
```

<!-- test: rename-new-of-a-directory-below-itself-is-failed -->
<!-- unsupported-targets: wasm32-wasi -->
`File.renameNew` of a directory below itself answers what `File.rename` answers for the same move, which is `failed` on Linux
and macOS, with and without a separator after the new name, and the directory stays as it was. The case prints only what differs
from that.
```maxon
function renamed(from FilePath, to FilePath) returns String
	try File.rename(from, to: to) otherwise (e) 'refused'
		return e.name.clone()
	end 'refused'
	return "done"
end 'renamed'

function renamedNew(from FilePath, to FilePath) returns String
	try File.renameNew(from, to: to) otherwise (e) 'refused'
		return e.name.clone()
	end 'refused'
	return "done"
end 'renamedNew'

function judge(directory FilePath, inside String)
	let below = try FilePath.from(inside) otherwise panic("{inside} is no path")
	let wanted = renamed(directory, to: below)
	let answer = renamedNew(directory, to: below)
	if answer != wanted then print("to {below.filename()}: File.renameNew answered {answer}, File.rename {wanted}\n")
	#if not os(Windows)
		if wanted != "failed" then print("to {below.filename()}: File.rename answered {wanted}\n")
	#endif
end 'judge'

function main() returns ExitCode
	let base = try Directory.createTemporary("rename-below-itself-*") otherwise return 1
	let directory = base.join("d")
	try Directory.createAll(directory.join("sub")) otherwise return 2
	try File.writeText(directory.join("inner"), content: "kept") otherwise return 3
	judge(directory, inside: "{directory.path}/new")
	judge(directory, inside: "{directory.path}/new/")
	judge(directory, inside: "{directory.path}/sub/new")
	let text = try File.readText(directory.join("inner")) otherwise "(gone)"
	if text != "kept" then print("d/inner holds {text}\n")
	let entries = try Directory.list(directory) otherwise return 4
	if entries.count() != 2 then print("d holds {entries.count()} entries\n")
	if not Directory.removeTree(base).isEmpty() then return 5
	return 0
end 'main'
```
```stdout
```
```exitcode
0
```

<!-- test: a-path-holding-a-nul-names-no-file-not-its-prefix -->
A path holding a NUL names no file on any lane — never the file named by the bytes before the NUL. Every
`File` operation on one answers as it would for a file that is not there, and the file the prefix names
is neither read, overwritten, moved nor deleted.
```maxon
function main() returns ExitCode
	let here = try FilePath.from(".") otherwise return 2
	let prefix = here.join("file-io-nul-probe")
	let holding = here.join("file-io-nul-probe\0x")
	let moved = here.join("file-io-nul-probe-moved")
	try File.writeText(prefix, content: "x") otherwise return 3
	print("exists {File.exists(holding)}\n")
	if let text = try File.readText(holding) 'read'
		print("readText answered {text}\n")
	end 'read' else (e) 'readRefused'
		print("readText refused {e.name}\n")
	end 'readRefused'
	try File.writeText(holding, content: "y") otherwise 'writeRefused'
		print("writeText refused\n")
	end 'writeRefused'
	try File.rename(holding, to: moved) otherwise (e) 'renameRefused'
		print("rename refused {e.name}\n")
	end 'renameRefused'
	try File.delete(holding) otherwise (e) 'deleteRefused'
		print("delete refused {e.name}\n")
	end 'deleteRefused'
	print("moved exists {File.exists(moved)}\n")
	let kept = try File.readText(prefix) otherwise "(gone)"
	print("prefix holds {kept}\n")
	try File.delete(moved) otherwise ignore
	try File.delete(prefix) otherwise ignore
	return 0
end 'main'
```
```stdout
exists false
readText refused notFound
writeText refused
rename refused notFound
delete refused notFound
moved exists false
prefix holds x
```
```exitcode
0
```

<!-- test: write-text-over-a-hidden-file-replaces-it -->
<!-- unsupported-targets: x64-linux, arm64-linux, arm64-macos, wasm32-wasi -->
Windows refuses to replace a hidden or a system file with one that is neither, so every write that replaces opens the file
that is there and empties it, as Go's `os.WriteFile` and `os.Create` do: the file holds the new text and keeps its attributes.
```maxon
let attributeToolDeadlineMs = 30000 as WaitDeadlineMs

// attrib prints a letter for each attribute in its first columns, and the path after them.
let attributeColumns = 16

function attributeTool(arguments StringArray) returns String
	let ran = try Subprocess.run(Executable.name("attrib"), arguments: arguments, deadline: attributeToolDeadlineMs) otherwise panic("attrib could not be run")
	if not ran.succeeded() then panic("attrib failed: {ran.stderr}")
	return ran.stdout.clone()
end 'attributeTool'

function markedFile(mark String) returns FilePath
	let path = FilePath from "test_write_over_a_marked_file.txt"
	try File.writeText(path, content: "the old text") otherwise panic("the file could not be made")
	_ = attributeTool([mark.clone(), path.path.clone()])
	return path
end 'markedFile'

function finish(door String, mark String, path FilePath)
	let listed = attributeTool([path.path.clone()])
	let letter = mark.sliceBytes(1, endPos: mark.byteLength())
	let text = try File.readText(path) otherwise "(unread)"
	print("{door} {mark}: [{text}] marked still: {listed.sliceBytes(0, endPos: attributeColumns).contains(letter)}\n")
	try File.delete(path) otherwise panic("the file could not be deleted")
end 'finish'

function writeThrough(path FilePath) throws FileWriteError
	let writer = try FileWriter.open(path)
	try writer.writeAllText("new")
end 'writeThrough'

function main() returns ExitCode
	for mark in ["+H", "+S"] 'marks'
		let first = markedFile(mark)
		try File.writeText(first, content: "new") otherwise (e) 'text'
			print("File.writeText {e.name} ")
		end 'text'
		finish("File.writeText", mark: mark, path: first)
		let second = markedFile(mark)
		try File.writeBinary(second, content: "new".toByteArray()) otherwise (e) 'binary'
			print("File.writeBinary {e.name} ")
		end 'binary'
		finish("File.writeBinary", mark: mark, path: second)
		let third = markedFile(mark)
		try writeThrough(third) otherwise (e) 'writer'
			print("FileWriter.open {e.name} ")
		end 'writer'
		finish("FileWriter.open", mark: mark, path: third)
	end 'marks'
	return 0
end 'main'
```
```stdout
File.writeText +H: [new] marked still: true
File.writeBinary +H: [new] marked still: true
FileWriter.open +H: [new] marked still: true
File.writeText +S: [new] marked still: true
File.writeBinary +S: [new] marked still: true
FileWriter.open +S: [new] marked still: true
```
```exitcode
0
```

<!-- test: a-child-s-output-goes-into-a-hidden-file -->
<!-- unsupported-targets: x64-linux, arm64-linux, arm64-macos, wasm32-wasi -->
A child's standard output and error replace a hidden file as a write of this program does.
```maxon
let childDeadlineMs = 30000 as WaitDeadlineMs

function hiddenFile(name String) returns FilePath
	let path = try FilePath.from(name) otherwise panic("not a path")
	try File.writeText(path, content: "a text longer than what the child writes") otherwise panic("the file could not be made")
	let ran = try Subprocess.run(Executable.name("attrib"), arguments: ["+H", name.clone()], deadline: childDeadlineMs) otherwise panic("attrib could not be run")
	if not ran.succeeded() then panic("attrib failed: {ran.stderr}")
	return path
end 'hiddenFile'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'child'
		print("out")
		printError("err")
		return 0
	end 'child'
	let output = hiddenFile("test_child_output_hidden_out.txt")
	let error = hiddenFile("test_child_output_hidden_err.txt")
	var child = Configuration.create(Executable.path(try Process.executablePath() otherwise return 1), deadline: childDeadlineMs)
	child.arguments = ["child"].clone()
	child.standardOutput = OutputDestination.file(output.clone())
	child.standardError = OutputDestination.file(error.clone())
	if let ran = try child.run() 'ran'
		print("succeeded {ran.succeeded()}\n")
	end 'ran' else (e) 'refused'
		print("{e.displayReason()}\n")
	end 'refused'
	print("[{try File.readText(output) otherwise "(unread)"}] [{try File.readText(error) otherwise "(unread)"}]\n")
	try File.delete(output) otherwise return 2
	try File.delete(error) otherwise return 3
	return 0
end 'main'
```
```stdout
succeeded true
[out] [err]
```
```exitcode
0
```

<!-- test: delete-removes-a-file-that-grants-nothing -->
<!-- unsupported-targets: x64-linux, arm64-linux, arm64-macos, wasm32-wasi -->
On Windows the right to remove a child of a directory deletes a file whatever the file's own access list gives, so
`File.delete` removes one that grants nothing, as Go's `os.Root` does.
```maxon
let accessToolDeadlineMs = 30000 as WaitDeadlineMs

function accessTool(arguments StringArray)
	let ran = try Subprocess.run(Executable.name("icacls"), arguments: arguments, deadline: accessToolDeadlineMs) otherwise panic("icacls could not be run")
	if not ran.succeeded() then panic("icacls failed: {ran.stderr}")
end 'accessTool'

// The reset comes first: a list that is not marked as inherited automatically keeps what it inherited as its own entries.
function refuseAll(path FilePath)
	accessTool([path.path.clone(), "/reset"])
	accessTool([path.path.clone(), "/inheritance:r"])
end 'refuseAll'

function main() returns ExitCode
	let base = try Directory.createTemporary("delete-granting-nothing-*") otherwise return 1
	let file = base.join("file")
	try File.writeText(file, content: "x") otherwise return 2
	refuseAll(file)
	let read = try File.readText(file) otherwise "(refused)"
	print("read {read}\n")
	var answer = "done"
	try File.delete(file) otherwise (e) 'refused'
		answer = e.name.clone()
	end 'refused'
	let there = File.exists(file)
	print("delete {answer}, there {there}\n")
	if there then accessTool([file.path.clone(), "/reset"])
	if not Directory.removeTree(base).isEmpty() then return 3
	return 0
end 'main'
```
```stdout
read (refused)
delete done, there false
```
```exitcode
0
```

<!-- test: delete-removes-a-file-that-grants-nothing-from-a-directory-that-is-not-listed -->
<!-- unsupported-targets: x64-linux, arm64-linux, arm64-macos, wasm32-wasi -->
A directory that lets a child go and does not let its entries be listed gives no right to read the file's attributes, and
`File.delete` removes the file all the same. A process that has the backup privilege on lists such a directory: the case holds
the listing to what the state of the privilege says of it, so that a list that denies nothing fails it.
```maxon
let accessToolDeadlineMs = 30000 as WaitDeadlineMs

// The fields of a row of whoami: the privilege's name, what it is for and its state.
let privilegeStateField = 2

// A tool is named by its path: a bash of Windows has a whoami of its own on PATH, which tells no privileges.
function systemTool(name String, arguments StringArray) returns String
	let root = try Process.environmentVariable("SystemRoot") otherwise panic("SystemRoot is not set")
	let path = try FilePath.from("{root}\\System32\\{name}.exe") otherwise panic("{root} is no path")
	let ran = try Subprocess.run(Executable.path(path), arguments: arguments, deadline: accessToolDeadlineMs) otherwise panic("{name} could not be run")
	if not ran.succeeded() then panic("{name} failed: {ran.stderr}")
	return ran.stdout.clone()
end 'systemTool'

function accessTool(arguments StringArray)
	_ = systemTool("icacls", arguments: arguments)
end 'accessTool'

// The state is a word of the system's language, so it is compared with that of a privilege that every token has on.
function backupIsEnabled() returns bool
	var states = StringArray.create(0)
	for line in systemTool("whoami", arguments: ["/priv", "/fo", "csv", "/nh"]).split("\r\n") 'lines'
		if not line.contains("SeBackupPrivilege") and not line.contains("SeChangeNotifyPrivilege") then continue 'lines'
		let fields = line.split("\",\"")
		let state = try fields.get(privilegeStateField) otherwise panic("whoami says no state in {line}")
		states.push(state.clone())
	end 'lines'
	return states.count() == 2 and states.get(0) == states.get(1)
end 'backupIsEnabled'

// The reset comes first: a list that is not marked as inherited automatically keeps what it inherited as its own entries.
function refuseAll(path FilePath)
	accessTool([path.path.clone(), "/reset"])
	accessTool([path.path.clone(), "/inheritance:r"])
end 'refuseAll'

function main() returns ExitCode
	let base = try Directory.createTemporary("delete-unlisted-*") otherwise return 1
	let unlisted = base.join("unlisted")
	try Directory.createAll(unlisted) otherwise return 2
	let file = unlisted.join("file")
	try File.writeText(file, content: "x") otherwise return 3
	refuseAll(file)
	refuseAll(unlisted)
	accessTool([unlisted.path.clone(), "/grant", "*S-1-1-0:(DC,X,RA,WD,AD)"])
	var listing = "listed"
	if let entries = try Directory.list(unlisted) 'listed'
		listing = "listed {entries.count()} entries"
	end 'listed' else (e) 'unlistable'
		listing = e.name
	end 'unlistable'
	let expected = "listed 1 entries" if backupIsEnabled() else "accessDenied"
	print("the listing is what the privilege makes it: {listing == expected}\n")
	if listing != expected then print("list {listing} where {expected} was expected\n")
	var answer = "done"
	try File.delete(file) otherwise (e) 'refused'
		answer = e.name.clone()
	end 'refused'
	accessTool([unlisted.path.clone(), "/grant", "*S-1-1-0:(F)"])
	let there = File.exists(file)
	print("delete {answer}, there {there}\n")
	if there then accessTool([file.path.clone(), "/reset"])
	if not Directory.removeTree(base).isEmpty() then return 4
	return 0
end 'main'
```
```stdout
the listing is what the privilege makes it: true
delete done, there false
```
```exitcode
0
```

<!-- test: write-text-of-shorter-content-leaves-nothing-of-the-longer -->
A write over a file with less than it held leaves nothing of the old text after the new.
```maxon
function writeThrough(path FilePath, content String) throws FileWriteError
	let writer = try FileWriter.open(path)
	try writer.writeAllText(content)
end 'writeThrough'

function held(path FilePath) returns String
	return try File.readText(path) otherwise "(unread)"
end 'held'

function main() returns ExitCode
	let path = FilePath from "test_write_shorter_content.txt"
	try File.writeText(path, content: "a much longer text") otherwise return 1
	try File.writeText(path, content: "short") otherwise return 2
	print("[{held(path)}]\n")
	try File.writeText(path, content: "a much longer text") otherwise return 3
	try writeThrough(path, content: "brief") otherwise return 4
	print("[{held(path)}]\n")
	try File.writeText(path, content: "") otherwise return 5
	print("[{held(path)}]\n")
	try File.delete(path) otherwise return 6
	return 0
end 'main'
```
```stdout
[short]
[brief]
[]
```
```exitcode
0
```

<!-- test: write-text-to-the-null-device-succeeds -->
<!-- unsupported-targets: x64-linux, arm64-linux, arm64-macos, wasm32-wasi -->
A device has no content to empty, so a write that replaces takes one as it is.
```maxon
function writeThrough(path FilePath) throws FileWriteError
	let writer = try FileWriter.open(path)
	try writer.writeAllText("discarded")
end 'writeThrough'

function main() returns ExitCode
	try File.writeText(FilePath from "NUL", content: "discarded") otherwise (e) 'refused'
		print("File.writeText: {e.name}\n")
		return 1
	end 'refused'
	try writeThrough(FilePath from "\\\\.\\NUL") otherwise (e) 'writerRefused'
		print("FileWriter.open: {e.name}\n")
		return 2
	end 'writerRefused'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: create-text-at-a-dangling-link-throws-already-exists -->
<!-- unsupported-targets: wasm32-wasi -->
A symbolic link holds its name whether or not what it names is there, so an exclusive create at one is `alreadyExists` and makes
nothing where the link points. Windows makes one only for an elevated or a developer's process, and any other holds nothing here.
A junction is no substitute: Windows refuses every create at one, as at a directory, with access denied.
```maxon
let linkToolDeadlineMs = 30000 as WaitDeadlineMs

let refusedAnswer = "File.createText alreadyExists, FileWriter.openNew alreadyExists, target made false"

function ranTool(tool String, arguments StringArray) returns bool
	let ran = try Subprocess.run(Executable.name(tool.clone()), arguments: arguments, deadline: linkToolDeadlineMs) otherwise return false
	return ran.succeeded()
end 'ranTool'

function openNew(path FilePath) throws FileWriteError
	let writer = try FileWriter.openNew(path)
	try writer.writeAllText("new")
end 'openNew'

// answered prints how the creates at a link were answered where that is not refusedAnswer.
function answered(link FilePath, target FilePath)
	var text = "made"
	try File.createText(link, content: "new") otherwise (e) 'textRefused'
		text = e.name.clone()
	end 'textRefused'
	var opened = "made"
	try openNew(link) otherwise (e) 'openRefused'
		opened = e.name.clone()
	end 'openRefused'
	let answer = "File.createText {text}, FileWriter.openNew {opened}, target made {File.exists(target)}"
	if answer != refusedAnswer then print("{answer}\n")
end 'answered'

function main() returns ExitCode
	let base = try Directory.createTemporary("dangling-create-*") otherwise return 1
	let target = base.join("target")
	let link = base.join("link")
	#if os(Windows)
		if ranTool("cmd", arguments: ["/c", "mklink", link.path.clone(), target.path.clone()]) 'planted'
			answered(link, target: target)
		end 'planted'
	#else
		if not ranTool("ln", arguments: ["-s", target.path.clone(), link.path.clone()]) then return 2
		answered(link, target: target)
	#endif
	if not Directory.removeTree(base).isEmpty() then return 3
	return 42
end 'main'
```
```exitcode
42
```
```stdout
```

<!-- test: delete-refuses-a-link-of-any-kind-as-is-link-and-leaves-it -->
<!-- unsupported-targets: wasm32-wasi -->
`File.delete` of a link is `isLink`, whether it names a file, a directory or nothing: the link stays, and so does what it names.
`Link.delete` then deletes it. On Windows a junction is such a link too; a symbolic link there takes an elevated or a developer's
process, and any other holds the junctions alone. A file, or a link to one, spelled with a separator at its end is `notFound`, and
stays. The case prints only what differs from that.
```maxon
let linkToolDeadlineMs = 30000 as WaitDeadlineMs

function ranTool(tool String, arguments StringArray) returns bool
	let ran = try Subprocess.run(Executable.name(tool.clone()), arguments: arguments, deadline: linkToolDeadlineMs) otherwise return false
	return ran.succeeded()
end 'ranTool'

function symbolicLink(link FilePath, target FilePath, toDirectory bool) returns bool
	#if os(Windows)
		var arguments = ["/c", "mklink", link.path.clone(), target.path.clone()]
		if toDirectory then arguments = ["/c", "mklink", "/D", link.path.clone(), target.path.clone()]
		return ranTool("cmd", arguments: arguments)
	#else
		return ranTool("ln", arguments: ["-s", target.path.clone(), link.path.clone()])
	#endif
end 'symbolicLink'

#if os(Windows)
	function junction(link FilePath, target FilePath)
		if not ranTool("cmd", arguments: ["/c", "mklink", "/J", link.path.clone(), target.path.clone()]) then panic("no junction {link.path}")
	end 'junction'

	function plantJunctions(base FilePath, mutates links FilePathArray)
		links.push(base.join("junction"))
		junction(base.join("junction"), target: base.join("directory"))
		let gone = base.join("gone")
		try Directory.createAll(gone) otherwise panic("cannot make {gone.path}")
		links.push(base.join("dangling-junction"))
		junction(base.join("dangling-junction"), target: gone)
		try Directory.delete(gone) otherwise panic("cannot remove {gone.path}")
	end 'plantJunctions'
#endif

function plantSymbolicLinks(base FilePath, mutates links FilePathArray)
	if not symbolicLink(base.join("file-link"), target: base.join("file"), toDirectory: false) 'unmade'
		#if os(Windows)
			return
		#else
			panic("no symbolic link")
		#endif
	end 'unmade'
	links.push(base.join("file-link"))
	if not symbolicLink(base.join("directory-link"), target: base.join("directory"), toDirectory: true) then panic("no directory link")
	links.push(base.join("directory-link"))
	if not symbolicLink(base.join("dangling-file-link"), target: base.join("nowhere"), toDirectory: false) then panic("no dangling link")
	links.push(base.join("dangling-file-link"))
	if not symbolicLink(base.join("dangling-directory-link"), target: base.join("nowhere"), toDirectory: true) then panic("no dangling link")
	links.push(base.join("dangling-directory-link"))
end 'plantSymbolicLinks'

function entryThere(path FilePath) returns bool
	_ = try File.linkMode(path) otherwise return false
	return true
end 'entryThere'

function judge(link FilePath)
	var answer = "done"
	try File.delete(link) otherwise (e) 'refused'
		answer = "{e.name}, {e.failure().name}"
	end 'refused'
	let there = entryThere(link)
	if answer != "isLink, failed" or not there then print("{link.filename()}: File.delete answered {answer}, the link there {there}\n")
	var unlinked = "done"
	try Link.delete(link) otherwise (e) 'kept'
		unlinked = e.name.clone()
	end 'kept'
	if unlinked != "done" or entryThere(link) then print("{link.filename()}: Link.delete answered {unlinked}, the link there {entryThere(link)}\n")
end 'judge'

// A separator at the end asks for a directory, which a file and a link to one are not.
function judgeSeparated(entry FilePath)
	let closed = try FilePath.from("{entry.path}/") otherwise panic("{entry.path}/ is no path")
	var answer = "done"
	try File.delete(closed) otherwise (e) 'refused'
		answer = e.name.clone()
	end 'refused'
	let there = entryThere(entry)
	if answer != "notFound" or not there then print("{entry.filename()}/: File.delete answered {answer}, the entry there {there}\n")
end 'judgeSeparated'

function expectKept(path FilePath)
	let text = try File.readText(path) otherwise "(unread)"
	if text != "kept" then print("{path.filename()} holds '{text}'\n")
end 'expectKept'

function main() returns ExitCode
	let base = try Directory.createTemporary("delete-link-*") otherwise return 1
	let directory = base.join("directory")
	try File.writeText(base.join("file"), content: "kept") otherwise return 2
	try Directory.createAll(directory) otherwise return 3
	try File.writeText(directory.join("inner"), content: "kept") otherwise return 4
	var links = FilePathArray.create(0)
	#if os(Windows)
		plantJunctions(base, links: links)
	#endif
	plantSymbolicLinks(base, links: links)
	judgeSeparated(base.join("file"))
	if entryThere(base.join("file-link")) then judgeSeparated(base.join("file-link"))
	for link in links 'each'
		judge(link)
	end 'each'
	expectKept(base.join("file"))
	expectKept(directory.join("inner"))
	if entryThere(base.join("nowhere")) or entryThere(base.join("gone")) then print("a dangling link's target was made\n")
	if not Directory.removeTree(base).isEmpty() then return 5
	return 0
end 'main'
```
```stdout
```
```exitcode
0
```

<!-- test: delete-of-a-path-that-ends-in-a-separator-deletes-nothing -->
<!-- unsupported-targets: wasm32-wasi -->
A path that ends in a separator names the directory it leads to, never the link or the file before the separator, and
`File.delete` of one deletes nothing: a directory there, through a link or a junction too, is `isDirectory`, and after a
file, a link to one or a link whose target is gone nothing is there (`notFound`). The case prints only what differs from that.
```maxon
#if os(Windows)
	let linkToolDeadlineMs = 30000 as WaitDeadlineMs

	function junction(link FilePath, target FilePath)
		var arguments = ["/c", "mklink", "/J", link.path.clone(), target.path.clone()]
		let ran = try Subprocess.run(Executable.name("cmd"), arguments: arguments, deadline: linkToolDeadlineMs) otherwise panic("cmd did not run")
		if not ran.succeeded() then panic("no junction {link.path}")
	end 'junction'
#endif

// Windows makes a symbolic link only for an elevated process or in Developer Mode. Where this process makes none, the refusal
// is held to notPermitted, and the case holds what needs no link.
function mayLink() returns bool
	#if os(Windows)
		let probe = try Directory.createTemporary("may-link-*") otherwise panic("no temporary directory")
		var made = true
		try Link.create(probe.join("link"), target: "nowhere") otherwise (e) 'refused'
			if e != LinkCreateError.notPermitted then print("Link.create is refused as {e.name}\n")
			made = false
		end 'refused'
		_ = Directory.removeTree(probe)
		return made
	#else
		return true
	#endif
end 'mayLink'

function linked(link FilePath, target String)
	try Link.create(link, target: target) otherwise (e) 'refused'
		panic("no link {link.path}: {e.name}")
	end 'refused'
end 'linked'

function spelled(entry FilePath, separators String) returns FilePath
	return try FilePath.from("{entry.path}{separators}") otherwise panic("{entry.path}{separators} is no path")
end 'spelled'

function entryThere(path FilePath) returns bool
	_ = try File.linkMode(path) otherwise return false
	return true
end 'entryThere'

function planted(directory FilePath)
	try Directory.createAll(directory) otherwise panic("no directory {directory.path}")
end 'planted'

function filled(directory FilePath)
	planted(directory)
	try File.writeText(directory.join("inner"), content: "kept") otherwise panic("no file in {directory.path}")
end 'filled'

function expectKept(path FilePath)
	let text = try File.readText(path) otherwise "(unread)"
	if text != "kept" then print("{path.path} holds '{text}'\n")
end 'expectKept'

// The entry is deleted by its path with one separator and with two after it, and stays both times.
function judge(entry FilePath, wanted String)
	for separators in ["/", "//"] 'spellings'
		var answer = "done"
		try File.delete(spelled(entry, separators: separators)) otherwise (e) 'refused'
			answer = e.name.clone()
		end 'refused'
		let there = entryThere(entry)
		if answer != wanted or not there then print("{entry.filename()}{separators}: File.delete answered {answer}, the entry there {there}\n")
	end 'spellings'
end 'judge'

function main() returns ExitCode
	let base = try Directory.createTemporary("delete-separated-*") otherwise return 1
	let file = base.join("file")
	try File.writeText(file, content: "kept") otherwise return 2
	planted(base.join("empty"))
	filled(base.join("filled"))
	judge(base.join("empty"), wanted: "isDirectory")
	judge(base.join("filled"), wanted: "isDirectory")
	judge(file, wanted: "notFound")
	#if os(Windows)
		junction(base.join("junction-to-empty"), target: base.join("empty"))
		junction(base.join("junction-to-filled"), target: base.join("filled"))
		planted(base.join("gone"))
		junction(base.join("dangling-junction"), target: base.join("gone"))
		try Directory.delete(base.join("gone")) otherwise return 3
		judge(base.join("junction-to-empty"), wanted: "isDirectory")
		judge(base.join("junction-to-filled"), wanted: "isDirectory")
		judge(base.join("dangling-junction"), wanted: "notFound")
	#endif
	if mayLink() 'links'
		linked(base.join("link-to-empty"), target: "empty")
		linked(base.join("link-to-filled"), target: "filled")
		linked(base.join("file-link"), target: "file")
		linked(base.join("dangling-link"), target: "nowhere")
		judge(base.join("link-to-empty"), wanted: "isDirectory")
		judge(base.join("link-to-filled"), wanted: "isDirectory")
		judge(base.join("file-link"), wanted: "notFound")
		judge(base.join("dangling-link"), wanted: "notFound")
	end 'links'
	if not Directory.isDirectory(base.join("empty")) then print("the empty directory is gone\n")
	expectKept(base.join("filled").join("inner"))
	expectKept(file)
	if entryThere(base.join("nowhere")) or entryThere(base.join("gone")) then print("a dangling link's target was made\n")
	if not Directory.removeTree(base).isEmpty() then return 4
	return 0
end 'main'
```
```stdout
```
```exitcode
0
```

<!-- test: create-link-is-read-back-and-read-through -->
<!-- unsupported-targets: wasm32-wasi -->
`Link.create` stores its target as given: a relative one is read from the link's directory, an absolute one as it is, and
one that names nothing makes a link all the same. On Windows each `/` of the target is written `\`, without which the link
would lead nowhere. The case prints only what differs from that.
```maxon
// native-only: outsideMachine on windows
#if os(Windows)
	let storedOfSlashes = "nowhere\\at all"
#else
	let storedOfSlashes = "nowhere/at all"
#endif

// Windows makes a symbolic link only for an elevated process or in Developer Mode. Where this process makes none, the refusal
// is held to notPermitted, and the case holds what needs no link.
function mayLink() returns bool
	#if os(Windows)
		let probe = try Directory.createTemporary("may-link-*") otherwise panic("no temporary directory")
		var made = true
		try Link.create(probe.join("link"), target: "nowhere") otherwise (e) 'refused'
			if e != LinkCreateError.notPermitted then print("Link.create is refused as {e.name}\n")
			made = false
		end 'refused'
		_ = Directory.removeTree(probe)
		return made
	#else
		return true
	#endif
end 'mayLink'

function expect(said String, wanted String)
	if said != wanted then print("'{said}' where '{wanted}' was expected\n")
end 'expect'

function described(link FilePath) returns String
	let stored = try Link.target(link) otherwise "(unread)"
	let through = try File.readText(link) otherwise "(nothing)"
	let mode = try File.linkMode(link) otherwise panic("no mode of the link")
	return "{link.filename()}: {mode.kind.name}, holds {stored.replace(link.path.replace(link.filename(), with: ""), with: "BASE/")}, reads {through}"
end 'described'

function main() returns ExitCode
	if not mayLink() then return 0
	let base = try Directory.createTemporary("create-link-*") otherwise return 1
	try File.writeText(base.join("target"), content: "kept") otherwise return 2
	let relative = base.join("relative")
	let absolute = base.join("absolute")
	let dangling = base.join("dangling")
	try Link.create(relative, target: "target") otherwise return 3
	try Link.create(absolute, target: base.join("target").path) otherwise return 4
	try Link.create(dangling, target: "nowhere/at all") otherwise return 5
	expect(described(relative), wanted: "relative: symbolicLink, holds target, reads kept")
	expect(described(absolute), wanted: "absolute: symbolicLink, holds BASE/target, reads kept")
	expect(described(dangling), wanted: "dangling: symbolicLink, holds {storedOfSlashes}, reads (nothing)")
	if File.exists(dangling) then print("a dangling link exists\n")
	if not Directory.removeTree(base).isEmpty() then return 6
	return 0
end 'main'
```
```stdout
```
```exitcode
0
```

<!-- test: create-link-over-an-entry-throws-already-exists -->
<!-- unsupported-targets: wasm32-wasi -->
An entry at the path of the link, a dangling link included, is `alreadyExists`, and stays as it was. The case prints only
what differs from that.
```maxon
// Windows makes a symbolic link only for an elevated process or in Developer Mode. Where this process makes none, the refusal
// is held to notPermitted, and the case holds what needs no link.
function mayLink() returns bool
	#if os(Windows)
		let probe = try Directory.createTemporary("may-link-*") otherwise panic("no temporary directory")
		var made = true
		try Link.create(probe.join("link"), target: "nowhere") otherwise (e) 'refused'
			if e != LinkCreateError.notPermitted then print("Link.create is refused as {e.name}\n")
			made = false
		end 'refused'
		_ = Directory.removeTree(probe)
		return made
	#else
		return true
	#endif
end 'mayLink'

function expect(said String, wanted String)
	if said != wanted then print("'{said}' where '{wanted}' was expected\n")
end 'expect'

function answered(path FilePath) returns String
	var answer = "made"
	try Link.create(path, target: "other") otherwise (e) 'refused'
		answer = "{e.name}, {e.failure().name}"
	end 'refused'
	let mode = try File.linkMode(path) otherwise panic("no entry at the path")
	return "{path.filename()}: {answer}; still a {mode.kind.name}"
end 'answered'

function main() returns ExitCode
	let base = try Directory.createTemporary("create-over-*") otherwise return 1
	let existing = base.join("file")
	let directory = base.join("directory")
	let dangling = base.join("dangling")
	try File.writeText(existing, content: "kept") otherwise return 2
	try Directory.createAll(directory) otherwise return 3
	expect(answered(existing), wanted: "file: alreadyExists, alreadyExists; still a regular")
	expect(answered(directory), wanted: "directory: alreadyExists, alreadyExists; still a directory")
	if mayLink() 'linked'
		try Link.create(dangling, target: "nowhere") otherwise return 4
		expect(answered(dangling), wanted: "dangling: alreadyExists, alreadyExists; still a symbolicLink")
		let stored = try Link.target(dangling) otherwise return 6
		expect(stored, wanted: "nowhere")
		if File.exists(base.join("nowhere")) then print("the dangling link's target was made\n")
	end 'linked'
	let text = try File.readText(existing) otherwise return 5
	expect(text, wanted: "kept")
	if not Directory.removeTree(base).isEmpty() then return 7
	return 0
end 'main'
```
```stdout
```
```exitcode
0
```

<!-- test: create-link-refuses-a-missing-parent-and-a-target-no-link-holds -->
<!-- unsupported-targets: wasm32-wasi -->
A path whose parent is missing or is a file is `notFound`, and an empty target or one with a NUL byte `invalidTarget`, which
makes nothing.
```maxon
function answered(path FilePath, target String) returns String
	try Link.create(path, target: target) otherwise (e) 'refused'
		return "{e.name}, {e.failure().name}"
	end 'refused'
	return "made"
end 'answered'

function main() returns ExitCode
	let base = try Directory.createTemporary("create-refused-*") otherwise return 1
	let link = base.join("link")
	try File.writeText(base.join("file"), content: "kept") otherwise return 2
	print("missing parent: {answered(base.join("missing").join("link"), target: "x")}\n")
	print("file as parent: {answered(base.join("file").join("link"), target: "x")}\n")
	print("empty target: {answered(link, target: "")}\n")
	print("NUL in target: {answered(link, target: "a\0b")}\n")
	let entries = try Directory.list(base) otherwise return 3
	print("entries {entries.count()}\n")
	if not Directory.removeTree(base).isEmpty() then return 4
	return 0
end 'main'
```
```stdout
missing parent: notFound, notFound
file as parent: notFound, notFound
empty target: invalidTarget, failed
NUL in target: invalidTarget, failed
entries 1
```
```exitcode
0
```

<!-- test: link-create-of-a-missing-directory-works-once-it-is-made -->
<!-- unsupported-targets: wasm32-wasi -->
A link of Windows is of a file or of a directory, by what its target is as the link is made. `directoryIfMissing` makes one of a
directory where nothing is there yet, so that it leads into the directory once that is made; where the target is a file it
changes nothing. The case prints only what differs from that.
```maxon
// native-only: outsideMachine on windows
// Windows makes a symbolic link only for an elevated process or in Developer Mode. Where this process makes none, the refusal
// is held to notPermitted, and the case holds what needs no link.
function mayLink() returns bool
	#if os(Windows)
		let probe = try Directory.createTemporary("may-link-*") otherwise panic("no temporary directory")
		var made = true
		try Link.create(probe.join("link"), target: "nowhere") otherwise (e) 'refused'
			if e != LinkCreateError.notPermitted then print("Link.create is refused as {e.name}\n")
			made = false
		end 'refused'
		_ = Directory.removeTree(probe)
		return made
	#else
		return true
	#endif
end 'mayLink'

function expect(said String, wanted String)
	if said != wanted then print("'{said}' where '{wanted}' was expected\n")
end 'expect'

function textAt(path FilePath) returns String
	return try File.readText(path) otherwise (e) 'unread'
		return e.name.clone()
	end 'unread'
end 'textAt'

function namesIn(directory FilePath) returns String
	let entries = try Directory.list(directory) otherwise (e) 'unlisted'
		return e.name.clone()
	end 'unlisted'
	var names = StringArray.create(0)
	for entry in entries 'entries'
		names.push(entry.filename())
	end 'entries'
	names.sort()
	return names.joined(" ")
end 'namesIn'

function main() returns ExitCode
	if not mayLink() then return 0
	let base = try Directory.createTemporary("link-early-*") otherwise return 1
	let later = base.join("later")
	try File.writeText(base.join("file"), content: "a file") otherwise return 2
	try Link.create(base.join("relative"), target: "later", directoryIfMissing: true) otherwise return 3
	try Link.create(base.join("absolute"), target: later.path, directoryIfMissing: true) otherwise return 4
	try Link.create(base.join("to-file"), target: "file", directoryIfMissing: true) otherwise return 5
	for name in ["relative", "absolute"] 'broken'
		if not Link.exists(base.join(name)) or Directory.exists(base.join(name)) then print("{name} does not start as a broken link\n")
	end 'broken'
	try Directory.createAll(later) otherwise return 6
	for name in ["relative", "absolute"] 'links'
		try File.writeText(base.join(name).join(name), content: name) otherwise return 7
	end 'links'
	for (link, name) in [("relative", "absolute"), ("absolute", "relative")] 'crossed'
		expect(textAt(base.join(link).join(name)), wanted: name)
	end 'crossed'
	expect(namesIn(base.join("relative")), wanted: namesIn(later))
	expect(textAt(base.join("to-file")), wanted: "a file")
	if not Directory.removeTree(base).isEmpty() then return 8
	return 0
end 'main'
```
```stdout
```
```exitcode
0
```

<!-- test: link-create-without-the-privilege-is-not-permitted -->
<!-- unsupported-targets: x64-linux, arm64-linux, arm64-macos, wasm32-wasi -->
Windows makes a symbolic link only for an elevated process or in Developer Mode. Without either `Link.create` is
`notPermitted` and leaves nothing at the path: no junction is made in the link's place, though one takes no privilege. A process
that may make links makes all three.
```maxon
// answered is what Link.create answers with what it leaves at the path.
function answered(link FilePath, target String, directoryIfMissing bool) returns String
	var answer = "made"
	try Link.create(link, target: target, directoryIfMissing: directoryIfMissing) otherwise (e) 'refused'
		answer = e.name.clone()
	end 'refused'
	let mode = try File.linkMode(link) otherwise return "{answer}, nothing there"
	return "{answer}, a {mode.kind.name} there"
end 'answered'

function main() returns ExitCode
	let base = try Directory.createTemporary("link-privilege-*") otherwise return 1
	let directory = base.join("directory")
	try Directory.createAll(directory) otherwise return 2
	var answers = StringArray.create(0)
	answers.push(answered(base.join("to-directory"), target: directory.path, directoryIfMissing: false))
	answers.push(answered(base.join("to-nothing"), target: base.join("missing").path, directoryIfMissing: true))
	answers.push(answered(base.join("to-no-file"), target: "missing", directoryIfMissing: false))
	let permitted = answers.get(0) == "made, a symbolicLink there"
	let wanted = "made, a symbolicLink there" if permitted else "notPermitted, nothing there"
	for answer in answers 'answers'
		if answer != wanted then print("Link.create: {answer}, where the process {"may" if permitted else "may not"} make a link\n")
	end 'answers'
	try Link.createJunction(base.join("junction"), target: directory) otherwise (e) 'unmade'
		print("Link.createJunction is refused as {e.name}\n")
	end 'unmade'
	if not Directory.removeTree(base).isEmpty() then return 3
	return 0
end 'main'
```
```stdout
```
```exitcode
0
```

<!-- test: link-exists-of-a-broken-link-and-of-a-loop -->
<!-- unsupported-targets: wasm32-wasi -->
`Link.exists` and `Link.target` are of the link itself, so one whose target is gone and one that leads back to itself are links
as any other, and give the text of one step. A file, a directory and nothing are none. The case prints only what differs from
that.
```maxon
// Windows makes a symbolic link only for an elevated process or in Developer Mode. Where this process makes none, the refusal
// is held to notPermitted, and the case holds what needs no link.
function mayLink() returns bool
	#if os(Windows)
		let probe = try Directory.createTemporary("may-link-*") otherwise panic("no temporary directory")
		var made = true
		try Link.create(probe.join("link"), target: "nowhere") otherwise (e) 'refused'
			if e != LinkCreateError.notPermitted then print("Link.create is refused as {e.name}\n")
			made = false
		end 'refused'
		_ = Directory.removeTree(probe)
		return made
	#else
		return true
	#endif
end 'mayLink'

function expect(path FilePath, wanted String)
	var said = "exists {Link.exists(path)}, "
	if let text = try Link.target(path) 'read'
		said = "{said}holds {text}"
	end 'read' else (e) 'refused'
		said = "{said}{e.name}, {e.failure().name}"
	end 'refused'
	if said != wanted then print("{path.filename()}: {said}, where '{wanted}' was expected\n")
end 'expect'

function main() returns ExitCode
	let base = try Directory.createTemporary("link-exists-*") otherwise return 1
	try File.writeText(base.join("file"), content: "kept") otherwise return 2
	try Directory.createAll(base.join("directory")) otherwise return 3
	expect(base.join("file"), wanted: "exists false, notALink, failed")
	expect(base.join("directory"), wanted: "exists false, notALink, failed")
	expect(base.join("missing"), wanted: "exists false, notFound, notFound")
	expect(base.join("file\0x"), wanted: "exists false, notFound, notFound")
	expect(base.join("file").join("below"), wanted: "exists false, notFound, notFound")
	if mayLink() 'links'
		for (name, target) in [("to-file", "file"), ("to-directory", "directory"), ("broken", "nowhere"), ("loop", "loop"), ("there", "back"), ("back", "there")] 'each'
			try Link.create(base.join(name), target: target) otherwise return 4
			expect(base.join(name), wanted: "exists true, holds {target}")
		end 'each'
	end 'links'
	if not Directory.removeTree(base).isEmpty() then return 5
	return 0
end 'main'
```
```stdout
```
```exitcode
0
```

<!-- test: link-delete-leaves-what-the-link-leads-to -->
<!-- unsupported-targets: wasm32-wasi -->
`Link.delete` deletes a link, whether it leads to a file, a directory, nothing or itself, and what it leads to stays as it was.
A file and a directory, empty or not, are `notALink` and stay, and where nothing is it is `notFound`. The case prints only what
differs from that.
```maxon
// Windows makes a symbolic link only for an elevated process or in Developer Mode. Where this process makes none, the refusal
// is held to notPermitted, and the case holds what needs no link.
function mayLink() returns bool
	#if os(Windows)
		let probe = try Directory.createTemporary("may-link-*") otherwise panic("no temporary directory")
		var made = true
		try Link.create(probe.join("link"), target: "nowhere") otherwise (e) 'refused'
			if e != LinkCreateError.notPermitted then print("Link.create is refused as {e.name}\n")
			made = false
		end 'refused'
		_ = Directory.removeTree(probe)
		return made
	#else
		return true
	#endif
end 'mayLink'

function entryThere(path FilePath) returns bool
	_ = try File.linkMode(path) otherwise return false
	return true
end 'entryThere'

function expect(path FilePath, wanted String, left bool)
	var answer = "done"
	try Link.delete(path) otherwise (e) 'refused'
		answer = "{e.name}, {e.failure().name}"
	end 'refused'
	let there = entryThere(path)
	if answer != wanted or there != left then print("{path.filename()}: Link.delete answered {answer}, the entry there {there}\n")
end 'expect'

function expectKept(path FilePath)
	let text = try File.readText(path) otherwise "(unread)"
	if text != "kept" then print("{path.filename()} holds '{text}'\n")
end 'expectKept'

function main() returns ExitCode
	let base = try Directory.createTemporary("link-delete-*") otherwise return 1
	let filled = base.join("filled")
	let empty = base.join("empty")
	try File.writeText(base.join("file"), content: "kept") otherwise return 2
	try Directory.createAll(filled) otherwise return 3
	try Directory.createAll(empty) otherwise return 3
	try File.writeText(filled.join("inner"), content: "kept") otherwise return 4
	#if os(Windows)
		for (name, target) in [("junction", filled.clone()), ("junction-to-empty", empty.clone()), ("broken-junction", base.join("nowhere"))] 'junctions'
			try Link.createJunction(base.join(name), target: target) otherwise return 5
			expect(base.join(name), wanted: "done", left: false)
		end 'junctions'
	#endif
	if mayLink() 'links'
		for (name, target) in [("to-file", "file"), ("to-filled", "filled"), ("to-empty", "empty"), ("broken", "nowhere"), ("loop", "loop")] 'each'
			try Link.create(base.join(name), target: target) otherwise return 6
			expect(base.join(name), wanted: "done", left: false)
		end 'each'
	end 'links'
	expect(base.join("file"), wanted: "notALink, failed", left: true)
	expect(filled, wanted: "notALink, failed", left: true)
	expect(empty, wanted: "notALink, failed", left: true)
	expect(base.join("missing"), wanted: "notFound, notFound", left: false)
	expect(base.join("file").join("below"), wanted: "notFound, notFound", left: false)
	expectKept(base.join("file"))
	expectKept(filled.join("inner"))
	if not Directory.isDirectory(empty) then print("the empty directory is gone\n")
	if entryThere(base.join("nowhere")) then print("a broken link's target was made\n")
	if not Directory.removeTree(base).isEmpty() then return 7
	return 0
end 'main'
```
```stdout
```
```exitcode
0
```

<!-- test: each-kind-of-entry-has-one-type-whose-delete-takes-it -->
<!-- unsupported-targets: wasm32-wasi -->
A file, a directory and a link are each taken by the `delete` of one type, `File`, `Directory` and `Link`, and by no other's: a
link is `isLink` to `File.delete` and `Directory.delete`, a directory `isDirectory` to `File.delete`, a file `notADirectory` to
`Directory.delete`, and both `notALink` to `Link.delete`. What a delete refuses stays, and what a link leads to stays when the link
goes. A path that ends in a separator names the directory it leads to, so there no answer is `isLink`: a link to a directory is
`deleteFailed` to `Directory.delete`, and where no directory is every delete is `notFound`. The case prints only what differs from
that.
```maxon
// Windows makes a symbolic link only for an elevated process or in Developer Mode. Where this process makes none, the refusal
// is held to notPermitted, and the case holds what needs no link.
function mayLink() returns bool
	#if os(Windows)
		let probe = try Directory.createTemporary("may-link-*") otherwise panic("no temporary directory")
		var made = true
		try Link.create(probe.join("link"), target: "nowhere") otherwise (e) 'refused'
			if e != LinkCreateError.notPermitted then print("Link.create is refused as {e.name}\n")
			made = false
		end 'refused'
		_ = Directory.removeTree(probe)
		return made
	#else
		return true
	#endif
end 'mayLink'

enum Deleter
	link
	file
	directory
end 'Deleter'

let done = "done"

function deletedAsLink(path FilePath) returns String
	try Link.delete(path) otherwise (e) 'refused'
		return e.name.clone()
	end 'refused'
	return done.clone()
end 'deletedAsLink'

function deletedAsFile(path FilePath) returns String
	try File.delete(path) otherwise (e) 'refused'
		return e.name.clone()
	end 'refused'
	return done.clone()
end 'deletedAsFile'

function deletedAsDirectory(path FilePath) returns String
	try Directory.delete(path) otherwise (e) 'refused'
		return e.name.clone()
	end 'refused'
	return done.clone()
end 'deletedAsDirectory'

function deletedBy(deleter Deleter, path FilePath) returns String
	return match deleter 'deleter'
		link gives deletedAsLink(path)
		file gives deletedAsFile(path)
		directory gives deletedAsDirectory(path)
	end 'deleter'
end 'deletedBy'

function linkModeAt(path FilePath) returns String
	let mode = try File.linkMode(path) otherwise (e) 'refused'
		return e.name.clone()
	end 'refused'
	return mode.kind.name.clone()
end 'linkModeAt'

function entryThere(path FilePath) returns bool
	return linkModeAt(path) != "notFound"
end 'entryThere'

function targetAt(path FilePath) returns String
	return try Link.target(path) otherwise (e) 'refused'
		return e.name.clone()
	end 'refused'
end 'targetAt'

function linkedAt(path FilePath) returns String
	try Link.create(path, target: "other") otherwise (e) 'refused'
		return e.name.clone()
	end 'refused'
	return "made"
end 'linkedAt'

function joinedAt(path FilePath, target FilePath) returns String
	try Link.createJunction(path, target: target) otherwise (e) 'refused'
		return e.name.clone()
	end 'refused'
	return "made"
end 'joinedAt'

function expect(subject String, said String, wanted String)
	if said != wanted then print("{subject}: {said}, where {wanted} was expected\n")
end 'expect'

// The answers of the calls that delete nothing: whether a link is there, its text, whether a file or a directory is, and its kind.
function judgeLooks(entry FilePath, link bool, target String, file bool, directory bool, kind String)
	let name = entry.filename()
	expect("Link.exists of {name}", said: "{Link.exists(entry)}", wanted: "{link}")
	expect("Link.target of {name}", said: targetAt(entry), wanted: target)
	expect("File.exists of {name}", said: "{File.exists(entry)}", wanted: "{file}")
	expect("Directory.exists of {name}", said: "{Directory.exists(entry)}", wanted: "{directory}")
	expect("File.linkMode of {name}", said: linkModeAt(entry), wanted: kind)
end 'judgeLooks'

// A link takes no name that is there.
function judgeTaken(entry FilePath, elsewhere FilePath)
	#if os(Windows)
		let junctionAnswer = "alreadyExists"
	#else
		let junctionAnswer = "unsupported"
	#endif
	let kind = linkModeAt(entry)
	expect("Link.create at {entry.filename()}", said: linkedAt(entry), wanted: "alreadyExists")
	expect("Link.createJunction at {entry.filename()}", said: joinedAt(entry, target: elsewhere), wanted: junctionAnswer)
	expect("{entry.filename()} once it was not replaced", said: linkModeAt(entry), wanted: kind)
end 'judgeTaken'

function wantedOf(deleter Deleter, link String, file String, directory String) returns String
	return match deleter 'deleter'
		link gives link.clone()
		file gives file.clone()
		directory gives directory.clone()
	end 'deleter'
end 'wantedOf'

// The deletes that refuse the entry are asked first, each of which leaves it, and then the one that takes it.
function judgeDeletes(path FilePath, entry FilePath, link String, file String, directory String)
	let spelled = path.path.replace("{entry.path.replace(entry.filename(), with: "")}", with: "")
	for deleter in Deleter.allCases 'refusals'
		let wanted = wantedOf(deleter, link: link, file: file, directory: directory)
		if wanted == done then continue 'refusals'
		expect("{deleter.name} delete of {spelled}", said: deletedBy(deleter, path: path), wanted: wanted)
		if not entryThere(entry) then print("the {deleter.name} delete of {spelled} left nothing there\n")
	end 'refusals'
	for deleter in Deleter.allCases 'takes'
		if wantedOf(deleter, link: link, file: file, directory: directory) != done then continue 'takes'
		expect("{deleter.name} delete of {spelled}", said: deletedBy(deleter, path: path), wanted: done)
		if entryThere(entry) then print("{spelled} is there after the {deleter.name} delete\n")
	end 'takes'
end 'judgeDeletes'

function spelled(entry FilePath, separators String) returns FilePath
	return try FilePath.from("{entry.path}{separators}") otherwise panic("{entry.path}{separators} is no path")
end 'spelled'

// The entry by its path with one separator and with two after it: no spelling is a link's, and no link goes.
function judgeSeparated(entry FilePath, link String, file String, directory String)
	for separators in ["/", "//"] 'spellings'
		let path = spelled(entry, separators: separators)
		expect("Link.exists of {entry.filename()}{separators}", said: "{Link.exists(path)}", wanted: "false")
		expect("Link.target of {entry.filename()}{separators}", said: targetAt(path), wanted: link)
		judgeDeletes(path, entry: entry, link: link, file: file, directory: directory)
	end 'spellings'
end 'judgeSeparated'

function judgeLink(entry FilePath, target FilePath, elsewhere FilePath, file bool, directory bool, kind String)
	judgeLooks(entry, link: true, target: target.path, file: file, directory: directory, kind: kind)
	judgeTaken(entry, elsewhere: elsewhere)
	if directory 'leads'
		judgeSeparated(entry, link: "notALink", file: "isDirectory", directory: "deleteFailed")
	end 'leads' else 'ends'
		judgeSeparated(entry, link: "notFound", file: "notFound", directory: "notFound")
	end 'ends'
	judgeDeletes(entry, entry: entry, link: done, file: "isLink", directory: "isLink")
end 'judgeLink'

// The look past the separator that ends a loop's path finds no end, which is no answer that nothing is there; a directory's delete
// has learned before it that no directory is.
function judgeLoop(entry FilePath, elsewhere FilePath, kind String)
	judgeLooks(entry, link: true, target: entry.path, file: false, directory: false, kind: kind)
	judgeTaken(entry, elsewhere: elsewhere)
	judgeSeparated(entry, link: "failed", file: "failed", directory: "notFound")
	judgeDeletes(entry, entry: entry, link: done, file: "isLink", directory: "isLink")
end 'judgeLoop'

function madeDirectory(path FilePath)
	try Directory.createAll(path) otherwise panic("no directory {path.path}")
end 'madeDirectory'

function linkTo(target FilePath, at FilePath) returns FilePath
	try Link.create(at, target: target.path) otherwise (e) 'unmade'
		panic("no link {at.path}: {e.name}")
	end 'unmade'
	return at.clone()
end 'linkTo'

function judgeLinks(base FilePath)
	let file = base.join("file")
	let filled = base.join("filled")
	let empty = base.join("empty")
	let missing = base.join("missing")
	judgeLink(linkTo(file, at: base.join("link-to-file")), target: file, elsewhere: empty, file: true, directory: false, kind: "symbolicLink")
	judgeLink(linkTo(filled, at: base.join("link-to-filled")), target: filled, elsewhere: empty, file: true, directory: true, kind: "symbolicLink")
	judgeLink(linkTo(empty, at: base.join("link-to-empty")), target: empty, elsewhere: empty, file: true, directory: true, kind: "symbolicLink")
	judgeLink(linkTo(missing, at: base.join("broken-link")), target: missing, elsewhere: empty, file: false, directory: false, kind: "symbolicLink")
	judgeLoop(linkTo(base.join("loop"), at: base.join("loop")), elsewhere: empty, kind: "symbolicLink")
end 'judgeLinks'

#if os(Windows)
	function junctionTo(target FilePath, at FilePath) returns FilePath
		try Link.createJunction(at, target: target) otherwise (e) 'unmade'
			panic("no junction {at.path}: {e.name}")
		end 'unmade'
		return at.clone()
	end 'junctionTo'

	function judgeJunctions(base FilePath)
		let filled = base.join("filled")
		let empty = base.join("empty")
		let missing = base.join("missing")
		judgeLink(junctionTo(filled, at: base.join("junction-to-filled")), target: filled, elsewhere: empty, file: true, directory: true, kind: "junction")
		judgeLink(junctionTo(empty, at: base.join("junction-to-empty")), target: empty, elsewhere: empty, file: true, directory: true, kind: "junction")
		judgeLink(junctionTo(missing, at: base.join("broken-junction")), target: missing, elsewhere: empty, file: false, directory: false, kind: "junction")
		judgeLoop(junctionTo(base.join("junction-loop"), at: base.join("junction-loop")), elsewhere: empty, kind: "junction")
	end 'judgeJunctions'
#endif

function judgeUnlinked(base FilePath)
	let file = base.join("file")
	let filled = base.join("filled")
	let empty = base.join("empty")
	judgeLooks(file, link: false, target: "notALink", file: true, directory: false, kind: "regular")
	judgeTaken(file, elsewhere: empty)
	judgeSeparated(file, link: "notFound", file: "notFound", directory: "notFound")
	judgeDeletes(file, entry: file, link: "notALink", file: done, directory: "notADirectory")
	for directory in [filled.clone(), empty.clone()] 'directories'
		judgeLooks(directory, link: false, target: "notALink", file: true, directory: true, kind: "directory")
		judgeTaken(directory, elsewhere: empty)
	end 'directories'
	judgeSeparated(filled, link: "notALink", file: "isDirectory", directory: "notEmpty")
	judgeDeletes(filled, entry: filled, link: "notALink", file: "isDirectory", directory: "notEmpty")
	judgeDeletes(empty, entry: empty, link: "notALink", file: "isDirectory", directory: done)
	madeDirectory(empty)
	judgeDeletes(spelled(empty, separators: "/"), entry: empty, link: "notALink", file: "isDirectory", directory: done)
end 'judgeUnlinked'

function expectKept(path FilePath)
	let text = try File.readText(path) otherwise "(unread)"
	if text != "kept" then print("{path.filename()} holds '{text}'\n")
end 'expectKept'

function main() returns ExitCode
	let base = try Directory.createTemporary("one-delete-*") otherwise return 1
	let inner = base.join("filled").join("inner")
	madeDirectory(base.join("filled"))
	madeDirectory(base.join("empty"))
	try File.writeText(base.join("file"), content: "kept") otherwise return 2
	try File.writeText(inner, content: "kept") otherwise return 3
	if mayLink() then judgeLinks(base)
	#if os(Windows)
		judgeJunctions(base)
	#endif
	expectKept(base.join("file"))
	expectKept(inner)
	if not Directory.isDirectory(base.join("empty")) then print("the empty directory that links led to is gone\n")
	if entryThere(base.join("missing")) then print("the target of a broken link was made\n")
	judgeUnlinked(base)
	expectKept(inner)
	if not Directory.removeTree(base).isEmpty() then return 4
	return 0
end 'main'
```
```stdout
```
```exitcode
0
```

<!-- test: a-path-that-ends-in-a-separator-is-no-link -->
<!-- unsupported-targets: wasm32-wasi -->
A path that ends in a separator names the directory it leads to, never the link before the separator. `Link.exists` of one is
false. Where a directory is there, through a link or a junction too, `Link.target` and `Link.delete` are `notALink`,
`File.delete` is `isDirectory` and `Directory.delete` `notEmpty` of a directory that holds an entry and `deleteFailed` of a link.
After a file, a link to one or a broken link each is `notFound`. Nothing is deleted. The case prints only what differs from that.
```maxon
// Windows makes a symbolic link only for an elevated process or in Developer Mode. Where this process makes none, the refusal
// is held to notPermitted, and the case holds what needs no link.
function mayLink() returns bool
	#if os(Windows)
		let probe = try Directory.createTemporary("may-link-*") otherwise panic("no temporary directory")
		var made = true
		try Link.create(probe.join("link"), target: "nowhere") otherwise (e) 'refused'
			if e != LinkCreateError.notPermitted then print("Link.create is refused as {e.name}\n")
			made = false
		end 'refused'
		_ = Directory.removeTree(probe)
		return made
	#else
		return true
	#endif
end 'mayLink'

function entryThere(path FilePath) returns bool
	_ = try File.linkMode(path) otherwise return false
	return true
end 'entryThere'

function targetAnswer(path FilePath) returns String
	return try Link.target(path) otherwise (e) 'refused'
		return e.name.clone()
	end 'refused'
end 'targetAnswer'

function deleteAnswer(path FilePath) returns String
	try Link.delete(path) otherwise (e) 'refused'
		return e.name.clone()
	end 'refused'
	return "done"
end 'deleteAnswer'

function fileAnswer(path FilePath) returns String
	try File.delete(path) otherwise (e) 'refused'
		return e.name.clone()
	end 'refused'
	return "done"
end 'fileAnswer'

function directoryAnswer(path FilePath) returns String
	try Directory.delete(path) otherwise (e) 'refused'
		return e.name.clone()
	end 'refused'
	return "done"
end 'directoryAnswer'

// The entry is asked about by its path with one separator and with two after it, and stays.
function judge(entry FilePath, wanted String, asFile String = "notFound", asDirectory String = "notFound")
	for separators in ["/", "//"] 'spellings'
		let path = try FilePath.from("{entry.path}{separators}") otherwise panic("{entry.path}{separators} is no path")
		let said = "exists {Link.exists(path)}, target {targetAnswer(path)}, delete {deleteAnswer(path)}, File.delete {fileAnswer(path)}, Directory.delete {directoryAnswer(path)}, there {entryThere(entry)}"
		let expected = "exists false, target {wanted}, delete {wanted}, File.delete {asFile}, Directory.delete {asDirectory}, there true"
		if said != expected then print("{entry.filename()}{separators}: {said}, where '{expected}' was expected\n")
	end 'spellings'
end 'judge'

function main() returns ExitCode
	let base = try Directory.createTemporary("link-separated-*") otherwise return 1
	let file = base.join("file")
	let directory = base.join("directory")
	try File.writeText(file, content: "kept") otherwise return 2
	try Directory.createAll(directory) otherwise return 3
	try File.writeText(directory.join("inner"), content: "kept") otherwise return 3
	judge(directory, wanted: "notALink", asFile: "isDirectory", asDirectory: "notEmpty")
	judge(file, wanted: "notFound")
	#if os(Windows)
		try Link.createJunction(base.join("junction"), target: directory) otherwise return 4
		try Link.createJunction(base.join("broken-junction"), target: base.join("nowhere")) otherwise return 4
		judge(base.join("junction"), wanted: "notALink", asFile: "isDirectory", asDirectory: "deleteFailed")
		judge(base.join("broken-junction"), wanted: "notFound")
	#endif
	if mayLink() 'links'
		try Link.create(base.join("to-directory"), target: directory.path) otherwise return 5
		try Link.create(base.join("to-file"), target: file.path) otherwise return 5
		try Link.create(base.join("broken"), target: base.join("nowhere").path) otherwise return 5
		judge(base.join("to-directory"), wanted: "notALink", asFile: "isDirectory", asDirectory: "deleteFailed")
		judge(base.join("to-file"), wanted: "notFound")
		judge(base.join("broken"), wanted: "notFound")
	end 'links'
	let root = "/"
	let rootPath = try FilePath.from(root) otherwise return 6
	if Link.exists(rootPath) or targetAnswer(rootPath) != "notALink" then print("the root is a link: {Link.exists(rootPath)}, {targetAnswer(rootPath)}\n")
	if not Directory.removeTree(base).isEmpty() then return 7
	return 0
end 'main'
```
```stdout
```
```exitcode
0
```

<!-- test: replacing-a-link-leaves-nothing-aside -->
<!-- unsupported-targets: wasm32-wasi -->
`replaceWhole` and `File.replace` put a file in the place of a link, whether it leads to a file, nothing or itself, and leave
nothing else beside it: what the link led to stays as it was. Windows refuses a rename over a junction, so there the link is moved
aside first and deleted. The case prints only what differs from that.
```maxon
// Windows makes a symbolic link only for an elevated process or in Developer Mode. Where this process makes none, the refusal
// is held to notPermitted, and the case holds what needs no link.
function mayLink() returns bool
	#if os(Windows)
		let probe = try Directory.createTemporary("may-link-*") otherwise panic("no temporary directory")
		var made = true
		try Link.create(probe.join("link"), target: "nowhere") otherwise (e) 'refused'
			if e != LinkCreateError.notPermitted then print("Link.create is refused as {e.name}\n")
			made = false
		end 'refused'
		_ = Directory.removeTree(probe)
		return made
	#else
		return true
	#endif
end 'mayLink'

function textAt(path FilePath) returns String
	return try File.readText(path) otherwise (e) 'unread'
		return e.name.clone()
	end 'unread'
end 'textAt'

// The directory holds the link alone, so whatever a replacement leaves shows in its listing.
function judge(holder FilePath, how String)
	let entries = try Directory.list(holder) otherwise panic("{holder.path} is not listed")
	if entries.count() != 1 then print("{how}: {entries.count()} entries are beside the link's name, not 1\n")
	let path = holder.join("name")
	if Link.exists(path) then print("{how}: a link is still there\n")
	if textAt(path) != "new" then print("{how}: the name holds {textAt(path)}\n")
end 'judge'

function replacedWhole(holder FilePath, how String)
	try replaceWhole(holder.join("name"), bytes: "new".toByteArray(), mode: FilePermission.normal, sweep: BesideSweep.byWriter) otherwise (e) 'unreplaced'
		print("{how}: replaceWhole is refused as {e}\n")
	end 'unreplaced'
	judge(holder, how: how)
	if not Directory.removeContents(holder).isEmpty() then print("{how}: the directory is not emptied\n")
end 'replacedWhole'

function linked(holder FilePath, target FilePath)
	try Link.create(holder.join("name"), target: target.path) otherwise (e) 'unmade'
		panic("no link to {target.path}: {e.name}")
	end 'unmade'
end 'linked'

function main() returns ExitCode
	let base = try Directory.createTemporary("replace-link-*") otherwise return 1
	let holder = base.join("holder")
	let kept = base.join("kept")
	let missing = base.join("missing")
	try Directory.createAll(holder) otherwise return 2
	try File.writeText(kept, content: "kept") otherwise return 3
	#if os(Windows)
		try Link.createJunction(holder.join("name"), target: missing) otherwise return 4
		replacedWhole(holder, how: "a broken junction")
	#endif
	if mayLink() 'links'
		for (target, how) in [(kept.clone(), "a link to a file"), (missing.clone(), "a broken link"), (holder.join("name"), "a loop")] 'each'
			linked(holder, target: target)
			replacedWhole(holder, how: how)
			linked(holder, target: target)
			try File.replace(holder.join("name"), content: "new".toByteArray(), guarantee: FileGuarantee.atomic, sweep: BesideSweep.byWriter) otherwise (e) 'unreplaced'
				print("{how}: File.replace is refused as {e}\n")
			end 'unreplaced'
			judge(holder, how: "{how}, by File.replace")
			if not Directory.removeContents(holder).isEmpty() then return 5
		end 'each'
	end 'links'
	if textAt(kept) != "kept" then print("the file that a link led to holds {textAt(kept)}\n")
	if File.exists(missing) then print("the target of a broken link was made\n")
	if not Directory.removeTree(base).isEmpty() then return 6
	return 0
end 'main'
```
```stdout
```
```exitcode
0
```

<!-- test: a-junction-is-made-read-and-deleted -->
<!-- unsupported-targets: wasm32-wasi -->
On Windows `Link.createJunction` makes a junction to a directory, with no privilege: `Link.exists` is true of it, `Link.target`
gives the directory's full path, `File.linkMode` its kind, and `Link.delete` deletes it and leaves the directory. The directory
need not be there, and `.`, `..`, `/` and separators at the end of its path are resolved, since a junction holds a full path as
the system reads it. Linux and macOS have no junctions, and nothing is made. The case prints only what differs from that.
```maxon
function expect(said String, wanted String)
	if said != wanted then print("'{said}' where '{wanted}' was expected\n")
end 'expect'

function answered(junction FilePath, target FilePath) returns String
	try Link.createJunction(junction, target: target) otherwise (e) 'refused'
		return "{e.name}, {e.failure().name}"
	end 'refused'
	return "made"
end 'answered'

function described(junction FilePath, base FilePath) returns String
	let mode = try File.linkMode(junction) otherwise return "nothing there"
	let text = try Link.target(junction) otherwise (e) 'unread'
		return "{mode.kind.name}, {e.name}"
	end 'unread'
	return "{mode.kind.name}, exists {Link.exists(junction)}, holds {text.replace(base.path, with: "BASE")}"
end 'described'

function main() returns ExitCode
	let base = try Directory.createTemporary("junction-made-*") otherwise return 1
	let directory = base.join("directory")
	try Directory.createAll(directory) otherwise return 2
	try File.writeText(directory.join("inner"), content: "kept") otherwise return 3
	let spellings = [(directory.path.clone(), "directory"), ("{base.path}/./gone/../directory", "directory"), ("{directory.path}//", "directory"), (base.join("missing").path.clone(), "missing")]
	for (spelling, name) in spellings 'spellings'
		let junction = base.join("junction")
		let answer = answered(junction, target: try FilePath.from(spelling) otherwise panic("{spelling} is no path"))
		#if os(Windows)
			expect(answer, wanted: "made")
			expect(described(junction, base: base), wanted: "junction, exists true, holds BASE\\{name}")
			try Link.delete(junction) otherwise (e) 'undeleted'
				print("the junction to {name}: Link.delete answered {e.name}\n")
			end 'undeleted'
		#else
			expect(answer, wanted: "unsupported, failed")
		#endif
		expect(described(junction, base: base), wanted: "nothing there")
	end 'spellings'
	expect(try File.readText(directory.join("inner")) otherwise "(unread)", wanted: "kept")
	if Directory.exists(base.join("missing")) then print("the junction's missing directory was made\n")
	if not Directory.removeTree(base).isEmpty() then return 4
	return 0
end 'main'
```
```stdout
```
```exitcode
0
```

<!-- test: a-junction-leads-into-its-directory -->
<!-- unsupported-targets: x64-linux, arm64-linux, arm64-macos, wasm32-wasi -->
What is read and written through a junction is in the directory it leads to, one made after the junction among them.
```maxon
function main() returns ExitCode
	let base = try Directory.createTemporary("junction-followed-*") otherwise return 1
	let directory = base.join("directory")
	let later = base.join("later")
	try Directory.createAll(directory) otherwise return 2
	try File.writeText(directory.join("inner"), content: "through") otherwise return 2
	try Link.createJunction(base.join("junction"), target: directory) otherwise return 3
	try Link.createJunction(base.join("early"), target: later) otherwise return 3
	print("read {try File.readText(base.join("junction").join("inner")) otherwise "nothing"}\n")
	print("before the directory is made: {Directory.exists(base.join("early"))}\n")
	try Directory.createAll(later) otherwise return 4
	try File.writeText(base.join("early").join("inner"), content: "early") otherwise return 5
	print("after: {Directory.exists(base.join("early"))}, {try File.readText(later.join("inner")) otherwise "nothing"}\n")
	if not Directory.removeTree(base).isEmpty() then return 6
	return 0
end 'main'
```
```stdout
read through
before the directory is made: false
after: true, early
```
```exitcode
0
```

<!-- test: a-junction-refuses-a-target-it-cannot-hold -->
<!-- unsupported-targets: wasm32-wasi -->
A junction holds a full path to a directory on a local drive. A relative path, a path of the network or of a device, one that holds
a NUL, which is no path and not the one before the NUL, a file, and the root of a volume by its GUID, which would mount the volume,
are `invalidTarget`. An entry at the junction's own path is
`alreadyExists` and stays, and a path with no parent, or with a separator at its end, is `notFound`. A refusal makes nothing. The
case prints only what differs from that; Linux and macOS have no junctions, so there every answer is `unsupported`.
```maxon
// The nil GUID names no volume: a junction that were made to its root all the same would lead nowhere.
let volumeOfNone = "\\\\?\\Volume\{00000000-0000-0000-0000-000000000000\}"

function pathOf(text String) returns FilePath
	return try FilePath.from(text) otherwise panic("{text} is no path")
end 'pathOf'

function answered(junction FilePath, target FilePath) returns String
	try Link.createJunction(junction, target: target) otherwise (e) 'refused'
		return e.name.clone()
	end 'refused'
	return "made"
end 'answered'

function expect(junction FilePath, target FilePath, wanted String)
	#if os(Windows)
		let expected = wanted.clone()
	#else
		let expected = "unsupported"
	#endif
	let said = answered(junction, target: target)
	if said != expected then print("{junction.path} to {target.path:q}: {said}, where {expected} was expected\n")
end 'expect'

function kindAt(path FilePath) returns String
	let mode = try File.linkMode(path) otherwise return "nothing"
	return mode.kind.name.clone()
end 'kindAt'

function main() returns ExitCode
	let base = try Directory.createTemporary("junction-refused-*") otherwise return 1
	let directory = base.join("directory")
	let file = base.join("file")
	let junction = base.join("junction")
	try Directory.createAll(directory) otherwise return 2
	try File.writeText(file, content: "kept") otherwise return 3
	let untakenTargets = ["directory", ".\\directory", "\\directory", "C:directory", "", "\\\\server\\share\\directory", "\\\\?\\UNC\\server\\share\\directory", "\\\\.\\pipe\\directory", volumeOfNone, "{volumeOfNone}\\", "{volumeOfNone}\\\\", file.path.clone(), "{file.path}/below/.."]
	var refused = FilePathArray.create(0)
	for target in untakenTargets 'spelled'
		refused.push(pathOf(target))
	end 'spelled'
	refused.push(base.join("directory\0x"))
	for target in refused 'targets'
		expect(junction, target: target, wanted: "invalidTarget")
		if kindAt(junction) != "nothing" then print("a {kindAt(junction)} was left by the target {target.path:q}\n")
	end 'targets'
	for taken in [file.clone(), directory.clone()] 'taken'
		let kind = kindAt(taken)
		expect(taken, target: directory, wanted: "alreadyExists")
		if kindAt(taken) != kind then print("{taken.filename()} is a {kindAt(taken)} now\n")
	end 'taken'
	expect(base.join("missing").join("junction"), target: directory, wanted: "notFound")
	expect(file.join("junction"), target: directory, wanted: "notFound")
	expect(try FilePath.from("{junction.path}/") otherwise return 4, target: directory, wanted: "notFound")
	expect(junction, target: directory, wanted: "made")
	expect(junction, target: base.join("other"), wanted: "alreadyExists")
	#if os(Windows)
		let held = try Link.target(junction) otherwise return 5
		if held != directory.path then print("a taken junction holds {held}\n")
		try Link.delete(junction) otherwise return 6
	#endif
	let entries = try Directory.list(base) otherwise return 7
	if entries.count() != 2 then print("{entries.count()} entries are left, not 2\n")
	if not Directory.removeTree(base).isEmpty() then return 8
	return 0
end 'main'
```
```stdout
```
```exitcode
0
```

<!-- test: a-link-behind-a-closed-directory-is-access-denied -->
<!-- unsupported-targets: x64-windows, wasm32-wasi -->
Of a link in a directory that the process may not search `Link.exists` is false, `Link.target`, `Link.delete` and `File.delete` are
`accessDenied`, and `Directory.delete` is `deleteFailed`. The case asks the host whether the closing binds this process, since it does not bind the superuser.
```maxon
// native-only: foreignProgram
let toolDeadlineMs = 30000 as WaitDeadlineMs

function succeeds(tool String, arguments StringArray) returns bool
	let ran = try Subprocess.run(Executable.name(tool.clone()), arguments: arguments, deadline: toolDeadlineMs) otherwise panic("{tool} did not run")
	return ran.succeeded()
end 'succeeds'

function answers(link FilePath) returns String
	var target = ""
	if let text = try Link.target(link) 'read'
		target = "holds {text}"
	end 'read' else (e) 'unread'
		target = "{e.name}, {e.failure().name}"
	end 'unread'
	var asFile = "done"
	try File.delete(link) otherwise (e) 'keptAsFile'
		asFile = "{e.name}, {e.failure().name}"
	end 'keptAsFile'
	var asDirectory = "done"
	try Directory.delete(link) otherwise (e) 'keptAsDirectory'
		asDirectory = e.name.clone()
	end 'keptAsDirectory'
	var deleted = "done"
	try Link.delete(link) otherwise (e) 'kept'
		deleted = "{e.name}, {e.failure().name}"
	end 'kept'
	return "exists {Link.exists(link)}, target {target}, File.delete {asFile}, Directory.delete {asDirectory}, delete {deleted}"
end 'answers'

function main() returns ExitCode
	let base = try Directory.createTemporary("link-closed-*") otherwise return 1
	let closed = base.join("closed")
	try Directory.createAll(closed) otherwise return 2
	try Link.create(closed.join("link"), target: "nowhere") otherwise return 3
	if not succeeds("chmod", arguments: ["000", closed.path.clone()]) then return 4
	let binds = not succeeds("test", arguments: ["-x", closed.path.clone()])
	let said = answers(closed.join("link"))
	if not succeeds("chmod", arguments: ["755", closed.path.clone()]) then return 5
	let wanted = "exists false, target accessDenied, accessDenied, File.delete accessDenied, accessDenied, Directory.delete deleteFailed, delete accessDenied, accessDenied" if binds else "exists false, target holds nowhere, File.delete isLink, failed, Directory.delete isLink, delete done"
	if said != wanted then print("the closing binds {binds}: {said}\n")
	if Link.exists(closed.join("link")) != binds then print("the link is there {not binds}\n")
	if not Directory.removeTree(base).isEmpty() then return 6
	return 0
end 'main'
```
```stdout
```
```exitcode
0
```

<!-- test: link-is-refused-where-there-is-no-link-call -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
`Link` has no implementation on wasm32-wasi, so a program that reaches a call of it is refused at the call.
```maxon
function main() returns ExitCode
	let link = FilePath from "link"
	try Link.create(link, target: "target") otherwise return 1
	try Link.createJunction(link, target: FilePath from "directory") otherwise return 2
	_ = try Link.target(link) otherwise return 3
	if Link.exists(link) then return 4
	try Link.delete(link) otherwise return 5
	return 0
end 'main'
```
```maxoncstderr
error E3104: <fragment>:4:11: 'Link.create' lowers to the runtime entry 'rt.at.createLink', which has no wasm32-wasi implementation
error E3104: <fragment>:5:11: 'Link.createJunction' lowers to the runtime entry 'rt.os.createJunction', which has no wasm32-wasi implementation
error E3104: <fragment>:6:15: 'Link.target' lowers to the runtime entry 'rt.os.readLink', which has no wasm32-wasi implementation
error E3104: <fragment>:7:10: 'Link.exists' lowers to the runtime entry 'rt.os.linkExists', which has no wasm32-wasi implementation
error E3104: <fragment>:8:11: 'Link.delete' lowers to the runtime entry 'rt.os.deleteLink', which has no wasm32-wasi implementation
```

<!-- test: an-archive-file-is-refused-where-there-are-no-file-calls -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
The archives in files reach the file calls, so wasm32-wasi refuses each call of `Archive` that a program makes.
```maxon
function main() returns ExitCode
	_ = try Archive.list(FilePath from "a.tar") otherwise return 1
	var writer = try Archive.create(FilePath from "b.tar", format: ArchiveFormat.tar) otherwise return 2
	writer.abandon()
	try Archive.extract(FilePath from "a.tar", into: FilePath from "out", limits: ArchiveLimits.create(1)) otherwise return 3
	return 0
end 'main'
```
```maxoncstderr
error E3104: <fragment>:3:18: 'Archive.list' lowers to the runtime entry 'rt.file.open', which has no wasm32-wasi implementation
error E3104: <fragment>:4:27: 'Archive.create' lowers to the runtime entry 'rt.at.open', which has no wasm32-wasi implementation
error E3104: <fragment>:5:9: 'writer.abandon' lowers to the runtime entry 'rt.file.close', which has no wasm32-wasi implementation
error E3104: <fragment>:6:14: 'Archive.extract' lowers to the runtime entry 'rt.file.open', which has no wasm32-wasi implementation
```
