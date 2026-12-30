---
feature: directory
status: stable
keywords: [directory, folder, list, filesystem]
category: stdlib
---

# Directory Operations

## Documentation

Directory operations using the `Directory` type. All Directory methods take a `FilePath` parameter.

### Error Types

Directory operations use function-specific error types:

```maxon
enum DirectoryListError implements Error
	notFound
	accessDenied
	listFailed
end 'DirectoryListError'
```

### Directory.list

List files and directories in a path.

**Signature:** `static function list(path FilePath) returns FilePathArray throws DirectoryListError`

where `type FilePathArray implements Array with FilePath`

**Parameters:**
- `path`: Directory path

**Returns:** Array of FilePath entries (excluding `.` and `..`)

**Throws:** `DirectoryListError.notFound` if directory doesn't exist, `DirectoryListError.accessDenied` if the process may not list it, `DirectoryListError.listFailed` for any other failure

**Example:**

```maxon
function main() returns ExitCode
	let files = try Directory.list(FilePath from "./") otherwise 'err'
		print("Failed to list directory")
		return 1
	end 'err'
	for f in files 'loop'
		print("{f.path}\n")
	end 'loop'
	return 0
end 'main'
```

### Directory.exists

Check if a path exists and is a directory, or a link to one.

**Signature:** `static function exists(path FilePath) returns bool`

**Parameters:**
- `path`: Path to check

**Returns:** `true` if path exists and is a directory, `false` otherwise

**Example:**

```maxon
function main() returns ExitCode
	if Directory.exists(FilePath from "bin") 'check'
		print("bin is a directory")
	end 'check' else 'nodir'
		print("bin is not a directory")
	end 'nodir'
	return 0
end 'main'
```

### Directory.isDirectory

Check if a path is a directory. Alias for `exists`.

**Signature:** `static function isDirectory(path FilePath) returns bool`

**Parameters:**
- `path`: Path to check

**Returns:** `true` if path is a directory, `false` otherwise

### Directory.removeTree

Remove a file, a directory with everything under it, or a directory link.

**Signature:** `static function removeTree(path FilePath, waitForBusy WaitDeadline = WaitDeadline.none) returns FilePathArray`

**Parameters:**
- `path`: The entry to remove
- `waitForBusy`: How long to wait for an entry another process holds. `WaitDeadline.none`, the default, removes in one pass and waits for nothing

**Returns:** The paths that could not be removed; empty when everything is gone. A path nothing is at removes nothing and reports nothing.

A directory link (a symbolic link on POSIX, a junction or directory symbolic link on Windows) is removed as an entry: what it points at is never entered, listed or removed. An entry the process may not list or delete is reported and the walk goes on, so one stuck entry does not hide the rest; a directory holding a reported entry is itself reported only through that entry. A volume mounted at the path or below it is never entered: the directory it is mounted at is reported. On Windows a directory refused as `busy`, another process's working directory, is reported itself, and the entries under it are removed all the same.

With `WaitDeadline.within(ms)`, an entry whose removal is refused as `busy` is waited for: a file another process holds open without sharing its deletion (`FileDeleteError.busy`), or a directory that is another process's working directory (`DirectoryDeleteError.busy`). After the pass, each entry that stayed is asked once more, at once and then at pauses that start at 1 ms and double up to 100 ms, and once the busy entries are gone the directories that stayed only because of them are removed. The wait ends at once when an entry stays for any other reason — access denied, a directory that cannot be listed or deleted — and it ends when the deadline passes, which covers the whole call: no pause runs past it. The answer is what stays at return.

### Directory.removeContents

Remove everything inside a directory and keep the directory.

**Signature:** `static function removeContents(path FilePath, waitForBusy WaitDeadline = WaitDeadline.none) returns FilePathArray`

**Parameters:**
- `path`: The directory to empty
- `waitForBusy`: How long to wait for an entry another process holds, as `removeTree` waits

**Returns:** The paths that could not be removed, as `removeTree` reports them. A path that is not a directory removes nothing and reports nothing.

### Directory.currentPath

Get the current working directory as a FilePath.

**Signature:** `static function currentPath() returns FilePath throws PathResolveError`

**Returns:** The current working directory as a FilePath

**Throws:** `PathResolveError.notFound` for a working directory that has been removed, `accessDenied` for one the process
may not look up, and `failed` for any other refusal.

**Example:**

```maxon
function main() returns ExitCode
	let cwd = try Directory.currentPath() otherwise panic("no working directory")
	print("{cwd.path}\n")
	return 0
end 'main'
```

## Targets

<!-- unsupported-targets: wasm32-wasi -->
**`file-io.md`'s "Targets — the one statement of the FILESYSTEM gate"**: `Directory.list` / `exists` /
`isDirectory` / `create` / `delete` / `currentPath` lower to the runtime entries `__md_open_search`,
`__md_exists`, `__md_create`, `__md_delete` and `__md_current_path`, and `list-filters-dot-entries`
reaches `__mf_*` on top of those. Every lane this compiler emits serves the family except wasm32-wasi,
which is why the marker names that one alone; the refusal is `E3104`, raised by
`SemanticCheck.requireTargetSupportsCallee`, not by the marker. **Every case in this file reaches one of
those entries, so every one of them is refused on a lane without the family**, each naming its own entry.
`__md_delete` removes an EMPTY directory and nothing else — `RemoveDirectoryW` on Windows, `rmdir` on
Darwin and `unlinkat(AT_FDCWD, path, AT_REMOVEDIR)` on Linux — so a directory holding anything at all
survives the call and the caller is told so. The reason
wasm32-wasi has none of it is written down in `file-io.md` and not repeated here; what would un-gate it is
the same WASI substrate that un-gates that file, plus its directory-enumeration twin — the one that cost
the most on every lane, because Win32 takes a GLOB where POSIX takes a directory: arm64-macOS emulates
`FindFirstFileW` over `opendir`/`readdir`/`fnmatch`, and both Linux lanes do it over
`openat(O_DIRECTORY)`/`getdents64` with the wildcard match HAND-WRITTEN, a raw static image linking no
`fnmatch` to call.

## Tests

<!-- test: list-directory -->
```maxon
function main() returns ExitCode
	let files = try Directory.list(FilePath from "../stdlib/text/string") otherwise 'err'
		return 0
	end 'err'
	// every checkout's stdlib carries String.maxon
	var foundModule = false
	for f in files 'loop'
		let name = f.filename()
		if name == "String.maxon" 'check'
			foundModule = true
		end 'check'
	end 'loop'
	if foundModule 'result'
		return 42
	end 'result'
	return 1
end 'main'
```
```exitcode
42
```

<!-- test: list-directory-count -->
```maxon
function main() returns ExitCode
	let files = try Directory.list(FilePath from "../stdlib") otherwise 'err'
		return 99
	end 'err'
	// the stdlib holds many modules
	if files.count() >= 1 'ok'
		return 42
	end 'ok'
	return files.count()
end 'main'
```
```exitcode
42
```

### Listing filters the `.` and `..` pseudo-entries

`Directory.list` never yields `.` or `..`. The runtime's find-next owns that filtering on
every target — the stdlib pushes whatever it is handed — so a leaked dot reaches callers as
a real name, and a leaked `..` walks *upward out of the tree*, which is how
`collectMaxonFilesUnder` recursed forever.

This pins both halves, because they have been traded against each other twice. Removing the
filter fixed empty directories and broke listing; adding it back to only some targets fixed
listing and left arm64-macOS unfiltered for a month. The existing tests above could not see
it: they assert membership and `count() >= 1`, which stay true while two bogus entries ride
along. **Only an exact count catches this.**

<!-- test: list-filters-dot-entries -->
```maxon
function main() returns ExitCode
	let oneFile = FilePath from "test_dots_one"
	try Directory.createAll(oneFile) otherwise return 11
	let onlyFile = FilePath from "test_dots_one/only.txt"
	try File.writeText(onlyFile, content: "x") otherwise return 1
	let entries = try Directory.list(oneFile) otherwise return 3
	for e in entries 'each'
		let name = e.filename()
		if name == "." or name == ".." 'dot'
			return 4
		end 'dot'
	end 'each'
	if entries.count() != 1 'countOne'
		return 5
	end 'countOne'
	try File.delete(onlyFile) otherwise return 6
	// An empty directory holds ONLY "." and "..". Filtering them must leave an
	// empty list — not a spurious entry read from an unwritten name buffer.
	let emptyDir = FilePath from "test_dots_empty"
	try Directory.createAll(emptyDir) otherwise return 12
	let none = try Directory.list(emptyDir) otherwise return 7
	if none.count() != 0 'countZero'
		return 8
	end 'countZero'
	try Directory.delete(emptyDir) otherwise return 9
	try Directory.delete(oneFile) otherwise return 10
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: list-nonexistent-directory -->
```maxon
function main() returns ExitCode
	let files = try Directory.list(FilePath from "nonexistent_dir_12345") otherwise 'err'
		print("Directory not found")
		return 0
	end 'err'
	print("Found {files.count()} files\n")
	return 1
end 'main'
```
```exitcode
0
```
```stdout
Directory not found
```

<!-- test: list-an-unreadable-directory-is-access-denied -->
A directory the process may not list is `accessDenied`, never `notFound`: a caller that cannot tell a missing directory from
one it may not read cannot report the reason. The case denies itself the listing (a deny entry for Everyone on Windows,
mode 000 elsewhere), asks the host's own lister whether the denial binds this process, lists the directory, then restores
access and removes what it made. Whether a denial binds is the host's to say: a process holding the backup privilege lists
a directory whatever its ACL says, so `Directory.list` must answer what the host's lister answered, and a denial that
does not bind must be one the process's own token (the backup or restore privilege on Windows, uid 0 elsewhere) explains, or
one the filesystem did not record: the mode read back is not the mode that `chmod` reported it had set.
```maxon
let toolTimeoutMs = 30000 as WaitDeadlineMs

let directoryName = "directory-unreadable-listed"

#if os(Windows)
	let listerRefusedExit = 5
#else
	let listerRefusedExit = 1
#endif

function runTool(tool String, arguments StringArray) returns bool
	let result = try MxSubprocess.run(Executable.name(tool.clone()), arguments: arguments, deadline: toolTimeoutMs) otherwise return false
	return result.succeeded()
end 'runTool'

function hostRefusesListing(directory FilePath) returns bool
	var arguments = StringArray.create(0)
	#if os(Windows)
		arguments.push("-NoProfile")
		arguments.push("-Command")
		arguments.push("try \{ [void][System.IO.Directory]::GetFileSystemEntries('{directory.path}'); exit 0 \} catch [System.UnauthorizedAccessException] \{ exit {listerRefusedExit} \}")
		let result = try MxSubprocess.run(Executable.name("powershell"), arguments: arguments, deadline: toolTimeoutMs) otherwise panic("the host's lister did not run")
	#else
		arguments.push("-r")
		arguments.push("{directory.path}")
		let result = try MxSubprocess.run(Executable.name("test"), arguments: arguments, deadline: toolTimeoutMs) otherwise panic("the host's lister did not run")
	#endif
	if result.succeeded() 'listable'
		return false
	end 'listable'
	if not result.status.exitedWith(listerRefusedExit) 'unanswered'
		panic("the host's lister answered {codeOfExit(result.status)}, neither listing nor refusing")
	end 'unanswered'
	return true
end 'hostRefusesListing'

function tokenBypassesDenial() returns bool
	var arguments = StringArray.create(0)
	#if os(Windows)
		arguments.push("/priv")
		arguments.push("/fo")
		arguments.push("csv")
		arguments.push("/nh")
		// By its path: a bash of Windows has a whoami of its own on PATH, which tells no privileges.
		let systemRoot = try Process.environmentVariable("SystemRoot") otherwise panic("SystemRoot is not set")
		let whoami = try FilePath.from("{systemRoot}\\System32\\whoami.exe") otherwise panic("{systemRoot} is no path")
		let result = try MxSubprocess.run(Executable.path(whoami), arguments: arguments, deadline: toolTimeoutMs) otherwise panic("the host's privilege report did not run")
		return result.succeeded() and (result.stdout.contains("SeBackupPrivilege") or result.stdout.contains("SeRestorePrivilege"))
	#else
		arguments.push("-u")
		let result = try MxSubprocess.run(Executable.name("id"), arguments: arguments, deadline: toolTimeoutMs) otherwise panic("the host's privilege report did not run")
		return result.succeeded() and result.stdout.trim() == "0"
	#endif
end 'tokenBypassesDenial'

let accessBits = 0o777

let deniedMode = 0o000

// The deny tool reported success, so a mode that reads back as another one was not recorded. Windows reports no mode.
function filesystemDroppedDenial(directory FilePath) returns bool
	let mode = try File.mode(directory) otherwise panic("the denied directory's mode was not read")
	return match mode.permissions 'permissions'
		bits(value) gives (value and accessBits) != deniedMode
		notReported gives false
	end 'permissions'
end 'filesystemDroppedDenial'

function denyListing(directory FilePath) returns bool
	var arguments = StringArray.create(0)
	#if os(Windows)
		arguments.push("{directory.path}")
		arguments.push("/deny")
		arguments.push("*S-1-1-0:(RD)")
		return runTool("icacls", arguments: arguments)
	#else
		arguments.push("000")
		arguments.push("{directory.path}")
		return runTool("chmod", arguments: arguments)
	#endif
end 'denyListing'

function restoreListing(directory FilePath) returns bool
	var arguments = StringArray.create(0)
	#if os(Windows)
		arguments.push("{directory.path}")
		arguments.push("/remove:d")
		arguments.push("*S-1-1-0")
		return runTool("icacls", arguments: arguments)
	#else
		arguments.push("755")
		arguments.push("{directory.path}")
		return runTool("chmod", arguments: arguments)
	#endif
end 'restoreListing'

