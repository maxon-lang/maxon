---
feature: filepath
status: experimental
keywords: [filepath, path, filesystem, file, directory]
category: stdlib
---

# FilePath Type

## Documentation

`FilePath` is a type-safe wrapper around `String` for filesystem paths. It provides platform-aware path manipulation with methods for joining, extracting components, and querying path properties.

### Construction

Create a `FilePath` from a string literal or via `FilePath.from()`:

```maxon
function main() returns ExitCode
	let p = FilePath from "C:\\Users\\test.txt"
	print("{p.path}\n")
	let q = try FilePath.from("hello.maxon") otherwise panic("bad path")
	print("{q.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
C:\Users\test.txt
hello.maxon
```

### Path Components

Extract filename, extension, stem, and parent directory:

```maxon
function main() returns ExitCode
	let p = FilePath from "C:\\Users\\docs\\readme.md"
	print("{p.filename()}\n")
	print("{p.fileExtension()}\n")
	print("{p.stem()}\n")
	let parent = try p.parent() otherwise panic("no parent")
	print("{parent.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
readme.md
.md
readme
C:\Users\docs
```

### Joining Paths

Use `join()` to append components with the platform separator:

```maxon
function main() returns ExitCode
	let base = FilePath from "C:\\Users"
	let full = base.join("docs").join("readme.md")
	print("{full.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
C:\Users\docs\readme.md
```

### Normalizing Paths

`normalize()` folds a path lexically, without asking the filesystem: `.` components are removed, each `..`
cancels the component before it, repeated separators collapse and a trailing separator is dropped. A `..`
that would climb above an absolute path's root is dropped; one at the front of a relative path is kept. A
relative path that folds away entirely is `.`, and the empty path stays empty.

## Tests

<!-- test: filepath-from-string -->
```maxon
function main() returns ExitCode
	let p = FilePath from "C:\\test.txt"
	print("{p.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
C:\test.txt
```

<!-- test: filepath-from-method -->
```maxon
function main() returns ExitCode
	let p = try FilePath.from("hello.maxon") otherwise panic("bad path")
	print("{p.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
hello.maxon
```

<!-- test: filepath-filename -->
```maxon
function main() returns ExitCode
	let p = FilePath from "C:\\Users\\test.txt"
	#if os(Windows)
		let name = "test.txt"
	#else
		let name = "C:\\Users\\test.txt"
	#endif
	print("{p.filename() == name}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true
```

<!-- test: filepath-filename-fwd -->
```maxon
function main() returns ExitCode
	let p = FilePath from "C:/Users/test.txt"
	print("{p.filename()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
test.txt
```

<!-- test: filepath-extension -->
```maxon
function main() returns ExitCode
	let p = FilePath from "file.txt"
	print("{p.fileExtension()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
.txt
```

<!-- test: filepath-extension-none -->
```maxon
function main() returns ExitCode
	let p = FilePath from "file"
	print("'{p.fileExtension()}'\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
''
```

<!-- test: filepath-extension-maxon -->
```maxon
function main() returns ExitCode
	let p = FilePath from "Compiler.maxon"
	print("{p.fileExtension()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
.maxon
```

<!-- test: filepath-stem -->
```maxon
function main() returns ExitCode
	let p = FilePath from "file.txt"
	print("{p.stem()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
file
```

<!-- test: filepath-hidden-file -->
```maxon
function main() returns ExitCode
	let p = FilePath from ".gitignore"
	print("ext:'{p.fileExtension()}'\n")
	print("stem:'{p.stem()}'\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
ext:''
stem:'.gitignore'
```

<!-- test: filepath-parent -->
```maxon
function main() returns ExitCode
	let p = FilePath from "C:\\Users\\test.txt"
	if let parent = try p.parent() 'hasParent'
		print("{parent.path}\n")
	end 'hasParent' else 'noParent'
		print("caught noParent\n")
	end 'noParent'
	return 0
end 'main'
```
```exitcode
0
```
```Stdout:x64-windows
C:\Users
```
```stdout
caught noParent
```

<!-- test: filepath-parent-fwd -->
```maxon
function main() returns ExitCode
	let p = FilePath from "C:/Users/test.txt"
	let parent = try p.parent() otherwise panic("no parent")
	print("{parent.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```Stdout:x64-windows
C:\Users
```
```stdout
C:/Users
```

<!-- test: filepath-parent-none -->
```maxon
function main() returns ExitCode
	let p = FilePath from "file.txt"
	try p.parent() otherwise 'noParent'
		print("caught noParent\n")
		return 0
	end 'noParent'
	return 1
