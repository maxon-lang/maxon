---
feature: process-executable-path
status: stable
keywords: [process, executablePath, introspection, FilePath]
category: stdlib
---

# `Process.executablePath()` — the running program's own path

## Documentation

`stdlib/Process.maxon` is introspection of the CURRENT process (for launching children, see
`stdlib/Subprocess.maxon`). `Process.executablePath()` bottoms out in one library-tier compiler intrinsic,
callable only from a source file under `stdlib/` or `runtime/`:

| Intrinsic | Meaning |
|---|---|
| `__Builtins.executablePath()` | the absolute path of the running executable, as a FRESH owned `__ManagedMemory` |

`Process.executablePath()` turns that buffer into a `String`, parses it as a `FilePath`, and
surfaces a parse failure as `ProcessIntrospectionError.pathUnavailable`. The `builtin-*` cases drive the
intrinsic directly, so they compile as library-tier sources (`<!-- tier: stdlib -->`).

### The path is MACHINE-SPECIFIC, so every case here asserts a PROPERTY

There is no literal to compare against: the path is wherever this checkout happens to live, and it
differs between the Windows lane and the Mac lane. A case that baked one in would be a case that
fails on the other host for a reason that has nothing to do with the mechanism. So the four
properties asserted below are all the machine cannot vary:

- it is NON-EMPTY (the `specs/command-line-args.md:executable-path` case);
- it is ABSOLUTE rather than relative — DRIVE-qualified on Windows, ROOT-qualified under POSIX, which
  is one property with two spellings and therefore two cases rather than one widened one;
- it NAMES A FILE THAT EXISTS — `File.exists` on the answer is true, which is the strongest of the
  four because it is the OS agreeing that the string round-trips back to the same object;
- it is STABLE — two independent calls agree, which pins the retry loop and the copy-out rather
  than merely the first success.

### The path is the file's present name, or `pathUnavailable`

The answer is the name that the file of the running image has now, given only while a `stat` of that name
gives the image's own identity (`presentImagePath`, of each system's runtime). It follows a rename of the
file or of a directory above it, and a launch link that is turned to another file leaves it alone. A file that
has been deleted, or replaced by another under its name, has no name left, and the call throws
`ProcessIntrospectionError.pathUnavailable`. On Linux the kernel ends the name of such a file with
` (deleted)`, which is never trimmed off: the trimmed name is another file's. A file that really is named so
passes the identity check.

macOS takes the name and the identity from the kernel's record of the image's first mapped region, Linux
from the link `/proc/self/exe`, and Windows from `QueryFullProcessImageNameW`, which follows a rename; there
a running file can be neither deleted nor written over.

⚠ **wasm is refused for a STRONGER reason than "not yet"**: WASI has no executable-path primitive at
all, and `args_get[0]` is whatever the host chose to pass rather than a resolved path — so a
lowering there could only be a plausible wrong answer.

## Tests

<!-- test: process-executable-path.is-not-empty -->
The property `specs/command-line-args.md:executable-path` pins, in that case's own shape: the call succeeds and answers something.
```maxon
function main() returns ExitCode
	let exe = try Process.executablePath() otherwise return 2
	if exe.path.byteLength() > 0 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: process-executable-path.names-a-file-that-exists -->
The strongest property available without a literal: hand the answer straight back to the OS. A
truncated path, a path with the NUL still in it, or a length taken from the buffer's CAPACITY
rather than from the count of units that `QueryFullProcessImageNameW` wrote would all name nothing.
```maxon
function main() returns ExitCode
	let exe = try Process.executablePath() otherwise return 2
	if File.exists(exe) 'found'
		return 7
	end 'found'
	return 1
end 'main'
```
```exitcode
7
```

<!-- test: process-executable-path.is-absolute -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux -->
An absolute Windows path is drive-qualified, and the answer is longer than the drive prefix alone.
A relative path — which is what a lowering that answered `argv[0]` verbatim could produce — has no
colon in it. ⚠ The marker stays Windows-only because the ASSERTION is: a POSIX absolute path has no
drive letter and no colon, so this case would fail there for a reason that has nothing to do with
the mechanism. Its POSIX sibling below asserts the same property in that platform's spelling.
```maxon
function main() returns ExitCode
	let exe = try Process.executablePath() otherwise return 2
	var score = 0 as Count
	if exe.path.byteLength() > 3 'longerThanADrive'
		score = score + 1
	end 'longerThanADrive'
	if exe.path.contains(":") 'driveQualified'
		score = score + 2
	end 'driveQualified'
	return score as ExitCode