function main() returns ExitCode
	let directory = (try Directory.currentPath() otherwise panic("no working directory")).join(directoryName)
	try Directory.createAll(directory) otherwise 'madeIt'
		return 2
	end 'madeIt'
	if not denyListing(directory) 'denied'
		try Directory.delete(directory) otherwise ignore
		return 3
	end 'denied'
	let hostRefuses = hostRefusesListing(directory)
	let denialExplained = hostRefuses or tokenBypassesDenial() or filesystemDroppedDenial(directory)
	var verdict = "listed"
	if let entries = try Directory.list(directory) 'listed'
		verdict = "listed {entries.count()} entries"
	end 'listed' else (e) 'refused'
		verdict = e.name
	end 'refused'
	if not restoreListing(directory) 'restored'
		return 4
	end 'restored'
	try Directory.delete(directory) otherwise return 5
	let expected = "accessDenied" if hostRefuses else "listed 0 entries"
	print("list answered what the host's lister did {verdict == expected}\n")
	print("a denial that did not bind is explained {denialExplained}\n")
	if verdict != expected 'disagreed'
		print("the host refuses listing {hostRefuses}, Directory.list answered {verdict}\n")
	end 'disagreed'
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
list answered what the host's lister did true
a denial that did not bind is explained true
```

<!-- test: directory-exists -->
```maxon
function main() returns ExitCode
	if Directory.exists(FilePath from "../stdlib") 'check'
		return 42
	end 'check'
	return 0
end 'main'
```
```exitcode
42
```

<!-- test: directory-is-directory -->
```maxon
function main() returns ExitCode
	if Directory.isDirectory(FilePath from "../stdlib") 'check'
		return 42
	end 'check'
	return 0
end 'main'
```
```exitcode
42
```

<!-- test: file-is-not-directory -->
```maxon
function main() returns ExitCode
	// Test that a nonexistent path is not a directory
	if Directory.isDirectory(FilePath from "nonexistent_path_12345") 'check'
		return 1
	end 'check'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: current-directory-not-empty -->
```maxon
function main() returns ExitCode
	let cwd = try Directory.currentPath() otherwise panic("no working directory")
	if "{cwd.path}".count() > 0 'ok'
		return 42
	end 'ok'
	return 0
end 'main'
```
```exitcode
42
```

<!-- test: current-directory-is-directory -->
```maxon
function main() returns ExitCode
	let cwd = try Directory.currentPath() otherwise panic("no working directory")
	if Directory.exists(cwd) 'ok'
		return 42
	end 'ok'
	return 0
end 'main'
```
```exitcode
42
```

<!-- test: exists-follows-a-link-and-a-dangling-one-is-not-there -->
<!-- unsupported-targets: wasm32-wasi -->
`File.exists`, `Directory.exists` and `Directory.isDirectory` answer for what a link names, as Go's `os.Stat` does: a link whose
target is gone is not there, and only `File.linkMode` still answers for the link itself. A path that ends in a separator names
what the link names there too. The link is a junction on Windows and a symbolic link elsewhere.
```maxon
let linkToolDeadlineMs = 30000 as WaitDeadlineMs

function plantDirectoryLink(link FilePath, target FilePath) returns bool
	#if os(Windows)
		let tool = "cmd"
		let arguments = ["/c", "mklink", "/J", link.path.clone(), target.path.clone()]
	#else
		let tool = "ln"
		let arguments = ["-s", target.path.clone(), link.path.clone()]
	#endif
	let ran = try Subprocess.run(Executable.name(tool), arguments: arguments, deadline: linkToolDeadlineMs) otherwise return false
	return ran.succeeded()
end 'plantDirectoryLink'

function linkKind(path FilePath) returns String
	let mode = try File.linkMode(path) otherwise (e) 'refused'
		return e.name.clone()
	end 'refused'
	#if os(Windows)
		return "the link's own" if mode.kind == FileKind.junction else mode.kind.name.clone()
	#else
		return "the link's own" if mode.kind == FileKind.symbolicLink else mode.kind.name.clone()
	#endif
end 'linkKind'

function said(link FilePath) returns String
	return "Directory.exists {Directory.exists(link)}, Directory.isDirectory {Directory.isDirectory(link)}, File.exists {File.exists(link)}, File.linkMode {linkKind(link)}"
end 'said'

function main() returns ExitCode
	let base = try Directory.createTemporary("exists-link-*") otherwise return 1
	let target = base.join("target")
	let link = base.join("link")
	try Directory.createAll(target) otherwise return 2
	if not plantDirectoryLink(link, target: target) then return 3
	print("a link to a directory: {said(link)}\n")
	let closed = try FilePath.from("{link.path}/") otherwise return 4
	print("the same with a separator at its end: {said(closed)}\n")
	try Directory.delete(target) otherwise return 5
	print("the target removed: {said(link)}\n")
	if not Directory.removeTree(base).isEmpty() then return 6
	return 0
end 'main'
```
```stdout
a link to a directory: Directory.exists true, Directory.isDirectory true, File.exists true, File.linkMode the link's own
the same with a separator at its end: Directory.exists true, Directory.isDirectory true, File.exists true, File.linkMode directory
the target removed: Directory.exists false, Directory.isDirectory false, File.exists false, File.linkMode the link's own
```
```exitcode
0
```

<!-- test: current-path-of-a-removed-directory-throws-not-found -->
<!-- unsupported-targets: x64-windows, wasm32-wasi -->
Linux and macOS let a process's working directory be removed from under it, and Windows refuses to. The program runs
itself in a fresh directory, and the child removes that directory and asks for its working directory.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function child() returns ExitCode
	let here = try Directory.currentPath() otherwise return 2
	try Directory.delete(here) otherwise return 3
	_ = try Directory.currentPath() otherwise (refused) 'removed'
		print("{refused}\n")
		return 0
	end 'removed'
	return 4
end 'child'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'iAmTheChild'
		return child()
	end 'iAmTheChild'
	let me = try Process.executablePath() otherwise return 5
	let directory = try Directory.createTemporary("removed-working-directory-*") otherwise return 6
	var argv = StringArray.create(0)
	argv.push("child")
	var config = Configuration.create(Executable.path(me), deadline: childRunDeadlineMs, workingDirectory: WorkingDirectory.at(directory))
	config.arguments = argv
	let run = try MxSubprocess.runConfiguration(config) otherwise return 7
	print(run.stdout)
	return try codeOfExit(run.status) as ExitCode otherwise return 8
end 'main'

// The code that a process which exited ended with.
function codeOfExit(status TerminationStatus) returns ExitInt
	match status 'status'
		exited(code) then return code
		signalled then panic("a signal ended the process")
	end 'status'
end 'codeOfExit'
```
```stdout
notFound
```
```exitcode
0
```

### Removing a directory

`Directory.delete` removes an EMPTY directory and throws for anything else — a directory holding a
file, and a name nothing created. These three cases run beside every other case in the suite, so each
names a directory nothing else here could reach and takes it away again.

<!-- test: delete-removes-an-empty-directory -->
```maxon
function main() returns ExitCode
	let dir = FilePath from "test_delete_empty_a7c1"
	try Directory.createAll(dir) otherwise 'couldNotCreate'
		return 1
	end 'couldNotCreate'
	try Directory.delete(dir) otherwise return 2
	if Directory.exists(dir) 'stillThere'
		return 3
	end 'stillThere'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: delete-refuses-a-directory-that-is-not-empty -->
```maxon
function main() returns ExitCode
	let dir = FilePath from "test_delete_nonempty_3e8d"
	try Directory.createAll(dir) otherwise 'couldNotCreate'
		return 1
	end 'couldNotCreate'
	let occupant = dir.join("occupant.txt")
	try File.writeText(occupant, content: "x") otherwise return 2
	var refused = false
	try Directory.delete(dir) otherwise 'refusedNonEmpty'
		refused = true
	end 'refusedNonEmpty'
	// Read before the cleanup below takes the directory away for real.
	let survived = Directory.exists(dir)
	try File.delete(occupant) otherwise ignore
	try Directory.delete(dir) otherwise ignore
	if not refused 'removedADirectoryHoldingAFile'
		return 3
	end 'removedADirectoryHoldingAFile'
	if not survived 'removedWhatItRefused'
		return 4
	end 'removedWhatItRefused'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: delete-refuses-a-path-that-is-not-there -->
```maxon
function main() returns ExitCode
	let missing = FilePath from "test_delete_absent_5b20"
	if Directory.exists(missing) 'somethingIsThere'
		return 1
	end 'somethingIsThere'
	try Directory.delete(missing) otherwise return 42
	return 2
end 'main'
```
```exitcode
42
```

<!-- test: delete-refuses-an-existing-file-as-not-a-directory-and-leaves-it -->
```maxon
function main() returns ExitCode
	let file = FilePath from "test_delete_file_8a4f.txt"
	try File.writeText(file, content: "x") otherwise return 1
	var answeredAsExpected = false
	try Directory.delete(file) otherwise (refusal) 'refused'
		answeredAsExpected = refusal == DirectoryDeleteError.notADirectory
	end 'refused'
	let survived = File.exists(file)
	try File.delete(file) otherwise ignore
	if not survived 'removedAFile'
		return 2
	end 'removedAFile'
	if not answeredAsExpected 'wrongAnswer'
		return 3
	end 'wrongAnswer'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: delete-answers-not-found-for-a-path-through-a-file -->
```maxon
function main() returns ExitCode
	let file = FilePath from "test_delete_through_file_c93b.txt"
	try File.writeText(file, content: "x") otherwise return 1
	var answeredAsExpected = false
	try Directory.delete(file.join("below")) otherwise (refusal) 'refused'
		if refusal == DirectoryDeleteError.notFound 'asNotFound'
			answeredAsExpected = true
		end 'asNotFound'
	end 'refused'
	try File.delete(file) otherwise ignore
	if not answeredAsExpected 'wrongAnswer'
		return 2
	end 'wrongAnswer'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: delete-refuses-a-dangling-link-as-is-link-and-leaves-it -->
<!-- unsupported-targets: x64-windows -->
A symbolic link whose target is gone is still an entry at its path, so `Directory.delete` of it is `isLink`
and the link stays: nothing resolves through it, and only a lookup that does not follow links finds it.
```maxon
let linkToolTimeoutMs = 30000 as WaitDeadlineMs

function plantLink(link FilePath, target FilePath) returns bool
	var arguments = StringArray.create(0)
	arguments.push("-s")
	arguments.push("{target.path}")
	arguments.push("{link.path}")
	let result = try MxSubprocess.run(Executable.name("ln"), arguments: arguments, deadline: linkToolTimeoutMs) otherwise return false
	return result.succeeded()
end 'plantLink'

function main() returns ExitCode
	let base = (try Directory.currentPath() otherwise panic("no working directory")).join("test_delete_dangling_link_6d2e")
	let link = base.join("dangling")
	try Directory.createAll(base) otherwise 'couldNotCreate'
		return 1
	end 'couldNotCreate'
	if not plantLink(link, target: base.join("nothing-here")) 'couldNotLink'
		return 2
	end 'couldNotLink'
	var answeredAsExpected = false
	try Directory.delete(link) otherwise (refusal) 'refused'
		answeredAsExpected = refusal == DirectoryDeleteError.isLink
	end 'refused'
	let entries = try Directory.list(base) otherwise return 7
	let kept = entries.count()
	try Link.delete(link) otherwise return 3
	try Directory.delete(base) otherwise return 4
	if not answeredAsExpected 'wrongAnswer'
		return 5
	end 'wrongAnswer'
	if kept != 1 'removedTheLink'
		return 6
	end 'removedTheLink'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: delete-refuses-a-link-of-any-kind-as-is-link-and-leaves-it -->
<!-- unsupported-targets: wasm32-wasi -->
`Directory.delete` of a link is `isLink`, whether it names a file, a directory or nothing: the link stays, and so does
what it names, an empty directory among it. On Windows a junction is such a link too; a symbolic link there takes an elevated or
a developer's process, and any other holds the junctions alone. A file, or a link to one, spelled with a separator at its end is
`notFound`. The case prints only what differs from that.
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
		links.push(base.join("junction-to-empty"))
		junction(base.join("junction-to-empty"), target: base.join("empty"))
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
	if not symbolicLink(base.join("link-to-empty"), target: base.join("empty"), toDirectory: true) then panic("no directory link")
	links.push(base.join("link-to-empty"))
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
	try Directory.delete(link) otherwise (refusal) 'refused'
		answer = refusal.name.clone()
	end 'refused'
	let there = entryThere(link)
	if answer != "isLink" or not there then print("{link.filename()}: Directory.delete answered {answer}, the link there {there}\n")
end 'judge'

// A separator at the end asks for a directory, and after a file or a link to one there is none.
function judgeSeparated(entry FilePath)
	let closed = try FilePath.from("{entry.path}/") otherwise panic("{entry.path}/ is no path")
	var answer = "done"
	try Directory.delete(closed) otherwise (refusal) 'refused'
		answer = refusal.name.clone()
	end 'refused'
	let there = entryThere(entry)
	if answer != "notFound" or not there then print("{entry.filename()}/: Directory.delete answered {answer}, the entry there {there}\n")
end 'judgeSeparated'

function expectKept(path FilePath)
	let text = try File.readText(path) otherwise "(unread)"
	if text != "kept" then print("{path.filename()} holds '{text}'\n")
end 'expectKept'

function main() returns ExitCode
	let base = try Directory.createTemporary("refuse-link-*") otherwise return 1
	let directory = base.join("directory")
	try File.writeText(base.join("file"), content: "kept") otherwise return 2
	try Directory.createAll(directory) otherwise return 3
	try File.writeText(directory.join("inner"), content: "kept") otherwise return 4
	try Directory.createAll(base.join("empty")) otherwise return 5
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
	if not Directory.isDirectory(base.join("empty")) then print("the empty directory is gone\n")
	if not Directory.removeTree(base).isEmpty() then return 6
	return 0
