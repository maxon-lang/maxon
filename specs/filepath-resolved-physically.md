---
feature: filepath-resolved-physically
status: experimental
keywords: [filepath, path, symlink, realpath, physical, canonical]
category: stdlib
---

# FilePath.resolvedPhysically

## Documentation

`resolvedPhysically()` asks the filesystem for the path's one physical spelling: every symbolic link along it is
followed, every `..` is taken against the directory the walk has reached (so after a link it climbs out of the
link's target, not out of the link's name), and a relative path is taken against the working directory. Two
spellings of one file answer the same path, which is what makes the result a key where `normalize()` — lexical,
and blind to links — is not. The file need not be readable, and a FIFO is named without waiting for its other end.

The path has to exist. A path that names nothing throws `PathResolveError.notFound`; one the process may not
look up throws `accessDenied`; any other refusal (a link loop, a name too long for the host) is `failed`. On Linux
the path is walked name by name, so no `/proc` is needed, and at most 255 links are followed.

## Tests

<!-- test: filepath-resolved-physically-follows-links-and-dotdot -->
<!-- unsupported-targets: x64-windows -->
A link, a link whose target runs through another link, and a `..` taken after a link all resolve to the one
physical file. The directory holding the case is resolved first, so a working directory that is itself reached
through a link does not matter.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	let base = (FilePath from "resolved-physically-links").resolve(try Directory.currentPath() otherwise panic("no working directory"))
	let inner = base.join("real").join("inner")
	try Directory.createAll(inner) otherwise 'noDirectory'
		return 1
	end 'noDirectory'
	try File.writeText(inner.join("f.txt"), content: "x") otherwise return 2
	let shell = try FilePath.from("/bin/sh") otherwise return 3
	let script = "cd '{base.path}' && rm -f link nested && ln -s real link && ln -s link/inner nested"
	let made = try MxSubprocess.run(Executable.path(shell.clone()), arguments: ["-c", script], deadline: childRunDeadlineMs) otherwise return 4
	if not made.succeeded() 'noLinks'
		return 5
	end 'noLinks'
	let root = try base.resolvedPhysically() otherwise return 6
	let file = root.join("real").join("inner").join("f.txt")
	let viaLink = try base.join("link").join("inner").join("f.txt").resolvedPhysically() otherwise return 7
	let viaNested = try base.join("nested").join("f.txt").resolvedPhysically() otherwise return 8
	let viaDotDot = try base.join("nested").join("..").join("inner").join("f.txt").resolvedPhysically() otherwise return 9
	let aLinkItself = try base.join("link").resolvedPhysically() otherwise return 10
	print("{viaLink.equals(file)}\n")
	print("{viaNested.equals(file)}\n")
	print("{viaDotDot.equals(file)}\n")
	print("{aLinkItself.equals(root.join("real"))}\n")
	let cleaned = try MxSubprocess.run(Executable.path(shell), arguments: ["-c", "rm -rf '{base.path}'"], deadline: childRunDeadlineMs) otherwise return 11
	if not cleaned.succeeded() 'notCleaned'
		return 12
	end 'notCleaned'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true
true
true
true
```

<!-- test: filepath-resolved-physically-follows-a-junction -->
<!-- unsupported-targets: arm64-macos, arm64-linux, x64-linux -->
A Windows directory junction, and a file reached through one, resolve to the one physical file, spelled with
a drive letter and no `\\?\` prefix. The junction is made with `mklink /J`, which needs no elevation.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	let base = (FilePath from "resolved-physically-junction").resolve(try Directory.currentPath() otherwise panic("no working directory"))
	let inner = base.join("real").join("inner")
	try Directory.createAll(inner) otherwise 'noDirectory'
		return 1
	end 'noDirectory'
	try File.writeText(inner.join("f.txt"), content: "x") otherwise return 2
	let link = base.join("link")
	if Directory.exists(link) 'stale'
		try Link.delete(link) otherwise return 3
	end 'stale'
	let made = try MxSubprocess.run(Executable.name("cmd"), arguments: ["/c", "mklink", "/J", "{link.path}", "{base.join("real").path}"], deadline: childRunDeadlineMs) otherwise (e) 'notRun'
		print("mklink was not run: {e.displayReason()}\n")
		return 4
	end 'notRun'
	if not made.succeeded() 'noJunction'
		print("mklink exit {codeOfExit(made.status)}: {made.stdout}{made.stderr}\n")
		return 5
	end 'noJunction'
	let root = try base.resolvedPhysically() otherwise return 6
	let file = root.join("real").join("inner").join("f.txt")
	let viaJunction = try base.join("link").join("inner").join("f.txt").resolvedPhysically() otherwise return 7
	let theJunction = try base.join("link").resolvedPhysically() otherwise return 8
	print("{viaJunction.equals(file)}\n")
	print("{theJunction.equals(root.join("real"))}\n")
	print("{file.isAbsolute()}\n")
	print("{file.path.contains("?")}\n")
	try Link.delete(link) otherwise return 9
	try File.delete(inner.join("f.txt")) otherwise return 10
	try Directory.delete(inner) otherwise return 11
	try Directory.delete(base.join("real")) otherwise return 12
	try Directory.delete(base) otherwise return 13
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
true
true
true
false
```