end 'main'
```
```exitcode
3
```

<!-- test: process-executable-path.is-absolute-posix -->
<!-- unsupported-targets: x64-windows -->
`is-absolute`'s property in the POSIX spelling: an absolute path begins with `/` and is longer than
that one byte. A lowering that answered `argv[0]` verbatim could produce a relative path — and one
that answered a canonicalization failure as the empty string would produce nothing at all — so both
halves are asserted rather than only the length.

⚠ It is a SEPARATE case rather than a widened `is-absolute` because the two platforms spell "absolute"
differently. Nothing here compares the two spellings; each lane asserts its own.
```maxon
function main() returns ExitCode
	let exe = try Process.executablePath() otherwise return 2
	var score = 0 as Count
	if exe.path.byteLength() > 1 'longerThanTheRoot'
		score = score + 1
	end 'longerThanTheRoot'
	if exe.path.startsWith("/") 'rootQualified'
		score = score + 2
	end 'rootQualified'
	return score as ExitCode
end 'main'
```
```exitcode
3
```

<!-- test: process-executable-path.is-stable-across-calls -->
Two independent calls agree. Each one allocates its own buffer, asks the OS again and copies the
answer out, so this pins the whole retry-and-copy path rather than a single lucky first call — a
buffer reused across calls, or a length left over from the previous one, shows up here as a
mismatch.
```maxon
function main() returns ExitCode
	let first = try Process.executablePath() otherwise return 2
	let second = try Process.executablePath() otherwise return 3
	if first.path == second.path 'agree'
		return 4
	end 'agree'
	return 1
end 'main'
```
```exitcode
4
```

<!-- test: process-executable-path.follows-a-rename-and-is-unavailable-once-replaced -->
<!-- unsupported-targets: x64-windows, wasm32-wasi -->
The path is asked again after the program changes its own file: a rename of the file and of its directory, a replacement and a delete, a launch link turned to another file, and a file whose name
ends with ` (deleted)`. Each change is made by a copy of the program, started with the name of the change, which
prints the last name of the path it then has.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

// nameNow is the last name of this program's path, checked to name a file.
function nameNow() returns String
	let path = try Process.executablePath() otherwise return "unavailable"
	if not File.exists(path) then return "no file at {path.path}"
	return path.filename()
end 'nameNow'

function changed(change String, argument String) returns ExitCode
	let own = try Process.executablePath() otherwise return 2
	let directory = try own.parent() otherwise return 3
	if change == "rename" 'rename'
		try File.rename(own, to: directory.join("renamed")) otherwise return 4
		print("rename: {nameNow()}\n")
		return 0
	end 'rename'
	if change == "replace" 'replace'
		let other = directory.join("other")
		try File.writeText(other, content: "#!/bin/sh\n", mode: FilePermission.executable) otherwise return 6
		try File.rename(other, to: own) otherwise return 7
		print("replace: {nameNow()}\n")
	end 'replace' else if change == "delete" 'delete'
		try File.delete(own) otherwise return 8
		print("delete: {nameNow()}\n")
	end 'delete' else if change == "directory" 'directory'
		let root = try directory.parent() otherwise return 9
		shell("mv \"$1\" \"$2\"", first: directory.path, second: root.join("moved").path)
		print("directory: {nameNow()}, under moved: {whereabouts().contains("/moved/")}\n")
	end 'directory' else if change == "turn" 'turn'
		shell("rm \"$1\" && ln -s /bin/sh \"$1\"", first: argument, second: "")
		print("turn: {nameNow()}\n")
	end 'turn' else 'named'
		print("{change}: {nameNow()}\n")
	end 'named'
	return 0
end 'changed'

function whereabouts() returns String
	let path = try Process.executablePath() otherwise return ""
	return path.path.clone()
end 'whereabouts'

function shell(script String, first String, second String)
	let arguments = ["-c", script.clone(), "sh", first.clone(), second.clone()]
	let result = try MxSubprocess.run(Executable.name("/bin/sh"), arguments: arguments, deadline: childRunDeadlineMs) otherwise panic("the shell did not run")
	if not result.succeeded() then panic("{script}: {result.stderr}")
end 'shell'

function copied(root FilePath, change String, name String) returns FilePath
	let own = try Process.executablePath() otherwise panic("the running program has a path")
	let image = try File.readBinary(own) otherwise panic("the running program's image is readable")
	let directory = root.join(change)
	try Directory.createAll(directory) otherwise panic("cannot make the directory")
	let copy = directory.join(name)
	try File.writeBinary(copy, content: image, mode: FilePermission.executable) otherwise panic("cannot copy the program")
	return copy
end 'copied'

function scenario(root FilePath, change String, name String)
	let copy = copied(root, change: change, name: name)
	var start = copy.clone()
	if change == "turn" 'linked'
		start = root.join("link")
		shell("ln -s \"$1\" \"$2\"", first: copy.path, second: start.path)
	end 'linked'
	var configuration = Configuration.create(Executable.path(start.clone()), deadline: childRunDeadlineMs)
	configuration.arguments = [change.clone(), start.path.clone()]
	let result = try configuration.run() otherwise (e) 'failed'
		print("{change}: {e.displayReason()}\n")
		return
	end 'failed'
	print(result.stdout)
	if not result.succeeded() then print("{change}: exit {codeOfExit(result.status)}\n")
end 'scenario'

function main() returns ExitCode
	let arguments = CommandLine.args()
	if arguments.count() > 2 then return changed(arguments.get(1), argument: arguments.get(2))
	let root = try Directory.createTemporary("own-path-*") otherwise return 2
	scenario(root, change: "rename", name: "program")
	scenario(root, change: "replace", name: "program")
	scenario(root, change: "delete", name: "program")
	scenario(root, change: "directory", name: "program")
	scenario(root, change: "turn", name: "program")
	scenario(root, change: "as it is", name: "program (deleted)")
	_ = Directory.removeTree(root)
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
rename: renamed
replace: unavailable
delete: unavailable
directory: program, under moved: true
turn: program
as it is: program (deleted)
```