end 'main'
```
```stdout
```
```exitcode
0
```

<!-- test: delete-of-a-path-that-ends-in-a-separator-removes-a-directory-and-no-link -->
<!-- unsupported-targets: wasm32-wasi -->
A path that ends in a separator names the directory it leads to. `Directory.delete` removes an empty directory so spelled,
refuses a link or a junction that leads to one as `deleteFailed`, leaving both, and after a file, a link to one or a link
whose target is gone nothing is there (`notFound`). The case prints only what differs from that.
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

function deleted(entry FilePath, separators String) returns String
	try Directory.delete(spelled(entry, separators: separators)) otherwise (refusal) 'refused'
		return refusal.name.clone()
	end 'refused'
	return "done"
end 'deleted'

// The entry is deleted by its path with one separator and with two after it, and stays both times.
function judge(entry FilePath, wanted String)
	for separators in ["/", "//"] 'spellings'
		let answer = deleted(entry, separators: separators)
		let there = entryThere(entry)
		if answer != wanted or not there then print("{entry.filename()}{separators}: Directory.delete answered {answer}, the entry there {there}\n")
	end 'spellings'
end 'judge'

function main() returns ExitCode
	let base = try Directory.createTemporary("remove-separated-*") otherwise return 1
	let file = base.join("file")
	try File.writeText(file, content: "kept") otherwise return 2
	for separators in ["/", "//"] 'removals'
		planted(base.join("removed"))
		let answer = deleted(base.join("removed"), separators: separators)
		let there = entryThere(base.join("removed"))
		if answer != "done" or there then print("removed{separators}: Directory.delete answered {answer}, the directory there {there}\n")
	end 'removals'
	planted(base.join("empty"))
	filled(base.join("filled"))
	judge(base.join("filled"), wanted: "notEmpty")
	judge(file, wanted: "notFound")
	#if os(Windows)
		junction(base.join("junction-to-empty"), target: base.join("empty"))
		junction(base.join("junction-to-filled"), target: base.join("filled"))
		planted(base.join("gone"))
		junction(base.join("dangling-junction"), target: base.join("gone"))
		try Directory.delete(base.join("gone")) otherwise return 3
		judge(base.join("junction-to-empty"), wanted: "deleteFailed")
		judge(base.join("junction-to-filled"), wanted: "deleteFailed")
		judge(base.join("dangling-junction"), wanted: "notFound")
	#endif
	if mayLink() 'links'
		linked(base.join("link-to-empty"), target: "empty")
		linked(base.join("link-to-filled"), target: "filled")
		linked(base.join("file-link"), target: "file")
		linked(base.join("dangling-link"), target: "nowhere")
		judge(base.join("link-to-empty"), wanted: "deleteFailed")
		judge(base.join("link-to-filled"), wanted: "deleteFailed")
		judge(base.join("file-link"), wanted: "notFound")
		judge(base.join("dangling-link"), wanted: "notFound")
	end 'links'
	if not Directory.isDirectory(base.join("empty")) then print("the empty directory is gone\n")
	expectKept(base.join("filled").join("inner"))
	expectKept(file)
	if not Directory.removeTree(base).isEmpty() then return 4
	return 0
end 'main'
```
```stdout
```
```exitcode
0
```

<!-- test: delete-judges-the-kind-of-an-entry-that-another-process-holds -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
An entry of the kind that a delete does not take is refused as that, held or not: a directory that another process works in is
`isDirectory` to `File.delete`, and a file held open without delete sharing is `notADirectory` to `Directory.delete`. The call
that takes the kind is `busy`. Only Windows refuses to delete what another process holds.
```maxon
let holderEndMs = 30000 as WaitDeadlineMs

let holderAnnouncement = "holding"

function holderArguments(file FilePath, worked FilePath) returns StringArray
	var arguments = StringArray.create(0)
	arguments.push("-NoProfile")
	arguments.push("-NonInteractive")
	arguments.push("-Command")
	arguments.push("$ErrorActionPreference = 'Stop'; $held = [System.IO.File]::Open('{file.path}', 'Open', 'Read', 'Read'); [System.IO.Directory]::SetCurrentDirectory('{worked.path}'); [Console]::Out.WriteLine('{holderAnnouncement}'); [Console]::Out.Flush(); [void][Console]::In.ReadToEnd()")
	return arguments
end 'holderArguments'

function heldAnnounced(mutates holder StreamingSubprocess) returns bool
	var output = try holder.takeStdout() otherwise return false
	let announcement = try output.readLine() otherwise return false
	return match announcement 'announcement'
		line(text) gives text.trim() == holderAnnouncement
		ended gives false
	end 'announcement'
end 'heldAnnounced'

function asFile(path FilePath) returns String
	try File.delete(path) otherwise (e) 'refused'
		return e.name.clone()
	end 'refused'
	return "done"
end 'asFile'

function asDirectory(path FilePath) returns String
	try Directory.delete(path) otherwise (refusal) 'refused'
		return refusal.name.clone()
	end 'refused'
	return "done"
end 'asDirectory'

function main() returns ExitCode
	let base = try Directory.createTemporary("delete-held-*") otherwise return 1
	let file = base.join("file")
	let worked = base.join("worked")
	try File.writeText(file, content: "kept") otherwise return 2
	try Directory.createAll(worked) otherwise return 3
	var holder = try StreamingSubprocess.spawn(Executable.name("powershell"), arguments: holderArguments(file, worked: worked)) otherwise return 4
	if not heldAnnounced(holder) then return 5
	print("a directory a process works in: File.delete {asFile(worked)}, Directory.delete {asDirectory(worked)}\n")
	print("a file another process holds: File.delete {asFile(file)}, Directory.delete {asDirectory(file)}\n")
	holder.closeStdin()
	_ = try holder.wait(deadline: WaitDeadline.within(holderEndMs)) otherwise return 6
	holder.release()
	if not Directory.removeTree(base, waitForBusy: Directory.afterRunWait).isEmpty() then return 7
	return 0
end 'main'
```
```stdout
a directory a process works in: File.delete isDirectory, Directory.delete busy
a file another process holds: File.delete busy, Directory.delete notADirectory
```
```exitcode
0
```

<!-- test: delete-refuses-a-differently-cased-spelling-of-an-existing-file -->
<!-- unsupported-targets: x64-windows -->
Whether a path names an entry is the file system's answer, not a comparison of spellings: on a volume that
folds case, a spelling of an existing file in other letters names that file, so `Directory.delete` of it is
`notADirectory` and the file stays. On a volume that does not fold case the spelling names nothing, and the
answer is `notFound`.
```maxon
let testToolTimeoutMs = 30000 as WaitDeadlineMs

function hostFindsAnEntryAt(path FilePath) returns bool
	var arguments = StringArray.create(0)
	arguments.push("-e")
	arguments.push("{path.path}")
	let result = try MxSubprocess.run(Executable.name("test"), arguments: arguments, deadline: testToolTimeoutMs) otherwise panic("the host's existence test could not run")
	if result.succeeded() 'found'
		return true
	end 'found'
	if not result.status.exitedWith(1) 'neither'
		panic("the host's existence test answered {codeOfExit(result.status)}, neither found nor absent")
	end 'neither'
	return false
end 'hostFindsAnEntryAt'

function main() returns ExitCode
	let base = (try Directory.currentPath() otherwise panic("no working directory")).join("test_delete_other_case_3f7a")
	let file = base.join("entry.txt")
	let otherCase = base.join("ENTRY.TXT")
	try Directory.createAll(base) otherwise 'couldNotCreate'
		return 1
	end 'couldNotCreate'
	try File.writeText(file, content: "x") otherwise return 2
	let foldsCase = hostFindsAnEntryAt(otherCase)
	let expected = DirectoryDeleteError.notADirectory if foldsCase else DirectoryDeleteError.notFound
	var answeredAsExpected = false
	try Directory.delete(otherCase) otherwise (refusal) 'refused'
		answeredAsExpected = refusal == expected
	end 'refused'
	let survived = File.exists(file)
	try File.delete(file) otherwise return 3
	try Directory.delete(base) otherwise return 4
	print("the answer is the file system's {answeredAsExpected}\n")
	print("the file stays {survived}\n")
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
```stdout
the answer is the file system's true
the file stays true
```

### Removing a tree

`Directory.removeTree` and `Directory.removeContents` answer the paths they could not remove. Each case
below makes its own directories and takes them away again on its passing path.

<!-- test: remove-tree-of-a-path-that-ends-in-a-separator-removes-the-directory-and-no-link -->
<!-- unsupported-targets: wasm32-wasi -->
A path that ends in a separator names the directory it leads to. `Directory.removeTree` removes a directory so spelled;
a link or a junction that leads to one is answered and nothing is removed, so an empty answer never stands for a link that
stays; and after a file, a link to one or a link whose target is gone nothing is there. `Directory.removeContents` empties
the directory that the path leads to. The case prints only what differs from that.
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

// What a removal answered: nothing, the very path it was asked about, or else what it holds.
function said(unremoved FilePathArray, asked FilePath) returns String
	if unremoved.isEmpty() then return "nothing"
	if unremoved.count() == 1 and unremoved.get(0).path == asked.path then return "the path"
	return "{unremoved.count()} entries, the first {unremoved.get(0).path}"
end 'said'

function judgeTree(entry FilePath, separators String, wanted String, stays bool)
	let asked = spelled(entry, separators: separators)
	let answer = said(Directory.removeTree(asked), asked: asked)
	let there = entryThere(entry)
	if answer != wanted or there != stays then print("{entry.filename()}{separators}: removeTree answered {answer}, the entry there {there}\n")
end 'judgeTree'

function judgeContents(entry FilePath, separators String)
	let asked = spelled(entry, separators: separators)
	let answer = said(Directory.removeContents(asked), asked: asked)
	let there = entryThere(entry)
	if answer != "nothing" or not there then print("{entry.filename()}{separators}: removeContents answered {answer}, the entry there {there}\n")
end 'judgeContents'

function expectEmptied(directory FilePath)
	if not Directory.isDirectory(directory) then print("{directory.path} is gone\n")
	if entryThere(directory.join("inner")) then print("{directory.path} was not emptied\n")
end 'expectEmptied'

// A link to a directory: removeTree answers it and removes nothing, and removeContents empties what it leads to.
function judgeDirectoryLink(link FilePath, target FilePath, separators String)
	filled(target)
	judgeTree(link, separators: separators, wanted: "the path", stays: true)
	expectKept(target.join("inner"))
	judgeContents(link, separators: separators)
	expectEmptied(target)
end 'judgeDirectoryLink'

function main() returns ExitCode
	let base = try Directory.createTemporary("tree-separated-*") otherwise return 1
	let file = base.join("file")
	let target = base.join("target")
	try File.writeText(file, content: "kept") otherwise return 2
	planted(target)
	let links = mayLink()
	if links 'made'
		linked(base.join("directory-link"), target: "target")
		linked(base.join("file-link"), target: "file")
		linked(base.join("dangling-link"), target: "nowhere")
	end 'made'
	#if os(Windows)
		junction(base.join("junction"), target: target)
		planted(base.join("gone"))
		junction(base.join("dangling-junction"), target: base.join("gone"))
		try Directory.delete(base.join("gone")) otherwise return 3
	#endif
	for separators in ["/", "//"] 'spellings'
		planted(base.join("empty"))
		judgeTree(base.join("empty"), separators: separators, wanted: "nothing", stays: false)
		filled(base.join("filled"))
		judgeContents(base.join("filled"), separators: separators)
		expectEmptied(base.join("filled"))
		filled(base.join("filled"))
		judgeTree(base.join("filled"), separators: separators, wanted: "nothing", stays: false)
		judgeTree(file, separators: separators, wanted: "nothing", stays: true)
		judgeContents(file, separators: separators)
		if links 'linked'
			judgeDirectoryLink(base.join("directory-link"), target: target, separators: separators)
			judgeTree(base.join("file-link"), separators: separators, wanted: "nothing", stays: true)
			judgeContents(base.join("file-link"), separators: separators)
			judgeTree(base.join("dangling-link"), separators: separators, wanted: "nothing", stays: true)
			judgeContents(base.join("dangling-link"), separators: separators)
		end 'linked'
		#if os(Windows)
			judgeDirectoryLink(base.join("junction"), target: target, separators: separators)
			judgeTree(base.join("dangling-junction"), separators: separators, wanted: "nothing", stays: true)
			judgeContents(base.join("dangling-junction"), separators: separators)
		#endif
	end 'spellings'
	expectKept(file)
	if not Directory.removeTree(base).isEmpty() then return 4
	return 0
end 'main'
```
```stdout
```
```exitcode
0
```

<!-- test: remove-tree-removes-a-nested-tree -->
```maxon
function main() returns ExitCode
	let base = FilePath from "test_remove_tree_nested_9c4e"
	let deep = base.join("a").join("b")
	try Directory.createAll(deep) otherwise 'couldNotCreate'
		return 1
	end 'couldNotCreate'
	try File.writeText(base.join("top.txt"), content: "x") otherwise return 2
	try File.writeText(base.join("a").join("mid.txt"), content: "x") otherwise return 3
	try File.writeText(deep.join("leaf.txt"), content: "x") otherwise return 4
	let unremoved = Directory.removeTree(base)
	if not unremoved.isEmpty() 'reportedAFailure'
		return 5
	end 'reportedAFailure'
	if Directory.exists(base) 'stillThere'
		return 6
	end 'stillThere'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: remove-tree-removes-a-file -->
```maxon
function main() returns ExitCode
	let file = FilePath from "test_remove_tree_file_1b3d.txt"
	try File.writeText(file, content: "x") otherwise return 1
	let unremoved = Directory.removeTree(file)
	if not unremoved.isEmpty() 'reportedAFailure'
		return 2
	end 'reportedAFailure'
	if File.exists(file) 'stillThere'
		return 3
	end 'stillThere'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: remove-tree-of-a-path-nothing-is-at-reports-nothing -->
