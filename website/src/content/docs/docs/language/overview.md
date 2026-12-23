---
title: Overview
description: Program structure, conditional compilation, and the lexical elements of Maxon source.
sidebar:
  order: 1
---

This reference describes the syntax and semantics of the Maxon language. The grammar is in
[BNF_SYNTAX.md](/docs/spec/bnf-syntax/), the standard library in the [standard library reference](/docs/stdlib/), and
the `maxon` command in the [CLI reference](/docs/cli/).

## Program Structure

### Entry Point

A program starts at a function named `main` that returns `ExitCode`:

```maxon
function main() returns ExitCode
	print("Hello, world!\n")
	return 0
end 'main'
```

The value `main` returns is the process exit code. `ExitCode`'s range depends on the target: `0` to
`u32.max` on Windows, `0` to `255` on Linux, macOS and WASI. Each target checks a value going into it against its own range: a literal outside it is a compile error,
and a computed value not proven inside it is **E3057** until it is converted with
`try code as ExitCode otherwise panic("…")`. That `try` is not **E3944** on a target where the conversion
cannot fail, as long as it can fail on another, so one program builds for every target, and a value of
`ExitCode` is taken to lie anywhere in `0` to `u32.max` on every target. A project run with
[`maxon test`](/docs/language/testing/) needs no `main`; a program compiled with `maxon build` or `maxon execute` without one is **E3001**.
`main` takes no parameters, since it is called with no arguments: `function main(code ExitCode = 0)` is
**E3225**, a parameter with a default value included. A program reads its command-line arguments with
[`CommandLine.args()`](/docs/stdlib/io/#commandline).

On Linux and macOS a program started with its standard input, output or error closed finds that stream open
on `/dev/null`: reads see end of input, writes are discarded, and a child that inherits the stream gets the
same. When the stream cannot be opened there, the program writes `fatal error: cannot open standard fds` to
standard error and exits with code 2 before `main` runs.

On Linux and macOS a write to standard output or standard error whose reader has gone ends the program by
`SIGPIPE`, which a shell reports as status 141. A write to any other closed pipe, such as a child's stdin,
fails with an error the program can handle, and a `SIGPIPE` sent to the program from outside is ignored. A
child the program starts begins with the default `SIGPIPE` action.

### Files and Projects

- A program is one `.maxon` file or a directory of them, compiled together. There are no `import`
  statements.
- A file contains top-level declarations: functions, types, enums, unions, interfaces, extensions,
  typealiases, variables and — in `*.maxtest` files — tests. There are no top-level statements.
- A file's namespace comes from its directory (see [Namespaces](/docs/language/namespaces/)).
- An unmarked declaration is visible to the files of its own directory; `export` makes it visible to the tree
  rooted at its directory's parent, and `public` to every file (see [Visibility](/docs/language/namespaces/#visibility)).
- Declaration order does not matter: a function may call one declared later or in another file.
- The standard library is available to every file, and the scriptlib packages to a program that is one source file
  (see [Namespaces](/docs/language/namespaces/)).

### Blocks and Labels

Every block opens with a keyword and a quoted **label**, and closes with `end` and the same label:

```maxon
typealias Count = int(0 to 100)

function countDown(from Count)
	var n = from
	while n > 0 'tick'
		print("{n}\n")
		n = n - 1
	end 'tick'
end 'countDown'
```

A function's label is its name; a type's, enum's, union's, interface's or extension's label is the type's
name; a test's label is its quoted name. Labels on `if`, `else`, `while`, `for`, `match`, `try` and `otherwise`
blocks are chosen by you and name the block for `break` and `continue`. A label written after `end` must be
the block's own label: anything else is **E2008** (`Mismatched end label: expected 'tick', got 'loop'`), for a `match` too. Only a `test` must write it; on every other block the label after `end` may be
omitted. A block may not reuse the label of a block that encloses it, nor the name of the function, method
or type it sits in (**E2081**), because `end '<label>'` closes the innermost block it names; two blocks
that do not enclose one another may share a label. Statements end at the end of the line, except inside
an open `(`, `[` or `{` (see
[Line Breaks Inside Brackets](/docs/language/statements/#line-breaks-inside-brackets)), and a block runs from its label to its
`end`. A block label, a statement and a match arm each end their line, so the next one starts on a line
of its own; a token after one on the same line is **E2010** (`Expected the end of the line but got 'return'`):

```maxon error
if ready() 'x' return 1 end 'x' // error E2010: Expected the end of the line but got 'return'
```

A token after a statement or a match arm that is an error in its own right is reported as that error
ahead of E2001: an `otherwise` with no `try` is an error, a statement after a `return`, `throw`, `panic`,
`break` or `continue` is **E3071** (even when it is also a self-assignment), a self-assignment is
**E3067**, a token that opens no statement is **E2001** `unexpected token`, and an arm after a `default`
is **E2029**.

### Conditional Compilation

`#if`, `#elseif`, `#else` and `#endif` include or exclude code by compilation target. They are evaluated while parsing:

```maxon
#if os(Windows)
	let separator = "\\"
#else
	let separator = "/"
#endif

function main() returns ExitCode
	#if (os(Linux) or os(Macos)) and arch(x64)
		print("x64 Unix\n")
	#elseif os(Windows)
		print("Windows\n")
	#else
		print("separator {separator}\n")
	#endif
	return 0
end 'main'
```

`#elseif condition` stands between an `#if` and its `#else` or `#endif`, any number of times. The arm that is
compiled is the first one whose condition holds, or the `#else` arm where none does; a chain needs no `#else`. A
condition that follows the arm taken is not read, as a condition inside a branch that is left out is not. An
`#elseif` after the `#else` is never compiled.

**Conditions:**

- `os(Windows)`, `os(Linux)`, `os(Macos)` — the target operating system
- `arch(x64)`, `arch(arm64)` — the target architecture
- `testing(...)`, `rcSanitize(...)` and `leakReport(...)` name build flags the compiler does not have, so
  each flag is off: `testing(false)` holds and `testing(true)` never does, including under `maxon test`
- `debugstream(true)` holds in a `--debugstream` build and `debugstream(false)` otherwise
- `bootstrap(true)` holds in a build by a seed, given `--bootstrap`, and `bootstrap(false)` in every other build

An `os` or `arch` argument the compiler does not recognize is false rather than an error, so portable code
can name a platform the compiler does not target.

Conditions combine with `not`, `and` and `or` (in increasing looseness) and parentheses. An unknown condition
is **E2064**.

Directives may surround top-level declarations, statements inside a function body, and members inside a
`type`, `enum`, `union`, `interface` or `extension` body. Every line of a branch is indented deeper than its
`#if`, by one tab where it opens, so a branch cannot hold the `end` of a block that opened before it, and an
`#elseif`, `#else` or `#endif` is no deeper than its `#if`; either is **E2010** where it is not so. `#if`
blocks nest. An `#if` with no `#endif`, or an `#elseif`, `#else` or `#endif` with no `#if`, is **E2063**. A
directive is the whole of its `#` word: `#ifos(Windows)` is the unknown directive `#ifos`, **E1009**.

## Lexical Elements

Maxon source is UTF-8 text, and a UTF-8 byte order mark at the start of a file is accepted: the code starts after it, as
after a shebang line. A U+FEFF anywhere else is **E1010**. Lines end with LF or CRLF. Outside
string literals and comments, every character belongs to a token. Any other character there — `?`, `;`,
`|`, `&`, `$`, `%`, `~`, `^`, a backtick, a control character or a non-ASCII character — is **E1010**
(`Unexpected character`).

### Comments

```maxon
// A line comment runs to the end of the line.
// A comment on its own line is written one line at a time.
```

A block comment (`/* ... */`) is whitespace wherever it stands, an interpolation included; an unterminated one is
**E1007**. `maxon fmt` writes it as `//` comment lines, one for each of its lines, and a comment between two tokens of a
line after that line. It writes a comment after code one space after it, and a comment on its own line indented like the
line after it.

### Doc Comments

A line starting with `///` is a **doc comment**. Consecutive `///` lines directly above a declaration
document it; editors show them when hovering over the declaration or its uses, and `maxon fmt` preserves
them.

```maxon
typealias Size = int(0 to 100)

/// Doubles a size.
/// Shown when hovering over `twice` in an editor.
function twice(n Size) returns Size
	return try n * 2 otherwise 100
end 'twice'
```

A doc comment is not a statement, so a block containing only a doc comment is still empty (**E3082**).
A `///` after code on the same line is an ordinary comment.

### Shebang Line

When a file's first two bytes are `#!`, the first line is ignored, so a Maxon file can be run directly as a
script:

```maxon
#!/usr/bin/env maxon

function main() returns ExitCode
	print("Hello, world!\n")
	return 0
end 'main'
```

The line must start at the very first byte of the file; `#!` anywhere else is **E1009** (`Unknown compiler
directive`). Line numbers in diagnostics still count the shebang line. `maxon fmt` keeps it as written.
Running such a file is [`maxon execute`](/docs/cli/).

### Identifiers

```text
identifier = [a-zA-Z_][a-zA-Z0-9_]*
```

- An identifier starts with a letter or underscore, continues with letters, digits and underscores, and is
  case-sensitive.
- A keyword cannot name a variable (`let type = 3` is **E2010**). A keyword *can* name a function, a
  parameter, or an enum or union case, since those are always written in a position where the keyword
  reading is impossible.
- Names beginning with `__` are reserved for the compiler and runtime (**E2051**).
- `self` is the method receiver and cannot be bound by any declaration.
- `_` alone is the discard name, not a variable.

### Keywords

```text
and        as         async      await      bool       break      continue   countof
cstring    default    else       end        enum       export     extends    extension
fallthrough false     float      for        from       function   gives      if
ignore     implements in         int        interface  is         let        match
mod        not        or         otherwise  panic      public     return     returns
self       Self       shl        shr        sizeof     static     then       throw
throws     to         true       try        type       typealias  union      upto
uses       var        where      while      with       xor
```

**Contextual keywords** have a special meaning only in one position and are ordinary identifiers everywhere
else:

| Word | Special when |
|------|--------------|
| `test` | at the top level, followed by a quoted name (see [Testing](/docs/language/testing/)) |
| `spawn` | followed by a service's factory call (see [Services](/docs/language/async/#services--spawn)) |
| `bits` | followed by `(` on the right-hand side of a typealias |
| `mutates`, `consumes`, `sets` | before a parameter's name or `self`: its convention (see [Parameter Passing](/docs/language/functions/#parameter-passing)); `mutates` also before a [`for` variable](/docs/language/ownership-and-borrowing/#changing-elements-in-a-loop-for-mutates) or a [match binding](/docs/language/enums-unions/#changing-a-payload-in-place) |
| `service`, `parallel` | a service declaration and a parallel loop (see [Concurrency](/docs/language/async/)) |
| `freeze`, `share`, `thaw` | built-in operations on frozen values (see [Frozen Values](/docs/language/ownership-and-borrowing/#frozen-values)) |
| `requires` | a precondition of a function, or a `while` invariant |

`mutates`, `consumes` and `sets` are reserved where the grammar expects a convention.

`__line__` and `__file__` are valid only as parameter defaults (see
[Caller-Location Defaults](/docs/language/functions/#caller-location-defaults-__line__-__file__)).

### Integer Literals

```maxon
let decimal = 42

let negative = -17

let hex = 0xff // 255

let binary = 0b1010 // 10

let octal = 0o17 // 15

let million = 1_000_000 // underscores separate digits
```

An integer literal in any radix lies between `-9223372036854775808` (`i64.min`) and `18446744073709551615`
(`u64.max`); one outside that range is **E2011**. A literal has no typealias of its own, so it fits any integer
alias it is in range for. A literal above `i64.max` is the unsigned value, and it is legal only where a type
that admits it receives it: an `as` cast, a typed parameter, field, return or slot, a range bound, an operand
beside an alias that admits it, a merge arm or `otherwise` fallback of such a type, or a float slot. Anywhere
else it is **E2011** (`Integer literal '9223372036854775808' is above i64.max, so it needs an alias whose
range admits it: write '9223372036854775808 as <alias>'`); into a signed or narrower alias it is **E3005**.
A constant folded above `i64.max` (`let big = u64.max - 5`) is no literal: it bounds a counted `for` as it is, and
where a type receives it, it fits or is **E3005**. A `match` holds a constant subject to the signed 64-bit integer its
patterns are, so one above `i64.max` is **E3005** there.

### Float Literals

```maxon
let pi = 3.14159

let small = -2.5

let big = 1.5e3 // 1500.0
```

A float literal contains a decimal point, optionally followed by an exponent (`e` or `E`, with an optional
sign). `1e10` without a decimal point is not a float literal. A value beyond the float range is **E2011**.

### Boolean Literals

`true` and `false`.

### Character Literals

A character literal holds exactly one user-perceived character — which may be several codepoints and
several UTF-8 bytes — in single quotes:

```maxon
function main() returns ExitCode
	let letter = 'A'
	let accented = 'é'
	let cjk = '中'
	let emoji = '🎉'
	let quote = '\''
	let sigma = 'Σ'
	print("{letter}{accented}{cjk}{emoji}{quote}{sigma}\n") // Aé中🎉'Σ
	return 0
end 'main'
```

An empty literal `''`, or one holding two characters, is **E2016**. A character literal beside an integer
operand is its codepoint, an integer constant (`cp - '0'`, `cp >= 'a'`, a side of a `requires` line), and so is one where
a `return`, an assignment or an element of an integer collection (`bytes.push('x')`) expects an integer. An operator with
no integer beside it, and a cast, take the `Character` itself, which is no number: `-'a'` and `'a' * 1.5` are **E2004**,
`'b' - 'a'` is **E3005** (**E3975** in a `requires` line) and `'a' as Codepoint` is **E3009**. Write the number there, or
`c.codepoint()`.

A `Character` is made of Unicode scalar values, U+0000 to U+D7FF and U+E000 to U+10FFFF. The surrogate block
U+D800 to U+DFFF has no UTF-8 spelling, so a character or string literal that spells one (`'\uD800'`) or holds
malformed UTF-8 is **E1004**. `Character.advanceBy` counts scalar values and steps over the block, and a
character range such as `'\uD7FF' to '\uE000'` skips it. `Codepoint` is an integer range, so it can hold a
surrogate as a number; a `Character` or `String` is built from scalar values only.

### String Literals

```maxon
let greeting = "Hello, World!"

let lines = "Line1\nLine2"

let quoted = "Quote: \"text\""

let hi = "\x48\x69" // "Hi"

let bang = "hello!" // "hello!"
```

A string literal cannot contain a raw newline; use `\n`.

**Escape sequences:**

| Escape | Meaning |
|--------|---------|
| `\n` `\t` `\r` `\0` | newline, tab, carriage return, NUL |
| `\\` `\"` `\'` | backslash, double quote, single quote |
| `\{` `\}` | literal braces (string literals only) |
| `\xNN` | the codepoint `U+00NN` (exactly two hex digits) |
| `\uXXXX` | the codepoint `U+XXXX` (exactly four hex digits, outside the surrogates U+D800 to U+DFFF) |

In a `String`, `\xNN` is a codepoint, not a raw byte: `"\xFF"` is the character `ÿ`, two bytes in UTF-8. Use a
byte string for raw bytes. A malformed escape is **E1004**, and so is a literal whose text is not well-formed
UTF-8.

### String Interpolation

`{expression}` inside a string literal inserts the expression's value:

```maxon
function main() returns ExitCode
	let name = "World"
	let x = 5
	print("Hello, {name}!\n") // Hello, World!
	print("{x} * 2 = {x * 2}\n") // 5 * 2 = 10
	print("Use \{braces\}\n") // Use {braces}
	return 0
end 'main'
```

Numbers, `bool`, `Character` and `String` interpolate directly. A type interpolates if it has a
`toString()` method (`Stringable`). A `{` that does not open an interpolation must be escaped as `\{`
(**E1006**).

**Format specifiers.** `{expression:spec}` formats a number, or quotes a `String` or `Character`:

- Integers: `[0][width][base]` — `0` pads with zeros, `width` is the minimum width (right-aligned), and
  `base` is `x`, `X`, `o` or `b` (decimal otherwise). Hexadecimal, octal and binary print the bit pattern,
  never a sign.
- Floats: `[0][width][.precision]` — `precision` is the number of decimal places, rounded half to even;
  without it the float keeps its shortest round-trip spelling. A width never changes the digits.
- `String` and `Character`: `[width]q` — the value prints as a valid Maxon literal, between double quotes
  for a `String` and single quotes for a `Character`, with the escapes a literal spells: `\"` and `\\`, `\{`
  and `\}` in a `String`, `\'` in a `Character`, `\n`, `\t` and `\r`, and every other control character as
  `\uXXXX`. `width` pads the quoted text on the left with spaces. Every other type prints plain under `q`.

```maxon
function main() returns ExitCode
	let n = 42
	print("{n:04} {n:6} {n:x} {n:04X} {-42:06} {255:08b}\n") // 0042     42 2a 002A -00042 11111111
	let f = 3.14159
	print("{f:.2} {f:.4} {f:8.2} {-3.14:08} {2.5:.0}\n") // 3.14 3.1416     3.14 -0003.14 2
	return 0
end 'main'
```

Any other specifier leaves a `String` or `bool` as it is. A type that implements `FormattedStringable` receives the
specifier text in `toString(format String)`, so `{value:verbose}` calls `value.toString("verbose")`.

### Byte String Literals

`b"..."` creates a `ByteArray` (`Array with Byte`) directly:

```maxon
let bytes = b"hello" // [104, 101, 108, 108, 111]

let empty = b""

let raw = b"\xFF\x00" // [255, 0]

let latin = b"À" // [192]
```

Every character becomes exactly one byte: `\xNN` is the byte `NN`, and a character or `\uXXXX` escape from
`U+0000` to `U+00FF` is its Latin-1 byte. A character above `U+00FF` has no single-byte encoding and is
**E1004**. `\{` and `\}` are not valid in a byte string.

Every `b"..."` literal is a fresh `ByteArray` each time it is evaluated, copied from its bytes in the executable's
data, and the program may write it.

### Array and Dictionary Literals

```maxon
typealias Age = int(0 to 150)

typealias AgeArray = Array with Age

function main() returns ExitCode
	let primes = [2, 3, 5, 7] // a constant Array
	let ages = ["ada": 36, "alan": 41] // a constant Map
	var known = ["ada": 36 as Age].clone() // a Map with (String, Age) that can grow
	var seen = AgeArray from [36, 41] // an AgeArray that can grow
	return 0
end 'main'
```

The element type comes from the first element (or pair), and every later element is converted to it the
way an argument is to its parameter: `[1.5, 1]` holds `1.0`, and `["a", 1]` is **E3005**. Function values join as the
branches of a conditional do, in either order: beside one that takes a `Tally`, one that takes a narrower `Few` makes
every element of the narrower type. A generic service's message
that no instance types takes the instance that another element names, at any depth (see [Generic Types](/docs/language/composite-types/#generic-types)).
A `let` bound to a literal of bare numbers is a
constant: its elements fit any element alias that admits them at each use, and it is a fresh `Array` or `Map` like any other value. A `var` of such a literal is **E2004**: cast the numbers, or name the alias of an
`Array`, `Set`, `List` or `FixedArray` (`AgeArray from [...]`). See
[Initializing From Literals](/docs/language/composite-types/#initializing-from-literals) for literals of other collection types.