<!-- test: filepath-resolved-physically-keeps-the-callers-registers -->
Values the caller holds across several `resolvedPhysically` calls are still intact after them: on Windows the open that
begins a resolve passes stack arguments, and the frame has to reserve room for them.
```maxon
function main() returns ExitCode
	let base = (try Directory.currentPath() otherwise panic("no working directory")).join("resolved-physically-registers")
	let inner = base.join("inner")
	try Directory.createAll(inner) otherwise 'noDirectory'
		return 1
	end 'noDirectory'
	let root = try base.resolvedPhysically() otherwise return 2
	let file = root.join("inner")
	let viaFirst = try base.join("inner").resolvedPhysically() otherwise return 3
	let viaSecond = try base.join("inner").resolvedPhysically() otherwise return 4
	print("{viaFirst.equals(file)}\n")
	print("{viaSecond.equals(root.join("inner"))}\n")
	try Directory.delete(inner) otherwise return 5
	try Directory.delete(base) otherwise return 6
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true
true
```

<!-- test: filepath-resolved-physically-throws-for-a-missing-path -->
A path that names nothing throws `notFound`, whether its last component or an earlier one is missing.
```maxon
function main() returns ExitCode
	let here = try Directory.currentPath() otherwise panic("no working directory")
	let missing = here.join("resolved-physically-no-such-entry")
	let beneath = missing.join("deeper")
	try missing.resolvedPhysically() otherwise (e) 'refused'
		print("{e.name}\n")
	end 'refused'
	try beneath.resolvedPhysically() otherwise (e) 'beneathRefused'
		print("{e.name}\n")
	end 'beneathRefused'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
notFound
notFound
```

<!-- test: filepath-resolved-physically-throws-not-found-below-a-regular-file -->
A path that runs through a regular file, as if it were a directory, names nothing: `notFound`, the same as a
missing name, so a walk that ascends on `notFound` alone treats both as absence.
```maxon
function main() returns ExitCode
	let file = (try Directory.currentPath() otherwise panic("no working directory")).join("resolved-physically-a-regular-file.txt")
	try File.writeText(file, content: "x") otherwise return 1
	try file.join("beneath").resolvedPhysically() otherwise (e) 'refused'
		print("{e.name}\n")
	end 'refused'
	try File.delete(file) otherwise return 2
	return 0
end 'main'
```
```exitcode
0
```
```stdout
notFound
```

<!-- test: filepath-resolved-physically-answers-an-absolute-fixed-point -->
A relative path is resolved against the working directory, the answer is absolute, and resolving an answer
again changes nothing.
```maxon
function main() returns ExitCode
	let here = try (FilePath from ".").resolvedPhysically() otherwise return 1
	let again = try here.resolvedPhysically() otherwise return 2
	print("{here.isAbsolute()}\n")
	print("{here.equals(again)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true
true
```

<!-- test: resolved-physically-of-a-removed-working-directory-is-not-found -->
<!-- unsupported-targets: x64-windows, wasm32-wasi -->
A relative path taken against a working directory that has been removed names nothing: `notFound`. The program runs
itself as a child whose working directory is a fresh temporary directory, and the child removes that directory before
it resolves `.`.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	let args = CommandLine.args()
	if args.count() == 2 'child'
		let removed = try FilePath.from(args.get(1)) otherwise return 10
		try Directory.delete(removed) otherwise return 11
		try (FilePath from ".").resolvedPhysically() otherwise (e) 'refused'
			print("{e.name}\n")
			return 0
		end 'refused'
		return 12
	end 'child'
	let me = try Process.executablePath() otherwise return 2
	let scratch = try Directory.createTemporary("resolved-physically-removed") otherwise return 3
	let child = try MxSubprocess.run(Executable.path(me), arguments: [scratch.path.clone()], deadline: childRunDeadlineMs, workingDirectory: WorkingDirectory.at(scratch)) otherwise return 4
	print(child.stdout)
	if not child.succeeded() 'childFailed'
		print("the child ended with {codeOfExit(child.status)}: {child.stderr}\n")
		return 5
	end 'childFailed'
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
notFound
```

<!-- test: resolved-physically-follows-absolute-and-climbing-link-targets -->
<!-- unsupported-targets: x64-windows, wasm32-wasi -->
A link whose target is absolute starts again at the root, and one whose target begins with `..` climbs from the
directory that holds the link. A `..` above the root stays at the root, and a `..` after a regular file names nothing.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	let scratch = try Directory.createTemporary("resolved-physically-targets") otherwise return 1
	let root = try scratch.resolvedPhysically() otherwise return 2
	let inner = root.join("real").join("inner")
	try Directory.createAll(inner) otherwise return 3
	try Directory.createAll(root.join("sub")) otherwise return 4
	let file = inner.join("f.txt")
	try File.writeText(file, content: "x") otherwise return 5
	let shell = try FilePath.from("/bin/sh") otherwise return 6
	let script = "cd '{root.path}' && ln -s '{root.path}/real' absolute && ln -s ../real/inner sub/climbing"
	let made = try MxSubprocess.run(Executable.path(shell.clone()), arguments: ["-c", script], deadline: childRunDeadlineMs) otherwise return 7
	if not made.succeeded() then return 8
	let viaAbsolute = try root.join("absolute").join("inner").join("f.txt").resolvedPhysically() otherwise return 9
	let viaClimbing = try root.join("sub").join("climbing").join("f.txt").resolvedPhysically() otherwise return 10
	let aboveTheRoot = try (FilePath from "/..").resolvedPhysically() otherwise return 11
	print("{viaAbsolute.equals(file)}\n")
	print("{viaClimbing.equals(file)}\n")
	print("{aboveTheRoot.path}\n")
	try file.join("..").resolvedPhysically() otherwise (e) 'refused'
		print("{e.name}\n")
	end 'refused'
	let cleaned = try MxSubprocess.run(Executable.path(shell), arguments: ["-c", "rm -rf '{root.path}'"], deadline: childRunDeadlineMs) otherwise return 12
	if not cleaned.succeeded() then return 13
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true
true
/
notFound
```