```maxon
function main() returns ExitCode
	let missing = FilePath from "test_remove_tree_absent_6d02"
	if Directory.exists(missing) or File.exists(missing) 'somethingIsThere'
		return 1
	end 'somethingIsThere'
	if not Directory.removeTree(missing).isEmpty() 'reportedAFailure'
		return 2
	end 'reportedAFailure'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: remove-contents-empties-a-directory-and-keeps-it -->
```maxon
function main() returns ExitCode
	let base = FilePath from "test_remove_contents_c8f1"
	let nested = base.join("sub")
	try Directory.createAll(nested) otherwise 'couldNotCreate'
		return 1
	end 'couldNotCreate'
	try File.writeText(base.join("top.txt"), content: "x") otherwise return 2
	try File.writeText(nested.join("leaf.txt"), content: "x") otherwise return 3
	let unremoved = Directory.removeContents(base)
	if not unremoved.isEmpty() 'reportedAFailure'
		return 4
	end 'reportedAFailure'
	if not Directory.exists(base) 'directoryWentToo'
		return 5
	end 'directoryWentToo'
	let left = try Directory.list(base) otherwise return 6
	if not left.isEmpty() 'somethingStays'
		return 7
	end 'somethingStays'
	try Directory.delete(base) otherwise return 8
	return 42
end 'main'
```
```exitcode
42
```

A call that waits for busy files removes what nothing holds exactly as the one-pass call does: the three cases below
hold nothing open, so the wait has nothing to wait for and each answers what its one-pass twin answers.

<!-- test: remove-tree-waiting-for-busy-removes-a-nested-tree -->
```maxon
function main() returns ExitCode
	let base = FilePath from "test_remove_tree_waiting_nested_4b8e"
	let deep = base.join("a").join("b")
	try Directory.createAll(deep) otherwise 'couldNotCreate'
		return 1
	end 'couldNotCreate'
	try File.writeText(base.join("top.txt"), content: "x") otherwise return 2
	try File.writeText(base.join("a").join("mid.txt"), content: "x") otherwise return 3
	try File.writeText(deep.join("leaf.txt"), content: "x") otherwise return 4
	let unremoved = Directory.removeTree(base, waitForBusy: WaitDeadline.within(60000))
	if not unremoved.isEmpty() 'reportedAFailure'
		return 5
	end 'reportedAFailure'
	if Directory.exists(base) 'stillThere'
		return 6
	end 'stillThere'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: remove-tree-waiting-for-busy-of-a-path-nothing-is-at-reports-nothing -->
```maxon
function main() returns ExitCode
	let missing = FilePath from "test_remove_tree_waiting_absent_7e15"
	if Directory.exists(missing) or File.exists(missing) 'somethingIsThere'
		return 1
	end 'somethingIsThere'
	if not Directory.removeTree(missing, waitForBusy: WaitDeadline.within(60000)).isEmpty() 'reportedAFailure'
		return 2
	end 'reportedAFailure'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: remove-contents-waiting-for-busy-empties-a-directory-and-keeps-it -->
```maxon
function main() returns ExitCode
	let base = FilePath from "test_remove_contents_waiting_d3a6"
	let nested = base.join("sub")
	try Directory.createAll(nested) otherwise 'couldNotCreate'
		return 1
	end 'couldNotCreate'
	try File.writeText(base.join("top.txt"), content: "x") otherwise return 2
	try File.writeText(nested.join("leaf.txt"), content: "x") otherwise return 3
	let unremoved = Directory.removeContents(base, waitForBusy: WaitDeadline.within(60000))
	if not unremoved.isEmpty() 'reportedAFailure'
		return 4
	end 'reportedAFailure'
	if not Directory.exists(base) 'directoryWentToo'
		return 5
	end 'directoryWentToo'
	let left = try Directory.list(base) otherwise return 6
	if not left.isEmpty() 'somethingStays'
		return 7
	end 'somethingStays'
	try Directory.delete(base) otherwise return 8
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: remove-tree-removes-a-directory-link-and-not-what-it-points-at -->
A directory link inside the tree is removed as an entry. The directory it points at, and what that holds, is
never entered. The link is a junction on Windows and a symbolic link elsewhere.
```maxon
let linkToolTimeoutMs = 30000 as WaitDeadlineMs

function plantDirectoryLink(link FilePath, target FilePath) returns bool
	var arguments = StringArray.create(0)
	#if os(Windows)
		arguments.push("/c")
		arguments.push("mklink")
		arguments.push("/J")
		arguments.push("{link.path}")
		arguments.push("{target.path}")
		let tool = "cmd"
	#else
		arguments.push("-s")
		arguments.push("{target.path}")
		arguments.push("{link.path}")
		let tool = "ln"
	#endif
	let result = try MxSubprocess.run(Executable.name(tool), arguments: arguments, deadline: linkToolTimeoutMs) otherwise return false
	return result.succeeded()
end 'plantDirectoryLink'

function main() returns ExitCode
	let base = (try Directory.currentPath() otherwise panic("no working directory")).join("test_remove_tree_link_base_2f7a")
	let target = (try Directory.currentPath() otherwise panic("no working directory")).join("test_remove_tree_link_target_2f7a")
	let kept = target.join("kept.txt")
	try Directory.createAll(base) otherwise return 1
	try Directory.createAll(target) otherwise return 1
	try File.writeText(kept, content: "kept") otherwise return 2
	if not plantDirectoryLink(base.join("link"), target: target) 'couldNotLink'
		return 3
	end 'couldNotLink'
	let unremoved = Directory.removeTree(base)
	if not unremoved.isEmpty() 'reportedAFailure'
		return 4
	end 'reportedAFailure'
	if Directory.exists(base) 'stillThere'
		return 5
	end 'stillThere'
	if not File.exists(kept) 'followedTheLink'
		return 6
	end 'followedTheLink'
	try File.delete(kept) otherwise return 7
	try Directory.delete(target) otherwise return 8
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: remove-tree-removes-each-kind-of-link-as-one-entry -->
<!-- unsupported-targets: wasm32-wasi -->
A link in a tree goes as one entry, whether it leads to a file, to a directory outside the tree or above it, to nothing or to
itself, and on Windows so does a junction. What a link leads to outside the tree stays. The case prints only what differs from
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

function linked(link FilePath, target FilePath)
	try Link.create(link, target: target.path) otherwise (e) 'refused'
		panic("no link {link.path}: {e.name}")
	end 'refused'
end 'linked'

// planted makes the tree with links in it and in a directory below it.
function planted(tree FilePath, outside FilePath, links bool)
	let below = tree.join("below")
	try Directory.createAll(below) otherwise panic("no directory {below.path}")
	try File.writeText(below.join("inner"), content: "goes") otherwise panic("no file in {below.path}")
	for holder in [tree.clone(), below.clone()] 'holders'
		#if os(Windows)
			for (name, target) in [("junction", outside.clone()), ("junction-to-empty", outside.join("empty")), ("broken-junction", outside.join("missing")), ("junction-loop", holder.join("junction-loop"))] 'junctions'
				try Link.createJunction(holder.join(name), target: target) otherwise (e) 'refused'
					panic("no junction {name}: {e.name}")
				end 'refused'
			end 'junctions'
		#endif
		if not links then continue 'holders'
		linked(holder.join("to-file"), target: outside.join("file"))
		linked(holder.join("to-directory"), target: outside)
		linked(holder.join("to-empty"), target: outside.join("empty"))
		linked(holder.join("to-the-tree"), target: tree)
		linked(holder.join("broken"), target: outside.join("missing"))
		linked(holder.join("loop"), target: holder.join("loop"))
	end 'holders'
end 'planted'

function judge(unremoved FilePathArray, how String)
	for path in unremoved 'each'
		print("{how} left {path.filename()}\n")
	end 'each'
end 'judge'

function main() returns ExitCode
	let base = try Directory.createTemporary("tree-of-links-*") otherwise return 1
	let tree = base.join("tree")
	let outside = base.join("outside")
	try Directory.createAll(outside.join("empty")) otherwise return 2
	try File.writeText(outside.join("file"), content: "kept") otherwise return 3
	let links = mayLink()
	planted(tree, outside: outside, links: links)
	judge(Directory.removeContents(tree), how: "removeContents")
	let left = try Directory.list(tree) otherwise return 4
	if not left.isEmpty() then print("removeContents left {left.count()} entries\n")
	planted(tree, outside: outside, links: links)
	judge(Directory.removeTree(tree), how: "removeTree")
	if Directory.exists(tree) then print("the tree is there\n")
	let text = try File.readText(outside.join("file")) otherwise "(unread)"
	if text != "kept" then print("the file outside the tree holds '{text}'\n")
	if not Directory.isDirectory(outside.join("empty")) then print("the empty directory outside the tree is gone\n")
	if not Directory.removeTree(base).isEmpty() then return 5
	return 0
end 'main'
```
```stdout
```
```exitcode
0
```

<!-- test: remove-tree-leaves-a-mounted-volume-and-answers-it -->
<!-- unsupported-targets: x64-windows, arm64-macos, wasm32-wasi -->
A volume mounted inside a tree is no part of it, and neither is one mounted at the path itself: `Directory.removeTree` does not go
into it, answers it as not removed, and removes everything beside it. No wait outlasts it, since nothing is about to let it go.
`Directory.removeContents` leaves one inside the directory too, and empties the directory that a volume is mounted at, which is the
one it is asked for. The volumes are empty ones in memory that the case mounts on directories of its own, in a namespace of its
own that ends with it. A host that refuses the namespace or a mount holds nothing here.
```maxon
// native-only: foreignProgram
let toolDeadlineMs = 60000 as WaitDeadlineMs

let longWaitMs = 20000

let childMark = "in-a-namespace-of-its-own"

// What the child says first once its volumes are mounted: without it, the host refused the namespace or a mount, and the child
// ended with refusedCode, as unshare does.
let mountedLine = "mounted"

let refusedCode = 1 as ExitCode

function planted(path FilePath, content String)
	let holder = try path.parent() otherwise panic("{path.path} has no directory")
	try Directory.createAll(holder) otherwise panic("{holder.path} cannot be made")
	try File.writeText(path, content: content) otherwise panic("{path.path} cannot be written")
end 'planted'

function textAt(path FilePath) returns String
	return try File.readText(path) otherwise (e) 'unread'
		return e.name.clone()
	end 'unread'
end 'textAt'

// judge says what a removal did where it did not answer the volume alone and leave it whole.
function judge(unremoved FilePathArray, volume FilePath, how String)
	if unremoved.count() != 1 or unremoved.get(0).path != volume.path 'other'
		for path in unremoved 'each'
			print("{how} left {path.path}\n")
		end 'each'
		print("{how} answered {unremoved.count()} entries, not the volume alone\n")
	end 'other'
	if textAt(volume.join("file")) != "kept" or textAt(volume.join("below").join("file")) != "kept" then print("{how} went into the volume\n")
end 'judge'

// mountedAt mounts an empty volume in memory at a directory and puts two files in it.
function mountedAt(volume FilePath) returns bool
	try Directory.createAll(volume) otherwise panic("{volume.path} cannot be made")
	let ran = try Subprocess.run(Executable.name("mount"), arguments: ["-t", "tmpfs", "none", volume.path.clone()], deadline: toolDeadlineMs) otherwise return false
	if not ran.succeeded() 'refused'
		printError(ran.stderr)
		return false
	end 'refused'
	planted(volume.join("file"), content: "kept")
	planted(volume.join("below").join("file"), content: "kept")
	return true
end 'mountedAt'

function inNamespace(base FilePath) returns ExitCode
	let tree = base.join("tree")
	let below = tree.join("below")
	let volume = below.join("volume")
	let root = base.join("root")
	if not mountedAt(volume) or not mountedAt(root) then return refusedCode
	print("{mountedLine}\n")
	var refused = "nothing"
	try Directory.delete(volume) otherwise (e) 'kept'
		refused = e.name.clone()
	end 'kept'
	if refused != "busy" then print("Directory.delete of the volume answered {refused}\n")
	judge(Directory.removeContents(tree), volume: volume, how: "removeContents")
	if File.exists(tree.join("beside")) or File.exists(below.join("beside")) then print("removeContents left a file beside the volume\n")
	planted(below.join("beside"), content: "goes")
	judge(Directory.removeTree(tree), volume: volume, how: "removeTree")
	if File.exists(below.join("beside")) then print("removeTree left a file beside the volume\n")
	let started = Clock.nowMs()
	judge(Directory.removeTree(tree, waitForBusy: WaitDeadline.within(longWaitMs)), volume: volume, how: "the waiting removeTree")
	if Clock.elapsedMs(started) >= longWaitMs then print("the waiting removeTree waited for the volume\n")
	judge(Directory.removeTree(root), volume: root, how: "removeTree of a volume")
	if not Directory.removeContents(root).isEmpty() or File.exists(root.join("file")) then print("removeContents of a volume left its content\n")
	return 0
end 'inNamespace'

function main() returns ExitCode
	let arguments = CommandLine.args()
	if arguments.count() > 2 then return inNamespace(try FilePath.from(arguments.get(2)) otherwise return 2)
	let me = try Process.executablePath() otherwise return 3
	let base = try Directory.createTemporary("tree-of-a-volume-*") otherwise return 4
	for name in ["beside", "below/beside"] 'entries'
		planted(base.join("tree").join(name), content: "goes")
	end 'entries'
	if let ran = try Subprocess.run(Executable.name("unshare"), arguments: ["-Urm", me.path.clone(), childMark.clone(), base.path.clone()], deadline: toolDeadlineMs) 'started'
		if ran.stdout.startsWith("{mountedLine}\n") 'mounted'
			print(ran.stdout.replace("{mountedLine}\n", with: ""))
			if not ran.succeeded() then print("the child ended with {ran.status.description()}: {ran.stderr}\n")
		end 'mounted' else 'unmounted'
			if ran.status.description() != "exited with {refusedCode}" then print("the child mounted nothing and ended with {ran.status.description()}: {ran.stderr}\n")
		end 'unmounted'
	end 'started' else (e) 'unstarted'
		if e.name != "executableNotFound" then print("unshare is refused as {e.name}\n")
	end 'unstarted'
	if not Directory.removeTree(base).isEmpty() then return 5
	return 0
end 'main'
```
```stdout
```
```exitcode
0
```

