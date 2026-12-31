---
feature: hard-links
status: experimental
keywords: [file, link, identity]
category: stdlib
---

# Hard links and file identity

## Documentation

`File.createHardLink(path, existing: file)` gives an existing file a second name on the same
volume. It follows symbolic links at `existing` and leaves an occupied `path` alone.
`File.isSameFile(first, second: second)` follows both paths and compares their identities
while both are open. A missing path throws `FileAccessError.notFound`.

## Tests

<!-- test: a-hard-link-is-the-same-file-and-outlives-the-first-name -->
<!-- unsupported-targets: wasm32-wasi -->
Reusing a name for a new file with the same bytes gives that name a distinct identity.
```maxon
function main() returns ExitCode
	let base = try Directory.createTemporary("hard-link-*") otherwise return 1
	let first = base.join("first")
	let other = base.join("another name")
	try File.writeText(first, content: "original") otherwise return 2
	try File.createHardLink(other, existing: first) otherwise (e) 'refused'
		panic("creating the second name: {e.name}")
	end 'refused'
	let same = try File.isSameFile(first, second: other) otherwise return 3
	if not same or Link.exists(other) then return 4
	try File.writeText(other, content: "changed") otherwise return 5
	let throughFirst = try File.readText(first) otherwise return 6
	try File.delete(first) otherwise return 7
	if File.exists(first) then return 8
	let retained = try File.readText(other) otherwise return 9
	try File.writeText(first, content: retained.clone()) otherwise return 10
	let reused = try File.isSameFile(other, second: first) otherwise return 11
	print("through first: {throughFirst}, retained: {retained}, same after reuse: {reused}\n")
	try File.delete(other) otherwise return 12
	if not File.exists(first) or File.exists(other) then return 13
	if not Directory.removeTree(base).isEmpty() then return 14
	return 0
end 'main'
```
```stdout
through first: changed, retained: changed, same after reuse: false
```
```exitcode
0
```

<!-- test: a-hard-link-of-a-symbolic-link-is-of-its-file-on-every-system -->
<!-- unsupported-targets: wasm32-wasi -->
The new name still reads the file after both the symbolic link and its target name are removed.
```maxon
// native-only: outsideMachine on windows
function main() returns ExitCode
	let base = try Directory.createTemporary("follow-source-*") otherwise return 1
	let source = base.join("source")
	let link = base.join("link")
	let alias = base.join("alias")
	try File.writeText(source, content: "kept") otherwise return 2
	try Link.create(link, target: "source") otherwise (e) 'refused'
		#if os(Windows)
			if e == LinkCreateError.notPermitted then return 0 if Directory.removeTree(base).isEmpty() else 3
		#endif
		panic("creating the symbolic link: {e.name}")
	end 'refused'
	try File.createHardLink(alias, existing: link) otherwise (e) 'failed'
		panic("following the symbolic link: {e.name}")
	end 'failed'
	let mode = try File.linkMode(alias) otherwise return 4
	if mode.kind != FileKind.regular or Link.exists(alias) then return 5
	let same = try File.isSameFile(source, second: alias) otherwise return 6
	if not same then return 7
	try Link.delete(link) otherwise return 8
	try File.delete(source) otherwise return 9
	let kept = try File.readText(alias) otherwise return 10
	if kept != "kept" then return 11
	if not Directory.removeTree(base).isEmpty() then return 12
	return 0
end 'main'
```
```stdout
```
```exitcode
0
```

<!-- test: a-hard-link-refuses-a-directory-a-taken-name-and-another-volume -->
<!-- unsupported-targets: wasm32-wasi -->
The virtual machines supply the separate volumes. The error for that refusal has the same
general failure as a directory source.
```maxon
function refused(path FilePath, existing FilePath)
	try File.createHardLink(path, existing: existing) otherwise (e) 'refusal'
		print("{e.name}, {e.failure().name}\n")
		return
	end 'refusal'
	panic("created a hard link from {existing.path} to {path.path}")
end 'refused'

function main() returns ExitCode
	let base = try Directory.createTemporary("refuse-hard-link-*") otherwise return 1
	let source = base.join("source")
	let taken = base.join("taken")
	let vacant = base.join("vacant")
	try File.writeText(source, content: "source") otherwise return 2
	try File.writeText(taken, content: "untouched") otherwise return 3
	refused(vacant, existing: base)
	refused(taken, existing: source)
	refused(vacant, existing: base.join("missing"))
	refused(source, existing: source)
	if File.exists(vacant) then return 4
	let kept = try File.readText(taken) otherwise return 5
	if kept != "untouched" then return 6
	if FileHardLinkError.otherVolume.failure() != FileFailure.failed then return 7
	if not Directory.removeTree(base).isEmpty() then return 8
	return 0
end 'main'
```
```stdout
isDirectory, failed
alreadyExists, alreadyExists
notFound, notFound
alreadyExists, alreadyExists
```
```exitcode
0
```

<!-- test: is-same-file-through-a-link -->
<!-- unsupported-targets: wasm32-wasi -->
Each operand follows its own link. Even identical spellings require a successful lookup.
```maxon
// native-only: outsideMachine on windows
function expectMissing(first FilePath, second FilePath)
	let same = try File.isSameFile(first, second: second) otherwise (e) 'missing'
		if e != FileAccessError.notFound then panic("missing path: {e.name}")
		return
	end 'missing'
	panic("comparison with a missing path gave {same}")
end 'expectMissing'

function main() returns ExitCode
	let base = try Directory.createTemporary("same-file-*") otherwise return 1
	let file = base.join("file")
	let left = base.join("left")
	let right = base.join("right")
	let directory = try File.isSameFile(base, second: base) otherwise return 2
	if not directory then return 3
	expectMissing(file, second: file)
	try File.writeText(file, content: "there") otherwise return 4
	expectMissing(left, second: file)
	expectMissing(file, second: right)
	try Link.create(left, target: "file") otherwise (e) 'refused'
		#if os(Windows)
			if e == LinkCreateError.notPermitted then return 0 if Directory.removeTree(base).isEmpty() else 5
		#endif
		panic("creating the first link: {e.name}")
	end 'refused'
	try Link.create(right, target: "file") otherwise return 6
	let same = try File.isSameFile(left, second: right) otherwise return 7
	if not same then return 8
	try File.delete(file) otherwise return 9
	expectMissing(left, second: right)
	try Link.delete(left) otherwise return 10
	try Link.delete(right) otherwise return 11
	if not Directory.removeTree(base).isEmpty() then return 12
	return 0
end 'main'
```
```stdout
```
```exitcode
0
```
