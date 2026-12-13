---
feature: cstring-equality
status: stable
keywords: [cstring, cstr, equality, "==", "!=", NUL, terminator, content]
category: strings
---

# `==` and `!=` of two `cstring` values — their text, never their addresses

## Documentation

A `cstring` is text: `==` and `!=` of two of them compare their contents byte for byte up to each one's NUL
terminator, never the addresses their bytes lie at. Two cstrings made of separately built Strings with the
same text are equal, and the bytes after a NUL take no part, as `String.fromCString` reads none of them. A
`cstring` has no order: `<`, `<=`, `>` and `>=` of two of them are refused. `cstr()` and the `cstring` type are
library-tier, so every case compiles as a library-tier source (`<!-- tier: stdlib -->`).

## Tests

<!-- test: equal-text-at-different-addresses-is-equal -->
<!-- tier: stdlib -->
Two Strings built apart hold the same text in two buffers, so their cstrings are equal, and a different text
is not.
```maxon
function main() returns ExitCode
	var a = ""
	a = "{a}hello, world"
	var b = ""
	b = "{b}hello, world"
	let c = "hello, there"
	print("{a.cstr() == b.cstr()} {a.cstr() != b.cstr()}\n")
	print("{a.cstr() == c.cstr()} {a.cstr() != c.cstr()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true false
false true
```

<!-- test: a-short-and-a-long-text-differ -->
<!-- tier: stdlib -->
A text that is a prefix of the other is not equal to it, whichever side it is on.
```maxon
function main() returns ExitCode
	let short = "ab"
	let long = "abc"
	print("{short.cstr() == long.cstr()} {long.cstr() == short.cstr()} {"".cstr() == "".cstr()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
false false true
```

<!-- test: comparison-stops-at-the-terminator -->
<!-- tier: stdlib -->
The text of a cstring ends at its first NUL: `"ab\0c"` and `"ab\0d"` hold the same text, `"ab"`, as the String
`"ab"` does, while `"ab\0c"` and `"ax\0c"` differ before it.
```maxon
function main() returns ExitCode
	let c = "ab\0c"
	let d = "ab\0d"
	let plain = "ab"
	let early = "ax\0c"
	print("{c.cstr() == d.cstr()} {c.cstr() != d.cstr()} {c.cstr() == plain.cstr()} {c.cstr() == early.cstr()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true false true false
```

<!-- test: error.cstrings-have-no-order -->
<!-- tier: stdlib -->
Two cstrings are equal or not, and neither is before the other.
```maxon
function main() returns ExitCode
	let a = "a"
	let b = "b"
	if a.cstr() < b.cstr() then return 1
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:5:14: type mismatch: 'cannot compare cstring with cstring'
```