<!-- test: remove-tree-reports-what-it-cannot-remove -->
A directory the process may not list cannot be emptied. `removeTree` reports it, removes what it can around it,
and leaves the directories above it standing. The case denies itself the listing (a deny entry for Everyone on
Windows, mode 000 elsewhere), asks the host's own lister whether the denial binds this process, then restores access
and removes what it made. Whether a denial binds is the host's to say: a process holding the backup privilege lists
and removes a directory whatever its ACL says, so `removeTree` must report exactly what the host's lister refused, and a
denial that does not bind must be one the process's own token (the backup or restore privilege on Windows, uid 0
elsewhere) explains, or one the filesystem did not record: the mode read back is not the mode that `chmod` reported it
had set.
```maxon
let accessToolTimeoutMs = 30000 as WaitDeadlineMs

#if os(Windows)
	let listerRefusedExit = 5
#else
	let listerRefusedExit = 1
#endif

function runAccessTool(tool String, arguments StringArray) returns bool
	let result = try MxSubprocess.run(Executable.name(tool.clone()), arguments: arguments, deadline: accessToolTimeoutMs) otherwise return false
	return result.succeeded()
end 'runAccessTool'

function hostRefusesListing(directory FilePath) returns bool
	var arguments = StringArray.create(0)
	#if os(Windows)
		arguments.push("-NoProfile")
		arguments.push("-Command")
		arguments.push("try \{ [void][System.IO.Directory]::GetFileSystemEntries('{directory.path}'); exit 0 \} catch [System.UnauthorizedAccessException] \{ exit {listerRefusedExit} \}")
		let result = try MxSubprocess.run(Executable.name("powershell"), arguments: arguments, deadline: accessToolTimeoutMs) otherwise panic("the host's lister did not run")
	#else
		arguments.push("-r")
		arguments.push("{directory.path}")
		let result = try MxSubprocess.run(Executable.name("test"), arguments: arguments, deadline: accessToolTimeoutMs) otherwise panic("the host's lister did not run")
	#endif
	if result.succeeded() 'listable'
		return false
	end 'listable'
	if not result.status.exitedWith(listerRefusedExit) 'unanswered'
		panic("the host's lister answered {codeOfExit(result.status)}, neither listing nor refusing")
	end 'unanswered'
	return true
end 'hostRefusesListing'

function tokenBypassesDenial() returns bool
	var arguments = StringArray.create(0)
	#if os(Windows)
		arguments.push("/priv")
		arguments.push("/fo")
		arguments.push("csv")
		arguments.push("/nh")
		// By its path: a bash of Windows has a whoami of its own on PATH, which tells no privileges.
		let systemRoot = try Process.environmentVariable("SystemRoot") otherwise panic("SystemRoot is not set")
		let whoami = try FilePath.from("{systemRoot}\\System32\\whoami.exe") otherwise panic("{systemRoot} is no path")
		let result = try MxSubprocess.run(Executable.path(whoami), arguments: arguments, deadline: accessToolTimeoutMs) otherwise panic("the host's privilege report did not run")
		return result.succeeded() and (result.stdout.contains("SeBackupPrivilege") or result.stdout.contains("SeRestorePrivilege"))
	#else
		arguments.push("-u")
		let result = try MxSubprocess.run(Executable.name("id"), arguments: arguments, deadline: accessToolTimeoutMs) otherwise panic("the host's privilege report did not run")
		return result.succeeded() and result.stdout.trim() == "0"
	#endif
end 'tokenBypassesDenial'

let accessBits = 0o777

let deniedMode = 0o000

// The deny tool reported success, so a mode that reads back as another one was not recorded. Windows reports no mode.
function filesystemDroppedDenial(directory FilePath) returns bool
	let mode = try File.mode(directory) otherwise panic("the denied directory's mode was not read")
	return match mode.permissions 'permissions'
		bits(value) gives (value and accessBits) != deniedMode
		notReported gives false
	end 'permissions'
end 'filesystemDroppedDenial'

function denyListing(directory FilePath) returns bool
	var arguments = StringArray.create(0)
	#if os(Windows)
		arguments.push("{directory.path}")
		arguments.push("/deny")
		arguments.push("*S-1-1-0:(RD)")
		return runAccessTool("icacls", arguments: arguments)
	#else
		arguments.push("000")
		arguments.push("{directory.path}")
		return runAccessTool("chmod", arguments: arguments)
	#endif
end 'denyListing'

function restoreListing(directory FilePath) returns bool
	var arguments = StringArray.create(0)
	#if os(Windows)
		arguments.push("{directory.path}")
		arguments.push("/remove:d")
		arguments.push("*S-1-1-0")
		return runAccessTool("icacls", arguments: arguments)
	#else
		arguments.push("755")
		arguments.push("{directory.path}")
		return runAccessTool("chmod", arguments: arguments)
	#endif
end 'restoreListing'

function main() returns ExitCode
	let base = (try Directory.currentPath() otherwise panic("no working directory")).join("test_remove_tree_refused_e5a9")
	let locked = base.join("locked")
	try Directory.createAll(locked) otherwise 'couldNotCreate'
		return 1
	end 'couldNotCreate'
	try File.writeText(base.join("loose.txt"), content: "x") otherwise return 2
	try File.writeText(locked.join("held.txt"), content: "x") otherwise return 3
	if not denyListing(locked) 'denied'
		return 4
	end 'denied'
	let hostRefuses = hostRefusesListing(locked)
	let denialExplained = hostRefuses or tokenBypassesDenial() or filesystemDroppedDenial(locked)
	let unremoved = Directory.removeTree(base)
	var reportedLocked = false
	for stuck in unremoved 'eachStuck'
		reportedLocked = reportedLocked or stuck.filename() == "locked"
	end 'eachStuck'
	let looseGone = not File.exists(base.join("loose.txt"))
	let baseStands = Directory.exists(base)
	let expectedUnremoved = 1 if hostRefuses else 0
	let matches = unremoved.count() == expectedUnremoved and reportedLocked == hostRefuses and looseGone and baseStands == hostRefuses
	print("removeTree reported what the host refused {matches}\n")
	print("a denial that did not bind is explained {denialExplained}\n")
	if not matches 'disagreed'
		print("the host refuses listing {hostRefuses}, unremoved {unremoved.count()}, locked reported {reportedLocked}, loose.txt gone {looseGone}, base stands {baseStands}\n")
	end 'disagreed'
	if Directory.exists(locked) 'stillDenied'
		if not restoreListing(locked) 'restored'
			return 5
		end 'restored'
	end 'stillDenied'
	if not Directory.removeTree(base).isEmpty() 'stillStuck'
		return 6
	end 'stillStuck'
	if Directory.exists(base) 'stillThere'
		return 7
	end 'stillThere'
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
removeTree reported what the host refused true
a denial that did not bind is explained true
```

<!-- test: remove-tree-waiting-for-busy-reports-a-refusal-of-another-class-at-once -->
Only a file refused as busy is waited for. A directory the process may not list stays for another reason, so a call
given a minute to wait reports it and returns without spending the minute: the case fails if the call takes half of
it. It denies itself the listing as `remove-tree-reports-what-it-cannot-remove` does, asks the host's own lister
whether the denial binds this process, then restores access and removes what it made; a denial that does not bind
must be one the process's own token explains, or one the filesystem did not record.
```maxon
let accessToolTimeoutMs = 30000 as WaitDeadlineMs

let waitForBusyMs = 60000

#if os(Windows)
	let listerRefusedExit = 5
#else
	let listerRefusedExit = 1
#endif

function runAccessTool(tool String, arguments StringArray) returns bool
	let result = try MxSubprocess.run(Executable.name(tool.clone()), arguments: arguments, deadline: accessToolTimeoutMs) otherwise return false
	return result.succeeded()
end 'runAccessTool'

function hostRefusesListing(directory FilePath) returns bool
	var arguments = StringArray.create(0)
	#if os(Windows)
		arguments.push("-NoProfile")
		arguments.push("-Command")
		arguments.push("try \{ [void][System.IO.Directory]::GetFileSystemEntries('{directory.path}'); exit 0 \} catch [System.UnauthorizedAccessException] \{ exit {listerRefusedExit} \}")
		let result = try MxSubprocess.run(Executable.name("powershell"), arguments: arguments, deadline: accessToolTimeoutMs) otherwise panic("the host's lister did not run")
	#else
		arguments.push("-r")
		arguments.push("{directory.path}")
		let result = try MxSubprocess.run(Executable.name("test"), arguments: arguments, deadline: accessToolTimeoutMs) otherwise panic("the host's lister did not run")
	#endif
	if result.succeeded() 'listable'
		return false
	end 'listable'
	if not result.status.exitedWith(listerRefusedExit) 'unanswered'
		panic("the host's lister answered {codeOfExit(result.status)}, neither listing nor refusing")
	end 'unanswered'
	return true
end 'hostRefusesListing'

function tokenBypassesDenial() returns bool
	var arguments = StringArray.create(0)
	#if os(Windows)
		arguments.push("/priv")
		arguments.push("/fo")
		arguments.push("csv")
		arguments.push("/nh")
		// By its path: a bash of Windows has a whoami of its own on PATH, which tells no privileges.
		let systemRoot = try Process.environmentVariable("SystemRoot") otherwise panic("SystemRoot is not set")
		let whoami = try FilePath.from("{systemRoot}\\System32\\whoami.exe") otherwise panic("{systemRoot} is no path")
		let result = try MxSubprocess.run(Executable.path(whoami), arguments: arguments, deadline: accessToolTimeoutMs) otherwise panic("the host's privilege report did not run")
		return result.succeeded() and (result.stdout.contains("SeBackupPrivilege") or result.stdout.contains("SeRestorePrivilege"))
	#else
		arguments.push("-u")
		let result = try MxSubprocess.run(Executable.name("id"), arguments: arguments, deadline: accessToolTimeoutMs) otherwise panic("the host's privilege report did not run")
		return result.succeeded() and result.stdout.trim() == "0"
	#endif
end 'tokenBypassesDenial'

let accessBits = 0o777

let deniedMode = 0o000

// The deny tool reported success, so a mode that reads back as another one was not recorded. Windows reports no mode.
function filesystemDroppedDenial(directory FilePath) returns bool
	let mode = try File.mode(directory) otherwise panic("the denied directory's mode was not read")
	return match mode.permissions 'permissions'
		bits(value) gives (value and accessBits) != deniedMode
		notReported gives false
	end 'permissions'
end 'filesystemDroppedDenial'

function denyListing(directory FilePath) returns bool
	var arguments = StringArray.create(0)
	#if os(Windows)
		arguments.push("{directory.path}")
		arguments.push("/deny")
		arguments.push("*S-1-1-0:(RD)")
		return runAccessTool("icacls", arguments: arguments)
	#else
		arguments.push("000")
		arguments.push("{directory.path}")
		return runAccessTool("chmod", arguments: arguments)
	#endif
end 'denyListing'

function restoreListing(directory FilePath) returns bool
	var arguments = StringArray.create(0)
	#if os(Windows)
		arguments.push("{directory.path}")
		arguments.push("/remove:d")
		arguments.push("*S-1-1-0")
		return runAccessTool("icacls", arguments: arguments)
	#else
		arguments.push("755")
		arguments.push("{directory.path}")
		return runAccessTool("chmod", arguments: arguments)
	#endif
end 'restoreListing'

function main() returns ExitCode
	let base = (try Directory.currentPath() otherwise panic("no working directory")).join("test_remove_tree_waiting_refused_5c3f")
	let locked = base.join("locked")
	try Directory.createAll(locked) otherwise 'couldNotCreate'
		return 1
	end 'couldNotCreate'
	try File.writeText(base.join("loose.txt"), content: "x") otherwise return 2
	try File.writeText(locked.join("held.txt"), content: "x") otherwise return 3
	if not denyListing(locked) 'denied'
		return 4
	end 'denied'
	let hostRefuses = hostRefusesListing(locked)
	let denialExplained = hostRefuses or tokenBypassesDenial() or filesystemDroppedDenial(locked)
	let started = Clock.nowMs()
	let unremoved = Directory.removeTree(base, waitForBusy: WaitDeadline.within(waitForBusyMs as WaitDeadlineMs))
	let tookMs = Clock.elapsedMs(started)
	var reportedLocked = false
	for stuck in unremoved 'eachStuck'
		reportedLocked = reportedLocked or stuck.filename() == "locked"
	end 'eachStuck'
	let looseGone = not File.exists(base.join("loose.txt"))
	let baseStands = Directory.exists(base)
	let expectedUnremoved = 1 if hostRefuses else 0
	let matches = unremoved.count() == expectedUnremoved and reportedLocked == hostRefuses and looseGone and baseStands == hostRefuses
	let answeredAtOnce = tookMs < waitForBusyMs / 2
	print("removeTree reported what the host refused {matches}\n")
	print("it answered without spending the wait {answeredAtOnce}\n")
	print("a denial that did not bind is explained {denialExplained}\n")
	if not matches 'disagreed'
		print("the host refuses listing {hostRefuses}, unremoved {unremoved.count()}, locked reported {reportedLocked}, loose.txt gone {looseGone}, base stands {baseStands}\n")
	end 'disagreed'
	if not answeredAtOnce 'waited'
		print("removeTree took {tookMs} ms of a {waitForBusyMs} ms wait\n")
	end 'waited'
	if Directory.exists(locked) 'stillDenied'
		if not restoreListing(locked) 'restored'
			return 5
		end 'restored'
	end 'stillDenied'
	if not Directory.removeTree(base).isEmpty() 'stillStuck'
		return 6
	end 'stillStuck'
	if Directory.exists(base) 'stillThere'
		return 7
	end 'stillThere'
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
removeTree reported what the host refused true
it answered without spending the wait true
a denial that did not bind is explained true
```

