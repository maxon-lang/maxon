---
feature: string-from-cstring
status: stable
keywords: [String, fromCString, cstring, ManagedMemory, cstr, NUL, copy, ownership, round-trip]
category: strings
---

# `String.fromCString()` — a `cstring` back into an owned `String`

## Documentation

`stdlib/String.maxon`'s `fromCString(cs)` is `cstr()`'s inverse, and the two are the language's only
crossing of the boundary between text and a `cstring`. It is how an answer from a `__Builtins.*`
intrinsic **declared to return `cstring`** becomes something a program can read.

`String.fromCString(cs)` is the one way a `cstring` becomes a `String`: a `__ManagedMemory` has no `fromCString` of its own
(`error.the-managed-memory-has-no-fromcstring-static`). A `cstring`, `cstr()` and `__ManagedMemory` are library-tier: only a
source file under `stdlib/` or `runtime/` may name them, so every case below compiles as a library-tier source
(`<!-- tier: stdlib -->`).

### ⭐ IT COPIES, AND IT HAS TO

A `cstring` is the two words of the String it was made of and **owns nothing**: its drop and copy are those of a view, and the
String it came from must outlive it. A `String` that stays valid after the source is gone needs bytes of its own, so the
bytes before the first `\0` that the length bounds are copied into a buffer the returned `String` owns. ⇒ The caller may free,
mutate or reallocate the source the moment this returns and the `String` is unaffected — which is the whole reason to
convert rather than to keep the `cstring`.

The conversion is the runtime entry `rt.str.fromCString`'s: a new String of the bytes of a `cstring` before its first NUL,
which the `cstring`'s length bounds.

### ⛔ IT STOPS AT THE FIRST `\0`, BECAUSE THAT IS WHAT NUL-TERMINATED MEANS

A `cstring` is text up to its first zero byte. `"a\0b"` is three bytes as a `String`, and one byte after a
round trip through a `cstring`. That is not a defect to route around — it is the meaning of a `cstring` — and it is
why bytes that may hold a zero travel as a `ByteArray` through `String.from(bytes)` instead.

## Tests

<!-- test: round-trips-a-literal -->
<!-- tier: stdlib -->
The simplest crossing there is: bytes out to a `cstring`, bytes back into a `String`. A String LITERAL's `cstr()` is the
literal's own two words, so this case exercises the read side alone.
```maxon
function main() returns ExitCode
	let source = "hello, world"
	let round = String.fromCString(source.cstr())
	print("{round} len={round.byteLength()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
hello, world len=12
```

<!-- test: round-trips-a-packed-receiver -->
<!-- tier: stdlib -->
⭐ The other receiver shape, so this feature is measured against BOTH of them. A first `append` onto `""`
leaves `capacity == length`, a receiver whose buffer is exactly full, and `cstr()` hands back its two words as they are
(`specs/string-cstr.md` owns that half).
The exit code is the other half of the assertion: a stranded buffer on either side of the crossing is
**101**, not a wrong string.
```maxon
function main() returns ExitCode
	var packed = ""
	packed = "{packed}packed tight"
	let round = String.fromCString(packed.cstr())
	print("{round} len={round.byteLength()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
packed tight len=12
```

<!-- test: the-result-is-independent-of-its-source -->
<!-- tier: stdlib -->
⭐⭐ **THE CASE THAT SAYS IT COPIED.** A view over the source's buffer would pass both cases above and fail
this one: the source is mutated hard enough to REALLOCATE after the conversion, and a `String` still
reading the old block would print rubbish or fault. It prints what it was built from.
```maxon
function main() returns ExitCode
	var owner = ""
	owner = "{owner}original"
	let copy = String.fromCString(owner.cstr())
	owner = "{owner}-and-then-a-great-deal-more-so-the-buffer-moves"
	print("copy={copy}\n")
	print("owner={owner}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
copy=original
owner=original-and-then-a-great-deal-more-so-the-buffer-moves
```

<!-- test: an-empty-source-round-trips-to-an-empty-string -->
<!-- tier: stdlib -->
The degenerate length. A `cstring` of length 0 has no byte to copy, so the `String` is built with a zero-byte buffer — the
shape most likely to be an off-by-one somewhere, and the reason it has
a case rather than being assumed to follow from the others.
```maxon
function main() returns ExitCode
	let round = String.fromCString("".cstr())
	print("[{round}] len={round.byteLength()} empty={round.isEmpty()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[] len=0 empty=true
```

<!-- test: it-stops-at-an-embedded-nul -->
<!-- tier: stdlib -->
⛔ **THE TRUNCATION, PINNED AS THE RULE IT IS.** `"a\0b"` is three bytes of `String`; through a pointer it
is one. Pinning it here is what stops a later reader from treating the loss as a bug and "fixing" it by
carrying a length a `cstring` does not have.
```maxon
function main() returns ExitCode
	let embedded = "a\0b"
	let round = String.fromCString(embedded.cstr())
	print("source={embedded.byteLength()} round={round.byteLength()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
source=3 round=1
```

<!-- test: error.the-managed-memory-has-no-fromcstring-static -->
<!-- tier: stdlib -->
The layer underneath `String.fromCString`, asked without the `String` wrapper, is not provided: a raw buffer is built
over an element type here, and a `cstring` is read into a `String` by `String.fromCString` alone, so the static of the
buffer is refused (`E2073`).
```maxon
function main() returns ExitCode
	let buffer = __ManagedMemory.fromCString("through the static".cstr())
	print("{String.init(buffer)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2073: specs/string-from-cstring/error.the-managed-memory-has-no-fromcstring-static.maxon:3:31: `__ManagedMemory` static 'fromCString' is not provided: it makes a buffer over the bytes of a NUL-terminated pointer; copy the bytes with 'String.fromCString'
```

<!-- test: error-unknown-managed-memory-static -->
<!-- tier: stdlib -->
The refusal that names the surface. It names the one static that the buffer has, `create`, and tells a reader that
`createCursor` is not unbuilt but MISFILED, which is the cure they can actually apply. Both references
register that member under a `// static methods` heading, which is where the confusion came from.
```maxon
function main() returns ExitCode
	let mm = __ManagedMemory.createCursor()
	return 0
end 'main'
```
```maxoncstderr
error E2073: specs/string-from-cstring/error-unknown-managed-memory-static.maxon:3:27: `__ManagedMemory` static 'createCursor' — the compiler provides `create(capacity, elementSize)`; `createCursor` is an INSTANCE method, so write it on a receiver
```
