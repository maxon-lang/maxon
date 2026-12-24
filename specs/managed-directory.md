---
feature: managed-directory
status: experimental
keywords: [directory, managed, __ManagedDirectory, list, exists]
category: type-system
---

# __ManagedDirectory

## Documentation

### Overview

`__ManagedDirectory` is library-tier, like the `__ManagedMemory` values its argument and its answer are: only a source
file under `stdlib/` or `runtime/` may name the type or call its statics (E3185 anywhere else). It has one static,
`resolve`, which `FilePath.resolvedPhysically` is built on. The type holds no search handle: the operations on a
directory that a program uses are `Directory`'s, built in over the runtime's rows, and the cases below drive them.

`Directory.list(path)` answers the path of every entry of a directory, never `.` or `..`, and throws
`DirectoryListError`: `notFound` for a path nothing is at. `Directory.exists(path)` is true for an existing directory
and false for a path nothing is at and for a plain file. `Directory.currentPath()` is the working directory,
`Directory.createAll(path)` makes a directory and the parents it is missing, `Directory.createTemporary(pattern,
parent:)` makes a new directory in `parent` and throws `createFailed` where it cannot, and `Directory.delete(path)`
removes an EMPTY directory.

### Where the cases below put the directories they make

Three cases here CREATE a directory, each under a name of its own directly in the working directory, and each removes
its files and then the directory itself with `Directory.delete` before it returns, so a passing case leaves nothing
behind. The runner gives every run a fresh working directory, shared by all of its cases, which is what keeps a stray
directory out of the project root: the project-root resolver walks UP, so a directory left at the root is inside the
project every later build resolves.

## Tests

<!-- test: managed-directory.create-throws -->
A directory is not made under a parent that is not there: `createTemporary` throws `createFailed` and makes nothing.
```maxon
function main() returns ExitCode
	try Directory.createTemporary("child", parent: FilePath from "nonexistent_parent_xyz_88888") otherwise (refusal) 'refused'
		if refusal == TemporaryDirectoryError.createFailed 'asFailed'
			return 42
		end 'asFailed'
		return 2
	end 'refused'
	return 0
end 'main'
```
```exitcode
42
```

<!-- test: managed-directory.next-without-try -->
A throwing method called without `try` is refused at the call: `parent` of a path throws.
```maxon
function main() returns ExitCode
	let here = try Directory.currentPath() otherwise panic("no working directory")
	_ = here.parent()
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:4:11: throwing function requires try: 'parent'
```

<!-- test: managed-directory.search-and-list -->
A listing holds each entry of the directory once: two files make two entries.
```maxon
function main() returns ExitCode
	let dirPath = FilePath from "test_managed_dir_search"
	try Directory.createAll(dirPath) otherwise return 1
	let first = dirPath.join("file1.txt")
	let second = dirPath.join("file2.txt")
	try File.writeText(first, content: "a") otherwise return 5
	try File.writeText(second, content: "b") otherwise return 5
	let entries = try Directory.list(dirPath) otherwise return 3
	let fileCount = entries.count()
	try File.delete(first) otherwise return 4
	try File.delete(second) otherwise return 4
	try Directory.delete(dirPath) otherwise return 4
	if fileCount == 2 'checkCount'
		return 42
	end 'checkCount'
	print("unexpected count: {fileCount}")
	return 3
end 'main'
```
```exitcode
42
```

<!-- test: managed-directory.open-search-not-found-variant -->
Listing a path that does not exist is `notFound`, not the catch-all `listFailed`.
```maxon
function main() returns ExitCode
	var result = 0 as ExitCode
	try Directory.list(FilePath from "nonexistent_phaseB_search_xyz") otherwise (refusal) 'refused'
		if refusal == DirectoryListError.notFound 'asNotFound'
			result = 42
		end 'asNotFound'
	end 'refused'
	return result
end 'main'
```
```exitcode
42
```

<!-- test: managed-directory.next-does-not-skip-the-first-match -->
⭐ **The first match of a search is an entry.** A listing of the names ending in `.txt` holds both files of a
directory whose first match is a real file, not only the entries after it.
```maxon
function main() returns ExitCode
	let dirPath = FilePath from "test_md_first_match"
	try Directory.createAll(dirPath) otherwise return 1
	let alpha = dirPath.join("alpha.txt")
	let beta = dirPath.join("beta.txt")
	try File.writeText(alpha, content: "x") otherwise return 2
	try File.writeText(beta, content: "x") otherwise return 2
	let entries = try Directory.list(dirPath, endingIn: ".txt") otherwise return 3
	let count = entries.count()
	try File.delete(alpha) otherwise return 5
	try File.delete(beta) otherwise return 5
	try Directory.delete(dirPath) otherwise return 5
	if count == 2 'both'
		return 42
	end 'both'
	return 6
end 'main'
```
```exitcode
42
```