A file another process holds open without sharing its deletion is waited for until it is released or the deadline
passes; the two cases below hold one with a PowerShell child that opens it sharing reads only.

<!-- test: remove-tree-waiting-for-busy-waits-for-a-file-held-without-delete-sharing -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux -->
The child announces once it holds the file and lets go of it after a fixed hold. A one-pass call made at once
reports exactly the held file, which shows the file is busy and that the one-pass call does not wait; the waiting
call then spends at least half the hold and removes the whole tree, the directory that stayed only because of the
file included. Only Windows refuses to delete a file that is held open: a POSIX host unlinks it at once, so nothing
is busy there, and wasm32-wasi starts no child process.
```maxon
let holdMs = 1500

let waitForBusyMs = 60000

let holderEndMs = 30000 as WaitDeadlineMs

let holderAnnouncement = "holding"

function holderArguments(file FilePath) returns StringArray
	var arguments = StringArray.create(0)
	arguments.push("-NoProfile")
	arguments.push("-NonInteractive")
	arguments.push("-Command")
	arguments.push("$ErrorActionPreference = 'Stop'; $held = [System.IO.File]::Open('{file.path}', 'Open', 'Read', 'Read'); try \{ [Console]::Out.WriteLine('{holderAnnouncement}'); [Console]::Out.Flush(); Start-Sleep -Milliseconds {holdMs} \} finally \{ $held.Dispose() \}")
	return arguments
end 'holderArguments'

function heldAnnounced(mutates holder StreamingSubprocess) returns bool
	var output = try holder.takeStdout() otherwise return false
	let announcement = try output.readLine() otherwise return false
	return match announcement 'announcement'
		line(text) gives text.trim() == holderAnnouncement
		ended gives false
	end 'announcement'
end 'heldAnnounced'

function endedCleanly(holder StreamingSubprocess) returns bool
	let status = try holder.wait(deadline: WaitDeadline.within(holderEndMs)) otherwise return false
	return status.isSuccess()
end 'endedCleanly'

function answersOnly(unremoved FilePathArray, file FilePath) returns bool
	var namesFile = false
	for stuck in unremoved 'eachStuck'
		namesFile = namesFile or "{stuck.path}" == "{file.path}"
	end 'eachStuck'
	return unremoved.count() == 1 and namesFile
end 'answersOnly'

function main() returns ExitCode
	let base = (try Directory.currentPath() otherwise panic("no working directory")).join("test_remove_tree_waiting_held_9d27")
	let held = base.join("held")
	let file = held.join("held.txt")
	try Directory.createAll(held) otherwise 'couldNotCreate'
		return 1
	end 'couldNotCreate'
	try File.writeText(file, content: "x") otherwise return 2
	var holder = try StreamingSubprocess.spawn(Executable.name("powershell"), arguments: holderArguments(file)) otherwise return 3
	let announced = heldAnnounced(holder)
	let onePass = Directory.removeTree(base)
	let started = Clock.nowMs()
	let unremoved = Directory.removeTree(base, waitForBusy: WaitDeadline.within(waitForBusyMs as WaitDeadlineMs))
	let tookMs = Clock.elapsedMs(started)
	holder.closeStdin()
	let ended = endedCleanly(holder)
	holder.release()
	let onePassReportedTheHeldFile = answersOnly(onePass, file: file)
	let treeGone = unremoved.isEmpty() and not Directory.exists(base)
	let waited = tookMs >= holdMs / 2
	let answeredInside = tookMs < waitForBusyMs / 2
	print("the holder announced its hold {announced}\n")
	print("the one-pass call reported only the held file {onePassReportedTheHeldFile}\n")
	print("the waiting call removed the whole tree {treeGone}\n")
	print("it waited for the hold {waited}\n")
	print("it answered far inside its deadline {answeredInside}\n")
	print("the holder ended cleanly {ended}\n")
	if not (onePassReportedTheHeldFile and treeGone and waited and answeredInside) 'disagreed'
		print("one pass left {onePass.count()}, the waiting call left {unremoved.count()} after {tookMs} ms of a {holdMs} ms hold, base stands {Directory.exists(base)}\n")
	end 'disagreed'
	if not Directory.removeTree(base).isEmpty() 'stillStuck'
		return 4
	end 'stillStuck'
	if Directory.exists(base) 'stillThere'
		return 5
	end 'stillThere'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
the holder announced its hold true
the one-pass call reported only the held file true
the waiting call removed the whole tree true
it waited for the hold true
it answered far inside its deadline true
the holder ended cleanly true
```

<!-- test: remove-tree-waiting-for-busy-answers-a-file-still-held-at-the-deadline -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux -->
The child holds the file until its stdin closes, so the file is still busy when the deadline passes: the call
answers the held file, having spent at least its deadline and not ten times it. The case then releases the child,
waits for it to end, and removes the tree in one pass. The lanes are Windows's alone for the reasons the case above
gives.
```maxon
let waitForBusyMs = 300

let longestWaitMs = waitForBusyMs * 10

let holderEndMs = 30000 as WaitDeadlineMs

let holderAnnouncement = "holding"

function holderArguments(file FilePath) returns StringArray
	var arguments = StringArray.create(0)
	arguments.push("-NoProfile")
	arguments.push("-NonInteractive")
	arguments.push("-Command")
	arguments.push("$ErrorActionPreference = 'Stop'; $held = [System.IO.File]::Open('{file.path}', 'Open', 'Read', 'Read'); try \{ [Console]::Out.WriteLine('{holderAnnouncement}'); [Console]::Out.Flush(); [void][Console]::In.ReadToEnd() \} finally \{ $held.Dispose() \}")
	return arguments
end 'holderArguments'

function heldAnnounced(mutates holder StreamingSubprocess) returns bool
	var output = try holder.takeStdout() otherwise return false
	let announcement = try output.readLine() otherwise return false
	return match announcement 'announcement'
		line(text) gives text.trim() == holderAnnouncement
		ended gives false
	end 'announcement'
end 'heldAnnounced'

function endedCleanly(holder StreamingSubprocess) returns bool
	let status = try holder.wait(deadline: WaitDeadline.within(holderEndMs)) otherwise return false
	return status.isSuccess()
end 'endedCleanly'

function answersOnly(unremoved FilePathArray, file FilePath) returns bool
	var namesFile = false
	for stuck in unremoved 'eachStuck'
		namesFile = namesFile or "{stuck.path}" == "{file.path}"
	end 'eachStuck'
	return unremoved.count() == 1 and namesFile
end 'answersOnly'

function main() returns ExitCode
	let base = (try Directory.currentPath() otherwise panic("no working directory")).join("test_remove_tree_waiting_deadline_e61a")
	let held = base.join("held")
	let file = held.join("held.txt")
	try Directory.createAll(held) otherwise 'couldNotCreate'
		return 1
	end 'couldNotCreate'
	try File.writeText(file, content: "x") otherwise return 2
	var holder = try StreamingSubprocess.spawn(Executable.name("powershell"), arguments: holderArguments(file)) otherwise return 3
	let announced = heldAnnounced(holder)
	let started = Clock.nowMs()
	let unremoved = Directory.removeTree(base, waitForBusy: WaitDeadline.within(waitForBusyMs as WaitDeadlineMs))
	let tookMs = Clock.elapsedMs(started)
	holder.closeStdin()
	let ended = endedCleanly(holder)
	holder.release()
	let answeredTheHeldFile = answersOnly(unremoved, file: file)
	let waitedOut = tookMs >= waitForBusyMs
	let gaveUpSoon = tookMs < longestWaitMs
	print("the holder announced its hold {announced}\n")
	print("the waiting call answered only the held file {answeredTheHeldFile}\n")
	print("it waited out its deadline {waitedOut}\n")
	print("it gave up soon after the deadline {gaveUpSoon}\n")
	print("the holder ended once released {ended}\n")
	if not (answeredTheHeldFile and waitedOut and gaveUpSoon) 'disagreed'
		print("the waiting call left {unremoved.count()} after {tookMs} ms of a {waitForBusyMs} ms deadline\n")
	end 'disagreed'
	if not Directory.removeTree(base).isEmpty() 'stillStuck'
		return 4
	end 'stillStuck'
	if Directory.exists(base) 'stillThere'
		return 5
	end 'stillThere'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
the holder announced its hold true
the waiting call answered only the held file true
it waited out its deadline true
it gave up soon after the deadline true
the holder ended once released true
```

<!-- test: remove-tree-waiting-for-busy-waits-for-a-directory-a-process-runs-in -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux -->
A directory that is another process's working directory is busy to a delete (`DirectoryDeleteError.busy`) and is
waited for as a busy file is. The PowerShell child makes the held directory its working directory, announces, and
ends once the file `release` beside it is gone: the waiting call deletes that file itself, after it has been refused
the held directory, which lists first, so the child ends only while the call waits. A one-pass call made before it
reports exactly the held directory. Only Windows refuses to remove a directory a process runs in; a POSIX host
removes it at once, and wasm32-wasi starts no child process.
```maxon
let waitForBusyMs = 60000

let holderEndMs = 30000 as WaitDeadlineMs

let holderAnnouncement = "holding"

function holderArguments(held FilePath, release FilePath) returns StringArray
	var arguments = StringArray.create(0)
	arguments.push("-NoProfile")
	arguments.push("-NonInteractive")
	arguments.push("-Command")
	arguments.push("$ErrorActionPreference = 'Stop'; [System.IO.Directory]::SetCurrentDirectory('{held.path}'); [Console]::Out.WriteLine('{holderAnnouncement}'); [Console]::Out.Flush(); while ([System.IO.File]::Exists('{release.path}')) \{ Start-Sleep -Milliseconds 10 \}")
	return arguments
end 'holderArguments'

function heldAnnounced(mutates holder StreamingSubprocess) returns bool
	var output = try holder.takeStdout() otherwise return false
	let announcement = try output.readLine() otherwise return false
	return match announcement 'announcement'
		line(text) gives text.trim() == holderAnnouncement
		ended gives false
	end 'announcement'
end 'heldAnnounced'

function endedCleanly(holder StreamingSubprocess) returns bool
	let status = try holder.wait(deadline: WaitDeadline.within(holderEndMs)) otherwise return false
	return status.isSuccess()
end 'endedCleanly'

function deleteOutcome(directory FilePath) returns String
	try Directory.delete(directory) otherwise (refusal) 'refused'
		return refusal.name
	end 'refused'
	return "deleted"
end 'deleteOutcome'

function answersOnly(unremoved FilePathArray, entry FilePath) returns bool
	var namesEntry = false
	for stuck in unremoved 'eachStuck'
		namesEntry = namesEntry or "{stuck.path}" == "{entry.path}"
	end 'eachStuck'
	return unremoved.count() == 1 and namesEntry
end 'answersOnly'

function main() returns ExitCode
	let base = (try Directory.currentPath() otherwise panic("no working directory")).join("test_remove_tree_waiting_cwd_3f9a")
	let held = base.join("held")
	let release = base.join("release")
	try Directory.createAll(held) otherwise 'couldNotCreate'
		return 1
	end 'couldNotCreate'
	try File.writeText(release, content: "x") otherwise return 2
	var holder = try StreamingSubprocess.spawn(Executable.name("powershell"), arguments: holderArguments(held, release: release)) otherwise return 3
	let announced = heldAnnounced(holder)
	let refusal = deleteOutcome(held)
	let onePass = Directory.removeTree(held)
	let started = Clock.nowMs()
	let unremoved = Directory.removeTree(base, waitForBusy: WaitDeadline.within(waitForBusyMs as WaitDeadlineMs))
	let tookMs = Clock.elapsedMs(started)
	holder.closeStdin()
	let ended = endedCleanly(holder)
	holder.release()
	let onePassReportedTheHeldDirectory = answersOnly(onePass, entry: held)
	let treeGone = unremoved.isEmpty() and not Directory.exists(base)
	let answeredInside = tookMs < waitForBusyMs / 2
	print("the holder announced its hold {announced}\n")
	print("the held directory refused its delete as {refusal}\n")
	print("the one-pass call reported only the held directory {onePassReportedTheHeldDirectory}\n")
	print("the waiting call removed the whole tree {treeGone}\n")
	print("it answered far inside its deadline {answeredInside}\n")
	print("the holder ended cleanly {ended}\n")
	if not (onePassReportedTheHeldDirectory and treeGone and answeredInside) 'disagreed'
		print("one pass left {onePass.count()}, the waiting call left {unremoved.count()} after {tookMs} ms, base stands {Directory.exists(base)}\n")
	end 'disagreed'
	if not Directory.removeTree(base).isEmpty() 'stillStuck'
		return 4
	end 'stillStuck'
	if Directory.exists(base) 'stillThere'
		return 5
	end 'stillThere'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
the holder announced its hold true
the held directory refused its delete as busy
the one-pass call reported only the held directory true
the waiting call removed the whole tree true
it answered far inside its deadline true
the holder ended cleanly true
```