<!-- test: resolved-physically-names-a-fifo-and-a-file-that-may-not-be-read -->
<!-- unsupported-targets: x64-windows, wasm32-wasi -->
A resolve asks for a name alone: a file that its owner may not read is named, and so is a FIFO that nobody writes, at once.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	let scratch = try Directory.createTemporary("resolved-physically-named") otherwise return 1
	let root = try scratch.resolvedPhysically() otherwise return 2
	let shell = try FilePath.from("/bin/sh") otherwise return 3
	let made = try MxSubprocess.run(Executable.path(shell.clone()), arguments: ["-c", "cd '{root.path}' && mkfifo pipe && : > locked && chmod 000 locked"], deadline: childRunDeadlineMs) otherwise return 4
	if not made.succeeded() then return 5
	let pipe = try root.join("pipe").resolvedPhysically() otherwise return 6
	let locked = try root.join("locked").resolvedPhysically() otherwise return 7
	print("{pipe.equals(root.join("pipe"))}\n")
	print("{locked.equals(root.join("locked"))}\n")
	let cleaned = try MxSubprocess.run(Executable.path(shell), arguments: ["-c", "rm -rf '{root.path}'"], deadline: childRunDeadlineMs) otherwise return 8
	if not cleaned.succeeded() then return 9
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true
true
```

<!-- test: resolved-physically-refuses-a-loop-of-links -->
<!-- unsupported-targets: x64-windows, wasm32-wasi -->
Two links that name each other are followed until the bound on links is met: `failed`.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	let scratch = try Directory.createTemporary("resolved-physically-loop") otherwise return 1
	let shell = try FilePath.from("/bin/sh") otherwise return 2
	let made = try MxSubprocess.run(Executable.path(shell.clone()), arguments: ["-c", "cd '{scratch.path}' && ln -s b a && ln -s a b"], deadline: childRunDeadlineMs) otherwise return 3
	if not made.succeeded() then return 4
	try scratch.join("a").resolvedPhysically() otherwise (e) 'refused'
		print("{e.name}\n")
	end 'refused'
	let cleaned = try MxSubprocess.run(Executable.path(shell), arguments: ["-c", "rm -rf '{scratch.path}'"], deadline: childRunDeadlineMs) otherwise return 5
	if not cleaned.succeeded() then return 6
	return 0
end 'main'
```
```exitcode
0
```
```stdout
failed
```

<!-- test: resolved-physically-follows-255-links-and-no-more -->
<!-- unsupported-targets: x64-windows, arm64-macos, wasm32-wasi -->
Linux walks the path itself and follows 255 links, past the 40 that its kernel follows in one lookup: a chain of 255
links resolves, and one of 256 is `failed`.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	let scratch = try Directory.createTemporary("resolved-physically-chain") otherwise return 1
	let root = try scratch.resolvedPhysically() otherwise return 2
	let shell = try FilePath.from("/bin/sh") otherwise return 3
	let script = "cd '{root.path}' && echo x > 0 && i=0 && while [ $i -lt 256 ]; do ln -s $i $((i+1)) || exit 1; i=$((i+1)); done"
	let made = try MxSubprocess.run(Executable.path(shell.clone()), arguments: ["-c", script], deadline: childRunDeadlineMs) otherwise return 4
	if not made.succeeded() then return 5
	let followed = try root.join("255").resolvedPhysically() otherwise return 6
	print("{followed.equals(root.join("0"))}\n")
	try root.join("256").resolvedPhysically() otherwise (e) 'refused'
		print("{e.name}\n")
	end 'refused'
	let cleaned = try MxSubprocess.run(Executable.path(shell), arguments: ["-c", "rm -rf '{root.path}'"], deadline: childRunDeadlineMs) otherwise return 7
	if not cleaned.succeeded() then return 8
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true
failed
```