end 'main'
```
```exitcode
0
```
```stdout
caught noParent
```

<!-- test: filepath-parent-under-root -->
```maxon
function main() returns ExitCode
	let p = FilePath from "/foo"
	let parent = try p.parent() otherwise panic("no parent")
	print("{parent.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```Stdout:x64-windows
\
```
```stdout
/
```

<!-- test: filepath-parent-of-root-throws -->
```maxon
function main() returns ExitCode
	let p = FilePath from "/"
	try p.parent() otherwise 'noParent'
		print("caught noParent\n")
		return 0
	end 'noParent'
	return 1
end 'main'
```
```exitcode
0
```
```stdout
caught noParent
```

<!-- test: filepath-parent-under-drive-root -->
```maxon
function main() returns ExitCode
	let p = FilePath from "C:\\foo"
	if let parent = try p.parent() 'hasParent'
		print("{parent.path}\n")
	end 'hasParent' else 'noParent'
		print("caught noParent\n")
	end 'noParent'
	return 0
end 'main'
```
```exitcode
0
```
```Stdout:x64-windows
C:\
```
```stdout
caught noParent
```

<!-- test: filepath-parent-of-drive-root-throws -->
```maxon
function main() returns ExitCode
	let p = FilePath from "C:\\"
	if let parent = try p.parent() 'hasParent'
		print("{parent.path}\n")
	end 'hasParent' else 'noParent'
		print("caught noParent\n")
	end 'noParent'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
caught noParent
```

<!-- test: filepath-parent-under-unc-root -->
```maxon
function main() returns ExitCode
	let p = FilePath from "\\\\server\\share\\foo"
	if let parent = try p.parent() 'hasParent'
		print("{parent.path}\n")
	end 'hasParent' else 'noParent'
		print("caught noParent\n")
	end 'noParent'
	return 0
end 'main'
```
```exitcode
0
```
```Stdout:x64-windows
\\server\share\
```
```stdout
caught noParent
```

<!-- test: filepath-parent-drive-relative-throws -->
```maxon
function main() returns ExitCode
	let p = FilePath from "C:foo"
	try p.parent() otherwise 'noParent'
		print("caught noParent\n")
		return 0
	end 'noParent'
	return 1
end 'main'
```
```exitcode
0
```
```stdout
caught noParent
```

<!-- test: filepath-parent-walk-up-terminates -->
```maxon
function main() returns ExitCode
	var level = FilePath from "/a/b/c"
	var steps = 0 as Count
	while steps < 10 'upwards'
		let above = try level.parent() otherwise 'atTheTop'
			print("top after {steps}\n")
			return 0
		end 'atTheTop'
		if above.isEmpty() 'empty'
			print("empty parent at {steps}\n")
			return 1
		end 'empty'
		print("{above.path}\n")
		level = above
		steps = steps + 1
	end 'upwards'
	print("did not terminate\n")
	return 1
end 'main'
```
```exitcode
0
```
```Stdout:x64-windows
\a\b
\a
\
top after 3
```
```stdout
/a/b
/a
/
top after 3
```

<!-- test: filepath-join -->
```maxon
function main() returns ExitCode
	let base = FilePath from "C:\\Users"
	let full = base.join("test")
	print("{full.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```Stdout:x64-windows
C:\Users\test
```
```stdout
C:\Users/test
```

<!-- test: filepath-join-trailing-sep -->
```maxon
function main() returns ExitCode
	let base = FilePath from "C:\\Users\\"
	let full = base.join("test")
	print("{full.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```Stdout:x64-windows
C:\Users\test
```
```stdout
C:\Users\/test
```

<!-- test: filepath-join-chain -->
```maxon
function main() returns ExitCode
	let base = FilePath from "C:\\Users"
	let full = base.join("docs").join("readme.md")
	print("{full.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```Stdout:x64-windows
C:\Users\docs\readme.md
```
```stdout
C:\Users/docs/readme.md
```

<!-- test: filepath-is-absolute-drive -->
```maxon
function main() returns ExitCode
	let p = FilePath from "/absolute/path"
	if p.isAbsolute() 'abs'
		print("absolute\n")
	end 'abs'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
absolute
```

<!-- test: filepath-is-absolute-unc -->
```maxon
function main() returns ExitCode
	let p = FilePath from "\\\\server\\share"
	#if os(Windows)
		let absolute = true
	#else
		let absolute = false
	#endif
	print("{p.isAbsolute() == absolute}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true
```

<!-- test: filepath-is-relative -->
```maxon
function main() returns ExitCode
	let p = FilePath from "foo/bar"
	if p.isRelative() 'rel'
		print("relative\n")
	end 'rel'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
relative
```

<!-- test: filepath-change-extension -->
```maxon
function main() returns ExitCode
	let p = FilePath from "file.txt"
	let q = p.changeExtension(".md")
	print("{q.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
file.md
```

<!-- test: filepath-change-extension-add -->
```maxon
function main() returns ExitCode
	let p = FilePath from "file"
	let q = p.changeExtension(".exe")
	print("{q.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
file.exe
```

<!-- test: filepath-change-extension-with-parent -->
```maxon
function main() returns ExitCode
	let p = FilePath from "C:\\Users\\file.txt"
	let q = p.changeExtension(".md")
	print("{q.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
C:\Users\file.md
```

<!-- test: filepath-normalize -->
```maxon
function main() returns ExitCode
	let p = FilePath from "C:/Users/test"
	let n = p.normalize()
	print("{n.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```Stdout:x64-windows
C:\Users\test
```
```stdout
C:/Users/test
```

<!-- test: filepath-normalize-folds-dot-segments -->
```maxon
function main() returns ExitCode
	for spelled in ["a/./b/../c", "a//b/", "../a/../../b", "a/..", "./", ""] 'eachPath'
		let p = try FilePath.from(spelled) otherwise panic("unspellable path '{spelled}'")
		print("[{p.normalize().path}]\n")
	end 'eachPath'
	return 0
end 'main'
```
```exitcode
0
```
```Stdout:x64-windows
[a\c]
[a\b]
[..\..\b]
[.]
[.]
[]
```
```stdout
[a/c]
[a/b]
[../../b]
[.]
[.]
[]
```

<!-- test: filepath-normalize-stops-at-the-root -->
```maxon
function main() returns ExitCode
	#if os(Windows)
		let spellings = ["C:/x/../../y", "C:/..", "//server/share/x/../..", "C:a/../..", "/x/.."]
	#else
		let spellings = ["/x/../../y", "/..", "//a/./b", "/x/..", "/"]
	#endif
	for spelled in spellings 'eachPath'
		let p = try FilePath.from(spelled) otherwise panic("unspellable path '{spelled}'")
		print("[{p.normalize().path}]\n")
	end 'eachPath'
	return 0
end 'main'
```
```exitcode
0
```
```Stdout:x64-windows
[C:\y]
[C:\]
[\\server\share\]
[C:..]
[\]
```
```stdout
[/y]
[/]
[/a/b]
[/]
[/]
```

<!-- test: filepath-equality -->
```maxon
function main() returns ExitCode
	let a = FilePath from "C:\\test.txt"
	let b = FilePath from "C:\\test.txt"
	if a == b 'eq'
		print("equal\n")
	end 'eq'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
equal
```

<!-- test: filepath-inequality -->
```maxon
function main() returns ExitCode
	let a = FilePath from "C:\\a.txt"
	let b = FilePath from "C:\\b.txt"
	if a != b 'neq'
		print("not equal\n")
	end 'neq'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
not equal
```

<!-- test: filepath-stringable -->
```maxon
function main() returns ExitCode
	let p = FilePath from "hello.txt"
	print("{p.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
hello.txt
```

<!-- test: filepath-empty -->
```maxon
function main() returns ExitCode
	let p = FilePath from ""
	if p.isEmpty() 'empty'
		print("empty\n")
	end 'empty'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
empty
```

<!-- test: filepath-separator -->
```maxon
function main() returns ExitCode
	print("{FilePath.separator()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```Stdout:x64-windows
\
```
```stdout
/
```

<!-- test: filepath-to-slash-replaces-the-host-separator -->
```maxon
function main() returns ExitCode
	let sep = FilePath.separator()
	#if os(Windows)
		let backslashed = "back/slash/x.txt"
	#else
		let backslashed = "back\\slash/x.txt"
	#endif
	print("[{FilePath.toSlash("dir{sep}sub{sep}a.txt")}]\n")
	print("{FilePath.toSlash("back\\slash/x.txt") == backslashed}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[dir/sub/a.txt]
true
```

<!-- test: filepath-from-slash-writes-the-host-separator -->
```maxon
function main() returns ExitCode
	let sep = FilePath.separator()
	#if os(Windows)
		let backslashed = "back\\slash\\x.txt"
	#else
		let backslashed = "back\\slash/x.txt"
	#endif
	print("{FilePath.fromSlash("dir/sub/a.txt") == "dir{sep}sub{sep}a.txt"}\n")
	print("{FilePath.fromSlash("back\\slash/x.txt") == backslashed}\n")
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

<!-- test: filepath-resolve-relative -->
```maxon
function main() returns ExitCode
	let base = FilePath from "C:\\Users"
	let rel = FilePath from "docs"
	let resolved = rel.resolve(base)
	print("{resolved.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```Stdout:x64-windows
C:\Users\docs
```
```stdout
C:\Users/docs
```

<!-- test: filepath-resolve-absolute-unchanged -->
```maxon
function main() returns ExitCode
	let base = FilePath from "C:\\Other"
	let abs = FilePath from "C:\\Users\\file.txt"
	let resolved = abs.resolve(base)
	print("{resolved.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```Stdout:x64-windows
C:\Users\file.txt
```
```stdout
C:\Other/C:\Users\file.txt
```

<!-- test: filepath-resolve-folds-dot-segments -->
```maxon
function main() returns ExitCode
	#if os(Windows)
		let base = FilePath from "C:/work/project"
		let absolute = FilePath from "C:/work/./runtime/../stdlib/Clock.maxon"
	#else
		let base = FilePath from "/work/project"
		let absolute = FilePath from "/work/./runtime/../stdlib/Clock.maxon"
	#endif
	for spelled in ["./runtime/Clock.maxon", "runtime/./Clock.maxon", "../../runtime/Clock.maxon", "."] 'eachPath'
		let p = try FilePath.from(spelled) otherwise panic("unspellable path '{spelled}'")
		print("[{p.resolve(base).path}]\n")
	end 'eachPath'
	print("[{absolute.resolve(base).path}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```Stdout:x64-windows
[C:\work\project\runtime\Clock.maxon]
[C:\work\project\runtime\Clock.maxon]
[C:\runtime\Clock.maxon]
[C:\work\project]
[C:\work\stdlib\Clock.maxon]
```
```stdout
[/work/project/runtime/Clock.maxon]
[/work/project/runtime/Clock.maxon]
[/runtime/Clock.maxon]
[/work/project]
[/work/stdlib/Clock.maxon]
```

<!-- test: filepath-resolve-drive-relative -->
```maxon
function main() returns ExitCode
	#if os(Windows)
		let sameDrive = FilePath from "C:/work/project"
		let otherDrive = FilePath from "D:/elsewhere"
	#else
		let sameDrive = FilePath from "/work/project"
		let otherDrive = FilePath from "/elsewhere"
	#endif
	for spelled in ["C:src/main.maxon", "c:src/../lib", "C:"] 'eachPath'
		let p = try FilePath.from(spelled) otherwise panic("unspellable path '{spelled}'")
		let elsewhere = p.resolve(otherDrive)
		print("[{p.resolve(sameDrive).path}] [{elsewhere.path}] {elsewhere.isAbsolute()}\n")
	end 'eachPath'
	return 0
end 'main'
```
```exitcode
0
```
```Stdout:x64-windows
[C:\work\project\src\main.maxon] [C:src\main.maxon] false
[C:\work\project\lib] [c:lib] false
[C:\work\project] [C:.] false
```
```stdout
[/work/project/C:src/main.maxon] [/elsewhere/C:src/main.maxon] true
[/work/project/lib] [/elsewhere/lib] true
[/work/project/C:] [/elsewhere/C:] true
```

<!-- test: filepath-anchored-at-keeps-parent-components -->
```maxon
function main() returns ExitCode
	#if os(Windows)
		let base = FilePath from "C:/work/project"
		let absolute = FilePath from "C:/work/./runtime/../stdlib//Clock.maxon/"
	#else
		let base = FilePath from "/work/project"
		let absolute = FilePath from "/work/./runtime/../stdlib//Clock.maxon/"
	#endif
	for spelled in ["./runtime/Clock.maxon", "runtime/./Clock.maxon", "a//b/", "../../runtime/Clock.maxon", "a/../b", ".", ""] 'eachPath'
		let p = try FilePath.from(spelled) otherwise panic("unspellable path '{spelled}'")
		print("[{p.anchoredAt(base).path}]\n")
	end 'eachPath'
	print("[{absolute.anchoredAt(base).path}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```Stdout:x64-windows
[C:\work\project\runtime\Clock.maxon]
[C:\work\project\runtime\Clock.maxon]
[C:\work\project\a\b]
[C:\work\project\..\..\runtime\Clock.maxon]
[C:\work\project\a\..\b]
[C:\work\project]
[C:\work\project]
[C:\work\runtime\..\stdlib\Clock.maxon]
```
```stdout
[/work/project/runtime/Clock.maxon]
[/work/project/runtime/Clock.maxon]
[/work/project/a/b]
[/work/project/../../runtime/Clock.maxon]
[/work/project/a/../b]
[/work/project]
[/work/project]
[/work/runtime/../stdlib/Clock.maxon]
```

<!-- test: filepath-anchored-at-roots-and-drives -->
```maxon
function main() returns ExitCode
	#if os(Windows)
		let sameDrive = FilePath from "C:/work/project"
		let otherDrive = FilePath from "D:/elsewhere"
		let roots = ["C:/..", "C:/", "//server/share", "//server/share/x/..", "/x/./"]
	#else
		let sameDrive = FilePath from "/work/project"
		let otherDrive = FilePath from "/elsewhere"
		let roots = ["/..", "/", "//a/./b", "/x/./"]
	#endif
	for spelled in roots 'eachRoot'
		let p = try FilePath.from(spelled) otherwise panic("unspellable path '{spelled}'")
		print("[{p.anchoredAt(sameDrive).path}]\n")
	end 'eachRoot'
	for spelled in ["C:src/main.maxon", "c:src/../lib", "C:", "C:./x"] 'eachPath'
		let p = try FilePath.from(spelled) otherwise panic("unspellable path '{spelled}'")
		let elsewhere = p.anchoredAt(otherDrive)
		print("[{p.anchoredAt(sameDrive).path}] [{elsewhere.path}] {elsewhere.isAbsolute()}\n")
	end 'eachPath'
	return 0
end 'main'
```
```exitcode
0
```
```Stdout:x64-windows
[C:\..]
[C:\]
[\\server\share]
[\\server\share\x\..]
[\x]
[C:\work\project\src\main.maxon] [C:src\main.maxon] false
[C:\work\project\src\..\lib] [c:src\..\lib] false
[C:\work\project] [C:.] false
[C:\work\project\x] [C:x] false
```
```stdout
[/..]
[/]
[/a/b]
[/x]
[/work/project/C:src/main.maxon] [/elsewhere/C:src/main.maxon] true
[/work/project/c:src/../lib] [/elsewhere/c:src/../lib] true
[/work/project/C:] [/elsewhere/C:] true
[/work/project/C:./x] [/elsewhere/C:./x] true
```

<!-- test: filepath-from-keeps-a-backslash-on-linux-and-macos -->
On Linux and macOS `/` is a path's one separator and `\` a byte of a name: `from`, the literal and a file URL's
`%5C` keep it. On Windows both separate, and `\` is written.
```maxon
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

function main() returns ExitCode
	let literal = FilePath from "a\\b/x.txt"
	let called = try FilePath.from("a\\b/x.txt") otherwise panic("a\\b/x.txt is a path")
	let url = try FilePath.from("file:///tmp/a%5Cb") otherwise panic("a file URL is a path")
	expect("literal", got: literal.path, windows: "a\\b\\x.txt", other: "a\\b/x.txt")
	expect("from", got: called.path, windows: "a\\b\\x.txt", other: "a\\b/x.txt")
	expect("file URL", got: url.path, windows: "\\tmp\\a\\b", other: "/tmp/a\\b")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
literal
from
file URL
```

<!-- test: filepath-a-backslash-is-a-byte-of-a-name-on-linux-and-macos -->
```maxon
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

function main() returns ExitCode
	let p = FilePath from "top/a\\b.txt"
	let inner = FilePath from "top/a"
	let parent = try p.parent() otherwise panic("top/a\\b.txt has a parent")
	let relative = try p.relativeTo(FilePath from "top") otherwise panic("top/a\\b.txt is inside top")
	let climbing = FilePath from "top/a\\..\\b.txt"
	let folded = climbing.normalize()
	expect("filename", got: p.filename(), windows: "b.txt", other: "a\\b.txt")
	expect("parent", got: parent.path, windows: "top\\a", other: "top")
	expect("stem", got: p.stem(), windows: "b", other: "a\\b")
	expect("relativeTo", got: relative.path, windows: "a\\b.txt", other: "a\\b.txt")
	expect("startsWith", got: "{p.startsWith(inner)}", windows: "true", other: "false")
	expect("isInside", got: "{p.isInside(inner)}", windows: "true", other: "false")
	expect("normalize", got: folded.path, windows: "top\\b.txt", other: "top/a\\..\\b.txt")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
filename
parent
stem
relativeTo
startsWith
isInside
normalize
```

<!-- test: filepath-is-separator-and-root-length-of -->
```maxon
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

function main() returns ExitCode
	expect("isSeparator(47)", got: "{FilePath.isSeparator(47)}", windows: "true", other: "true")
	expect("isSeparator(92)", got: "{FilePath.isSeparator(92)}", windows: "true", other: "false")
	expect("rootLengthOf /x", got: "{FilePath.rootLengthOf("/x")}", windows: "1", other: "1")
	expect("rootLengthOf //x", got: "{FilePath.rootLengthOf("//x")}", windows: "3", other: "2")
	expect("rootLengthOf c:x", got: "{FilePath.rootLengthOf("c:x")}", windows: "2", other: "0")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
isSeparator(47)
isSeparator(92)
rootLengthOf /x
rootLengthOf //x
rootLengthOf c:x
```

<!-- test: filepath-joined-spelling-is-the-one-joiner -->
`joinedSpelling` drops the separators that end the base after its root, writes one, and follows a base that is only a
root directly; `join` is `joinedSpelling` on the path, whose spelling `from` has already written.
```maxon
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

function expectJoins(base String, windows String, windowsJoined String, other String)
	let p = try FilePath.from(base) otherwise panic("unspellable path '{base}'")
	let joined = p.join("x/y")
	expect("joinedSpelling [{base}]", got: FilePath.joinedSpelling(base, name: "x/y"), windows: windows, other: other)
	expect("join [{base}]", got: joined.path, windows: windowsJoined, other: other)
end 'expectJoins'

function main() returns ExitCode
	expectJoins("", windows: "x\\y", windowsJoined: "x\\y", other: "x/y")
	expectJoins(".", windows: ".\\x\\y", windowsJoined: ".\\x\\y", other: "./x/y")
	expectJoins("a/", windows: "a\\x\\y", windowsJoined: "a\\x\\y", other: "a/x/y")
	expectJoins("a//", windows: "a\\x\\y", windowsJoined: "a\\x\\y", other: "a/x/y")
	expectJoins("/", windows: "/x\\y", windowsJoined: "\\x\\y", other: "/x/y")
	expectJoins("C:\\", windows: "C:\\x\\y", windowsJoined: "C:\\x\\y", other: "C:\\/x/y")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
joinedSpelling []
join []
joinedSpelling [.]
join [.]
joinedSpelling [a/]
join [a/]
joinedSpelling [a//]
join [a//]
joinedSpelling [/]
join [/]
joinedSpelling [C:\]
join [C:\]
```

<!-- test: filepath-device-prefix-is-part-of-the-root -->
On Windows a path that opens with `\\?\` or `\\.\` is a device path: the prefix and the volume that follows it (`C:`, a volume's name, or for `UNC` the server and share) are its root, which `parent` stops at, `join` follows with a separator, and `normalize` and `relativeTo` keep. `from` takes the `?` of the prefix, and refuses one anywhere else. Elsewhere a `\` is a byte of a name.
```maxon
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

function spelled(text String) returns String
	let p = try FilePath.from(text) otherwise return "refused"
	return p.path.clone()
end 'spelled'

function parentOf(text String) returns String
	let p = try FilePath.from(text) otherwise return "refused"
	let parent = try p.parent() otherwise return "none"
	return parent.path.clone()
end 'parentOf'

function relativeOf(text String, base String) returns String
	let p = try FilePath.from(text) otherwise return "refused"
	let root = try FilePath.from(base) otherwise return "refused"
	let relative = try p.relativeTo(root) otherwise return "none"
	return relative.path.clone()
end 'relativeOf'

function normalizedOf(text String) returns String
	let p = try FilePath.from(text) otherwise return "refused"
	return p.normalize().path.clone()
end 'normalizedOf'

function main() returns ExitCode
	expect("from \\\\?\\C:\\a\\b", got: spelled("\\\\?\\C:\\a\\b"), windows: "\\\\?\\C:\\a\\b", other: "\\\\?\\C:\\a\\b")
	expect("from //?/C:/a/b", got: spelled("//?/C:/a/b"), windows: "\\\\?\\C:\\a\\b", other: "//?/C:/a/b")
	expect("from \\\\?\\C:\\a?b", got: spelled("\\\\?\\C:\\a?b"), windows: "refused", other: "\\\\?\\C:\\a?b")
	expect("from C:\\a?b", got: spelled("C:\\a?b"), windows: "refused", other: "C:\\a?b")
	expect("root \\\\?\\C:\\a\\b", got: "{FilePath.rootLengthOf("\\\\?\\C:\\a\\b")}", windows: "7", other: "0")
	expect("root \\\\?\\C:", got: "{FilePath.rootLengthOf("\\\\?\\C:")}", windows: "6", other: "0")
	expect("root \\\\.\\C:\\x", got: "{FilePath.rootLengthOf("\\\\.\\C:\\x")}", windows: "7", other: "0")
	expect("root \\\\?\\UNC\\server\\share\\x", got: "{FilePath.rootLengthOf("\\\\?\\UNC\\server\\share\\x")}", windows: "21", other: "0")
	expect("root \\\\?\\unc\\server\\share", got: "{FilePath.rootLengthOf("\\\\?\\unc\\server\\share")}", windows: "20", other: "0")
	expect("root \\\\?\\UNC", got: "{FilePath.rootLengthOf("\\\\?\\UNC")}", windows: "7", other: "0")
	expect("root \\\\?\\Volume1\\x", got: "{FilePath.rootLengthOf("\\\\?\\Volume1\\x")}", windows: "12", other: "0")
	expect("root //?/C:/a", got: "{FilePath.rootLengthOf("//?/C:/a")}", windows: "7", other: "2")
	expect("parent \\\\?\\C:\\a\\b", got: parentOf("\\\\?\\C:\\a\\b"), windows: "\\\\?\\C:\\a", other: "none")
	expect("parent \\\\?\\C:\\a", got: parentOf("\\\\?\\C:\\a"), windows: "\\\\?\\C:\\", other: "none")
	expect("parent \\\\?\\C:\\", got: parentOf("\\\\?\\C:\\"), windows: "none", other: "none")
	expect("parent \\\\?\\UNC\\server\\share\\x", got: parentOf("\\\\?\\UNC\\server\\share\\x"), windows: "\\\\?\\UNC\\server\\share\\", other: "none")
	expect("parent \\\\?\\UNC\\server\\share\\", got: parentOf("\\\\?\\UNC\\server\\share\\"), windows: "none", other: "none")
	expect("parent \\\\.\\C:\\x", got: parentOf("\\\\.\\C:\\x"), windows: "\\\\.\\C:\\", other: "none")
	expect("join \\\\?\\C:", got: FilePath.joinedSpelling("\\\\?\\C:", name: "x"), windows: "\\\\?\\C:\\x", other: "\\\\?\\C:/x")
	expect("join \\\\?\\C:\\", got: FilePath.joinedSpelling("\\\\?\\C:\\", name: "x"), windows: "\\\\?\\C:\\x", other: "\\\\?\\C:\\/x")
	expect("join \\\\?\\UNC\\server\\share", got: FilePath.joinedSpelling("\\\\?\\UNC\\server\\share", name: "x"), windows: "\\\\?\\UNC\\server\\share\\x", other: "\\\\?\\UNC\\server\\share/x")
	expect("join \\\\server\\share", got: FilePath.joinedSpelling("\\\\server\\share", name: "x"), windows: "\\\\server\\share\\x", other: "\\\\server\\share/x")
	expect("relative \\\\?\\UNC\\server\\share\\a\\b", got: relativeOf("\\\\?\\UNC\\server\\share\\a\\b", base: "\\\\?\\UNC\\server\\share\\a"), windows: "b", other: "none")
	expect("relative \\\\?\\C:\\a\\b", got: relativeOf("\\\\?\\C:\\a\\b", base: "\\\\?\\C:\\"), windows: "a\\b", other: "none")
	expect("normalize \\\\?\\UNC\\server\\share\\x\\..\\..\\y", got: normalizedOf("\\\\?\\UNC\\server\\share\\x\\..\\..\\y"), windows: "\\\\?\\UNC\\server\\share\\y", other: "\\\\?\\UNC\\server\\share\\x\\..\\..\\y")
	expect("normalize \\\\?\\C:\\a\\.\\b\\\\c", got: normalizedOf("\\\\?\\C:\\a\\.\\b\\\\c"), windows: "\\\\?\\C:\\a\\b\\c", other: "\\\\?\\C:\\a\\.\\b\\\\c")
	let absolute = FilePath from "\\\\?\\C:\\a"
	expect("absolute \\\\?\\C:\\a", got: "{absolute.isAbsolute()}", windows: "true", other: "false")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
from \\?\C:\a\b
from //?/C:/a/b
from \\?\C:\a?b
from C:\a?b
root \\?\C:\a\b
root \\?\C:
root \\.\C:\x
root \\?\UNC\server\share\x
root \\?\unc\server\share
root \\?\UNC
root \\?\Volume1\x
root //?/C:/a
parent \\?\C:\a\b
parent \\?\C:\a
parent \\?\C:\
parent \\?\UNC\server\share\x
parent \\?\UNC\server\share\
parent \\.\C:\x
join \\?\C:
join \\?\C:\
join \\?\UNC\server\share
join \\server\share
relative \\?\UNC\server\share\a\b
relative \\?\C:\a\b
normalize \\?\UNC\server\share\x\..\..\y
normalize \\?\C:\a\.\b\\c
absolute \\?\C:\a
```

<!-- test: filepath-path-immutable -->
```maxon
function main() returns ExitCode
	let p = FilePath from "hello.txt"
	print("{p.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
hello.txt
```

<!-- test: filepath-join-filepath -->
```maxon
function main() returns ExitCode
	let base = FilePath from "C:\\Users"
	let child = FilePath from "docs"
	let full = base.joinPath(child)
	print("{full.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```Stdout:x64-windows
C:\Users\docs
```
```stdout
C:\Users/docs
```

<!-- test: filepath-join-empty-base -->
```maxon
function main() returns ExitCode
	let base = FilePath from ""
	let full = base.join("test.txt")
	print("{full.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
test.txt
```

<!-- test: filepath-from-throws-invalid -->
```maxon
function main() returns ExitCode
	let p = try FilePath.from("https://example.com/path") otherwise 'err'
		print("caught error\n")
		return 0
	end 'err'
	print("{p.path}\n")
	return 1
end 'main'
```
```exitcode
0
```
```stdout
caught error
```

<!-- test: filepath-from-valid-ok -->
```maxon
function main() returns ExitCode
	let p = try FilePath.from("C:\\valid\\path.txt") otherwise panic("unexpected error")
	print("{p.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
C:\valid\path.txt
```

### File URL Support

`FilePath` transparently accepts `file://` URLs in both `init()` and `from()`, extracting the filesystem path. Non-file URL schemes cause a panic in `init()` or throw `FilePathError.notFileURL` in `from()`.

<!-- test: filepath-file-url-from -->
```maxon
function main() returns ExitCode
	let p = try FilePath.from("file:///tmp/test.txt") otherwise panic("bad path")
	print("{p.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```Stdout:x64-windows
\tmp\test.txt
```
```stdout
/tmp/test.txt
```

<!-- test: filepath-file-url-init -->
```maxon
function main() returns ExitCode
	let p = FilePath from "file:///tmp/test.txt"
	print("{p.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```Stdout:x64-windows
\tmp\test.txt
```
```stdout
/tmp/test.txt
```

<!-- test: filepath-file-url-unix-path -->
```maxon
function main() returns ExitCode
	let p = try FilePath.from("file:///home/user/file.txt") otherwise panic("bad path")
	print("{p.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```Stdout:x64-windows
\home\user\file.txt
```
```stdout
/home/user/file.txt
```

<!-- test: filepath-file-url-escapes-are-decoded -->
```maxon
function main() returns ExitCode
	let p = try FilePath.from("file:///tmp/a%20b/%C3%A9t%C3%A9.txt") otherwise panic("bad path")
	print("{p.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```Stdout:x64-windows
\tmp\a b\été.txt
```
```stdout
/tmp/a b/été.txt
```

<!-- test: filepath-file-url-escaped-drive-colon -->
```maxon
function main() returns ExitCode
	let p = try FilePath.from("file:///c%3A/Users/file.txt") otherwise panic("bad path")
	print("{p.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```Stdout:x64-windows
c:\Users\file.txt
```
```stdout
/c:/Users/file.txt
```

<!-- test: filepath-not-file-url -->
```maxon
function main() returns ExitCode
	try FilePath.from("https://example.com/path") otherwise 'err'
		print("caught notFileURL\n")
		return 0
	end 'err'
	return 1
end 'main'
```
```exitcode
0
```
```stdout
caught notFileURL
```

<!-- test: filepath-malformed-url -->
```maxon
function main() returns ExitCode
	try FilePath.from("file://[unclosed/path.txt") otherwise (e) 'err'
		print("caught {e.name}\n")
		return 0
	end 'err'
	return 1
end 'main'
```
```exitcode
0
```
```stdout
caught malformedURL
```

<!-- test: filepath-regular-string-unchanged -->
```maxon
function main() returns ExitCode
	let p = try FilePath.from("C:\\Users\\normal\\path.txt") otherwise panic("bad path")
	print("{p.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
C:\Users\normal\path.txt
```

<!-- test: filepath-file-url-empty-path -->
```maxon
function main() returns ExitCode
	let p = try FilePath.from("file:///") otherwise panic("bad path")
	print("path='{p.path}'\n")
	print("empty={p.isEmpty()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```Stdout:x64-windows
path='\'
empty=false
```
```stdout
path='/'
empty=false
```

<!-- test: filepath-starts-with-follows-the-hosts-case-rule -->
```maxon
function main() returns ExitCode
	#if os(Windows)
		let path = FilePath from "C:\\Work\\Proj\\main.maxon"
		let sameCase = FilePath from "C:\\Work"
		let driveOnly = FilePath from "c:\\Work"
		let lowerRoot = FilePath from "c:\\work"
		let upperDirectory = FilePath from "C:\\WORK\\PROJ"
		let partialComponent = FilePath from "c:\\wor"
	#else
		let path = FilePath from "/Work/Proj/main.maxon"
		let sameCase = FilePath from "/Work"
		let driveOnly = FilePath from "/work"
		let lowerRoot = FilePath from "/work"
		let upperDirectory = FilePath from "/WORK/PROJ"
		let partialComponent = FilePath from "/wor"
	#endif
	print("{path.startsWith(sameCase)}\n")
	print("{path.startsWith(driveOnly)}\n")
	print("{path.startsWith(lowerRoot)}\n")
	print("{path.startsWith(upperDirectory)}\n")
	print("{path.startsWith(partialComponent)}\n")
	print("{path.startsWith(path)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```Stdout:x64-windows
true
true
true
true
false
true
```
```stdout
true
false
false
false
false
true
```

<!-- test: filepath-relative-to-follows-the-hosts-case-rule -->
```maxon
function main() returns ExitCode
	#if os(Windows)
		let path = FilePath from "C:\\Work\\Proj\\Sub\\main.maxon"
		let base = FilePath from "c:\\work\\proj\\"
	#else
		let path = FilePath from "/Work/Proj/Sub/main.maxon"
		let base = FilePath from "/work/proj/"
	#endif
	let relative = try path.relativeTo(base) otherwise 'outside'
		print("outside\n")
		return 0
	end 'outside'
	print("[{relative.path}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```Stdout:x64-windows
[Sub\main.maxon]
```
```stdout
outside
```