<!-- test: remove-tree-waiting-for-busy-removes-the-entries-of-a-directory-a-process-ran-in -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux -->
A directory that is another process's working directory is busy to a delete even while it holds entries, and once the
process lets it go a delete finds it not empty: the waiting call then removes its entries and the directory, as it
removes a tree nothing holds. The child is the case above's, run in a held directory that holds a file, and it ends
only while the call waits, so the call is refused the held directory as busy before it finds it not empty.
```maxon
let waitForBusyMs = 60000

let holderEndMs = 30000 as WaitDeadlineMs

let holderAnnouncement = "holding"

function holderArguments(held FilePath, release FilePath) returns StringArray
	var arguments = StringArray.create(0)
	arguments.push("-NoProfile")
	arguments.push("-NonInteractive")
	arguments.push("-Command")
	arguments.push("$ErrorActionPreference = 'Stop'; [System.IO.Directory]::SetCurrentDirectory('{held.path}'); [Console]::Out.WriteLine('{holderAnnouncement}'); [Console]::Out.Flush(); while ([System.IO.File]::Exists('{release.path}')) \{ Start-Sleep -Milliseconds 10 \}")
	return arguments
end 'holderArguments'

function heldAnnounced(mutates holder StreamingSubprocess) returns bool
	var output = try holder.takeStdout() otherwise return false
	let announcement = try output.readLine() otherwise return false
	return match announcement 'announcement'
		line(text) gives text.trim() == holderAnnouncement
		ended gives false
	end 'announcement'
end 'heldAnnounced'

function endedCleanly(holder StreamingSubprocess) returns bool
	let status = try holder.wait(deadline: WaitDeadline.within(holderEndMs)) otherwise return false
	return status.isSuccess()
end 'endedCleanly'

function deleteOutcome(directory FilePath) returns String
	try Directory.delete(directory) otherwise (refusal) 'refused'
		return refusal.name
	end 'refused'
	return "deleted"
end 'deleteOutcome'

function main() returns ExitCode
	let base = (try Directory.currentPath() otherwise panic("no working directory")).join("test_remove_tree_waiting_filled_cwd_5c1e")
	let held = base.join("held")
	let inside = held.join("inside.txt")
	let release = base.join("release")
	try Directory.createAll(held) otherwise 'couldNotCreate'
		return 1
	end 'couldNotCreate'
	try File.writeText(inside, content: "x") otherwise return 2
	try File.writeText(release, content: "x") otherwise return 2
	var holder = try StreamingSubprocess.spawn(Executable.name("powershell"), arguments: holderArguments(held, release: release)) otherwise return 3
	let announced = heldAnnounced(holder)
	let refusal = deleteOutcome(held)
	let started = Clock.nowMs()
	let unremoved = Directory.removeTree(base, waitForBusy: WaitDeadline.within(waitForBusyMs as WaitDeadlineMs))
	let tookMs = Clock.elapsedMs(started)
	holder.closeStdin()
	let ended = endedCleanly(holder)
	holder.release()
	let treeGone = unremoved.isEmpty() and not Directory.exists(base)
	let answeredInside = tookMs < waitForBusyMs / 2
	print("the holder announced its hold {announced}\n")
	print("the held directory refused its delete as {refusal}\n")
	print("the waiting call removed the whole tree {treeGone}\n")
	print("it answered far inside its deadline {answeredInside}\n")
	print("the holder ended cleanly {ended}\n")
	if not (treeGone and answeredInside) 'disagreed'
		print("the waiting call left {unremoved.count()} after {tookMs} ms, base stands {Directory.exists(base)}, the file inside stands {File.exists(inside)}\n")
	end 'disagreed'
	if not Directory.removeTree(base).isEmpty() 'stillStuck'
		return 4
	end 'stillStuck'
	if Directory.exists(base) 'stillThere'
		return 5
	end 'stillThere'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
the holder announced its hold true
the held directory refused its delete as busy
the waiting call removed the whole tree true
it answered far inside its deadline true
the holder ended cleanly true
```

<!-- test: remove-tree-reports-a-dangling-link-it-cannot-remove -->
<!-- unsupported-targets: x64-windows -->
A symbolic link whose target is gone is an entry like any other: when the directory holding it denies the process
the right to remove entries, `removeTree` reports the link by its own path. It never reads the link as already gone
because nothing resolves through it. The case drops the directory's write permission, asks the host whether the
denial binds this process, then restores access and removes what it made. A denial that does not bind must be uid 0's, or
one the filesystem did not record: the mode read back is not the mode that `chmod` reported it had set.
```maxon
let accessToolTimeoutMs = 30000 as WaitDeadlineMs

function runAccessTool(tool String, arguments StringArray) returns bool
	let result = try MxSubprocess.run(Executable.name(tool.clone()), arguments: arguments, deadline: accessToolTimeoutMs) otherwise return false
	return result.succeeded()
end 'runAccessTool'

function plantLink(link FilePath, target FilePath) returns bool
	var arguments = StringArray.create(0)
	arguments.push("-s")
	arguments.push("{target.path}")
	arguments.push("{link.path}")
	return runAccessTool("ln", arguments: arguments)
end 'plantLink'

function setMode(mode String, directory FilePath) returns bool
	var arguments = StringArray.create(0)
	arguments.push(mode.clone())
	arguments.push("{directory.path}")
	return runAccessTool("chmod", arguments: arguments)
end 'setMode'

function hostRefusesWriting(directory FilePath) returns bool
	var arguments = StringArray.create(0)
	arguments.push("-w")
	arguments.push("{directory.path}")
	let result = try MxSubprocess.run(Executable.name("test"), arguments: arguments, deadline: accessToolTimeoutMs) otherwise panic("the host's access test did not run")
	if result.succeeded() 'writable'
		return false
	end 'writable'
	if not result.status.exitedWith(1) 'unanswered'
		panic("the host's access test answered {codeOfExit(result.status)}, neither writable nor refusing")
	end 'unanswered'
	return true
end 'hostRefusesWriting'

function isRoot() returns bool
	var arguments = StringArray.create(0)
	arguments.push("-u")
	let result = try MxSubprocess.run(Executable.name("id"), arguments: arguments, deadline: accessToolTimeoutMs) otherwise panic("the host's identity report did not run")
	return result.succeeded() and result.stdout.trim() == "0"
end 'isRoot'

let accessBits = 0o777

let deniedMode = 0o555

// chmod reported success, so a mode that reads back as another one was not recorded.
function filesystemDroppedDenial(directory FilePath) returns bool
	let mode = try File.mode(directory) otherwise panic("the denied directory's mode was not read")
	return match mode.permissions 'permissions'
		bits(value) gives (value and accessBits) != deniedMode
		notReported gives false
	end 'permissions'
end 'filesystemDroppedDenial'

function main() returns ExitCode
	let base = (try Directory.currentPath() otherwise panic("no working directory")).join("test_remove_tree_dangling_link_b41c")
	let held = base.join("held")
	let link = held.join("dangling")
	try Directory.createAll(held) otherwise 'couldNotCreate'
		return 1
	end 'couldNotCreate'
	if not plantLink(link, target: base.join("nothing-here")) 'couldNotLink'
		return 2
	end 'couldNotLink'
	if not setMode("555", directory: held) 'denied'
		return 3
	end 'denied'
	let hostRefuses = hostRefusesWriting(held)
	let denialExplained = hostRefuses or isRoot() or filesystemDroppedDenial(held)
	let unremoved = Directory.removeTree(base)
	var reportedTheLink = false
	for stuck in unremoved 'eachStuck'
		reportedTheLink = reportedTheLink or "{stuck.path}" == "{link.path}"
	end 'eachStuck'
	let expectedUnremoved = 1 if hostRefuses else 0
	let matches = unremoved.count() == expectedUnremoved and reportedTheLink == hostRefuses and Directory.exists(base) == hostRefuses
	print("removeTree reported what the host refused {matches}\n")
	print("a denial that did not bind is explained {denialExplained}\n")
	if not matches 'disagreed'
		print("the host refuses writing {hostRefuses}, unremoved {unremoved.count()}, link reported {reportedTheLink}\n")
	end 'disagreed'
	if Directory.exists(held) 'stillDenied'
		if not setMode("755", directory: held) 'restored'
			return 4
		end 'restored'
	end 'stillDenied'
	if not Directory.removeTree(base).isEmpty() 'stillStuck'
		return 5
	end 'stillStuck'
	if Directory.exists(base) 'stillThere'
		return 6
	end 'stillThere'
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
removeTree reported what the host refused true
a denial that did not bind is explained true
```

<!-- test: a-path-holding-a-nul-names-no-directory-not-its-prefix -->
A path holding a NUL names no directory on any lane — never the one named by the bytes before the NUL.
Creating one creates nothing, and listing one is refused even when the prefix is a directory that exists.
```maxon
function main() returns ExitCode
	let here = try FilePath.from(".") otherwise return 2
	let madePrefix = here.join("directory-nul-made")
	let listedPrefix = here.join("directory-nul-listed")
	var nulOutcome = "made"
	try Directory.createAll(here.join("directory-nul-made\0x")) otherwise 'refused'
		nulOutcome = "refused"
	end 'refused'
	print("create {nulOutcome}\n")
	print("prefix created {Directory.exists(madePrefix)}\n")
	try Directory.createAll(listedPrefix) otherwise 'setup'
		return 3
	end 'setup'
	if let entries = try Directory.list(here.join("directory-nul-listed\0x")) 'listed'
		print("list answered {entries.count()} entries\n")
	end 'listed' else (e) 'listRefused'
		print("list refused {e.name}\n")
	end 'listRefused'
	try Directory.delete(madePrefix) otherwise ignore
	try Directory.delete(listedPrefix) otherwise ignore
	return 0
end 'main'
```
```stdout
create refused
prefix created false
list refused notFound
```
```exitcode
0
```

### A path longer than the legacy Windows limit