<!-- test: process-executable-path.follows-a-rename-on-windows -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
A copy of the program renames its own file and prints the last name of the path it then has. Windows lets a
running file be renamed, and neither deleted nor written over.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

// renamed renames this program's own file and gives the last name of the path it then has, checked to name a file.
function renamed() returns String
	let own = try Process.executablePath() otherwise return "no path before the rename"
	let directory = try own.parent() otherwise return "no directory"
	try File.rename(own, to: directory.join("renamed.exe")) otherwise return "the file was not renamed"
	let path = try Process.executablePath() otherwise return "unavailable"
	if not File.exists(path) then return "no file at {path.path}"
	return path.filename()
end 'renamed'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'copy'
		print("{renamed()}\n")
		return 0
	end 'copy'
	let own = try Process.executablePath() otherwise return 1
	let root = try Directory.createTemporary("own-path-*") otherwise return 2
	let copy = root.join("program.exe")
	let image = try File.readBinary(own) otherwise return 3
	try File.writeBinary(copy, content: image, mode: FilePermission.executable) otherwise return 4
	let result = try MxSubprocess.run(Executable.path(copy), arguments: ["rename"], deadline: childRunDeadlineMs) otherwise return 5
	print(result.stdout)
	_ = Directory.removeTree(root)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
renamed.exe
```

<!-- test: process-executable-path.builtin-answers-a-non-empty-buffer -->
<!-- tier: stdlib -->
The intrinsic under the module, driven directly, so a failure attributes to the runtime entry
rather than to `FilePath` parsing above it.
```maxon
function main() returns ExitCode
	let mm = __Builtins.executablePath()
	if mm.length() > 0 'gotAPath'
		return 5
	end 'gotAPath'
	return 1
end 'main'
```
```exitcode
5
```

<!-- test: process-executable-path.builtin-result-is-owned -->
<!-- tier: stdlib -->
Each call answers a FRESH owned `__ManagedMemory`, dropped at the end of the statement that bound
it. Fifty of them in a loop is the leak gate's shape: a missing drop is a non-zero mm balance at
exit, which the runtime reports as exit 101 rather than as a wrong number. The lengths are summed
so every answer is read, not merely produced.
```maxon
function main() returns ExitCode
	var seen = 0 as Count
	var i = 0 as Count
	while i < 50 'reads'
		let mm = __Builtins.executablePath()
		if mm.length() > 0 'nonEmpty'
			seen = try seen + 1 otherwise panic("out of range")
		end 'nonEmpty'
		i = i + 1
	end 'reads'
	if seen == 50 'allFifty'
		return 6
	end 'allFifty'
	return 1
end 'main'
```
```exitcode
6
```

<!-- test: process-executable-path.builtin-arity-checked -->
<!-- tier: stdlib -->
The intrinsic takes no arguments. An intrinsic has no signature for the ordinary arity check to
read, so it is refused by the same `builtinArity` check `trunc`/`sleep`/`commandLineCount` use.
```maxon
function main() returns ExitCode
	return __Builtins.executablePath(1) as ExitCode
end 'main'
```
```maxoncstderr
error E3036: specs/process-executable-path/process-executable-path.builtin-arity-checked.maxon:3:20: '__Builtins.executablePath' expects 0 argument(s) but 1 were provided
```

<!-- test: process-executable-path.rejected-on-wasm -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
wasm32-wasi has no process-introspection substrate, so the call is refused at the span the program wrote
with `E3104`, naming the library function and the runtime entry that has no lowering there — never a
panic from inside the wasm backend.
```maxon
function main() returns ExitCode
	let path = try Process.executablePath() otherwise return 1
	return "{path.path}".byteLength() as ExitCode
end 'main'
```
```maxoncstderr
error E3104: specs/process-executable-path/process-executable-path.rejected-on-wasm.maxon:3:25: 'Process.executablePath' lowers to the runtime entry 'rt.os.executablePath', which has no wasm32-wasi implementation
```
