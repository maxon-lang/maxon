---
feature: print-error-function
status: stable
keywords: [printError, stderr, standard error, stdlib, __Builtins, writeStderr, intrinsics]
category: stdlib
---

# `printError` — writing to standard error

## Documentation

`printError(value String)` is built in, and it is `print`'s twin on the other stream: it writes its `String` to
standard error.

Like `print`, it takes one `String` and returns nothing. To write anything other than a `String`,
interpolate: `printError("{value}\n")`.

### Why this spec exists

`printError` appears elsewhere only incidentally (`source-location-defaults.md`), so this file is
where its behaviour is pinned.

### The two streams are independent, and that is the property worth pinning

A `print` and a `printError` in the same program must land on *different* streams. A spec that only
checked that the text appeared somewhere would pass just as happily if `printError` were an alias
for `print`, which is exactly the wrong answer this file exists to refuse. So the cases below assert
`stdout` and `stderr` **separately** in one program.

## Tests

<!-- test: basic -->
```maxon
function main() returns ExitCode
	printError("to stderr\n")
	return 0
end 'main'
```
```exitcode
0
```
```stderr
to stderr
```


<!-- test: streams-are-separate -->
```maxon
function main() returns ExitCode
	print("out\n")
	printError("err\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
out
```
```stderr
err
```


<!-- test: interpolation -->
```maxon
function main() returns ExitCode
	let code = 7
	printError("failed with {code}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stderr
failed with 7
```


<!-- test: multiple-calls -->
```maxon
function main() returns ExitCode
	printError("a\n")
	printError("b\n")
	printError("c\n")
	return 0
end 'main'
```
```exitcode
0
```
```stderr
a
b
c
```

### A String's bytes reach the write the same way however they are held

`__Builtins.writeStandard(stream, bytes)` writes a buffer to standard output (stream 0) or error (stream 1), as `print`
and `printError` do. The bytes of a String reach it straight from `addressableBytes()` or through a binding, and the two
cases below put the same bytes on the stream either way. They are staged through the stdlib overlay because
`addressableBytes()` is stdlib-only.

<!-- test: folded-and-unfolded-agree -->
```maxon
// --- stdlib-overlay: core/Interfaces.maxon
public function writeFolded(text String)
	__Builtins.writeStandard(0, text.addressableBytes())
end 'writeFolded'

public function writeThroughABinding(text String)
	let bytes = text.addressableBytes()
	__Builtins.writeStandard(0, bytes)
end 'writeThroughABinding'
// --- file: main.maxon
function main() returns ExitCode
	writeFolded("ab\n")
	writeThroughABinding("cde\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
ab
cde
```

The same pair on the OTHER stream, so that a write that reached only standard output would not pass the case above.

<!-- test: folded-and-unfolded-agree-on-stderr -->
```maxon
// --- stdlib-overlay: core/Interfaces.maxon
public function errFolded(text String)
	__Builtins.writeStandard(1, text.addressableBytes())
end 'errFolded'

public function errThroughABinding(text String)
	let bytes = text.addressableBytes()
	__Builtins.writeStandard(1, bytes)
end 'errThroughABinding'
// --- file: main.maxon
function main() returns ExitCode
	errFolded("xy\n")
	errThroughABinding("z\n")
	return 0
end 'main'
```
```exitcode
0
```
```stderr
xy
z
```