Every `File` and `Directory` operation takes a path of any length. On Windows a relative path, and a path of 248 units or
more, is first resolved by the operating system; the runtime hands the OS the extended form (`\\?\`, and `\\?\UNC\` for a
network path) once the resolved path reaches 248 units, which is the longest a directory path may be before the OS refuses
it, so a valid layout never fails by length. Every spelling of an entry the OS resolves to the same place, `/`, `.`, `..`,
repeated and trailing separators included, names that entry at every length.

<!-- test: an-absolute-path-past-the-legacy-windows-limit-names-the-same-entries-as-a-short-one -->
```maxon
function main() returns ExitCode
	let rootName = "long-path-root"
	let root = (try Directory.currentPath() otherwise panic("no working directory")).join(rootName)
	var deep = (try Directory.currentPath() otherwise panic("no working directory")).join(rootName)
	for i in 0 upto 12 'segments'
		deep = deep.join("a-fairly-long-directory-segment-number-{i}")
	end 'segments'
	print("past the limit {deep.path.byteLength() > 260}\n")
	try Directory.createAll(deep) otherwise return 3
	print("exists {Directory.exists(deep)}\n")
	let file = deep.join("file.txt")
	try File.writeText(file, content: "hello") otherwise (e) 'noWrite'
		print("write refused {e.name}\n")
		return 4
	end 'noWrite'
	let text = try File.readText(file) otherwise return 5
	print("read {text}\n")
	print("file exists {File.exists(file)}\n")
	let detour = deep.join("detour")
	try Directory.createAll(detour) otherwise return 12
	let sep = FilePath.separator()
	let detoured = try FilePath.from("{deep.path}{sep}.{sep}detour{sep}..{sep}{sep}file.txt") otherwise return 6
	let again = try File.readText(detoured) otherwise return 7
	print("detoured read {again}\n")
	let listed = try Directory.list(deep) otherwise return 8
	print("listed {listed.count()}\n")
	let renamed = deep.join("renamed.txt")
	try File.rename(file, to: renamed) otherwise return 9
	let info = try File.info(renamed) otherwise return 10
	print("size {info.size}\n")
	print("old exists {File.exists(file)}\n")
	try File.delete(renamed) otherwise return 11
	print("unremoved {Directory.removeTree(root).count()}\n")
	print("root exists {Directory.exists(root)}\n")
	return 0
end 'main'
```
```stdout
past the limit true
exists true
read hello
file exists true
detoured read hello
listed 2
size 5
old exists false
unremoved 0
root exists false
```
```exitcode
0
```

<!-- test: a-relative-path-past-the-legacy-windows-limit-names-the-same-entries-as-a-short-one -->
A relative path names its entries against the working directory, so its length is the working directory's plus its own.
```maxon
function main() returns ExitCode
	let rootName = "long-relative-root"
	let root = try FilePath.from(rootName) otherwise return 2
	var deep = root.join("a-fairly-long-directory-segment-number-first")
	for i in 0 upto 11 'segments'
		deep = deep.join("a-fairly-long-directory-segment-number-{i}")
	end 'segments'
	print("past the limit {deep.path.byteLength() > 260}\n")
	try Directory.createAll(deep) otherwise return 3
	let file = deep.join("file.txt")
	try File.writeText(file, content: "hello") otherwise (e) 'noWrite'
		print("write refused {e.name}\n")
		return 4
	end 'noWrite'
	let text = try File.readText(file) otherwise return 5
	print("read {text}\n")
	print("file exists {File.exists(file)}\n")
	print("directory exists {Directory.exists(deep)}\n")
	let info = try File.info(file) otherwise return 6
	print("size {info.size}\n")
	try File.delete(file) otherwise return 7
	print("unremoved {Directory.removeTree(root).count()}\n")
	return 0
end 'main'
```
```stdout
past the limit true
read hello
file exists true
directory exists true
size 5
unremoved 0
```
```exitcode
0
```

<!-- test: a-path-spelled-with-slashes-repeated-separators-and-a-trailing-separator-names-the-same-entry-at-both-lengths -->
The same file and directory are spelled with a forward slash for one separator, with all of them, with a repeated
separator, with a `.` segment, through a `..` that cancels a sibling, and with a trailing separator, once below the
legacy limit and once past it. Each spelling names the entry its plain form names.
```maxon
let rootName = "long-spelling-root"

function layout(root FilePath, segments Count) returns FilePath
	var deep = root.clone()
	for i in 0 upto segments 'segments'
		deep = deep.join("a-fairly-long-directory-segment-number-{i}")
	end 'segments'
	return deep
end 'layout'

function spell(text String) returns FilePath
	return try FilePath.from(text) otherwise panic("a spelling this case builds is not a path")
end 'spell'

function readOrNone(path FilePath) returns String
	return try File.readText(path) otherwise "unread"
end 'readOrNone'

function listedCount(dir FilePath) returns Count
	let entries = try Directory.list(dir) otherwise return 0
	return entries.count()
end 'listedCount'

function probe(label String, dir FilePath) returns bool
	let sep = FilePath.separator()
	let text = "{dir.path}"
	let forward = text.replace(sep, with: "/")
	print("{label} past the limit {text.byteLength() > 260}\n")
	try Directory.createAll(dir) otherwise return false
	try Directory.createAll(dir.join("detour")) otherwise return false
	try File.writeText(dir.join("file.txt"), content: "hello") otherwise return false
	let mixed = spell("{text}/file.txt")
	let everySlash = spell("{forward}/file.txt")
	let doubled = spell("{text}{sep}{sep}file.txt")
	let dotted = spell("{text}{sep}.{sep}file.txt")
	let detoured = spell("{text}{sep}detour{sep}..{sep}file.txt")
	let closed = spell("{text}{sep}")
	print("{label} mixed {readOrNone(mixed)}\n")
	print("{label} every slash {readOrNone(everySlash)}\n")
	print("{label} doubled {readOrNone(doubled)}\n")
	print("{label} dotted {readOrNone(dotted)}\n")
	print("{label} detoured {readOrNone(detoured)}\n")
	print("{label} closed exists {Directory.exists(closed)}\n")
	print("{label} closed is a directory {Directory.isDirectory(closed)}\n")
	print("{label} closed lists {listedCount(closed)}\n")
	return true
end 'probe'

function main() returns ExitCode
	let root = (try Directory.currentPath() otherwise panic("no working directory")).join(rootName)
	if not probe("short", dir: layout(root, segments: 1)) 'short'
		return 4
	end 'short'
	if not probe("long", dir: layout(root, segments: 12)) 'long'
		return 5
	end 'long'
	print("unremoved {Directory.removeTree(root).count()}\n")
	return 0
end 'main'
```
```stdout
short past the limit false
short mixed hello
short every slash hello
short doubled hello
short dotted hello
short detoured hello
short closed exists true
short closed is a directory true
short closed lists 2
long past the limit true
long mixed hello
long every slash hello
long doubled hello
long dotted hello
long detoured hello
long closed exists true
long closed is a directory true
long closed lists 2
unremoved 0
```
```exitcode
0
```

<!-- test: a-segment-ending-in-a-dot-or-a-space-names-the-same-entry-at-both-lengths -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux -->
Windows drops the dots and spaces that end a name, so a file or directory spelled with them names the entry it
would without them, and the longer spelling must name it too. The POSIX lanes keep those characters in the name and
carry no such rule, hence the marker.
```maxon
let rootName = "long-dotted-root"

let leafName = "leaf-segment"

function layout(root FilePath, segments Count) returns FilePath
	var deep = root.clone()
	for i in 0 upto segments 'segments'
		deep = deep.join("a-fairly-long-directory-segment-number-{i}")
	end 'segments'
	return deep
end 'layout'

function spell(text String) returns FilePath
	return try FilePath.from(text) otherwise panic("a spelling this case builds is not a path")
end 'spell'

function readOrNone(path FilePath) returns String
	return try File.readText(path) otherwise "unread"
end 'readOrNone'

function probe(label String, parent FilePath) returns bool
	let sep = FilePath.separator()
	let dir = parent.join(leafName)
	let text = "{dir.path}"
	print("{label} past the limit {text.byteLength() > 260}\n")
	try Directory.createAll(dir) otherwise return false
	try File.writeText(dir.join("file.txt"), content: "hello") otherwise return false
	let dottedDirectory = spell("{text}.")
	let spacedDirectory = spell("{text} ")
	let dottedFile = spell("{text}{sep}file.txt.")
	let spacedFile = spell("{text}{sep}file.txt ")
	let dottedSegment = spell("{parent.path}{sep}{leafName}.{sep}file.txt")
	print("{label} directory with a trailing dot {Directory.exists(dottedDirectory)}\n")
	print("{label} directory with a trailing space {Directory.exists(spacedDirectory)}\n")
	print("{label} file with a trailing dot {readOrNone(dottedFile)}\n")
	print("{label} file with a trailing space {readOrNone(spacedFile)}\n")
	print("{label} segment with a trailing dot {readOrNone(dottedSegment)}\n")
	return true
end 'probe'

function main() returns ExitCode
	let root = (try Directory.currentPath() otherwise panic("no working directory")).join(rootName)
	if not probe("short", parent: layout(root, segments: 1)) 'short'
		return 4
	end 'short'
	if not probe("long", parent: layout(root, segments: 11)) 'long'
		return 5
	end 'long'
	print("unremoved {Directory.removeTree(root).count()}\n")
	return 0
end 'main'
```
```stdout
short past the limit false
short directory with a trailing dot true
short directory with a trailing space true
short file with a trailing dot hello
short file with a trailing space hello
short segment with a trailing dot hello
long past the limit true
long directory with a trailing dot true
long directory with a trailing space true
long file with a trailing dot hello
long file with a trailing space hello
long segment with a trailing dot hello
unremoved 0
```
```exitcode
0
```

<!-- test: a-drive-relative-and-a-rooted-path-name-the-same-entry-at-both-lengths -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux -->
`C:name` is relative to the working directory of drive `C`, and `\name` to the root of the working directory's drive.
Both spellings are Windows-only, so the POSIX lanes carry the marker. Each names the entry the working directory's
own absolute spelling names, once below the legacy limit and once past it.
```maxon
let rootName = "long-drive-relative-root"

function spell(text String) returns FilePath
	return try FilePath.from(text) otherwise panic("a spelling this case builds is not a path")
end 'spell'

function readOrNone(path FilePath) returns String
	return try File.readText(path) otherwise "unread"
end 'readOrNone'

function probe(label String, drive String, rooted String, segments Count) returns bool
	let sep = FilePath.separator()
	var relativeName = rootName
	for i in 0 upto segments 'segments'
		relativeName = "{relativeName}{sep}a-fairly-long-directory-segment-number-{i}"
	end 'segments'
	let relativeDirectory = spell(relativeName)
	let absoluteDirectory = (try Directory.currentPath() otherwise panic("no working directory")).joinPath(relativeDirectory)
	print("{label} past the limit {absoluteDirectory.path.byteLength() > 260}\n")
	try Directory.createAll(relativeDirectory) otherwise return false
	try File.writeText(relativeDirectory.join("file.txt"), content: "hello") otherwise return false
	let driveRelative = spell("{drive}:{relativeName}{sep}file.txt")
	let rootedFile = spell("{rooted}{sep}{relativeName}{sep}file.txt")
	print("{label} relative {readOrNone(relativeDirectory.join("file.txt"))}\n")
	print("{label} drive relative {readOrNone(driveRelative)}\n")
	print("{label} rooted {readOrNone(rootedFile)}\n")
	print("{label} absolute {readOrNone(absoluteDirectory.join("file.txt"))}\n")
	return true
end 'probe'

function main() returns ExitCode
	let parts = "{(try Directory.currentPath() otherwise panic("no working directory")).path}".split(":")
	if parts.count() != 2 'notDriveRooted'
		return 3
	end 'notDriveRooted'
	let drive = parts.get(0)
	let rooted = parts.get(1)
	if not probe("short", drive: drive, rooted: rooted, segments: 1) 'short'
		return 4
	end 'short'
	if not probe("long", drive: drive, rooted: rooted, segments: 12) 'long'
		return 5
	end 'long'
	print("unremoved {Directory.removeTree(spell(rootName)).count()}\n")
	return 0
end 'main'
```
```stdout
short past the limit false
short relative hello
short drive relative hello
short rooted hello
short absolute hello
long past the limit true
long relative hello
long drive relative hello
long rooted hello
long absolute hello
unremoved 0
```
```exitcode
0
```

<!-- test: a-path-of-each-length-around-the-extension-threshold-is-created-found-and-read-both-ways -->
The runtime changes the form it hands the OS at 248 units, and the buffer it resolves into holds 260 before it
grows, so the lengths around both are where an off-by-one would show. The case pads the working directory out to
226 units and then names a directory of 8 to 50 more, so every resolved length from 235 to 277 is made, found, and
read through its absolute and its relative spelling, whatever the working directory is.
```maxon
typealias Units = int(0 to 100000)

let PaddedUnits = 226

let FirstFinal = 8

let LastFinal = 50

function repeated(piece String, count Units) returns String
	var text = ""
	for _ in 0 upto count 'each'
		text = "{text}{piece}"
	end 'each'
	return text
end 'repeated'

function readOrNone(path FilePath) returns String
	return try File.readText(path) otherwise "unread"
end 'readOrNone'

function main() returns ExitCode
	let working = try Directory.currentPath() otherwise panic("no working directory")
	let workingUnits = try "{working.path}".byteLength() as Units otherwise panic("out of range")
	if workingUnits > PaddedUnits - 1 'tooDeep'
		return 3
	end 'tooDeep'
	let pad = repeated("p", count: PaddedUnits - 1 - workingUnits)
	let absoluteBase = working.join(pad)
	let relativeBase = try FilePath.from(pad) otherwise return 4
	var created = 0 as Units
	var found = 0 as Units
	var readAbsolute = 0 as Units
	var readRelative = 0 as Units
	var tried = 0 as Units
	for finalUnits in FirstFinal to LastFinal 'lengths'
		let name = repeated("f", count: finalUnits as Units)
		let absolute = absoluteBase.join(name)
		let relative = relativeBase.join(name)
		tried = tried + 1
		try Directory.createAll(absolute) otherwise 'refused'
			continue 'lengths'
		end 'refused'
		created = created + 1
		if Directory.exists(relative) and Directory.isDirectory(absolute) 'there'
			found = found + 1
		end 'there'
		try File.writeText(absolute.join("file.txt"), content: "hello") otherwise continue
		if readOrNone(absolute.join("file.txt")) == "hello" 'absoluteRead'
			readAbsolute = readAbsolute + 1
		end 'absoluteRead'
		if readOrNone(relative.join("file.txt")) == "hello" 'relativeRead'
			readRelative = readRelative + 1
		end 'relativeRead'
	end 'lengths'
	print("created {created} of {tried}\n")
	print("found {found} of {tried}\n")
	print("read through the absolute spelling {readAbsolute} of {tried}\n")
	print("read through the relative spelling {readRelative} of {tried}\n")
	print("unremoved {Directory.removeTree(absoluteBase).count()}\n")
	return 0
end 'main'
```
```stdout
created 43 of 43
found 43 of 43
read through the absolute spelling 43 of 43
read through the relative spelling 43 of 43
unremoved 0
```
```exitcode
0
```

### A backslash is a byte of a name on Linux and macOS

On Linux and macOS a file or a directory may hold `\` in its name, and every `Directory` and `File` operation keeps it:
`Directory.create` of `x\y/z` makes `x\y` and `z` inside it. On Windows `\` separates, as `/` does. The names are made at
run time, since a Windows checkout cannot hold such a file.

<!-- test: a-backslash-is-a-byte-of-a-name-on-linux-and-macos -->
```maxon
let baseName = "test_backslash_names_3f8a"

function expect(label String, got String, windows String, other String)
	#if os(Windows)
		let wanted = windows.clone()
	#else
		let wanted = other.clone()
	#endif
	if got == wanted 'same'
		print("{label}\n")
	end 'same' else 'differs'
		print("{label}: [{got}], not [{wanted}]\n")
	end 'differs'
end 'expect'

function listed(dir FilePath) returns String
	let entries = try Directory.list(dir) otherwise return "unlisted"
	var names = StringArray.create(0)
	for entry in entries 'eachEntry'
		names.push(entry.filename())
	end 'eachEntry'
	names.sort()
	return "[{names.joined(separator: " ")}]"
end 'listed'

function main() returns ExitCode
	let base = try FilePath.from(baseName) otherwise return 1
	_ = Directory.removeTree(base)
	try Directory.createAll(base) otherwise return 2
	let nested = try FilePath.from("{baseName}/x\\y/z") otherwise return 3
	var made = true
	try Directory.createAll(nested) otherwise 'refused'
		made = false
	end 'refused'
	expect("create", got: "{made}", windows: "true", other: "true")
	expect("list", got: listed(base), windows: "[x]", other: "[x\\y]")
	expect("list inside", got: listed(base.join("x\\y")), windows: "[z]", other: "[z]")
	#if os(Windows)
		try Directory.createAll(base.join("a")) otherwise return 4
	#endif
	let file = base.join("a\\b.txt")
	try File.writeText(file, content: "hello") otherwise return 5
	let content = try File.readText(file) otherwise "unread"
	expect("read", got: content, windows: "hello", other: "hello")
	let renamed = base.join("a\\c.txt")
	try File.rename(file, to: renamed) otherwise return 6
	expect("rename", got: "{listed(base)} {File.exists(file)} {File.exists(renamed)}", windows: "[a x] false true", other: "[a\\c.txt x\\y] false true")
	try File.delete(renamed) otherwise return 7
	try Directory.delete(nested) otherwise return 8
	try Directory.delete(base.join("x\\y")) otherwise return 9
	expect("delete", got: listed(base), windows: "[a x]", other: "[]")
	if not Directory.removeTree(base).isEmpty() then return 10
	return 0
end 'main'
```
```exitcode
0
```
```stdout
create
list
list inside
read
rename
delete
```

### A listed name that reads as a file URL is the entry's own name

`Directory.list` gives each entry the name the system gave it, as it is: an entry named `file:%41` is listed as
`file:%41`, not read as the file URL that `FilePath.from` decodes. Windows refuses `:` in a name.

<!-- test: a-listed-name-that-reads-as-a-file-url-is-the-entry-s-own-name -->
<!-- unsupported-targets: x64-windows -->
```maxon
function main() returns ExitCode
	let base = try FilePath.from("test_file_url_names_5c1e") otherwise return 1
	_ = Directory.removeTree(base)
	try Directory.createAll(base) otherwise return 2
	let entry = base.join("file:%41")
	try File.writeText(entry, content: "listed") otherwise return 3
	let entries = try Directory.list(base) otherwise return 4
	for listed in entries 'eachEntry'
		let content = try File.readText(listed) otherwise "unread"
		print("{listed.filename()} {listed == entry} {content}\n")
	end 'eachEntry'
	if not Directory.removeTree(base).isEmpty() then return 5
	return 0
end 'main'
```
```exitcode
0
```
```stdout
file:%41 true listed
```