<!-- test: managed-directory.exists-discriminates-file-from-directory -->
`exists` asks whether the path is a DIRECTORY, so an existing plain file is `false`. The `not-exists` shape, a path
nothing is at, is not the only one that answers false.
```maxon
function main() returns ExitCode
	let path = FilePath from "test_md_plain_file.txt"
	try File.writeText(path, content: "x") otherwise return 1
	let isDir = Directory.exists(path)
	try File.delete(path) otherwise return 2
	if isDir 'aFileIsNotADirectory'
		return 3
	end 'aFileIsNotADirectory'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: managed-directory.dotfiles-are-entries-not-dot-pseudo-entries -->
⭐ **THE DOT FILTER IS THREE BYTES.** `.` is a dot and nothing, `..` is two dots and nothing, so a filter that tested
only the leading byte would hide **every dotfile in the directory** while still discarding the two pseudo-entries.
This lists a directory holding `.gitignore` (the second byte is not a dot), `..config` (the second byte is a dot, the
third is not the end) and a plain file, and requires all three back and neither pseudo-entry.
```maxon
function main() returns ExitCode
	let dirPath = FilePath from "test_md_dotfiles"
	try Directory.createAll(dirPath) otherwise return 1
	let hidden = dirPath.join(".gitignore")
	let doubled = dirPath.join("..config")
	let plain = dirPath.join("plain.txt")
	try File.writeText(hidden, content: "x") otherwise return 2
	try File.writeText(doubled, content: "x") otherwise return 2
	try File.writeText(plain, content: "x") otherwise return 2
	let entries = try Directory.list(dirPath) otherwise return 3
	var seen = 0 as Count
	var dots = 0 as Count
	for entry in entries 'each'
		let name = entry.filename()
		if name == ".gitignore" 'hiddenName'
			seen = try seen + 1 otherwise panic("out of range")
		end 'hiddenName'
		if name == "..config" 'doubleLeading'
			seen = try seen + 1 otherwise panic("out of range")
		end 'doubleLeading'
		if name == "plain.txt" 'ordinary'
			seen = try seen + 1 otherwise panic("out of range")
		end 'ordinary'
		if name == "." or name == ".." 'pseudo'
			dots = try dots + 1 otherwise panic("out of range")
		end 'pseudo'
	end 'each'
	try File.delete(hidden) otherwise return 5
	try File.delete(doubled) otherwise return 5
	try File.delete(plain) otherwise return 5
	try Directory.delete(dirPath) otherwise return 5
	if dots != 0 'pseudoEntryLeaked'
		return 6
	end 'pseudoEntryLeaked'
	if seen == 3 'allThree'
		return 42
	end 'allThree'
	return 7
end 'main'
```
```exitcode
42
```

<!-- test: managed-directory.error-direct-construction -->
A program outside the library tiers cannot name the type at all, so the construction is refused at the name.
```maxon
function main() returns ExitCode
	let d = __ManagedDirectory{_block: 0}
	return 0
end 'main'
```
```maxoncstderr
error E3185: specs/managed-directory/managed-directory.error-direct-construction.maxon:3:10: '__ManagedDirectory' named outside the library tiers: the raw OS directory type is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use 'Directory' or 'FilePath'
```

<!-- test: managed-directory.error-direct-construction-in-the-library-tier -->
<!-- tier: stdlib -->
Library code may name the type, and still cannot build one from a literal: a search comes only from
`openSearch`.
```maxon
function main() returns ExitCode
	let d = __ManagedDirectory{_block: 0}
	return 0
end 'main'
```
```maxoncstderr
error E3072: <fragment>:3:29: '__ManagedDirectory' is a compiler builtin type and cannot be constructed directly
```

<!-- test: managed-directory.error-enum-name-is-reserved -->

⚠ **SEEDED IS NOT RESERVED.**
`__ManagedDirectoryError` is seeded into the enum registry unconditionally, and
a user declaration that could DISPLACE the seed would capture the runtime's
ordinals and reroute every handler arm with no diagnostic anywhere. The `__`
prefix is what makes that impossible here, and this is the case that says so.

```maxon
enum __ManagedDirectoryError implements Error
	somethingElse
end '__ManagedDirectoryError'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2051: <fragment>:2:6: identifier '__ManagedDirectoryError' is reserved: declarations starting with '__' are reserved for compiler internals
```
