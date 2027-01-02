# Maxon Language Reference

This reference describes the syntax and semantics of the Maxon language. The grammar is in
[BNF_SYNTAX.md](BNF_SYNTAX.md), the standard library in the [standard library reference](STDLIB_REFERENCE.md), and
the `maxon` command in the [CLI reference](CLI_REFERENCE.md).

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
[`maxon test`](#testing) needs no `main`; a program compiled with `maxon build` or `maxon execute` without one is **E3001**.
`main` takes no parameters, since it is called with no arguments: `function main(code ExitCode = 0)` is
**E3225**, a parameter with a default value included. A program reads its command-line arguments with
[`CommandLine.args()`](STDLIB_REFERENCE.md#commandline).

On Linux and macOS a program started with its standard input, output or error closed finds that stream open
on `/dev/null`: reads see end of input, writes are discarded, and a child that inherits the stream gets the
same. When the stream cannot be opened there, the program writes `fatal error: cannot open standard fds` to
standard error and exits with code 2 before `main` runs.

On Linux and macOS a write to standard output or standard error whose reader has gone ends the program by
`SIGPIPE`, which a shell reports as status 141. A write to any other closed pipe, such as a child's stdin,
fails with an error the program can handle, and a `SIGPIPE` sent to the program from outside is ignored.

A write past the process's limit of a file's size (`ulimit -f`) fails with an error the program can handle,
`FileWriteError.failed` from the library's file writers, and a `SIGXFSZ` sent to the program from outside is
ignored; a `print` to a file at the limit is dropped, as one to a full disk is. Windows has no such limit and no
such signal: a write that a disk or a quota refuses fails with the same error.

A child the program starts begins with the default actions of `SIGPIPE` and `SIGXFSZ`.

### Files and Projects

- A program is one `.maxon` file or a directory of them, compiled together. There are no `import`
  statements.
- A file contains top-level declarations: functions, types, enums, unions, interfaces, extensions,
  typealiases, variables and — in `*.maxtest` files — tests. There are no top-level statements.
- A file's namespace comes from its directory (see [Namespaces](#namespaces)).
- An unmarked declaration is visible to the files of its own directory; `export` makes it visible to the tree
  rooted at its directory's parent, and `public` to every file (see [Visibility](#visibility)).
- Declaration order does not matter: a function may call one declared later or in another file.
- The standard library is available to every file, and the scriptlib packages to a program that is one source file
  (see [Namespaces](#namespaces)).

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
[Line Breaks Inside Brackets](#line-breaks-inside-brackets)) and before a line that begins with a
[clause](#clauses), and a block runs from its label to its
`end`. A block label, a statement and a match arm each end their line, so the next one starts on a line
of its own; a token after one on the same line is **E2010** (`Expected the end of the line but got 'return'`):

<!-- within:
function ready() returns bool
	return true
end 'ready'

function main() returns ExitCode
	...
	return 0
end 'main'
-->
```maxon error
if ready() 'x' return 1 end 'x' // E2010: Expected the end of the line but got 'return'
```

A token after a statement or a match arm that is an error in its own right is reported as that error
ahead of E2001: an `otherwise` with no `try` is an error, a statement after a `return`, `throw`, `panic`,
`break` or `continue` is **E3071** (even when it is also a self-assignment), a self-assignment is
**E3067**, a token that opens no statement is **E2001** `unexpected token`, and an arm after a `default`
is **E2029**.

### Clauses

A declaration's header may end in **clauses**, each begun by a word: `requires` states what must hold, and `has` says
what the declaration has.

| Clause | On |
|--------|----|
| `has stopPolicy T` or `has stopPolicy self.field` | a `service`, which must have one ([Stopping a Service](#stopping-a-service)) |
| `has backlogPolicy T` | a message, optionally ([Messages and Replies](#messages-and-replies)) |
| `has workers n` | a `parallel` loop, optionally ([The Parallel Loop](#the-parallel-loop--parallel)) |
| `has library c` | a `foreign type`, which must have one ([Foreign Libraries](#foreign-libraries)) |
| `has symbol "name"` | a `foreign function`, optionally ([Declaring a Foreign Type](#declaring-a-foreign-type)) |
| `requires a < b` | a function and an interface's requirement ([Preconditions](#preconditions)), and a `while`, as its invariant |
| `requires service` | an interface ([Holders Never Wait](#holders-never-wait)) |

Clauses come after the rest of the header, `where` included, and a `has` clause comes before the `requires` clauses;
another order is a syntax error. A declaration has at most one `has` clause. A clause stands on the declaration's line,
or on a line of its own below it, one tab deeper. The two read as one line, and a declaration may use both. Where
clauses stand below, a blank line follows the last of them, before the body, the members, an interface's next
requirement or a foreign type's next member; none stands before `end`. A loop's label follows its last clause.

`maxon fmt` writes the clauses on the declaration's line where that line is at most 120 columns, a tab counted as four,
and otherwise each on a line of its own. A comment on a line of its own between clauses keeps them below. Written below
their declarations, clauses read so:

```text
service Store
	has stopPolicy Drain

	export function progress(mutates self, percent Percent)
		has backlogPolicy Latest

		self.percent = percent
	end 'progress'
```

`has`, `stopPolicy`, `backlogPolicy`, `workers`, `library` and `symbol` are words only in a clause, and names everywhere
else, as the `has` of `map.has(key)` is.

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

- `os(Windows)`, `os(Linux)`, `os(Macos)`, `os(Wasi)` — the target operating system
- `arch(x64)`, `arch(arm64)`, `arch(wasm32)` — the target architecture
- `testing(...)`, `rcSanitize(...)` and `leakReport(...)` are off in every build, `maxon test` included:
  `testing(false)` holds and `testing(true)` never does
- `debugstream(true)` holds in a `--debugstream` build and `debugstream(false)` otherwise
- `bootstrap(true)` holds in a build by a seed, given `--bootstrap`, and `bootstrap(false)` in every other build

An `os` or `arch` argument the compiler does not recognize is false rather than an error, so portable code
can name a platform the compiler does not target.

Conditions combine with `not`, `and` and `or` (in increasing looseness) and parentheses. An unknown condition
is **E2064**.

Directives may surround top-level declarations, statements inside a function body, and members inside a
`type`, `enum`, `union`, `interface` or `extension` body. Every line of a branch is indented deeper than its
`#if`, by one tab where it opens. An `#elseif`, `#else` or `#endif` is no deeper than its `#if`. Each branch must
end every block it opens and cannot end a block opened outside it. For example, to vary a function's body by
target, put the function header before `#if` and its `end` after `#endif`. The compiler checks these rules in every
branch, including those the target leaves out, and reports **E2010** for a violation. Where the unbalanced branch
holds a syntax error, that error is reported instead, as it is outside an `#if`.

`#if` blocks nest. An `#if` with no `#endif`, or an `#elseif`, `#else` or `#endif` with no `#if`, is **E2063**. A
directive is the whole of its `#` word: `#ifos(Windows)` is the unknown directive `#ifos`, **E1009**.

---

## Lexical Elements

Maxon source is UTF-8 text, and a UTF-8 byte order mark at the start of a file is accepted: the code starts after it, as
after a shebang line. A U+FEFF anywhere else in code is **E1010**. Lines end with LF or CRLF. Outside
string literals and comments, every character belongs to a token. Any other character there — `?`, `;`,
`|`, `&`, `$`, `%`, `~`, `^`, a backtick or a non-ASCII character — is **E1010** (`Unexpected character`).

Some characters are refused wherever they stand, a comment and a literal included: an ASCII control character (U+0000
to U+001F, U+007F) other than a tab, a line feed and the CR of a CRLF (**E1900**), the line terminators NEL, LS and PS
(**E1901**), and the bidirectional controls U+202A to U+202E and U+2066 to U+2069 (**E1902**). A literal writes one as
an escape (`'\u0085'`).

### Comments

```maxon
// A line comment runs to the end of the line.
// A comment on its own line is written one line at a time.
```

A block comment (`/* ... */`) is whitespace wherever it stands, an interpolation included; an unterminated one is
**E1007**. `maxon fmt` writes it as `//` comment lines, one for each of its lines, and a comment between two tokens of a
line after that line. It writes a comment after code one space after it, and a comment on its own line indented like the
line after it. A block comment line that would become a lint directive keeps comment delimiters inside
the line comment, as in `// /* lint: accept W3001 */`.

### Doc Comments

A line starting with `///` is a **doc comment**. Consecutive `///` lines directly above a declaration
document it. Editors show them when hovering over the declaration or its uses, and `maxon fmt` preserves
them. A `// lint:` directive between the documentation and the declaration leaves the documentation visible
on hover. The directive itself is omitted.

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
Running such a file is [`maxon execute`](CLI_REFERENCE.md).

### Identifiers

```text
identifier = [a-zA-Z_][a-zA-Z0-9_]*
```

- An identifier starts with a letter or underscore, continues with letters, digits and underscores, and is
  case-sensitive.
- A keyword cannot name a variable (`let type = 3` is **E2010**), except `to` and `from`. A keyword *can* name a
  function, a parameter, or an enum or union case, since those are always written in a position where the keyword
  reading is impossible.
- Names beginning with `__` are reserved for the compiler and the library: a program declares none (**E2051**) and writes
  none ([**E3185**](#raw-memory-and-the-library-tier)), but for the few it is given.
- `self` is the method receiver and cannot be bound by any declaration.
- `_` alone is the discard name, not a variable.

### Keywords

```text
and         as          async       await       break       consumes    continue    countof
default     destructs   else        end         enum        export      extends     extension
fallthrough false       for         from        function    gives       if          ignore
implements  in          int         interface   is          let         match       mod
mutates     noncopyable not         or          otherwise   panic       parallel    public
requires    return      returns     self        Self        service     shl         shr
sizeof      static      then        throw       throws      to          true        try
type        typealias   union       upto        uses        var         where       while
with        xor
```

`bool`, `float` and `cstring` are type names, not keywords.

**Contextual keywords** have a special meaning only in one position and are ordinary identifiers everywhere
else:

| Word | Special when |
|------|--------------|
| `test` | at the top level, followed by a quoted name (see [Testing](#testing)) |
| `spawn` | followed by a service's factory call (see [Services](#services--spawn)) |
| `bits` | followed by `(` on the right-hand side of a typealias |
| `freeze`, `share`, `thaw` | built-in operations on frozen values (see [Frozen Values](#frozen-values)) |
| `frozen` | followed by `with` where a type is written |
| `lazy` | before a parameter's name (see [Lazy Parameters](#lazy-parameters)) |
| `borrowed` | after `returns` (see [Returning a Borrowed Place](#returning-a-borrowed-place)) |
| `captures` | after `mutates` in a function type (see [Function Types](#function-types-and-function-values)) |
| `has` | it begins a [clause](#clauses) |
| `stopPolicy`, `backlogPolicy`, `workers`, `library`, `symbol` | after the `has` of a clause |
| `foreign` | before `type`, `function` or `pointer` in a declaration of a [foreign library](#foreign-libraries) |
| `pointer` | after `foreign` in the declaration of a foreign pointer |
| `min`, `max` | the open end of a `match` range pattern |

`__line__` and `__file__` are valid only as parameter defaults (see
[Caller-Location Defaults](#caller-location-defaults-__line__-__file__)).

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
sign). `1e10` without a decimal point is not a float literal. A value beyond the float range is **E2011**. Where a
[`float32`](#single-precision--float32) takes a literal, it is rounded once, to the nearest float32.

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
operand is its codepoint, an integer constant (`cp - '0'`, `cp >= 'a'`, a side of a `requires` clause), and so is one
where a `return`, an assignment or an element of an integer collection (`bytes.push('x')`) expects an integer. An
operator with no integer beside it, and a cast, take the `Character` itself, which is no number: `-'a'` and `'a' * 1.5`
are **E2004**, `'b' - 'a'` is **E3005** (**E3975** in a `requires` clause) and `'a' as Codepoint` is **E3009**. Write
the number there, or `c.codepoint()`.

A character literal is made of Unicode scalar values, U+0000 to U+D7FF and U+E000 to U+10FFFF. The surrogate block
U+D800 to U+DFFF has no UTF-8 spelling, so a character or string literal that spells one (`'\uD800'`) or holds
malformed UTF-8 is **E1004**. `Character.advanceBy` counts scalar values and steps over the block, and a
character range such as `'\uD7FF' to '\uE000'` skips it. `Codepoint` is an integer range, so it can hold a
surrogate as a number; `Character.fromCodepoint` panics on one, and no code point read from a `Character` or a `String`
is one. A `String` made at run time may hold bytes that are not UTF-8 (see
[Characters and Strings](#characters-and-strings)).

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
  and `\}` in a `String`, `\'` in a `Character`, `\n`, `\t` and `\r`. Every other control character (U+0000 to
  U+001F and U+007F to U+009F), the line terminators LS and PS and the bidirectional controls, none of which a
  literal holds as it is, print as `\uXXXX`. A byte that is no well-formed UTF-8 prints as it is. `width` pads the
  quoted text on the left with spaces. Every other type prints plain under `q`.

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

The element type comes from all the elements at once, and a map's key and value types from all its keys and all its
values, so the order they are written in never changes it. Numbers give the alias that holds them all, or the range they
span: `[1.5, 1]` holds `1.0`, and beside a `Price`, `[price, 7]` is an `Array with Price`. A class beside an interface that
it implements gives the interface, and function values called alike join: beside one that takes a `Tally`, one that takes
a narrower `Few` makes every element of the narrower type. A value with no type of its own, such as `Reading.denied`, takes
the type that the others give. Elements that no one type holds, such as `["a", 1]` or two unrelated aliases, are **E3005**,
in words that name both types. A generic service's message
that no instance types takes the instance that another element names, at any depth (see [Generic Types](#generic-types)).
A `let` bound to a literal of bare numbers is a
constant: its elements fit any element alias that admits them at each use, and it is a fresh `Array` or `Map` like any other value. A `var` of such a literal is **E2004**: cast the numbers, or name the alias of an
`Array`, `Set`, `List` or `FixedArray` (`AgeArray from [...]`). See
[Initializing From Literals](#initializing-from-literals) for literals of other collection types.

---

## Types

Maxon has a small set of built-in types. Numbers are always used through a **named, ranged
typealias** — the name documents what the number means and the range documents which values are legal.

| Type | What it is | Written in a declaration as |
|------|------------|-----------------------------|
| `int(lo to hi)` | integer quantity restricted to a range | a typealias: `typealias Age = int(0 to 150)` |
| `float(lo to hi)` | IEEE-754 double (64-bit) restricted to a range | a typealias: `typealias Ratio = float(0.0 to 1.0)` |
| `float32(lo to hi)` | IEEE-754 single (32-bit) restricted to a range | a typealias: `typealias Sample = float32(0.0 to 1.0)` |
| `bits(n)` | raw bit pattern of width 1, 2, 4, 8, 16, 32 or 64 | a typealias: `typealias Hash = bits(64)` |
| `bool` | `true` or `false` | `bool` |
| `Character` | one user-perceived character (an extended grapheme cluster) | `Character` |
| `String` | UTF-8 text | `String` |
| `cstring` | NUL-terminated byte pointer, for runtime interop only | `cstring` |

There is no separate `byte` or `short` type: a byte is an `int` alias whose range fits in 8 bits, and it takes
one byte (see [Storage](#storage)).

### Primitives Go Through a Typealias

The words `int`, `float` and `float32` take a range only on the right-hand side of a `typealias`. Everywhere else — a
parameter, a return type, a field, a cast target, a generic type argument — name an alias instead:

```maxon
typealias Port = int(0 to 65535)

typealias Celsius = float(-273.15 to 1000.0)

function connect(port Port) returns bool
	return port != 0
end 'connect'
```

A bare `int` in a declaration is **E3005** (`Cannot use bare 'int' as a type. Define a typealias with
range constraints, e.g., typealias MyInt = int(0 to 100)`); a bare `int` type argument (`Array with int`)
is **E2061**. `bool` and `cstring` are used bare. A variable takes its type from its initializer, and a
`var` holding a number names its alias there:

```maxon
typealias Tally = int(0 to u64.max)

function main() returns ExitCode
	let limit = 10 // a constant: fits any alias its value fits
	let ratio = 0.5 // a float constant
	let done = false // bool
	var count = 0 as Tally // a Tally
	// var total = 0 // E2004: A var cannot start from a bare number
	return 0
end 'main'
```

See [Variables](#variables) for the rules.

The standard library declares a few aliases every file can use, among them `ExitCode`, `Byte`
(`int(0 to u8.max)`), `ByteArray` (`Array with Byte`), `Codepoint` (`int(0 to 1114111)`), `HashValue`
(`int(0 to u32.max)`), `Count` (what a collection's `count()` returns), `SourceLineNumber`, `FullRangeFloat`
(`float(f64.min to f64.max)`) and `FullRangeFloat32` (`float32(f32.min to f32.max)`, built in).
[Ranged Type Aliases](#ranged-type-aliases) covers declaring your own.

### Integers

An integer alias declares a **quantity**: `int(lo to hi)` includes `hi`, `int(lo upto hi)` excludes it.
Bounds are literals or the limits of a sized type: `u8`, `u16`, `u32`, `u64`, `i8`, `i16`, `i32`, `i64`
(`.min` / `.max`). `.min` and `.max` belong to the sized types: `Score.max` on a ranged alias is **E2073**.

```maxon
typealias Score = int(0 to 100)

typealias Offset = int(i64.min to i64.max)

typealias Tally = int(0 to u64.max)
```

- **Literals** are decimal, hexadecimal (`0xff`), binary (`0b1010`) or octal (`0o777`), with optional `_`
  separators, from `i64.min` to `u64.max`. A literal above `i64.max` needs a type that admits it (see
  [Integer Literals](#integer-literals)). A literal carries no alias, so it fits any integer alias it is in
  range for.
- **Arithmetic** is `+ - * / mod`, always computed at 64 bits. `/` truncates toward zero (`-7 / 2` is
  `-3`). A divisor that might be zero makes the division throw — see
  [Division by Zero](#division-by-zero).
- **Arithmetic never wraps.** An operation whose result can leave the range of the place it goes to, or 64
  bits, is a compile error (**E3057**) until a `try` or an `if` rules it out (see
  [Range Checks](#range-checks)); constant arithmetic past 64 bits is **E3005**. Arithmetic that is meant to
  wrap modulo 2^64 is written over a [`bits(64)`](#bit-patterns--bitsn) alias.
- **Bitwise** operations use the word operators `and`, `or`, `xor`, `not`, `shl` and `shr` (see
  [Expressions](#logical-and-bitwise-operators)).
- An alias whose lower bound is `0` is **unsigned**: `shr` zero-fills it, and its range check refuses a
  negative value from a signed source. An alias whose upper bound is above `i64.max` — `int(0 to u64.max)`,
  or `int(0 to 9223372036854775808)` — reads every value as unsigned: it compares, divides, range-checks and
  prints unsigned, and converts to a float as the unsigned value. `int(0 to u64.max)` holds every
  value up to `u64.max`: a value from an unsigned source — an unsigned alias, `u64.max`, a literal above
  `i64.max`, or the result of `and`, `or`, `xor`, `shl`, `shr` or unsigned `/` and `mod` over unsigned
  operands — passes its door unchecked, and the result of `+`, `-` or `*` has already been checked where
  it was computed (see [Range Checks](#range-checks)). A bit pattern is a
  [`bits(64)`](#bit-patterns--bitsn).
- An array, set, list, fixed-array or map-column literal whose bare elements need both a negative value and a value
  above `i64.max` (`[-1, u64.max]`) has no integer type that holds them all, and is **E3005** at the element
  that makes it so (`no common integer type for -1 and 18446744073709551615`); cast the elements to an
  alias. Two such array literals that the branches of an `if` or the arms of a `match` join
  (`[-1] if c else [u64.max]`), and the bounds of a counted `for` of which one may be negative and the other above
  `i64.max`, are **E3005** too. A `let` whose value merges a range-known value above `i64.max` with a non-negative one (`try
  big.get(1) otherwise 0`) is range-known as an unsigned interval; a merge needing both a negative value and a
  value above `i64.max` is **E3005**.

### Floats

Maxon has two floats. `float` is IEEE-754's binary64, a 64-bit double, and [`float32`](#single-precision--float32)
is its binary32, four bytes wide. The word of the declaration says which one a type is, and its range never does:
`float(0.0 to 1.0)` is a double. A float literal needs a decimal point (`3.14`, `1.0`, `1.5e3`).

```maxon
typealias Real = float(f64.min to f64.max)

function area(radius Real) returns Real
	return 3.14159 * radius * radius
end 'area'

function main() returns ExitCode
	print("{area(2)}\n") // 12.56636
	print("{1.0 / 3.0}\n") // 0.3333333333333333
	print("{100.0} {1.5e3}\n") // 100.0 1500.0
	return 0
end 'main'
```

- A float prints as the shortest decimal that reads back as the same value, and always shows a fractional
  part (`100.0`).
- `-x` flips the sign bit, so `-0.0` is distinct from `0.0` when printed.
- `inf` and `NaN` are ordinary IEEE values, and float division by zero gives one (see
  [Division by Zero](#division-by-zero)). There is no float `mod`.
- A float alias bounded by `f32.min to f32.max` is still stored as a double; the bound is a range check.
- A float constant — a literal, a `let` constant, and arithmetic over them — fits any float alias whose range
  holds it, and `as` of one that fits cannot fail, so it takes no `try`. One the alias does not hold is
  **E3005** at compile time. There is no interval analysis: the result of any other float operation is a
  `FullRangeFloat`.

#### Single Precision — `float32`

`typealias Sample = float32(low to high)` declares a float of binary32. It takes four bytes, and every operation on it
is calculated in single precision: each rounds its result to a float32, and no two are fused into one rounding.
`float32` is no keyword. It is the word of a type only where a type stands, so a variable, a function or a type of the
program's may be called `float32`.

```maxon
typealias Sample = float32(0.0 to 1.0)

function mean(a Sample, b Sample) returns FullRangeFloat32
	return (a + b) * 0.5
end 'mean'

function main() returns ExitCode
	print("{mean(0.1, b: 0.2)}\n") // 0.15
	let big = 16777216.0 as FullRangeFloat32
	print("{big + 1.0}\n") // 16777216.0: no float32 is 16777217
	return 0
end 'main'
```

**The ends of a range move inward, to values that a float32 has.** The lower end is the first float32 at or above the
number written, and the upper end the last at or below it. 0.1 is no float32, so `float32(0.0 to 0.1)` ends at
`0.099999994`, and the literal `0.1`, which becomes the float32 `0.100000001`, is above it and is refused (**E3005**):

```maxon error
typealias Tenth = float32(0.0 to 0.1)

function main() returns ExitCode
	let level = 0.1 as Tenth // E3005: Value 0.1 is 0.100000001 as a float32, above the range of 'Tenth' (float32(0 to 0.099999994)), whose last value is 0.099999994; to admit it, end the range at 0.100000002
	print("{level}\n")
	return 0
end 'main'
```

End the range at the number the message names, and it holds what `0.1` becomes:

```maxon
typealias Tenth = float32(0.0 to 0.100000002)

function main() returns ExitCode
	print("{0.1 as Tenth}\n") // 0.1
	return 0
end 'main'
```

- The bounds are those of a `float` range: literals, `f32.min`, `f32.max`, `f64.min` and `f64.max`, with `to`; `upto`
  is refused. An end past `f32.max` moves to it. A range with no float32 between its ends, such as
  `float32(0.1 to 0.1)`, is refused. Every message spells the type by the ends it has.
- **A constant is rounded once.** A literal, or a `let` constant that is one, becomes the float32 nearest the number
  written, ties to even, and not by way of the nearest double: `1.00000005960464477539062500001` becomes `1.0000001`,
  where the double nearest it would round to `1.0`. An integer constant is rounded once too (`16777217` becomes
  `16777216.0`). Arithmetic on constants alone is computed as a double, and its result is then rounded. A literal that
  rounds past `f32.max` is **E3005** (`1E+39 is past f32.max; a float32 literal is finite`).
  The parts of a tuple that a name holds are of `float` already, so `p as (Sample, Sample)` rounds each from its double;
  a tuple written in the cast itself rounds each literal once.
- **Two float32 give a `FullRangeFloat32`**, the whole of float32, which a narrower alias takes through `as`. As with
  `float`, two different aliases need a cast on one side. A literal or an integer beside a float32 becomes a float32,
  the integer by one rounding of its exact value.
- **The precisions never mix without `as`.** A float32 beside a `float`, in an operator, a comparison, `min`, `max` or
  the branches of a conditional or a `match`, and a value of one where the other is declared, is **E3005**.
  `x as FullRangeFloat` keeps the value of a float32; `y as FullRangeFloat32` rounds a double to the nearest float32.
  Beside a value of an alias, the cast is to that alias, which the message names.
- A float32 becomes an integer only by [`trunc` and the roundings](#floats-to-integers).
- `sqrt`, `abs`, `floor`, `ceil`, `round`, `min` and `max` of a float32 are calculated in single precision and give a
  `FullRangeFloat32`. The [`Math`](STDLIB_REFERENCE.md) library calculates in 64 bits: give it `x as FullRangeFloat`,
  and convert its result back with `as`.
- **A conversion rounds, then checks the range**: a value outside it, a NaN and the infinities among them, fails with
  `ArithmeticError.overflow`. A range whose ends are `-f32.max` and `f32.max` is the whole of float32, holds NaN and
  the infinities, and every conversion into it succeeds: a double that rounds past `f32.max` becomes `inf`.
- A float32 prints as the shortest decimal that reads back as the same float32, with a fractional part: `0.1` of a
  float32 prints `0.1`, and the same value `as FullRangeFloat` prints `0.10000000149011612`. `{x:.N}` writes its exact
  value to `N` places, and `float32.fromString` reads a text with one rounding.

```maxon
typealias Angle = float32(0.0 to 6.5)

typealias Count = int(0 to u32.max)

function sine(angle Angle) returns FullRangeFloat32
	return Math.sin(angle as FullRangeFloat) as FullRangeFloat32
end 'sine'

function main() returns ExitCode
	let angle = 0.5 as Angle
	let steps = 3 as Count
	print("{sine(angle)} {angle * steps} {sqrt(angle)}\n") // 0.47942555 1.5 0.70710677
	print("{angle} {angle:.10} {angle as FullRangeFloat}\n") // 0.5 0.5000000000 0.5
	return 0
end 'main'
```

### Booleans

`bool` has the literals `true` and `false`. Conditions must be `bool` — there is no truthiness, so
`if count 'x'` is **E3005** (`'if' requires a bool condition, got 'Count'` for a `Count`). `bool` and `int` do not mix:
`flag + 1` is **E2004** and comparing a `bool` with an `int` is **E3005**. On `bool` operands, `and` and
`or` are logical and short-circuit.

### Bit Patterns — `bits(n)`

An `int(...)` alias is a quantity whose every door is range-checked. A **raw bit pattern** — a hash, a
mask, an address — can legitimately set bit 63, so it has its own spelling:

```maxon
typealias Word = bits(64)

typealias Integer = int(i64.min to i64.max)

function main() returns ExitCode
	let a = 0xF0 as Word
	let b = 0x0F as Word
	print("{a or b} {a and b} {a shl 4}\n") // 255 0 3840
	let all = u64.max as Word
	print("{all} {all as Integer}\n") // 18446744073709551615 -1
	return 0
end 'main'
```

- Legal widths are 1, 2, 4, 8, 16, 32 and 64; any other width is **E3148**.
- `bits(64)` accepts every 64-bit pattern, so a cast into it never fails. A narrower width asks one
  question — does the value fit in `n` bits — and panics if not. Truncation is explicit:
  `x and 0xFFFFFFFF`.
- Casting between a pattern and a signed alias reinterprets the bits without a check: `bits(64)` all-ones
  as `Integer` is `-1`.
- `bits` is not a keyword; it is recognized only as `bits(` on the right of a typealias.

### Characters and Strings

`Character` is one user-perceived character — an extended grapheme cluster, which may be several
Unicode codepoints and several UTF-8 bytes. `String` is UTF-8 text; iterating a `String` yields each
character as a `String`, and `count()` counts characters, not bytes. Grapheme clusters follow UAX #29
(Unicode 16.0) without its rule GB9c.

A `String` holds bytes, and they need not be well-formed UTF-8. A string literal is; `String.from(bytes)`, `sliceBytes`
and the text the operating system hands a program are not checked. The members that read code points or clusters
(`codepoints()`, `utf16()`, `count()`, iteration, `charAt`, the trims, `Character.codepoint()`) read a byte that starts
no well-formed sequence as U+FFFD, one byte long: a stray continuation byte, a sequence cut short, an overlong form, a
surrogate and a number past U+10FFFF, each byte of them by itself. So a code point they give is never above U+10FFFF and
never a surrogate, and such a byte is a character of its own, which a combining mark after it joins. The bytes themselves
are unchanged: slicing, concatenation, comparison, search and writes to files and pipes carry them as they are.

```maxon
function main() returns ExitCode
	let c = 'é'
	let s = "héllo"
	print("{c} is {c.bytes().count()} bytes\n") // é is 2 bytes
	print("{s} has {s.count()} characters and {s.bytes().count()} bytes\n") // 5 characters, 6 bytes
	for ch in s 'each'
		print("[{ch}]")
	end 'each'
	print("\n")
	var joined = "{c}"
	joined = "{joined}{s}"
	print("{joined}\n") // éhéllo
	return 0
end 'main'
```

- `Character` and `String` support `==` and ordering (`<`, `>`); a `String` is ordered by its bytes, a shorter one that
  the other starts with first.
- `+` is not defined on `String`; build text with interpolation (`"{a}{b}"`).
- A `Character` and a `String` never compare: `'a' == "a"` is **E3005**.
- A character literal next to an integer operand becomes its codepoint (see
  [Implicit Conversions](#implicit-conversions)); otherwise `c - 1` on a `Character` is **E2004**.
- The [standard library](STDLIB_REFERENCE.md) documents the `String` and `Character` methods.

### Storage

A value takes the fewest bytes that its type needs, wherever it is stored: in a variable, a field of a record, an
element of a tuple or of an array, the payload of a union and a module-level binding. An integer alias takes the
first of 1, 2, 4 and 8 bytes that holds both its bounds, unsigned where the lower bound is 0 or more and signed where
it is below 0:

| Bytes | Lower bound 0 or more: upper bound at most | Lower bound below 0: both bounds within |
|-------|--------------------------------------------|-----------------------------------------|
| 1 | `u8.max` | `i8.min to i8.max` |
| 2 | `u16.max` | `i16.min to i16.max` |
| 4 | `u32.max` | `i32.min to i32.max` |
| 8 | `u64.max` | `i64.min to i64.max` |

- Nothing is taken off a range to make it fit: `int(1000 to 1001)` takes 2 bytes, and so does `int(-1 to 255)`.
- `bool` takes one byte, 0 for `false` and 1 for `true`.
- `bits(n)` takes the bytes of its `n` bits, at least one: `bits(4)` takes 1 and `bits(16)` takes 2.
- An enum takes 1 byte where it has at most 256 cases and 2 where it has up to 65536. The count of its cases decides,
  never their raw values.
- A `float` takes 8 bytes and a `float32` takes 4, whatever their ranges.
- `ExitCode`, whose range depends on the target, takes 1 byte on Linux, macOS and WASI and 4 on Windows.
- A reference, as that to an array, to a function value or to a record held in a box, takes the bytes of an address: 8,
  and 4 on `wasm32`. `sizeof` counts it as 8 on every target.

A record's fields lie in the order of their declaration, each at the next multiple of its alignment, and the record
ends at a multiple of its own. A number's alignment is its bytes, and a record's or a tuple's is the greatest among its
parts. A union that holds the number of its case beside a number (see [Representation](#representation)) takes twice the
bytes of the widest of the two and lies at a multiple of that width: one over `int(0 to u32.max)` takes 8 bytes at a
multiple of 4. One held in two words, as one of `float` or of `int(0 to u64.max)` is, takes 16 bytes at a multiple of 8. The elements of a tuple and
the payloads of a union's case lie the same way. The bytes left between are padding, which no program reads. An array's
elements lie one after another, each taking its value's bytes, padding included.

The bytes change nothing about arithmetic. It is computed at 64 bits, and a range check or an arithmetic error goes by
the bounds of the alias, not by its bytes: two values of `int(0 to 40000)` add up to 80000, which is checked against
40000 where it is stored as that alias again, although 2 bytes hold up to 65535.

[`sizeof(T)`](#sizeof-and-countof) reports the bytes of a type.

A record whose every field is a scalar or such a record is held in place, in an array's element as anywhere else
(see [Records of Words](#records-of-words)).

### Primitive Conformances

The primitives implement the standard interfaces directly: `int`, `float` and `float32` are `Hashable`, `Equatable`,
`Comparable`, `Stringable` and `Cloneable`; `bool` is `Equatable`, `Comparable`, `Stringable` and
`Cloneable`; `Character` is `Hashable`, `Equatable`, `Comparable` and `Cloneable`; `String` is `Hashable`,
`Equatable`, `Comparable` (byte order, a shorter prefix first), `Stringable`, `Cloneable` and `Iterable`.
Every alias of `int`, `float` or `float32` conforms as its primitive does. Every integer alias therefore works as a `Map` key or `Set` element. You can add methods to
a primitive with an [extension](#extensions-over-primitives).

### Type Conversions

#### Explicit Conversions (`as`)

`value as Alias` converts to a named alias. The target is always an alias (or `bool`); a bare `int`,
`float` or `float32` target is **E3005**. The result has the alias as its type, a full-range one included: `10 as Integer`
is an `Integer`, and it reaches a place declared with another alias over the same range only through a cast.

```maxon
typealias Byte = int(0 to u8.max)

typealias Integer = int(i64.min to i64.max)

typealias Real = float(f64.min to f64.max)

function main() returns ExitCode
	let b = 200 as Byte
	let wide = b as Integer // widening: no run-time check
	let r = wide as Real // integer to float
	let back = wide as Byte // narrowing: checked at run time
	print("{b} {wide} {r} {back}\n") // 200 200 200.0 200
	return 0
end 'main'
```

| Cast | Result |
|------|--------|
| integer alias → integer alias | legal; widening needs no check, narrowing can fail and needs a `try` unless the range analysis proves it fits. A narrowing cast fails with `ArithmeticError`, so under one `try` with a call that throws another error it is two error types (**E3991**, see [One Error Type per `try`](#one-error-type-per-try)) |
| integer alias or literal → float alias | legal; a value of an unsigned alias converts as the unsigned value, and the converted value is checked against the target's range (a constant out of range is **E3005**) |
| float alias → float alias | legal; the value is checked against the target's range |
| float ↔ float32 | legal: to float32 the value is rounded to the nearest float32, ties to even, and then checked against the target's range; to `float` it keeps its value |
| integer alias → float32 alias | legal; one rounding of the exact integer, then the range check |
| integer alias ↔ `bits(n)` | legal (see [Bit Patterns](#bit-patterns--bitsn)) |
| literal → alias | checked at compile time: `256 as Byte` is **E3005** (`Value 256 is outside the range of 'Byte'`) |
| float → integer | **E3009** `Cannot cast from float to int` — use a rounding function |
| `bool` ↔ number, `String` → number, struct ↔ anything | **E3009** |
| one container instance to a different one | **E3131**, unless the elements are same-named declarations of one layout, neither a table's key (`implements TableKey`), which re-brands the container |
| a cast of a cast (`x as A as B`, `(x as A) as B`) | **E2079** `a cast cannot take another cast as its operand — cast directly to 'B'` |
| tuple → tuple of the same number of elements | converts element by element, each element as its own cast would (see [Tuple Casts](#tuple-casts)) |
| tuple → tuple of a different number of elements | **E3009** `a tuple converts only to a tuple with the same number of elements` |

A cast takes one step. Where two steps each do work — a range check, then a reinterpretation as a
`bits(n)` pattern — bind the first result and cast that: `let a = x as A`, then `a as B`.

#### Floats to Integers

A float of either precision never converts to an integer implicitly (**E3009** `cannot implicitly convert 'float' to 'Count'` for a `Count` destination).
Choose the rounding explicitly:

| Function | Result | Example |
|----------|--------|---------|
| `trunc(x)` | `FullRangeInt`, toward zero | `trunc(-2.7)` is `-2` |
| `round(x)` | float, nearest, ties to even | `round(2.5)` is `2.0` |
| `floor(x)` | float, toward negative infinity | `floor(-2.5)` is `-3.0` |
| `ceil(x)` | float, toward positive infinity | `ceil(2.1)` is `3.0` |

For a float, `trunc(x)` throws `ArithmeticError.overflow` if x is NaN, infinite, below −2⁶³ or at least 2⁶³.
The exact lower bound fits. A constant outside the range is a compile error. Use
`try trunc(x) otherwise return 0` unless a constant expression or the declared float range proves the
result fits. A comparison does not narrow a float. A parameter of `typealias Ratio = float(0.0 to 1.0)`
needs no handler. An integer argument keeps its value and type.

Apply `trunc` to the result of `round`, `floor` or `ceil` to get
an integer from those. Its result is a `FullRangeInt` (`int(i64.min to i64.max)`); cast it to reach a
narrower alias. In `try trunc(x) as Count otherwise 0`, one handler covers both operations.

`round`, `floor`, `ceil`, `sqrt`, `abs` and the float `min` and `max` take a float or an integer constant:
`sqrt(9)` is `3.0`. An integer that the program holds, a value of an integer alias or a loop counter, is cast first
(`sqrt(count as FullRangeFloat)`), and without the cast is **E3005**. Their float result is a `FullRangeFloat`, or a
`FullRangeFloat32` where an argument is a float32, which a narrower alias takes through `as`. A function the file can see that shares
one of these names, a generic one included, is the function a bare call of that name runs.

#### Implicit Conversions

Maxon converts implicitly in only these places:

- **Integer to float in mixed arithmetic and float slots.** `let x = 5` then `x + 2.0` is `7.0`, and an
  unaliased integer (a literal, or a `let` constant) is accepted where a float is expected. A value of a
  *named* integer alias beside a float operand converts too, and the result is a `FullRangeFloat`; beside a
  float32 operand it becomes a float32, and the result is a `FullRangeFloat32`. A named
  integer value reaches a float-alias parameter through `as`, and so does a value of one float alias at a
  place declared with another — the standard library's `FullRangeFloat` among them. No value converts between
  `float` and `float32` implicitly.
- **A character literal beside an integer** is that character's codepoint, an integer constant: `'a' + 1` is 98, and a
  place whose type does not hold 98 refuses it (**E3005**):

  ```maxon
  function main() returns ExitCode
  	let cp = 45
  	// '-' is 45 and '0' is 48
  	if cp == '-' 'dash'
  		print("{cp - '0'}\n")
  	end 'dash'
  	return 0
  end 'main'
  ```

- **A payload-free enum case where a number is expected** is its raw value — see
  [Implicit Coercion to the Backing Primitive](#implicit-coercion-to-the-backing-primitive).
- **`return`** converts to the declared return alias, exactly as the written cast would (see
  [Ranged Type Aliases](#aliases-are-distinct-types)).

Every other change of type is written with `as`.

---

## Ranged Type Aliases

A `typealias` gives a type a name. Over `int` and `float` it also gives the type a **range**, which moves a
domain rule — a port is 0 to 65535, a percentage is 0 to 100 — into the type system, where the compiler
checks it.

### Declaration

```maxon
typealias Port = int(0 to 65535)

typealias Percentage = float(0.0 to 100.0)

typealias Gain = float32(0.0 to 4.0)

typealias Temperature = int(-273 to 1000)

typealias Score = int(0 upto 100) // 0 to 99
```

`to` makes the upper bound inclusive and `upto` makes it exclusive.

**Type-qualified bounds.** `u8`, `u16`, `u32`, `u64`, `i8`, `i16`, `i32`, `i64`, `f32` and `f64` each
have `.min` and `.max`:

```maxon
typealias FileHandle = int(0 to u32.max)

typealias SmallSigned = int(i8.min to i8.max)

typealias Offset = int(0 to i64.max)
```

- When both bounds are type-qualified they name the same type: `i8.min to i32.max` is **E3005**
  (`Mismatched type bounds`). A qualified bound may pair with a literal (`0 to u32.max`).
- A range cannot reach both below zero and above `i64.max`: `int(-1 to u64.max)` is refused. Use
  `i64.min to i64.max` or `0 to u64.max`.
- A lower bound above `i64.max` (`int(9223372036854775808 to u64.max)`) is **E3005**, and so is an empty
  range whose lower bound is non-negative and whose upper bound is negative (`int(0 to -1)`).
- An upper bound above `i64.max` makes the range unsigned (see [Integers](#integers)).
- `typealias X = i64` is **E2003**; the sized names exist only as bounds.

`.min` and `.max` are also integer expressions anywhere a literal is valid: `let limit = u16.max`.

**Primitives in `with` clauses.** A generic type argument must be an alias, never a bare `int`
(**E2061**), `float` or `float32` (**E2062**):

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally // not Array with int
```

### Aliases Are Distinct Types

**Every typealias declaration is its own type**, even when two aliases spell the same range. A value of one
alias reaches a place declared with another — a parameter, an assignment, an `otherwise` fallback, a `match`
arm, a struct field, a union payload, a generic argument, an array element (`push`, `set`, `insert`,
`from [..]`) — through the cast you write:

```maxon
typealias Age = int(0 to 150)

typealias Year = int(0 to 3000)

function takesYear(y Year) returns Year
	return y
end 'takesYear'

function yearOfAge(a Age) returns Year
	// let year = takesYear(a) // E3005: argument type mismatch for 'y': expected 'Year', got 'Age' — cast the argument with 'as Year'
	return takesYear(a as Year) // the cast converts
end 'yearOfAge'

function main() returns ExitCode
	print("{yearOfAge(30)}\n") // 30
	return 0
end 'main'
```

- `as` converts in both directions. A widening cast (the source range fits the target) emits no check;
  a narrowing cast can fail with `ArithmeticError`, so it is covered by a `try` (`try x as Age otherwise ...`) or
  proven by the range analysis, and shares that `try` only with failures of the same error type.
- A value with **no** alias fits any alias of its kind whose range admits it, checked at compile time at
  each use: a literal, a plain `let` constant, a loop counter between two literal bounds, and a value
  computed from them (see [Variables](#variables)). A named value also fits an unnamed slot. Two
  *different* names conflict unless one implements the other (next section).
- An **E3005** between two integer-range types (a ranged integer alias or `ExitCode`) ends with the cast
  that fixes it where the expected type holds every value of the other: `— cast the argument with 'as Year'`
  at an argument, a builtin's included, and at an array element stored by `push`, `set` or `from [..]`, and
  `— cast the value with 'as Year'` at a store (a variable, global, field, tuple element, struct literal
  or union payload). The hint ends only a diagnostic whose two sides are not told apart by a module or a
  `(declared in <file>)` note. Where the expected type does not hold every value of the other (a `Year` where an `Age` is needed,
  a number of an unnamed range past the alias's, an integer past 2^53 where a float is needed), the cast
  fails or converts a value outside it, and the diagnostic ends with both ways out instead:
  `— 'Age' does not hold every value of 'Year': cast it with 'as Age', which fails or converts a value
  outside 'Age', or give it a type that 'Age' holds`. `maxon fix` writes the cast only in the first case.
- A value keeps its alias wherever it is held: a local or global initialized by a cast has the cast's alias,
  and each tuple element keeps its own, so `(Tally, Tally)` and `(Score, Score)` are two types. Float
  aliases follow these rules exactly as integer aliases do — through locals, parameters, fields, captures
  and array elements — and a `float` alias value at an `int` alias place is **E3005**, as `Age` at a `Year`
  place is.
- Two declarations of one alias name, in two directories, are two types too, even over the same range. An
  operator, an argument, a store or a join that mixes them is **E3005** (**E2028** for a join) until one side
  is cast; `as` between them converts, and `return` converts as it does for any two aliases. The rule holds
  for every alias form — ranged, function, generic-instance and tuple — and for the elements of a container
  instance: `Array with Score` over two `Score` declarations is two types.
- An `Array` is indexed by the standard library's `ElementIndex`: `get`, `set`, `resize` and the capacity of `create(n)` take one.
  `count()` returns a `Count`, which implements `ElementIndex`, so a count goes wherever an index is taken
  and an `ElementIndex` goes where a `Count` is declared only by cast. The index must be an `ElementIndex`
  or an alias that implements it; any other alias, or a non-integer such as a `String`, is **E3005** —
  cast it, or declare it `implements ElementIndex`.
  A program's own array record that declares `get`, `set` or `resize` with a first parameter that is not an
  integer alias has an ordinary method: the call is served from that declaration, not the array surface.

**`return` converts.** `return x` in a function declared `returns T` behaves as `return x as T` — the one
implicit conversion between aliases. A widening return emits no check, a narrowing one keeps its check,
and `main` may return any integer alias without spelling `ExitCode`. A different struct, a union where a
scalar is declared, or a lossy float where an integer is declared is still refused.

### Subtypes With `implements`

A ranged alias may name a parent alias after its range. It is then a **subtype** of the parent, and of every
alias the parent implements:

```maxon
typealias BlockId = int(0 to u64.max) implements ElementIndex

typealias LoopHead = int(0 to u64.max) implements BlockId

typealias VarId = int(0 to u64.max) implements ElementIndex

typealias Row = int(0 to 1000)

typealias RowArray = Array with Row

function takesBlock(b BlockId) returns BlockId
	return b
end 'takesBlock'

function main() returns ExitCode
	var rows = RowArray.create(0)
	rows.push(4)
	rows.push(9)
	let head = 1 as LoopHead
	let r = rows.get(head) // a LoopHead is an ElementIndex
	let other = 3 as VarId
	print("{r} {takesBlock(head)} {other}\n") // 9 1 3
	// takesBlock(other) // E3005: argument type mismatch for 'b': expected 'BlockId', got 'VarId' — cast the argument with 'as BlockId'
	return 0
end 'main'
```

- A subtype goes wherever an ancestor is declared, with no cast. Casting it to an ancestor retypes the value
  as the ancestor: `let hi = xs.count() as ElementIndex` is an `ElementIndex`.
- The relation is one way: an ancestor value needs a cast to become the subtype, and that cast keeps its
  run-time range check. Two subtypes of one parent are two different types.
- The subtype's range lies inside the parent's, over the same primitive, `int`, `float` or `float32`
  (**E3178**). Whether
  either holds negative values does not matter: `int(0 to 100)` implements `int(i32.min to i32.max)`, and
  `int(0 to u64.max)` implements no range with negative values, since none holds it. Its own range is what a
  subtype's values are checked against and stored by; where an ancestor is declared, or joined to, its values are
  computed on as the ancestor's are.
- A parent is a ranged typealias (**E2003** otherwise), and may be qualified (`typealias Id = int(0 to 9)
  implements shapes.Index`). A chain that returns to itself is **E3091**.
- `implements` applies to `int`, `float` and `float32` ranges. An alias of an alias, `typealias X = Y`, is **E2015**.

**Joins.** The arms of a `match` or a ternary that give different aliases have the type of their nearest
common ancestor; arms with no common ancestor are refused (see [One type for the branches](#one-type-for-the-branches)).

### Construction

A literal needs no cast when it flows into a place already declared with an alias — the literal is
checked against that alias directly:

```maxon
typealias Port = int(0 to 65535)

function open(p Port) returns Port
	return p
end 'open'

function main() returns ExitCode
	print("{open(8080)}\n")
	// open(70000) // E3005: Value 70000 is outside the range of 'Port' (int(0 to 65535))
	return 0
end 'main'
```

A literal cast is how a type is fixed where nothing declares one (a cast to the type the destination already declares is accepted, and does nothing): an unannotated
`var` (`var p = 8080 as Port`), a `let` some use of which needs the alias, a field default whose type the
cast gives (`var port = 8080 as Port`), an array-literal element, an argument or field of a generic type parameter, an operator operand, and a value
joined by `if`/`else`, `gives` or `otherwise`.

Write `value as Alias` to convert a value of another alias.

### Arithmetic

`+`, `-`, `*`, `/`, `mod` and unary `-` have no alias of their own:

- Where the result goes to a place declared with an integer type (an argument, a `return`, a field, an
  assignment, or the branch of a conditional, `match` or `try` given there), it is of that type and the
  operation is checked against that type's range. The operands need not fit it.
- Anywhere else (a `let` in a body, an operand, a comparison, an interpolation) it is an unnamed range: the
  exact interval of the operation.
- A `var`, a file-scope constant and a closure with no `returns` keep the nearest alias their operands share,
  where that alias holds the computed range.

The two operands of one operator must be of one alias, or of aliases with a common ancestor, or one of them
unnamed (a literal, a loop counter). Otherwise it is **E3005**, wherever the result goes, until one side is
cast. The same rule governs comparisons, and a [top-level initializer](#top-level-bindings) refuses the same
pairs. A shift takes the alias of its left operand. Over a [`bits(n)`](#bit-patterns--bitsn) pattern these
operators keep the pattern's alias where no place gives the result another type.

`not`, `or` and `xor` keep the operand's alias only where its range is closed under the operator, as that of a
full-width unsigned alias (`int(0 to u64.max)`) or of a `bits(n)` pattern is; `and` always keeps the alias.
Unary `-` over a full-width unsigned alias is **E3218**: the negation of any value above 0 is outside
`int(0 to u64.max)`, so write the wrapping negation over a `bits(64)` alias, or convert the value to a signed
alias first with `as`.

```maxon
typealias Score = int(0 to 100)

typealias Meters = int(0 to 1000)

function main() returns ExitCode
	let a = 30 as Score
	let b = 12 as Score
	let m = 5 as Meters
	let sum = a + b // an unnamed range, 0 to 200
	let bumped = a + 1 // an unnamed range, 1 to 101
	let mixed = a + (m as Score) // cast one side
	// let bad = a + m // E3005: operator '+' requires both operands to be the same type
	print("{sum} {bumped} {mixed} {m}\n")
	return 0
end 'main'
```

The alias is a name, not a proof: `a + b` over two `Score`s is not a `Score`, so `let t = a + b` holds the
whole sum.

### Range Checks

An operation that can leave its range is checked at compile time, by a range analysis over each function. One it
proves cannot fail needs nothing and compiles to no check. One it cannot prove is **E3057**, which names how it
can fail and a condition that would rule it out, and is covered by a `try` (see [Checked Arithmetic](#arithmetic)):
there is no run-time range panic for an operation a program wrote.

- A value the compiler can compute — a literal, a constant expression — that is out of range is a
  compile error, **E3005** (`Value 101 is outside the range of 'Percent' (int(0 to 100))`).
- Arithmetic whose result goes to a place declared with an alias (a call argument, a `return`, an assignment to a
  ranged `var`, a field) is checked there: `s = s + 200` of a `Score` can leave `0 to 100`, so it needs a `try`
  or an `if` that rules the failure out. The operands need not fit the alias; only the result must.
- An anonymous range goes into an alias only if the alias holds all of it; otherwise it is **E3005** and asks for
  a cast, `try value as Score`, which can fail like any operation. A `return` converts an integer to the declared
  type with no cast where the range analysis proves that it fits, and the value that may not fit is **E3057**.
- `+`, `-` and `*` over a full-unsigned alias (`int(0 to u64.max)`) fail where the result carries past `u64.max`
  or borrows below 0. The analysis omits the failure where it proves the result fits: an identity operand
  (`x + 0`, `x * 1`), constants that do not wrap, a counted loop's interval, or a dominating comparison
  (`if b <= a` before `a - b`).
- `/` and `mod` by a value that may be 0 can fail with `divisionByZero`, and `shl` and `shr` by a negative count with
  `negativeShift`.
- A count or a length that the library's collections give (`count()`, `byteLength()`) is proven below 2^62, so small
  arithmetic on it, such as `items.count() + 1`, needs no `try`.
- A branch that can never run is checked like any other. Under `let level = 0 as Count`, the code of `if level > 2` is judged as if
  the value of `level` were not known: what was tested before it still holds there unless the test contradicts it, and the test
  itself holds. So after `if a > b then return 0`, the code of `if a > b` knows that `a > b`, and no longer that `a <= b`.
  Of two compared values that are known to lie a constant apart, as `let z = b` and `let a = b + 1` make them, the one
  declared later is no longer known where it lies, whichever side of the test names it: a count is declared with its
  collection, and of two fields of one record the later is the one its type declares later.
  Where what the test contradicts is more than how its two values compare, as a bound of one of them, or several comparisons only
  together, the tested values are known by their types, and, where that is not enough, their comparisons are not known either.
  A test that no value of its types meets, as `b > b` or a loop `for i in b upto b`, is left out instead: everything known
  before it still holds there, and such a loop's counter is at least its start.
  Arithmetic, a cast, an access of a collection or a call with a `requires` clause that nothing proves there needs a guard or a
  `try` as anywhere else.
- What follows, in its block, a call that never comes back, or an `if` with `else`, a `match` or a `try` block that ends on every
  path, is not compiled. Its names and types are checked, an assignment to a `let` and a `match` that misses a case among them, but
  not what only a run can meet: whether an index, a divisor, a range or a `requires` clause is proven, whether a failure has its
  `try` or needs none, and whether a value is used after it moved.

**Reassigning a ranged `var` is a checked place**, so the check names the assignment that can leave the range:

```maxon
typealias Score = int(0 to 100)

function bump(start Score) returns Score throws ArithmeticError
	var s = start
	s = try s + 200 // can leave 0 to 100: covered by try, so a failure goes to the caller
	return s
end 'bump'
```

**`ExitCode`** is the stdlib alias `main` returns. Its range follows the target: `int(0 to u32.max)` on
Windows and `int(0 to 255)` on Linux, macOS and WASI. Each target checks a value going into it against its own range: a literal outside it is a compile error,
and a computed value not proven inside it is **E3057** until it is converted with
`try code as ExitCode otherwise panic("…")`. That `try` is not **E3944** on a target where the conversion
cannot fail, as long as it can fail on another, so one program builds for every target, and a value of
`ExitCode` is taken to lie anywhere in `0` to `u32.max` on every target. A program's own `typealias ExitCode` may be `main`'s
declared return type when it is an integer alias whose range lies within the builtin's; any other is
**E3002**. A `main` that declares a parameter is **E3225**, reported beside E3002 when both apply.

Integers are plain values: `var pos = start` copies, and advancing `pos` never changes `start`, so a ranged
alias makes a safe loop cursor:

```maxon
function skipSpaces(src ByteArray, startPos Count) returns Count
	var pos = startPos
	while pos < src.count() 'scan'
		let b = src.get(pos)
		if b != 32 'notSpace'
			break
		end 'notSpace'
		pos = pos + 1
	end 'scan'
	return pos
end 'skipSpaces'
```

### Naming Aliases

Name an alias for its **purpose** — `Tally`, `BytePos`, `Coord`, `Milliseconds` — and declare it in the
module it belongs to. The standard library follows the
same pattern and exports a small set of cross-cutting aliases:

| Alias | Definition | Purpose |
|-------|-----------|---------|
| `ExitCode` | target-dependent (see above) | process exit codes |
| `Byte` | `int(0 to u8.max)` | one byte; `ByteArray` is `Array with Byte` |
| `HashValue` | `int(0 to u32.max)` | `Hashable.hash()` results |
| `Codepoint` | `int(0 to 1114111)` | Unicode codepoints (see [Character Literals](#character-literals) for the surrogate block) |
| `Count` | `int(0 to u64.max) implements ElementIndex` | a collection's `count()` |
| `SourceLineNumber` | `int(1 to i32.max)` | caller line numbers (`__line__`) |
| `FullRangeFloat` | `float(f64.min to f64.max)` | general floating-point values |
| `FullRangeFloat32` | `float32(f32.min to f32.max)` | every float32, what an operation on two float32 gives |

Because every alias is its own type, a quantity crossing from one module's alias to another's is cast at
the crossing.

Where a standard-library alias fits, use it; where none fits, give your own alias a name of its own,
distinct from the library's. A program's declaration of a library name is
what the bare name means in every author file — the library's stays reachable as `stdlib.Name` — so the two
are two types and every value crossing between them needs a cast.

A directory declares a ranged alias once, exported or not: two directories may each declare one name over
different ranges, or one over `int` and the other over `float`, and a bare name means the reading file's own
directory's declaration. A bare name that reaches several directories' declarations, none nearer, is
ambiguous (see [Bare Names and Ambiguity](#bare-names-and-ambiguity)).

### Generic-Instance and Function-Type Aliases Are Brands

An alias over a generic instance or a function type follows the same rule. `typealias Xs = Array with
Integer` and `typealias Ys = Array with Integer` are one instance (one layout, one method set) under two
**brands**: an `Xs` does not flow into a `Ys` slot unless you write `xs as Ys`, which re-brands the value at
no cost, and `return` re-brands implicitly.

- A type written with arguments carries the brands of those arguments, wherever it is written: on a parameter, a field, a
  payload, a result, a variable declared without a value, a closure's parameter or result and the target of a cast. So
  `Array with Xs` is not `Array with Ys`, a `Pair with (Xs, Ys)` is not a `Pair with (Ys, Xs)`, and a typealias of an
  instance meets the instance written out argument by argument. An instance written out whose arguments carry no brand
  (`Array with Integer`) has none, so any value of its shape fits it. A `Table` is held to the brands of its key type and
  its element type alike.
- A bound, the head of a conformance, an `extends` and a place of an interface carry the brands of the arguments they
  write. A type that implements an interface has at it the brand that its head writes, so with
  `type YSrc implements Source with Ys` a `YSrc` is **E3005** where `where S implements Source with Xs` binds it, where a
  `Source with Xs` (or a typealias of it) is wanted, and where it is joined with one. What counts is what the head writes,
  read at the instance (`type Box uses T implements Source with T` gives the brand of `T`), never the arguments that the
  type itself is written with. In a generic body a member called on a value of a bounded parameter is seen through the
  bound, and a method meets a requirement only with the brands that the head gives it (**E3016**). A member that an
  extension of the interface adds is seen the same way, on a conformer as on a bounded parameter, and the extension's
  `where` is held at those brands.
- A part that an instance leaves without a brand takes the one that a bound of its type gives it, wherever the instance is
  written: with `union Hold uses S, I where S implements Source with I`, `Hold with (YSrc, Array with Integer)` is
  `Hold with (YSrc, Ys)`, so its `I` goes where a `Ys` is wanted and is **E3005** where an `Xs` is. So does a bound fill
  what another bound needs, in any order, and two bounds that give one part two brands refuse the instance (**E3005**).
- The `where` of an interface is held at the brands that are written of the interface. With `interface Links uses E, M
  where M implements Source with E` and a `YSrc` that implements `Source with Ys`, a type that `implements Links with
  (Xs, YSrc)` is **E3005**, as are an extension, an `extends`, a bound and a typealias that write it (and **E3017** each
  where the type does not implement the interface at all). Under `where L
  implements Links with (Xs, M)` a value of `M` gives an `Xs`, and a call whose `M` is a `YSrc` is **E3005**.
- All the bounds of one type parameter count together, in any order, wherever each stands: on its type, on an extension, on a
  method, or in the `where` of an interface that another bound names. What one of them says of a part of an interface that two
  of them reach is what both have, and the `where` of an interface says its bounds at that. With `interface Chain uses E, N
  extends Source with E where N implements Source with E`, under `where A implements Chain with (Array with Integer, B), A
  implements Source with Xs` a value of `B` gives an `Xs`. The interfaces that an interface extends count together likewise. A
  part that an interface writes without a typealias in its own `extends` or `where`, and that nothing there names, has none for
  any type that implements it.
- Two heads of a type, its extensions' among them, two bounds of a type parameter or two interfaces that an interface extends,
  that reach one interface and name one part of it by two typealiases, are **E3995** at the later, as two that bind it to two
  types are, also where the conditions of two extensions never both hold: a typealias never chooses which implementation runs.
  Write one typealias in both, or drop one of them.
- Where one extension gives a type an interface, its `where` is held to the typealiases: under `extension Box implements Source
  with Ys where T implements Source with Ys`, a `Box with XSrc` is **E3005** where a `Source` is asked for.
- Two functions given to one call that give one type parameter values of two typealiases are **E3005** at the later, as two
  values are.
- A head, an `extends` and a bound count by the brands of their arguments alone, however they are written: with
  `typealias SA = Source with Xs` and `typealias SB = Source with Xs`, a type that `implements SA` meets `SB` as a place
  and as a bound, since it is no value of either and none can be re-branded to the other. A value whose own type is the
  interface's instance keeps the brand of its typealias.

- A `[...]` literal with no head carries no brand and fits either. An `Alias from` head names the literal's brand
  wherever the literal stands (an element, an argument, a field, a parameter's default), so `Ys from [1]` where an
  `Xs` is wanted is **E3005**; `return` re-brands it as it does any value.
- An element stored into a branded slot must carry the slot's brand, in a literal as in `push`: with
  `typealias Rows = Array with Xs`, both `Rows from [ys]` and `rows.push(ys)` for a `Ys` value are
  **E3005**.
- A brand travels with the value: through a tuple element (`(Xs, Item)` and `(Ys, Item)` are two types),
  a destructuring, a merge, a read of a `var`, and a module-level or `static` `let`, which carries the brand of its
  value. The arms of a merge holding two brands are refused.
- A slice of an array carries the array's brand, and the array that `toArray` of a view gives is of it: a view made by
  slicing a `Ys` gives a `Ys`.
- Values of two types meet by their parts: a handle or an owner by its service's arguments, a view by the element that it
  holds and a fixed array by its element, whatever count it states. A handle spawned through `Keeper with Ys` does not go
  where a `Keeper.handle with Xs` is wanted, a `FixedArray with 2 Ys` not where a `FixedArray with Xs` is, nor a slice of
  an `Array with Ys` where an `ArrayView with Xs` is (**E3005**).
- A literal passed to an array or map parameter has each element (each key and value of a map) held to the brand that the
  parameter's type writes for it, through a typealias or written out (`Array with Xs`, `Map with (String, Xs)`), or that
  the instance binds its type parameter to (`Array with Element`).
- Each name and part of a `var`, an item of a tuple included, takes the brand of the first value stored into the `var` or
  into that item that brands it, and keeps it: a later store of another brand there is **E3005** (see
  [Variables](#rules)). Giving the `var` or an item to a `mutates` parameter is such a store, of the brand that the
  parameter has at that call, written by the callee or brought by the arguments. A store through an argument or a field of
  the value gives a part no brand. Every use of the `var` is judged by those brands, one that stands before the store too.
  One declared without a value (`var a as Xs`) has the brand of its written type, and takes a brand where that type leaves
  a part or the name unbranded. A field that writes a default and no type has the brand of its default's value.
- Comparing values of two brands (`xs == ys`) is **E3005**: a `Self` parameter, as `equals`' operand is,
  takes the receiver's brand. Inside a generic type, a parameter spelled with the bare base (`other Box`)
  fits every brand of the instance.
- A closure literal or a declared function carries no brand and fits any function alias of its shape. The parameters and
  result that a closure writes carry their brands, so its body, a call of it where it is written and a call of a `let`
  bound to it are held to them.
- A call of a function value has the brands that its function type writes, for the result and for the parameters: through
  `typealias Maker = function() returns Ys`, `maker()` is a `Ys`. Where the call is of a named function or of a closure,
  written there or bound by a `let`, what that declaration writes comes first.
- A function alias declared **inside a type or extension body** carries no brand either, in both
  directions: `Array.SortComparator` spells the shared body's signature over the type's own parameters,
  and a brand is a file-scope name an author chose to distinguish two shapes. A value of any other alias
  of that shape flows into it, and a value of it flows into any other alias of that shape.
- Two **file-scope** function aliases of one shape still refuse each other — including two
  directory-qualified ones, `api.Score` and `legacy.Score`, which are file-scope declarations wearing
  their directory and can be written in a type position.
- A function alias is declared once per directory, so two directories declaring one name have two
  brands and two types, whatever their shapes: each directory's declarations mean its own, and a value of
  one reaches a door declared with the other only through `as`. Two declarations of one generic-instance alias over the
  same instance are two brands in the same way.
- A call's result wears the alias its callee's `returns` clause names, bare or directory-qualified, as the
  file that declares the callee resolves it: a caller's own declaration of that name is another brand. A type
  parameter that the clause writes wears what the arguments brought.
- A [call that infers a type parameter](#generic-functions) binds it to the type with its brand. With `keep(x T) uses T
  returns T`, `keep(xs)` is an `Xs`, and a result carries the brand wherever the declaration writes `T`: in `Array with
  T`, a tuple, a `Promise with T`, the error of `throws Fail with T`, and a case or a static of a generic type named
  bare (`Box.create(xs)` is a `Box with Xs`). So does what a construction of a head named bare gives: `spawn Keeper.create(xs)`
  of a generic service is a `Keeper.owner with Xs`, and `FixedArray.create(value: xs)` where a place states a length is a
  `FixedArray with 2 Xs`. A value of no brand chooses none. Two values that bring one parameter two
  brands are **E3005** at the later written one, until `as` re-brands it, which `fix` writes (`first(xs, y: ys as Xs)`).
  A literal brings none by itself; at an `Array with T` its entries bring theirs. Where a parameter is bound to an
  interface, a type that implements it brings what its head writes of the interface, never its own brand, and a
  parameter that only a bound names (`I` of `where S implements Source with I`) takes the brand of the argument's
  conformance. What a function given to the call writes of `T` counts only where no value brings a brand. A bound is held
  at the brand of the parameter and at each that the arguments bring it.
- A merge of values of one type, as a conditional, a `match`, the fallback of a `try` or one type parameter given several,
  takes the brands of all of them part by part: `(xs, [1])` and `([1], ys)` give `(Xs, Ys)`, in either order, and so does
  a merge that holds another. A merge of a typealias of an instance keeps the typealias and takes both sides' brands part
  by part: with `typealias Spent = Two with (Xs, Array with Count)`, `spent if c else Two.make([1], b: ys)` is a `Spent`
  whose `b` is a `Ys`. It goes where a `Spent` or a `Two with (Xs, Ys)` is wanted, and where another typealias of that
  instance is wanted it is **E3005**, as a `Spent` is. So is a merge of two values of two typealiases of one instance.
- An `await` gives what the call would: the reply of a message carries the brand that its `returns` clause names,
  and the result of an [`async` call](#starting-a-coroutine) the brand of the call's. The promise keeps it in a local, a tuple,
  a collection, a field or a payload, so it does not go where a `Promise with Ys` of another brand is wanted without
  `as`: `(await reply) as Ys` re-brands the value, and `reply as Promise with Ys` the promise.
- The payloads of a service's `request` and `Message` unions, and of the error of a send that gives its arguments
  back, carry the brands of the message's parameters.
- A member seen through an instance carries that instance's brands. With `typealias XsBox = Box with Xs`, what
  `Box uses T` declares as a `T` is an `Xs` through an `XsBox`: a field, a parameter, a result, an item of a tuple, a
  payload, an element of a collection (`Slots with Xs`, `Map with (String, Xs)`) and an error, also through a typealias
  of a generic interface. A tuple's `Idx` items are `IntPool.Idx` through `IntPool`, and a payload of `IntPool.request`
  is that instance's. A written `Self` (a result, a parameter, a field, a payload, an element of `Array with Self`), or a
  result that is the type at its own parameters in order, is of what the member is seen through. A result that is the
  generic type at other arguments or in another order (`flip() returns Pair with (B, A)`) carries the brands of those
  arguments, read at the instance. A function type carries none of the instance's brands.
- An error that is an instance of a generic type keeps the brand its `throws` writes. `throw` does not re-brand as
  `return` does: an error of another brand thrown is **E3005** until `as` re-brands it, one that a `try` would pass on is
  **E3059**, and a `try` block that names its error takes one brand of it (**E3991**): what the brands of the errors it
  catches merge to, as those of the values of a conditional do.
- A handle and an owner of a generic service that declares a typealias in its body are of the typealias it was spawned
  through (`IntPool`), so a [typealias of the service's body](#typealiases-in-generic-types) that a message gives or
  takes is `IntPool.Idx`, as a method's is. Those spawned through two typealiases of one instance do not merge: a
  conditional of them is **E2028**, a `match`'s arms or a store **E3005**, until `h as Pool.handle with Count` writes the
  type of neither. So are those of two typealiases that write different brands for an argument of the service
  (`Box with Xs`, `Box with Ys`). A service of which neither holds has nothing to tell apart, so its handles are one,
  whichever typealias they were spawned through. A typealias that names a handle (`typealias AHandle = Pool.handle with Count`) is a
  brand like any other, which a spawned handle fits where its service's arguments have the brands that the typealias writes.
- A field read and a `match` payload binding wear the alias the field or payload was declared with, as its declaring file resolves it: with `held(v Xs)`, the
  binding `v` in `held(v) then …` is an `Xs`.
- A bare reference that reaches two `export`ed declarations, with none in the reading file's directory or
  the root, is ambiguous: an error, resolved by qualifying with the directory namespace.
- A diagnostic names each type as source would qualify it: the standard library's as `stdlib.Name`,
  another directory's as `dir.Name`, the root's bare. In the two sides of one mismatch, each
  part spelled as its counterpart is told apart, however the rest of the sides read: by its module (`stdlib.Byte`, `dir.Byte`, the root's bare), by
  `(declared in <file>)` where two files of one module declare it, by the declaring function or type for a type parameter
  (for example, `T (type parameter of 'convert')`), and by `(built in)` for a compiler-provided type, so
  `'__ManagedMemory with stdlib.Byte'` stands beside `'__ManagedMemory with Byte'` and beside `'__ManagedMemory (the view of Bytes)'`. A slice of an array is always named as the
  view (`ArrayView with Int`), never by the alias of the array it was cut from. The same rule applies inside
  generic arguments and function signatures. For example, if a program declares its own `Count`, a diagnostic
  can show `clientOf(message Api.Message) returns Count` beside the required
  `clientOf(message Api.Message) returns stdlib.Count`. A view of a buffer prints as
  `__ManagedMemory with <element>`, noted `(the view of 'Name')` where two views read alike.
- The base of a generic-instance alias is read as [Generic Types](#generic-types) says: a directory-qualified
  base (`typealias Good = lib.Pair with (Integer, Integer)`) names that directory's type, and a bare base that a
  `typealias` wins for the reading file is **E2055**.
- Casting to a **different** instance (`Array with Byte` to `Array with Integer`) is **E3131**: the
  elements have different layouts, so build a new container instead. A cast between two instances whose
  elements are same-named declarations of one layout — the same underlying type, range and domain;
  `implements` aside — re-brands the container in place.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias Handler = function(Integer) returns Integer

typealias Callback = function(Integer) returns Integer

function runHandler(f Handler) returns Integer
	return f(10)
end 'runHandler'

function runCallback(f Callback) returns Integer
	return f(20)
end 'runCallback'

function main() returns ExitCode
	let addThree = function(n Integer) gives try n + 3 otherwise 0
	print("{runHandler(addThree)} {runCallback(addThree)}\n") // 13 23
	return 0
end 'main'
```

### Typealiases in Generic Types

A scalar alias (an `int` or `float` range, or `bits(n)`) declared inside the body of a generic type, or of an
extension of one, is a type that every instance has, and its values carry the instance they came through: a
value of `IntPool.Idx` does not fit a place of `NamePool.Idx`, **E3005**, until `as NamePool.Idx` casts it. A
value that came through no instance (a literal, or a cast to the bare `Pool.Idx`) fits every instance:

```maxon
typealias Small = int(0 to 100)

type Pool uses T
	export typealias Idx = int(0 to 15)
	export var item as T
	export var slot as Idx

	static function create(consumes item T, slot Idx) returns Self
		return Self{item: item, slot: slot}
	end 'create'

	function slotOf() returns Idx
		return self.slot
	end 'slotOf'

	function moveTo(mutates self, next Idx)
		self.slot = next
	end 'moveTo'
end 'Pool'

typealias IntPool = Pool with Small

typealias NamePool = Pool with String

function main() returns ExitCode
	let ints = IntPool.create(7, slot: 3)
	var names = NamePool.create("a", slot: 0)
	names.moveTo(2 as Pool.Idx)
	names.moveTo(ints.slotOf() as NamePool.Idx)
	return 0
end 'main'
```

<!-- within:
typealias Small = int(0 to 100)

type Pool uses T
	export typealias Idx = int(0 to 15)
	export var item as T
	export var slot as Idx

	static function create(consumes item T, slot Idx) returns Self
		return Self{item: item, slot: slot}
	end 'create'

	function slotOf() returns Idx
		return self.slot
	end 'slotOf'

	function moveTo(mutates self, next Idx)
		self.slot = next
	end 'moveTo'
end 'Pool'

typealias IntPool = Pool with Small

typealias NamePool = Pool with String

...
-->
```maxon error
function main() returns ExitCode
	let ints = IntPool.create(7, slot: 3)
	var names = NamePool.create("a", slot: 0)
	names.moveTo(ints.slotOf()) // E3005: argument type mismatch for 'next': expected 'NamePool.Idx', got 'IntPool.Idx'
	return 0
end 'main'
```

A typealias of an instance names every typealias of its generic type at that instance, in a type and at the head of an
expression: where `Pool uses T` declares `typealias Items = Array with T`, `IntPool.Items` is `Array with Small`, what `Items`
is inside `Pool with Small`. A member that is not scalar carries no instance of its own, so `IntPool.Items` and the `Items` of
another alias of the same instance are one type. Its parts have the brands that the instance writes, as those of a field of
that type do: where `typealias YsPool = Pool with Ys` and `Ys` is a typealias of an array, an element of `YsPool.Items` is a
`Ys`, and a value of another typealias of that array type goes into one only with `as` (**E3005**). Through the generic type's bare name such a member would be over parameters
that nothing names: `Pool.Items` is **E2015**.

```maxon
typealias Small = int(0 to 100)

type Pool uses T
	export typealias Items = Array with T
	export var held as Items

	static function create() returns Self
		return Self{held: Items.create(0)}
	end 'create'
end 'Pool'

typealias IntPool = Pool with Small

function count(items IntPool.Items) returns Count
	return items.count()
end 'count'

function main() returns ExitCode
	var ints = IntPool.Items.create(0)
	ints.push(7)
	var pool = IntPool.create()
	pool.held = ints.clone()
	print("{count(pool.held)}\n")
	return 0
end 'main'
```

A ranged alias declared in a type or extension body is a nominal type by the same rule as a file-scope
one: a value of any other alias, over the same range or not, crosses into it with a cast.

A type has one member of each name. When two `extension` bodies of the program declare the same nested
typealias for one type, in one file or two, over one instance or two, and for each conformer of an
[interface extension](#interface-extensions) that both reach, the later declaration is
**E3061**, naming the file of the one kept: the
declaration in the file whose absolute path, with `/` separators, sorts first byte by byte, and within a file
the one written first. A conditional extension declares the member only for the conformers its `where`
clause admits, and only the program's own extensions are compared.

A `type` or `interface` body declares each nested typealias once: a second declaration of the name in the
same body, whatever its form (generic instance, ranged, function or tuple), is
**E3061** at its name.

Inside the `type` or `extension` body that declares it, a nested typealias is spelled by its bare name in a
type position, a static call (`Items.create()`) and a construction (`Items from [ ... ]`) alike. Inside the
declaring type it shadows a file-scope typealias of the same name at each of them.
Outside the body, the typealias is spelled `Owner.Alias` at each of those positions, a type, a static call
(`Outer.Items.create(2)`) and a construction alike, and an interface extension's typealias is spelled through a
conformer (`Digits.Items`), at that conformer's binding.

A nested typealias follows the rule a method does (see [Static Methods](#static-methods)). An `extension` of a
type that declares a nested typealias the type's own body declares is
**E3061** at the extension's declaration, in any file and
for a standard-library type too, where the program can name the library's ([Visibility](#visibility)). An [interface extension](#interface-extensions)'s nested typealias is a
default: a conforming type whose body declares the same member keeps its own, and the extension's methods,
compiled for that type, read it.

A nested typealias that an `extension` declares under the name of one an `extension` of a lower
[layer](#bare-names-and-ambiguity) also declares for the same type (`Array.ElementArray`, `Array.SortComparator`,
`Iterable.ElementTransform`) is a separate member, one per declaring layer. An extension body, in every file,
spells the bare name for the member its own layer declares, else for the one the nearest layer below it
declares, and callers of a method see the member that method's layer reads; the library's bodies and methods
keep the library's member. Two layers' members that are different types stay different types: a value of one
where the other is expected is **E3005**. A member without
a visibility modifier is spelled from its declaring directory only: an extension body in another
directory naming it is **E3008**.

A per-instance **function** alias is unbranded: it spells the shared body's signature over the type's own
parameters. `Array.sortBy` takes an `Array.SortComparator`, so a field declared with your own `typealias RowComparator =
function(Row, Row) returns Ordering` passes straight through: `rows.sortBy(self.compare)` compiles with no
cast and no wrapping closure.

---

## Composite Types

A `type` declares a record with named fields and methods. A value of a type is a heap record with one owner (see
[Memory Model](#memory-model)), except a [record of words](#records-of-words), which is held in place.

### Declaration

```maxon
typealias Coord = int(i64.min to i64.max)

type Point
	export var x as Coord
	export var y as Coord

	static function create(x Coord, y Coord) returns Point
		return Point{x: x, y: y}
	end 'create'
end 'Point'

function main() returns ExitCode
	let p = Point.create(10, y: 20)
	print("{p.x}, {p.y}\n")
	return 0
end 'main'
```

- `var` fields can be reassigned after construction; `let` fields cannot (**E2013**, `'version' is a let field
  and cannot be reassigned`). A `let` field is a read-only place: `self.columns.push(x)` on a `let columns`
  array is **E2013** too (see [`let` Is a Read-Only Place](#let-is-a-read-only-place)); declare it `var`. It is
  read-only however it is reached, through a method that lends it included (see
  [Returning a Borrowed Place](#returning-a-borrowed-place)).
- A field without a default names its type after `as` (`var x as Coord`); a field with a default takes its
  type from the default (see [Required Field Initialization](#required-field-initialization)). The type is an
  alias, `bool`, a type, or another named type — a bare `int` or `float` is refused. A default may name any type of
  the module, whichever is declared first, and the ones the compiler makes for a service
  (`var kind = Calc.request.unionCases.add`, `var error = Calc.add.awaitError.serviceStopped`).
- **An unmarked field is visible to its type's declaring directory**:
  a method of another type, a free function and an `extension` written there all read and write it. Reading
  or writing it from any other directory, a subdirectory included, is **E3014** (`field 'Box.v' is not exported`).
- A type may contain itself, directly or through other types, whenever a value of it can exist
  ([Recursive Types](#recursive-types)); `var next as Node` inside `Node` is **E4014**.

### Construction

A type literal `Point{x: 1, y: 2}` — or `Self{...}` — is legal only inside the type's own body. Code elsewhere
constructs through a `static` factory, which is where invariants are established. A literal outside the
type is **E3076** (`type 'Point' can only be constructed from within its own methods; use a static factory
method instead`).

### Required Field Initialization

Every field must have a value when a record is constructed. A field is initialized when:

1. **The declaration supplies a default**, evaluated each time a literal omits the field, after the fields that
   the literal writes. The field's type
   comes from the default, which takes one of three shapes:
   - a `true`/`false` literal (`bool`) or a string literal (`String`): `var enabled = true`;
   - `Type.member` or `Type.member(...)` — an enum case or a static factory — typed `Type` and checked
     against it: `var level = Priority.low`, `var items = IntArray.create(0)`. `Type` is a name or
     `Owner.member` that names a type (`var items = Catalog.Items.create(0)`). Where the member is a `static let`
     (`var width = Self.width`), the field's type is the one the static's value is written with: these shapes, or a
     record literal. A static of another module, or one whose value has none of them (`Self.width + 1`), takes a
     cast, `Self.wider as Tally`;
   - an expression whose outermost node is a cast, typed by the cast: `var count = 0 as Tally`,
     `var span = NoSpan as SpanId`, `var total = (1 + 2) as Tally`.

   A number has no type of its own, so `var count = 0` is **E2004**, as is any other default, such as a
   bare global (`var span = NoSpan`) or `1 + 2 as Tally` (whose outermost node is the `+`). A field declares
   its type after `as` only when it has no default: `var count as Tally = 0` is **E2010**. A cast that gives
   the field its type is legal even on a value that already has it (`NoSpan as SpanId`).
2. **The literal supplies it**: `Counter{value: 5}`. A supplied value always wins over the default.
3. **A static factory assigns it** with `self.field = expr` on every path before `return Self{}` (or the
   type's own literal).

A literal that leaves a field uninitialized is **E3086**, listing the fields.

```maxon
typealias Tally = int(0 to u64.max)

type Counter
	export var value as Tally
	export var version = 0 as Tally

	static function create(initial Tally) returns Self
		self.value = initial // rule 3
		return Self{} // version comes from its default
	end 'create'
end 'Counter'
```

Rule 3 requires **definite assignment**: a write on only one branch of an `if`, or only inside a loop body,
does not count.

### Methods

Methods are declared inside the type body. Inside a method, fields and sibling methods are reachable by
bare name; `self` names the receiver explicitly.

```maxon
typealias Coord = int(i64.min to i64.max)

type Point
	export var x as Coord
	export var y as Coord

	static function create(x Coord, y Coord) returns Point
		return Point{x: x, y: y}
	end 'create'

	function add(other Point) returns Point throws ArithmeticError
		return try Point.create(x + other.x, y: y + other.y)
	end 'add'

	function manhattan() returns Coord throws ArithmeticError
		return try magnitudeOf(x) + magnitudeOf(y) // sibling call: self.magnitudeOf(x)
	end 'manhattan'

	function magnitudeOf(v Coord) returns Coord throws ArithmeticError
		return v if v >= 0 else try -v
	end 'magnitudeOf'
end 'Point'

function main() returns ExitCode
	let p = try Point.create(3, y: -4).add(Point.create(1, y: 1)) otherwise panic("overflow")
	print("{try p.manhattan() otherwise 0}\n") // 7
	return 0
end 'main'
```

- An unmarked method is visible to its declaring directory, like a top-level declaration; its
  visibility does not inherit from the type's. Calling it from another directory is **E3008**.
- A local declaration inside a method (a `let`/`var`, parameter, pattern binding or loop variable) may not
  reuse a field's name (**E3006**).
- `self` cannot be bound by any declaration (**E2051** / **E2010**).

### Static Methods

A `static function` belongs to the type rather than an instance. It has no `self` and is called as
`Type.method()`. Factories are static methods.

| | Instance method | Static method |
|---|---|---|
| Declaration | `function name()` | `static function name()` |
| Receiver | `self` (implicit) | none |
| Call | `value.name()` | `Type.name()` |

An instance method called with no receiver is **E3193**:
a bare call to it from a static method or a file-scope initializer, or
`Type.name()` with no arguments. `Type.name(value, …)` calls it on `value`.

A type has one [namespace for its members](#one-declaration-per-name). For example, a field named
`count` rules out a `static let count` and a method `count()`, even in an extension in another module.
An [interface extension](#interface-extensions)'s method is a default. A conforming type may declare
its own method of that name, and its values call that one.

### Static Fields

`static let` declares one constant per type, read as `Type.name`:

```maxon
typealias Byte = int(0 to u8.max)

type Limits
	static let MAX_COUNT = 1000
	static let SEPARATOR = 61 as Byte
end 'Limits'

function main() returns ExitCode
	print("{Limits.MAX_COUNT} {Limits.SEPARATOR}\n") // 1000 61
	return 0
end 'main'
```

A `static` member is a function or a `let`: `var` after `static` is a syntax error. State a function updates
belongs in a local `var` passed to a `mutates` parameter, in a field of a value the caller holds, or in a
[service](#services--spawn).

- A static field needs an initializer. Assigning to a `static let` is **E2013**; naming a static the type
  does not declare is **E2073**.
- An initializer is a value known before the program runs, read as though written inside the type's body: a
  literal, an array or map literal, `Type from [...]`, another constant, or a struct literal of the enclosing
  type. It **calls nothing but a literal factory**, as a top-level `let`'s does
  ([Constant Data](#constant-data)): `static let origin = Point.create(1)` is accepted where `create` is one
  `return Self{...}`. Any other call, of a `create` that does more among them, is **E3220**, and a call in the
  initializer of a scalar static is **E2045**. A closure literal's body is not part of the initializer, since it runs only
  when the closure is called, but what it names is read for the cycles below
  ([Top-Level Bindings](#top-level-bindings)). A struct literal of *another* type is **E3076**.
- **A `static let` is image data, laid down before `main`.** Nothing runs to build it, whether or not the field is
  ever read, and an initializer that reads another static follows it in dependency order, whatever the
  declaration order. Initializers that depend on each other in a cycle, or one that reads its own field, are **E2012**. Its
  bytes sit in read-only memory as one copy that every function and thread reads, and it is constant data (see
  [Constant Data](#constant-data)); `.clone()` gives a copy that can be changed.
- A static declared in `stdlib/` is kept only when reachable code reads it; one nothing reads is not emitted,
  and neither is its initializer.
- A static field is a top-level binding whose name carries the type as a qualifier, so what its initializer
  may reach follows the [Top-Level Bindings](#top-level-bindings) rules: a `spawn` in a global initializer is
  **E3220** like any call.
- A `static let` of a generic type whose value names a type parameter (`sizeof(T)`) is one value for each instance,
  read through an alias of the instance (`Items.width`); through the generic type's own name it is **E2056**. Any
  other is one value, read through the type.
- A `let` without `static` in a type body is an ordinary field with a default.

### Recursive Types

A type may contain itself, directly or through other types, whenever a value of it can exist:

```maxon
typealias Amount = int(i64.min to i64.max)

union Tree
	leaf
	node(left Tree, value Amount, right Tree)
end 'Tree'

union NextTask
	finished
	queued(task Task)
end 'NextTask'

type Task
	export var name as String
	export var next as NextTask

	static function create(consumes name String, consumes next NextTask) returns Self
		return Self{name: name, next: next}
	end 'create'
end 'Task'

function sum(t Tree) returns Amount
	return match t 'tree'
		leaf gives 0 as Amount
		node(left, value, right) gives try sum(left) + value + sum(right) otherwise panic("overflow")
	end 'tree'
end 'sum'

function main() returns ExitCode
	let tree = Tree.node(Tree.node(Tree.leaf, value: 1, right: Tree.leaf), value: 2, right: Tree.leaf)
	let todo = Task.create("write", next: NextTask.queued(Task.create("ship", next: NextTask.finished)))
	print("{sum(tree)} {todo.name}\n") // 3 write
	return 0
end 'main'
```

A value is made of values that already exist, so which types have one follows from their parts:

| Type | A value of it can exist when |
|---|---|
| a number, `bool`, `String`, an enum with a case | always |
| an `Array`, `Map`, `Set`, `List`, a view, a `FixedArray` sized at run time | always: it may be empty |
| an interface value, a function value, a service handle, a promise, a type parameter | always |
| a record, a tuple | every field's type has a value; a default does not help |
| a union | some case has a value for each of its payloads |
| `frozen with T`, `FixedArray with N T` (N of 1 or more), `SideTable with (K, T)` | `T` has a value |
| a typealias | the type it names has a value |

A type that no value can exist of, because making one needs another of it first, is **E4014**, reported once for each
such cycle with the path back to the type:

```maxon error
type Node // E4014: no value of 'Node' can exist: making one needs another first (via Node → next: Node)
	export var next as Node
end 'Node'
```

Hold it in a union that has a case without it, as `NextTask` does for `Task`, or in an `Array`. A type that only needs a
refused type, or a union with no case, is on no cycle and is not refused. A generic type is judged once, at its
declaration, and one that holds itself over a larger type argument each time is **E3184**.

**Depth.** A list of any length is freed and cloned in constant stack: where values are linked by a field, a tuple
element or a union payload, the drop and the `clone()` loop on the last part that leads back to the type. Every other way
down takes a stack frame for each level: a tree's other children, and whatever is held through an array, an interface
value or a closure. So a tree millions of levels deep along another side, or a chain that long through arrays, ends in
`panic: stack overflow` when it is freed or cloned. On WebAssembly the stack is far smaller, and a few thousand levels
fill it.

### Equality and Copying

- `a == b` and `a != b` on two records call the type's own `equals(other)` method, which must return `bool`.
  Two values of one generic instance (`Box with Score`) compare the same way, through the generic type's
  `equals`. Declaring `implements Equatable` is not required. A type with no `equals` cannot be compared:
  **E3005** (`cannot compare two values of 'Box' with '==': 'Box' declares no 'equals', ...`, naming the type); an
  `equals` that does not return `bool` is **E3005** too (`Operator '==' dispatches 'Box.equals', which returns 'String' ...`).
  Ordering (`<`) on records with no usable `compare` is refused as `cannot compare Box with Box`.
- `a == b` on two arrays of one type compares them element by element, through the element's own `equals`.
  It needs an element that is `Hashable` and `Equatable` (**E4006** otherwise).
- A type whose fields are all cloneable gets `clone()` automatically, producing an independent deep copy
  (see [Memory Model](#copies-clone)).

### Records of Words

A `type` whose every field is a scalar (an integer, a float, a `bool`, a `bits(n)` pattern, a payload-free enum, or a
union held as its number, `bool` or enum with no box in at most 8 bytes, see [Representation](#representation)) or such a
record, and which declares no destructor, is a **record of words**. It is held in place: as a local, a parameter, a
result, a field or an array element it allocates nothing. The compiler infers it; there is no annotation. A union held in
two words, such as one of a `float` and a case with no payload, is not such a field: a record that has one is not a record
of words.

```maxon
typealias Half = int(0 to u32.max)

type Pair
	export let lo as Half
	export let hi as Half

	static function create(lo Half, hi Half) returns Pair
		return Pair{lo: lo, hi: hi}
	end 'create'
end 'Pair'

function main() returns ExitCode
	let p = Pair.create(7, hi: 9)
	print("{p.lo} {p.hi} {sizeof(Pair)}\n")
	return 0
end 'main'
```

```stdout
7 9 8
```

- `sizeof` is 8: each field takes 4 bytes.
- A field's range is checked where the value arrives, as for any record.
- In all else it is a record: it has one owner and moves, `clone()` copies it, and `==` calls the type's own
  `equals`.

### Interfaces

An interface lists method signatures a type promises to provide. One with a requirement that is `static` or names
`Self` only bounds a type parameter: it is never the type of a value (**E3905**).

```maxon
typealias Tally = int(0 to u64.max)

interface Shape
	function area() returns Tally
end 'Shape'

type Square implements Shape
	export let side as Tally

	static function create(side Tally) returns Self
		return Self{side: side}
	end 'create'

	function area() returns Tally
		return try side * side otherwise 0
	end 'area'
end 'Square'

function describe(item Shape) returns String
	return "area {item.area()}"
end 'describe'

function main() returns ExitCode
	print("{describe(Square.create(3))}\n") // area 9
	return 0
end 'main'
```

- A type lists every interface it conforms to: `type Foo implements A, B`. An `enum` or a `union` declares
  conformance the same way and on the same terms — see
  [Enum Interface Conformance](#enum-interface-conformance). A missing or mis-typed method is **E3016**.
- A method with type parameters of its own meets no requirement (**E3016**), whether the type declares it or an
  extension of an interface adds it: only a call written out gives those parameters, from its arguments and result.
- A requirement's parameter and return types are matched as declared: a typealias is its own type, and a
  typealias of a generic instance is a [brand](#generic-instance-and-function-type-aliases-are-brands), so
  `make() returns IntArray` is not met by `make() returns Other` over the same instance (**E3016**). A call
  through an interface value or a `where` constraint checks each argument against the requirement's
  declared type as a direct call does (**E3005**), and its result carries the requirement's typealias.
- `Self` in a requirement means the conforming type.
- A requirement may be `static function`; the conforming type provides it as a static method.
- `interface Derived extends Base` inherits `Base`'s requirements; a type implementing `Derived` provides
  both, and satisfies parameters typed `Base`.
- A requirement reads its receiver unless it says `mutates self` (or `consumes self`), and takes its parameters
  with the conventions it writes. A conformer must declare the same conventions (**E3016**).

**Interface-typed parameters, returns and fields.** An interface can be used as a type, as `describe`
does above: a parameter typed `Shape` accepts any conforming type, `enum` and `union` conformers
included, a function may return an interface,
and a field may hold one. A function that returns an interface may `return match …` with a different
conformer in each `gives` arm. A struct literal (`Self{shape: Square.create(3)}`) or an assignment
(`self.shape = Strip.create(5)`) stores a conforming value straight into such a field, exactly as passing it
to a `Shape` parameter would; assigning a different conformer releases the one the field held. A value that
does not conform is **E3005**, and a conformer whose associated-type binding contradicts the field's
`with` clause is **E3127**. Where the compiler can see the concrete type, calls dispatch statically;
otherwise they dispatch through a witness table at run time. A record holding such a field is cloneable
on the terms [Explicit Cloning](#copies-clone) states.

**The standard interfaces** (declared in the standard library):

| Interface | Requirement |
|-----------|-------------|
| `Equatable` | `function equals(other Self) returns bool` |
| `Hashable` | `function hash() returns HashValue` |
| `Comparable` | `function compare(other Self) returns Ordering` |
| `Cloneable` | `function clone() returns Self` |
| `Stringable` | `function toString() returns String` |
| `FormattedStringable` | `function toString(format String) returns String` |
| `Error` | none — a marker for thrown values |
| `Iterable uses Element, Iter` | `function createIterator() returns Iter throws IterationError` |
| `Parsable` | `static function fromString(input String) returns Self throws ParseError` |

A type used in string interpolation needs a `toString()` method; one used with a format specifier
(`{value:spec}`) needs `toString(format String)`. A type declares `toString` once, so it implements
`Stringable` or `FormattedStringable`. A `toString` that takes `mutates self` changes the interpolated value, which
must be one that may change, as for the written call `{value.toString()}`. One that takes `consumes self` is
**E3187** there. One that returns a borrowed place (`returns borrowed String`) lends its text until the string is built,
so a later part that changes or moves the value is **E3186**, as it is after the written call. The method may also be one that
an extension adds: to the type, to an interface that the type implements, or to the interface that bounds a type
parameter or that the value is held as.

An enum, a union, a number, a `bool`, a `Character` and a `String` are written by the interpolation itself, whatever `toString`
their type has: `"{color}"` is the name or the raw value of the case, and `"{color.toString()}"` calls the method. A value whose type is a
type parameter, or which is held as an interface, calls the `toString` that its bound or its interface gives, an enum's too.

### Hashable and Hasher

A type used as a `Map` key or `Set` element implements `Hashable` and `Equatable`:

```maxon
typealias Score = int(i64.min to i64.max)

type Cell implements Hashable, Equatable
	export let row as Score
	export let col as Score

	static function create(row Score, col Score) returns Self
		return Self{row: row, col: col}
	end 'create'

	function hash() returns HashValue
		var hasher = Hasher.create()
		hasher.combine(row.hash() as HashDigest)
		hasher.combine(col.hash() as HashDigest)
		return hasher.finalize()
	end 'hash'

	function equals(other Self) returns bool
		return row == other.row and col == other.col
	end 'equals'
end 'Cell'

typealias CellNames = Map with (Cell, String)

function main() returns ExitCode
	var names = CellNames.create()
	names.upsert(Cell.create(1, col: 2), value: "b1")
	let found = try names.get(Cell.create(1, col: 2)) otherwise "missing"
	print("{found}\n") // b1
	return 0
end 'main'
```

Payload-free enums are `Hashable` and `Equatable` automatically; unions are not (see
[Unions](#comparing-union-values)).

The `hash()` of an integer, a float, a `String`, a `Character` or an `Array` is a seeded fold, and a type's own
`hash()` folds its fields with the standard library's [`Hasher`](STDLIB_REFERENCE.md#hasher), as `Cell`'s does.
Every process draws its own seed at startup, so such a hash value is a property of one process: it differs
between runs, and a `Map`'s or `Set`'s iteration order with it. A digest the program keeps is a
[`KeyedHasher`](STDLIB_REFERENCE.md#keyedhasher) fold from a `HashSeed` of its own, and a value that must be
the same in every process is a SHA-256 digest (`sha256`).

```maxon
function main() returns ExitCode
	let seed = HashSeed.random()
	var a = KeyedHasher.create(seed)
	a.combineBytes("ab".toByteArray())
	a.combineBytes("c".toByteArray())
	var b = KeyedHasher.create(seed)
	b.combineBytes("abc".toByteArray())
	let again = KeyedHasher.combinedBytes(KeyedHasher.combinedBytes(KeyedHasher.empty(seed), bytes: "ab".toByteArray()), bytes: "c".toByteArray())
	print("{a.finalize() == b.finalize()} {a.finalize() == again}\n") // false true
	return 0
end 'main'
```

Each step's state seeds the next, so the steps are delimited: `"ab"` then `"c"` reaches a digest apart from
`"abc"`. `KeyedHasher.empty(seed)` and `KeyedHasher.combinedBytes(state, bytes:)` are the same fold as pure
functions.

### Parsable

`Parsable` is the interface for types that parse themselves from text. `int`, `float`, `float32` and `bool` provide
`fromString`, which throws `ParseError.invalidFormat`:

```maxon
function main() returns ExitCode
	let n = try int.fromString("42") otherwise 0
	let f = try float.fromString("2.5") otherwise 0.0
	print("{n} {f}\n") // 42 2.5
	return 0
end 'main'
```

A type conforms with a static `fromString` that throws an error type:

```maxon
typealias Cents = int(0 to i64.max)

type Money implements Parsable
	export let cents as Cents

	static function fromString(input String) returns Self throws ParseError
		let value = try int.fromString(input)
		if value < 0 'negative'
			throw ParseError.invalidFormat
		end 'negative'
		return Self{cents: value as Cents}
	end 'fromString'
end 'Money'
```

A `fromString` that does not throw `ParseError` is **E3016**.

### Initializing From Literals

A type can be written from a string literal with `Type from "…"`, which calls its
`static function init(value String) returns Self`. The type must declare the conformance, in its
declaration or in an extension that the module sees, and either may declare the `init`:

| Interface | Literal | Requirement |
|-----------|---------|-------------|
| `InitableFromStringLiteral` | `T from "text"` | `static function init(value String) returns Self` |

`from` takes a string literal (`Type from 'c'` is **E3005**) with nothing interpolated (**E3971**). Where a type written
with `from` is wanted, a bare literal is refused with a message that ends in the spelling that writes it, as
`write 'Wrapper from "hello"'`.

```maxon
type Wrapper implements InitableFromStringLiteral
	export let value as String

	static function init(consumes value String) returns Wrapper
		return Wrapper{value: value}
	end 'init'
end 'Wrapper'

let greeting = Wrapper from "hello"

function main() returns ExitCode
	print("{greeting.value}\n")
	return 0
end 'main'
```

`Type from "…"` is also allowed as a module-level initializer. Using it on a type without the conformance is
**E3005** (`Type 'Wrapper' does not conform to InitableFromStringLiteral`), and so is an `init` that takes anything but
a `String`. An `init` that throws makes `Type from "…"` throw, as the written call would: it needs a `try` (**E3057**).

The standard collections accept bracketed literals: a plain `[1, 2, 3]` is an `Array`, `["a": 1]` is a
`Map`, and `Array`, `Set`, `List` and `FixedArray` aliases take `Alias from [ ... ]`, for example
`CharSet from ['a', 'e']`; the alias states the element type, and a `FixedArray` alias's literal must write
exactly as many elements as the alias holds (a [runtime-sized](#runtime-sized-fixed-arrays) alias holds
as many as its literal writes). When that element is itself an array alias, each element is a
value of it: another `Alias from [ ... ]`, a bare `[ ... ]` that takes its element type from the alias, or
a local of the inner alias — `Rows from [Ints from [1, 2], [3], row]` over `typealias Rows = Array with
Ints`. `Set` and `List` take the literal itself, under the bare name or an alias: an `Array` value after `from`
(`Set from names`) is **E3005**, and a set or list is filled from one by inserting or appending each element.
An `Array` or `FixedArray` alias head takes an array literal. A type that declares `implements InitableFromArrayLiteral with
Element` takes `Type from [ ... ]`, which is `Type.init(value ElementArray)` over the literal:

```maxon
typealias Digit = int(0 to 9)

typealias DigitArray = Array with Digit

typealias Number = int(0 to i64.max)

type Digits implements InitableFromArrayLiteral with Digit
	export var value as Number

	static function init(digits DigitArray) returns Self
		var total = 0 as Number
		for d in digits 'each'
			total = try total * 10 + d as Number otherwise panic("overflow")
		end 'each'
		return Self{value: total}
	end 'init'
end 'Digits'

function main() returns ExitCode
	let n = Digits from [4, 0, 7]
	print("{n.value}\n")
	return 0
end 'main'
```

### Generic Types

`uses` declares type parameters. A generic type is instantiated with `with`, in a typealias or where a type is
written (`Array with String`); a static is called through the typealias or through the bare name:

```maxon
typealias Integer = int(i64.min to i64.max)

type Box uses T
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'

	function get() returns borrowed T
		return item
	end 'get'
end 'Box'

typealias IntBox = Box with Integer

function main() returns ExitCode
	let b = IntBox.create(42)
	let inferred = Box.create("hi") // Box with String, from the argument
	print("{b.get()} {inferred.get()}\n") // 42 hi
	return 0
end 'main'
```

- Several parameters: `type Pair uses A, B`, instantiated `Pair with (Integer, String)`.
- A static called on the bare generic name infers the arguments from its parameters: a parameter written
  at a type parameter, or at an instance over one (`Array with T`, or the generic itself). A call whose result is
  written over a parameter that no argument fixes (`Holder.make()` declared `returns T`) has no type and is
  **E3162**; inside the generic's own body the enclosing instance types it.
- One compiled body serves every instantiation. A method learns how its type arguments are laid out and
  owned from the instance it is called on, and that includes instances the body composes over its own
  parameters — `Array with (Pair with T)`, `Box with (T, Integer)`. A closure uses what the function it is
  written in received.
- A `static function` learns it from the instance its call names: the typealias it is called through
  (`IntBox.create(42)`), the instance its arguments fix on the bare generic name, or, called from a method
  of the same generic, what that method received. This covers every static, whatever it returns, that
  needs its instance's layout, its `countof(Self)` or the tables of a `where` constraint, itself or through
  what it calls. A call that names no instance, from a function holding none to hand on, is **E3162** when
  the static needs an argument that nothing gives (below), and **E2015** when it needs the count.
- A generic type whose methods reach an instance of itself through an ever-growing type argument
  (`Node with (Pair with T)` inside `Node`) has no finite set of instances, and is **E3906** at the call that asks for one nested more
  than 16 levels deep. So is a method
  that widens such an instance to an interface (`Gen with T` returned as a `Sink` inside `type Wrap uses T`)
  when the instance's methods reach the enclosing type again: give the type argument a concrete type, or pass
  the value it wraps as a type parameter of its own.
- A concrete instance widened to an interface releases and clones through its own witness table whenever its
  type arguments change how it is released; a widening over the enclosing type's own parameter reads that table
  from the layout descriptor the enclosing instantiation hands down, so `Wrap with String` releases a
  `Gen with String` and `Wrap with Tally` a `Gen with Tally`.
- Wrong argument count is **E2056**; a bare `int` argument is **E2061**; a type argument to a non-generic
  type, or to an interface that declares no `uses`, is **E2055**. A `with` list names at most 64 type
  arguments; a longer one is **E2015**.
- A bare `float` or `float32` type argument is **E2062** (`Box with float`); a ranged alias of either,
  `FullRangeFloat` and `FullRangeFloat32` among them, is a type argument as any other. As the element of an `Array`
  or a `FixedArray` the bare word is **E2061**.
- A type argument may be an interface type (`Array with Named`, `Box with Named`, `Map with (String, Named)`):
  each element or field of that type is an interface value, which owns what it holds.
- An interface base's arguments bind its associated types instead, and one may be bound to an interface. A value
  whose conformance binds that associated type to another type, one that implements the interface, is put in it only
  where every requirement that names the associated type returns it as its whole result (**E2015**).
- A base may be written through the directory that declares it: `typealias Good = lib.Pair with (Integer,
  Integer)` instantiates the generic type `lib/` exports, and `Array with (lib.Pair with (Integer, Integer))`
  nests it as an argument. The qualifier names that directory's type whatever the bare name means in the
  reading file, so two directories that each declare a `Pair` are told apart by it, and each alias takes the
  type parameters of the one it names. A type the directory does not export is
  **E3008** at the base.
- A bare base is the declaration the bare name resolves to in the reading file (see
  [Bare Names and Ambiguity](#bare-names-and-ambiguity)). Where that declaration is a `typealias` — the file's
  own, a sibling file's in its directory, or the project root's — the base is an alias, which has no type
  parameters, and the `with` is **E2055** (`Type 'Pair' has no associated types`) even when another directory
  exports a generic type of that name. Write the qualified base (`a.Pair with …`) to name that type.

A generic type written where a type is written, without its type arguments, is **E2056**, inside another generic
type as outside it: name the instance with a typealias, `typealias Inner = Box with T`.

A static called through the bare name may fix only some of its type's parameters, and a message of a generic
service may be made where nothing names its instance: a parameter so left open has no type. A value of it moves,
drops, clones, is stored and is collected as any other. Code that needs the argument is **E3162**, at the use that
chose it rather than in the generic body: `sizeof` of the argument or the size of an array element of it, a call
through a bound on a value of it (an operator and an interpolation among them), and putting a value whose type
names it into an interface value, or recovering one as such a type. The use may be a static, a method or a free
function. Name the instance with a typealias that gives the parameter a type argument.

A message left open takes the instance of a message it is joined with. The parts of a literal, the branches of a
conditional, the arms of a `match`, a `try`'s result and its `otherwise` value, and the arguments of one type parameter
are joined whatever their order and depth, inside arrays, tuples, maps, function types and the arguments of any generic: an
instance that one part names types the open parts of the others, their payloads included
(`[BoolBox.Message.put(Tag.make()), Box.Message.put(Tag.make())]` is an array of `BoolBox`'s messages, in either order). A
message written after an instance names it wherever its payload mentions a type parameter, whatever the payload leaves
open; one whose payload mentions none is open. Parts that name two instances are refused, naming both (**E3005**; **E2028** at a conditional expression, **E3059** at a `try`). A
variable, field or collection that already holds open messages is not changed, and takes no message of an instance
(**E3005**). A closure written among the parts is typed by the result they join at; a variable that holds one is not.

### Where Clauses

`where` constrains a type parameter to conform to interfaces, which lets the body call their methods:

```maxon
typealias Code = int(i64.min to i64.max)

interface Digest
	function digest() returns Code
end 'Digest'

type Tagged uses T where T implements Digest
	export var item as T

	export static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'

	function itemDigest() returns Code
		return item.digest()
	end 'itemDigest'
end 'Tagged'
```

- Several interfaces on one parameter: `where T implements Hashable and Equatable`.
- Several parameters: `where K implements Hashable, V implements Cloneable`.
- An instantiation whose argument does not conform is **E3017** (`Type 'X' does not satisfy constraint
  'Digest' required by type parameter 'T' of 'Tagged'`). Each written `Base with Args` is judged once, where it
  is written: at a `typealias`'s name, at the base name of an instance written inside its arguments
  (`typealias Tallies = Array with (Map with (Unhashable, Tally))` reports at `Map`), at a literal, or at a bare
  generic name that the enclosing generic type binds. An alias used as an argument is judged only at its own
  declaration.
- `sendable` and `isolated` are **region bounds**: `where T implements sendable` admits a type argument whose values
  may cross between threads, a plain value (a scalar, `String`, `Character`, `cstring`, an enum, a record packed in a
  word), a service handle or `frozen with` data that can be shared and is not `noncopyable`; `where T implements
  isolated` admits a plain value, a service handle or a `noncopyable` type. The word is the bound whatever the program
  declares, so an interface of either name bounds nothing. A type parameter meets one only where its own type's `where`
  declares it. Each written `Base with Args` is judged against them at the sites above, a typealias that a body, an
  extension or a conformer gives (`Pool with Digits.Items`) included, and an argument that fails is **E3215** there. Only
  a generic type's own `where` writes one: a function's, a method's or an extension's is **E3215**.
- A region bound on an argument over an interface's associated type (`Pool with Item`, in the interface or in an extension of
  it) is judged for each conformer, where a module sees the conformer and the extension together. It is judged too at each
  call of a method that an extension adds, at the type the call's receiver binds `Item` to, with **E3215** at the call: for
  what the method writes, for the typealiases it names (a type written `Owner.member` names `Owner` too), and for the added
  methods it calls. Where methods call one another and a call among them passes a type argument on in another place than its
  own, or wrapped or replaced, what the called method holds over the changed types is judged at that call, where an
  associated type carries no bound. A `for` (its
  `createIterator`, `current` and `advance`), an interpolation (its `toString`) and a call written out are judged alike,
  whether or not the module that makes the call names the conformer's module. A failure already reported at the conformer is
  not reported again at a call on it. Bind `Item` to a value, a service handle or a `frozen with` type to meet `sendable`.
- A constraint can bind an associated type: `where S implements Cursor with E`.
- In the body, `T.member` reaches a member through the parameter, whatever top-level type or alias shares
  its spelling. A `static` requirement dispatches on a concrete type, so calling one through `T`
  (`T.make()`) is **E3116**, and naming one without its call is **E2078**. An instance requirement called
  through `T` (`T.id()`) and an undeclared member are **E2073**: call an instance requirement on a value of
  type `T`.

### Generic Functions

A free function or a `static` method declares type parameters with `uses` after its parameter list, and
constrains them with `where` at the end of the declaration line. So does an instance method of a type that has no type
parameters, and one that an [extension of an interface](#interface-extensions) adds, which a call on a value infers
beside what the receiver gives:

```maxon
typealias Score = int(0 to 100)

function larger(a T, b T) uses T returns T where T implements Comparable and Copyable
	if a > b 'first'
		return a.clone()
	end 'first'
	return b.clone()
end 'larger'

function main() returns ExitCode
	print("{larger(30 as Score, b: 70)} {larger("pear", b: "apple")}\n") // 70 pear
	return 0
end 'main'
```

In the examples below, the library union `Reading with T` carries a measurement in `value(figure T)` or a reason
such as `denied` in a case without a payload.

A call infers `T` from its arguments, whichever is written first:

- Arguments of one alias give that alias. An argument with no alias (a literal, arithmetic over literals)
  adopts the other arguments' alias. Two different aliases give their nearest common ancestor under
  [`implements`](#subtypes-with-implements), and two with none are **E3180**. Two
  [brands](#generic-instance-and-function-type-aliases-are-brands) of one type are **E3005**, two function types of one
  shape among them. All the arguments are joined at once: a value
  and an interface it implements give the interface, an enum beside an alias that holds its numbers, or beside values
  that share such an alias, gives the alias, and function values give a function type that takes what each of them
  takes. An interface value goes into no other interface. A float that no alias names, computed or chosen by a
  conditional, is fitted to the alias of the others where that holds it, and a character literal inside a literal beside
  integers is its code point, as in an array.
- A type that no alias names also takes the alias that the result needs where it goes, where that holds the value: a declared
  function, a closure, and a float that is computed or chosen by a conditional or a `match`. So
  `return Reading.value(double)` gives a `Reading with Step`, where `Step` is a function alias of the shape of `double`, and
  `return Array.filled(3, value: 3.5 if on else 0.5)` gives an `Array with Price`, where `Price` holds both numbers. A value
  of another alias keeps it, and the result is refused there (**E3005**). A call that returns `T` itself keeps the type of an
  argument that is no closure and no written number, and what it returns is converted where it goes:
  `exchange(held, value: function(n Count) gives n)` is of the type of `held`.
- Arguments that no one type holds are **E3180**, at the later written of two of them, the same two in every order; an
  argument that is wrong by itself is reported instead.
- A [frozen value](#frozen-values) given to a `let` parameter declared `T` is lent as `T`, so beside an owned value, or
  a literal, the call gives the owned type. Beside an owned value, a `consumes` or `mutates` parameter refuses a frozen
  one (**E3197**), and a frozen value inside an argument, as an element of a tuple or of an array, is refused
  (**E3005**). Arguments that are all frozen give the frozen type.
- A tuple, array or map literal adopts what the other arguments declare part by part, as a number does:
  `exchange(best, value: ("a", 1))` over a `best` of `(String, Score)` puts a `(String, Score)` there. Where no argument
  declares a type, the literals take the one that the result needs where it goes, and else what they have by themselves.
  A call that only literals fixed adopts it too: `Reading.value(5)` beside a `Reading with Score` is a `Reading with Score`.
- An argument that has no type by itself, a case with no payload (`Reading.denied`), a value built of one, or a closure that
  leaves out its parameters' types, takes the type of its parameter: the type the parameter is declared with where that
  names no type parameter, and otherwise the one that where the result goes gives it. So where a
  `Reading with (Reading with Score)` is taken, returned or assigned, `Reading.value(Reading.denied)` is one. Such an argument
  chooses no type argument: one that has a type by itself chooses as above, and the others are held to what it chose. This
  holds for every call that infers type arguments, a generic function, a static of a generic type and a case of a generic
  union.
- A type parameter binds a value of any type but one that holds a borrow, a view or an iterator (**E3927**). The parameter
  must occur in an argument type or the result type (**E3179**). The code of an extension of an interface is checked once for every
  type that implements it, one that holds a borrow among them, so a method there passes its own `self` to no type parameter
  (**E3927**): it calls what the interface declares on `self`, or its caller passes the value to the generic function.
- An inferred type that does not conform to a `where` interface is **E3017**.

A generic body is checked once, against its bounds, not once for each type. Every integer and float type, every
alias of one, `String`, `bool` and `Character` conform to `Equatable` and `Comparable` (see
[Primitive Conformances](#primitive-conformances)), and a record that implements `Comparable` is ordered by `<`,
`>`, `<=` and `>=` through its `compare`.

On a value of `T` the body reaches what the `where` interfaces declare, and what an extension of one of them adds,
and nothing else of the type behind it: another method is **E2015**, a `match` on the value **E3005**, and `"{a}"`
needs a bound that declares `toString` (**E3016**). What a bound gives is reached whatever its visibility, a closure
written inside the body included, because the caller granted the conformance by passing the type. So a generic
declared in another file, such as `Expect.equal`, accepts the caller's unexported type. A generic function is itself
visible like any function: an unmarked one called from another directory is **E3008**.

A generic function and a non-generic one of the same name in one directory are two declarations of one name
(**E3006**); name each its own.

A generic body is checked against the bound of `T` only, so it never reassigns a parameter declared `T`,
marked `mutates` or not (**E2013**, `'item' is a generic parameter and cannot be reassigned; return the new
value`); see [Parameter Passing](#parameter-passing).

A `var` of type `T` in a generic body owns its value and moves like any owned value of a concrete type
(see [Moves and Sharing](#moves)): `var b = a`, `let b = a` and `b = a` out of an owned `var a` move
it, and reading `a` afterwards is **E3102** at every instantiation. Read the new name,
bind from the original value again, or `clone()` where both names must stay live.

### Associated Types

An interface can declare associated types with `uses`; a conforming type binds them with `with`:

```maxon
typealias Slot = int(0 to u64.max)

typealias Score = int(i64.min to i64.max)

interface Container uses Element
	function at(index Slot) returns Element
end 'Container'

type Scores implements Container with Score
	export var base as Score

	static function create(base Score) returns Self
		return Self{base: base}
	end 'create'

	function at(index Slot) returns Score
		return try base + (index as Score) otherwise panic("overflow")
	end 'at'
end 'Scores'
```

Several associated types bind positionally: `implements Iterable with (Entry, MapIterator)`. A method
whose types disagree with the binding is **E3016**. A `with` that gives an interface another number of arguments than
its `uses` declares, none included, is **E2056**, and any at all where it declares none is **E2055**: an
interface with no `uses` takes no `with`. An interface that
takes the argument of the generic one it extends declares the parameter and passes it on, `interface
BidirectionalIterator uses Element extends Iterator with Element`, and a type that implements it implements the parent
at the same argument. A generic interface named bare after `extends` or `implements` is **E2056**, whatever the
interface that names it declares: `'Iterator' declares 1 type parameter(s) and is given 0: write 'Iterator with Element'`.

### Parameterized Existentials

An alias over an interface with its associated types bound — `typealias IntegerSeq = Seq with Integer` —
is a value type that holds **any** conforming value and dispatches at run time:

```maxon
typealias Integer = int(i64.min to i64.max)

interface Seq uses Element
	function current() returns Element
	function advance(mutates self) throws IterationError
end 'Seq'

type Upto implements Seq with Integer
	var pos as Integer
	let limit as Integer

	static function create(limit Integer) returns Self
		return Self{pos: 1, limit: limit}
	end 'create'

	function current() returns Integer
		return self.pos
	end 'current'

	export function advance(mutates self) throws IterationError
		if self.pos >= self.limit 'atTheLast'
			throw IterationError.exhausted
		end 'atTheLast'
		self.pos = self.pos + 1
	end 'advance'
end 'Upto'

typealias IntegerSeq = Seq with Integer

function total(mutates source IntegerSeq) returns Integer
	var sum = 0 as Integer
	for item in source 'walk'
		sum = try sum + item otherwise panic("overflow")
	end 'walk'
	return sum
end 'total'

function main() returns ExitCode
	var seq = Upto.create(4) as IntegerSeq
	print("{total(seq)}\n") // 10
	return 0
end 'main'
```

The `with` arguments are a claim checked against every conformer that reaches the existential; a conformer
binding the associated type differently is an error.

### The `Self` Type

Inside a type, interface or extension body, `Self` names the enclosing type. It is legal in signatures
(`returns Self`), in literals (`Self{...}`), and as the base of a member expression: `Self.create(…)`,
`Self.someCase`, `Self.MAX` mean exactly what the type's own name would. `Self` outside a type declaration
is **E2015**.

Inside `type Box uses T`, `Self` or `Box` written as a type argument is the instance over the type's own
parameters, `Box with T`. A member `typealias Peers = Array with Self` is therefore one type per
instantiation: an `IntBox`'s `Peers` is an `Array with IntBox` and is **E3005** where a `FlagBox`'s is
expected, and an element read out of it is a `Self`.

### Extension Targets

`extension Name` names a declared `type`, `enum`, `union` or `interface`, or a primitive. A name that
declares none of these is refused: an unknown name is
**E3011**, and a `typealias` is **E2015**, to be replaced
by the declaration it names. An extension of an `enum` or a `union` adds methods and may declare
`implements`; see [Enum Methods](#enum-methods). An extension of a type, an enum, a union or a primitive may add
`static function`s and `static let`s too.

The target is `int` or a name, with its module in front where another module declares the type, and takes no `with`: an
extension of a generic type extends every instance of it (`extension Array`), and a `where` limits its methods to the
instances whose type arguments meet it. A `with`, an `int(...)` range, a tuple, a function type or `Self` after `extension`
is a syntax error (**E2010**).

### Interface Extensions

`extension InterfaceName` adds methods to **every** type that conforms to the interface, with one
implementation:

```maxon
typealias Tally = int(0 to u64.max)

interface Shape
	function area() returns Tally
end 'Shape'

extension Shape
	function doubledArea() returns Tally
		return try self.area() * 2 otherwise 0
	end 'doubledArea'
end 'Shape'
```

- `self` is the conforming value; the extension may call any requirement of the interface, including one a
  conformer implements with an unexported function.
- Associated types resolve to each conformer's binding. A member may take or return an associated type a
  conformer binds to an interface: for that conformer the parameter or result is held at the interface,
  as in a plain function declared with it.
- Extensions of a parent interface apply to types conforming to a derived one.
- A `static let` in an extension of an interface is **E2015**: a static belongs to no value.
- An extension's member is a default. A conforming type that declares the member keeps its own, and so does
  a conforming type the compiler supplies the member to, which for a `type` is its `clone`. The compiler's
  member is the one every call reaches, whatever layer declares the extension and whatever layer declares
  the type. A conformer the compiler supplies nothing to takes the default. An `enum` and a `union` take the
  defaults as a `type` does, and the members the compiler supplies them outrank a default of the same
  name: the `hash` and `equals` of a payload-free enum that declares none of its own, and the
  [members read on the enum or union's name](#enum-properties): the lookups `fromName` and `fromRawValue` and
  the lists `allCases` and `allCaseNames`. Those are the compiler's alone: an enum that declares its own of
  any of the four, or a union that declares its own `fromName` or `allCaseNames`, as a method or a static let,
  in its body or in an extension, is **E3006**. A method, static let, field or nested typealias named
  `clone` also conflicts with the compiler's member.
  A lookup meets an interface's `static` requirement of its name when the requirement declares the lookup's
  signature, `static function fromName(name String) returns Self throws __EnumLookupError` (a raw value in
  place of the `String` for `fromRawValue`); a requirement of that name with any other signature is
  **E3016**, and so is a `static` requirement of a list's name, since a list is read and never called.

### Conditional Extensions

A `where` clause restricts an extension to conformers whose associated types satisfy it. With the `Seq`
interface above:

```text
extension Seq where Element implements Equatable
	function has(mutates self, target Element) returns bool
		for item in self 'loop'
			if item == target 'found'
				return true
			end 'found'
		end 'loop'

		return false
	end 'has'
end 'Seq'
```

`has` is available on an `Upto` because `Integer` is `Equatable`. Several constraints on one
parameter join with `and`: `where Key implements Hashable and Equatable`.

The method belongs to the conformers that satisfy the clause; calling it on any other is **E4006**, which
names the unmet constraint. A conformer that declares its own method of that name calls its own, whether
its binding satisfies the clause or not.

### Conditional Interface Conformance

An extension can also add a conformance under a condition:

```text
extension Array implements Hashable, Equatable where Element implements Hashable and Equatable
	function hash() returns HashValue
		// ...
	end 'hash'

	function equals(other Self) returns bool
		// ...
	end 'equals'
end 'Array'
```

Two conditional conformances of one type to one interface are **E3941**, even where their conditions only overlap. Two that reach
it through two interfaces that extend it are legal where they agree on its associated types, and **E3995** at the later where they
name one by two types, or by two typealiases of one type.

The constraint is checked wherever an instantiation is created: an explicit typealias
(`typealias IntArr = Array with Integer`), a bracketed literal (`[1, 2]`, `["a": 1]`), or a static factory
call on the bare generic name (`Box.create("hi")`). If `Integer` is `Hashable` and `Equatable`, `Array with
Integer` is too and can be a `Map` key; if not, an instantiation used where the conformance is required is
**E3017**.

### Extensions Over Primitives

`extension int`, `extension float`, `extension float32` and `extension bool` add methods to a primitive, and may
declare conformances. `float32` is a primitive of its own: what an `extension float` adds is no method of a float32,
and what an `extension float32` adds is none of a `float`. Inside, `self` is the value and `Self` the primitive: for `int`, the integer type of the receiver (a
`Port` where the method is called on a `Port`, so `other Self` takes a `Port` and `returns Self` gives one back). The body
is checked once for every integer type, so it compares `self`, writes it in an interpolation and converts it with `as`,
and takes no arithmetic on it (**E2004**): convert it first.

```maxon
typealias Integer = int(i64.min to i64.max)

extension int
	function doubled() returns Integer
		let value = try self as Integer otherwise panic("out of range")
		return try value * 2 otherwise panic("overflow")
	end 'doubled'
end 'int'

function main() returns ExitCode
	let n = 21
	print("{n.doubled()}\n") // 42
	return 0
end 'main'
```

A constant that a method is called on (`limit.toString()`), or that is boxed as an interface value, is a value of the
64-bit word its number takes: the signed word up to `i64.max`, the unsigned word past it. That word is the `Self` a method
of an extension of an interface binds, so with `let limit = u64.max - 5`, a `Self` parameter of such a method takes `limit`
and refuses `-1` (**E3005**).

A `hash`, `equals`, `compare`, `toString`, `clone` or `fromString` the primitive already has is
**E3006** at its name in such an extension; a member it
lacks, `hash` for `bool` say, is yours to declare. An extension body cannot declare stored `var`/`let` members
(**E2015**).

---

## Tuples

A tuple is a fixed-size, ordered group of values that may have different types. Tuples are written with
parentheses, both as values and as types.

```maxon
typealias Amount = int(i64.min to i64.max)

function sum(t (Amount, Amount)) returns Amount
	return try t.0 + t.1 otherwise 0
end 'sum'

function makePair(a Amount, b Amount) returns (Amount, Amount)
	return (a, b)
end 'makePair'

function main() returns ExitCode
	var t = makePair(0, b: 0)
	t.0 = 20
	t.1 = 22
	print("{sum(t)}\n") // 42
	let mixed = (42, "hello")
	print("{mixed.0} {mixed.1}\n") // 42 hello
	let (x, y) = makePair(10, b: 32)
	print("{x} {y}\n") // 10 32
	return 0
end 'main'
```

### Literals and Element Access

- `(a, b)` builds a tuple; a tuple has at least two elements. `(expr)` is just a parenthesized expression.
- Elements are read and written by position: `t.0`, `t.1`, `t.2`.
- A tuple type in a signature is a parenthesized type list: `(Amount, String)`. It can also be named:
  `typealias Span = (Amount, Amount)`.
- A tuple literal written where a tuple type is declared — a parameter, a field, a variable, a return, an
  element of a typed array literal, a `match` or ternary arm, or an element of an enclosing tuple — takes
  that type's element types, so a closure literal as an element takes the declared function type.
- Each element keeps its own alias, so a tuple type is its element aliases in order: `(Tally, Tally)` and
  `(Score, Score)` are two types even over one range, an element is checked against its alias's range,
  and an element of an unsigned alias stays unsigned through a parameter, a nested tuple or a destructuring.

### Destructuring Declarations

`let (a, b) = expr` and `var (a, b) = expr` bind each element to a new name. `_` discards an element:

<!-- within:
typealias Amount = int(i64.min to i64.max)

function makePair(a Amount, b Amount) returns (Amount, Amount)
	return (a, b)
end 'makePair'

function main() returns ExitCode
	...
	return 0
end 'main'
-->
```maxon fragment
let (first, _) = makePair(1, b: 2)
```

### Tuple Assignment

A tuple pattern on the left of `=` assigns to existing `var`s, and may declare new names in the same pattern:

<!-- within:
typealias Amount = int(i64.min to i64.max)

function makePair(a Amount, b Amount) returns (Amount, Amount)
	return (a, b)
end 'makePair'

function main() returns ExitCode
	...
	return 0
end 'main'
-->
```maxon fragment
var p = 0 as Amount
var q = 0 as Amount
(p, q) = makePair(1, b: 2) // both existing
(p, let r) = makePair(3, b: 4) // p existing, r newly declared
(q, _) = makePair(5, b: 6) // discard the second element
```

- A name without `var`/`let` must already be a `var`; a `let` target is **E2013**.
- The number of names must match the element count (**E3005**).

### Destructuring in For Loops

A `for` loop over tuples can destructure each one — a `Map` yields `(key, value)` pairs:

```maxon
function main() returns ExitCode
	let ages = ["ada": 36, "alan": 41]
	var total = 0 as Count
	for (_, age) in ages 'loop'
		total = try total + age otherwise panic("overflow")
	end 'loop'
	return 0
end 'main'
```

### Tuple Casts

`t as T` between two tuple types converts element by element, and each element converts exactly as
`element as T` would, with the same refusals and diagnostics. That covers an integer element fitting its
column's range, an integer element into a float column, a float element fitting a float column, an element
boxed into an interface or widened into an interface handle, a function element recast to another function
shape, an interface element recovered into a type that implements it, and a nested tuple element, which
converts the same way. So `(1, 2, big) as MyTriple` is **E3005** when the constant `big` is outside an
element's range, a value computed at run time can fail there (so it needs a `try`), and
`(Color, Wide) as (Wide, Wide)` is **E3009**, as `Color.green as Wide` is. A recovery fails with `CastError`
as the scalar recovery does, so it needs a `try`.

An element whose two types denote the same type, such as an alias spelled from two modules over one range,
only rebrands and is not converted.

A cast takes its operand, as `let` does, whatever the operand's form and at any depth, a tuple as a scalar
alike. A cast that converts an element converts the operand it took and makes no copy of it, and
a cast whose every element only rebrands gives the operand's value, moved. A cast between two brands of one
place reads it and takes nothing. A number is copied when it is consumed, so casting a number leaves its source
usable. After a cast that converts an element the source cannot be used (**E3102**, use after move), and a
borrowed tuple cannot be cast (**E3900**). The fix for both is to cast a copy, `t.clone() as T`, so a write
through either name reaches only that name's tuple:

```maxon
typealias Small = int(0 to 100)

typealias Big = int(0 to 100000)

typealias SmallPair = (Small, Small)

typealias BigPair = (Big, Big)

function main() returns ExitCode
	var wide = (1 as Big, 2 as Big)
	let narrow = try wide.clone() as SmallPair otherwise panic("out of range")
	wide.0 = 5000
	print("{narrow.0}\n") // 1
	let small = (1 as Small, 2 as Small)
	var widened = small.clone() as BigPair
	widened.1 = 70000
	print("{small.1}\n") // 2
	return 0
end 'main'
```

- A cast that can fail (an element that may not fit, or a recovery) runs every one of those tests on the whole
  operand before it converts or moves any element. When one fails, an owned local that is the whole operand
  keeps its value, and any other operand is dropped.
- A cast whose every element only rebrands converts nothing: it gives the operand's value, moved as binding a
  place does. No cast copies, and none shares a record.
- A cast written on a tuple literal (`(a, b) as T`) checks each element as `element as T` does, and builds
  the literal as the target type. A constant element out of range is **E3005**, and a literal enum case
  into an integer column is **E3009**, as `Color.green as Wide` is.
- The two tuples have the same number of elements: `(a, b) as (A, B, C)` is **E3009** (`a tuple converts
  only to a tuple with the same number of elements`).
- A cast neither freezes nor thaws an element. A cast between `T` and `frozen with T`, at any depth, is
  **E3005** as an assignment between them is, and its message names the fix: `freeze(x)` or `thaw(x)`.

### Memory Semantics

A tuple is a record with one owner, like a `type`. Assigning a tuple moves it, and so does a cast between tuple
types, which builds a new one only when an element converts (see [Tuple Casts](#tuple-casts)); a tuple holding
managed values (strings, records) releases them when its owner drops it. A tuple whose every element is a
value with nothing to drop (an integer, a float, a `bool`, an enum) is held in place, whatever its length, and
allocates nothing: every holder that keeps the value copies it. A function called by its name returns such a tuple
of up to four integers, `bool`s or enums in registers. A longer one, one with a float, and one that comes back through a
function value or an interface are written to an area in the caller's frame, whether or not the function throws. A tuple
with any other element is a heap record, which returning one allocates where the call is not inlined. The result of an
`async` call is a heap record too, since its caller has no frame to lend.

---

## Enums

An `enum` declares a fixed set of named cases. Enum cases carry no associated data — a type whose cases
carry data is a [union](#unions). A case may have a **raw value** (see
[Raw-Value Enums](#raw-value-enums)).

### Simple Enums

```maxon
enum Direction
	north
	south
	east
	west
end 'Direction'

function main() returns ExitCode
	let dir = Direction.north
	if dir == Direction.north 'up'
		print("{dir.name}\n") // north
	end 'up'
	return 0
end 'main'
```

A case is written `Type.case`. Enum values compare with `==` and `!=`, and every payload-free enum is
automatically `Equatable` and `Hashable`, so it can be a `Map` key or `Set` element. Inside `match` arms,
cases are written bare (see [Match Statement](#match-statement)).

### Enum Methods

An enum can declare instance methods after its cases. Inside one, `self` is the case value; inspect it with
`match self`. `Self.case` names a case of the enclosing enum.

```maxon
enum Direction
	north
	south

	function opposite() returns Direction
		return match self 'flip'
			north gives Self.south
			south gives Self.north
		end 'flip'
	end 'opposite'
end 'Direction'

function main() returns ExitCode
	print("{Direction.north.opposite().name}\n") // south
	return 0
end 'main'
```

- A method carries its own visibility — `export` or `public` — and is visible to its declaring directory
  without one, whatever the enum's own visibility. Calling an unmarked method from another directory
  is **E3008**.
- Inside a method, `self.name`, `self.ordinal` and `self.rawValue` read the case, and a
  [struct-backed](#struct-backed-enums) enum's backing field reads through `self` (`self.latency`). Any other
  `self.x`, and any assignment through `self`, is **E2015**.
- A `static function` is called through the type (`Direction.parse(text)`), with no `self`.

An `extension` of an enum adds methods the same way, in any file, and each is the enum's own at every
call:

```maxon
typealias Width = int(0 to 9)

enum Suite
	hearts
	spades
end 'Suite'

extension Suite
	function width() returns Width
		return 3
	end 'width'
end 'Suite'
```

A method name belongs to the enum once, so an extension method that repeats one the enum declares is
**E3006**. An extension may add a `static function` as well, and a nested `typealias` in one is **E2010**. The header may declare [`implements`](#enum-interface-conformance), which joins the
enum's own.

### Enum Properties

Every enum case has:

| Property | Result |
|----------|--------|
| `.name` | the case name as a `String` |
| `.ordinal` | the zero-based declaration position, an `ElementIndex` |
| `.rawValue` | the case's raw value (the ordinal when none is declared), of the backing type — for an integer backing a `Count`, or a `FullRangeInt` where a case is negative |

and every enum type has:

| Member | Result |
|--------|--------|
| `Type.allCases` | an `Array` of every case, in declaration order |
| `Type.allCaseNames` | an `Array with String` of every case name |
| `Type.fromName(name)` | the case with that name; throws `noSuchCaseName` when none matches |
| `Type.fromRawValue(raw)` | the case with that raw value; throws `noSuchRawValue` when none matches. An integer is compared as a number, so -1 is never the case of `u64.max` |

These four are built in: a method or a static let of one of their names that the enum declares, in its body
or in an extension, is **E3006**. So is a case of one of their names, with or without a raw value: a name
written after the type's name reads the built-in member, never the case. `clone`, `name`, `ordinal` and
`rawValue` are read from a value, so a case may take them. A case cannot take the name of a `hash` or
`equals` method the compiler grants to its enum or to a union's companion enum. Those methods can also
be called through the type, as in `Color.hash(value)`.

In both enums and unions a case and a `static let`, a static function or an instance method of the same
name are **E3006**. For example, `Listing.entry(value)` can call an instance method on `value` or construct
a payload case. Give the method and the case different names.

```maxon
enum Color
	red
	green
	blue
end 'Color'

function lookup(name String) returns Color
	return try Color.fromName(name) otherwise Color.red
end 'lookup'

function main() returns ExitCode
	for color in Color.allCases 'each'
		print("{color.name}={color.ordinal} ") // red=0 green=1 blue=2
	end 'each'
	print("\n{lookup("blue").name} {lookup("purple").name}\n") // blue red
	return 0
end 'main'
```

A literal name or raw value that matches no case is caught at compile time (**E3034**). Both lookups throw,
so they need `try`.

### Struct-Backed Enums

A case's raw value can be a record of compile-time constants, which attaches metadata to each case. Read
it through `.rawValue`:

```maxon
typealias Latency = int(0 to 50)

type OpMeta
	export let latency as Latency
	export let isMemory as bool
end 'OpMeta'

enum Instruction
	add = OpMeta{latency: 1, isMemory: false}
	load = OpMeta{latency: 4, isMemory: true}
	store = OpMeta{latency: 3, isMemory: true}
end 'Instruction'

function main() returns ExitCode
	let op = Instruction.load
	print("{op.rawValue.latency} {op.rawValue.isMemory}\n") // 4 true
	return 0
end 'main'
```

- Every case uses the same struct type and provides a value.
- Field values are compile-time constants: numbers, booleans, enum cases, top-level constants.
- The enum is stored as its ordinal; `.rawValue` builds the record on demand. `fromRawValue` is not
  available for a struct-backed enum.
- A backing field also reads directly off the value: `op.latency` is `op.rawValue.latency`. A field named
  `name`, `ordinal` or `rawValue` is reached only as `op.rawValue.name`, because the case accessors take
  those spellings.

### Enum Interface Conformance

An enum or a union can declare conformances after its name, and the clause means exactly what a `type`'s
means — most often `Error`, which has no requirements:

```maxon
enum FileError implements Error
	notFound
	permissionDenied
end 'FileError'

enum HttpError implements Error
	badRequest = 400
	notFound = 404
end 'HttpError'
```

The header is only `enum Name` and an optional `implements` clause; the backing type is inferred from the
raw values, never written. Anything else on the header line — `enum Colour int` — is **E2001**
(`unexpected token: 'int'`), and the same holds for a `union` header.

**An enum satisfies requirements with its own methods, and its values widen.** Any interface may be named,
not only `Error`: the enum's [methods](#enum-methods) are checked against the interface's requirements the
same way a type's are, and a value of the enum is then accepted wherever that interface is the declared
type — an interface-typed parameter, an interface-typed return, or an interface-typed field. Calls on it
dispatch through the witness table, as they do for any other conformer:

```maxon
typealias Integer = int(0 to 255)

interface Greeter
	function greet() returns Integer
end 'Greeter'

enum Step implements Greeter
	one
	two

	function greet() returns Integer
		return match self 'which'
			one gives 41
			two gives 7
		end 'which'
	end 'greet'
end 'Step'

function callGreet(g Greeter) returns Integer
	return g.greet()
end 'callGreet'

function main() returns ExitCode
	return callGreet(Step.one) // 41
end 'main'
```

A union conformer carrying a payload widens the same way; the widened value releases its box when it drops.

A requirement no method of the enum matches is **E3016**, and a clause naming an interface that does not
exist is **E3015** — both reported at the enum's name, exactly as for a `type`.

`extension Step implements Greeter` declares the same conformance from an extension, on an enum or a union,
and it is checked and dispatched like the enum's own clause. The extension's methods, or the enum's, satisfy
the requirements, and a requirement none matches is **E3016**.

A payload-free enum may also name [`Hashable`](#hashable-and-hasher) or `Equatable` explicitly. The
compiler grants both to every payload-free enum already, and the granted implementation satisfies the
declared requirement; writing the clause is a statement of intent, not a demand for a hand-written
`hash()`.

---

## Raw-Value Enums

A raw value gives each case a constant: an integer, a float of either precision, a string, a character, a record, or a
function.

### Declaration

```maxon
enum HttpStatus
	ok = 200
	notFound = 404
	serverError = 500
end 'HttpStatus'
```

Cases without a value count up from 0, or from the previous explicit integer value plus one. Negative values
are allowed:

```maxon
enum Priority
	low // 0
	medium // 1
	high = 10
	critical // 11
end 'Priority'

enum Temperature
	cold = -10
	freezing = 0
	warm = 25
end 'Temperature'
```

Counting up applies only to integer raw values; a case without a value beside non-integer values is an
error.

### Backing Types

The raw values decide the backing type:

```maxon
enum Threshold
	low = 0.1
	high = 0.9
end 'Threshold'

enum ContentType
	json = "application/json"
	html = "text/html"
end 'ContentType'

enum Escape
	newline = '\n'
	tab = '\t'
end 'Escape'
```

`.rawValue` has the backing type — `ContentType.json.rawValue` is the `String` `"application/json"`.

A float literal is a `float`. A raw value that is a float32, `low = 0.1 as Sample` or a constant of such a type,
makes the enum one of float32: its cases are told apart by the float32 that each becomes, so two that become one are
a duplicate (**E3031**), and raw values of both precisions are **E3032**.

A raw value that is a record or a function is built where it is read, the body of a closure in it included, so
a raw value whose closure reads what holds it, `one = function(n Count) gives apply(n, step:
Steps.one.rawValue)`, depends on itself and is **E2012**, as two or more that read each other are, and as one whose code
reads it again through a default it leaves out. Naming a case reads no raw value, so `one = Named{kind: Kinds.one}` is
no cycle. A closure in
a constant or a raw value that reads raw values through a value, `function(s Steps) gives s.rawValue`, names no
case to order them by. Where they have no type yet when it is checked — the raw values of `Steps` lead back to
that closure, or an enum or a union declared before `Steps` needs it first — it is **E3902**, and reading them
in a function makes it legal.

An integer or float raw value that a branch gives, `low = 1 + (1 if base > 5 else panic("x"))`, or that names a
constant that one does, is built at each read of that case's raw value, by `.rawValue`, a comparison, a
conversion to a number, interpolation or `fromRawValue`, which reads those it compares: a branch that panics
panics there. A case counted up from such a case is built with it.

One integer type holds the integer raw values of all the cases, so they lie all within `i64.min to i64.max` or all within
`0 to u64.max`, whether they are written, named, computed or counted up. A negative one beside one above `i64.max`, and a
case that counts up past `u64.max`, is **E3032** at the case that makes it so.

A raw value of an integer, float, string or character backing may be a named constant instead of a literal, and has every
rule a literal has: two cases whose constants hold the same value are a duplicate (**E3031**), a constant `"x"` beside a
literal `"x"` too; `fromRawValue` finds the case; and interpolating it writes the raw value.

A part of a constant is as known as a constant that holds it alone: an element of a tuple, a field of a record that a
literal factory fills from its parameters and literals, and the parts of those (`pair.0`, `info.n`, `nest.0.1`,
`Info.of(7).n`). So `first = pair.0` is that number whatever alias the element has, and a cast, an index or a `requires`
that the number meets needs no `try`.

```maxon
let json = "application/json"

enum ContentType
	structured = json
	page = "text/html"
end 'ContentType'
```
[Struct-backed enums](#struct-backed-enums) attach a record per case.

A string or a character written alone where a case's name goes names the case by its raw value: `"North"` is
`North = "North"`, and the text is the name, whatever it is. A case written so takes no `=` and no payload.

```maxon
enum Direction
	"North"
	"South"
end 'Direction'

enum City
	"New York"
	"Los Angeles"
end 'City'

enum Grade
	'A'
	'B'
end 'Grade'

function main() returns ExitCode
	let city = try City.fromName("New York") otherwise panic("no such case")
	print("{Direction.North} {city.rawValue} {Grade.B}\n") // North New York B
	return 0
end 'main'
```

**Function backing** attaches a function to each case; all cases share one signature, and `.rawValue` is
the function value:

```maxon
typealias Operand = int(i64.min to i64.max)

function doubleFn(x Operand) returns Operand
	return try x * 2 otherwise 0
end 'doubleFn'

function tripleFn(x Operand) returns Operand
	return try x * 3 otherwise 0
end 'tripleFn'

enum Op
	doubleOp = doubleFn
	tripleOp = tripleFn
end 'Op'

function main() returns ExitCode
	let f = Op.tripleOp.rawValue
	print("{f(14)}\n") // 42
	return 0
end 'main'
```

`fromRawValue` is available for integer, float, string and character backings, not for struct or function
backings.

### Comparison

Cases compare with `==` and `!=`. A string-backed case also compares directly with a `String`, and a
character-backed case with a `Character`, by its raw value:

```maxon
enum ContentType
	json = "application/json"
	html = "text/html"
end 'ContentType'

function isJson(c ContentType) returns bool
	return c == "application/json"
end 'isJson'
```

Comparing `.rawValue` itself with `==` is an error — compare the case (`value == Type.case`) instead.

### Match

A match on an enum names every case, bare (**E2026** lists any that are missing). `Type.case` in an arm is
**E3075**, a plain `default` arm is **E2046**, and covering a case twice is an error. An arm covering
several cases lists them with `or`, one per line:

```maxon
enum Priority
	low
	medium
	high = 10
	critical
end 'Priority'

function urgency(p Priority) returns String
	return match p 'check'
		low or
		medium gives "not urgent"
		high or
		critical gives "urgent"
	end 'check'
end 'urgency'
```

### Implicit Coercion to the Backing Primitive

A case of a simple, integer-backed or float-backed enum is used as its raw value wherever a number is
expected — a function argument, a collection element, a comparison, a `return`, a struct field — with no
`.rawValue`:

```maxon
enum JsonByte
	lBracket = 0x5B
	space = 0x20
end 'JsonByte'

function main() returns ExitCode
	var out = ByteArray.create(0)
	out.push(JsonByte.lBracket) // pushes 0x5B
	out.push(JsonByte.space)
	let first = out.get(0)
	print("{first == JsonByte.lBracket}\n") // true
	return 0
end 'main'
```

String-, character-, struct- and function-backed enums do not coerce; use `.rawValue`.

### Keywords as Case Names

A keyword can be a case name, since cases are always written qualified (`TokenKind.end`) or bare inside a
match arm:

```maxon
enum TokenKind
	function
	return
	end
	if
end 'TokenKind'
```

### Error Conditions

| Code | Cause |
|------|-------|
| E3030 | duplicate case name |
| E3031 | duplicate raw value |
| E3032 | raw values of different backing types in one enum, or integers that no one 64-bit integer type holds |
| E3034 | an unknown case (`Color.purple`), or a literal `fromName`/`fromRawValue` argument that matches no case |
| *(refused)* | comparing `.rawValue` with `==` |

---

## Unions

A `union` declares a fixed set of cases, each of which may carry **associated values**. A value of a union
is exactly one case with its payload, and `match` is how you read it.

A lookup that can miss throws a named error. Handle a missing key with `try scores.get(name) otherwise 0`
or ask only about presence with `scores.contains(name)`. To store an absence, declare a union beside the type
that stores it. For example, `ProcessEntry.parent` holds a `ProcessParent` with cases `parentless` and `child(of Pid)`.

```maxon
typealias Amount = int(i64.min to i64.max)

union Outcome
	success(value Amount)
	failure(code Amount, message String)
	pending
end 'Outcome'

function describe(r Outcome) returns String
	return match r 'show'
		success(v) gives "ok {v}"
		failure(code, message) gives "failed {code}: {message}"
		pending gives "waiting"
	end 'show'
end 'describe'

function main() returns ExitCode
	print("{describe(Outcome.success(42))}\n")
	print("{describe(Outcome.failure(404, message: "not found"))}\n")
	print("{describe(Outcome.pending)}\n")
	return 0
end 'main'
```

### Constructing Cases

A case with a payload is constructed like a call — first argument positional, the rest named after the
payload fields: `Outcome.failure(404, message: "not found")`. A case without a payload is written like an
enum case: `Outcome.pending`.

Payloads may be integers, floats, booleans, strings, records, unions and collections, the union itself among them
where another case holds none of it ([Recursive Types](#recursive-types)). An integer
literal passed for a `float` payload widens to the float: `Reading.celsius(21)` carries `21.0`.

### Payload Declarations

A payload is declared by its name and type. A match binding of it is a `let`: assigning it is **E2013**
(`'callee' is a let and cannot be reassigned`). The binding is a read-only place: a field store into it, a `push` on the
array it holds, a `mutates self` method on it or passing it to a `mutates` parameter is **E2013** too, whose message says
the binding borrows part of the match subject and cannot be changed. To change a payload where it lies, mark the binding
`mutates` ([Changing a Payload in Place](#changing-a-payload-in-place)); to give a union a new case, assign it one:
`b = Box.full(42)`. A union whose payloads are all value types is itself a value type.

```maxon
typealias Weight = int(0 to 100)

union Op
	call(callee ByteArray, weight Weight)
	nop
end 'Op'

function main() returns ExitCode
	let op = Op.call(b"emit", weight: 3)
	match op 'show'
		call(callee, weight) then print("{callee.count()} {weight}\n") // 4 3
		nop then print("nop\n")
	end 'show'
	return 0
end 'main'
```

### Pattern Matching

In a `match`, `caseName(a, b)` binds the payload for that arm; the bindings are local to the arm.

- The number of bindings matches the case's payload fields.
- Discard one binding with `_`: `failure(_, message)`.
- To ignore the whole payload, omit the parentheses: `success then …`.
- `mutates` before a binding lends that payload to be [changed in place](#changing-a-payload-in-place).
- An `or`-chain can list payload cases bare; their payloads are not accessible in that arm.
- An arm that binds a payload covers exactly one case: every case in the arm's `or`-chain must bind the
  slots the arm reads, so a binding beside a payload-less or bare case (`stay or walk(dir)`) is **E3129**.
  Give each case its own arm.
- A match on a union must cover every case (**E2026**); use `default throws` or `default panic(…)` for a
  deliberate catch-all (see [Statements](#default-throws-and-default-panic)).

### Payload Bindings

A match binding names the payload the matched union holds. With no marker it is a `let`, a read-only place whatever
the scrutinee is: writing a field of a payload record in place (`value.count = value.count + 1`) or handing the record to
a function that writes it is **E2013**. A plain `match` borrows its subject, so an arm that moves a payload out needs
`match consumes` (see [Ownership and Borrowing](#ownership-and-borrowing)).

### Changing a Payload in Place

`case(mutates name)` lends a payload to the arm to change, with no copy. `name` stands for the payload where it lies in
the subject: a `mutates self` method, a `mutates` argument or a store into a field changes it there, and `name = value`
writes `value` into it and drops what it held. A number or other scalar bound so is written through too, where an
unmarked binding of one is a copy. The marker stands before each binding that changes.

```maxon
typealias Count = int(0 to 1000)

type Port
	export var waits as Count

	static function create() returns Port
		return Port{waits: 0}
	end 'create'

	function wait(mutates self)
		self.waits = try self.waits + 1 otherwise 0
	end 'wait'
end 'Port'

union Link
	port(p Port)
	retries(left Count)
end 'Link'

function advance(mutates link Link)
	match link 'step'
		port(mutates p) then p.wait()
		retries(mutates left) then left = try left - 1 otherwise 0
	end 'step'
end 'advance'

function show(link Link)
	match link 'each'
		port(p) then print("waited {p.waits}\n")
		retries(left) then print("{left} left\n")
	end 'each'
end 'show'

function main() returns ExitCode
	var a = Link.port(Port.create())
	var b = Link.retries(3)
	advance(a)
	advance(b)
	show(a) // waited 1
	show(b) // 2 left
	return 0
end 'main'
```

- The subject is a place the function may change: a `var`, a `mutates` parameter, `self` in a `mutates self` method, a
  `var` field, an element or what a call lends to be changed. The marker on a `let`, a temporary or any other read-only
  place is **E2013**, and on a frozen value **E3197**.
- A marked arm does not use its subject: reading it, changing it or matching it again there is **E3186**, also where
  the marked payload is a scalar. A place disjoint from the subject stays usable, to read and to assign (`self.other` in a
  match on `self.link`). The payloads of one case are separate places, so two marked ones can be passed `mutates` to one call.
- The subject's place is found once, before the arm is chosen: an arm of a match on
  `try links.get(i) otherwise panic("no link")` that assigns `i` still writes the element that was matched.
- A marked binding is not moved out (**E3900**); `exchange(name, value: v)` puts `v` in the payload's place and gives
  back what it held.
- Each write takes effect as it is made, so what an arm wrote stays when a `throw`, a `break` or a `return` leaves it.
- The arms of a `match consumes` own their payloads, and the marker is refused there.
- A payload of a service's message that a [precondition](#preconditions) of the message reads is not bound `mutates`
  (**E3978**).
- In a `mutates self` method, a change of a payload of `self` reaches the caller's value however the union is held, also
  where the method is called through an interface value. A union held as one value rather than in a box, such as one with
  a single payload case beside one without, is replaced by such a change, so a `self` of one that is passed by value is
  not held across a call that changes it: `self.show(self.renew())` is **E3186** where `show` reads its `self`, and allowed
  where `show` is `mutates self`, which is given the place. The same holds of every `self` whose value a change may replace
  (see [Exclusivity](#exclusivity-no-two-names-reach-one-place)).

### Comparing Union Values

Unions have no `==` or `!=` (**E3066** `cannot compare union values using '==', use 'match' instead`).
Inspecting a union through `match` means that adding a case later flags every place that must decide what
to do with it. For the same reason unions are not automatically `Equatable` or `Hashable`; a union may
still declare `implements Equatable` with its own `equals` method and call it explicitly.

A union value is not a number: an arithmetic, bitwise or shift operator, unary `-` or `not` refuses a union
operand (**E2004** `Cannot operate on Shape and int`, or **E3005**), and so do a condition and a counted
`for` range bound. Read the case through `match`, or its tag through `.ordinal` or `.rawValue`.

### Union Properties

A union value has `.name`, `.ordinal` and `.rawValue`, and a union type has `Type.allCaseNames` and
`Type.fromName(name)`. `fromName` takes the payload as extra arguments when the name is a literal
(`Container.fromName("value", 42)`); with a run-time string it only produces cases without a payload.
There is no `.allCases`, because a payload case has no single value — use `.unionCases` below.

For a user-declared generic union, `fromName` infers the type arguments just as the case constructor does. For example,
`Choice.fromName("empty")` has no payload to infer from. An `as Choice with String` annotation, a parameter,
a field or a return type can supply the instance. You can also declare `typealias StringChoice = Choice with String`
and call `StringChoice.fromName("empty")`. If any type argument remains unknown, the call is **E3179**, even
when that argument has a `Droppable` bound.

A union's case takes no name that is read from the type: `fromName`, `allCaseNames`, `unionCases`, or
`fromRawValue` and `allCases`, which its `.unionCases` enum reads for the same cases. Each is **E3006**, with
or without a payload. A method or a static let named `fromName` or `allCaseNames` is **E3006** too; one named
`fromRawValue` or `allCases` is the union's own. A [service](#services--spawn)'s message union and request
union have a case for each message, so the same names are **E3006** for a message at each
`Service.Message` and each `Service.request` written. A service that writes neither may declare them.
No `extension` adds a member named `Message` or `request` to a service that has that union: **E3006**.

A case can declare an explicit integer tag, which becomes its `.rawValue` (the `.ordinal` is still the
declaration position). One integer type holds all the tags, as it does an enum's integer raw values
([Backing Types](#backing-types)):

```maxon
typealias Id = int(0 to 255)

union Instr
	add(dest Id, src Id) = 5
	neg(dest Id) = 9
end 'Instr'
```

### Union Methods

A union can declare instance methods; inspect `self` with `match`:

```maxon
typealias Amount = int(i64.min to i64.max)

union Shape
	circle(radius Amount)
	square(side Amount)
	point

	function area() returns Amount
		return match self 'calc'
			circle(r) gives try 3 * r * r otherwise 0
			square(s) gives try s * s otherwise 0
			point gives 0
		end 'calc'
	end 'area'
end 'Shape'

function main() returns ExitCode
	print("{Shape.square(4).area()}\n") // 16
	return 0
end 'main'
```

As with enums, a method carries its own visibility, and a union may declare a `static function`. An `extension`
of a union adds methods under the rules of an [enum's extension](#enum-methods). Through
`self`, a method reads `self.name`, `self.ordinal`, `self.rawValue` and a
[struct-backed](#struct-backed-unions) union's backing field; a case's payload (`self.radius`) is
**E2015**, and `match self` binds it.

### Representation

A union with no payload is its case's number, held as an enum is.

A union whose cases each carry no payload or one number (an integer, a `bits(n)` pattern, a `bool`, an enum or a float),
and that has a case with a number, is never in a box, whatever its count of cases. It is held in the first of these ways
that fits it:

| The union | Held as | Bytes |
|---|---|---|
| One case carries a number, whose bytes have a pattern that no value of it has for each case that carries nothing | The number, each of those cases a pattern of its own | The number's |
| Any other whose numbers each take at most 4 bytes | The number of the case, then that case's number, at one offset for every case | Twice the bytes of the widest of the case's number and the numbers |
| Any other | Two words, the number and then the case | 16, at a multiple of 8 |

A range that differs by target, as `ExitCode`'s does, counts by its bounds over every target, so the way is the same on
every target.

**The number itself.** A union of one case that carries a number and of no other case is that number. The patterns for
cases that carry nothing run on from the one next to the values, away from them, and the cases take them in the order they
are declared. So `value(n Level) / missing / unknown` over `int(0 to 1000)` takes 2 bytes, `missing` being 65535 and
`unknown` 65534; the empty cases of a union over a `bool` are 2 and 3, over an enum of three cases 3 and 4, and over
`int(-5 to 5)` -6 and -7, and one over `int(i32.min to 0)` takes 4 bytes. An `int(1 to 255)` has one pattern, 0; an
`int(0 to u8.max)`, an `int(0 to u32.max)`, an `ExitCode` and a `float32` have none (only the whole range of `float32`
fills its bytes: one of a narrower range has patterns outside it, NaN among them, and no union uses them). A `float` and a
`bits(64)` have none.

An integer of 8 bytes can use every pattern outside its range. The empty cases count down from one below the lower
bound, wrapping from 0 to `u64.max` for an unsigned range and from `i64.min` to `i64.max` for a signed one. If the
lower bound is `i64.min`, they count up from one above the upper bound instead. So `value(n Level) / missing` over
`int(-3000000000 to 3000000000)` takes 8 bytes, with -3000000001 for `missing`. The same union over
`int(i64.min to i64.max)` or `int(0 to u64.max)` takes 16 bytes because every pattern is a value.

**The case and its number.** The number of the case takes 1 byte for up to 256 cases, 2 for up to 65536 and 4 above. So two
cases that each carry a byte take 2 bytes, a `u16` beside an `i8` 4, a `float32` beside an `int(0 to u32.max)` 8, and a
number that fills its bytes beside one case that carries nothing twice those bytes.

**Two words.** A union with a number wider than 4 bytes that is not held as the number is held as two words:
`value(n Level) / sum(n int(0 to u64.max))`, `some(n int(0 to u64.max)) / missing / unknown`, and `some(n float) / none`
take 16 bytes and no box.

A union of two cases, one that carries a value and one that carries nothing, holds the value itself, with no box, where the
value is a record, an array, a `String`, among others.

This holds for variables, parameters, results, elements, fields, tuples, captures, messages and `Map` values.
A thrown union of numbers needs a box if it takes two words or leaves no word to signal success. The latter includes
a single case carrying a `float`, a `bits(64)` or an `int(0 to u64.max)`, and a union whose empty cases use every
spare pattern of an 8-byte integer. A case with no payload uses a shared box in the program's data.

Otherwise, a union of at most seven cases, each with no payload
or exactly one heap value (a record, an array, a map, a function value, an interface value, a frozen value, a
service handle or a promise), takes the bytes of one address: the payload's address with the case's key in its low three
bits, or the key alone for a case with no payload. Making such a case allocates nothing beyond the payload,
and dropping the union releases the payload its key names. Every other union with a payload is a heap box that
holds the case and its payload: for example one with eight or more cases of which one carries a value that is no number,
one with a case of two payloads, one whose payload is a `String` or a `Character` beside two or more other cases, or one
whose payload is another union. A case with no payload of such a union is one shared value in the program's data, so
making it allocates nothing (a service's message union excepted, whose box is the queued message). An
instance of a generic union is judged by its type arguments. The forms behave alike: the same ownership, the
same `match` and the same checks on uses of the value.

**Lint warnings for collections.** In an `Array` the cost of a union repeats for each element, and in a `Map` for
each value. `maxon lint` reports a saving at the declaration that fixes the element or value type. That can be a
typealias, a field, a parameter, a result, or a binding whose type is inferred from an array literal. A use of the
alias gets no second warning. The rule reaches a collection inside another type once its element type is known.
Map keys and individual union values are outside the rule.

- **W3001** applies when one case carries an integer and the others carry nothing. If the range leaves too few
  spare patterns, the case needs space of its own. The compiler computes the size again with the range reduced
  to leave a pattern for each empty case. It reports both sizes if the second is at most half the first. For example,
  `some(n int(0 to u8.max)) / none` takes 2 bytes. If the program can spare one value it can take 1 byte.
  The bounds must be the same on every target. A `bits` type and a floating-point range get no such warning.
- **W3002** applies when every case needs a box and a change to the declaration can avoid the allocation.
  An outer case carrying another union can be split into that union's cases if each resulting case
  carries at most one number. In an array, cases that all carry the same sequence of several numbers can instead
  use a record with those fields, adding an enum field to distinguish several cases. A map holds a record by
  address, so the record suggestion applies only to arrays.

When a hash needs every bit, keep its range and accept the cost at the declaration. Here `MaybeHash` has
one case carrying a full 64-bit hash and one empty case.

```text
// lint: accept W3001, a hash needs all 64 bits
typealias Hashes = Array with MaybeHash
```

Write `// lint: accept W3001` or `// lint: accept W3002` on its own line immediately above the declaration.
The comma and reason are optional. Each comment accepts one finding of that code. Where a signature has
several, put their comments on consecutive lines. A blank line breaks the attachment. `maxon fmt` keeps
that distinction. A malformed `lint:` comment, an unknown warning code or an acceptance with no matching
finding is **E3230**. Only a well-formed acceptance that has no match can be removed automatically.

### Union Interface Conformance

```maxon
typealias HttpCode = int(100 to 599)

union FetchError implements Error
	notFound
	status(code HttpCode)
end 'FetchError'
```

Unions and enums are the types that can be thrown (see
[Error Handling](#defining-error-types)).

### Struct-Backed Unions

Each case can also carry a compile-time record, exactly like a
[struct-backed enum](#struct-backed-enums). The payload and the record are
independent: `match` reads the payload and `.rawValue` reads the record.

```maxon
typealias Latency = int(0 to 50)

typealias Slot = int(0 to 255)

type OpMeta
	export let latency as Latency
	export let isMemory as bool
end 'OpMeta'

union MachineOp
	movImm(dest Slot, value Slot) = OpMeta{latency: 1, isMemory: false}
	load(dest Slot, addr Slot) = OpMeta{latency: 4, isMemory: true}
	store(addr Slot, src Slot) = OpMeta{latency: 3, isMemory: true}
end 'MachineOp'

function main() returns ExitCode
	let op = MachineOp.load(1, addr: 2)
	print("{op.rawValue.latency} {op.rawValue.isMemory}\n") // 4 true
	return 0
end 'main'
```

Every case uses the same record type and provides a value of compile-time constants.

### Union Cases (Discriminant as an Enum)

A union `U` with a case that carries a payload has a companion enum `U.unionCases` with one bare case per union case, in
declaration order. It is an ordinary enum — `.allCases`, `.allCaseNames`, `.fromRawValue`, `.fromName`, `.name`,
`.ordinal`, `.rawValue` — and a `match` over it is exhaustiveness-checked. So does every union the compiler makes, whatever
its cases carry: a [service](#services--spawn)'s message union and request union, the error of a send
(`Store.put.sendError.unionCases`) and the built-in `WaitDeadline` and `FileCreatedTime`. The companion holds no type
parameter, so a generic union's and a generic service's are named bare, `Box.Message.unionCases`, in a type as in a value.

That makes serialization safe to extend: write a case's `rawValue` next to its payload, and on reading, lift
the stored tag back with `fromRawValue` and `match` on it. Adding a case to `U` adds it to `U.unionCases`,
so both the writer's and the reader's `match` stop compiling until they handle it.

```maxon
typealias Amount = int(i64.min to i64.max)

union Shape
	circle(radius Amount)
	square(side Amount)
	point
end 'Shape'

function kindOf(tag Amount) returns String
	let kind = try Shape.unionCases.fromRawValue(tag) otherwise panic("unknown Shape tag {tag}")
	return match kind 'kind'
		circle gives "circle"
		square gives "square"
		point gives "point"
	end 'kind'
end 'kindOf'

function main() returns ExitCode
	let s = Shape.square(3)
	print("{kindOf(try s.rawValue as Amount otherwise 0)}\n") // square
	return 0
end 'main'
```

The tags are declaration positions unless a case declares its own, so reordering cases changes stored
tags; treat a persisted union as append-only.

---

## Variables

A `let` is a read-only place: its name is never reassigned and nothing reached through it is changed (a store into a
field of it, a `mutates` method, a `mutates` argument are **E2013**). A `var` is a place that may be assigned and
changed. A number, `bool`, enum or `String` has no record behind its name, so changing one is reassigning it, and it
needs a `var`. A record, union or `String` has one owner: binding it to another name moves it (see
[Moves and Sharing](#moves)).

### Mutable Variables (`var`)

```maxon
typealias Tally = int(0 to u64.max)

function main() returns ExitCode
	var x = 42 as Tally // a Tally: the cast names the type
	x = x + 5 // reassignment is range-checked against Tally
	// var y = 42 // E2004: A var cannot start from a bare number: write 'var name = expr as Type'.
	return x as ExitCode
end 'main'
```

A `var` holding a number names its alias where it is declared. A bare
number, arithmetic over bare numbers (`16 * 1024`), a plain `let` constant, a number of a range that no alias
names (arithmetic whose range leaves its operands' alias, as `var v = b * 2` over a `Byte` `b`), and an array, map
or tuple literal of such numbers are refused as its initializer (**E2004**); cast it
(`var size = (16 * 1024) as ByteCount`). A `var` initialized from a value of some alias, or from arithmetic over
one whose range the alias holds, is that alias.

### Fixed Variables (`let`)

```maxon
let pi = 3.14159

let name = "Maxon"

function main() returns ExitCode
	// pi = 3.14 // E2013: 'pi' is a let and cannot be reassigned
	return 0
end 'main'
```

A `let` bound to a bare number, to arithmetic over bare numbers or to a literal container of them is a
**constant**: it acts like the literal it holds, and fits any alias its value fits, checked at compile time
at each use. A `let` computed from such constants or from a loop counter between two literal bounds carries
the range its value can have, and each use is checked against it the same way, for integers and floats
alike. A literal cast (`let port = 8080 as Port`) makes the `let` a value of the
alias (see [Construction](#construction)).

A closure that changes a constant array, map or tuple it captured (see [Closures](#closures)) changes its copy, which the
literal does not show, so a use there that needs the constant at another type is **E3005**. Give the `let` its type where
it is declared (`let a = [1, 2, 3] as Numbers`); a use that takes the value then needs `a.clone()`.

```maxon
typealias Port = int(0 to 65535)

function open(p Port) returns Port
	return p
end 'open'

function main() returns ExitCode
	let base = 8000
	let port = base + 80 // a constant: 8080
	print("{open(port)}\n") // 8080
	// open(base * 10) // E3005: Value 80000 is outside the range of 'Port' (int(0 to 65535))
	return 0
end 'main'
```

A `let` is a read-only place. A field store, a method that writes its receiver (`push`, `set`, `remove`, `clear`,
...) and a callee that writes its parameter need a `var` (or a `mutates` parameter, or a `mutates self` receiver):

```maxon
typealias Count = int(0 to 1000)

typealias Counts = Array with Count

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var p = Box.create(1)
	p.n = 2 // a field store through a var
	var xs = Counts.create(0)
	xs.push(p.n) // so is a method that writes its receiver
	let q = Box.create(3)
	// q.n = 4 // E2013: 'q.n' cannot be changed because 'q' is a let; declare it with 'var'
	print("{p.n} {xs.count()}\n") // 2 1
	return 0
end 'main'
```

What a `let` refuses is any change:

- Assigning to it is **E2013** (`'p' is a let and cannot be reassigned`). The same wording covers a `for`
  variable, a `match` or `if let` binding and a tuple element bound by `let`. A `let` field is `'version' is a
  let field and cannot be reassigned`. A store into a field of a `let`, or a call of a `mutates self` method on it, is
  **E2013** too, worded for what it does: `'p.n' cannot be changed because 'p' is a let; declare it with 'var'`. A
  `match` binding with no `mutates` that is changed in place says it borrows part of the match subject, and a plain `for`
  variable says to write `for mutates`.
- Passing it to a `mutates` parameter is **E2013** too, because that parameter changes the caller's variable:
  bind it to a `var`.
- A number, `bool`, enum or `String` held by a `let` cannot change at all, since changing one is reassigning
  it. Declare it `var` when it must.

A name bound from a record moves it, so only one name reaches a record at a time:

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var r = Box.create(5)
	var c = r // r moves into c; reading r now is E3102
	c.n = 7
	var d = c.clone() // an independent copy
	d.n = 8
	print("{c.n} {d.n}\n") // 7 8
	return 0
end 'main'
```

Data that nothing may write is a separate notion from the keyword: constant data, frozen data and a stored `Map`
key stay read-only wherever they are bound (see [Fixed Variables](#fixed-variables-let)
and [Constant Data](#constant-data)).

### Rules

- Every variable is initialized where it is declared, and its type is inferred from the initializer.
  A declaration takes no type annotation: `var x as Tally = 0` is **E2010** (`Expected '=' but got 'as'`).
  A cast names the type instead — `var x = 0 as Tally` declares a `Tally`; a file-scope `let` takes the same cast (`let limit = 5 as Tally`).
- **A `var` is born a value of its alias, and every assignment to it is checked against it** (see
  [Range Checks](#range-checks)).
- **Each name and part of a `var` takes the brand of the first value stored into it that brands it:**
  `var a = [1 as Item, 2 as Item]` followed by `a = xs` for an `Xs` makes `a` an `Xs` for its whole life,
  and a later store of a `Ys` is **E3005** (`cannot assign a value of type 'Ys' to variable 'a', which
  holds 'Xs'; line 2 gave 'a' that brand: re-brand this value with 'as', or declare 'a' of the typealias that it is to
  hold`). The first store in source order decides. A store is the initializer, an assignment to the `var` or to an item of
  a tuple that it holds (`slot.0 = ys`, at any depth), and a `mutates` argument of either. A brand is a name, the
  typealias of the instance, and a brand for each type argument or tuple item, which may come from different stores: with
  `typealias PartX = Two with (Xs, Array with Item)`, after `var slot = Two.make([1 as Item], b: ys)` and `slot = partX`,
  `slot` is a `PartX` whose `b` is a `Ys`. A type that implements an interface brings a `var` of that interface the brand
  that its head writes of it. The `var` is of those brands wherever it is used: `takesXs(a)` above `a = ys` is **E3005**,
  and so is such a use in a closure, on an earlier line of a loop, through a copy (`a.clone()`) or through another `var`
  that holds `a`. A `var` whose first store is another `var` of no brand yet takes the brand that one settles on. `var`s
  that wait for each other, as `a` and `b` do with `b = a` and `a = b` above the stores that brand them, are a ring: the
  earliest store in source order into any of them that brings a brand of its own, from outside the ring, settles it, name
  by name and part by part. With `a = xs` and then `b = ys` below those two, `b = ys` is **E3005**. What waits is a
  part, an item of a tuple that a `var` holds and else the `var`: `a = b` and `b = a` are a ring at each item, while
  `a.0 = b.0` and `b.1 = a.1` are none. A store
  through an argument or a field gives a part no brand: where a part has none, `rows.push(ys)`,
  `map.insert(key, value: ys)`, `cell.put(ys)` and `cell.value = ys` leave it without one, and the value is read back as
  any typealias of its instance. Where the part has a brand, such a store is held to it. See
  [Generic-Instance and Function-Type Aliases Are Brands](#generic-instance-and-function-type-aliases-are-brands).
- Variables are block-scoped. A name is bound once in a scope: a second binding of it in the same scope is **E3006**.
  A binding in a block may shadow one of an enclosing block: inside the block the name means the inner binding, and
  after the block the outer one again.
- **A `var` is for a name that is reassigned or changed**: an assignment, a field store, a `mutates` argument, or a
  method that takes `mutates self` each need one. A `let` is a read-only place, so each of those through a `let` is
  **E2013**. The compiler does not report a `var` that is never changed, or a variable that is never used.
  The name `_` discards: it creates no binding and may appear several times in one pattern (`for (_, _) in pairs`). A parameter named `_` takes its argument unnamed, so
  reading `_` in the body is **E2004**, and one signature may declare several. In a destructuring, `_`
  discards its element: `let (a, _) = t` declares `a` alone, and `(let _, let b) = t` declares `b`
  alone. Names such as `_x` are ordinary variables.
- **A record, union or `String` has one owner.** `let b = a` and `var b = a` move `a` into `b`, and reading `a`
  afterwards is **E3102** until it is assigned again. `a.clone()` is the independent copy (see
  [Moves and Sharing](#moves)). Numbers, `bool` and other scalar values are always independent copies
  and never move:

  ```maxon
  typealias Coord = int(i64.min to i64.max)

  type Point
  	export var x as Coord

  	static function create(x Coord) returns Point
  		return Point{x: x}
  	end 'create'
  end 'Point'

  function main() returns ExitCode
  	var a = Point.create(1)
  	var b = a // a MOVES into b; reading a afterwards is E3102
  	b.x = 10
  	a = Point.create(2) // assigning a makes it usable again
  	var c = Point.create(3)
  	var f = c.clone() // an independent record
  	f.x = 40
  	print("{a.x} {b.x} {c.x} {f.x}\n") // 2 10 3 40
  	return 0
  end 'main'
  ```

### Top-Level Bindings

A `let` can be declared at file scope, outside any function:

```maxon
typealias Tally = int(0 to u64.max)

let START = 10 as Tally

let MAX_SIZE = 1024

let names = ["ada", "alan"]

let dataFile = FilePath from "data.txt"

function main() returns ExitCode
	print("{START} {MAX_SIZE} {names.count()} {dataFile.filename()}\n") // 10 1024 2 data.txt
	return 0
end 'main'
```

- `let` declares a constant any function in its directory can read. A file-scope `var`, with or
  without `export` before it, is a syntax error: state a function updates is a local `var` passed to a `mutates`
  parameter, a field of a record, or the
  fields of a [service](#services--spawn).
- A binding shares its directory's one namespace with every other top-level name (see
  [Bare Names and Ambiguity](#bare-names-and-ambiguity)), and another directory's binding is read through
  its directory: `alpha.LIMIT`.
- An initializer is a value the compiler knows before the program runs, and it **calls nothing** but what
  [Constant Data](#constant-data) lists: literals, arithmetic, casts, enum and union cases, array, map and tuple
  literals, `Type from "literal"`,
  `ArrayAlias from [...]`, a function name (`let step = countdown`), and another top-level `let`, declared
  before or after it, in this file or one it can see (`let B = A`). Any other call is **E3220** (`the initializer of
  'shared' calls 'Cache.create': ... so write a literal, or build the value where it is used`), and a call in the initializer of a number, `bool` or enum binding is
  **E2045** (`Function calls are not allowed in global variable initializers`). A closure literal's body is not
  part of the initializer: `let total = function(n int) gives helper(n)` builds a function value, and `helper`
  runs when `total` is called. A call that receives the closure, `wrap(function(n int) gives helper(n))`, is
  still a call the initializer makes. A constant is built where it is read, its closure's body with it, so the
  constants and raw values that body names are ones the constant depends on.
- A constant depends on every constant and raw value that the code of its value reads, whether or not a run would meet
  the read: in the initializer, in the literal that a literal factory's call stands for, in the body of an operator or
  an `init` that a type defines and of the functions these call, and in the defaults that a literal or a call leaves
  out and the functions those call. A function that such an operator's, `init`'s or function's body names counts, called
  or not, and so does what its closures call, and the method that a generic function calls through a bound is the one of
  the type it is called with. So
  `let m = Meta.create(1)`, where `create` is `return Self{c: n if n > 0 else m.c}`, depends on itself. A default
  whose argument is given is not read, and naming a case (`Kinds.one`) reads no raw value. A raw value read off a
  value that names no case, itself or by a constant or a `let`, is any case's.
- In a constant's own expression, a default or a literal factory, a function named as a value and the calls in a
  closure do not count, so a table of handlers may be read by its handlers. A call through an interface value is not
  followed, nor is a send to a service. A cycle through any of these exceptions overflows the stack where a run meets it.
- An initializer is outside every function, so a `return` in it is **E2080**, naming the binding. A closure written in it is a
  function of its own, so a `return` in a handler of the closure leaves the closure.
- A binding that holds a scalar — a number, a `bool` or an enum case — is a compile-time
  constant, inlined at every use. Its initializer must have a value known at compile time, as a body knows
  `2 * WIDTH` or `sqrt(4.0)`. A derived constant keeps its operands' typealias, as in a
  body: with `let a = 5 as Small`, `let s = a + a` is a `Small`.
- A name in an initializer resolves as it does in a function body: a name nothing declares is
  **E3004**, one the file cannot see is **E3008**, and one several directories
  declare is an error. That one diagnostic covers every read and assignment of the binding. A tuple
  assignment naming a module-level binding is **E2015**; assign the element to a local and store that.
- Nothing runs before `main` on behalf of a top-level `let`. Initializers that depend on each other in a
  cycle are **E2012**, whether or not anything reads them, and through a closure's body too: `let again =
  function(n int) gives again(n)` is refused,
  and a function, which is not built where it is called, may call itself. Their order in the source does not
  matter. A `let`'s value is image data, laid down
  in read-only memory as one copy that every function and thread reads, and it is constant data (see
  [Constant Data](#constant-data)); `.clone()` gives a copy that can be changed. A static field
  follows the same rules (see [Static Fields](#static-fields)).
- A struct literal at file scope is **E3076**; declare a `static let` holding the literal inside the type
  (`static let origin = Self{x: 0, y: 0}`), or build the record where it is used.
- A binding of an interface's type is read any number of times, so the interface must extend `Copyable`
  (**E3918** otherwise). A `var` bound from it holds a value of its own.
- A tuple literal is accepted in an initializer wherever a function body accepts one, with the same type.
  `let pair = (1, "one")` is a tuple of the types its elements have; a slot that states a tuple type —
  an element of `ArrayAlias from [...]` (`let steps = Steps from [(0, 1), (2, 3)]` over
  `typealias Steps = Array with Step` and `typealias Step = (Word, Word)`), a struct literal's field
  (`static let origin = Holder{step: (7, 9)}`), a factory parameter, a union payload, or an element of another
  tuple — gives each element that slot's type. A tuple literal inside extra parentheses is the same tuple, and a
  `var` born from a tuple of bare numbers is refused as it is in a body.
- A module-level `let` is constant data (see [Constant Data](#constant-data)): a write through it is **E2013**, and
  `.clone()` gives a copy that can be changed.
- A `spawn` in a global initializer is **E3220**, like any call; start services in `main`, or declare a
  a service owned by one function. The
  defaults are built after every global initializer has run.
- An unmarked top-level declaration is visible to its directory; `export` widens it to the tree rooted at its
  directory's parent, and `public` to every file (see [Visibility](#visibility)).

---

## Functions

### Declaration

```text
function name(param Type, other Type = default) returns ReturnType throws ErrorType
	statements
end 'name'
```

```maxon
typealias Amount = int(i64.min to i64.max)

function add(a Amount, b Amount) returns Amount
	return try a + b otherwise panic("overflow")
end 'add'

function greet(name String)
	print("Hello, {name}\n")
end 'greet'
```

- The label after `end` repeats the function's name.
- A function that returns a value declares `returns Type`; one that returns nothing omits the clause.
- A parameter is written `name Type`. Parameter types follow the
  [typealias rule](#primitives-go-through-a-typealias).
- A function that can fail declares `throws ErrorType` (see
  [Error Handling](#error-handling)).
- Name a parameter `_` to accept and ignore an argument: `function onClick(_ MouseEvent)`.
- An unmarked function is visible to its directory; `export` widens it to the tree rooted at its directory's
  parent, and `public` to every file (see [Visibility](#visibility)).

### Named Arguments

Maxon calls use a **first-positional, rest-named** rule:

- The first argument is positional. When the callee's first parameter has a default, the first argument
  may also be written `name: value`, naming that parameter or any later one. Labelling a first argument
  whose parameter is required is **E2052** (`the first argument cannot be named because its parameter
  has no default`). For a method the first parameter is the one after the receiver; for a service
  message, the one after `self`.
- Every later argument is written `name: value`; omitting a label is **E2053**.
- Named arguments may appear in any order, and parameters with defaults may be omitted. The arguments are
  [computed in the order they are written](#evaluation-order), and then the defaults of those left out.

```maxon
typealias Amount = int(i64.min to i64.max)

function connect(host String, port Amount, secure bool = false) returns String
	return "{host}:{port} secure={secure}"
end 'connect'

function main() returns ExitCode
	print("{connect("localhost", port: 8080)}\n") // localhost:8080 secure=false
	print("{connect("example.com", secure: true, port: 443)}\n") // example.com:443 secure=true
	return 0
end 'main'
```

### Default Values

A parameter may declare a default, used when the call omits that argument. The default is any expression —
a literal, an enum case, a factory call, a byte string — and is evaluated at each call that needs it, after
the arguments that the call writes.

```maxon
typealias Retries = int(0 to 10)

enum Priority
	low
	medium
	high
end 'Priority'

function greet(name String, title String = "Mr.")
	print("Hello, {title} {name}\n")
end 'greet'

function schedule(job String, retries Retries = 3, level Priority = Priority.medium, separator Character = '/')
	print("{job}{separator}{retries}{separator}{level.name}\n")
end 'schedule'

function main() returns ExitCode
	greet("Smith") // Hello, Mr. Smith
	greet("Smith", title: "Dr.") // Hello, Dr. Smith
	schedule("backup") // backup/3/medium
	schedule("sync", level: Priority.high) // sync/3/high
	return 0
end 'main'
```

A default is judged as the argument written there would be. One that makes a value which cannot be dropped, such as
`keep Keep.owner = spawn Keep.create(5)`, is **E3919** on a parameter that only reads it, since nothing would end the
value: declare the parameter `consumes` and end the value in the function.

A default may sit on any parameter, before or after the required ones. When the first parameter has a
default, a call may omit it and name a later argument first:

```maxon
typealias Port = int(0 to 65535)

typealias Retries = int(0 to 10)

function connect(port Port = 80, retries Retries = 3)
	print("port {port}, {retries} retries\n")
end 'connect'

function main() returns ExitCode
	connect() // port 80, 3 retries
	connect(8080) // port 8080, 3 retries
	connect(port: 8080) // port 8080, 3 retries
	connect(retries: 5) // port 80, 5 retries
	return 0
end 'main'
```

A required parameter after a defaulted first one is named: `function f(a Integer = 1, b Integer)` is
called `f(b: 2)` or `f(5, b: 2)`.

A default is built by the code that leaves it out, so a default cannot need itself: one that omits its own
argument (`function a(x Num = a())`), two that omit each other, or a field default that builds a record or
reads a constant which needs that field's default again, is **E2012**, reported at the default of the cycle
whose name (`a.x`, `Type.field`) is the least. Passing a value breaks the cycle, so `function a(x Num = a(1))` compiles. A default that no
compiled call leaves out is never built. A generic type's default that calls itself on an ever deeper type
argument is **E3906**.

One default may make at most 1000 others in place. A default that another default leaves out is usually a function of its
own, which that one calls. Some are made again in place instead, wherever they are left out: one that lends what it makes (a
borrowed result, a view, an iterator, a part of what it made) or leaves something whose end the program sees, a literal of
constants (`[]`), and a computation small enough to make where it is read. So a chain of lending defaults that each leave out
the one before twice doubles at every link.

The count of a default is one for each default that its text makes in place and builds something for, and all that each of
those makes in turn, whether or not the program takes that path: what stands behind a `lazy` parameter or in the fallback of a
`try` counts too. A default that builds nothing counts nothing: a number, a `bool`, a text, a character or a case's name, a
computation of constants that runs nothing, or a constant that is data of the program and that the parameter only reads. A
constant and the raw value of a case are not counted themselves and have no limit. Where instances of a generic count
differently, the greatest count is reported.

Past the limit the build stops with **E3909**, at the first default of the chain that passes it. In the default that the error
names, pass an argument for one that it leaves out, or have one that lends its value give its own, as `.clone()` of a borrowed
array or `String` does. A default that is a literal of constants (`[1, 2, 3]`) is made in place even with `.clone()` after it:
pass the argument, or, where the parameter only reads the value, make it a constant and name that.

What a default makes ends with the statement of the call, as an argument made there does. A call that gives a place or an
iterator out of a defaulted argument can be read in its own statement (`print("{longest().count()}\n")`), and binding, returning or
storing what it gives is **E3927** (**E3926** in a function that `returns borrowed`). A place lies in a defaulted argument only
where the function may return a place in it (see [Returning a Borrowed Place](#returning-a-borrowed-place)), so `s.trim()` is
kept and returned like `s` itself, while an iterator is taken to borrow the argument whatever the function does with it. Copy
a returned place with `.clone()`, or pass the argument a variable that holds the value (in a function that `returns borrowed`,
a place that the function was lent).

A coroutine that the statement does not await, a message and the factory of a service own the default that the call leaves out,
for a `let` parameter too. One that makes a value gives it to them, whether or not its type can be copied. One that lends a
place gives them a copy of it. Where the type has no `clone()`, a coroutine reads the place itself, and a message or a factory is
**E3901** at the call: write the argument there.

### Caller-Location Defaults (`__line__`, `__file__`)

`__line__` and `__file__` are legal **only** as a parameter's default value. They expand at each **call
site**, so a helper — an assertion, a logger — can report where it was called from:

| Default | Value at the call site | Declare the parameter as |
|---------|------------------------|--------------------------|
| `__line__` | the line of the callee's name | `SourceLineNumber` |
| `__file__` | the calling file's path, relative to the compile root, with `/` separators | `String` |

```maxon
function check(ok bool, message String, from String = __file__, at SourceLineNumber = __line__)
	if not ok 'failed'
		print("{from}:{at}: {message}\n")
	end 'failed'
end 'check'

function main() returns ExitCode
	check(1 + 1 == 2, message: "arithmetic")
	check(2 + 2 == 5, message: "expected 5") // main.maxon:9: expected 5
	check(false, message: "forwarded", from: "other.maxon", at: 42) // other.maxon:42: forwarded
	return 0
end 'main'
```

- Declare both or neither: a line number without its file names a line in no particular file.
- An explicit argument replaces the default, which is how a helper forwards the location it was given:
  `check(ok, message: m, from: from, at: at)`.
- `__file__` is always relative, so the same source builds the same binary on any machine.
- Anywhere else — an ordinary expression, a struct field default — is **E2060**.

### Preconditions

A function states a precondition with `requires` [clauses](#clauses), which end its header, and every call proves it at
compile time. The body knows the clauses from its first statement, as the code after an `if` that tests them does, and nothing
tests them when the program runs. An interface states the clauses of a requirement at the end of its signature, after
`throws`. A `while`'s invariant is a `requires` clause too, before the loop's label.

```maxon
typealias Index = int(0 to 1000)

interface Slots
	function read(slot Index) returns Index requires slot < 4
end 'Slots'

type Four implements Slots
	var base as Index

	static function create() returns Self
		return Self{base: 10}
	end 'create'

	function read(slot Index) returns Index
		return slot
	end 'read'
end 'Four'

function span(from Index, until Index) returns Index requires from <= until
	return until - from
end 'span'

function ask(source Slots, slot Index) returns Index
	if slot < 4 'inRange'
		return source.read(slot)
	end 'inRange'
	return 0
end 'ask'

function main() returns ExitCode
	print("{span(2, until: 5)} {ask(Four.create(), slot: 3)}\n") // 3 3
	return 0
end 'main'
```

- A clause compares, with `<`, `<=`, `>`, `>=` or `==`, integer parameters, integer fields of a parameter or of `self`,
  the `count()` of an array and integer constants, each side moved by a number or not; `and` joins comparisons, and
  several clauses all hold. Any other clause is **E3975**. A `requires` inside a body is a syntax error, but for a
  `while`'s invariant.
- A call that the analysis cannot prove is **E3976**, which names the comparison. An `if` that tests it, or a
  `requires` clause of the calling function, proves it. A call with no call syntax is held the same way: a comparison's
  `equals` or `compare`, an interpolation's `toString`, `Type from` a literal, a `for`'s iteration calls, and a case of
  a service's message union.
- A test, `main`, and each target or task of a project file may state clauses too. Each is started with no written call,
  so every comparison of them has to hold of constants alone, and one that does not is **E3976** at the comparison.
- A method that meets a requirement of an interface has exactly the requirement's preconditions and states none itself,
  so a call through the interface proves what the method's body relies on; a method that meets several requirements needs
  the same clauses on each (**E3977**).
- A key parameter beside one [table](STDLIB_REFERENCE.md#table) of its key type requires `k < t.count()` with no clause
  written, which every call proves.
- A function with preconditions is not a function value, and a message of a service states none of its own (**E3978**).
- What a case of a service's message union proved of its payloads holds until the message is delivered: a payload that a
  clause of the message names, itself, a field of it or its `count()`, and a payload that a key parameter ties to a table,
  is not bound `mutates` (**E3978**). Bind the payloads without `mutates` and make the message anew from them, where the
  clause is proved again ([a kept message](#services--spawn)). A payload that no clause and no tie names is changed in place.

### One Declaration per Name

Maxon has no overloading. A function name is declared once per directory, a method name once per type, and
an interface requirement name once per interface. A second declaration is
**E3006**, reported at its name:

```text
error E3006: main.maxon:5:10: duplicate definition of 'measure' — already declared as `function measure`
```

Give each function its own name, or make the differing argument optional with a default parameter:

```maxon
typealias Tally = int(0 to u64.max)

function measureNumber(value Tally) returns Tally
	return try value * 2 otherwise panic("overflow")
end 'measureNumber'

function measureText(value String) returns Tally
	return value.count()
end 'measureText'

function main() returns ExitCode
	print("{measureNumber(21)} {measureText("hello")}\n") // 42 5
	return 0
end 'main'
```

- Fields, cases, instance methods, static functions, `static let` declarations and nested typealiases
  share one namespace on a type. Any two declarations of the same name conflict, even across kinds.
  Two nested typealiases have their own diagnostic, **E3061**. A case's payload fields belong to that case.
- The body takes precedence over an extension, even in another file or module. Two extensions in one
  module follow the same rule as two declarations in the body. An extension cannot take a name the
  compiler reserves for the type. A [hidden library member](#visibility) is absent for a program.
- An extension whose module declares the type or the interface it extends, or an interface it says the
  type implements, is seen, with the conformances it declares, in every module that reaches its module:
  that names it, or names one that reaches it. Any other extension is seen in its own module and in the
  modules that name it. A use that sees two competing declarations of the name is ambiguous (**E3942**). The [layer rules](#bare-names-and-ambiguity) for extension typealiases apply.
- A requirement belongs to its interface. An implementation on a conforming type can have the same
  name and takes precedence over a default from an interface extension.
- A standard-library operation that varies by argument type has one name per form: `Array.containsSequence`,
  `Array.sortBy`, `String.containsCharacter`, `String.sliceLength` and the like. See
  [STDLIB_REFERENCE.md](STDLIB_REFERENCE.md).

### Parameter Passing

A parameter is a `let` borrow by default: it reads the caller's value, and reassigning or changing it is **E2013**
(`'n' cannot be changed because 'n' is a let parameter; write 'mutates' before it to change the caller's value, or
copy it into a var`). The convention is written before the parameter's name (see
[Ownership and Borrowing](#ownership-and-borrowing) for the full rules):

- `mutates n T` borrows the caller's variable to change it; the caller writes no marker, and the write reaches its
  variable:

```maxon
typealias Tally = int(0 to u64.max)

function increment(mutates n Tally)
	n = try n + 1 otherwise panic("overflow")
end 'increment'

function main() returns ExitCode
	var x = 10 as Tally
	increment(x)
	print("{x}\n") // 11
	return 0
end 'main'
```

- `consumes n T` takes ownership: the caller's value moves in, and the callee may move it on (store it, return it).
- `lazy n T` runs the caller's argument only where the callee reads it (see [Lazy Parameters](#lazy-parameters)).
- A parameter of a message or a factory is `let` or `consumes`, and its argument moves into the service either way;
  `mutates` is **E3217** (see [What Crosses a Message](#what-crosses-a-message)).
- Passing a `var` lets the callee's writes propagate. Any place you could assign to at that point may be passed: a
  local `var`, a field of a `var` (`p.x`), a field of the receiver (`count` or `self.count`), and a chain of them.
  A `let`, a literal, another expression or a temporary is **E2013**: bind it to a `var` first. A cast that converts
  nothing, of anything but a number, a function or an interface value, is the place it casts, so it is passed or refused
  as that place is. `self` is no argument of a `mutates` parameter, which may replace the whole value (**E2013**): pass a
  field of it, or call a method on it.
- A function type spells the convention: `typealias Step = function(mutates Tally)`. A function fits a function type
  only when every parameter's convention is the same as the type's (**E3005**).
- The variable passed to a `mutates` parameter must have the parameter's type, alias identity included: a `Narrow`
  variable at a `mutates Wide` parameter is **E3005**, because the callee may write any `Wide` there.
- Two arguments of one call never reach one place, and a place a call changes is not read by another operand of the
  same statement (**E3186**).

### Lazy Parameters

`lazy` before a parameter's name, where a convention would stand, makes the parameter **lazy**: the argument is an
expression of the caller that runs only where the function reads the parameter. A message that nothing prints is
never built:

```maxon
function report(failed bool, lazy message String)
	if failed 'failed'
		print("{message}\n")
	end 'failed'
end 'report'

function describe() returns String
	print("describe runs\n")
	return "bad input"
end 'describe'

function main() returns ExitCode
	report(false, message: describe())
	report(true, message: describe())
	return 0
end 'main'
```

```stdout
describe runs
bad input
```

- **When and how often.** The argument runs at the callee's read, and not at all where no read is reached. It runs at
  most once on a path: a second read, one in a loop among them, is **E3985**, so read it once into a copy,
  `let m = message.clone()`. Passing the parameter on to another lazy parameter is its read, and runs nothing until
  that callee reads it. A default of a lazy parameter is lazy too.
- **In the callee** the value is lent, as a `let` parameter's is, until the statement that reads the parameter ends: it may be
  a value that the argument made. So that statement may use it however it likes, walk it with `for` or `match` on it, and
  nothing that borrows it outlives the statement: a name bound to a part of it (`let head = message.trim()`), a view, a cursor
  or a record that holds one, and a closure that captured it are **E3927**. Read the parameter where its value is needed, or
  bind a copy, `let head = message.trim().clone()`.
- **A result** that holds a borrow, such as a view, may borrow a lazy parameter where the caller gives it a variable. A call
  that gives it a value made in the call is **E3927**: bind the value to a variable first.
- **At the call** the argument only reads the caller's places. It moves and consumes none, passes none to a `mutates`
  parameter and calls no function value of the caller's that `mutates captures`, and no other argument, nor
  the receiver, changes or takes what it reads (**E3983**). It holds no `try`, `await` or closure (**E3984**). Bind
  such a value with `let` before the call.
- **The function** is copied into each of its calls. So it is no function value and no message of a service
  (**E3986**), and no requirement of an interface or method that meets one (**E3988**), and it does not call
  itself, directly or through other such functions (**E3987**). No `returns borrowed` result is lent from a lazy
  parameter, and no `requires` clause reads one (**E3986**).

The [log library](STDLIB_REFERENCE.md#log) takes its message and its attributes this way.

### Function Types and Function Values

Functions are values: a bare function name (no parentheses) is a reference to it, and it can be stored,
passed and returned. A function type is written with `function` and is always named by a typealias; the
alias is what appears in parameters, returns, fields and generic arguments.

```maxon
typealias Score = int(i64.min to i64.max)

typealias UnaryOp = function(Score) returns Score

function double(x Score) returns Score
	return try x * 2 otherwise panic("overflow")
end 'double'

function apply(f UnaryOp, x Score) returns Score
	return f(x)
end 'apply'

function pickDouble() returns UnaryOp
	return double
end 'pickDouble'

function main() returns ExitCode
	let f = pickDouble()
	print("{f(21)} {apply(double, x: 4)}\n") // 42 8
	return 0
end 'main'
```

A function value fits a function type only by variance. A read-only parameter
may be wider than the type's (the function accepts every value the type's callers pass), a `mutates`
parameter must be the same type and carry the same convention, and the result may be narrower (everything the function
returns is something the type promises). A bare `int` in the type's declaration is an unranged integer, so
a function over a narrower alias does not fit it. That is checked wherever the value meets the type: a
variable, a global, a field, a tuple or container element, a union payload, an argument and a `return`
are **E3005**, and an `as` cast is **E3009**. A call through a function value is checked against the type
the value is held at, and dispatches to the function it holds.

Omit `returns` for a function type that returns nothing: `typealias Callback = function()`. A function type cannot express `throws`, so a
throwing function cannot be used as a value (**E3101**) — wrap it in a function that handles the error.
`Type.method` written without its call — a static method, an instance method read through its type, or a
static the compiler provides such as `int.fromString` — is **E2078**, and assigning to one (`Ops.twice = f`)
is **E2013**; pass a closure that calls it, `apply(function(n) gives Ops.twice(n), x: 4)`. A call through a
function value hands a promise argument over to the callee. A function type spells
the conventions of its parameters (`function(mutates Row)`) and ends in `mutates captures` when its values may change
what they captured. A value of such a type moves and is never copied (**E3918**), and is called only through a place
the caller may change, so a parameter that calls it is declared `mutates` (**E2013**).
Function-type aliases are [brands](#generic-instance-and-function-type-aliases-are-brands).

### Closures

A closure is an anonymous function written `function(parameters) gives expression`:

```maxon
typealias Score = int(i64.min to i64.max)

typealias UnaryOp = function(Score) returns Score

function apply(f UnaryOp, x Score) returns Score
	return f(x)
end 'apply'

function main() returns ExitCode
	var offset = 10 as Score
	let addOffset = function(n Score) gives try n + offset otherwise panic("overflow")
	offset = 20
	print("{apply(addOffset, x: 5)} {offset}\n") // 15 20: the closure keeps the offset it captured
	return 0
end 'main'
```

**The result of a closure.** An expected function type supplies the result when the closure omits `returns`.
Otherwise the body determines it. An integer constant or unnamed integer range widens to a signed 64-bit word
(unsigned past `i64.max`), and a float constant widens to the unnamed float. The rule applies inside tuples,
arrays and maps. A named result keeps its type. After `var f = function() gives 0.5`, you may assign
`f = function() gives 2.0`. To return a particular alias, write `function() returns Ratio gives 0.5`.

A `return` in the expression, in a `try`'s `otherwise` or its handler block, gives a value of that result, as in a
function that writes it: a value of another type, or a constant outside its range, is **E3005** at the `return`, a number
that may be outside its range is **E3057** until it is narrowed (`otherwise return try n as Percent otherwise 100`), and a
bare `return` is legal only where the expression gives nothing (**E3013**). A closure whose expression never comes and that
returns from inside it names its result, or is written for a function type that returns nothing where the `return` has no
value (**E2015**).

Where the closure gives nothing, by its expression or by the function type it is written for, a `try` that is its expression
may leave the error path without a value, as a statement does: with `otherwise ignore`, or with a handler block that runs off its
end. In any other closure that is **E3059**.

**A closure owns what it captures.** What a capture does depends on what is captured:

| Captured | Effect |
|----------|--------|
| a scalar | copied into the closure; writes on either side do not reach the other |
| a local that holds a record, a `String`, an array or a promise | **moved** into the closure when the closure is created; reading the local afterwards is **E3102** (`its ownership moved to the closure that captures it`) |
| a parameter, `self`, a field, a match binding or a loop variable | borrowed: the closure reads the value where it lies, and cannot outlive it (**E3925**) |
| a name an enclosing closure captured | taken from that closure's captures |

A closure owns the whole of a local that it captures, also where it only reads a part of it and the call it is passed to
only borrows the closure. Where the function still needs the local, copy what the closure reads into a `let` before it
(`let mine = word.clone()`) and capture that, or make the closure in a function that is lent the value by a parameter,
which the closure borrows. A value that cannot be dropped, one with a [destructor](#destructors) or one that holds such a
value, is captured by no closure that would own it, since a closure drops what it owns (**E3919**): it is read in these two
ways, or, where it is a `var`, by a `mutates captures` closure, which borrows the variable.

A local captured inside a loop is moved on the first trip, so the second is **E3102**. A capture moves its local
before the call it is an argument of runs, so that call may not also take the local by another argument, nor
have it or a part of it as its receiver (**E3102**). Inside a closure, a captured name is the closure's own
copy, so passing it to a parameter the callee writes is **E2013**; pass a `clone()`.

A closure that writes what it captured is `mutates captures`, and a write to what it borrows is **E3210** or **E2013** (see
[Ownership and Borrowing](#ownership-and-borrowing)). A write to its copy of a scalar that a `mutates` match binding or a
`for mutates` lends is **E2013** too, since the place it is lent from would never see it.

While a closure lives, what it borrows is not replaced: a `mutates` parameter, a `mutates` match binding, the variable of a
`for mutates`, or the `self` of a union, which a method of the union may replace, is not assigned, passed `mutates` or
changed by a method of its own (**E3186**). Its fields may change, and so may the parts of a record's or an array's `self`,
since the closure reads them when it is called. No part of what it reads is moved out, though, nor what that part lies in (**E3186**):
after `var read = (function() gives size(row.names)) as Reader`, whose type `mutates captures`, `keep(row.names)` and `keep(row)` are
refused where `keep` takes its parameter with `consumes`, and `keep(row.notes)` is accepted. Move a `clone()`, take the value with
`exchange`, which leaves another in its place, or move it after the closure's scope. What a `mutates captures` closure changes is not used at all while it lives.
Such a closure does not change what a `let` that it captures too is lent from, `first` after
`let first = try self.names.get(0) ...` where its body changes `self.names`, whether it borrows that place or owns it (**E3186**):
clone what the `let` is bound to.

What a closure borrows is told part by part: one that names `self.names` borrows that part and leaves `self.notes` free, and one
that names `self` alone borrows the whole. One that changes `self.names` and only reads `self.notes` borrows the second to read.
A function value holds the same places written in a call, bound to a name by `let`, `var` or `if let`, chosen by a
conditional, a `match` or a `try`, cast, or captured by another closure:

- In one call, a place that a function value borrows may not overlap another argument or the receiver where either is
  changed (**E3186**): `edit(self.names, f: f)` is refused where `f` reads `self.names` and `edit` changes its first
  parameter, and `edit(self.notes, f: f)` is accepted.
- An `async` call lends its coroutine what its function values borrow until the await. What one reads may be read meanwhile,
  but not changed or moved (**E3943**), and what one changes is not used at all (**E3102**).
- The body of a parallel loop that changes its own element does not call a function value that reads the array, or pass one on
  (**E3962**), as it does not read the array itself: another iteration is changing it.
- The body of `for name in self.names.drain()` does not call a function value that reads `self.names`, or pass one on (**E3186**):
  the walk is moving the elements out. Call it before the loop or after it.

A parameter whose declared type is a type parameter takes no function value that borrows, alone or in a tuple, with `async`
or without, since generic code may store, clone or return what it is given (**E3925**). The code of a function value may be a
closure over a type parameter, which its type does not tell, so a call through one takes none either where that code can
keep it or give it out: where the result can hold a function value (one itself, a tuple, a record, a union or a collection
with one in it, an interface value, a promise of anything), where a `mutates` parameter can, or where the type
`mutates captures`. A call of a `function(Reader) returns Count` takes one.

So a closure over a type parameter whose type shows no such place does not keep what it is lent where the type parameter
stands for a function type, or for a tuple with one (**E3925**). It may ignore the value, or give it to a call of a function
value that cannot keep it; a `clone()`, a named function that is given it and a closure that captures it may keep it. Take the value
with `consumes` where the closure keeps it:

```maxon error
typealias Count = int(0 to u64.max)

typealias Reader = function() returns Count

type Ways uses T where T implements Copyable and Droppable
	export var v as T
	typealias Look = function(T) returns Count

	static function look() returns Look
		return function(x T) gives Self.copies(x) // E3925: this closure may keep 'x' here, which it only borrows
	end 'look'

	static function copies(x T) returns Count
		let held = [x.clone(), x.clone()]
		return held.count()
	end 'copies'
end 'Ways'

typealias ReaderWays = Ways with Reader

function main() returns ExitCode
	let look = ReaderWays.look()
	print("{look(function() gives 1)}\n")
	return 0
end 'main'
```

Where the call must change what the closure reads, let the closure own a copy: `let copy = self.names.clone()` before it, and
`copy` in its body.

**A function value that is only lent does not outlive the call.** A `let` or `mutates` parameter of a function type, or of a
tuple type that holds one, may hold what its caller's closure borrows. It is called, bound to a name, captured by a closure
that does not escape and passed to a function or a method that borrows it, all within the call. It is not returned, stored,
thrown, copied, passed to a `consumes` parameter, to a type parameter or to a call through a function value that can keep it
or give it out (**E3925**), and
neither is a part taken from it (`t.0`, a destructured item, a `clone()` of the tuple) or a part of a tuple that a call lends
back:

```maxon error
typealias Count = int(0 to u64.max)

typealias Reader = function() returns Count

function pair(f Reader, n Count) returns borrowed (Reader, Count)
	return (f, n)
end 'pair'

function kept(f Reader) returns Reader
	return pair(f, n: 1).0 // E3925: 'pair(f, n: 1).0' may be 'f', a borrowed function value that 'pair' lends back
end 'kept'

function main() returns ExitCode
	return 0
end 'main'
```

A function that keeps the value takes it with `consumes`, which receives only function values that own what they hold. An
`async` call that may call a lent one, chosen by a conditional, a `match` or a `try` among others, keeps its promise in the
function: it is awaited or cancelled there (**E3212**).

**A closure that owns what it holds can go anywhere a value can.** A function value is one reference to a record holding the code
and the captures, so a closure may be returned, stored in a field, a container or
a union payload, and passed to `async`. A function named as a value is such a record too, with
nothing captured. A function value that captures nothing, a named function or a closure, is one record that is part of
the program, so neither making it nor copying it allocates. Copies share: `var g = f`, `g = f` and `f.clone()` hold the same closure, except of a
type that [`mutates captures`](#function-types-and-function-values).
A module-level `let` may hold a function value: a function name or a closure that captures nothing.

**A closure that is only lent allocates nothing.** The record of a closure written as an argument of a call that can only
borrow it lies in the frame of the function that writes it, and the closure ends with the statement, which drops what it
owns. The callee calls it, copies it, lends it on or gives it to C as it does any lent function value, and
`scores.sortBy(function(a, b) gives b.compare(a))` makes no allocation for the closure. That is so where all of these hold:

- the closure is written in the call, in parentheses or not;
- the call is of a function or a method, static or generic ones and those of a bound or an interface among them, and is
  no `foreign function`;
- the parameter is declared with a function type and only borrows the value;
- the closure's type does not `mutate captures`;
- neither the result nor the error of the call can hold a borrow or a function value, and a `returns borrowed` result
  is not lent from that parameter;
- the call is not started by `async`, awaited where it starts or not, and stands neither in an argument of an `async`
  call that a later statement awaits nor in a side of a `try` that lends a place.

Every other closure that captures something is a record on the heap, among them one bound to a name first, chosen by a
conditional, a `match` or a `try`, or left to a default, and one given to a call of a function value, to a `consumes`
parameter or where a type parameter stands.

**A closure may not be stored into what it captures.** The record would hold the closure and the closure the
record, and neither would ever be released, so storing a closure — directly, or inside a value holding it —
into a record it captures or a record that record reaches is an error. The store is followed through fields,
elements, payloads, tuples, literals, clones, returned values and the functions a
closure is handed to, in the order the stores run, and each cycle is reported once, at the store that closes
it. Two names for one record that only exist at run time are beyond what the compiler can follow.

- A parameter's type may be omitted when the closure is written directly as a call argument whose parameter
  takes a function type, declared so or a type parameter that [where the result goes](#generic-functions) fixes at
  one: the closure's parameters take that type's parameters, in order, each its type and its convention —
  `scores.sortBy(function(a, b) gives b.compare(a))`, and `function(s, n) gives s.record(n)` where
  `function(mutates Session, Count)` is expected. A convention written on such a parameter must be the expected one,
  and a parameter written with a type keeps the convention it writes; otherwise the closure does not fit
  (**E3005**). A parameter past that function type's arity is **E2003**, and an omitted type anywhere else is
  **E2015**. A member called on an undefined function's result accepts an untyped closure argument, and the call's
  **E3004** is the error reported.
- Write `_` for a closure parameter you do not use.
- Inside an instance method a closure may use `self`; elsewhere `self` is **E2001**.
- Assigning to a captured `let` is an error, as it is outside the closure.
- A captured value answers the same fields, methods and enum or union accessors it answers outside the
  closure.

### Discarded Results

A call on its own line is a statement and its result is dropped. `_ = expr` discards a value that something made
(a call's result); without a `try`, a bare name or other expression that is not a call cannot stand alone as a statement
(**E2001**).
The purity and unused-result rules (`E3064`, `E3065`) are lint rules, which `maxon lint` checks and `build` and `check` leave out.

In generic code a discarded call is judged only where it does the same at every type argument. A call that runs something of a
type argument gets neither code: a method called through a bound, a built-in such as `contains` that compares, copies or drops
elements (`count` and `isEmpty` read none, and are judged), and a generic function or method called at the code's own type
parameters, unless it only takes its values to read them and runs nothing of theirs (`Set.count` is
judged).

For these two rules, `maxon lint --fix` deletes a statement only where doing so keeps what the program does: a statement that
may leave (`return`, `break`, `continue`, `throw`, a failure passed on or taken by a `try` block), reads a `lazy` parameter or
has any effect stays.
It does not keep a program from ending: a call of a function with no effect is deleted though a loop or a recursion in it may
never return, a recursion that would overflow the stack among them.

---

## Expressions

### Operator Precedence

From highest to lowest:

1. **Postfix**: `.` (member access), `()` (call)
2. **Unary**: `-` (negation), `not`
3. **Cast**: `as`
4. **Multiplicative**: `*` `/` `mod`
5. **Additive**: `+` `-`
6. **Shift**: `shl` `shr`
7. **Comparison**: `==` `!=` `<` `>` `<=` `>=`
8. **AND**: `and`
9. **XOR**: `xor`
10. **OR**: `or`
11. **Range**: `to` `upto`
12. **Conditional**: `value if condition else other`

Parentheses override precedence: `(2 + 3) * 5` is `25`. A cast applies to the negated value:
`-x as Small` is `(-x) as Small`.

### Evaluation Order

The parts of an expression are computed in the order the source writes them: the operands of an operator, the
receiver of a call and then its arguments, the elements of a tuple or an array, the key and then the value of each
pair of a map literal, the fields of a record literal, the payloads of a union case and the parts of an
interpolation. A named argument, a field or a payload is computed where it is written, whatever place its
declaration has. The [defaults](#default-values) of the parameters and fields left out are computed after the written
parts, in the order of their declarations. An assignment computes its target before its value, and an
`exchange(place, value: v)` finds its place before it computes `v`, so `v` may not change what holds the place
(**E3186**). A
[conditional expression](#conditional-expression) computes its condition first. The argument of a lazy parameter runs
where the callee reads it, and so does its default where the call leaves it out.

```maxon
typealias Count = int(0 to 1000)

typealias Scores = Map with String, Count

function said(what String, n Count) returns Count
	print("{what} ")
	return n
end 'said'

function sum(z Count, a Count, b Count, c Count = said("c", n: 3))
	print("= {z} {a} {b} {c}\n")
end 'sum'

function name(what String) returns String
	print("{what} ")
	return what.clone()
end 'name'

function main() returns ExitCode
	sum(said("z", n: 0), b: said("b", n: 2), a: said("a", n: 1)) // z b a c = 0 1 2 3
	let scores = [name("ada"): said("36", n: 36), name("alan"): said("41", n: 41)] as Scores
	print("= {scores.count()}\n") // ada 36 alan 41 = 2
	return 0
end 'main'
```

### Arithmetic Operators

| Operator | Meaning | Operands |
|----------|---------|----------|
| `+` | addition | integers, floats |
| `-` | subtraction | integers, floats |
| `*` | multiplication | integers, floats |
| `/` | division (integers truncate toward zero) | integers, floats |
| `mod` | remainder | integers |

- Both operands have the same type. An unaliased integer mixed with a float is promoted to float; two
  typealiases with no common ancestor are **E3005** until one side is cast (see
  [Arithmetic](#arithmetic)).
- Integer arithmetic is 64-bit and never wraps: a result that can leave its range is checked (see
  [Range Checks](#range-checks)).
- `+` is not defined on `String`; use interpolation.
- `bool` values do not take part in arithmetic (**E2004**).

### Division by Zero

Integer division by zero is not undefined behaviour and does not crash: an integer `/` or `mod` whose divisor
**might** be zero **throws** `ArithmeticError.divisionByZero`, so the failure is part of the type system and
behaves identically on every target.

- **The divisor is provably non-zero** — a non-zero literal (`x / 4`), a value whose ranged type excludes 0,
  or a value whose known range excludes 0: the counter of a counted `for` loop between compile-time bounds
  (`i` in `for i in 1 upto 10`), or a sum, difference or product of values with known ranges (constants,
  ranged types, such counters) — and the divide compiles as-is, with no check. A `try` on it is **E3944**.
  (A conversion to a type whose range depends on the target, `ExitCode`, counts as able to fail when it can on
  any target.)
- **The divisor might be zero** — the divide throws, and must be written `try (a / b) otherwise …` (or
  propagated from a function that `throws`), unless a [`try` block](#try-blocks) or a
  [`test` body](#uncaught-errors-in-tests) handles it. A bare divide anywhere else is **E3057**
  (`throwing division requires try`).
- **The divisor is always zero** — a literal `0`, a constant bound to it, or a conditional whose branches all are
  — is **E3103** (`division by zero: the divisor of '/' is always 0`).

```maxon
typealias Amount = int(i64.min to i64.max)

typealias NonZero = int(1 to 1000)

function ratio(a Amount, b Amount) returns Amount
	return try (a / b) otherwise 0 // b may be zero: supply a fallback
end 'ratio'

function share(total NonZero, parts NonZero) returns NonZero
	return try total / parts otherwise panic("overflow") // parts excludes 0: no try
end 'share'

function main() returns ExitCode
	print("{ratio(10, b: 0)} {ratio(10, b: 3)} {share(100, parts: 4)}\n") // 0 3 25
	return 0
end 'main'
```

The error is an `ArithmeticError`, and a zero divisor throws its case `divisionByZero`, which a handler can
match:

<!-- within:
typealias Total = int(0 to 1000)

function average(total Total, count Total)
	...
end 'average'
-->
```maxon fragment
try (total / count) otherwise (e) 'handle'
	match e 'kind'
		divisionByZero then print("nothing to divide by\n")
		overflow or
		negativeShift then break
	end 'kind'
end 'handle'
```

- **`try` covers the whole expression it is written on**, and what may stand after it is any expression in which
  something can fail: a call, an operation, a cast, a field of what a call gives, a conditional, a match or a `try`
  inside it. That holds in every form of `try`: a statement with any `otherwise` or none, a `let`, a `return`, an
  argument, `_ =`, and [the conditional forms](#conditional-try-if-let---try). One in which nothing can fail is **E3944**.
  `try 10 + a / b otherwise 0` covers the division and the addition, which both fail with `ArithmeticError`, so one
  handler answers both. Only a statement written without `try` is held to being a call.
- **Float division** never fails: it follows IEEE 754, so `1.0 / 0.0` is `inf` and `0.0 / 0.0` is `nan`, and
  a `try` on it is **E3944**. There is no float `mod`.
- `i64.min mod -1` is `0` on every target. `i64.min / -1` has no representable quotient: it fails with
  `overflow`, which the division's `try` handles, so `try (i64.min / -1) otherwise 77` gives 77.

### Comparison Operators

| Operator | Meaning |
|----------|---------|
| `==` `!=` | equal, not equal |
| `<` `>` `<=` `>=` | ordering |

All produce `bool`. Numbers, `Character` and `String` support every comparison, a `String` ordered by its bytes;
`bool` supports only `==` and `!=`. A `cstring` (library tiers only) supports only `==` and `!=`, which compare its text byte for byte up to
its NUL terminator, never its address. Comparing two records with `==` calls the type's `equals` method (see
[Equality and Copying](#equality-and-copying)); unions cannot be compared
(**E3066**). Comparing values of different types is **E3005**, two brands of one instance included. A `frozen with T`
operand is compared by its contents with another of its type.

`==` and `!=` call `equals`, and `<`, `<=`, `>` and `>=` call `compare`. A method of either name that takes
one operand besides its receiver may not write that operand or its receiver, directly or through a
function it calls (**E3187**, reported at the method). Operands are only read, so a `let`, a
`var`, a field or an expression compares alike; where an interface requires such a method with a receiver or an operand
that is not `let`, the operator is **E3187** and the method is called by name. Where the method throws, the comparison
throws as the written call does: it needs a `try` (**E3057**), as in `try a == b otherwise false`.

### Logical and Bitwise Operators

The word operators are logical on `bool` operands and bitwise on integer operands:

| Operator | On `bool` | On integers | Example |
|----------|-----------|-------------|---------|
| `and` | logical AND | bitwise AND | `0xF0 and 0x3C` is `48` |
| `or` | logical OR | bitwise OR | `0xF0 or 0x0F` is `255` |
| `xor` | logical XOR | bitwise XOR | `0xF0 xor 0xFF` is `15` |
| `not` | logical NOT | bitwise NOT | `not 0` is `-1` |

On `bool` operands `and` and `or` **short-circuit**: the right side runs only if the left side does not
already decide the result, so a guard on the left can protect the right:

<!-- within:
typealias Level = int(0 to 100)

typealias Levels = Array with Level

function positive(items Levels, i ElementIndex) returns bool
	...
	return ok
end 'positive'
-->
```maxon fragment
let ok = i < items.count() and items.get(i) > 0 // the guard proves the index, so `get` needs no `try`
```

Integer `and`/`or` always evaluate both sides.

### Shift Operators

| Operator | Meaning | Example |
|----------|---------|---------|
| `shl` | shift left | `1 shl 4` is `16` |
| `shr` | shift right | `256 shr 4` is `16` |

- **`shr` fills according to the left operand's type.** A signed value shifts arithmetically
  (`(0 - 8) shr 1` is `-4`); an unsigned alias or a `bits(n)` pattern fills with zeros
  (`u64.max as Word shr 60` is `15`). `shl` always fills with zeros.
- **A `shl` that moves bits out depends on its left operand.** Over a quantity (an integer alias or an unnamed
  range) it fails with `overflow` where the result is past the range of the left operand, so it needs a `try`
  (**E3057** without one): a shift is of its left operand's type, whatever takes the result. Over a
  [`bits(n)`](#bit-patterns--bitsn) pattern it drops the bits and never fails, and a count of `n` or more
  gives 0.
- **Between two integer constants of no alias**, `a shl b` computes the exact product of `a` and 2 to the
  power `b`. As for multiplication, the result must fit between `i64.min` and `u64.max` (**E3005**).
  Both `1 shl 63` and `0 shl 64` fit. Both `3 shl 63` and `1 shl 64` lose bits. To discard high bits,
  use a pattern as the left operand. With `typealias Word = bits(64)`, write `(3 as Word) shl 63`.
  For a negative constant, write its bits in unsigned form, as in `(0xfffffffffffffffe as Word) shl 63` for −2.
- **`shr` never fails for a large count:** it leaves the sign, or 0. No count is reduced modulo 64.
- **A negative count is an error.** A constant one is **E2054**; any other fails with `negativeShift`, which
  needs a `try`.

### Unary Operators

| Operator | Meaning |
|----------|---------|
| `-x` | negation |
| `not x` | logical NOT (`bool`) or bitwise NOT (integer) |

`-` does not chain: write `-(-x)`, since `--x` is a syntax error. `not not x` is allowed.

On a float, `-x` flips the sign bit (IEEE-754 negation), so `-0.0` is a distinct value and `-(0.0)` prints
`-0.0`. Negating an integer is [arithmetic](#arithmetic).

### Conditional Expression

```text
<value> if <condition> else <other>
```

The condition is `bool` and the two branches have [one type](#one-type-for-the-branches). The conditional binds more
loosely than every operator, and chains to the right:

<!-- within:
typealias Reading = int(-1000 to 1000)

function report(x Reading, score Reading, enabled bool)
	...
end 'report'
-->
```maxon fragment
let magnitude = x if x >= 0 else -x
let tier = "gold" if score > 90 else "silver" if score > 70 else "bronze"
print("Status: {"on" if enabled else "off"}\n")
```

The condition runs before either branch whichever way the source orders the text, so a local the condition
moves (an argument to a parameter that keeps it, a variable a closure captures) is moved when the true branch
reads it: **E3102**, as when the condition is hoisted into a `let` before the conditional.

#### One type for the branches

The branches of a conditional, the `gives` arms of a `match`, and a `try`'s value beside its `otherwise` value have one
type, found from all of them at once, so the order they are written in never changes it. It is found as the element type of
an [array literal](#array-and-dictionary-literals) is:

- Numbers of aliases give the alias that all of them implement, and numbers that no alias names are fitted to it:
  `amount if c else 500` is an `int(0 to 500)` over an `amount` of `int(0 to 100)`, and `price if c else 7` is a `Price`.
- Where one branch is a float, the others are converted to it, and the result is a float range that holds what each may
  give: `3.5 if c else 1.0` is a `float(1.0 to 3.5)`, which goes to any float alias that holds it with no cast.
- A class beside an interface that it implements gives the interface, and function values called alike join.
- Tuples, arrays and maps join part by part, and each literal is built as the join: `(1, 2) if c else (500, 2)`.
- A branch with no type of its own, such as `Reading.denied` or `Array.create(0)`, takes the type that the others give.
- A branch that is a conditional or a `match` itself gives its values to the expression around it, so
  `a if c else (b if d else e)`, `(a if c else b) if d else e` and a `match` of the three have one type.

Where the place states the type (an argument, a return, a typed head, a field), each branch is read for that type and made
a value of it, so `takeNamed(Cat.make() if c else Dog.make())` passes either class to an interface parameter. An interface
takes a number as the number it is: `show(id if c else 2.5)` passes the integer `id` or the float, and
`show(amount if c else Level.high)` an `Amount` or a `Level`, where a variable holds one type for both, a float and an
`Amount`.

Branches that no one type holds, such as two unrelated aliases, two classes with no interface written beside them, a
`String` beside an integer or `frozen with T` beside `T`, are refused naming both types: **E2028** at a conditional,
**E3005** at a `match`, **E3059** at a `try`.

### Ranges

`a to b` (inclusive) and `a upto b` (exclusive) produce a range. In a `for` header or a `match` pattern a
range is syntax; elsewhere an integer range is a `Range` or `OpenRange` value that can be stored and
iterated (see [For Loop](#for-loop)).

### `sizeof` and `countof`

Both take a **type** and produce a compile-time `Count`.

- `sizeof(T)` is the bytes that a value of type `T` takes by its declaration, the same on every target:
  - an integer alias, `bits(n)`, `bool`, a float or an enum: its bytes as [Storage](#storage) gives them.
    `sizeof(int)` and `sizeof(float)` are `8`, `sizeof(float32)` is `4`, `sizeof(bool)` is `1`, and `sizeof(ExitCode)`
    is `4`.
  - a record or a tuple: its parts laid out as [Storage](#storage) says, padding counted. A field that is a record or
    a tuple counts by its own parts, whatever holds it, but for one that leads back to the record around it, which is
    a reference and counts `8`. A record with no fields is `8`.
  - a union, by the value it is held as (see [Representation](#representation)). With no payload, it takes what an
    enum of as many cases takes. A union of numbers held in no box takes the number's bytes, twice the bytes of the
    widest of its case's number and its numbers, or `16`: beside a case without a payload, a payload of `int(0 to 254)`
    makes a union of `1` byte, one of `int(0 to u8.max)` a union of `2`, one of `int(i32.min to 0)` a union of `4`, and
    one of `int(i32.min to i32.max)`, `float32` or an 8-byte integer with an unused pattern a union of `8`.
    A `float` or a full-range 8-byte integer beside an empty case makes `16`. Two cases that each carry a byte
    make `2`. Any other union is `8`.
  - anything else, such as a `String`, an array or a function value, is `8`, whatever it takes in memory (an array
    element that is a `String` takes 16).
- Inside a generic body, `sizeof` of any of its type parameters is the size of that parameter's argument: in
  `type Holder uses T, U`, `sizeof(T)` and `sizeof(U)` each answer for their own argument.
- `sizeof` is not the size of any encoded form of a value. For data that leaves the program, such as a file's or a
  protocol's, write the sizes that the format states.
- `countof(T)` is the number of elements a **fixed-size** container type holds: `countof(FixedArray with 3 Int)`
  is `3`. Inside such a container's own body, `countof(Self)` is the count of the instance a method is
  called on: the number its type states, or the record's length for a
  [runtime-sized](#runtime-sized-fixed-arrays) receiver. In a `static function` it is the count of the
  instance the call names, so a static that reads `countof(Self)` or returns `Self`, called through a
  runtime-sized alias, is **E2015**. A default argument reading `countof(Self)` is **E2015** too, because a
  default runs in a helper function of its own that has no count to read. A type with no fixed element
  count — a record, a primitive, a growable `Array`, a runtime-sized `FixedArray with Int` — is refused
  (**E2015**); ask the value for its `count()`, or name a sized alias
  (`typealias Sized = FixedArray with 4 Int`) and take `countof(Sized)`.
- `countof(T)` is also a constant in a [top-level initializer](#top-level-bindings), alone or folded
  (`let last = countof(Vec3) - 1`), and the binding is a `Count`. Such a `let` is a compile-time bound inside a
  function: over `let slots = countof(Vec4)`, `for i in 0 upto slots` proves its counter a
  [`FixedArray` index](#fixed-arrays-and-proven-indices).

```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

type Pair
	export var left as Int
	export var right as Int
end 'Pair'

function main() returns ExitCode
	print("{countof(Vec3)} {sizeof(Pair)} {sizeof(bool)}\n") // 3 16 1
	return 0
end 'main'
```

### Collection Access

Maxon has no subscript operator: `items[0]` is a syntax error. Elements are read and written through
methods, and **every access is bounds-checked** — at compile time where the range analysis proves the index inside
the collection (a [`FixedArray` index proven inside its size](#fixed-arrays-and-proven-indices), a counted loop's
variable over `count()`), and otherwise by a `try`:

- `get(index)` returns the element (a lend, not a copy: see [Moves and Sharing](#moves)), or **throws**
  `ArrayError.indexOutOfBounds` when the index may be at or past `count()`. Where the analysis proves the index
  inside, it needs no `try`, and a `try` there is **E3944**; where it cannot, the access is **E3057** without one.
- `set(index, value:)` replaces an element and throws the same error for an index that may be past the end.
- `first()`, `last()`, `pop()` and `remove(index)` throw when there may be no such element.
- An index is a non-negative integer: a negative literal is **E3005**, and a computed index that may be negative
  is **E3057**.

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

function main() returns ExitCode
	var values = TallyArray.create(0)
	values.push(10)
	values.push(20)
	let second = values.get(1) // 20: proven inside, no try
	let missing = try values.get(5) otherwise 0 // 0: index 5 is out of range
	values.set(0, value: 99)
	print("{second} {missing} {values.first()}\n") // 20 0 99
	return 0
end 'main'
```

**Sizing an array.** An `Array` or `ByteArray` states its capacity when it is created: `create()` with no
argument is **E3195**. `create(0)` makes an empty array; an empty array, a copy of one included, allocates nothing until
something is put in it. `create(n)` makes `n` zero elements and
`create(n, zeroed: false)` an empty array with room for `n`, each in one allocation when the elements take at
most 232 bytes; `n` is an `ElementIndex` and `zeroed:` a literal `true` or `false`. `push(value)` appends; `reserve(n)` grows the
capacity of an existing array without changing `count()`. `resize(n)` changes the length and fills new slots with zero, so `resize` and
`create(n)` are available only for elements stored inline — integers, floats, `bool`, payload-free enums and
unions — whose type admits zero. For an array of records, strings, promises or other managed values, of an alias whose
range excludes 0 (`int(1 to 100)`), or of an enum or union whose raw values (tags) include no 0, `resize` and
`create(n)` are **E3106**, as are `create(n, zeroed: true)` and `FixedArray.create` (which takes
`value: v` for such an element, as [runtime-sized fixed arrays](#runtime-sized-fixed-arrays) states); create with
`create(n, zeroed: false)`, grow with `push` or `growFilled(n, value:)` naming a case, and shrink with
`truncate(n)`:

```maxon
typealias Names = Array with String

function main() returns ExitCode
	var names = Names.create(0)
	names.growFilled(3, value: "") // three empty strings
	names.push("ada")
	names.truncate(2)
	print("{names.count()}\n") // 2
	return 0
end 'main'
```

A generic body is compiled once for every instantiation, so it is judged by all of them: `create(n)` over its
type parameter is **E3106** when any instantiation of the type is at an element with no zero value, and so is
`resize` in a body you write. The standard library's own `resize` is not refused, because `Map` and `Set` fill
the slots they read.

### Fixed Arrays and Proven Indices

A `FixedArray with N T` holds exactly `N` elements, and `N` is part of its type: `FixedArray with 3 Int`
and `FixedArray with 4 Int` are different types. The compiler therefore answers at each `get` or `set`
whether the index lies inside `0 to N-1`:

- **A proven index makes the access total.** The call cannot throw, is written without `try`, and a `try`
  on it is **E3944**. An index is proven when it is a constant inside the size, a value whose ranged type
  lies inside (`typealias Slot = int(0 to 3) implements ElementIndex` for a `FixedArray with 4`), the
  counter of a counted `for` loop whose bounds are known at compile time and lie inside (literals,
  `countof(T)`, folded constants), or a sum, difference or product of values with known ranges whose
  computed range lies inside.
- **A constant index at or past the size** is **E3005** (`Value 4 is outside the range of the indices of
  'FixedArray with 4' (int(0 to 3))`).
- **Any other index** is checked at run time and throws `ArrayError.indexOutOfBounds`, so the call needs
  `try`; a bare call is **E3057**, with the hint to give the index a ranged type within `int(0 to N-1)`.
  An `ElementIndex` or `Count` parameter, a `var` stepped by a `while` loop, a call result and a
  reassigned `var` (except at a read where it still holds a known constant, which is that constant) are
  such indices, and so is every index inside an `extension FixedArray`, where the count is known only at
  run time.

The same known ranges prove a divisor non-zero (see [Division by Zero](#division-by-zero)).

```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec4 = FixedArray with 4 Int

typealias Slot = int(0 to 3) implements ElementIndex

function read(v Vec4, at Slot) returns Int
	return v.get(at) // proven by the parameter's type
end 'read'

function main() returns ExitCode
	var v = Vec4.create()
	for i in 0 upto countof(Vec4) 'fill'
		v.set(i, value: (i * 10) as Int) // proven by the loop bounds
	end 'fill'
	print("{read(v, at: 2)} {v.get(3)}\n") // 20 30
	return 0
end 'main'
```

#### Runtime-sized fixed arrays

A `FixedArray with T` with no count is **runtime-sized**: its length is chosen when it is built and belongs
to the value, not to the type. `Buf.create(n)` through `typealias Buf = FixedArray with Int` builds one
zeroed heap record of `n` elements, and `Buf.create(n, value: v)` one whose every element starts as `v`. The
length is fixed at creation, so `push` and `reserve` are refused. `refill(v)` writes `v` into every element of an
existing fixed array in place. `count()` loads the record's length, and `get` and `set` check against it at run time: no index is proven inside a
runtime-sized array, so both need `try` (a bare call is **E3057**).

- **The length `n`** is checked as `Array.create(n)`'s is. A plain integer, an `ElementIndex` or a `Count`
  is accepted, range-checked at run time where the compiler cannot prove it non-negative. A value of another
  named integer type is **E3005**, with the hint to cast it `as ElementIndex`.
- **A constant `n`** gives the type `FixedArray with n T`, unbranded, so every property of a sized fixed array
  applies: `count()` is the constant and indices are proven against it. A constant is a literal, a `let`
  bound to a constant, a top-level `let`, a folded `countof(...)` expression, or a `var` read where it holds a
  constant. A constant `0`, or one above `4294967295`, is **E2069**.
- **The element** is an integer, a `bool`, a float or a managed value (a `String`, a record, an array or a
  union); any other element is **E2015**. A managed element, an element whose range excludes 0, and an enum or
  union whose raw values include no 0 are **E3106** unless `value: v` is given, because otherwise every slot
  starts as zero. A generic type holding a `FixedArray with N T` over its type parameter `T` is **E3106** at
  its `create()` when any instantiation of it is at such an element.
- **A sized array widens to a runtime-sized one.** A `FixedArray with N T` is accepted where a
  `FixedArray with T` is declared, in an argument, a return or a field store; the reverse is **E3005**. A
  conditional, a `match`, a `try ... otherwise` and the type arguments inferred for a generic type that meet
  a sized and a runtime-sized array give the runtime-sized type, whichever is written first.
- **A literal through a runtime-sized alias is sized.** `Buf from [10, 20, 30]` is a `FixedArray with 3 Int`.
- **`create` takes the form its type has (E3194).** A type-sized alias takes no length (`Vec3.create()`, or
  `Vec3.create(value: v)`), a runtime-sized alias takes one and an optional `value:` (`Buf.create(n)`,
  `Buf.create(n, value: v)`), and any other argument is refused: for a growable buffer write
  `Array.create(n, zeroed: false)`.
- **A count is an integer literal.** `FixedArray with K Int`, `with -3 Int` and `with 3.5 Int` are **E2069**.

```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

typealias Buf = FixedArray with Int

function total(values Buf) returns Int
	var sum = 0 as Int
	for i in 0 upto values.count() 'each'
		sum = try sum + values.get(i) otherwise panic("overflow")
	end 'each'
	return sum
end 'total'

function main() returns ExitCode
	var v = Vec3.create()
	v.set(1, value: 7)
	let literal = Buf from [10, 20, 30]
	let zeros = Buf.create(literal.count())
	print("{total(v)} {literal.get(2)} {total(zeros)}\n") // 7 30 0
	return 0
end 'main'
```

The collection types and their full method lists are in the [standard library reference](STDLIB_REFERENCE.md).

---

## Statements

Maxon statements are newline-delimited: one statement per line, no semicolons. Every block — `if`,
`else`, `while`, `for`, `match`, `try` — opens with a quoted **block label** and closes with `end` and the
same label. A missing label is **E2010** (`Expected a label`), and an `end` that names a different label is **E2008**.

### Line Breaks Inside Brackets

Layout is what `maxon fmt` writes; the compiler requires only indentation, one statement per line, labels, directives
at the start of their line, the blank line after [clauses](#clauses) that stand below their declaration,
and the encoding rules. A line break inside parentheses, brackets or braces is
whitespace: a call, a parameter list, a tuple, a literal and a parenthesized expression may be written across lines, and
`fmt` writes what they hold on one line. A line break joins only inside brackets that close later in the file: after one
that never closes, the line ends there, as if the bracket were not there, so that line is refused and the declarations
after it are read. A code line indented with a space, or more than one tab deeper than the line above, is **E2001**.
Spacing is not checked, nor is any other blank line: the compiler accepts several spaces or a tab between tokens,
trailing whitespace and more blank lines anywhere, and `fmt` writes the normal form:

- A line is indented with tabs, one per level; a blank line holds nothing.
- Tokens on a line are separated by exactly one space, or by none (after `(`, before `)` and `,`, before the `(` of a
  call). A comment after code is separated from it by one space.
- A declaration's [clauses](#clauses) are on its line where that is at most 120 columns, and else each below it. `fmt`
  breaks no other line by width.
- One blank line separates two top-level declarations, comes before each function of a type, an enum or a union, and
  follows clauses that stand below their declaration. A requirement of an interface whose clauses stand below
  it has one before it too, unless it is the first line of the interface's body. There are no other blank lines, none
  inside a function body.

`fmt` turns `add(`, `1,`, `b: 2` and `)` on four lines into `add(1, b: 2)`, and a comment between them into a `//`
comment after the line.

A `match` expression or a block handler inside brackets, as in an argument, keeps its lines: the break after the label that
ends its header opens a block whose arms or statements stand one per line, one tab deeper than the code line the statement
starts on, and whose closing `end` stands at that indentation and goes on in the brackets (`f(match a 'm'`, the arms,
`end 'm', 2)`). The condition of a `#if` or `#elseif` is written on one line.

### Expression Statements

A call on its own line is a statement, a method call on a parenthesized receiver (`(b).bump()`) included.
Its result must be used or explicitly discarded (see
[Discarded Results](#discarded-results)):

<!-- within:
typealias Tally = int(0 to 1000)

function incrementAndGet() returns Tally
	print("incremented\n")
	return 1
end 'incrementAndGet'

function main() returns ExitCode
	...
	return 0
end 'main'
-->
```maxon fragment
print("hello\n")
_ = incrementAndGet()
```

### Return

```text
return <expression>
return
```

A function with a `returns` clause must return a value on every path; a path that falls off the end is
**E3013** (`missing return statement`). A `while true` loop that no `break` targets has no end to fall
off, so a function whose `return`s are all inside such a loop is missing none. A function without `returns`
uses a bare `return`, or none.

A function whose every path ends in `panic`, `Process.exit` or a call of such a function never returns. A call of it
ends its path, so no `return` is needed after it, and it may stand as an `otherwise` value. A function that states
`throws`, writes no `return` and ends with a `throw` always throws, and a `try` that passes its failure on ends its path
too. A closure is a function of its own: a `return` in one is none of the function that writes it.

`build`, `check` and `test` accept a statement that can never run after a call or a block that always leaves.
`maxon lint` reports it as **E3229**:

- after a call of a function that never returns, or a `try` that passes on the failure of one that always throws;
- after an `if`, a `match` or a `try` whose every branch leaves;
- after a `while true` loop that no `break` leaves.

Each stretch of such statements gets one finding, at its first statement, and the message names what leaves, as in
`unreachable code after the call of 'fail', which never returns`. `maxon lint --fix` deletes the stretch. A comment on
or between the dead statements keeps the fix away; one before the first or after the last stays while the code goes. A
statement after a `return`, `throw`, `break`, `continue`, `panic` or `Process.exit` is **E3071** instead, an error of
every compile.

Nothing is reported in these cases:

- **An `#if` may decide.** A function whose call leaves holds an `#if` or is declared inside one, or never returns by
  way of such a function, so another target or build option may let the call come back. Nor is anything reported where a
  directive stands in what leaves or among the statements after it, or in a function that writes a `return`, or without
  `throws` a `throw`, only inside an `#if` of its own. An `#if` around the whole function changes nothing.
- **The call may reach another function.** A call counts only by a function's own name, outside a type: `fail()` of a
  function of the same module, or after one word, as `util.fail()` or `Process.exit`. A method, a static of a type or
  an alias, a call through a value, a call inside a `type` or an `extension`, a bare name of another module's function,
  a longer path such as `a.b.fail()`, and a name that a branch left out also writes are taken to come back, since a
  `#if` may choose what they reach. So is a call of a function that never returns only by way of such a call.
- **The language needs the statement as the end of the path.** After a `while true` loop inside another block, a
  `return`, `throw`, `panic` or other statement that leaves is what ends that block, since the loop alone does not. The
  statement after such a loop that makes its function one that never returns stays too, as does the last `throw` that
  makes a function one that always throws.

### Variable Declaration and Assignment

```maxon
function main() returns ExitCode
	var count = 10 as Count
	let limit = 20
	count = count + limit
	return 0
end 'main'
```

Assigning to a `let` is **E2013**. Assigning a variable to itself (`x = x`, `p.x = p.x`) has no effect
and is **E3067**. See [Variables](#variables) for the full rules.

A `try` before a target covers the call that lends the place, as in `try items.get(i).weight = 0`, and passes its
failure on before anything is written. Such a `try` takes no `otherwise`: a [`try` block](#try-blocks) handles the
failure there.

### Tuple Assignment

Assign the elements of a tuple to existing `var`s, declare new names in the same pattern, or discard
elements with `_`:

<!-- within:
typealias Amount = int(i64.min to i64.max)

function makePair(a Amount, b Amount) returns (Amount, Amount)
	return (a, b)
end 'makePair'

function main() returns ExitCode
	...
	return 0
end 'main'
-->
```maxon fragment
var x = 0 as Amount
var y = 0 as Amount
(x, y) = makePair(10, b: 32) // x = 10, y = 32
(x, let z) = makePair(3, b: 4) // x existing, z newly declared
(y, _) = makePair(5, b: 6) // discard the second element
```

- Every name without `var`/`let` must already be a `var`; a `let` target is **E2013**.
- The number of names must match the tuple's element count (**E3005**).

### If Statement

```text
if <condition> 'label'
	<statements>
end 'label'
```

`else` follows the closing `end` on the same line and opens its own labelled block. An else-if chain
nests another `if` in that position:

<!-- within:
typealias Size = int(0 to 1000)

function describe(size Size)
	...
end 'describe'
-->
```maxon fragment
if size == 0 'zero'
	print("empty\n")
end 'zero' else if size < 10 'small'
	print("small\n")
end 'small' else 'large'
	print("large\n")
end 'large'
```

- The condition must be `bool`; there is no implicit truthiness.
- `if <condition> then <statement>` is a one-line `if`, with no label, `end` or `else`. It takes no declaration
  and no block, and is no `match` arm's action (**E2049**).
- An empty block is **E3082**. A block holding only a comment is empty too, since a comment is not a
  statement. This applies to every `if`, `else`, `while`, `for` and `try … otherwise` block.

### While Loop

```maxon
function main() returns ExitCode
	var i = 0 as Count
	while i < 10 'loop'
		print("{i}\n")
		i = i + 1
	end 'loop'
	return 0
end 'main'
```

A `while` whose condition is the literal `true` is left only by a `break`, or by a `return`, a `throw` or a panic in it. Any other
condition is one that may fail, though it is always true: after `while always` or `while not false` the end of the loop counts as
reached.

### For Loop

`for … in` iterates anything that implements `Iterable`: arrays, strings, maps, sets, lists, ranges and
your own types.

```maxon
function main() returns ExitCode
	let numbers = [1, 2, 3, 4, 5]
	for num in numbers 'loop'
		print("{num}\n")
	end 'loop'
	return 0
end 'main'
```

The element of a `let` array, map, tuple or `FixedArray` literal keeps the range its literal elements span, so
it fits any alias that admits all of them.

**Ranges.** `a to b` is inclusive and `a upto b` excludes `b`. Integer and `Character` ranges are both
supported:

```maxon
function main() returns ExitCode
	for i in 1 to 5 'inclusive' // 1, 2, 3, 4, 5
		print("{i}")
	end 'inclusive'
	for i in 1 upto 5 'exclusive' // 1, 2, 3, 4
		print("{i}")
	end 'exclusive'
	for c in 'a' to 'z' 'letters'
		print("{c}")
	end 'letters'
	return 0
end 'main'
```

A character range visits scalar values, so one whose bounds straddle U+D800 to U+DFFF skips that block.

In a `for` header a range compiles to a counted loop with no allocation. The counter is immutable inside
the body (assigning it is **E2013**) and takes its type from the bounds: a literal bound adopts the other
bound's alias, so `for i in 0 upto xs.count()` counts in `Count`. Between two literal bounds the counter
is a value whose range is known — `[0, 10)` for `0 upto 10` — and each use is checked at compile time
against the alias it reaches, as a literal is, under the conditions that lead to that use; a `let`
computed from it carries the computed range the same way.

Anywhere else an integer range is
a value: `a to b` is a `Range` and `a upto b` an `OpenRange`, both `Iterable`, so a range can be stored,
passed and iterated later:

```maxon
function main() returns ExitCode
	let r = 1 upto 4
	for x in r 'loop'
		print("{x}") // 1, 2, 3
	end 'loop'
	return 0
end 'main'
```

**Destructuring.** When the elements are tuples — a map yields `(key, value)` — the loop variable can be
a tuple pattern:

```maxon
function main() returns ExitCode
	let ages = ["ada": 36, "alan": 41]
	for (name, age) in ages 'loop'
		print("{name}: {age}\n")
	end 'loop'
	return 0
end 'main'
```

**Positions.** `for (i, x) in xs.enumerated()` binds each element's index, an `ElementIndex`, to `i`. It and
`drain()` are forms of the `for` over a value; written on a type's name, each calls the type's static function.

```maxon
function main() returns ExitCode
	let names = ["Alice", "Bob", "Charlie"]
	for (i, name) in names.enumerated() 'loop'
		print("{i}: {name}\n")
	end 'loop'
	return 0
end 'main'
```

**Notes:**
- The loop variable is a `let` that lends each element read-only: reassigning it, calling a `mutates` method on it
  or storing into a field of it is **E2013**. `for mutates x in xs` lends each element to change in place, and needs
  a source that is a `var`, a `mutates` parameter or a field of a mutable `self`.
- The loop holds its source while the body runs where its iterator borrows the collection, as every library collection's
  does, so a body that changes the collection itself is **E3186**. An iterator that holds only values of its own leaves the
  collection free to change.
- The type's own `createIterator()` or one that an extension of it adds makes the iterator.
- Where `createIterator()` returns an iterator of its own (`returns Iter`, as every library collection's does), each loop
  obtains a fresh one, so a collection can be re-iterated and nested loops over one collection are safe.
- Where `createIterator()` lends an iterator that the collection holds (`returns borrowed Iter`), the loop moves that
  iterator on in place: the next loop goes on where the last one stopped. An `advance(mutates self)` then changes the
  collection, which must be a `var`, a `mutates` parameter or a field of a mutable `self` (**E2013**, and **E3197** for a
  frozen value; an interface's requirement must be `createIterator(mutates self)`), and a loop over the same collection
  inside the body is **E3186**. An iterator that is lent only to be read, as one in a `let` field is, cannot be moved on
  (**E2013**; see [Returning a Borrowed Place](#returning-a-borrowed-place)).
- Write `_` for a variable you do not need: `for _ in items 'loop'`, `for (key, _) in pairs 'loop'`.

### Break and Continue

```text
break              // leave the innermost loop
break 'label'      // leave the labelled enclosing loop
continue           // next iteration of the innermost loop
continue 'label'   // next iteration of the labelled enclosing loop
```

```maxon
function main() returns ExitCode
	var total = 0 as Count
	for i in 0 upto 3 'rows'
		for j in 0 upto 3 'cols'
			if j == 2 'skip'
				continue 'rows'
			end 'skip'
			total = try total + i + j otherwise panic("overflow")
		end 'cols'
	end 'rows'
	print("{total}\n") // 9
	return 0
end 'main'
```

A label may name the construct a bare `break` or `continue` already leaves. It is needed to reach an outer
loop, including from inside a `match` arm (where a bare `break` leaves the `match`).

A jump written in a `match`'s subject, a `while`'s condition or what a `for` walks, as the `break` of a
`try` there is, belongs to what is around that statement. A `match` that a `break` leaves may be followed
by more code even where every arm returns, so a function that returns a value needs a `return` after it.

### Match Statement

`match` compares a value against patterns, one arm per line. Each arm is `pattern then <statement>` — a
single statement.

```maxon
typealias Score = int(i64.min to i64.max)

typealias Category = int(0 to 3)

function classify(n Score) returns Category
	match n 'check'
		0 then return 1
		1 to 5 then return 2
		6 upto 10 then return 3
		default then return 0
	end 'check'
end 'classify'
```

**Patterns:**

| Pattern | Matches |
|---------|---------|
| `42`, `2.5`, `"text"`, `'c'` | a single value |
| `a to b` | an inclusive range: `1 to 5` is 1 through 5 |
| `a upto b` | a range excluding `b`: `1 upto 5` is 1 through 4 |
| `min upto b`, `min to b`, `a to max` | an open-ended range: `min upto 0` is every negative value |
| `caseName` | an enum or union case (bare name, never `Type.case`) |
| `caseName(x, y)` | a union case, binding its associated values |
| `p1 or` ⏎ `p2` | any of several patterns, one per line |
| `default` | anything not matched above; must be the last arm |

Range patterns work on integers, floats and `Character`. Each bound is a
literal, or `min`/`max` for an open end. On an integer `min` and `max` are the type's own bounds; on a float or a `Character` an open end compares nothing on that side. A range covering exactly one value (`5 to 5`, `'a' upto 'b'`) is an error — write the
value. Covering a value or case twice is also an error.

A float pattern compares as `==` and `<=` do, so `0.0` matches `-0.0` and a NaN matches no pattern and reaches `default`. An integer
literal on a float subject is its double (`1 to 5`, `0 then`), and a pattern outside the range of a ranged float subject (`float(0.0 to 1.0)`)
is **E3005**, as it is for an integer. On a float32 subject a literal is rounded to a float32, as
[everywhere](#single-precision--float32). A bound of a range is held to the subject's type as a value pattern is: `-1 to 2` over a
`Count`, a `bits(64)` value or an `int(0 to u64.max)` is **E3005** at `-1`.

**Alternatives.** An arm covering several patterns joins them with `or`, **one alternative per line**; the
last alternative carries `then` and the body. Two alternatives on one line are an error.

<!-- within:
typealias Score = int(0 to 100)

function report(score Score)
	...
end 'report'
-->
```maxon fragment
match score 'grade'
	90 to 100 or
	85 to 89 then print("A\n")
	70 to 84 then print("B\n")
	default then print("C\n")
end 'grade'
```

**Exhaustiveness.** A match on an enum or union must name every case (**E2026** lists the missing ones).
A plain `default` arm on an enum or union is **E2046**: when a case is added later, a silent default would
absorb it. To ignore some cases, name them in an `or`-chain ending in `break`; to treat them as a bug or an
error, use `default panic("…")` or `default throws` (below). Matches on other types (integers, floats,
strings, characters) always need a `default` arm (**E2026**), whatever their patterns cover.

```maxon
enum Level
	trace
	info
	warning
	error
end 'Level'

function report(level Level)
	match level 'filter'
		error then print("error!\n")
		trace or
		info or
		warning then break
	end 'filter'
end 'report'
```

There is no range over enum or union cases (`trace to warning` is an error): a case declared inside the
span later would be absorbed without anyone deciding about it.

**Break and fallthrough.** `break` in an arm leaves the `match`; `break 'label'` leaves an enclosing loop.
`<statement> and fallthrough` runs the arm and then the next arm's body without testing its pattern:

<!-- within:
typealias Key = int(0 to 10)

function total(x Key) returns Count
	...
	return result
end 'total'
-->
```maxon fragment
var result = 0 as Count
match x 'cascade'
	1 then result = result + 10 and fallthrough
	2 then result = result + 20
	default then result = 100
end 'cascade'
// x == 1 gives 30, x == 2 gives 20
```

**Union payloads.** `caseName(a, b)` binds a union case's associated values for that arm, and
`caseName(mutates a, b)` lends `a` to be [changed in place](#changing-a-payload-in-place):

```maxon
typealias Amount = int(i64.min to i64.max)

union Outcome
	success(value Amount)
	failure(code Amount, message String)
	pending
end 'Outcome'

function show(r Outcome)
	match r 'handle'
		success(v) then print("ok {v}\n")
		failure(_, message) then print("failed: {message}\n")
		pending then print("waiting\n")
	end 'handle'
end 'show'
```

**Notes:**
- An arm body is one statement. Block-opening statements (`if`, `while`, `for`, a nested `match`, a
  multi-line `try`) are **E2049** — call a function instead. Every single-line `try` form is allowed.
- Arms use bare case names; `Level.trace` in an arm is **E3075**.
- Discard a binding with `_`: `pair(_, second)`. To ignore all of a case's
  payload, omit the parentheses (`success then …`).
- `and fallthrough` cannot follow `return`.

### Match Expression

A match that produces a value uses `gives` instead of `then`:

<!-- within:
function gradePoints(letterGrade String)
	...
end 'gradePoints'
-->
```maxon fragment
let points = match letterGrade 'convert'
	"A" gives 4
	"B" gives 3
	"C" gives 2
	default gives 0
end 'convert'
```

The `gives` arms have [one type](#one-type-for-the-branches). `and fallthrough` is not allowed in a match expression, and
a match expression is no target of `break`, since every arm must yield a value or leave: a `break` in an
arm, bare or naming the expression's label, is **E2001** unless a loop or `match` statement inside the arm
takes it. A labelled `break` may leave a loop or `match` statement around the expression
(`otherwise break 'each'`).

**Diverging arms.** An arm may leave instead of producing a value, with `panic("…")` or
`throws ErrorType.case`. The result type comes from the `gives` arms; a diverging arm still counts toward
exhaustiveness. `throws` requires the enclosing function to declare that error type.

```maxon
typealias Amount = int(0 to 10)

enum Color
	red
	green
	blue
end 'Color'

function weight(c Color) returns Amount
	return match c 'weigh'
		red panic("red has no weight")
		green gives 1
		blue gives 2
	end 'weigh'
end 'weight'
```

### Default Throws and Default Panic

`default throws ErrorType.case` and `default panic("message")` are the two `default` forms allowed on an
enum or union, in both match statements and match expressions:

- **`default throws`** throws the error when no arm matches. The enclosing function must declare
  `throws ErrorType`, and the caller handles it with `try`.
- **`default panic("…")`** stops the program with that message (see
  [Panic](#panic)). Use it for cases that indicate a bug.

```maxon
typealias Amount = int(i64.min to i64.max)

union Shape
	circle(radius Amount)
	square(side Amount)
	triangle(base Amount, height Amount)
end 'Shape'

union ShapeError implements Error
	unsupported(name String)
end 'ShapeError'

function area(shape Shape) returns Amount throws ShapeError
	return match shape 'calc'
		circle(r) gives try 3 * r * r otherwise panic("overflow")
		square(s) gives try s * s otherwise panic("overflow")
		default throws ShapeError.unsupported("triangle")
	end 'calc'
end 'area'

function main() returns ExitCode
	let a = try area(Shape.square(4)) otherwise 0
	print("{a}\n") // 16
	return 0
end 'main'
```

---

## Error Handling

Maxon has two kinds of failure:

- **Errors** are expected outcomes — a missing file, invalid input. A function declares the error type it
  `throws`, and every caller handles it with `try`. There are no exceptions that unwind silently, no null
  values and no optional types.
- **Panics** are bugs — a broken invariant, an out-of-range value reaching a checked place. A panic stops
  the program with a message and its source location, and cannot be caught.

### Defining Error Types

An error type is an `enum` or a `union` that implements `Error`:

```maxon
typealias HttpCode = int(100 to 599)

enum FileError implements Error
	notFound
	permissionDenied
	alreadyExists
end 'FileError'

union FetchError implements Error
	timedOut
	status(code HttpCode)
end 'FetchError'
```

A union error carries data about the failure, read back with `match`. Only enum and union values can be
thrown; throwing a record is **E3005** (`throw requires an error enum value`).

### Throwing Functions

A function that can fail declares its error type with `throws`, after any `returns`:

```maxon
typealias Amount = int(i64.min to i64.max)

enum ParseError implements Error
	empty
	invalidSyntax
end 'ParseError'

function parseDigit(s String) returns Amount throws ParseError
	if s.isEmpty() 'empty'
		throw ParseError.empty
	end 'empty'
	return match s 'digit'
		"0" gives 0
		"1" gives 1
		"2" gives 2
		default throws ParseError.invalidSyntax
	end 'digit'
end 'parseDigit'

function requireName(name String) throws ParseError
	if name.isEmpty() 'missing'
		throw ParseError.empty
	end 'missing'
end 'requireName'
```

`throw` is legal only in a function that declares `throws`, and the value must be of the declared type.

A function that declares `throws` must be able to throw: its body needs a `throw`, a `default throws`, an
`otherwise` that throws, or a bare `try` that passes an error on (see [Error Propagation](#error-propagation)).
A clause with none of these is an error, since every
caller would handle an error that cannot arrive. A handled `try … otherwise`, an `if try`, and a `throw`
caught by a [`try` block](#try-blocks) keep the error inside the function. A method implementing an interface
requirement keeps the clause the requirement fixes (**E3016**).

### Panic

`panic("message")` stops the program. The message may be interpolated. The program writes the message with
its source location to stderr and exits with code **2**:

```maxon
typealias Amount = int(i64.min to i64.max)

function processValue(x Amount) returns Amount
	if x < 0 'negative'
		panic("processValue: negative input, got {x}")
	end 'negative'
	return try x * 2 otherwise panic("overflow")
end 'processValue'

function main() returns ExitCode
	print("{processValue(-3)}\n")
	return 0
end 'main'
```

```text
panic at main.maxon:5: processValue: negative input, got -3
stack trace, build 142f07ab6490cc72
main thread: 0x3772 0x3745 0x370d 0x3665 0x36a1 0x88ba 0x88f2 0x338 0x352 0x2bb
main thread:
  in export::processValue at main.maxon:5:3
  in export::main at main.maxon:11:2
```

The first line says what happened. The next two are the build ID of the executable and the calls that led there, as offsets
in the program's code. The lines after them name those calls, which the program reads from its `.mxdbg` sidecar: they are
written where the sidecar is beside the executable, as `maxon build` leaves it and as `maxon execute`, `maxon run <task>` and
`maxon test` run a program. Without it the offsets stand alone, and `maxon debug --symbolize` names them from a copy of the
build's sidecar (see [Stack traces](CLI_REFERENCE.md#stack-traces)). A `wasm32-wasi` program writes the first line only.
A panic ends the process at once, and a value still alive is not ended: no destructor runs and nothing is dropped. A
recursion that outgrows its stack stops with `panic: stack overflow`, a stack trace and exit code 2 on every native target, and so does one
whose calls lend one another more than 256 MiB of values. Where the full stack ends in a fault, as that of a program that runs no green thread does, the line
goes on with ` at rip=0x<address> diag_base=0x<address>`: `diag_base` is where the program's code starts in memory, against which `maxon debug --symbolize` maps
`rip` to its line. A range failure, a negative shift count and
`i64.min / -1` are not panics: they are `ArithmeticError` failures covered by `try` (see [Range Checks](#range-checks)).

Use `panic` for invariant violations and unreachable paths; use `throw` for conditions a caller should
handle.

### Calling Throwing Functions

Every call to a throwing function — including a call to a throwing interface method and an `await` of a
throwing promise — is marked with `try`, except inside a [`try` block](#try-blocks) or a
[`test` body](#uncaught-errors-in-tests), whose handler takes it. Anywhere else a call without it is
**E3057** (`throwing function requires try`), naming the function as it was declared
(`'stdlib.Expect.equal'`). `try` is followed by exactly one of:

- **nothing** — propagate the error to the caller ([Error Propagation](#error-propagation)), or
- an **`otherwise`** clause that handles it.

### Handling Errors with `otherwise`

#### Default Value

<!-- within:
enum ParseError implements Error
	empty
	invalidSyntax
end 'ParseError'

typealias Number = int(0 to 1000000)

function parseDigit(text String) returns Number throws ParseError
	if text == "" then throw ParseError.empty
	if text == "7" then return 7
	throw ParseError.invalidSyntax
end 'parseDigit'

function read(text String)
	...
end 'read'
-->
```maxon fragment
let digit = try parseDigit(text) otherwise 0
```

If the call throws, the expression takes the fallback value, which has [one type](#one-type-for-the-branches) with the
call's result. A plain integer literal outside the alias of the result is **E3005**, and a float beside an integer result,
integers that are all computed beside a float result and an array beside a view result are **E3059**.

Where the call lends a place, as an element of an array, the expression lends the fallback too: a value made there lives
until the block ends, and nothing can end it, so its type must be `Droppable` (**E3919**).

#### Ignore

<!-- within:
enum NameError implements Error
	blank
end 'NameError'

function requireName(name String) throws NameError
	if name == "" then throw NameError.blank
end 'requireName'

function greet(name String)
	...
end 'greet'
-->
```maxon fragment
try requireName(name) otherwise ignore
```

Discards the error. Reserve it for best-effort work such as cleanup.

#### Panic

<!-- within:
typealias Slot = int(0 to 100)

typealias SlotNumbers = Array with Slot

function pick(slots SlotNumbers, index ElementIndex)
	...
end 'pick'
-->
```maxon fragment
let slot = try slots.get(index) otherwise panic("unreachable: index was validated")
```

Turns an error that cannot happen into a panic, instead of hiding it behind a made-up default.

#### Single Statement

`return`, `break`, `continue` or `throw` on the error path:

<!-- within:
enum ParseError implements Error
	empty
	invalidSyntax
end 'ParseError'

function parseDigit(text String) returns Amount throws ParseError
	if text == "" then throw ParseError.empty
	if text == "7" then return 7
	throw ParseError.invalidSyntax
end 'parseDigit'

...
-->
```maxon fragment
typealias Amount = int(i64.min to i64.max)

typealias StringArray = Array with String

enum AppError implements Error
	badInput
end 'AppError'

function firstDigitOrMinusOne(text String) returns Amount
	let value = try parseDigit(text) otherwise return -1
	return value
end 'firstDigitOrMinusOne'

function sumDigits(parts StringArray) returns Amount
	var total = 0 as Amount
	for part in parts 'each'
		let d = try parseDigit(part) otherwise continue // skip bad parts
		total = try total + d otherwise panic("overflow")
	end 'each'
	return total
end 'sumDigits'

function strictDigit(text String) returns Amount throws AppError
	return try parseDigit(text) otherwise throw AppError.badInput // convert the error
end 'strictDigit'
```

Each statement follows its usual rules: `break` and `continue` need a loop, `throw` needs a `throws` clause,
and `return` needs an enclosing function (see [Top-Level Bindings](#top-level-bindings) for a handler in an
initializer).

#### Block Handler

<!-- within:
enum ParseError implements Error
	empty
	invalidSyntax
end 'ParseError'

typealias Number = int(0 to 1000000)

function parseDigit(text String) returns Number throws ParseError
	if text == "" then throw ParseError.empty
	if text == "7" then return 7
	throw ParseError.invalidSyntax
end 'parseDigit'

function read(text String) returns ExitCode
	...
	return 0
end 'read'
-->
```maxon fragment
try parseDigit(text) otherwise 'failed'
	print("could not parse {text}\n")
	return 1
end 'failed'
```

#### Block with Error Binding

`otherwise (e)` binds the error value for a `match`:

<!-- within:
enum ParseError implements Error
	empty
	invalidSyntax
end 'ParseError'

typealias Number = int(0 to 1000000)

function parseDigit(text String) returns Number throws ParseError
	if text == "" then throw ParseError.empty
	if text == "7" then return 7
	throw ParseError.invalidSyntax
end 'parseDigit'

function read(text String)
	...
end 'read'
-->
```maxon fragment
try parseDigit(text) otherwise (e) 'failed'
	match e 'kind'
		empty then print("no input\n")
		invalidSyntax then print("not a digit\n")
	end 'kind'
end 'failed'
```

If the kind of error does not matter, use the plain block form.

#### One Error Type per `try`

A `try` expression and an `if try` cover the failures of **one** error type, whatever their handler is:
`otherwise <value>`, `panic`, `ignore`, `return`, `break`, `continue`, `throw`, or a block with or without
`(e)`, and `if try` with or without `else (e)`. A handler answers an error type, and one that named no error
would otherwise take a failure it was never written for. Every failure a `try` covers has a type:

- a call's or an `await`'s declared `throws` (an awaited send and its reply count as one failure);
- `ArithmeticError` for arithmetic and a narrowing numeric cast;
- `ArrayError` and the like for an access the range analysis does not prove;
- `CastError` for an interface recovery;
- the type of the value, for a `throw`.

Several operations that fail with one type are legal under one `try`: in
`try total * 10 + d as Number otherwise panic("overflow")` the multiplication, the addition and the cast all fail with
`ArithmeticError`. So is a call of a function that `throws ArithmeticError` followed by a cast.

A failure of a second type is **E3991**, reported at the second source and naming both expressions with their
error types:

<!-- within:
enum ParseError implements Error
	empty
	invalidSyntax
end 'ParseError'

typealias Number = int(0 to 1000000)

function parseDigit(text String) returns Number throws ParseError
	if text == "" then throw ParseError.empty
	if text == "7" then return 7
	throw ParseError.invalidSyntax
end 'parseDigit'

function read(text String)
	...
end 'read'
-->
```maxon error
// E3991: 'parseDigit(text)' fails with 'ParseError' and 'parseDigit(text) as Byte' fails with 'ArithmeticError'
let byte = try parseDigit(text) as Byte otherwise panic("out of range")
```

Handle each type on its own. Bind the call, which passes its error on, and then convert under a second `try`:

<!-- within:
enum ParseError implements Error
	empty
	invalidSyntax
end 'ParseError'

typealias Number = int(0 to 1000000)

function parseDigit(text String) returns Number throws ParseError
	if text == "" then throw ParseError.empty
	if text == "7" then return 7
	throw ParseError.invalidSyntax
end 'parseDigit'

function readByte(text String) returns Byte throws ParseError
	...
	return byte
end 'readByte'
-->
```maxon fragment
let digit = try parseDigit(text) // a ParseError propagates to our caller
let byte = try digit as Byte otherwise panic("out of range")
```

or give the call a handler of its own:

<!-- within:
enum ParseError implements Error
	empty
	invalidSyntax
end 'ParseError'

typealias Number = int(0 to 1000000)

function parseDigit(text String) returns Number throws ParseError
	if text == "" then throw ParseError.empty
	if text == "7" then return 7
	throw ParseError.invalidSyntax
end 'parseDigit'

function read(text String)
	...
end 'read'
-->
```maxon fragment
let byte = try (try parseDigit(text) otherwise 0) as Byte otherwise panic("out of range")
```

`try (try parseDigit(text)) as Byte otherwise panic("out of range")` is still **E3991**: the inner `try` passes
its error to the outer handler, so the outer `try` covers both types. A [`try` block](#try-blocks) whose handler
names no error still takes every error; that is what the block is for.

### Error Propagation

A bare `try` passes the error on to the caller. It is legal only in a function that declares `throws` with
the **same** error type:

<!-- within:
enum ParseError implements Error
	empty
	invalidSyntax
end 'ParseError'

typealias Number = int(0 to 1000000)

function parseDigit(text String) returns Number throws ParseError
	if text == "" then throw ParseError.empty
	if text == "7" then return 7
	throw ParseError.invalidSyntax
end 'parseDigit'

typealias Amount = int(i64.min to i64.max)

...
-->
```maxon fragment
function doubleDigit(text String) returns Amount throws ParseError
	let d = try parseDigit(text) // a ParseError propagates to our caller
	return d * 2
end 'doubleDigit'
```

- In a function with no `throws` clause it is **E3059** (`the error has nowhere to go`).
- When the callee's error type differs from the function's, it is **E3059** (`try propagates 'E' but
  enclosing function throws 'Other' — add 'otherwise' to convert`); convert with
  `otherwise throw Other.case`.
- Inside a [test](#uncaught-errors-in-tests), a bare `try` on any error type is allowed, and so is
  leaving the `try` out: an error that reaches it fails the test.

### Try Blocks

A `try` block runs several statements and sends every error to one handler. Inside the block, calls to
throwing functions, calls to throwing interface methods and `await`s of throwing promises need no `try` of
their own:

```maxon
typealias Amount = int(i64.min to i64.max)

enum FileError implements Error
	notFound
	badPort
end 'FileError'

function readConfig(name String) returns String throws FileError
	if name == "missing" 'absent'
		throw FileError.notFound
	end 'absent'
	return "port=80"
end 'readConfig'

function parsePort(text String) returns Amount throws FileError
	if text == "port=80" 'ok'
		return 80
	end 'ok'
	throw FileError.badPort
end 'parsePort'

function load(name String)
	try 'reading'
		let raw = readConfig(name)
		let port = parsePort(raw)
		print("port {port}\n")
	end 'reading' otherwise (e) 'handler'
		match e 'kind'
			notFound then print("missing\n")
			badPort then print("bad config\n")
		end 'kind'
	end 'handler'
end 'load'

function main() returns ExitCode
	load("app") // port 80
	load("missing") // missing
	return 0
end 'main'
```

- The block must contain at least one operation that can fail (**E3944** otherwise).
- The `otherwise` clause is one of:
  - a **handler block** `otherwise (e) 'label' … end 'label'`, which must `match` on the binding (**E3084**);
  - **`otherwise [(e)] panic("message")`**, which panics if the block throws;
  - **`otherwise [(e)] throws ErrorType.case`**, which throws a fixed error to the caller — the binding
    can be wrapped as a payload: `otherwise (e) throws AppError.wrap(e)`.
- A handler that names the error, `otherwise (e)`, takes one error type, and `e` has that type: arms use bare
  case names. A failure of a second type in the block is **E3991** (see
  [One Error Type per `try`](#one-error-type-per-try)): give it a `try … otherwise` of its own, or drop `(e)`, since a
  handler that names no error takes every error.
- When that type is a union with payloads, every path through the handler must match `e` exactly
  once (an error): not twice, not inside a loop the handler opens (its `while` condition included), and not
  on only some paths — a `return`, `throw`, `break`, `continue` or propagated error before the match is
  refused, as is a match on one branch of an `if`, on the right of `and`/`or`, or in an arm another arm falls
  through into, where the other path continues without one.
  Statements before the match are fine, and so is one match on each branch of an `if`/`else`. Match `e`
  once and bind what the rest of the handler needs in its arms.
- A call inside the block with its own `try … otherwise` handles its own error, which does not reach the
  block's handler. Nested try blocks compose the same way: an error goes to the innermost block around it.
- An explicit `try` covers its whole expression. A throwing argument, operand, method receiver or range bound
  inside it — `h()` in `try g(h()) otherwise 0` — is handled by that `try`'s `otherwise`, not by the block's handler,
  and fails with the same error type as `g` (a second type is **E3991**).

### Conditional Try (`if let … = try`)

`if let` runs a block only when what stands after its `try`, an expression that can fail, succeeds, binding its value:

<!-- within:
enum ParseError implements Error
	empty
	invalidSyntax
end 'ParseError'

typealias Number = int(0 to 1000000)

function parseDigit(text String) returns Number throws ParseError
	if text == "" then throw ParseError.empty
	if text == "7" then return 7
	throw ParseError.invalidSyntax
end 'parseDigit'

function read(text String)
	...
end 'read'
-->
```maxon fragment
if let value = try parseDigit(text) 'parsed'
	print("got {value}\n")
end 'parsed' else (e) 'failed'
	match e 'kind'
		empty then print("no input\n")
		invalidSyntax then print("not a digit\n")
	end 'kind'
end 'failed'
```

- `if var value = try …` makes the binding reassignable inside the block.
- The `else` block is optional, and so is its `(e)` binding.
- What is tested is any expression in which something can fail, as after any [`try`](#arithmetic-operators):
  `if let n = try (a() if c else b()) 'got'`. One in which nothing can fail is **E3944**.
- `if let _ = try call() 'label'` (or `if var _`) runs the block when the try succeeds and binds nothing: the
  value is dropped where the block starts, as `_ =` drops it. What gives no value has nothing to take
  (**E3059**), and a call of a function with no effect is **E3064**, as under `_ =`.
- `if try call() 'label'`, with no binding, is only for what gives no value; testing a value
  that way discards it and is **E3124**: bind it with `if let name = try …`, or discard it with
  `if let _ = try …`.

### Errors in Other Positions

- A match arm or match expression can throw with `throws ErrorType.case` or `default throws` (see
  [Default Throws and Default Panic](#default-throws-and-default-panic)).
- A promise from a throwing `async` call is awaited with `try await` (see
  [Concurrency](#throwing-async-functions)).
- An integer division whose divisor might be zero throws `ArithmeticError.divisionByZero` (see
  [Division by Zero](#division-by-zero)).
- A function type cannot declare `throws`, so a throwing function cannot be used as a function value
  (**E3101**).

### Standard Library Error Types

| Error | Cases | Thrown by |
|-------|-------|-----------|
| `ArrayError` | `indexOutOfBounds`, `emptySlot` | `Array` element access |
| `MapError` | `keyNotFound`, `keyAlreadyExists` | `Map.get`, `Map.insert` |
| `IterationError` | `exhausted`, `atStart` | iterators |
| `StringError` | `notFound`, `invalidIndex` | `String` search and indexing |
| `ParseError` | `invalidFormat` | `int.fromString`, `float.fromString`, `float32.fromString`, `bool.fromString` |
| `ArithmeticError` | `divisionByZero`, `overflow`, `negativeShift` | arithmetic, a shift or a narrowing cast that can fail |
| enum lookups | `noSuchCaseName`, `noSuchRawValue` | `fromName`, `fromRawValue` |

The [standard library reference](STDLIB_REFERENCE.md) lists the error types of each module.

---

## Testing

Tests are part of the language: a `test` declaration sits beside the code it tests, and
[`maxon test`](CLI_REFERENCE.md) finds, compiles and runs them. The library's
[`SavedSpec`](STDLIB_REFERENCE.md#saved-specs) checks a program against the test vectors of a published specification.

### Test Declarations

A `test` is a top-level declaration named with a quoted phrase instead of an identifier:

```maxon
test 'adds two numbers'
	Expect.equal(2 + 2, expected: 4)
end 'adds two numbers'
```

- The name may contain any character except `'`, which it writes `\'` (a `\` passes the character after it), and the
  `end` label repeats it exactly as written, backslashes included (**E2008** on a mismatch). An empty name is **E2059**.
- A test takes no parameters and has no `returns` clause. Its `requires` clauses compare constants, each proven where it
  is written (see [Preconditions](#preconditions)).
- `test` is a contextual keyword: it opens a declaration only at the top level and only when a quoted name
  follows, so `test` remains usable as a variable or parameter name.

### Test Files

Tests live in files whose names end in **`.maxtest`**. A `test` in any other file is **E2058**, and its
message names the file to rename it to (`pricing.maxon` becomes `pricing.maxtest`). A regular build
compiles `.maxon` files only, and `maxon test` compiles the `*.maxtest` files together with the rest of
the project and a generated entry point — the project needs no `main`.

```text
temperature/
├── temperature.maxon          # the code
└── temperature.maxtest        # its tests
```

### Assertions

Every test implicitly declares `throws TestFailure` (you cannot write the clause yourself). The `Expect`
assertions throw `TestFailure.assertion` when they fail, and a test body calls them without `try`: the test
handles every error its body raises ([Uncaught Errors in Tests](#uncaught-errors-in-tests)), and a
`TestFailure` fails it. Outside a test — in a helper function a test calls — an assertion needs `try` like
any throwing call, and a forgotten one is a compile error (**E3057**), never an assertion whose failure goes
unnoticed. A failed assertion prints its report to standard error before it throws; inside a
[parallel loop](#the-parallel-loop--parallel) the reports of the iterations come in index order, as the plain `for`
prints them, up to those of the lowest index that failed.

`temperature.maxon`:

```maxon
export typealias Celsius = int(-273 to 10000)

export typealias Fahrenheit = int(-460 to 18032)

/// Converts a Celsius reading to Fahrenheit, rounding toward zero.
export function toFahrenheit(c Celsius) returns Fahrenheit
	return c * 9 / 5 + 32
end 'toFahrenheit'

export function describe(c Celsius) returns String
	if c <= 0 'freezing'
		return "freezing"
	end 'freezing'
	return "above freezing"
end 'describe'
```

`temperature.maxtest`:

<!-- within:
// --- file: temperature.maxon
export typealias Celsius = int(-273 to 10000)

export typealias Fahrenheit = int(-460 to 18032)

export function toFahrenheit(c Celsius) returns Fahrenheit
	return c * 9 / 5 + 32
end 'toFahrenheit'

export function describe(c Celsius) returns String
	if c <= 0 'freezing'
		return "freezing"
	end 'freezing'
	return "above freezing"
end 'describe'
// --- file: tests.maxon
...
-->
```maxon fragment
test 'boiling point converts'
	Expect.equal(toFahrenheit(100), expected: 212)
end 'boiling point converts'

test 'zero is freezing'
	Expect.equal(describe(0), expected: "freezing")
	Expect.startsWith(describe(5), needle: "above")
end 'zero is freezing'

test 'body temperature'
	Expect.equal(toFahrenheit(37), expected: 98, message: "rounds toward zero")
end 'body temperature'
```

```text
$ maxon test temperature --no-timing
temperature/temperature.maxtest:
  ✓ boiling point converts
  ✓ zero is freezing
  ✓ body temperature

 3 pass
 0 fail

 3 tests across 1 file.
```

The comparing matchers are [generic functions](#generic-functions): the type is inferred from the two
arguments, so a value of any alias is passed as it is. `close` takes `AssertedReal` floats. The matchers:

| Matcher | Checks |
|---------|--------|
| `Expect.equal(actual, expected:)`, `Expect.notEqual(actual, expected:)` | any `Equatable` type |
| `Expect.greaterThan(actual, than:)`, `lessThan`, `atLeast`, `atMost` | any `Comparable` type |
| `Expect.close(actual, expected:, within:)` | floats within a tolerance |
| `Expect.isTrue(actual)`, `Expect.isFalse(actual)` | booleans |
| `Expect.contains(haystack, needle:)`, `startsWith`, `endsWith`, `isEmpty` | strings |
| `Expect.fail(message)` | always fails |

Every matcher also takes an optional `message:` that is printed when it fails, and reports the line of the
assertion itself. A failing assertion prints what it expected and what it received — had the last test
expected `99`, the run would report:

```text
FAIL  temperature/temperature.maxtest > body temperature
  FAIL temperature.maxtest:11: Expect.equal
    expected: 99
    received: 98
    message: rounds toward zero
```

The full assertion reference is on the [Testing](STDLIB_REFERENCE.md#testing) page of the standard library.

### Uncaught Errors in Tests

Inside a test body, a call to a throwing function, a call to a throwing interface method and an `await` of
a throwing promise need no `try`: the test handles every error its body raises, of **any** error type — not
only `TestFailure`. Any other error fails that test and reports the error and the line of the operation that
threw it:

<!-- within:
enum LookupError implements Error
	notFound
end 'LookupError'

typealias UserId = int(0 to 1000)

function lookup(id UserId) returns String throws LookupError
	if id == 0 then throw LookupError.notFound
	return "user"
end 'lookup'

...
-->
```maxon fragment
test 'a missing user throws'
	let name = lookup(0) // lookup throws LookupError
	Expect.equal(name, expected: "user")
end 'a missing user throws'
```

```text
FAIL  users/lookup.maxtest > a missing user throws
  threw LookupError.notFound
  at lookup.maxtest:2
```

The error is named as the test's file would write it, so a library error whose name the project also
declares is reported as `stdlib.ParseError.invalidFormat`.

- A bare `try` means the same thing, and an `otherwise` clause you write always takes precedence. An
  explicit `try` covers its whole expression, a throwing argument or operand inside it included, and a failure
  outside any `try` is handled by the test. A [`try` block](#try-blocks) inside the test handles its own body's errors first.
- A failure that no handler catches ends the test, so a bare failing call, a `try` and a `throw` alike may leave there a
  value that must be ended (**E3919** anywhere else) or a live promise (**E3213**, or **E3212** for a tied one), and may
  carry an error that borrows what ends there (**E3927**), since a failed test is the last that its process runs; a
  `return`, a scope's end, an overwrite and a failure that a handler catches are checked as in any function.
- A [value in flight](#values-in-flight) that a failure ending the test leaves is asked nothing either. A coroutine runs
  on past that drop, so such a failure is **E3186** where a coroutine still reads what the value lent.
- In the body of a `parallel` loop a failure ends its iteration while the ones below it run on, so what the iteration
  began is checked as in any function, for a bare failing call, a `try` and a `throw` alike, and what the test began
  before the loop may be left. The iteration drops the error before its locals end, so the error may borrow what the
  iteration declares, and it must be one that can be dropped (**E3919**).
- The rule applies to the test body only. In an ordinary function a throwing call without `try` is still
  **E3057** and a bare `try` on another error type is still **E3059**, and a closure written inside a test
  is an ordinary function.
- A `panic` cannot be caught; the test is reported as crashed. So is the last test that ended in a process that a panic, a
  fault or a signal ends after it (see [Running Tests](#running-tests)).

### Test Diagnostics

| Code | Cause |
|------|-------|
| E2008 | the `end` label does not repeat the test's name |
| E2058 | a `test` declaration outside a `*.maxtest` file |
| E2059 | an empty test name |
| E3057 | an assertion (or other throwing call) without `try` outside a test body — in a helper function, or in a closure written inside a test |
| E3107 | two tests in one file whose names compile to the same symbol — each character outside `A–Z`, `a–z`, `0–9` and `_` becomes `_`, so `'adds two'` and `'adds-two'` collide |

### Running Tests

`maxon test [directory]` discovers every `test` in the project's sources — the directory, or the `sources`
its `.maxproj` target lists, as `maxon build` compiles them — runs them and exits `0` when all pass,
`1` when any fails (or there are none), and `2` when the tests do not compile. `--list` prints the tests
without running them. A test binary's heap is checked for leaks like any program's, and a leaking test is
reported as such. `maxon test <file>.maxtest` runs that one file's tests, compiled with the source of the
project it is in and no other file of tests: its directory's source where no `.maxproj` file or tier of the compiler's home
states another root (see [which project a path is in](CLI_REFERENCE.md#which-project-a-path-is-in)). See the [CLI reference](CLI_REFERENCE.md#commands) for its flags.

Each run draws a new hash seed, and the order in which a `Map` or a `Set` is walked follows it. A failed test names the
`MAXON_HASH_SEED` and `MAXON_HASH_TIER` that its process ran under, and a report with a failure ends with a `rerun:`
line that sets both and runs the same command again.

A file of tests with a line `// runs: alone` runs after the others, one process at a time, and so does a
`*.manual.maxtest` file (run with `--manual`) without a line `// runs: isolated`.

A test that fails is the last that its process runs, and the tests after it run in a new one. So nothing that a failed
test left in its process reaches another test, be it a pinned thread, a file lock, a listening socket, an environment
variable or a running service; what it left outside the process, as a file it wrote, stays. The report is one run's all
the same. The executable that `--list --build` writes, run directly, stops at its first failed test: run it once for
each test, with that test's `select`.

What a test starts can also end the process after the test has: a service that it left running panics while the process
shuts down. A process that dies so, by a panic, a fault or a signal, fails the run whatever its tests said. The last test
that ended there is reported as crashed, with how the process ended and the text of its end; one that had failed keeps its
own report, and has them after it:

```text
CRASHED  desk/desk.maxtest > takes an order
  the test had ended when its process died (the process exited 2); end what a test starts, and wait for its end, before the test ends:
  panic at desk.maxon:15: no such order
  stack trace, build 1cc76c23ca8c69e2
  green thread 0x7f5655664630 running, id 2: 0x187a2 0x18775 0x1873d 0x18665 0x186a1 0x31bc2 0x31edf 0x31fa0 0x11436 0x11309 0x12d5
  green thread 0x7f5655664630 running, id 2:
    in desk::Desk.order at desk/desk.maxon:15:3
    in desk::test 'takes an order'$fn1 at desk/desk.maxtest:3:22
```

An exit code that a test sets itself, with `Process.setExitCode` or `Process.exit` once the tests have ended, fails nothing.

A test inside an [`#if`](#conditional-compilation) branch that the target does not build is left out: it is
never compiled or run, `--list` marks it `left out by #if`, and the count line counts it:

```text
 2 tests across 1 file, 1 left out by #if.
```

A `--filter` that matches only left-out tests names them (`1 test matching 'windows' is left out by #if on
x64-linux`) and exits `0`. A file of tests that does not parse stops the run with its diagnostics and exit `2`.

---

## Namespaces

A Maxon program is every `.maxon` file in a project directory, compiled together. There are no import
statements: a file sees its own declarations, the declarations other files make visible, and the standard
library. A program that is one source file also sees the scriptlib packages.

### Automatic Derivation

A file's namespace is its directory path relative to the project root, joined with `.`:

| File | Namespace |
|------|-----------|
| `main.maxon` | (none) |
| `utils/helpers.maxon` | `utils` |
| `lib/fmt/integer.maxon` | `lib.fmt` |

Every file in one directory shares that directory's namespace.

A scriptlib package's namespace is `scriptlib.<package>`: `scriptlib/text/Lines.maxon` is in
`scriptlib.text`, and its subdirectories extend it the same way.

The scriptlib is the `scriptlib/` directory beside the compiler's library, in the directory where `stdlib/` is
found. A program that is one source file on disk sees every package in it, whether the compile is a `build`, a
`run`, an `execute`, a `check` or a `lint` of the file or the language server's check of it: it names a
package's `public` declarations bare, as it names the library's, or by `scriptlib.<package>.X`, which is also how a
package names another package's. A directory program, a project and a spec case see none. A `.maxon`
file directly in `scriptlib/`, belonging to no package, is never loaded. `maxon check scriptlib` checks every
package, whether a program reaches it or not.

### Visibility

A top-level declaration — a function, type, enum, union, interface, typealias or `let` — written with no
modifier is visible to every file in its declaring **directory** and to no other file: a subdirectory is a
module of its own and sees none of it. A top-level name is declared once per directory, whatever its visibility: a second declaration of it in
one directory is **E3006** (see [Bare Names and Ambiguity](#bare-names-and-ambiguity)). Two modifiers widen
visibility:

| Modifier | Visible to |
|----------|------------|
| *(none)* | files in the declaring directory |
| `export` | files in the tree rooted at the declaring directory's parent (the whole program for a declaration of the project root or of a directory directly under it) |
| `public` | every file |

The checks for unused declarations (E3219 and E3092) are lint rules: `maxon lint`, the spec runner and the language
server's check of the project report them, and `build`, `check` and `fix` accept a program that holds an unused declaration.
In the standard library an `export` is a name another directory of the library writes. A module's files of tests use its
declarations as its source does where the lint reads them (`maxon lint --tests`, and always in a lint of the standard library),
and so does, in the library, a spec case staged in the module (`<!-- tier: stdlib/<module> -->`).

```text
project/
├── main.maxon                 # cannot call helper(); can call share()
└── feature/
    ├── api.maxon              # function helper() and export function share() — declared here
    ├── routes.maxon           # can call helper() and share()
    └── internal/
        └── cache.maxon        # cannot call helper() (mark it `public`); can call share()
```

The reach is decided by directory, segment by segment: `feature2/` is not `feature/`, `feature.extra/` is a
directory of its own, and so is `feature/internal/`. A file of another directory that names an unmarked
declaration is refused where it writes the name: **E3008** (`function 'helper' is not exported`). Program code
and the standard library never see each other's unmarked declarations, whatever directories they sit in.

A program cannot edit the standard library, so a declaration of it that the program cannot name does not exist for
the program. Naming one is refused as naming what nothing declares: an undefined function or variable, an unknown
type, a module that declares no such name, a member the type lacks. No refusal tells of the declaration or offers
it, and its name is the program's to use. A bare name in an [extension](#extension-targets) of a library type that only such a member
of the type has means the program's own function, `let` or type of the name, and the extension may give the type a method, a
static or a typealias of it. The library's own code goes on using its own member, and so does a conformance that the library
declares; a conformance that the program declares is met by the methods the program sees (**E3016** where one is missing).
Where the type has a method of the missing name that the library keeps from the program, the **E3016** says so: the
extension declares the program's own.
**E3008** and **E3014**, which say what to mark, are for a program's own modules and for the library itself.

An `export` reaches the tree rooted at the declaring directory's parent, as Go's `internal/` does: `share()`
above is visible to `main.maxon`, because `feature/`'s parent is the project root, while an `export` in
`feature/internal/` reaches `feature/` and every directory below it and not `main.maxon`.

The same modifiers apply to members inside a type, with the same directory rule. An unmarked field is visible
to every file in its type's declaring directory: a method of another type, a free function and an
`extension` written there all read and write it, and reading or writing it from any other directory is **E3014**
(`field 'Box.v' is not exported`), by any spelling: `value.v`, `self.v`, the bare name in an extension or in a closure inside
one, `self.v = x` in a static function of an extension, and a field that a `Self{...}` literal of an extension gives. An unmarked method or static member is visible the same way, and calling it
from another directory is **E3008**. A typealias declared inside a type body carries its own modifier the same
way: unmarked, naming it from another directory — bare or as `Holder.Inner` — is **E3008**. A typealias inside
an `interface` has the interface's visibility. At most one modifier may be written; combining two is **E2001**
(`'export' and 'public' cannot be combined`).

**A type hides its members.** Where a type is not visible, nothing of it is: naming it is **E3008**. A file that
writes the type's name, or a hidden alias of it, gets that one refusal at the written name. A value reached
without its name being written, such as one an exported function returns, is refused at its member use. The
members are its fields, methods, extension methods, accessors and statics, and the calls the language makes on
the author's behalf: `toString` in an interpolation, `==` and `<`, the iteration a `for` performs, and a `match`
over an enum or union value. Inside a [generic function](#generic-functions)'s copy, the interpolation, `==`,
`<` and `for` over a value of a type parameter are judged for the caller that instantiated it instead. A value
held at an interface type that is visible answers that interface's requirements. The standard library follows
the same rule: a library type or interface without `public` is hidden from a program, which can name neither it nor,
on a value of a library type, a member that is not `public`.

**A signature may not name a type less visible than the function itself.** Whoever may call a function has to be
able to name what the call takes, so every type its parameters and its `throws` clause name must carry at least
the function's own modifier. Its result is free: a caller holds a value whose type it cannot name. For this rule
the three tiers are ordered *(none)* < `export` < `public`: `public` outranks `export`, so a `public` function
may not name an `export` type. The check is structural — a generic instance's base type and each of its type
arguments, a tuple's elements, and a function typealias's parameter and return types are all asked; a type
parameter and a primitive name no declaration and are asked nothing. A type written `Owner.member` names both
its owner and the typealias, whether the owner's body or an extension declares it, and an owner that is refused
is the one refusal of the type. A typealias the signature names is walked through, each name on its right-hand
side read as the alias's own file means it, and a type body's inner typealias is held to its own modifier before
its right-hand side is walked. An extension's typealias is not held to its modifier where it is declared: each
surface that names it, in any module, is held to what its right-hand side names. A member is held to its own modifier, whatever its type's, and an interface's
members — its requirements' types included — are held to the interface's. A [service](#services--spawn)'s
message is held to the narrower of its own modifier and its service type's. An `export` or `public` binding — a
top-level `let` or a `static let` member — is held to the same rule for its type, which is the type its
initializer gives it, written or inferred, together with any alias the initializer was spelled through (`50 as
Small`, `Tallies.create()`), each name of it where the call is made on `Owner.member` (`Owner.Items.create(0)`
is spelled through `Owner` and its `Items`), and so are a cast to it (`5 as Owner.Idx`) and a closure whose
parameters or result write it (`function(p Owner.Items) gives p.count()`). Every other surface a
declaration exposes is held to the same rule: an instance field at the narrower of its own modifier and its type's
(an unmarked field is asked nothing), whose type is the one it writes or, as a binding's, the one its default gives
it (`export var items = Tallies.create(0)`), a union case's payloads at the union's tier, a typealias's target (one that the body or an
extension of a type declares at the narrower of its own modifier and the type's), an `implements` clause and its `with`
arguments, a type's, generic function's or extension's `where` clause, an interface's `extends` clause, and a
[struct-backed](#struct-backed-enums) enum's backing record. A service's `handle` is its service's tier. Naming
a narrower type is **E3167** (`exported field 'feature.Shelf.box' names unexported type 'Box' in its type`); the
fix is to raise the type to the surface's tier, or to narrow the surface.

### `export`

```maxon
export typealias Score = int(i64.min to i64.max)

export function publicAdd(a Score, b Score) returns Score
	return try a + b otherwise panic("overflow")
end 'publicAdd'

function privateHelper(x Score) returns Score // visible to this directory
	return try x * 2 otherwise panic("overflow")
end 'privateHelper'
```

Calling `privateHelper` from a file outside the declaring directory is **E3008** (`function
'privateHelper' is not exported`).

`export` states that **this program uses the declaration from outside its directory.** The entry point, every target a `.maxproj` file declares and every task a
`.maxtasks` file declares are exempt, because the driver calls them by name. A type an exported surface names —
a signature, a binding, a field, a payload, a typealias's target or a clause — is exempt while that declaration
is itself referenced from outside its directory, or while the type owning the surface is itself exempt at that
tier: the surface requires the wider tier. Every typealias form — ranged, function,
generic-instance and tuple — is audited, and a use credits exactly the declaration it means, a use reached only
through a called function's signature included.

### `public`

`public` gives exactly the visibility of `export` and declares the symbol **API surface**: something that
exists for callers outside this program, so "nothing here uses it" is not a finding. Library code marks its
surface `public`; the standard library does so throughout.

```maxon
public typealias Length = int(0 to 1000)

public function area(width Length, height Length) returns Length
	return try width * height otherwise panic("overflow")
end 'area'
```

`export` and `public` are reserved words.

### Qualified Names

Qualify a name with its namespace to be explicit, or to choose between two declarations with the same
name. With `geometry/area.maxon`:

```maxon
public typealias Length = int(0 to 1000)

public function area(width Length, height Length) returns Length
	return try width * height otherwise panic("overflow")
end 'area'
```

`main.maxon`:

<!-- within:
// --- file: geometry/area.maxon
public typealias Length = int(0 to 1000)

public function area(width Length, height Length) returns Length
	return try width * height otherwise panic("overflow")
end 'area'
// --- file: main.maxon
...
-->
```maxon fragment
function main() returns ExitCode
	let a = geometry.area(3, height: 4)
	let side = 7 as geometry.Length
	print("{a} {side}\n")
	return 0
end 'main'
```

Qualification works for functions, for another directory's top-level `let` (`alpha.LIMIT`), and
for every kind of type name — typealiases, types, enums, unions and
interfaces (`lib.fmt.format(x)`, `50 as api.Score`, `api.Point.origin()`) — at every position a type name
is written: a declaration, a cast, a construction, a static call's base, a `spawn`'s target, an
`extension`'s target, a `throws`, `implements`, `where` or `extends` clause, and the head of a top-level
constant's initializer. Visibility holds through it: a type the referring file may not name is refused
qualified exactly as it is bare.

A qualified name resolves the same way wherever it is written — an expression, a statement, a `try`, an
`async` call, a `spawn` or a `default`. A chain names a function (`outer.inner.f()`), a type and its member
(`sub.Calc.make()`), or a member type (`lib.Type.Inner`, the typealias `Inner` that `lib`'s `Type`
declares). When a binding in scope — a local, a parameter, or a top-level binding the file sees — has the
name of the chain's head, the chain starts at that binding: with `let util = 4` in the file, `util.f()` is a
method call on `util`. A top-level binding that shares its name with a type yields to the type where the
type declares the member written after it, a static or a static function. A directory may share its name
with a type or a primitive: beside a `type Point`, `Point.helper()` calls the directory `Point`'s `helper`
and `Point.create()` the type's static, and `byte.helper()` calls `byte/`'s `helper`. Reading an
undeclared member of a directory is **E2073**. A call whose qualifier names
no binding, directory or type is **E3004**, and the
message names the qualifier: for `foo.bar.baz()`, nothing declares a binding, directory or type `foo.bar`.

Three qualifiers are reserved. `export.X` names a declaration at the project root, `stdlib.X` one in the
standard library, and `scriptlib.<package>.X` one in a scriptlib package. A source directory that cannot be
written as a qualifier is refused when the program is loaded, **E3182**: one whose name is not an
identifier, such as `my-dir`, and a top-level one named `export`, `stdlib`, `runtime`, `scriptlib` or a
keyword.

### Bare Names and Ambiguity

A directory declares each top-level name once, in one namespace for every kind — a `type`, `enum`, `union`,
`interface`, `typealias`, top-level `let` and `function` — whether the declaration is unmarked,
`export` or `public`. A second declaration of the name in the same directory is
**E3006**, in one file or across the files of the
directory (``duplicate definition of 'Point' — already declared as `type Point` ``), and a typealias against a
typealias is **E3061**. The declaration kept is the earlier one in a file, and across files the one in the
file whose absolute path, with `/` separators, sorts first byte by byte; each other one is reported at its
name. Directories are separate scopes, so a name two directories declare is two names. Locals and parameters
keep block scope and may shadow a top-level name.

At the head of a member, `String`, `Character`, `bool` and `float` mean the built-in types, as they do where a
type is written: a type, an enum, a union, an interface, a typealias or a function that the program declares by one
of these names does not take over its static functions or methods, so `float.fromString` and what an `extension`
of the built-in type adds are still reached, and `String.create` is no member of a program's `type String`
(**E2073**). A `static let` of such a `type` is still read through the name. The name of a sized type is no built-in
type's, so `u16.max` reads the limit unless the program declares a type, an enum, a union, an interface or a
typealias `u16`, which is then what is named. A directory of either kind of name is reached through it, as above.
A value takes either kind of name over too: a local, a parameter, a field or a top-level binding named `u16` or
`float` is what stands before the `.`, and so is a type parameter of the name. `float32` is no such built-in name: a
type, an enum, a union, an interface or a typealias of the program's called `float32` is what the name means, at the
head of a member and wherever a type is written, and where there is none it is the built-in type.

A bare name resolves the same way for every kind of declaration, and the first step that has a declaration
decides:

1. the referring file's own directory's declaration;
2. else the project root's;
3. else the one declaration the file may name;
4. else it is ambiguous: an error naming each candidate, for a type name, a binding or a function, each listing the
   spellings that resolve it (`export.Name` for a declaration at the project root).

Only a declaration the referring file may name is a candidate: an unmarked declaration counts only inside its
directory, and the candidate list an error prints names only
visible ones. A bare call or a bare function value takes the type of the declaration it resolves to, and a
function-backed enum case's function is resolved from the file that declares the enum, whichever file reads
the case; a case that resolves to no single declaration is reported in that file.

**A type name** — a typealias of any form, a type, an enum, a union or an interface — resolves by that order,
so a file reads its own directory's declaration bare and reaches another directory's through the directory:

```text
error: app/main.maxon:7:11: Ambiguous type name 'Score': more than one visible declaration matches it. Qualify it as one of: api.Score, lib.Score
```

**A function name or a top-level binding** resolves by the same order, and a bare call, function value or
read that reaches several declarations none nearer is an error in every form it takes — plain, under `try`,
or spawned with `async` (`Ambiguous bare-name call to 'describe': more than one visible declaration matches it.
Qualify it as one of: alpha.describe, beta.describe`) — worded for a function value, an enum case's backing or
a read where the name is one. A call (`api.format(...)`), a function value (`let f = api.format`), a
function-backed enum case (`plain = api.format`) and a read of another directory's top-level `let`
(`alpha.LIMIT`) all accept the qualified form. A bare read of a name the reader's directory declares as a
function means that function, even where another directory exports a `let` of it; `dir.name` reads the `let`.
A generic function resolves by the same order.

A program's own declarations shadow the standard library's and the runtime tier's: they are different scopes. A
project declaration of a library name is what the bare name means in every project file, so a project's
`export typealias StringArray` is the one a bare `StringArray` names, and the library's stays reachable as
`stdlib.StringArray`. The standard library's own files see only the library's declarations. The same holds
for the protocols the library defines — `Stringable`, `FormattedStringable`, `Hashable`, `Equatable`,
`Comparable`, `Cloneable` and `Error`: a project's own `interface Comparable` is what `implements Comparable`
names in project files, while the library's generics, such as `sort` and `contains`, keep their library
constraints. `int`, `float`, `float32`, `bool`, `Character`, `String`, arrays and payload-free enums meet the library's
protocols. A `b"…"` literal's element is the type the file's bare `Byte` names when that is an integer alias —
the file's own, else the one project alias it sees, else the library's; a `type Byte` leaves the literal on the
library's, and an ambiguous bare `Byte` refuses the literal with an error.

Source comes in three layers, lowest first: the standard library with the
runtime tier, the scriptlib packages (seen by a program that is one source file), and the program. A file
sees the members its own layer and the layers below it declare. A method, a static method or a nested
typealias that a program's `extension` adds to a library type is therefore the program's alone: a library
file that spells the same name, as a bare call to one of its own functions or as a member, keeps the
library's declaration, and so `"abc".contains("b")` answers the same whatever the program's
`extension String` declares. A package's extension members stand the same way toward the library. A member
declared in a higher layer is reached from a lower one through a type that layer declares: the library's
generics call the `hash`, `equals`, `compare` and `toString` a program's own type declares. A member
the compiler supplies to a type, such as the `hash` and `equals` it grants a payload-free enum
([Enum Interface Conformance](#enum-interface-conformance)), the `clone` of a struct, the `toString` and
`clone` of a primitive, or `int.fromString`, is declared only by the layer that declares the type: an
`extension` of that type in a layer above it that declares one is **E3006** at the member's name, whatever its
signature. Rename the method, or wrap the type in a type of your own that declares it. An `extension` of an
interface declares a default, which yields to a member the compiler supplies to a
conformer, whatever layer the conformer is declared in (see [Interface Extensions](#interface-extensions)).

**Only a declaration the file can see counts**, for every kind of name. A project type named like a
primitive (`byte`, say) and declared where a file cannot see it leaves that name the primitive in that file.
What a call knows about its callee comes from the declaration it binds, too: whether the callee never
returns (its body ends in `panic`) or can only throw, and which generic template it instantiates. A function
value (`let f = helper`) is the one declaration of its name the file can see, with that declaration's
parameters and return type, whatever other files declare under the name.

Every typealias a `public` standard-library signature names is itself `public` — an inner one such as
`Array.ElementIterator` included — so a value can always be cast to the alias a library signature asks for
(`x as ElementIndex`). A standard-library typealias with no modifier
is hidden from every program. A program that names it gets the same diagnostic as for an undeclared name.

### Multi-Project Workspaces

Several projects can share a workspace. Each is a directory marked by its own `.maxproj` file, and the
directory you build is the one that is compiled:

```text
workspace/
├── project-a/
│   ├── project-a.maxproj    # how project A is built
│   └── main.maxon
└── project-b/
    ├── project-b.maxproj    # how project B is built
    └── main.maxon
```

The projects sit side by side: a `.maxproj` file inside another project's tree is **E2074**. See
[Build System](#build-system) and [Project Structure](CLI_REFERENCE.md#project-structure) for what a
project directory contains.

**The language server checks the project of an open file.** `maxon lsp` compiles the project a document belongs to
as `maxon check` does, with the texts of the open documents in place of their files on disk, so it reports what
`maxon check` reports for the same texts, and does so while a buffer is unsaved. See
[The language server](CLI_REFERENCE.md#the-language-server) for how it finds a document's project.

---

## Concurrency

Maxon has three concurrency tools:

- **`async` / `await`** start a **coroutine** on the current green thread. Coroutines overlap *waiting*, for a timer, a
  socket or a child process, without creating threads.
- **`parallel`** is a loop whose iterations run at once on the processors, for work that only computes.
- **`service`** declares state that handles one message at a time, in parallel with other services. `spawn` starts
  one, and other code talks to it through messages.

All three run on the runtime's scheduler, which maps green threads onto a pool of OS threads. There are no locks,
atomics or shared mutable cells in user code. A value belongs to one thread at a time; it reaches another only as the
argument or reply of a message, which moves it, as what a parallel loop's iterations read, which lends it until the
loop ends, or as a [frozen value](#frozen-values--freeze-share-and-thaw), which any number of threads read at once.

### Starting a Coroutine

`async` before a call starts the callee as a coroutine and returns a **promise**:

```maxon
typealias Score = int(0 to 1000)

function slowDouble(n Score, delay Milliseconds) returns Score
	sleep(delay)
	print("finished {n} after {delay} ms\n")
	return try n * 2 otherwise 0
end 'slowDouble'

function main() returns ExitCode
	let a = async slowDouble(10, delay: 60)
	let b = async slowDouble(20, delay: 20)
	let ra = await a
	let rb = await b
	print("sum={ra + rb}\n")
	return 0
end 'main'
```

```stdout
finished 20 after 20 ms
finished 10 after 60 ms
sum=60
```

Both coroutines start before either is awaited, so their sleeps overlap and the program takes about 60 ms, not 80.
The caller goes on after `async`; a coroutine runs once its caller waits, and the coroutines of one green thread never
run at once.

- `sleep(milliseconds)` parks the current green thread; it takes a `Milliseconds` value.
- `async` applies to any call: of a function or a static function, of a method of a value or of an interface value, of a
  closure or another function value, and of a built-in (`File.readText`, `xs.count()`, ...), with any number of arguments. A
  case of a union calls no function, so `async Shape.circle(1)` is **E2015**: write the value without `async`. The
  argument of a lazy parameter runs in the coroutine, where the function reads it: what it reads that is a number is copied
  at the start, and what holds memory is lent until the await. The argument of a lazy parameter of an async call may not
  read a lazy parameter of the function that makes the call (`E3984`): that one's argument is its caller's, who made a
  direct call and may read there a value bound to its green thread, which no coroutine may. Make the value first,
  `let m = message.clone()`, and pass `m`; put both under the condition that needs the value, such as
  `if log.enabled(level)`, and it is still made only there. To have the value made where the callee reads it instead, take
  a function value in place of the lazy parameter (`typealias Make = function() returns String`, a parameter
  `message Make`) and pass `message()`.
- `async` may start any function, one that never waits too: a coroutine that only computes simply runs when its caller
  waits. To spread computation over the processors, use a [parallel loop](#the-parallel-loop--parallel) or services.

**What the coroutine takes of its caller.** An async call lends, instead of copying:

- what a method is called on, and a function value that is called, is taken as an argument is: `self` as the method declares it,
  and a function value as a `let` parameter takes it, or a `mutates` one where its type `mutates captures`;
- a scalar is copied, and a value passed to a `consumes` parameter moves into the coroutine;
- a place passed to a `let` parameter is lent to the coroutine to read until the promise is awaited: a variable or a
  field, an element of a collection, or what a method lends. The caller may read it meanwhile, but changing what it lies
  in (the collection, or the method's receiver), moving it or passing it `mutates` is **E3943**. A promise is lent so too: awaiting,
  cancelling or passing it on before the coroutine that reads it is awaited is **E3943**;
- a temporary passed to a `let` parameter, and a managed default the statement fills in for one, belong to the coroutine,
  which drops them when the function has returned, or at a cancel before it started. Where the function returns a place
  `borrowed` or a result that holds a borrow, what that result may lie in or borrow stays the statement's, as in the call
  without `async`; a temporary that only borrows, as the iterator in `async nameOf(try names.createIterator() otherwise return)`, is not where the
  place lies, so it moves in and lends what it borrows;
- an argument that holds a borrow, such as a view of an array, lends what it borrows, as a place is lent: the array's
  local is the coroutine's to read until the await;
- a value that the statement makes and an argument lies in or borrows, as `makeRows()` in `async show(makeRows().get(0))` and
  `makeBytes()` in `async head(makeBytes().slice(0, endIndex: 4))`, moves into the coroutine with the argument, which drops it as it
  drops a temporary. So does a fallback that a `try` of the argument makes, as `Row.make("none")` in
  `async show((try rows.get(i) otherwise Row.make("none")).label)`, unless the result may lie in it or borrow it,
  itself or through an iterator or a view of it, or it is bound to its green thread; an earlier statement's fallback is lent as the variable that holds it is;
- a value bound to its green thread, such as one that holds a `MachinePin` (**E3217**), and one that can hold a `Reply` (**E3222**)
  stay out of every coroutine, `await async` included: as an argument, as what the call is made on, as what the argument of a lazy
  parameter reads, and as a temporary that an argument is made from, which a local keeps out. No closure captures one. Generic code is
  held to it at each instance: `async s.told()` with an `s` of a type parameter `T` is refused where `T` is a `MachinePin`. Make
  the call without `async`, or give the coroutine what it needs from the value;
- a place passed to a `mutates` parameter lends the coroutine the variable it is rooted at, to change until the await: a local
  `var`, a `mutates` parameter or `self`, whose field or element it may be. Any use of that variable before then is **E3102**, and
  a variable that a live function value borrows is **E3186**.

Where the statement awaits or cancels the coroutine it starts, as `await async f(x)` does, nothing else runs in between, so the
call takes what `f(x)` takes and lends nothing. Awaited so, it also takes a value that is not `Droppable` to consume or end, as in
`await async conn.close()`; a promise that is kept or cancelled does not (**E2015**), since a cancel before the coroutine starts
would drop the value. A temporary written with nothing to end ([Destructors](#destructors)) may be given to any of them. An `await` of a conditional or of a `match` holds each branch to this rule, and so does a `.cancel()`
written over `async` calls ([Awaiting Results](#awaiting-results)); a conditional of two starts that is kept,
`let p = async f(a) if c else async g(b)`, is no single start, so neither call may lend (**E3212**).

```maxon
typealias Count = int(0 to 1000)

typealias Counts = Array with Count

function fill(mutates xs Counts)
	sleep(1)
	xs.push(4)
end 'fill'

function main() returns ExitCode
	var xs = Counts.create(0)
	let filling = async fill(xs)
	await filling
	print("{xs.count()}\n")
	return 0
end 'main'
```

A read of `xs` between the `async` and the `await` would be **E3102** (``use of moved value 'xs': it is lent to the
coroutine of the `async` call at 12:16 until that promise is awaited or cancelled, so await or cancel it before this
use``).

### Awaiting Results

`await promise` returns the coroutine's result. If it has finished, `await` returns at once; otherwise the awaiting
green thread **parks** and the scheduler runs other work until the result is ready. A coroutine that returns nothing
is awaited as a statement: `await p`. `await` of what is not a promise is **E3005**.

A promise is consumed exactly once. Awaiting it again, or using it after `.cancel()`, is **E3142**; awaiting inside a
loop a promise that was started outside the loop is **E3100**. `p.isComplete()` asks whether the coroutine has
finished, without waiting and without consuming the promise, and `p.requestCancel()` asks it to end early and consumes
nothing either ([Cancellation and Dropped Promises](#cancellation-and-dropped-promises)). To give the work time to
finish before deciding whether to ask it to stop, use [`p.wait(deadline)`](#waiting-for-one-promise).

**A conditional or a `match`.** An `await` of one is the conditional or the `match` of the awaits: `await (X if c else Y)`
awaits `X` where `c` holds and `Y` where it does not, and so for the value of each `gives` arm, through any nesting and
parentheses. Each branch is therefore awaited where it starts, and a `try` around the `await` covers the conditional. What
fails each send and its await there is one error, as around the await of one send.
`(X if c else Y).cancel()`, where every value is written `async ...`, is the conditional of the cancels.

```maxon
typealias Count = int(0 to 1000)

typealias Counts = Array with Count

function record(mutates xs Counts, n Count)
	xs.push(n)
end 'record'

function main() returns ExitCode
	var small = Counts.create(0)
	var large = Counts.create(0)
	let n = 7 as Count
	await (async record(small, n: n) if n < 10 else async record(large, n: n))
	print("{small.count()} {large.count()}\n")
	return 0
end 'main'
```

**A borrowed result.** The await of a function that `returns borrowed T` gives the place that the call without `async`
gives, with the same lenders, the same life and the same errors: a change of what lends it while it is still read is
**E3186**, and moving it into an owner is **E3900** or **E3901**. Where the call without `async` lends the place to be changed, a change
through the await changes it, as in `(await async shelf.pair()).0 = "new"`. A number that is lent
is changed so where the statement awaits the call at once, and a kept promise holds its value.

```maxon
typealias Level = int(0 to 100)

typealias Levels = Array with Level

function higher(a Levels, b Levels) returns borrowed Levels
	sleep(1)
	if a.count() < b.count() then return b
	return a
end 'higher'

function main() returns ExitCode
	let day = Levels from [3, 4]
	var night = Levels from [1]
	let comparing = async higher(day, b: night)
	let longest = await comparing
	print("{longest.count()}\n")
	night.push(2)
	return 0
end 'main'
```

A `night.push(2)` before the `print` is **E3186**, and one before the `await` **E3943**. The promise of such a call never
leaves the function that started it, whatever the call was given: returning it, storing it, passing it on, or giving its
variable another promise is **E3212**. Bound to a variable, it lends from nothing that its statement makes: `let p = async
higher(day, b: makeLevels())` is **E3927**, as `let got = higher(day, b: makeLevels())` is, while `(await async higher(day,
b: makeLevels())).count()` reads the place before the statement ends.

**A result that holds a borrow.** A function started with `async` may give a value that holds a borrow: a view such as a
slice, a record or tuple that holds one, or an iterator. The await gives the value to the awaiter, which owns and drops
it, and it borrows what the result of the call without `async` would, with the same errors: changing a lender while the
result is in scope is **E3186**, and letting the result outlive a lender is **E3927**. A function that `returns borrowed`
a view follows the same rules. Until the await, the lenders are lent to the coroutine (**E3943**, or **E3102** for a
`mutates` argument). The promise is tied to its scope (**E3212**), whatever the call was given, and its variable takes no
other promise. In `(await async f(makeLevels())).count()` a temporary argument lives to the end of the statement, as in
the call without `async`; binding a promise over a temporary, or over an omitted managed default, that the result may
borrow is **E3927**. An error that holds a borrow follows the same rules: a handler of the await that names it holds the
lenders while it runs, and the error is neither stored nor passed on where it would outlive one.

```maxon
typealias Level = int(0 to 100)

typealias Levels = Array with Level

typealias LevelView = ArrayView with Level

function firstTwo(levels Levels) returns LevelView
	sleep(1)
	return try levels.slice(0, endIndex: 2) otherwise panic("fewer than two levels")
end 'firstTwo'

function main() returns ExitCode
	var day = Levels from [3, 4, 5]
	if day.count() > 0 'read'
		let taking = async firstTwo(day)
		let early = await taking
		print("{early.count()}\n")
	end 'read'
	day.push(6)
	return 0
end 'main'
```

Without the block around `taking` and `early`, the `day.push(6)` is **E3186**:

```maxon error
typealias Level = int(0 to 100)

typealias Levels = Array with Level

typealias LevelView = ArrayView with Level

function firstTwo(levels Levels) returns LevelView
	sleep(1)
	return try levels.slice(0, endIndex: 2) otherwise panic("fewer than two levels")
end 'firstTwo'

function main() returns ExitCode
	var day = Levels from [3, 4, 5]
	let taking = async firstTwo(day)
	let early = await taking
	day.push(6) // E3186: 'day' is borrowed by 'early', which holds a borrow of it
	print("{early.count()}\n")
	return 0
end 'main'
```

### Throwing Async Functions

A promise from a throwing function is awaited with `try await`, which accepts every `otherwise` form a synchronous
`try` does:

```maxon
enum FetchError implements Error
	notFound
end 'FetchError'

function lookup(key String) returns String throws FetchError
	sleep(5)
	if key == "missing" then throw FetchError.notFound
	return "value-of-{key}"
end 'lookup'

function main() returns ExitCode
	let good = async lookup("x")
	let bad = async lookup("missing")
	let g = try await good otherwise "none"
	let m = try await bad otherwise (e) 'failed'
		match e 'why'
			notFound then print("lookup failed: notFound\n")
		end 'why'
		return 0
	end 'failed'
	print("{g} {m}\n")
	return 1
end 'main'
```

A plain `await` on a throwing promise is **E3057**, unless a [`try` block](#try-blocks) or a
[`test` body](#uncaught-errors-in-tests) handles it. The promise of a function that returns `T` is a `Promise with T`;
of one that also throws `E`, a `Promise with (T, E)`.

### Tied and Must-Use Promises

**A promise in a local is linear.** It is never copied and never dropped there: on every path out of its scope it is
awaited, cancelled with `.cancel()`, returned, or passed to a `consumes` parameter. Dropping it at the end of its
scope, overwriting it, or leaving on a path that does none of these is **E3213** (a failure that ends a test aside:
[Uncaught Errors in Tests](#uncaught-errors-in-tests)):

```text
error E3213: this drops 'later', which was never awaited, cancelled, stored or returned: `await later`, call `later.cancel()`, store it or return it
```

Where the promise's result or error cannot be dropped, as a value with a destructor cannot, the message names the await
alone, since the cancel is refused.

A closure does not own a promise: one that captures a promise, or a local that holds one at any depth, is **E3141**, and so is
one in generic code, at each instance whose type argument makes what it captures hold one. A coroutine belongs to the green
thread that started it, and a closure may be stored or sent anywhere while its type says nothing of what it owns. Copy the
fields the closure reads into locals before it, or pass the value to its call as an argument. A closure that only borrows the
value, as it does a parameter of the function it is written in, may read it:

```maxon error
typealias Count = int(0 to 1000)

typealias Namer = function() returns String

type Job
	export var result as Promise with Count
	export var name as String
end 'Job'

function namer(consumes job Job) returns Namer
	// E3141: the closure would own 'job', and 'Job' holds 'Promise with Count' in its field 'result'
	return function() gives job.name.clone()
end 'namer'
```

**A promise whose call lent anything is tied** to what it borrows, and so is the promise of a borrowed place or of a
result or an error that holds a borrow, whatever its call was given. It is bound by the declaration of a local, and it
is awaited or cancelled there, on every way out of the function, an early `return`, a `throw` and a propagating `try`
included (a failure that ends a test aside: [Uncaught Errors in Tests](#uncaught-errors-in-tests)). Returning it, storing it, passing it on, assigning it to a variable declared before it, or leaving it
unawaited is **E3212**:

```text
error E3212: this exit leaves 'p' neither awaited nor cancelled, and the coroutine of the `async` call at 12:10 still holds the data it was given: `await p` or call `p.cancel()` before this exit
```

So every coroutine ends before the frames that lent it anything do. A call that lends nothing, one given only scalars
and values it consumes, gives an untied promise, which may be returned and stored, unless its result is a borrowed place
or holds a borrow. A view, such as a slice, of anything but a value the statement makes, given to a `let` parameter ties
the promise whatever it borrows, a constant too, and so does an interface value or a tuple that a call lends other than as the place in its receiver, since its
words lie in the function that starts the coroutine: give the coroutine an array of its own, `.toArray()`, to hand the
promise on.

### Promises in Collections and Fields

A promise can be held by an array, a map, a record, a tuple or a union's payload when its type is named (`Promise with
T`, `Promise with (T, E)`). Its holder owns the coroutine: dropping the holder cancels every promise it holds, and a
store into a promise field drops what the field held, so each needs promises whose result and error can be dropped
(**E3919**, or **E3017** where a type parameter's `Droppable` bound asks it). A record, a tuple or a union that holds
other promises is taken apart, and each promise awaited and its value ended. An array, a `List`, a `SlotMap` or a
`Slots` of them is emptied in the same way and then ended with `dropEmpty()`. A `Map` takes only values that can be
dropped (**E3017**). A promise leaves an array only by a call that removes it: `pop`,
`remove(at)`, `swapRemove(at)` or `drain()`. A read such as `get(i)` or `first()` lends the element, as the variable of a
`for` does: an `await` of the read itself is **E3901**, and one of a name that holds what was lent, a `let` or the loop's
variable, is **E3141**. Both messages name the calls that take a promise out. `Slots with T`, a library collection, keeps
promises at stable indices and gives one back with `take(at)`.

```maxon error
typealias Tag = int(0 to 100)

typealias TagPromises = Array with Promise with Tag

function nap(tag Tag) returns Tag
	return tag
end 'nap'

function main() returns ExitCode
	var naps = TagPromises.create(0)
	naps.push(async nap(1))
	for p in naps 'each'
		print("{await p}\n") // E3141: 'p' is or holds a promise the loop only lends
	end 'each'
	return 0
end 'main'
```

```maxon
typealias Tag = int(0 to 100)

typealias TagPromises = Array with Promise with Tag

function nap(delay Milliseconds, tag Tag) returns Tag
	sleep(delay)
	return tag
end 'nap'

function main() returns ExitCode
	var naps = TagPromises.create(0)
	naps.push(async nap(200, tag: 1))
	naps.push(async nap(20, tag: 2))
	naps.push(async nap(100, tag: 3))
	let first = naps.awaitAny()
	print("first finished: index {first}\n")
	var sum = 0 as Tag
	for p in naps.drain() 'each'
		sum = try sum + await p otherwise sum
	end 'each'
	print("sum of tags={sum}\n")
	return 0
end 'main'
```

```stdout
first finished: index 1
sum of tags=6
```

`promises.awaitAny()` parks until any promise of the array has
finished and returns its index. It consumes none of them. Each promise can have only one waiter, so `Array.awaitAny`
and `Slots.awaitAny` take `mutates self`. Use `var` for a local collection, as with `naps` above, or `mutates` for a
parameter or receiver. An array with no promise in any slot, one that is empty or whose
every slot a take has emptied, has nothing to wait for: `awaitAny` of it panics at once with `awaitAny of an array that holds no
promise to wait for (empty, or every promise taken); push a promise or do not wait`, so check `count()` first.

A value that holds a promise is not put in an interface value (**E3919**), and never leaves the green thread that started
its coroutine: no message is given it (**E3217**), no closure owns it (**E3141**), and the body of a `parallel` loop does not
read it from around the loop (**E3963**). A coroutine that `async` starts runs on that same green thread, so it may be given
such a value or lent one. Only the owner of a promise awaits or cancels it, but a borrow, such as one through a closure that a
parallel loop calls, may ask it `isComplete()` and `requestCancel()`.

### Waiting for a Success

Use `try requests.awaitAnySuccess()` on a writable `Array` or `Slots` of promises whose work can throw,
including work that returns nothing. The call scans in index order and returns the lowest `ElementIndex`
it finds with a successful result. It skips empty slots and finished failures. If some work is pending and
the scan finds no success, it waits and scans again. It throws `PromiseError.noSuccess` when there are no
promises or every held promise has failed.

The winner and every other promise stay in place. Take the winner and use `try await` to read its result.
You can still read each failure the same way. A second scan can give the same winner until you remove it.
Cancellation of the waiter asks the pending coroutines to end early, as for `awaitAny`.

In generic code, `where T implements FallibleAwaitable` admits exactly the promises that can fail.
It also permits `awaitAny()`. A bound of `Awaitable` alone admits promises that always succeed.

### Collecting Every Promise

Call `awaitAll()` on a writable array of promises to wait for every job and take its result. The results
follow input order, even when the jobs finish in a different order. The array ends empty. On `Slots`,
the call skips empty slots and collects in increasing slot order. All slots end empty and the size stays
the same. An empty collection gives an empty array. For jobs that return nothing, the call returns nothing.

```maxon
function item(n ExitCode) returns ExitCode
	Scheduler.yield()
	return n
end 'item'

function main() returns ExitCode
	var items = [async item(3), async item(1), async item(2)]
	let values = items.awaitAll()
	for (i, value) in values.enumerated() 'items'
		if i != 0 then print(" ")
		print("{value}")
	end 'items'
	let again = items.awaitAll()
	print("\n{items.count()} {again.count()}\n")
	return 0
end 'main'
```

This prints `3 1 2` and then `0 0`. For work that can throw, use `try items.awaitAll()`. Even after
a failure the call waits for every job, takes every promise and throws the error at the lowest failed
index. Successful values and other errors are dropped, so both the result and the error must be `Droppable`.

Use `items.awaitAllSettled()` to keep every outcome, including linear values. It accepts only work that
can throw and never throws itself. For jobs returning `T` and throwing `E`, each element of the result
is a `PromiseOutcome with (T, E)`, either `success(value)` or `failure(error)`. For jobs returning
nothing it is a `PromiseCompletion with E`, either `success` or `failure(error)`.

Both calls forward a cancellation request to all pending jobs together and still collect every outcome.
The checker knows that a local or field is empty when collection returns or throws. If you start the
collector with `async`, await its promise to establish this. Cancelling it can prevent it from starting.
In generic code, spell out the promise type so the result and error types are known.

### Waiting for One Promise

`Promise.wait(mutates self, deadline WaitDeadline) returns bool` waits for completion. Use a `var` or another
writable place because a promise has room for just one waiter. `WaitDeadline.none` waits without a time limit.
`WaitDeadline.within(ms)` gives the wait one budget of `ms` positive milliseconds on a monotonic clock.
The scheduler caps this duration at 2^62 nanoseconds (about 146 years), as for `sleep`.
For an immediate check use `p.isComplete()`.

- `true` means the work finished, including when it threw. Completion wins if the final check sees both completion
  and expiry. An `await` can take the result or throw the error immediately.
- `false` means the wait expired. **The deadline ends only the wait.** The work can finish later. You can wait
  again, ask it to stop with `p.requestCancel()`, or go straight to `await`.

Either way you keep the promise. Even a successful wait leaves every loan in force until `await` or `cancel()`.
The [example below](#cancellation-and-dropped-promises) gives a session time to open before requesting cancellation.

### Cancellation and Dropped Promises

`promise.cancel()` consumes a promise as `await` does, and waits for the coroutine if it has started. Dropping a
promise held in a container or a field cancels it the same way. Dropping a value cancels every promise it holds, at any
depth, before it waits for any, so no coroutine that has not started starts: the promises of a record in a record, of a
union's payload and of the elements of a collection. The drop ends once every one of those coroutines has ended, and what each gave is dropped. Promises that such a result
holds are cancelled once that result is dropped, after its coroutine has ended.

A cancel takes nothing from the coroutine, so it is only for a promise whose result and error can be dropped. Where one has
a destructor, holds a value that has one, or is the owner of a service, the cancel is **E3017**, since `cancel()` bounds
the result and the error `Droppable`; the drop of such a promise in a local is **E3213** whatever it gives, and its drop
as a part of what holds it and a discarded reply (`_ = try h.message()`) are **E3919**: await the promise and end the
value it gives. To stop its work early first, ask with `requestCancel()`, below. For the same reason `cancel()` meets a requirement of an interface only for a conformance whose `where`
gives those bounds (`extension Promise implements Stops where T implements Droppable, E implements Droppable`), else
**E3016**: a call through the interface would cancel a promise of any result.

- A coroutine that has **not started** never runs, and what it was given to own is dropped.
- A coroutine that has **already started** is not torn down where it stands. It is marked, and its waits end early: a
  `sleep` it is in or makes ends at once after a yield, and so does a wait on the event queue, such as a socket or pipe
  read or write, an accept, or a wait for a child's exit, which then fails as a cancelled operation. A task's send that
  is parked for backpressure (see Backpressure) stops waiting for room and fails with `SendError.cancelled`, its
  arguments given back where its kind gives them back; a later send of the coroutine that would park fails so too, so a
  cancelled coroutine never waits for room. A log call to a program's own `LogWriter` is no such send: a cancel does not
  end its wait, which is over once the record is written. A coroutine of a message, a factory or a `finish` never parks at a send, so
  a cancel fails none of its sends. A send that nothing slows is still queued, so the coroutine may end a
  linear value it holds by sending it. A run of a child process that collects its output (`MxSubprocess.run`,
  `Subprocess.run`, `runChildFedAfterLine`), and a `StreamingSubprocess.wait`, ends its wait and fails with `ioFailed`: the cancel ends the wait, not the child, which runs on
  with what it started, its output read by nobody, until it exits by itself or the program ends. The wait ends at once,
  or, where an end of the child's process tree is in progress (at its exit, at the run's deadline or by a `RunEnd`),
  once that end is made. A cancelled run leaves its child to neither its deadline nor its `RunEnd`, so where the child
  must not outlive the run, end it with the `RunEnd` before the cancel or in place of it;
  `Process.endDescendants()` ends it after the cancel. A call that
  blocks its OS thread instead (a regular file's read or write, standard input or output) is not interrupted; the
  cancel waits for it to return. The coroutine runs on to the end of its own code, so a linear value it holds is still
  ended by that code.
- The cancel reaches the coroutines the cancelled one waits on. When it is parked in an `await`, `p.wait` or `awaitAny`, or
  enters one after the cancel, each coroutine it waits on there is cancelled too, and so on down the chain: their waits
  end early and they run to the end of their own code, one that had not started included, since the `await` still takes
  what it gives. The `await` returns that coroutine's result, and the `awaitAny`
  gives the index of one that finished, as each does without a cancel. A `p.wait` asks pending work to end early once
  and keeps its original deadline. This request leaves a service reply or a watch of a service's end alone.
  A coroutine that must finish whatever happens is
  awaited outside the coroutine that may be cancelled. A service's message runs on whatever cancels its reply's awaiter.
- The cancel reaches the iterations of a parallel loop the coroutine runs, on every processor, as it reaches the coroutine's own
  code: a `sleep` or a wait on the event queue in one ends early, an `await`, `p.wait` or `awaitAny` in one cancels what it waits on, a
  send that would park for backpressure (in a task's loop) fails with `SendError.cancelled`, and `Scheduler.quiesce()` returns
  at once with the count as it stands. The cancel skips no iteration, and the loop returns, or throws what an iteration
  throws, as any loop does. A loop whose iterations must wait whatever happens runs outside the coroutine that may be cancelled, where nothing cancels it: a coroutine that the cancelled one awaits, or
  that an iteration awaits, is cancelled with it.
- The cancel then drops what the coroutine returned, a value or an error.

`promise.requestCancel()` asks the coroutine to end early and keeps the promise: it neither waits nor consumes it, and the
`await` it still owes gives what the function gave, a result or an error. A cancel ends the promise and drops that outcome,
so it needs one that can be dropped; a request drops nothing, so a promise of any result and error takes it. The coroutine
is marked as a cancel marks it, with all that is said above of its waits, its sends, the coroutines it waits on and its
parallel loops, except that a function that has not started still runs, its waits ending at once. What the call was lent
stays lent until the `await`. A second request, or one to work that has finished, does nothing. A message a service is
called with runs on, so a request to its reply changes nothing.

```maxon
typealias Port = int(0 to 65535)

type Session
	let port as Port

	static function open(port Port) returns Self
		sleep(60000)
		print("opened {port}\n")
		return Self{port: port}
	end 'open'

	function close(destructs self)
		print("closed {self.port}\n")
	end 'close'
end 'Session'

function main() returns ExitCode
	var opening = async Session.open(80)
	if not opening.wait(WaitDeadline.within(10)) then opening.requestCancel()
	let session = await opening
	session.close()
	return 0
end 'main'
```

```stdout
opened 80
closed 80
```

If the wait expires, the request ends the sleep. A `Session` has a destructor, so `opening.cancel()`
would be **E3017**, and the `await` gives the session to be closed.

### Yielding

`Scheduler.yield()` gives other runnable work a turn and then continues: first the coroutines of its own green thread
that are waiting to run, else other runnable green threads. It never blocks and uses no timer (unlike `sleep(0)`).
Use it in a loop that polls; use `await` or `sleep` to actually wait.

### The Parallel Loop — `parallel`

`parallel` is a `for` whose iterations run at once on the processors. It has three spellings:

- `parallel i in a upto b` (or `to`) runs the body for each integer of the range;
- `parallel x in xs` over an `Array` lends each iteration its own element to change; where the function may change
  `xs`, assigning `x` stores into the array;
- `parallel (i, x) in xs.enumerated()` adds the index of each element.

There is no loop that collects values, so results are written into the elements of a preallocated array:

```maxon
typealias Num = int(0 to 1000000)

typealias Nums = Array with Num

function main() returns ExitCode
	let base = 3 as Num
	var squares = Nums.filled(6, value: 0)
	parallel (i, sq) in squares.enumerated() 'squares'
		sq = try (i as Num) * (i as Num) + base otherwise 0
	end 'squares'
	parallel x in squares 'halve'
		x = x / 2
	end 'halve'
	var total = 0 as Num
	for x in squares 'sum'
		total = try total + x otherwise total
	end 'sum'
	print("{total}\n")
	return 0
end 'main'
```

```stdout
35
```

The checker proves the body safe from the borrow rules, with no run-time check:

- It reads what is around it, and changes or moves only its own element and what it declares (**E3962**, which says
  to write each iteration's result into its element and combine them after the loop).
- While it changes its element, the loop holds the array to be changed, as `for mutates` does, and its iterations run beside one
  another. So the body has no read of the array in it, by whichever name it reaches it (**E3962**): the variable, a bare field, `self` or
  the record that holds it, a method that reads it, a loop around this one, or a function value called or passed on. And no view of it
  made before the loop is still held, nor a value that holds one, nor a loop that walks it around this one (**E3186**). Bind
  before the loop what the body needs, `let total = xs.count()`, or a copy, `let copy = xs.clone()`, which a view may be made from too;
  call a method that reads the array on a copy of its receiver, `let copy = self.clone()` and `copy.total(i)`, or pass it what it needs;
  or end the view in a block of its own. What the body changes is told part by part: a
  loop over `self.names` reads `self.notes`, also through a method of the same module that reads no more of `self` than that, itself, by the methods that it calls or by those
  that its closures call. A method that gives a function value to a coroutine that it does not await where it starts reads all of
  `self` that its closures call a method on. A
  loop that
  changes no element reads the array as any `for` does.
- What it reads from around it must be able to cross between threads: a promise or an OS handle is **E3963**, and so
  is an array of them walked by the loop. The error of a failure that leaves the body crosses back where a handler
  that names it or the function's caller takes it, so one whose type may hold either, or the owner of a service, is **E3963** too: handle it in the
  body. It may borrow what outlives the loop, as any error may (**E3927**). Under a `try` block whose handler names no error, or in a test, each iteration drops its own error before its locals
  end, so that error may borrow them and may hold a promise. Generic code is checked at each instance.
- The loop throws the error of one iteration and drops those of the others, so an error that leaves the body to such a
  handler or to the caller must be one that can be dropped: one that holds a value with a destructor is **E3919** at the
  loop. End it in the body with a handler of its own, or throw one that can be dropped. An error over a type parameter
  needs a `Droppable` bound there.
- In a test the iteration that fails drops its own error, so the error of a failure that no handler catches must be one
  that can be dropped (**E3919** at the loop): a lock it holds would stay held, and the other iterations could wait for it
  for good. The error's type decides, whatever case is thrown.
- `continue` of the loop ends one iteration; `break`, a jump to a loop around it, and `return` are **E3961**. To stop
  the loop, throw: a body that throws makes the loop throw the error of the lowest index that failed. Every iteration
  below that index runs, and one past it may run too. The processors take the indices in chunks of consecutive ones: a
  chunk ends at its first iteration that throws, a chunk that has begun otherwise runs to its end, and a chunk that has
  not begun and lies past a failed index is not run. With one processor, or `has workers 1`, the loop is one chunk, so no
  iteration past the failed one runs. The body fails with one error type or several as any code there does: with several
  under a `try` block whose handler names no error, or in a test, which fails with the error of the lowest index.
- It walks a range of integers or an `Array`; anything else (a String's characters, `drain()`, a type with the
  iteration protocol) is **E3960**.
- It may await, sleep, send to a service and nest another parallel loop. A cancel of the coroutine that runs the loop
  reaches every iteration, on whichever processor it runs, and the iterations of a loop nested in one: every wait in it that a
  cancel ends (a `sleep`, a wait on the event queue, an `await` or `awaitAny`, a send that would park for backpressure,
  `Scheduler.quiesce()`) ends as the coroutine's own does (see [Cancellation and Dropped
  Promises](#cancellation-and-dropped-promises)). The cancel skips no iteration, and the loop returns, or throws what an
  iteration throws, as any loop does.

A `has workers n` [clause](#clauses), before the loop's label, caps how many of its chunks run at once, the caller's
among them. `n` is a `WorkerCount`, a count from 1, which `Scheduler.processorCount()` returns, so
`has workers Scheduler.processorCount()` needs no conversion. A loop of 0 or 1 indices, or one run with one processor,
runs on the caller and allocates nothing.

### Services — `spawn`

A **service** is declared with `service`, which takes the body of a `type`: fields, static functions and methods.
Its `export` and `public` instance methods are its **messages**. `spawn T.factory(args)` starts it: the static
factory builds the state, and the messages run one at a time, in the order the sends were made. A service holds a
green thread only while one of its messages runs. Its stop policy, a `has stopPolicy` clause on its header, says which
of the messages still queued a stop runs and which it drops ([Stopping a Service](#stopping-a-service)).

```maxon
typealias Count = int(0 to 1000000)

service Calc has stopPolicy Drain
	var count as Count

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function bump(mutates self, by Count)
		self.count = try self.count + by otherwise self.count
	end 'bump'

	export function total() returns Count
		return self.count
	end 'total'
end 'Calc'

function main() returns ExitCode
	let calc = spawn Calc.create()
	try calc.bump(3) otherwise ignore
	try calc.bump(4) otherwise ignore
	let n = try await calc.total() otherwise 0
	print("total={n}\n")
	calc.stop()
	return 0
end 'main'
```

```stdout
total=7
```

- **`spawn` starts a `service` alone.** A spawn of a type declared with `type` is **E3134**, whose fix declares it
  a `service` with `has stopPolicy Drain`; so is a spawn whose target is not a static factory returning the type. A factory that cannot throw runs as the service's first message, and the spawn returns
  at once; one that throws runs where the spawn is, and the spawn fails with its error (`try spawn ...`). `spawn` is
  a contextual keyword, still usable as a name; `service` and `parallel` are reserved words.
- **Every service has a message union**, `Calc.Message`, with a case for each of its messages: code writes its cases
  (`Calc.Message.bump(3)`) and reads a case's `name`, and a backlog policy or a
  [stop policy](#a-stop-policy-of-your-own) takes the messages as values of it. A generic service's is
  `Box.Message with Small`, or `SmallBox.Message` through a typealias of an instance, from any module. The one service
  without it declares a member `Message` of its own and has no message that names a policy.
- **A kept message is changed in place only where its preconditions do not look.** A message that a program keeps before it
  posts it may be matched, and a payload bound `mutates`, but for one that a clause or a key's tie of the message reads
  (**E3978**): the handler tests neither, since the case proved both where it was made. Such a message is taken apart and
  made anew. Where a key is tied to a table, the function that makes the message takes the key as a plain number, casts it
  back and asks the table for it with `check`:

  ```maxon
  typealias Nums = Array with Count

  interface Picker
  	function pick(xs Nums, at ElementIndex, note String) requires at < xs.count()
  end 'Picker'

  service Board implements Picker has stopPolicy Drain
  	static function create() returns Self
  		return Self{}
  	end 'create'

  	export function pick(xs Nums, at ElementIndex, note String)
  		print("{note}: {xs.get(at)}\n")
  		self.handle.requestStop()
  	end 'pick'
  end 'Board'

  function picking(consumes xs Nums, at ElementIndex, consumes note String) returns Board.Message
  	if at >= xs.count() then panic("past the end")
  	return Board.Message.pick(xs, at: at, note: note)
  end 'picking'

  function moved(consumes message Board.Message, to ElementIndex) returns Board.Message
  	return match consumes message 'parts'
  		pick(xs, _, note) gives picking(xs, at: to, note: note)
  	end 'parts'
  end 'moved'

  function main() returns ExitCode
  	let board = spawn Board.create()
  	let xs = Nums from [10, 20, 30]
  	if xs.count() == 0 then panic("empty")
  	var message = Board.Message.pick(xs, at: 0, note: "first")
  	match message 'note'
  		pick(_, _, mutates note) then note = "moved" // no clause reads 'note'
  	end 'note'
  	message = moved(message, to: 2)
  	let done = board.stopped()
  	let timer = Timer.notifyAfter(0, message: board.post(message))
  	await done // moved: 30
  	timer.cancel()
  	board.stop()
  	return 0
  end 'main'
  ```
- **The rules of a service are checked at its declaration**, in its own module, whether or not anything spawns it.
- **The compiler declares the types `T.handle` and `T.owner` for every service `T`.** A `static let`, `static function`
  or nested `typealias` named `handle` or `owner` in the service or an extension of it is a duplicate declaration
  (**E3006**). Fields, instance methods and messages can use either name because they are reached through a value.
- **A generic service** (`service Box uses T`) is one service per instance; its handle is spelled through a
  typealias, `typealias SmallBox = Box.handle with Small`. Every type the compiler makes for it is named at an instance
  the same way, the type arguments after the member being the service's: `Box.request with Small`,
  `Box.take.sendError with Small`, `Box.work.awaitError with Small`. Inside the service the member written bare is at
  the service's own parameters; outside it, bare, it is **E2056**. The [`unionCases`](#union-cases-discriminant-as-an-enum)
  of one of these unions takes no type argument and is written bare anywhere.
- **A generic service never loses a value that cannot be dropped.** A parameter such as `Crate with T`, built from a type
  parameter that nothing says is droppable, gives its message a send error of its own, the same union at every instance:
  `Box.take.sendError with Token` gives the crate back, and at a type argument that can be dropped `otherwise ignore` is legal.
  What a message may not do with a value that cannot be dropped is judged at the instance: a `let` parameter (**E3966**), a
  policy other than `Keep` (**E3967**) and a missing [unrun body](#the-unrun-body) (**E3958**) at the spawn, a post (**E3968**) and an
  interface handle (**E3177**) at the instance of the handle. A message whose own `where` the instance does not meet is none
  of it; where that `where` asks an interface only another module sees the type argument conform to, its send is judged
  too. A message with a policy other than `Keep` fails its send
  with `SendError` or `SendBusyError`, since it runs only where its arguments can be dropped. `where T implements Droppable`
  on a message keeps it off every instance at a type with a destructor, and its send fails with `SendError`.
- **A message may take these types too**, of its own service as of another. The request union holds what the messages take, so
  a message takes a request of its own service in a container, `consumes earlier Array with Store.request`, or directly
  where another message makes a request without one. Where no request can be made without another first, as where the one
  message takes `earlier Store.request`, it is **E4014** at the parameter. A message that takes the error of its own send
  is **E4014** too, since each case of that error holds the message's arguments: take the parts of the error, or a union of
  your own with a case that holds none of it. A message of a generic service that takes one of these types over a larger
  type argument than its own, `Array with (Box.request with (Box.handle with T))`, is **E3184**.
- **Inside a message**, `self.handle` is a handle to the service itself, through which it asks for its own end
  (`self.handle.requestStop()`), and `reply.later()` defers the reply ([Deferred Replies](#deferred-replies--reply)). A
  `type` has neither (**E3222**).
- **What a message, a factory or a `finish` runs in a coroutine or a parallel loop works for its service**, however
  deeply the two are nested, as a direct call does: `self.handle` there is the service's,
  `underLoad()` gives its load, a send does not park for backpressure, and the service's own end waits for a service
  that an owner's `stop()` or a one-shot ends there.
- **`self.handle` is the handle of the service whose state it is read on**, which is the one that runs, since
  [a state stays with its service](#a-services-state). Only a throwing factory makes a state with no service: in the methods
  that it calls on one, and in those that its caller calls on one that it threw, `self.handle` panics.

#### A Service's State

A value of a service's type is a **state** of the service. The service that a spawn starts runs on the one that its factory
returned, and nothing else has it: other code reaches it by messages, through a handle. A factory may make others while it
works, which end with it.

```maxon
typealias Count = int(0 to 1000)

service Tally has stopPolicy Drain
	var count as Count

	static function create(first Count) returns Self
		var made = Self{count: 0}
		made.add(first)
		return made
	end 'create'

	function add(mutates self, n Count)
		self.count = try self.count + n otherwise self.count
	end 'add'

	export function total() returns Count
		return self.count
	end 'total'
end 'Tally'

function main() returns ExitCode
	let tally = spawn Tally.create(4)
	let n = try await tally.total() otherwise 0
	print("total={n}\n")
	tally.stop()
	return 0
end 'main'
```

```stdout
total=4
```

- **Only a factory makes one.** The record literal of a service's type is written in the body of a factory that returns
  that very type, and a factory is called by a `spawn` alone. A literal anywhere else, in a static function that returns
  something else, in a closure or in a `static let`, is **E3972**, and so is any other call of a factory. A factory of
  `Box` that returns a `Box with Number` returns another type than its own, so it makes no state. A factory is no
  function value either (**E2078**): a closure that spawns it is one, `function(n Count) gives spawn Tally.create(n)`.
- **It is never copied.** `clone()` of a state is **E3918**, and a service's type is no `Copyable` type argument
  (**E3017**).
- **It never leaves its service.** A state is no parameter of a message or a factory and no reply (**E3217**), no error of
  a message (**E3140**), no error that leaves a `parallel` loop (**E3963**), no frozen value (**E3171**) and no interface
  value (**E3217**), and no closure owns one (**E3141**). A closure that only reads `self` is legal, and a helper of every
  type that implements `Named` takes a state at a type parameter, `uses T where T implements Named`.
- **No state holds a state**, of its own service or of another: a field of a service whose type is or holds one is
  **E3972**. A service that needs another holds its handle, or the owner that a spawn gives.

Within the service a state is lent as any value is: a message calls its methods, passes it to a `let` or `mutates`
parameter, and reads it in its coroutines and its `parallel` loops. What two services share, or a program uses with no
service, goes in a `type`.

#### Owners and Handles

`spawn` gives the service's **owner**, a `T.owner`, and the owner ends the service, with `o.stop()`
([Stopping a Service](#stopping-a-service)). The owner is linear, like an open file:

- It is never copied: `clone()` of it is **E3918**, whose fix writes `o.handle`.
- It is never dropped. The scope that holds it ends it on every path out with `o.stop()`, or moves it on, else
  **E3919**, whose fix (`maxon fix`) writes the `stop()` calls, the service bound last stopped first. A bare
  `spawn W.f()` statement leaves its owner unended and is **E3919** too.
- `o.stop()` consumes it, so a send through `o` after it is **E3102**. Send before the stop, or ask for the end with
  `o.requestStop()` and call `o.stop()` afterwards.
- `_ = spawn W.f()` is a **one-shot**: the service is stopped as soon as its factory has run, and in `main` the statement
  returns once the service has ended, so the work given to a one-shot whose stop policy is `Drain` is done before the
  next line.
- It does not cross to another thread, and a closure does not capture it. It may be held by a local, a field, an
  element, a union's payload and a service's state, and returned. A state that holds owners implements `Ends` and
  stops them in its `finish` (below).

`o.handle` gives a **handle**, `T.handle`: one word that holds nothing and keeps nothing alive. Handles are copied
freely, cross in messages and may be kept anywhere, a service's state included, even its own handle. Where a
`T.handle` is expected, an owner lends one and stays where it is (`report(counter)` below). A send through a handle
of a service that has been asked to stop fails with `serviceStopped`. `h.requestStop()` asks the service to stop,
`h.stopped()` gives a promise that completes when the service has ended, `h.notifyStopped(message)` posts a message to
another service then, and `h.isStopRequested()` says whether it was asked to stop.

**The process exits when `main` returns**, as a Go program does. A green thread, a coroutine or a timer still live is cut
off where it is. A service is not: `main` cannot return without stopping the owners it holds, and each `stop()` waits, so
the services have ended by then, the queued messages run or dropped as each declaration says. `main` awaits its promises
before it returns. `Process.exit` and a panic end the process without waiting for anything: a `finish` that has not run
never does, and a value that cannot be dropped, such as an open file, is not ended when a service or a queued message
holds it (the system closes files and sockets, but no destructor runs, so a commit or a flush that one would have done is
not done). A service's own end waits for the services it stopped as their owner, in a message, a factory or a `finish` or
in a coroutine or a parallel loop of one, so where one of them never ends, neither does it.

#### Messages and Replies

- **Every send is a throwing call**, written `try h.message(...)` with an `otherwise`, propagated, or inside a
  block-form `try`; a send without `try` where nothing catches is **E3057**. It fails, with `SendError`, as
  `serviceStopped` once the service has stopped, and as `cancelled` where a cancelled coroutine's send would park for
  backpressure (see Cancellation and Dropped Promises). A message that takes a value that cannot be dropped (a `TcpClient`, a `Timer`) fails instead with an
  error of its own, `Sink.take.sendError`, whose cases `serviceStopped` and `cancelled` each hold the arguments, in the order of the
  parameters, so the sender gets them back: `try h.take(file) otherwise (e)` ends them with `match consumes e`, and dropping
  the error is **E3919**. A function that propagates it names it, `throws Sink.take.sendError` (`lib.Sink.take.sendError`
  from another module); naming one of a kind that takes nothing that cannot be dropped is **E3011**. Where that kind's send
  fails with `SendError`, `maxon fix` writes `SendError` over the whole name, unless the bare name there is another
  declaration's or a module's, a comment stands inside the name, the name is all that a `typealias` names, or the
  message's backlog policy is itself refused. A mailbox has no
  capacity: a send never fails because the service is busy, though backpressure may slow it (below).
- **Replies.** A message that returns or throws replies. `try await h.total() otherwise 0` sends and awaits; `let p =
  try h.total()` sends and keeps the reply as a promise (`Promise with T`, or `Promise with (T, E)` for a message that
  throws), awaited later. A reply's promise is never tied. A replying message sent as a statement is **E3190**, as a
  branch of a conditional, an arm of a match or a `try` inside the statement's, or written into a tuple, an array or a map
  that the statement drops, as much as alone: await it, keep it, or drop it on purpose with `_ = try h.total() ...`, or
  with the `_` of `if let _ = try h.total()`.
- **The error of an await.** An await fails with what the message's handler throws, unless the reply may fail with more:
  a message whose policy sheds it fails `busy`, and one of a service whose stop policy
  [may drop](#stopping-a-service) a message fails `serviceStopped`.
  Its await then fails with an enum the compiler makes, `Worker.work.awaitError` (`lib.Worker.work.awaitError` from
  another module): the handler's cases, then `busy`, then `serviceStopped`. It is named wherever a type is written,
  `Array with Promise with (Count, Worker.work.awaitError)`, and its cases are values, `Worker.work.awaitError.busy`.
  Naming it for a message whose await fails with what its handler throws alone, that has no reply, or of an interface,
  is **E3011**, with the reason; a handler whose await's error would begin with itself, through the await errors the
  handlers throw, is **E3091**.
- **Only messages are sent.** A call through a handle of a method that is not `export` or `public`, or of a static,
  is **E3136**. A message is as visible as its service and no more (**E3167**).
- **A service may not declare a method that a built-in one hides** (**E3973**): `stop`, the
  end of its owner, or a message named `requestStop`, `stopped`, `notifyStopped`, `post`, `mostQueued` or
  `isStopRequested`, a method of every handle. A method that is no message may have those last six names.
- **An extension adds no message, factory or `finish` of a service, and no service or policy interface.** An `extension` of a `service` may not declare an
  `export` or `public` instance method with no type parameters of its own (a message), a static function that returns the
  service (a factory) or a method named `finish`; and no extension of any type says it implements an interface of the
  library's `services` module (`Ends`, `BacklogPolicy`, `CoalescingPolicy`, `SheddingPolicy`, `StopPolicy`) or one that
  extends one, or adds a method that meets a requirement of one its declaration implements, as a policy's `admit`,
  `shed` or `atStop`; nor does an extension of such an interface add a method that meets one of its requirements, as
  `extension Ends` with a `finish` (**E3994**): declare them in the type itself, in each type that implements the
  interface. A requirement of such an interface is met by the type's declaration alone: one whose declaration lacks it is
  **E3016**, whatever an extension adds.
- **Backpressure is the runtime's.** A service that falls a turn (64 messages) behind slows its senders: a
  task (`main`, and the coroutines and parallel loops it runs) parks at the send, and a sending service is held after its
  handler, until the receiver lets it go. A service that is behind itself, or has senders waiting, first handles what it holds. While
  it is held it handles nothing, so its timers and sockets are handled later than they were due: none is lost, and a ticker skips the ticks it missed.
  A service whose timers must not wait for a slower one names another policy than `Keep` on the message it sends it. Of several slow services
  that it sends to, each holds it, so it goes on once the last of them has let it go, and none of their queues grows without end. A service is behind while a turn of sent messages waits, and, once a turn of its
  messages has run without catching up, until it has caught up: half a turn (32 messages) or fewer are left, those its timers and
  sockets post among them. The tasks it slowed go the oldest first, and while one waits, no other sends more than its share, about
  two microseconds of the service's time and at least one message, before it waits its turn behind them, though the service is not behind: the
  tasks that send a slow service take turns. A send that a message, a factory or a `finish` makes in a coroutine or a parallel
  loop is its service's: it does not park. A service's sends to itself never slow it. No program chooses a number. A
  cancel of a parked coroutine ends its wait (see Cancellation and Dropped Promises), and a stop of the
  receiver lets every sender it slowed go. A service that has been asked to stop is slowed by no receiver.
- **Backlog policies.** A message may name what becomes of its work while its service is behind, in a
  `has backlogPolicy T` [clause](#clauses): `Keep` (the default: senders are slowed), `Refuse` (a message with a reply
  fails with `busy`), `DropNewest`, `DropOldest`, `Latest` (only the newest message of the kind waits), and
  `PerClientFair`, all from the library's `services` module, or a program's own type that implements `BacklogPolicy`.
  A policy with state is a field of the service, named as `has backlogPolicy self.field`. A shedding policy named as a
  type is a `type` with no fields, of which the compiler makes a value for its `shed`: one with fields, an enum, a union,
  a type with a destructor or a `service` is **E3949**.

<!-- within:
typealias Level = int(0 to 100)

service Dial has stopPolicy Drain
	var level as Level

	static function create() returns Self
		return Self{level: 0}
	end 'create'

...
end 'Dial'
-->
```maxon fragment
	export function set(mutates self, value Level) has backlogPolicy Latest
		self.level = value
	end 'set'
```

#### Stopping a Service

A service says on its declaration what a stop does with the messages still queued, in its stop policy, a
[clause](#clauses) of its header:

- **`service Log has stopPolicy Drain`** runs them, then ends. It is for messages that are work to be done: writes,
  saves, anything a caller sent expecting it to happen.
- **`service Search has stopPolicy Discard`** drops them, then ends. It is for work whose only point is its answer, or
  that is worthless once the service is stopping: lookups, prefetches, progress updates.
- **`service Store has stopPolicy SavesOnly`**, a [policy of your own](#a-stop-policy-of-your-own), runs some of them
  and drops the others, then ends. It is for a service that takes work of both kinds.

The message that is running as the stop comes runs to its end under each. The clause is required: a service without
one is **E3908**, which names `Drain` and `Discard`, and `maxon fix --choices` writes `has stopPolicy Drain`. Whoever
stops a service does not choose: the end is the declared one.

`Drain` and `Discard` are types of the library's `services` module, which implement its interface `StopPolicy`.
`Discard` and every policy of your own **may drop** a message; `Drain` drops none. A caller that wants the queued work of
a service whose stop policy may drop it done first awaits a reply: a service starts messages in the order they were
sent, so the reply comes after what the caller sent before it.

```maxon
typealias Count = int(0 to 1000000)

service Index has stopPolicy Discard
	var words as Count

	static function create() returns Self
		return Self{words: 0}
	end 'create'

	export function add(mutates self, n Count)
		self.words = try self.words + n otherwise self.words
		print("added {n}\n")
	end 'add'

	export function count() returns Count
		return self.words
	end 'count'
end 'Index'

function main() returns ExitCode
	let index = spawn Index.create()
	try index.add(2) otherwise panic("Index has stopped")
	let words = try await index.count() otherwise 0 // the reply comes after the work sent before it
	print("words={words}\n")
	try index.add(3) otherwise panic("Index has stopped")
	index.stop() // drops add(3) where it has not started
	return 0
end 'main'
```

Output: `added 2`, `words=2`, and `added 3` only where the service had started it before the stop.

**`o.stop()`** is the owner's end of its service:

- In `main`, a test, and their coroutines and parallel loops, it returns once the service has ended: the running message
  finished, the queued ones run or dropped, its `finish` run, and every service it stopped as their owner ended.
- In a message, a factory or a `finish`, and in what they call, it returns at once, since a message never waits
  ([Holders Never Wait](#holders-never-wait)). The service that stops does not count as ended until the child has, so
  whoever waits for it waits for both. **The next line cannot rely on the child's end.** A service that must act after it
  asks for a message with `child.notifyStopped(...)`, before the `stop()` that consumes `child`.

```maxon
typealias Job = int(0 to 1000000)

service Worker has stopPolicy Drain
	static function create() returns Self
		return Self{}
	end 'create'

	export function run(job Job)
		print("job {job}\n")
	end 'run'
end 'Worker'

service Supervisor has stopPolicy Drain
	static function create() returns Self
		return Self{}
	end 'create'

	export function batch()
		let worker = spawn Worker.create()
		try worker.run(1) otherwise panic("Worker has stopped")
		worker.notifyStopped(self.handle.post(Supervisor.Message.workerEnded))
		worker.stop() // returns at once: job 1 may not have run yet
	end 'batch'

	export function workerEnded()
		print("worker ended\n")
		self.handle.requestStop()
	end 'workerEnded'
end 'Supervisor'

function main() returns ExitCode
	let supervisor = spawn Supervisor.create()
	try supervisor.batch() otherwise panic("Supervisor has stopped")
	await supervisor.stopped()
	supervisor.stop()
	return 0
end 'main'
```

Output: `job 1`, then `worker ended`. A service that has itself been asked to stop by then does not run that message,
which is why `main` waits for the supervisor to ask for its own end.

**`requestStop()`** asks a service to stop and returns at once. Every handle (`T.handle`, `I.handle`) and the owner have
it, and a message asks for its own service's end with `self.handle.requestStop()`. It consumes nothing and waits for
nothing: the owner still has to call `stop()`. To wait for an end that someone else asks for, write
`await x.stopped()` and then `x.stop()`, since `stop()` on its own asks for the end itself.

Once a service has been asked to stop, its mailbox is closed: later sends fail with `serviceStopped`, and a sender that
backpressure slowed is let go (a task waiting at its send goes on, and a sending service held after its handler runs its
next message). A message that a stop drops releases what it holds, or runs its
[unrun body](#the-unrun-body), and the await of its reply fails with `serviceStopped`.

No receiver slows a service that has been asked to stop: what its stop policy, unrun bodies, `finish` and the messages
that a stop still runs send is queued, once each and in order. So its end waits only for its own work and for the
services it stopped as their owner.

**`stop()` waits for as long as the service takes.** A service whose message never returns, in a loop that does not end,
a wait on a socket that sends nothing or a read of standard input, never ends, and `stop()` on it hangs; cancelling the
coroutine that waits does not end the wait. A program that has to leave anyway calls `Process.exit`, which waits for
nothing.

Only a stop ends a service: no drop of a handle does.

**A state that ends with its service** implements `Ends`, `function finish(consumes self)`, which the service is given
once it has stopped, after the queued messages have run or been dropped. A state that holds a value that cannot be
dropped, an open file, a socket or an owner, must implement it (**E3956**), and its `finish` ends each such field, an
owner with `stop()`. Only a service implements `Ends`: a `type`, `enum` or `union` that does, or that implements an
interface extending it, is **E3998**, as nothing would call its `finish`. A value of another type that has something to
end declares a [destructor](#destructors). A type parameter may be bounded by `Ends`, and a service lends its state to
it; no value of the interface `Ends` is ever made, since a state stays with its service.

`h.isStopRequested()` returns a `bool`: whether the service was asked to stop. Every handle and the owner have it, and
`self.handle.isStopRequested()` asks a message about its own service. It is `false` while the service runs, idle or
overloaded, and `true` once `stop()` or `requestStop()` was called on it, and in every later state, through a handle kept
after the service ended too. `true` is final; `false` may be out of date at once. `true` does not say that the service
has ended, which `h.stopped()` tells: queued messages may still run. A caller that sees `true` also sees what came before
the stop.

`isStopRequested()` never waits, so a message, a factory or a `finish` may call it. A long message stops itself with
it, as Go code does on `ctx.Err()`:

```maxon
typealias Count = int(0 to 1000000)

service Crawler has stopPolicy Drain
	var pages as Count

	static function create() returns Self
		return Self{pages: 0}
	end 'create'

	export function crawl(mutates self)
		while not self.handle.isStopRequested() 'pages'
			self.pages = try self.pages + 1 otherwise self.pages
		end 'pages'
		print("crawl stopped\n")
	end 'crawl'
end 'Crawler'

function main() returns ExitCode
	let crawler = spawn Crawler.create()
	try crawler.crawl() otherwise ignore
	crawler.stop()
	return 0
end 'main'
```

```stdout
crawl stopped
```

A message that loops until a stop holds its service, so whoever is to ask for the stop must be able to run. A task that
sends the service more messages may be slowed at a send by backpressure, and then never reaches its `stop()`: ask for
the stop from a party that sends the service nothing more. A coroutine that loops so without a yield keeps its parent and
its siblings from running: where one of them asks for the stop, the loop calls `Scheduler.yield()`.

#### A Stop Policy of Your Own

A type that implements `StopPolicy with Store.Message` is a stop policy of the service `Store`. Its `atStop` is lent a
message, as a value of the service's message union, and returns a `StopDecision`: `run` handles the message, as under
`Drain`, and `drop` does not, as under `Discard`.

```maxon
typealias Percent = int(0 to 100)

typealias Tally = int(0 to 1000000)

type SavesOnly implements StopPolicy with Store.Message
	function atStop(mutates self, message Store.Message) returns StopDecision
		return match message 'm'
			save(_) gives StopDecision.run
			progress(_) gives StopDecision.drop
			close gives StopDecision.drop
		end 'm'
	end 'atStop'
end 'SavesOnly'

service Store has stopPolicy SavesOnly
	static function create() returns Self
		return Self{}
	end 'create'

	export function close()
		try self.handle.save(1) otherwise ignore
		try self.handle.progress(50) otherwise ignore
		try self.handle.save(2) otherwise ignore
		self.handle.requestStop()
	end 'close'

	export function save(id Tally)
		print("saved {id}\n")
	end 'save'

	export function progress(done Percent)
		print("progress {done}\n")
	end 'progress'
end 'Store'

function main() returns ExitCode
	let store = spawn Store.create()
	try store.close() otherwise panic("a running service takes the send")
	await store.stopped()
	store.stop()
	return 0
end 'main'
```

```stdout
saved 1
saved 2
```

- **The clause names a type or a field.** `has stopPolicy SavesOnly` names a `type` with no fields (**E3949**), of which
  a fresh value answers for each message. A policy with state is a field of the service that its factory sets, named
  `has stopPolicy self.field`, so two services of one type may end differently. The field is a `var` (**E2013**), and it
  may be the field that holds a backlog policy. An interface, or a type that implements no `StopPolicy`, is **E3947**,
  named in the clause or as the field's type; a field the service lacks is **E3018**, and a policy that reads another
  service's messages **E3950**. `Drain` and `Discard` are named as the type, so a field that holds one is **E3947**. A
  service with a member of its own named `Message` hides its messages, so a policy of its own needs that member renamed
  (**E3950**).
- **It is asked once about a message, where the message would start**, on the service's thread, if
  `self.handle.isStopRequested()` is `true` there: a message that started before the stop is never asked. A `Latest`
  message is asked about with the arguments it holds then. One that a backlog policy shed is not asked and fails `busy`,
  and a posted message that is cancelled, or comes after its service has ended, is dropped unasked.
- **The message is lent.** `atStop` may read it, but never keeps (**E3900**) or changes it: assigning it or changing a
  part of it is **E2013**, and passing it to a `mutates` parameter is **E3210**. `StopPolicy`
  [requires `service`](#holders-never-wait), so `atStop` waits on no other party (**E3210**, **E3221**) and sends only
  messages that name a backlog policy (**E3957**). It throws nothing (**E3016**).
- **The compiler does not read the answers.** A service whose policy always returns `run` has every consequence of one
  that [may drop](#stopping-a-service) a message.
- **A later message may rely on a dropped one.** A policy may drop a message and run one sent after it that assumed it
  had run, as a `write` after a dropped `open`. Nothing checks this: it is the policy's author who answers for it.

#### The Unrun Body

In a service whose stop policy [may drop](#stopping-a-service) a message, one that takes a value that cannot be dropped,
such as a `TcpClient` or a `Timer`, has a second body, `end 'name' unrun 'label'`, which runs in place of the first where
a stop drops the message, so the value is still ended:

```maxon
service Greeter has stopPolicy Discard
	static function create() returns Self
		return Self{}
	end 'create'

	export function greet(consumes client TcpClient)
		var connection = client
		try connection.send("hello\n") otherwise ignore
		try connection.close() otherwise ignore
	end 'greet' unrun 'dropped'
		try client.close() otherwise ignore
	end 'dropped'
end 'Greeter'

function main() returns ExitCode
	let client = try TcpClient.connect("127.0.0.1", port: 8080) otherwise return 1
	let greeter = spawn Greeter.create()
	try greeter.greet(client) otherwise (e) 'unsent'
		match consumes e 'why'
			serviceStopped(socket) then try socket.close() otherwise ignore
			cancelled(socket) then try socket.close() otherwise ignore
		end 'why'
	end 'unsent'
	greeter.stop()
	return 0
end 'main'
```

- Every message with a parameter that cannot be dropped, of a service whose stop policy may drop a message, must have
  one (**E3958**). Its other messages may. A message of a service whose stop policy is `Drain` may not, and neither may a
  function that is no message (**E3959**).
- It has the message's parameters and owns every one of them, so it ends or moves on each that cannot be dropped
  (**E3919**), into a field that `finish` ends for one. It has `self` as the message has it: it changes the service's state
  where the message takes `mutates self`.
- It runs on the service's own thread, in the dropped message's turn, the dropped messages in the order they were sent:
  the factory has run and `finish` runs after all of them.
- This holds for a message that a timer, a socket or a watched end posted, too, if it was queued. End what has not come in
  `finish`.
- It follows a message's rules: it waits on no other party (**E3221**). It returns nothing (**E3005**), throws nothing
  (**E3059**) and makes no deferred reply (**E3222**). The await of the dropped message's reply fails with
  `serviceStopped` once it has run.
- Backpressure does not hold what it sends: no receiver slows a service that has been asked to stop.
- Only a stop runs it. A send to a service that has stopped gives the values back in its error, and a message that a
  [backlog policy](#messages-and-replies) sheds runs no body. A **posted message** that is cancelled, or comes after its
  service has ended, runs none either: it may take only values that can be dropped (**E3968**).
- `maxon fix` writes a missing one where every such parameter has exactly one way to end it.

#### What Crosses a Message

A message's parameters, its reply, its errors and the factory's parameters must be able to cross between threads:
scalars, floats, `String`, enums, values that own their parts and hold only what crosses, frozen values, handles and
interface values. A parameter is `let` or `consumes`; either way the argument **moves** into the service, and reading
the sender's variable afterwards is **E3102**. These are **E3217** (**E3140** for an error that cannot cross back):

- a `mutates` parameter: nothing is lent to a service, which runs after the sender's frame may be gone;
- a promise, or anything that holds one: a coroutine belongs to the green thread that started it;
- a function value, which a message could call only by waiting on what the check cannot see;
- the contents of a frozen value, which are lent;
- the [state of a service](#a-services-state), or anything that holds one;
- a value bound to its thread, such as a `MachinePin`.

```maxon error
typealias Count = int(0 to 1000)

typealias Counts = Array with Count

service Sink has stopPolicy Drain
	static function create() returns Self
		return Self{}
	end 'create'

	export function take(mutates xs Counts) // E3217: the parameter 'xs' of the message 'take' is mutates
		xs.push(1)
	end 'take'
end 'Sink'
```

A service's state holds no promise (**E3216**): a message or the factory awaits or cancels the coroutines it starts
before it returns. Text printed by `main` and by a service may interleave in any order; sequence it through awaited
replies when order matters.

### Interface Handles

A service may implement an interface, and `I.handle` is a handle to any service whose type implements `I`. A call of
a requirement of `I` through it is a send of the service's message of that name.

```maxon
typealias Count = int(0 to 1000000)

interface Tally
	function add(mutates self, by Count)
	function total() returns Count
end 'Tally'

service Counter implements Tally has stopPolicy Drain
	var n as Count

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function add(mutates self, by Count)
		self.n = try self.n + by otherwise self.n
	end 'add'

	export function total() returns Count
		return self.n
	end 'total'
end 'Counter'

function report(t Tally.handle) returns Count
	try t.add(5) otherwise ignore
	return try await t.total() otherwise 0
end 'report'

function main() returns ExitCode
	let counter = spawn Counter.create()
	print("total={report(counter)}\n")
	counter.stop()
	return 0
end 'main'
```

```stdout
total=5
```

- A `T.handle` becomes an `I.handle` wherever one is expected, or by `h as I.handle`; an owner lends one. An
  interface handle becomes no other handle (**E3005**).
- Each requirement must be declared by the service as an `export` message (**E3136**), whose parameters, reply and
  errors are the requirement's (**E3177**). A message with a reply that names a policy other than `Keep` becomes no
  interface handle, since its send may be refused: it is sent through the type's own handle.
- A reply that a `Discard` stop may drop needs a requirement whose error has a case `serviceStopped`, as
  the library's `ReplyStopped` has.

  ```maxon
  interface Lookup
  	function find(key String) returns String throws ReplyStopped
  end 'Lookup'
  ```
- `requestStop()`, `stopped()`, `isStopRequested()`, `notifyStopped(m)` and `clone()` work through an interface handle;
  `requestStop()` gives the service behind it the end its own declaration says.
- A requirement that takes a value that cannot be dropped has an error of its own, `Taker.take.sendError` (an interface
  that extends `Taker` names the same one): a send through `Taker.handle` fails with it, its case `serviceStopped`
  holding the arguments, whichever service is behind the handle. A requirement that takes its value through an associated
  type or `Self` has none, so a message that takes a value that cannot be dropped through such a binding is sent through
  the service's own handle (**E3177**).

### Holders Never Wait

A message or a factory holds its service until it returns, so it may not wait on another party: were it to wait for a
reply, two services could each wait for the other for ever. A message or a factory that may wait is **E3221**:

```text
error E3221: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'askPeer', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

The message names the function that waits where the holder only calls it. These wait on another party: an `await` of a
message's reply, `h.stopped()`, `Scheduler.quiesce()`, the spawn of a factory that
throws, a call through a function value or an interface whose target the check cannot see, and a call of a function
that does any of these, whether the program writes the call or a form of the language makes it: a `for` calls the
iterated value's `createIterator`, `current` and `advance`, an interpolation `"{x}"` calls `x.toString()`, a comparison
(`==`, `!=`, `<`, ...) calls `equals` or `compare`, and `Type from value` calls the type's init. An `await` of a coroutine the message started itself is allowed when the coroutine waits on
no other party. `awaitAny` is judged by its promises' origins, as `await` is: over the replies of messages it sends or
the coroutines it started that wait on another party it is refused, and over coroutines it started itself that wait on
no other party it is allowed. A closure written as the argument of a call (`sortBy`, `map`, `filter`) is checked as the caller's
code, so a message may call those, and so is a function that a message gives a C function [for one call](#for-one-call). One that
a foreign value [keeps](#kept-functions) is held to a message's rules where it is kept, whoever keeps it. An interface declared `interface Route requires service` holds its implementers'
methods to a message's rules, so a message may call through it. Sleeping and file, socket and process I/O hold the
service for as long as they take. `main`, a test body and the coroutines they start hold no service and may wait.

A wait for a file's lock (`FileLock.acquire`) is no E3221, though another service may hold the lock: no check knows
which file a path names, so a report as the program runs covers it. Two services that take the locks of two files in
turn can each come to wait for the other's; once nothing in the program can run, it ends with the
[report of a deadlock](#exit-codes), which names the files. The report needs a file system that gives each file an
identity of its own, as the usual ones of a local disk do; on a network share, for one, the program hangs instead
(the standard library reference's `FileLock` lists them).

Code that is stored runs where it is read: the default of a parameter or of a field that is left out, the value of a
constant, and the raw value of a case that is a record or a function. A message or a factory that runs one whose code waits
is **E3221** as if it had written the code, and a method held to these rules by its interface is **E3210**:
`Kinds.one.rawValue` where the record's field default awaits a reply is refused. Read it outside the message and pass the
message what it holds.

**The continuation pattern.** A message that needs another service's answer sends the request with what the answer
needs, its own handle (`self.handle`) or a `Reply`, and returns; the answer arrives as a message of its own.

### Deferred Replies — `Reply`

`let pending = reply.later()`, the whole initializer of a `let` at the top level of a message's body, takes the
message's reply as a `Reply with T`. The message returns with no value, and the sender's `await` stays pending until
some message calls `pending.answer(value)`, which consumes the `Reply` and never waits:

```maxon
typealias Tally = int(0 to 1000000)

typealias TallyReply = Reply with Tally

service Clerk has stopPolicy Drain
	var served as Tally

	static function create() returns Self
		return Self{served: 0}
	end 'create'

	export function look(mutates self, consumes waiting TallyReply)
		self.served = try self.served + 1 otherwise self.served
		waiting.answer(try self.served * 21 otherwise 0)
	end 'look'
end 'Clerk'

service Desk has stopPolicy Drain
	let clerk as Clerk.handle

	static function create(consumes clerk Clerk.handle) returns Self
		return Self{clerk: clerk}
	end 'create'

	export function ask() returns Tally throws ReplyStopped
		let pending = reply.later()
		try self.clerk.look(pending) otherwise ignore
		return
	end 'ask'
end 'Desk'

function main() returns ExitCode
	let clerk = spawn Clerk.create()
	let desk = spawn Desk.create(clerk.handle)
	let total = try await desk.ask() otherwise 0
	print("{total}\n")
	desk.stop()
	clerk.stop()
	return 0
end 'main'
```

```stdout
21
```

Neither message waits: `Desk.ask` returns as soon as it has sent, and the answer reaches `main` from the
`Clerk`.

- A `Reply` is never copied and moves like any owned value, so it is answered at most once. It may be kept in a
  service's state, a container or a message argument.
- A message that defers declares `throws ReplyStopped`. A `Reply` dropped unanswered, alone or with what holds it,
  fails the sender's `await` with `ReplyStopped.serviceStopped`.
- `reply.later()` anywhere else (inside an `if`, a loop or a closure, twice in one message, in a message that does not
  reply, in a `type`) is **E3222**.
- A parameter, a local, a field, a constant or a type named `reply` takes the name: `reply.later()` then calls its
  `later` and defers nothing.

### Frozen Values — `freeze`, `share` and `thaw`

A frozen value is an immutable value that any number of threads hold at once:

| Written | Means |
|---|---|
| `freeze(x)` | consumes `x` and gives a `frozen with T` |
| `share(f)` | another owner of the frozen value `f` |
| `thaw(f)` | an owned, mutable deep copy of what `f` holds |

```maxon
typealias Count = int(0 to i64.max)

typealias Counts = Array with Count

service Reader has stopPolicy Drain
	static function create() returns Self
		return Self{}
	end 'create'

	export function size(rows frozen with Counts) returns Count
		return rows.count()
	end 'size'
end 'Reader'

function main() returns ExitCode
	var primes = Counts.create(0)
	primes.push(2)
	primes.push(3)
	let shared = freeze(primes)
	let reader = spawn Reader.create()
	let n = try await reader.size(share(shared)) otherwise 0
	var mine = thaw(shared)
	mine.push(5)
	print("{n} shared, {mine.count()} in my copy\n")
	reader.stop()
	return 0
end 'main'
```

```stdout
2 shared, 3 in my copy
```

- Reading a field, calling a method that reads its receiver, matching, interpolating and passing the frozen value to a
  `let` parameter of the type it holds all see the contents. A write through it, a `mutates` argument, or a method
  that takes `mutates self` or `consumes self` is **E3197**, whose fix calls it on `thaw(...)`; taking a part out of it
  is **E3901**. Its elements lie inside it too: a `for mutates` over it is **E3197** at the collection, and so is a
  change through the variable of any loop over it, or of a loop over one of its elements, and a change of what a method
  such as `get` lends from it. A match binding marked `mutates` over its contents is **E3197** too.
- `frozen with T` and `T` are different types: one where the other is wanted is **E3005**, whose fix writes
  `freeze(...)` or `thaw(...)`.
- `freeze` of a plain value, which is copied freely, is **E3910**. What a frozen value holds must cross between
  threads (**E3171**). `clone()` of a frozen value is a `share`, never a new value.
- A frozen value has one count, however many objects it holds, and nothing can be added to it, so frozen values never
  form a cycle. A string literal and a constant are immortal and uncounted.

### Shared State Without Locks

State that threads share lives in a service, and changing it is a message:

- States that share an invariant are one service, whose message changes them together: a `Bank` that owns its
  accounts, with `transfer` a message.
- A program creates its services and passes their handles, explicitly, to whatever needs them.
- A setting that changes lives in one service. A reader that needs it on a hot path keeps its own copy, refreshed by a
  message (the `Latest` policy fits).
- Data that many threads only read is a frozen value.

### I/O and Waiting

Operations that wait **park** their green thread instead of blocking an OS thread: `sleep`, `await`, socket operations
(`TcpClient.connect`, `send`, `readSome`, `TcpListener.accept`) and waiting on a child process. A parked green thread
holds no processor, so a server waiting in `accept()` costs nothing while idle. File and directory operations run as
blocking calls, during which the runtime hands the processor to another OS thread; they are started with `async` like
any other function (`try await` for the throwing ones such as `File.readText`). A service is told of a timer, a
socket's readiness or a process's end by a posted message (`Timer.notifyAfter`, `self.handle.post(...)`), so an idle
service holds no green thread. The [standard library reference](STDLIB_REFERENCE.md) documents the file, network and
process APIs. A call of a [foreign function](#foreign-libraries) blocks in the same way.

A failed operation reports the reason its own call into the operating system gave, even when its green thread ran on
another OS thread between that call and the report.

### The Scheduler

- **Green threads.** Every green thread has a stack of its own, which starts small, grows as its calls need and is given
  back when the green thread ends ([Stacks](#stacks)). A recursion that passes the most stops the program with
  `panic: stack overflow`.
- **Services.** An idle service holds its state and a few words, and no green thread or stack: each message takes a
  green thread from its processor's pool only while it runs.
- **Parallelism.** By default the scheduler runs one processor for each processor available to the process (its
  affinity mask, and on Linux its control group's CPU quota). `MAXON_MAX_PROCS=N` sets the count exactly.
  `MAXON_AFFINITY=I`, a testing aid on Windows and Linux, runs the whole process on logical processor `I` alone.
  `Scheduler.processorCount()` answers the resolved count, a `WorkerCount`. Services and parallel loops use the
  processors at once; a program's coroutines stay on the green thread that started them.
- **Preemption.** A green thread that has run for 10 to 20 ms is stopped and moved behind the other runnable work, so a
  CPU-bound loop cannot starve the rest of the program. It can be stopped at any instruction of user and library code,
  and never inside the runtime's: a green thread asked while it runs a call into the runtime stops as the call returns.
  So it keeps its processor no longer than those 10 to 20 ms and one such call, longer where the system is busy with other
  programs, and a long call (a comparison of megabytes of text)
  runs to its end. `MAXON_PREEMPT=off` disables preemption, and a blocking call still gives its processor back; `on`, or
  unset, is the default, and any other value makes the program exit at start-up with
  `fatal error: runtime abort 116 (schedulerPreemptSwitchUnreadable)` and code 2.
- **Coroutines of one green thread switch only where they wait**: at `await`, `sleep`, `Scheduler.yield()`, I/O, and a
  send that parks for backpressure.

The [CLI reference](CLI_REFERENCE.md) lists the environment variables a compiled program reads.

### Exit Codes

The scheduler ends a program for each of these with a `fatal error:` line on stderr and exit code 2, as every fatal ending of
the runtime does.

| Line on stderr | Cause |
|----------------|-------|
| `fatal error: all green threads are asleep - deadlock!`, then a blank line and a line for each green thread that waits, naming what it waits for (`main awaits a reply of Keeper.later`, `main waits for the lock of the file data.lock, which this program holds`) | deadlock: `main` has not returned, no thread can run, no timer is set, and a thread waits or a message is queued |
| `fatal error: runtime abort 116 (schedulerPreemptSwitchUnreadable)` | `MAXON_PREEMPT` holds a value other than `on` or `off` |
| `fatal error: runtime abort 123 (schedulerQuiesceWaiterTaken)` | a second green thread waits in `Scheduler.quiesce()` while one already does |

A program built with `--count-allocations` exits with 99 when `main` left a service's message or a green thread live,
as it does for a leak. A green thread that runs as `main` returns goes on until it finishes or parks first, and one in a blocking
call (a read of standard input, a file operation, a wait for a file's lock that another process holds) goes on from it, so such a
program ends only once the call has returned; a wait for a file's lock that the program itself holds is a park. While such a
call lasts, events and timers still wake the other green threads. A message still queued as
`main` returns never starts, and the program exits with 99, so a call that waits for such a message keeps the program from ending. Exit code 2 with `fatal error: <reason>` on stderr is a broken runtime invariant: a bug in the
compiler or its runtime, worth reporting with the program that produced it. Exit code 2 with
`fatal error: cannot open standard fds` is the start-up check described under [Entry Point](#entry-point). Exit code 2 with
`fatal error: runtime: out of memory` is the system refusing the runtime the address space or the memory it asked for, as Go's runtime
throws it, and a program asking for one block of more than 2^48 bytes (an array's room, a `ByteArray.create(n)`), which no
system gives, or on `wasm32-wasi` of more than its 4 GiB of memory, gets it at once, in `maxon-dev interp` as in an
executable. On Linux and
macOS, SIGQUIT ends a program that runs the scheduler with exit code 2, after the dump of its runtime's state on stderr,
unless the program watches `quit`; on Windows the event `Local\maxon-dump-<pid>` does (the [CLI reference](CLI_REFERENCE.md)
describes the dump).

### Targets

Green threads, `async`, `awaitAny`, parallel loops and services run on every native target (`x64-windows`, `x64-linux`, `arm64-linux`, `arm64-macos`). The `wasm32-wasi`
target is one thread with no scheduler: a `parallel` loop runs its iterations on that one thread, a program that starts a green thread, an `async` call, a `spawn` or a message send, or that uses a service or the scheduler's queries,
is refused at compile time with `E3104`, naming the runtime entry the construct lowers to, and `sleep` blocks the whole program. It reads and writes what WASI's component
interfaces give it (standard output and error, the arguments and the environment, the clocks and random numbers) and ends with its exit code.

On `x64-windows`, a program that switches between green threads needs Windows' hardware-enforced stack protection (user shadow
stacks) to be off for it. With the protection, the processor keeps a second copy of the return addresses of each thread of the
system and ends the program at a return that the copy does not hold, and a switch returns on the stack of another green thread.
Such a program, one that calls `sleep` or `async` or opens a foreign library among them, ends at its first switch with exit code
`0xC0000409` and no message of its own. The executable does not ask for the protection, so Windows turns it on only where a setting
or the program that starts it forces it: exempt the executable there. A program that never switches runs under it.

---

## Build System

A Maxon project is a directory of `.maxon` files marked by a **`<name>.maxproj`** project file at its
root. `maxon build` with no path builds a target the project file describes, and so does `maxon build <directory>` of the
directory that holds it; `maxon build <directory>` of a directory with no project file compiles every source file beneath it,
with the settings of the target of a project file above it that builds exactly that directory, as `maxon check` and
`maxon execute` of it do, and `maxon build <file>` compiles that file alone, with the settings of the target that builds
exactly that file. Inside a run of one of the project's targets, `build <file>` and `execute <file>` compile the file as
it is, look for no settings and say so in one line on standard error
([The settings of a file or a directory](CLI_REFERENCE.md#the-settings-of-a-file-or-a-directory)).

```text
myproject/
├── myproject.maxproj    # the project file: where the project begins, and how it is built
├── myproject.maxtasks   # the tasks `maxon run` offers, if it has any
├── main.maxon           # entry point
├── lib.maxon
├── lib.maxtest          # tests: compiled only by maxon test
└── utils/
    └── math.maxon       # subdirectories are included
```

A build compiles the `.maxon` files. Each other kind of file has its own reader:

- **`.maxproj`** — the project file; `maxon build` runs its targets.
- **`.maxtasks`** — the task file; `maxon run` runs its tasks.
- **`.maxtest`** — test files; [`maxon test`](#testing) compiles them with the project's `.maxon` sources.

By default a compile's directory walk skips **any directory containing a `.maxonignore` file**, with everything beneath
it. A `.maxonignore` excludes a directory the walk *discovers*; naming a path explicitly on the command
line — a file or a directory — compiles it whatever marker sits above it or on it. A file named
`project.maxon` or `tasks.maxon` is ordinary source. See
[Project Structure](CLI_REFERENCE.md#project-structure) for the full layout rules.

### Several Programs in One Source Root

An immediate child directory marked with `.maxonignore` can supply another program. For example,
`maxon build src --program=dev` includes `src/dev` and takes its entry point from that subtree alone.
A `main` in the shared sources is then an ordinary function. Nested markers still exclude their subtrees.

Modules in `dev` can use shared declarations under the usual visibility rules. Only modules inside
`dev` can name declarations from that subtree, even those marked `public`. Other programs can therefore
share the same source root while keeping their own declarations private to each program.

### A Project File Is a Program

A `.maxproj` file is ordinary Maxon with the whole standard library available. The compiler compiles it
for the host, runs the chosen target, and performs the build that target describes. A build can therefore
**compute** what it compiles — list a directory, choose sources by host, derive a version from git — as
well as spell it out.

**Its targets are its exported (or `public`) functions of no parameters returning `ExitCode`.** A
non-zero return or a crash fails the build before anything is compiled. Every build checks every
target when the project file compiles, before it runs: one that declares a parameter, a defaulted one
included, is **E3225**, one that does not return `ExitCode` is **E3002**, and one that throws is
**E3054**, whichever target is asked for. A helper function in the project file drops its `export`
(or `public`), which makes it no target. A function an inactive `#if` excludes is no target of the
build.

```maxon
// hello.maxproj
export function build() returns ExitCode
	Build.build("src")
	return 0
end 'build'
```

The default output is `.maxon/<name>` for the root program (`.maxon/hello` here) or `.maxon/<name>-<program>`
for a marked child. The project file supplies `<name>`. The compiler adds the target's extension (`.exe` on
Windows, none on Linux and macOS). Relative paths resolve against the project
file's directory.

`maxon build` with no path builds the project's only target. **A project with several targets** names
one on the command line, each `_` of the function's name written `-`:

```maxon
// tools.maxproj
export function app() returns ExitCode
	Build.build("app", output: "out/app", version: "1.2.3")
	return 0
end 'app'

export function gen_tool() returns ExitCode
	Build.build("tool", output: "out/tool", debugInfo: false)
	return 0
end 'gen_tool'
```

`maxon build` with no argument then lists `app` and `gen-tool` and compiles nothing; `maxon build app`
and `maxon build gen-tool` build one each. Every target is an entry point of the project file.

**One project per tree.** A `.maxproj` file inside another project's directory tree is **E2074**, reported
from either project; a directory holds one `.maxproj` file at most.

### Describing the Build

`Build` (in the standard library) writes the build description the compiler reads back. A target
describes **one** build; describing a second in the same run is an error.

| Call | Meaning |
|------|---------|
| `Build.build(source, output: "", debugInfo: true, version: "", defines:, rebuildWithOutput: false, inputs:, foreignLibraries:, program: "")` | compile one file or directory to one output |
| `Build.buildWithConfig(config)` | build one `BuildConfig`, which holds the same settings, its `sources` a list of that one file or directory |
| `Build.delegate(directory, target: "", inputs:)` | hand the whole description to another directory, built as `maxon build <directory>` builds it: a target of its `.maxproj` file, run there, or with none the directory as its own root |

- `program` selects a [marked child](#several-programs-in-one-source-root) of the source directory.
  For example, `Build.build("src", program: "dev")` adds `-dev` to the default output name before the extension.
  A delegation must leave `program` empty.
- `debugInfo` controls the debug-information sidecar written beside the executable.
- `version` stamps a dotted version into the executable's metadata.
- `defines` is a `StringArray` of `"name=value"` entries, each replacing the written default of a top-level
  `String` constant — the same as `maxon build --define`. This is how a project file passes a value it
  computed, such as a version derived from git, into the program.
- `rebuildWithOutput` runs the written program with the same command line once the build succeeds, as a
  compiler building itself does; see
  [Building again with the written program](CLI_REFERENCE.md#building-again-with-the-written-program).
- `target` names one of the delegated project's targets the way `maxon build` does; empty means its only
  one. A directory with no `.maxproj` file has no targets, so naming one there is refused.
- `inputs` lists files besides the sources whose contents the description depends on, such as a list that the target reads;
  the language server runs the project file again when one changes.
- `foreignLibraries` lists the [C libraries](#c-libraries-of-a-project) whose declarations the build writes.

**A build compiles one source root**, so the `sources` of a `BuildConfig` holds one path: a file, or the directory that holds
everything the program is made of. A list of more than one is refused, and so is an empty one
(`myprogram.maxproj named no sources to compile`), so a build always names what it compiles.

```maxon
export function build() returns ExitCode
	Build.buildWithConfig(BuildConfig.create(["src"], output: "out/myprogram"))
	return 0
end 'build'
```

### C Libraries of a Project

A project that calls a C library lists it in `foreignLibraries:`, and its build writes the library's
[foreign type](#foreign-libraries) from the C header. The file it writes is ordinary source that you commit, and every build
holds it to the header and the library.

```text
app/
├── app.maxproj
├── total.dll            # the library
├── vendor/
│   └── total.h          # its header: int total(int a, int b);
└── src/
    ├── main.maxon
    └── total/
        ├── sum.maxon    # your code, which calls the library
        └── total.maxon  # the declarations, written by the build
```

```maxon
// app.maxproj
export function app() returns ExitCode
	let total = ForeignLibrary.create("Total", header: "vendor/total.h", library: "total.dll", output: "src/total/total.maxon")
	Build.build("src", output: "app", foreignLibraries: [total])
	return 0
end 'app'
```

The first `maxon build` on x64 Windows says what it wrote, on standard error, and compiles it:

```text
wrote src/total/total.maxon: `Total`, 1 function of total.h for x64-windows
```

```maxon
// total.h as total.dll gives it on x64-windows, written by Maxon.

let totalLibrary = "total.dll"

foreign type Total has library totalLibrary
	// int total(int a, int b);
	foreign function total(a CInt, b CInt) returns CInt
end 'Total'
```

Nothing in the written file is `export` or `public`, so the code that calls the library stands in the same directory and
exports what the rest of the program uses.

**What a build does.** For each library of its target it reads the header and the library's file, unless nothing that the
last comparison rested on has changed. It writes what the declarations lack: the whole file where there is none, and
otherwise the functions that the header has gained, with what they use. **No line that is there is changed.** Before it
places the executable it compares the declarations with the header and the library, and where one is not what C has it fails,
naming it, and leaves the executable of the build before ([E3937](../maxon-bin/diag/codes.tsv#e3937)): correct the
declaration, or delete it and build again, which writes it from the header. Where the header's value is a pointer outside
-2147483648 to 65535, delete the declaration: no `ForeignPointer.constant` holds it, and C gives such an address. A file that
[several targets share](#one-file-for-several-targets) is not deleted, and where the header differs between two targets of an
entry that is for both, give each target an entry of its own. A constant or an enumerator of the written file that the header
does not have may be your own: where the file is of one target, every command that compares says on standard error that
its entry does not compare it, and goes on; a file that several targets share is
[refused for it](#one-file-for-several-targets). A new file or additions that the program does not compile
with are not written, but for a mark that is left to decide. A function that the library's file lacks fails
the build too, unless the library needs one that is not of the system's own and may have it, where it is a warning
([C libraries](CLI_REFERENCE.md#c-libraries)): a function of the system's C library is declared in a foreign type of its
own. Where the header does not settle a type, the file holds a mark such as `DecidePointer`, and the program does not
compile until you replace it with one of the choices written above it.
[`maxon safeffi generate`](CLI_REFERENCE.md#writing-foreign-declarations) describes what is written, what is left out and
the choices. A header's macro that casts a number to a pointer, as SQLite's `SQLITE_TRANSIENT` and Windows'
`INVALID_HANDLE_VALUE` do, is written as a `ForeignPointer.constant` of the address that the target's compiler computes, and
`build`, `run`, `test`, `check`, `lint` and `safeffi check` compare a `ForeignPointer` constant of the program's with it by
that number ([Pointer constants](CLI_REFERENCE.md#pointer-constants)). `maxon run`, `maxon test` and `maxon execute` of a directory treat the libraries of the build they compile as
`maxon build` does ([C libraries](CLI_REFERENCE.md#c-libraries)). `maxon check`, `maxon lint`, `maxon safeffi check` and the language server
say what the declarations of the root lack ([E3938](../maxon-bin/diag/codes.tsv#e3938)) or have otherwise than C, and
write nothing
([Checking without writing](CLI_REFERENCE.md#checking-without-writing)).

**What an entry says.** `ForeignLibrary.create` takes the name of the foreign type, the header, the library's file and the
file to write, and optionally `only:` (patterns of the C names of the functions to declare, which also keep the constants
of the headers that `header` includes to [those asked for](CLI_REFERENCE.md#what-only-asks-for)), `includes:` (directories of the
headers that the header includes), `macros:` (C macros to read it with), `target:` and `hints:` (what the header does not
say of a function, each a [`ForeignHint`](STDLIB_REFERENCE.md#foreignhint))
([`ForeignLibrary`](STDLIB_REFERENCE.md#foreignlibrary)).

- `header`, `library`, `output` and `includes` are read against the project file's directory, as is every relative path the
  project file itself opens. `header` is a path, and is not searched for in `includes`. None of them may rest on the working
  directory or the current drive, by the rules of the entry's target, or of the host's where it names none: for Windows
  `C:sqlite3.h` and `/sqlite3.h` are refused. A path that begins with a drive, as `C:/sdk`, is whole on every host.
- `output` is a `.maxon` file below the source root that the build compiles, in a directory that the build reads.
- **A target takes one entry for each output.** An entry with `target:` is for that target alone, and one without is for
  every target. Entries of different targets may name one `output:` under one name, which is then
  [one file for them all](#one-file-for-several-targets).
- **An entry compares one foreign type**, the one called `name` in `output`. Another foreign type of the program that names
  the entry's library is compared with no header, which `build`, `run`, `test`, `check` and `lint` say at the type: give it
  an entry of its own.
- **Entries whose files stand in one directory share its declarations**: what two headers both declare is written once. Where
  the headers differ on it, give each library a directory of its own.
- An entry whose header or library is not there fails the build ([E3939](../maxon-bin/diag/codes.tsv#e3939)). To build where
  they are absent, as on a machine without the library's SDK, leave the entry out of the list: the build then compiles the
  declarations as they are.

```maxon
// app.maxproj
export function app() returns ExitCode
	var libraries = ForeignLibraryArray.create(0)
	let header = try FilePath.from("vendor/total.h") otherwise panic("vendor/total.h is not a path")
	if File.exists(header) 'present'
		libraries.push(ForeignLibrary.create("Total", header: "vendor/total.h", library: "total.dll", output: "src/total/total.maxon"))
	end 'present'
	Build.build("src", output: "app", foreignLibraries: libraries)
	return 0
end 'app'
```

#### What a Function Writes

A header does not say which pointer parameters a C function writes its results to, or which of the statuses that it returns
mean that it succeeded. A [`ForeignHint`](STDLIB_REFERENCE.md#foreignhint) of the entry says it, and the build then writes
a method that returns those results, so that the program passes no `mutates` argument for them. For a header that declares
`int store_open(const char *path, store **out);`, `int store_close(store *s);` and
`void store_size(store *s, int *rows, int *columns);`, with the hints

```maxon
// app.maxproj
export function app() returns ExitCode
	let open = ForeignHint.create("store_open", outputs: ["out"], success: [0], endsWith: "store_close")
	let size = ForeignHint.create("store_size", outputs: ["rows", "columns"])
	let store = ForeignLibrary.create("Store", header: "vendor/store.h", library: "libstore.so", output: "src/store/store.maxon", hints: [open, size])
	Build.build("src", output: "app", foreignLibraries: [store])
	return 0
end 'app'
```

the build writes on x64 Linux:

```maxon
// store.h as libstore.so gives it on x64-linux, written by Maxon.

let storeLibrary = "libstore.so"

foreign pointer store

// StoreError is what a method of Store that a hint with success: writes throws.
union StoreError implements Error
	call(error ForeignError)
	status(code CInt64)
end 'StoreError'

foreign type Store has library storeLibrary
	// int store_open(const char *path, store **out);
	foreign function raw_store_open(path String, mutates out ForeignPointer) returns CInt has symbol "store_open"
	// int store_close(store *s);
	foreign function store_close(consumes s store) returns CInt

	// store_open as its hint has it: out where the status is 0; store_close ends it where the status is another.
	function store_open(mutates self, path String) returns store throws StoreError
		var out = ForeignPointer.none
		let status = try self.raw_store_open(path, out: out) otherwise (e) 'called'
			throw StoreError.call(e)
		end 'called'
		if status != 0 'failed'
			if out != ForeignPointer.none 'made'
				let made = try store.taking(out) otherwise (e) 'taken'
					throw StoreError.call(e)
				end 'taken'
				_ = try self.store_close(made) otherwise (e) 'ended'
					throw StoreError.call(e)
				end 'ended'
			end 'made'
			throw StoreError.status(status as CInt64)
		end 'failed'
		return try store.taking(out) otherwise (e) 'given'
			throw StoreError.call(e)
		end 'given'
	end 'store_open'
	// void store_size(store *s, int *rows, int *columns);
	foreign function raw_store_size(s store, mutates rows CInt, mutates columns CInt) has symbol "store_size"

	// store_size as its hint has it: rows and columns.
	function store_size(mutates self, s store) returns (CInt, CInt) throws ForeignError
		var rows = 0 as CInt
		var columns = 0 as CInt
		try self.raw_store_size(s, rows: rows, columns: columns)
		return (rows, columns)
	end 'store_size'
end 'Store'
```

The declaration of C's function is called `raw_<name>` and [`has symbol`](#declaring-a-foreign-type) `"<name>"`, and the
method takes C's name. The program calls `try lib.store_open("data")` and `let (rows, columns) = try lib.store_size(open)`.

- **An output** is a parameter of type `T *`, with `T` a number, an enum or `_Bool`, or a pointer to a pointer of a type
  that is a [foreign pointer](#foreign-pointers). The hint names it as the header does, or as the declaration writes it
  where that is another name (`self_` for a parameter `self`), or gives its position from 1. A hint of any other
  parameter is refused, saying that it does not take it yet.
- **The outputs come back in the order that `outputs:` lists them**, whatever their order in C. A changed order is a
  changed hint.
- **With no `success:`** the method returns C's result, where the function has one, and then the outputs, and throws a
  [`ForeignError`](#errors-of-a-call). A foreign pointer is returned as a [`ForeignPointer`](#foreignpointer).
- **With `success:`** the method returns the outputs, a foreign pointer as its own type, and throws `<Type>Error`: `call`
  with the `ForeignError` of a call that did not return, and `status` with a status that is not one of those listed. Where
  an output is a foreign pointer, `endsWith:` names the C function that ends it, and the method ends what C gave before it
  throws `status`. Where that function fails itself, its error is thrown, as `call`, in place of the status.
- **The error carries the status alone.** Where the method ends an output before it throws `status`,
  [`lastError()`](#the-last-error-of-c) is that of the `endsWith:` call. A program that wants C's last error takes the hint
  out and calls the `raw_<name>` declaration in a method of its own, which reads `lastError()` before it ends anything.
- **A range narrowed by hand** in the declarations is checked after C has run, and a call that fails there gives nothing
  that C wrote ([What C Writes](#what-c-writes)). So with `success:` the status is of a type that holds every value of its
  C type, and where a foreign pointer is ended, so is each number that C writes; a foreign pointer that C writes there is
  an output. A declaration that is otherwise is [E3937](../maxon-bin/diag/codes.tsv#e3937) at its line.
- **An output that C may leave null.** A method with `success:` throws `call` with `nullPointer` where the status means
  success and C set no pointer. Where null is an answer of the function, leave `success:` out: the method gives the
  `ForeignPointer`, which may be `ForeignPointer.none`, and a method of your own
  [takes it](#an-address-that-c-may-leave-null).
- **An input that C may take as null** is a `ForeignPointer` in the declaration that a hinted method calls, and in the
  method, since no method takes a `ForeignMaybeNull`: pass `ForeignPointer.none`. So is a result that may be null beside
  the outputs.
- **The method takes `mutates self`.** An argument that is lent from a field of the library value itself is refused (E3186):
  pass `.clone()` of it.
- **The method and the union are the build's.** Every `build`, `check`, `lint` and `safeffi check` holds them to the hint,
  with no header read: after a change of the hint or an edit of either, the error
  ([E3937](../maxon-bin/diag/codes.tsv#e3937)) is at the method, so delete it and build again. Comments and an `export` or
  `public` word are yours; an exported method that throws `<Type>Error` needs the union exported too. To write the body
  yourself, take the hint out: the method is then a member of your own, which nothing holds to anything.
- **What the build adds is seen as far as it has to be.** A union or a type that a build writes, and that an `export` or
  `public` declaration of the directory names where its users must see it, has that word too.

A function whose other parameters the header leaves open is declared with its [marks](CLI_REFERENCE.md#writing-foreign-declarations),
and its method is written by the build that follows the decision.

#### One File for Several Targets

A library's file is often called otherwise on each system, as `total.dll`, `libtotal.so` and `libtotal.dylib`. Give each
target an entry of its own, and name one `output:` in all of them, under one `name`:

```maxon
// app.maxproj
export function app() returns ExitCode
	let windows = ForeignLibrary.create("Total", header: "vendor/total.h", library: "total.dll", output: "src/total/total.maxon", target: "x64-windows")
	let linux = ForeignLibrary.create("Total", header: "vendor/total.h", library: "libtotal.so", output: "src/total/total.maxon", target: "x64-linux")
	let macos = ForeignLibrary.create("Total", header: "vendor/total.h", library: "libtotal.dylib", output: "src/total/total.maxon", target: "arm64-macos")
	Build.build("src", output: "app", foreignLibraries: [windows, linux, macos])
	return 0
end 'app'
```

For a header that declares `typedef long total_id;` and `total_id total(total_id a, int b);`, the first build, whichever of
the three targets it is for, writes:

```maxon
// total.h as total.dll gives it on x64-windows, written by Maxon.

#if os(Windows)
	let totalLibrary = "total.dll"
#elseif os(Linux)
	let totalLibrary = "libtotal.so"
#elseif os(macOS)
	let totalLibrary = "libtotal.dylib"
#endif

#if os(Windows)
	typealias total_id = int(i32.min to i32.max) implements CLong
#elseif os(Linux) or os(macOS)
	typealias total_id = int(i64.min to i64.max) implements CLong
#endif

foreign type Total has library totalLibrary
	// total_id total(total_id a, int b);
	foreign function total(a total_id, b CInt) returns total_id
end 'Total'
```

**The first writing** takes the header as the target at hand reads it, and the library of every entry that names the file,
so every library has to be there, or the build fails with [E3939](../maxon-bin/diag/codes.tsv#e3939) naming it. Three
things alone are written under `#if`: the library's name, by `os(...)`, and by `arch(...)` too where two targets of one
system need it; an alias over C's `long` or `unsigned long`, whose range is another on Windows; and a function that the
`only:` of some of the entries does not give. All else is written once, and the comment of a record gives no size.

**Each target keeps its own.** Once the file is there, a target needs only its own library. Its build reads its own header,
and compares and completes what holds for it in the file: it judges and changes nothing of another target's branch. A
function that the header has gained is added, under `#if` where the `only:` of another entry does not give it. A function or
a constant that the header has and the file declares only under a condition that does not hold for the target is not added
again: every command that compares says so, with the file and the condition to change.

**What the writer cannot know** is what another target's header says. A type that differs between targets otherwise than a
`long` does (as `wchar_t`, or `char` on arm64 Linux), a constant that does (as `sizeof(long)`, or a
[pointer constant](CLI_REFERENCE.md#pointer-constants) cast through a type of another width), and a function, a constant or
an enumerator that one header lacks are written as the writing target has them, and the build of the other target fails with
[E3937](../maxon-bin/diag/codes.tsv#e3937). Where the declaration would be written otherwise for that target, or that
target's header does not have it, one error gives the lines of the file to replace and the lines to paste there, which give
each target its own under `#if`. Paste them as they are. Each declaration that differs has an error of its own too: where
the paste settles its difference it says so, and nothing else is to be done about it, and where it does not, it says to
correct the declaration.

**A constant of your own** in such a file, which no header has, is refused the same way: move it to another file of the
directory. A constant under another target's `#if` is not judged, and the names that `has library` reads are no constants
of C.

**What was decided stays.** A function, or a function type, that the lines write again for a target takes in the place of
each mark the choice that the file has there, so a decision is made once for every target. A mark stands in the pasted line
only where the file has no choice for it, or where its choice does not fit that target's type. What a function's comment
offers instead of what is written (`consumes`, `ForeignMaybeNull with T`, `Array with T`, `ForeignPointer`) stays in the same way, as
does a `type` written in the place of a `foreign pointer`. A function that is written alike for the targets, once the types
it takes have their arms, is not written twice.

**A range narrowed by hand** over `CLong` or `CUlong` is kept where the target's C type holds it: in an arm that holds for
the target, or in a file whose library constant already names that target's library.

**A second target of one system**, such as `arm64-linux` listed beside `x64-linux`, may stand in an `os(...)` arm that holds
for both. Where it needs another declaration than the first, nothing can be pasted over that arm: one error names every
such declaration and gives each as the target is to have it, to put in an arm of its own, where `arch(...)` tells the two
apart.

**An entry with no `target:`** whose library the project file works out for the host writes and reads one file on every
host. Where the header has a `typedef` of its own over `long`, give each target an entry of its own.

**A target listed later**, for a file that was written without it, is told the same way, with the library's name and every
other line that it needs in one error. A file written for x64 Windows alone, with `linux` listed since:

```text
error E3937: src\total\total.maxon:1:1: src/total/total.maxon, which the C library `Total` of app.maxproj writes for several targets, does not hold for x64-linux: replace lines 3 to 5 of it with these, which give each target its own under `#if`:
#if os(Windows)
	let totalLibrary = "total.dll"
#elseif os(Linux)
	let totalLibrary = "libtotal.so"
#endif

#if os(Windows)
	typealias total_id = int(i32.min to i32.max) implements CLong
#elseif os(Linux)
	typealias total_id = int(i64.min to i64.max) implements CLong
#endif
```

`maxon check` and `maxon safeffi check` with `--target=x64-linux` give the same lines and write nothing, as do `lint` and the
language server for the targets that they check.

**`maxon lint` and `maxon fix`** judge a program with such a file for the targets that have an entry for it, since no other
can compile it, and say in a `note:` line which targets they leave out.

### The Command Line Wins

Flags typed on the command line outrank the described build: `--output=` replaces the output path,
`--target` chooses the target (the project file itself always runs on the host), a `--define` is applied
after the described build's defines, and debug information is written only if both the described build
and the command line allow it.

The [CLI reference](CLI_REFERENCE.md) documents `maxon build` and its flags.

### Tasks

A directory may also hold a **`<name>.maxtasks`** file, and `maxon run <task>` runs one of its exported
no-parameter `ExitCode` functions with the caller's own streams and exit code. The task is named the way
a target is, each `_` written `-`, and `maxon run` alone lists them. It is the same language and the
same standard library as a project file, and the two files divide one job in two:

```maxon
// workspace.maxtasks
export function build() returns ExitCode
	Build.delegate("compiler")
	return 0
end 'build'

export function check_format() returns ExitCode
	return 0
end 'check_format'
```

**A `.maxtasks` file marks nothing**, so it can sit in any directory: what says where a project begins is
a `.maxproj` file. A task may describe a build, as `build` does above, and the compiler performs it once
the task exits 0. The default output is `.maxon/<name>` or `.maxon/<name>-<program>` for a marked child,
with `<name>` taken from the task file. Every task is an entry point, like a target.

---

## Ownership and Borrowing

Every value of a record, a union with a payload, a `String`, a collection or a type parameter has exactly **one owner**:
a local, a parameter that took it, a field or element of another value, or a service's state. Any other access is a
**borrow**, which cannot outlive the call, the match or the loop that made it. The compiler checks this once per
function, at compile time; a correct program pays nothing at run time, and ordinary values carry no reference count.

Scalars (integers, floats, `bool`, payload-free enums) own nothing: they are copied wherever they go and never move.

This model owes much to [Hylo](https://hylo-lang.org): its mutable value semantics, and its ways of passing a parameter,
which `let`, `inout` and `sink` are there and none, `mutates` and `consumes` here.

### Moves

Binding a place to another name (`let b = a`), assigning it, returning it, storing it in a field, an element or a
union payload, passing it to a `consumes` parameter and putting it in an interface value **move** it. Using the old
name afterwards is **E3102**; assigning the variable again gives it a value again. A fresh value (a call, a literal)
needs no move.

Two names never reach one record, so a write through one is never seen through another. In the sample below, a
read of `a.x` after `var b = a` is **E3102** (`use of moved value 'a'`).

### Copies: `clone()`

`x.clone()` is a deep copy that every `Copyable` type has: a new box for each record inside `x`, and each union
held in a box ([Representation](#representation)), and a new buffer for each string, so the copy has an owner of its own and changes alone. No type declares a method named
`clone`. A value whose type is not `Copyable` has no `clone()` (**E3918**).

```maxon
typealias Coord = int(i64.min to i64.max)

type Point
	export var x as Coord
	export var y as Coord

	static function create(x Coord, y Coord) returns Point
		return Point{x: x, y: y}
	end 'create'
end 'Point'

function main() returns ExitCode
	let a = Point.create(1, y: 2)
	var b = a // a moves into b
	b.x = 99
	var c = b.clone() // an independent copy
	c.x = 5
	print("{b.x} {c.x}\n") // 99 5
	return 0
end 'main'
```

A call that stores its argument takes it: `Array.append(other)` moves `other`'s elements in, and `Map.insert`,
`Map.upsert` and `Set.insert` consume the key and the value. A caller that still needs the argument passes
`x.clone()`.

### Parameter Conventions

A parameter states how it takes its argument; the marker comes before the name. The caller writes no marker.

| Convention | The callee | The argument |
|------------|------------|--------------|
| none (`let`) | borrows it read-only | any value or place; it stays the caller's |
| `mutates` | borrows it to change it; the caller sees the change | a mutable place: a `var`, a `mutates` parameter, or a field of `mutates self` through `var` fields |
| `consumes` | owns it, read-only like a `let` local (move it into a `var` to change it) | moves in |

A method's receiver is `self` (read-only), `mutates self`, `consumes self` or `destructs self` (see
[Destructors](#destructors)), written as the first parameter. `var x as T` declares a variable with no value; reading it
before every path has assigned it is **E3902**.

**A function returns what it makes**, and a `mutates` parameter is for a value that the caller already has. A function
that makes several values returns a [tuple](#tuples) of them ([Memory Semantics](#memory-semantics) says what one costs),
one that can find nothing or can fail [throws](#throwing-functions), and a question of whether something is there is a
`bool` predicate. Where a call fails, a `mutates` argument has what the function last gave it.

```maxon
typealias Port = int(0 to 65535)

typealias Attempts = int(0 to 100)

enum OpenError implements Error
	refused
end 'OpenError'

function open(port Port, mutates attempts Attempts) returns (String, Port) throws OpenError
	attempts = try attempts + 1 otherwise panic("too many attempts")
	if port == 0 then throw OpenError.refused
	return ("port {port}", port)
end 'open'

function main() returns ExitCode
	var attempts = 0 as Attempts
	let (name, port) = try open(80, attempts: attempts) otherwise return 1
	print("{name}, {port}, {attempts}\n") // port 80, 80, 1
	let refused = try open(0, attempts: attempts) otherwise ("closed", 0)
	print("{refused.0}, {attempts}\n") // closed, 2
	return 0
end 'main'
```

```maxon
typealias Total = int(0 to 1000000)

typealias TotalArray = Array with Total

function sum(values TotalArray) returns Total
	var total = 0 as Total
	for v in values 'v'
		total = try total + v otherwise total
	end 'v'
	return total
end 'sum'

function addOne(mutates values TotalArray)
	values.push(1)
end 'addOne'

function keep(consumes values TotalArray) returns TotalArray
	return values
end 'keep'

function start() returns TotalArray
	return TotalArray.create(0)
end 'start'

function main() returns ExitCode
	var xs = start()
	addOne(xs)
	addOne(xs)
	print("{sum(xs)}\n") // 2
	let kept = keep(xs) // xs moves into keep
	print("{kept.count()}\n") // 2
	return 0
end 'main'
```

A parameter's convention is part of a function type: `function(mutates T)` and `function(T)` are different types.

### `let` Is a Read-Only Place

A `let` local, a `let` field, a `let` parameter and a match binding with no `mutates` are never changed through: a
store into a field of one, a `mutates self` method on it or passing it to a `mutates` parameter is **E2013**. Declare the
local `var` to change it, and mark the binding `mutates` ([Changing a Payload in Place](#changing-a-payload-in-place)). A
temporary is not changed either: `make().grow()` with a `mutates self` `grow` is **E2013**; bind the temporary to a `var`
first. `self` is never replaced, but a field of a mutable `self` may be. A `let` field, and every place inside it, is
read-only in a place that a method lends as well ([Returning a Borrowed Place](#returning-a-borrowed-place)).

### Borrows Are Second-Class

A borrow is a parameter, a match binding, a call argument, a borrowed result and a `let` bound to one. It is never
stored or returned as an owner: moving a borrow into a binding, a field, a `consumes` argument or the result is
**E3900**. A part of a collection's element, of a frozen value or of a temporary is not moved out either (**E3901**).
`clone()` is the fix for both: `let owned = first`, where `first` is a `let` bound to `try points.get(0) otherwise
panic("empty")`, is **E3900** (`'first' is borrowed, not owned … use 'first.clone()'`). There are no projection bindings such as `mutates r = a.f`.

**A read of an element lends it.** `get`, `first` and `last` of an array, a `Map`'s `get` and a cursor's `peek` lend
the element where it is; the collection still owns it, so the read neither copies nor moves it. A value that owns
nothing (a number, a `bool`, a payload-free enum) is read as a value. The lend has the caller's access to the
collection: through a `var` or a `mutates` collection the element may be changed in place, through a `let`, a `let`
field included, it is only read. An element leaves a collection only through a door that removes it: `pop`,
`remove(at)`, `swapRemove(at)` or `drain()`.

### A Lend Ends at Its Last Use

A `let` or `var` bound to a borrowed result (an element read, a `trim()` view, a method that `returns borrowed`) holds
what it was lent from until its last use on every path. The lender may change after that. A change before a later read
is **E3186** at the change, naming the line of the read:

```maxon
typealias Counts = Array with Count

function report(mutates counts Counts)
	let first = try counts.get(0) otherwise panic("empty")
	print("{first}\n")
	counts.push(2) // first is no longer used, so counts may change
	print("{counts.count()}\n")
end 'report'
```

Moving the `push` above the `print` of `first` is **E3186** (`'counts' is lent to 'first', which is still used at
line …`); copy what `first` is bound to with `.clone()`, or change `counts` after the last use. A `for` over a
collection, a match binding, a closure and a value that holds a borrow hold what they borrow for their whole scope.
A lend made from a temporary, such as `name().trim()`, cannot outlive its statement (**E3927**); a string literal is
no temporary.

A loop changes what it walks where the calls it makes would, and what was lent before the change is not read after it
(**E3186**), in the first statement of the body as in the next pass, after the loop and in the handler of a failure:

- a `for` over a type with the iteration protocol calls `createIterator()` once before the loop, `current()` ahead of
  each body, and `advance()` past each body and at each `continue`. Each that `mutates self` is a change there, so what
  the cursor lent may be read in the first pass where only `advance` changes it, and in any pass that lends it anew;
- a `for` over `drain()` takes an element out of the array ahead of each body;
- `for mutates` and `parallel` change an element where the body changes the variable. The iterations of a parallel loop
  run beside one another, so a change that one makes counts for every other.

A value moved out of a place takes effect the same way: the arms of a `match consumes` do not read what its subject
lent. What a value moved into an argument lent is read until the call takes the value, or until a way out of a failure
drops it (see [Values in Flight](#values-in-flight)). A literal, a record, a tuple, a union case, a list or a map, takes its
parts as a call takes its arguments: what a value moved into one part lent is read by the later parts, and not once the
literal is made.

### Returning a Borrowed Place

`returns borrowed T` gives the caller a place inside what it lent the function, rather than a value the caller owns.
Every `return` names a place rooted in a `let` or `mutates` parameter or in `self`: a field or an element at any
depth, or the result of another such call. A place in a value that the function owns, one made in it or a `consumes`
parameter itself, is **E3926**, and so is a place in a local but where the local stands for a place the caller lent
(below). A place in a `lazy` parameter is **E3986**. A method written with a read-only receiver can lend a place
to be changed only on a record. An `extension Array` method that returns what `self.get(at)` lends needs `mutates self`
to let its caller change the element. For a record method with a read-only receiver, the caller must be able to
change the receiver and no `return` of the method may reach its place through a `let` field. It
lends a `String` field so as it lends any other, in a generic type and in one that is not: `change(h.name())` changes the
field that `name()` returns. A frozen value in a `var` field is such a place too: it is replaced whole through a lend, and
what lies inside it is never changed. A `mutates self` method whose every `return` lies in `self` lends a place to be changed. A place in any other parameter is
lent only to be read, whatever the parameter's convention, so what lends a place to be changed is a method of the type that
holds the place. A tuple literal over places of `self`, a cast of a function in `self` and a `try` that gives a value in
`self` on a failure give what is only read, so a method that lends a place to be changed returns none of them (**E3926**).

`mutates self` says that the call changes the receiver, not that it lends from it. A `mutates self` method that returns, on
any `return`, a place in another parameter, or a string literal or a scalar's value, which lies in no place, lends what it
returns only to be read, on every `return`: a change through it is **E2013**. So does one that returns what the compiler
cannot follow to `self`, such as a place that a caught error borrows. Its result borrows what its `return`s lie in,
so one that returns only places in a parameter may be called again while what it gave is used, and a change of the
argument meanwhile is **E3186**; one that returns a place in `self` too borrows both. A method whose every `return` lies in
`self` may not return what such a method lends (**E3926**): return the place without that call, or write the method as a
function that takes the value as a `mutates` parameter, which lends only to be read.

```maxon
typealias Names = Array with String

typealias Turn = int(0 to 1000)

type Picker
	var turn as Turn

	static function create() returns Self
		return Self{turn: 0}
	end 'create'

	function next(mutates self, names Names) returns borrowed String throws ArrayError
		let at = try self.turn as Count mod names.count() otherwise 0
		self.turn = try self.turn + 1 otherwise 0
		return try names.get(at)
	end 'next'
end 'Picker'

function main() returns ExitCode
	let names = ["ann", "bob"] as Names
	var picker = Picker.create()
	let first = try picker.next(names) otherwise panic("empty")
	let second = try picker.next(names) otherwise panic("empty") // changes picker while first is used
	print("{first} {second}\n") // ann bob
	return 0
end 'main'
```

A call through an interface or a type parameter is held to the requirement's signature alone, so a requirement that takes
`mutates self` and `returns borrowed` lends a place in `self` to be changed. A method that lends only to be read does not
meet it: **E3016** at the conformance.

Where the function lends no place to be changed, it may also return two kinds of value that lie in no place the caller
lent:

- an `ArrayView` that borrows only what the caller lent: a view that the function makes of a parameter, one that a
  local holds, and one that a `consumes` or `destructs` parameter is, or that a record or tuple so taken holds. The
  caller holds what the view borrows while it uses the result;
- a scalar (a number, a `bool` or an enum case), which borrows nothing, so it may be made in the function or held in any
  local, and is given as its value.

A method that lends a place in `self` to be changed lends that place itself, a view or a scalar among them.

What an argument borrows is the caller's however the parameter takes it, and only the parameter's own place is the
function's. So of a `consumes` or `destructs` parameter a function that lends no place to be changed returns a view that
the parameter is or holds, and a place that such a view gives, but no place in the parameter itself: a `String` field of
a consumed record is **E3926**.

```maxon
typealias Names = Array with String

typealias Part = ArrayView with String

type Window
	export var part as Part

	static function create(part Part) returns Window
		return Window{part: part}
	end 'create'
end 'Window'

function partOf(consumes window Window) returns borrowed Part
	return window.part
end 'partOf'

function main() returns ExitCode
	let names = ["alpha", "beta"] as Names
	let all = try names.slice(0, endIndex: 2) otherwise panic("range")
	let part = partOf(Window.create(all)) // borrows names, and nothing of the window
	print("{part.count()}\n") // 2
	return 0
end 'main'
```

In generic code a value of a type parameter's type, `Self` or an associated type may own what it holds, so returning one
that was taken `consumes` or `destructs` as borrowed is **E3926**, also where a call gives it a view: declare
`returns T`, which gives the value with what it borrows. A generic function may return what a call lends from such a
value (`return self.taken()`), and each caller holds what its own argument borrows, which for a `String` is nothing.

A value that such a function returns as an interface is put in a box, which leaves with the result, and is judged as the
value put in it: a scalar may always be, and any other where a `return` of it would be accepted.

A conditional or a `match` that a `return` gives is a `return` of each of its branches, nested ones too, and each
branch is held to these rules by itself: it is converted to the result type by itself, so the branches need no common
type, what a `return` would refuse is refused at that branch, and a branch that panics or throws gives nothing.
Anywhere else, such as a `let`'s initializer or an argument, a conditional or a `match` moves the value of the branch it
takes. A `try` that gives a value on a failure makes a conditional or a `match` inside it one value, which is
**E3926**: write the conditional or the `match` outside the `try`, and give each branch that can fail a `try` of its
own.

```maxon
typealias Names = Array with String

function either(names Names, first bool) returns borrowed String
	return (try names.get(0) otherwise panic("empty")) if first else (try names.get(1) otherwise panic("short"))
end 'either'

function main() returns ExitCode
	let names = ["alpha", "beta"] as Names
	print("{either(names, first: false)}\n") // beta
	return 0
end 'main'
```

A local stands for a place the caller lent, and is returned where that place could be:

- a `let` bound to a borrowed result, for what lends it;
- a name that a `let` destructuring declares, for its item of what is taken apart, and a name that a `var` one
  declares for an item that is a view;
- the variable of a `for`, for an element of what the loop walks, where the element lies there;
- a `var` bound to a borrowed result, for its initializer and every value stored in it.

A cursor, a view, or a record that only borrows, such as one that holds a view, stands for what it borrows: a place it
gives may be returned though the cursor is a local, but not inside a result that holds the cursor itself, and not where
the place is a part of the cursor, such as a record in one of its fields that its `current()` lends: that place ends with
the cursor. What such a part borrows, as a view in it does, may be returned.

```maxon
typealias Names = Array with String

function longest(names Names) returns borrowed String
	var best = try names.get(0) otherwise panic("empty")
	for i in 1 upto names.count() 'each'
		if names.get(i).byteLength() > best.byteLength() then best = names.get(i)
	end 'each'
	return best
end 'longest'

function main() returns ExitCode
	let names = ["a", "three", "bc"] as Names
	print("{longest(names)}\n") // three
	return 0
end 'main'
```

Any other local is the function's own, and returning a place in it is **E3926**, whose message says what to write. So
is one in the variable of a `for mutates`, and one in any local of a method that lends a place to be changed, where a
copy would lose the change: return the call itself, or the element where it lies, by its index.

A function returns a tuple that a call lends, or an item of it (`return pair(b).0`), a view or an interface value among
them, where what it borrows was lent by the caller. Each item of a tuple written in a `return` is held to these rules. A
view among them that borrows from a local that owns what it holds, from the place of a `consumes` or `destructs`
parameter or from a value made here is **E3927**, and one that borrows from a `lazy` parameter is **E3986**.

A binding of a `match` that does not consume its subject owns nothing, it stands for a part of the subject. So it, a
field of it or an element of it is returned where a place of the subject could be, however deep the matches nest. A
binding of `match consumes` is the arm's own, and returning a place in it as borrowed is **E3926**. A `mutates self` method lends
through a binding only where the binding is written `mutates`, and lends what lies behind the payload, a field or an
element of it; the payload itself only where its type names no type parameter and is
[held in place](#values-and-records) (**E3926**).

```maxon
typealias Tags = Array with String

type Config
	export var host as String
	export var tags as Tags

	static function create(consumes host String) returns Config
		return Config{host: host, tags: Tags.create(0)}
	end 'create'
end 'Config'

union Slot
	filled(config Config)
	empty
end 'Slot'

type Server
	var slot as Slot

	static function create() returns Server
		return Server{slot: Slot.filled(Config.create("localhost"))}
	end 'create'

	function host() returns borrowed String
		match self.slot 'slot'
			filled(config) then return config.host
			empty then panic("no config")
		end 'slot'
	end 'host'

	function tags(mutates self) returns borrowed Tags
		match self.slot 'slot'
			filled(mutates config) then return config.tags
			empty then panic("no config")
		end 'slot'
	end 'tags'
end 'Server'

function main() returns ExitCode
	var server = Server.create()
	server.tags().push("eu") // changed where it lies in the union
	let count = server.tags().count()
	print("{server.host()} {count}\n") // localhost 1
	return 0
end 'main'
```

A `let` field is read-only wherever it is reached, and so is every place inside it: a field of it at any depth, an
element of an array it holds, a member of a tuple it holds, a union's payload. That holds for a path
the program writes and for a place a method lends. A lend gives its caller the access it would have to the place if it
named the place itself:

- A `mutates self` method that lends a place to be changed returns no place reached through a `let` field: **E3926**
  at the returned value. Declare the field `var`, or lend the place from a method with a read-only receiver, which
  lends it to be read.
- A `let` field selected from a place that a call lends is read-only, as the same selection from a variable is:
  **E2013** at the change (`h.first().letField = v`, `bump(h.first().letField)`), and **E3926** where a method that lends
  to be changed returns it.
- A method with a read-only receiver that returns a place reached through a `let` field on any `return` lends what it
  returns only to be read, on whatever receiver it is called: a change through it is **E2013**. So does a `mutates self`
  method that lends only to be read, which may return such a place.

The contents of a [frozen value](#frozen-values) selected from a lent place are frozen as well: a change of them, by a
`mutates` binding of a `match` too, is **E3197**, and a `mutates self` method that lends to be changed and returns them is **E3926**.

The caller's place borrows only what the function may return a place of, which the compiler reads from the function's
body: `s.trim(chars)` borrows `s` and not `chars`, so `chars` may be a temporary, or change while the result is used.
Where branches or the values stored in a `var` lie in different parameters, the result borrows each of those. Through an
interface or a type parameter, and where a `return` cannot be followed (a place in a view that a destructuring declares,
say), the result borrows every argument that could hold it. A function whose body starts to return a place in
another of its parameters can so make a caller of it fail to compile. Of an argument that a `consumes` or `destructs`
parameter takes, which ends with the call, the result borrows only what the argument itself borrows, as a view does. A
result that holds a borrow, such as an iterator, and that the function gives as a value, without `returns borrowed`, is
judged by the signature, and borrows every argument that could hold it, whatever the body does.

A tuple is lent as any other value is: one that lies in `self` is changed where it lies, whole or item by item, and so is
one that an instance of a generic type binds to its type parameter. A tuple that the `return` writes, as
`return (name, count)` does, lends its items to be read only: a change through it is **E2013**, and a `mutates self`
method that returns one of places in `self` alone is **E3926**.

```maxon
typealias Amount = int(0 to 100)

typealias Entry = (String, Amount)

type Ledger
	var last as Entry

	static function create() returns Self
		return Self{last: ("rent", 40)}
	end 'create'

	function entry() returns borrowed Entry
		return last
	end 'entry'
end 'Ledger'

function main() returns ExitCode
	var ledger = Ledger.create()
	ledger.entry().1 = 55 // changes 'last' where it lies
	let old = exchange(ledger.entry(), value: ("food", 12 as Amount))
	print("{old.0} {old.1}, {ledger.entry().0} {ledger.entry().1}\n") // rent 55, food 12
	return 0
end 'main'
```

A place is changed through a lend only as the declared result's type, the exactness a `mutates` argument has. A method
with a read-only receiver that returns a place of another type (an `int` field as a `float`, a range as another
typealias, a subtype as its parent) gives the converted value, to be read only (**E2013** to change it), and a
`mutates self` method that does is **E3926**; declare the result with the place's type.

A cast that converts nothing of a record, a tuple or a container is the place itself, under the type that the cast names, and
a method that returns one (`return row as Row`, `return names as Tags`) lends it as it lends the place. A cast of a number or
of a function, to its own type too, makes a value, so a change through the lend cannot leave the range of the place: it is lent
only to be read. A `mutates self` method that returns a cast of a number so lends only to be read, and one that returns a cast
of a function in `self` is **E3926**.

A method that returns what another such method lends is changed through where that one is, whatever order the two, their
types and their modules are declared in. A call that a method makes of itself, directly or through others, decides nothing:
its place is one that another `return` gives, so the method lends as its other `return`s do. Methods whose
every `return` calls one another lend no place, and what they give is only read.


```maxon
typealias Coord = int(i64.min to i64.max)

type Point
	export var x as Coord

	static function create(x Coord) returns Point
		return Point{x: x}
	end 'create'
end 'Point'

type Line
	export var start as Point
	export var finish as Point

	static function create(consumes start Point, consumes finish Point) returns Line
		return Line{start: start, finish: finish}
	end 'create'

	function first(mutates self) returns borrowed Point
		return self.start
	end 'first'

	function last() returns borrowed Point
		return self.finish
	end 'last'
end 'Line'

function main() returns ExitCode
	var line = Line.create(Point.create(1), finish: Point.create(2))
	line.first().x = 10 // assigned through the lent place
	let e = line.last() // a borrow: no copy
	print("{line.start.x} {e.x}\n") // 10 2
	return 0
end 'main'
```

A function value cannot have a borrowed result, so such a function is not passed as one: pass a closure that clones
the place.

### Changing Elements in a Loop: `for mutates`

`for x in xs` lends each element read-only, its fields included: changing `x` or a field of it in place is **E2013**,
whose message says the variable is a plain `for`'s and to write `for mutates`; assigning `x` itself is `'x' is a let and
cannot be reassigned`. `for mutates x in xs` lends each element to be changed in place, with no copy. A value assigned to
`x` is held to the element's type and converted to it as for a `var` of that type, here and in a `parallel` loop, so one that
does not fit is **E3005**. The array must be a
place the function may change (a `var`, a `mutates` parameter or a field of a mutable `self`); the marker on a range,
a view, a `String` or a temporary is **E3990**. The loop holds the array while its body runs, so a body that changes the
array itself is **E3186**.

```maxon
typealias Total = int(0 to 1000)

typealias Totals = Array with Total

function main() returns ExitCode
	var totals = Totals.create(0)
	totals.push(1)
	totals.push(2)
	for mutates t in totals 't'
		t = try t * 10 otherwise 0
	end 't'
	for t in totals 'u'
		print("{t}\n") // 10, then 20
	end 'u'
	return 0
end 'main'
```

### Exclusivity: No Two Names Reach One Place

A place is a local or parameter followed by fields and elements; two places overlap when one is a prefix of the other
(`a` and `a.f` overlap, `a.f` and `a.g` do not, two elements of one collection always do). The payloads of one case that
a `match` arm [binds `mutates`](#changing-a-payload-in-place) are places apart from each other. An argument passed
`mutates` or `consumes` must not overlap any other argument of the call, the receiver included (**E3186**).
A place that an argument, an operand or the target of an assignment still borrows is not changed while the rest of the
statement is evaluated (**E3186**), and the same holds for a part of a tuple, of a record literal or of a case's payload
while the parts after it are evaluated: `(first(items), grow(items))` is refused.

A method's `self` that a call holds by its value, as the receiver of a call that only reads it, as an argument or as a
part of a literal, may have its parts changed by what is computed after it, since the call reads them when it runs. Not
where the change may put another value in its place: the `self` of a [union held as one value](#changing-a-payload-in-place)
or of a `String`, which a method may replace, and of an `Array` or a `Table`, whose first growth gives an empty one a new
buffer. There a later argument that calls a `mutates self` method is **E3186**: `self.show(self.added(x))`. Bind its result
first, `let n = self.added(x)`, then `self.show(n)`. A call that changes `self`, as `self.push(self.grown(x))` does, holds
its place, and changes what the place holds once its arguments are computed.

```maxon error
typealias Counts = Array with Count

function main() returns ExitCode
	var xs = Counts.create(0)
	xs.append(xs) // E3186: 'xs' and 'xs' overlap, and 'xs' is passed mutates
	return 0
end 'main'
```

The fix is `xs.append(xs.clone())`. Operands are evaluated left to right, and an operand that only reads the place is
a value of its own before a later operand changes it, so `sum(s.byteLength(), b: put(s))` is accepted. A scalar read for
a `let` or `consumes` parameter is copied into the call first: `a.push(try a.get(0) otherwise 0)` is accepted for an
array of integers. So is all that a C function is lent, which may be a part of the foreign value that the call is made on
(see [What Crosses](#what-crosses)).

### Moving Fields Out and `match consumes`

A field of an owned value (a local, a `consumes` parameter, `consumes self`) can be moved out, at any depth. The local
is then partly moved: using it whole, or a field that overlaps the moved one, is **E3102**, while its other fields stay
usable. Assigning the field again makes the local whole again: after `let s = line.start`, `line.finish` is still
read, and `line.start = Point.create(3)` makes `line` whole. A part of a borrowed value is not moved out (**E3900**).

A plain `match` borrows its subject, so its payload bindings are borrows. An arm that moves a payload out (into a
`consumes` parameter or a destructor) needs `match consumes`, which takes the subject apart:

```maxon
typealias Size = int(0 to i64.max)

union Slot
	empty
	held(name String)
end 'Slot'

function keep(consumes name String) returns Size
	return name.byteLength()
end 'keep'

function take(consumes s Slot) returns Size
	match consumes s 's'
		empty then return 0
		held(name) then return keep(name)
	end 's'
end 'take'
```

With a plain `match s`, `keep(name)` is **E3900** (`'name' is borrowed, not owned`). While an arm runs, its subject is not
assigned, moved or passed `mutates` (**E3186**), and an arm that binds a payload `mutates` does not read it either
([Changing a Payload in Place](#changing-a-payload-in-place)).

### Closures and Coroutines

A closure moves a local it captures that owns its value (using the local afterwards is **E3102**) and borrows a
parameter, `self`, a match binding or a loop variable; a scalar is copied. A closure that borrows does not escape:
storing, returning or capturing it where it could outlive what it borrows is **E3925**. See [Closures](#closures).
An `async` call lends its coroutine what it passes until the promise is awaited, rather than sharing it (see
[Concurrency](#concurrency)). A value bound to its thread, a `MachinePin` and on Linux a `DebugPort`, is
captured by no closure and passed to no `async` call (**E3217**).

### Destructors

A type that declares a destructor, a method whose receiver is `destructs self`, cannot be dropped: each value of it is
ended by calling one of its destructors, which moves the receiver in and ends it when the body returns, or is moved on.
Ending a scope, overwriting it or discarding it without either is **E3919**. A type with destructors is taken apart
(a field moved out) only inside its own destructors (**E3922**), and is not put in an interface value, which would drop
it (**E3919**). A destructor is how a type makes sure that something is done, such as a commit or a close. The idea of a value that
must be ended by one of several methods comes from [Vale](https://vale.dev/vision/vision), which calls it
[Higher RAII](https://verdagon.dev/blog/higher-raii-uses-linear-types). A value with a destructor
that waits for a call is not dropped by a way out of a failure either (see [Values in Flight](#values-in-flight)).

```maxon
typealias Code = int(0 to 999)

type Txn
	var code as Code

	static function begin(code Code) returns Txn
		return Txn{code: code}
	end 'begin'

	function peek() returns Code
		return code
	end 'peek'

	function commit(destructs self)
		print("commit {code}\n")
	end 'commit'

	function rollback(destructs self)
		print("rollback {code}\n")
	end 'rollback'
end 'Txn'

function finish(consumes t Txn, ok bool)
	if ok 'ok'
		t.commit()
	end 'ok' else 'failed'
		t.rollback()
	end 'failed'
end 'finish'

function main() returns ExitCode
	let first = Txn.begin(1)
	print("peek {first.peek()}\n")
	first.commit()
	finish(Txn.begin(2), ok: false)
	return 0
end 'main'
```

```stdout
peek 1
commit 1
rollback 2
```

Leaving out `first.commit()` is **E3919** (`'first' still holds its
value at this 'return', which drops it, but 'Txn' cannot be dropped`). The library's open files, sockets and HTTP
exchanges are such types: a file is ended by its `close()`, which throws.

An array of such values is walked out with `for t in txns.drain()`, each pass ending its value. The array then holds
nothing and may be dropped, a variable or a field, until it is used again: a push, a read, an assignment, or a call that
is given it or the record it is in. The arrays in the fields of one record are walked out one after another, since a use
of one is no use of another. Once each of them holds nothing, walked out or moved out, the record may be assigned over, in a
variable or in a field of another. A record that has a destructor of its own still needs a call of one.

A temporary, a value that no variable or field holds, is dropped where what is written for it holds nothing to end,
whatever its type may hold: a union case with no payload, a case whose payloads hold nothing to end, a tuple or a record
literal whose every part does the same, and a conditional or a `match` that gives only such values. So `Transaction.idle` may
be lent to a parameter of type `Transaction` with cases `idle` and `active(txn Txn)`, or be its default. A call's result, a variable, and a branch that
gives a `Txn` are **E3919**. A union that has a destructor of its own is ended by it, whichever case it holds.

### Values in Flight

A value made for something that takes it, an argument or a part of a literal, is **in flight** until the taker runs. A
failure drops only what was computed inside its own `try`. In `take(Token.make(), n: try count() otherwise 0)` the token
is computed before the `try`, so it is still taken; in `try take(Token.make(), n: count()) otherwise ignore` it is
computed inside, so the failure drops it. What was computed before the `try` stays in flight while its handler runs, and
each way out of the handler drops what it leaves:

| Way out | What it drops |
| --- | --- |
| `throw`, or a failure that a `try` without `otherwise` passes on | what came into flight inside the `try` that catches it; everything in flight where it leaves the function |
| `return` | everything in flight but its own operand |
| `break`, `continue` | what came into flight since the loop or `match` they leave |
| `panic` | nothing: the process ends |

A handler block and its one-line form get one verdict.

- A way out that drops a value that cannot be dropped is **E3919**, so compute what can fail first, into a variable.
  `otherwise return 0` in place of the `0` above is refused.
- What a value moved into an argument or a part of a literal lent may be read by the later ones and in their handlers. Past
  the way out that drops the value, or the call or the literal that takes it, reading it is **E3186**, and an error thrown may
  not borrow from a value that is dropped before the error is handled (**E3927**). A literal that is itself an argument or a
  part waits for what takes it, with everything that moved into it.
- No other argument and no other part may hold what the value lent (**E3186**), since the two may part again: in
  `let (rows, at) = (table.rows, walk(first))`, where `first` is lent from `table.rows` and `walk` gives a cursor that borrows
  it, dropping `rows` would leave `at` reading freed memory.
- A value moved into a temporary that nothing takes, as in `(words, 5).1`, ends with the temporary, where the branch of a
  conditional, the arm of a `match`, the right operand of an `and` or an `or`, the condition or the statement that made it
  ends. What it lent is not read past that inside an argument or a part, and anywhere else not once the value has moved.
- A way out that drops a value while a coroutine still reads what it lent is **E3186**.

**A value in flight is alive while the handler waits or loops.** A program sees that where the value holds a promise or a
[`Reply`](#deferred-replies--reply). The coroutine goes on running, and is cancelled only when a way out drops the value,
as [any drop cancels it](#cancellation-and-dropped-promises): one that has started still runs to its end, and the way out
waits for it. The `Reply` fails its sender's `await` only then. A promise on its own cannot be dropped, so a way out that
leaves one in flight is **E3919**.

```maxon
typealias Count = int(0 to 1000)

enum Full implements Error
	full
end 'Full'

type Job
	export var steps as Promise with Count

	static function start() returns Self
		return Self{steps: async work()}
	end 'start'
end 'Job'

function work() returns Count
	print("working\n")
	return 1
end 'work'

function freeSlot() returns Count throws Full
	throw Full.full
end 'freeSlot'

function run(consumes job Job, slot Count)
	print("running in slot {slot}: {await job.steps}\n")
end 'run'

function main() returns ExitCode
	run(Job.start(), slot: try freeSlot() otherwise 'none'
		sleep(10) // the coroutine runs while the handler waits
		print("no slot\n")
		return 1 // drops the job, which cancels its promise
	end 'none')
	return 0
end 'main'
```

It prints `working`, then `no slot`, and exits with 1.

### `Copyable` and `Droppable`

`Copyable` and `Droppable` are built-in interfaces with no methods. They are structural: a type has them unless
something takes them away, and no declaration implements them.

- A type loses `Copyable` by `is noncopyable` after its name (`type Ticket is noncopyable`), or by a field or payload
  that lacks it. A promise, the owner of a service and the state of one are not `Copyable`.
- A type loses `Droppable` by declaring a destructor, or by a field or payload that lacks it.

A generic body is checked once, so it copies a value of its type parameter only under `where T implements Copyable`
(**E3918** otherwise) and lets one die only under `where T implements Droppable` (**E3919** otherwise). A method may
add the bound for itself, so one container serves both kinds of element:

```maxon
type Holder uses T
	var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'

	function copyItem() returns T where T implements Copyable
		return item.clone()
	end 'copyItem'
end 'Holder'

function pick(consumes a T, consumes b T, first bool) uses T returns T where T implements Droppable
	return a if first else b
end 'pick'

function main() returns ExitCode
	let h = Holder.create("kept")
	let copy = h.copyItem()
	let q = pick("one", b: "two", first: false)
	print("{copy} {q}\n") // kept two
	return 0
end 'main'
```

`pick` drops the argument it does not return, so without its bound both arms are **E3919**.

### Values That Hold a Borrow

A cursor, an iterator, a view of an array (`ArrayView with T`, an array's `slice`) and a view of a `String` (a slice,
`trim()`) borrow what they were made from and own nothing. So does every record, union, tuple or collection that holds
one. A view has fewer places to go: a view of an array is no union's payload and no type argument (**E3927**), and a
view of a `String` is no field, tuple element or payload (**E3900**, **E3901**); `.clone()` it to keep it there.
Such a value is bound to a local, which holds what it borrows for its scope, and passed to any parameter; it is
returned only where everything it borrows was lent by the caller. It does not borrow a temporary, is not captured by a
closure that escapes, put in an interface value or used as a type argument (**E3927**). A cursor is the buffer and an
index; nothing is counted. A union case with no payload holds no borrow, though another case of its union does.

A record, a tuple or a union that holds a borrow and owns storage as well, such as a view beside an array of its own, lends
itself too, since what is made from it may lie in either: the result does not outlive it (**E3927**), and it is not changed
while the result lives (**E3186**).

A variable, a field of it or `self` is not given a value that borrows that same variable, `self.shown = self.items.slice(..)`
among them (**E3927**): a later change of `items` would free what `shown` points into. A view may be given a part of itself,
`p.rest = p.rest.slice(..)`, which borrows what `rest` borrows and nothing of `p`.

An error that holds a borrow borrows what a result of the failing call that holds one would, whatever the function does
with its arguments, and a thrown one what its value borrows: the name a handler gives it holds those borrows while the
handler runs (**E3186** for a change of them there), an error that the handler names, whether it uses the name or not,
does not borrow a value declared inside the `try`, which has ended by then, nor the fallback of a `try` in a block
inside it, such as a handler's block or an arm of a `match consumes`, and an
error is passed on to the caller only where the caller lent everything it borrows (**E3927**). A handler that
names no error cannot read it, so there the error may borrow what the `try` declares, and the handler may change it.
A binding of a match, the variable of a `for` and a `let` bound to a borrowed result borrow what they stand for. Where
the loop makes a cursor that owns storage of its own, the element may lie in the cursor, so the variable ends with the loop,
and so does the place of an element that is a part of any cursor that the loop makes.

Calling a function value lends it, as calling a method lends the receiver: what the call gives, or writes into a
`mutates` argument, borrows the function value, whose closure may hold what it gives. So the result does not outlive the
function value (**E3927**), and the function value is not changed while the result lives (**E3186**). A function value
made in the statement, as in `make()()`, is a temporary. A named function, a constant function value, a closure that
captured nothing but copies of scalars and a `let` bound to one of these own nothing to point into, and lend nothing; one
in a field, an element or a `var` lends whatever it holds. A closure gives a variable it captured only what that variable
already borrows (**E3927**).

A value that no variable names still holds what it borrows while it is used. A `for` over a cursor that a call gives,
`for x in walkOf(items)`, holds `items` for the whole walk, so changing it in the body is **E3186**. A branch of a
conditional, an arm of a match, either side of a `try` that gives a value and the argument of a lazy parameter drop what
they make, so what they give borrows none of it (**E3927**). The same holds for the fallback of a `try` that lends a
place, while the place it lends on a success may lie in a temporary, which lasts the statement. A view of a constant of the executable's data borrows
nothing.

### Frozen Values

A frozen value is immutable and may have any number of owners on any number of threads. Its type is `frozen with T`,
a different type from `T`:

| Written | Means |
|---------|-------|
| `freeze(x)` | consumes `x` and gives a `frozen with T`; `T` must be `Droppable`, and must not be a plain value (**E3910**) |
| `share(f)` | another owner of the frozen value `f`; its count goes up by one |
| `thaw(f)` | an owned, mutable deep copy of the contents (`T` must be `Copyable`) |

The contents are lent, never given: reading a field, calling a method with a read-only receiver, reading an element,
matching, interpolating and passing the value to a `let` parameter of type `T` all see the contents. Assigning
through it, passing it `mutates` or `consumes`, or calling a `mutates self` or `consumes self` method is **E3197**,
whose message says to change a copy made by `thaw`. That holds where the frozen value is selected from a place that a
call lends, and a `mutates self` method lends nothing out of its contents (**E3926**). The same holds for its elements,
however they are reached: a `for mutates` over it, a change through a loop's variable, and a change of what `get`
lends from it are **E3197**. The value itself is replaced like any other, by its name or through a lend, where the field or
the variable that holds it is a `var`: its other owners keep the old one. A `T` where a `frozen with T` is wanted, or the reverse, is
**E3005**, as is a conditional or match that joins frozen and fresh data. `clone()` of a frozen value is a `share`, not
a new value.

```maxon
typealias Coord = int(i64.min to i64.max)

type Point
	export var x as Coord

	static function create(x Coord) returns Point
		return Point{x: x}
	end 'create'
end 'Point'

type Shelf
	export let origin as frozen with Point

	static function create(consumes origin frozen with Point) returns Shelf
		return Shelf{origin: origin}
	end 'create'
end 'Shelf'

function show(p Point)
	print("{p.x}\n")
end 'show'

function main() returns ExitCode
	let origin = freeze(Point.create(2))
	show(origin) // a let parameter reads the contents
	let shelf = Shelf.create(share(origin))
	var copy = thaw(origin)
	copy.x = 5
	print("{origin.x} {shelf.origin.x} {copy.x}\n") // 2 2 5
	return 0
end 'main'
```

A frozen value has one atomic count however many objects it holds, and nothing can be added to it after the `freeze`,
so no cycle of frozen values can be made. What it holds must be able to cross between threads (**E3171**). It keeps the
conformances of `T` for requirements that only read their receiver, so a `Map` takes frozen keys.

### Constant Data

A top-level `let` and a `static let` are constants: their initializer calls nothing but a literal factory (a static
`create`-style function whose body is one `return Self{...}`, where neither it nor its type is generic and it throws
nothing, `create` of an `Array` or a `FixedArray`, or a union
case), and anything else is **E3220**. The type such a call is made on is judged as the type, however it is written:
by its name, by a typealias or as `Owner.member` (`Catalog.Items.create(0)`). A constant that is a box known before
the program runs lies in the executable's read-only data; `let x = CONST` lends it, so the local owns nothing, and a `var`, a `consumes` argument or `.clone()`
takes a copy. String literals with nothing interpolated are likewise bytes of the executable and borrow nothing.

A constant lays out at most 16777216 bytes (2^24) in the executable: a top-level or `static let`, a case's raw value or a
field's default that would lay out more is **E3227**, so build such a value in a function that returns it. Headers,
elements, reserved room, text and every copy count: `Wholes.create(2097149, zeroed: true)`, whose elements take 8 bytes
each, is the longest array of them that a constant holds. The default of a generic type's field in whose value a type
parameter takes part, such as a list of `Maybe with T`, is judged at the type arguments of each constant and each other default that
takes it, and refused there, not where it is declared: one that none of them takes is not refused.

```maxon
let Greeting = "hello"

let Magic = b"MXN1"

function main() returns ExitCode
	let m = Magic
	var own = Magic.clone()
	own.push(0)
	print("{Greeting} {m.count()} {own.count()}\n") // hello 4 5
	return 0
end 'main'
```

An array or map literal bound by a local `let` is a fresh value like any other, not a shared image.

A constant of one number that a branch gives, `let x = 1 if limit > 5 else panic("x")`, is built where it is
read, as is every constant that names it: a branch that panics does so there.

### Shared Mutable State Lives in a Service

There is no module-level mutable state: a top-level `var` is a syntax error. State that more than one thread changes
is the state of a [service](#services--spawn), which owns it, lends it to no other code
([A Service's State](#a-services-state)) and changes it one message at a time; states that share
an invariant belong to one service, whose message changes them together. A message's argument moves to the service
and its reply moves back; a frozen value is shared. A reader that needs a setting on a hot path keeps its own copy and
takes changes by message. A `parallel` loop's iterations each change their own element (see
[Concurrency](#concurrency)).

### Tables

`Table with (K, T)` is a grow-only array whose elements are named by keys of a type of their own, and
`SideTable with (K, V)` holds one value for each key of a table. A key type is a typealias that implements the
built-in `TableKey` over `int(0 to i64.max)` (any other range is **E3005**), and `push` gives the keys.

```maxon
typealias Score = int(0 to 100)

typealias PlayerKey = int(0 to i64.max) implements TableKey

typealias Scores = Table with (PlayerKey, Score)

function main() returns ExitCode
	var home = Scores.create()
	var away = Scores.create()
	let ada = home.push(90)
	_ = away.push(70)
	_ = away.push(60)
	let cy = away.push(50)
	// print("{home.get(cy)}\n") // E3057: 'home.get(cy)' needs 'cy' to be a key of 'home'
	print("{home.get(ada)} {away.get(cy)}\n")
	let key = try home.check(cy) otherwise 'absent'
		print("home has no key {cy}\n")
		return 0
	end 'absent'
	print("{home.get(key)}\n")
	return 0
end 'main'
```

```stdout
90 50
home has no key 2
```

- **Which table a key belongs to.** A key type keeps the keys of one kind of table apart from another's, and two
  tables may take one key type. So the compiler proves at each `get` and `set` that the key is one of that table's.
  The call tests nothing at run time and needs no `try`; a key that the compiler cannot prove is **E3057**.
- **What is proven.** A key is known where the table's `push` gave it, where a `for` over its `keys()` walks it,
  after `try table.check(key)` whose failure leaves, in a function whose parameters hold one table of its type (a
  [precondition](#preconditions) that every call proves), and where it is read out of the table's owner.
- **The owner.** A record that takes no type parameter owns the table of its `Table` field, at most one table of each
  key type (**E3005**). Every key, key in a union payload and `KeyRange` of that
  type that the record holds is a key of its table, proven where it is stored and known where it is read.
- **Removal.** Nothing removes an element, so a key stays a key of its table while the table lives. Replacing the
  table whole ends its keys. Where entries come and go, use a [`SlotMap`](STDLIB_REFERENCE.md#slotmap), whose
  `remove` leaves every key of the entry stale.

[`Table`](STDLIB_REFERENCE.md#table) in the library reference has the methods, and
[which keys are known](STDLIB_REFERENCE.md#which-keys-are-known) in full.

### Ownership Errors

| Code | Meaning |
|------|---------|
| **E2013** | a change through a `let`, a read-only borrow, a temporary or a plain `for` variable |
| **E3005** | a frozen value where its contents are wanted, or the reverse |
| **E3102** | use of a moved value |
| **E3171** | a frozen value holds what cannot cross between threads |
| **E3186** | two arguments reach one place, a place is changed while it is lent, or a `match` subject is used in an arm that binds a payload `mutates` |
| **E3197** | a change or a consuming call through a frozen value |
| **E3900** | a borrowed value moved to where it would be owned |
| **E3901** | a part moved out of a value that stays in use (an element, a frozen value's contents, a temporary) |
| **E3902** | a variable read before it has a value |
| **E3910** | `freeze` of a plain value |
| **E3918** | a copy of a value that is not `Copyable` |
| **E3919** | a value that is not `Droppable` dropped instead of ended or moved on |
| **E3922** | a value with destructors taken apart outside them |
| **E3925** | a closure that holds a borrow escapes it |
| **E3926** | a `returns borrowed` function returns something that is not a place it was lent |
| **E3927** | a value that holds a borrow outlives what it borrows |
| **E3990** | `for mutates` over something it cannot lend to be changed |

## Memory Model

Maxon has no garbage collector and no manual `free`. A value is freed when its owner ends: a local at the end of its
scope, a field with its record, an element with its collection. Because each value has one owner, ordinary values need
no reference count. The values with a count of owners are frozen values, a service's record and the function values
that capture something, each stepped by one atomic add.

`let` means the name is never rebound **and** the value is never changed through it; `var` allows both (see
[`let` Is a Read-Only Place](#let-is-a-read-only-place)).

### Safety Guarantees

| Hazard | What Maxon does |
|--------|-----------------|
| Use after free, double free | One owner per value; a borrow cannot outlive what it borrows (**E3900**, **E3927**) |
| Use after move | Compile error (**E3102**) |
| Iterator invalidation | A loop or a lend holds its source; changing it meanwhile is **E3186** |
| Aliased writes, data races | No two names reach one place (**E3186**); mutable state shared by threads lives in a service |
| Out-of-range access | A compile error unless the range analysis proves the index inside, or a `try` handles the failure |
| Integer overflow, integer division by zero | A compile error unless proved impossible or handled with `try` (**E3057**); arithmetic never wraps |
| Raw memory | Reachable only from the library tier (**E3185**) |
| A crash or an `exit` in a C library | C runs in a worker process, and the call fails with `ForeignError` ([Foreign Libraries](#foreign-libraries)) |
| Forged values | No integer-to-enum or integer-to-union cast (**E3009**) |
| Null | There is none: every variable, field and element holds a value |
| Uninitialized memory | A field must be given in its struct literal (**E3086**), and a variable assigned before it is read (**E3902**) |
| Writing through read-only data | Compile error (**E2013**, **E3197**) |
| Forgotten cleanup | A value with a destructor must be ended or moved on (**E3919**) |
| Stack overflow | A stack grows no further than its most; past it the program stops with `panic: stack overflow` |

### Values and Records

- **Scalars** (integers, floats, `bool`, payload-free enums) are plain values, copied wherever they go.
- **A `String`** is two words: its bytes' address and its length with a few flag bits; a string of up to 15 bytes
  holds its bytes in the two words. A literal's bytes lie in the executable, an owned string's in a heap buffer of its
  own, and a view's in another string's.
- **A record of words**, whose every field is a scalar or such a record and which has no destructor, is held in place:
  as a local, a parameter, a result, a field or an array element it allocates nothing.
- **Other records, collections and unions held in a box** live in a heap box that their one owner frees. A union
  held as one word, as numbers or as a `String` ([Representation](#representation)), has no box of its own: its owner
  frees what it holds on the heap.
- **An array a function only reads and writes**, and lends no further than calls that leave it where it is, lives in
  the function's frame and allocates nothing.

Where a value lies is the compiler's choice; there is no attribute that forces it.

### Scope Cleanup

When an owner ends, the value it owns is dropped with everything it owns: a collection drops each element, a record
each field. A value moved on (returned, stored, consumed) is not dropped by the place it left, and a field moved out
of a local is skipped by the local's drop.

```maxon
typealias TokenId = int(0 to 1000)

type Token
	export let id as TokenId

	static function create(id TokenId) returns Token
		return Token{id: id}
	end 'create'
end 'Token'

typealias TokenArray = Array with Token

function countTokens() returns Count
	var tokens = TokenArray.create(0)
	tokens.push(Token.create(1))
	tokens.push(Token.create(2))
	return tokens.count() // tokens, then both tokens it holds, are dropped here
end 'countTokens'
```

A type may contain itself whenever a value of it can exist ([Recursive Types](#recursive-types)). A value has one
owner, so no cycle of owners can be built and every value is freed.

### Raw Memory and the Library Tier

Raw memory is reached only through `__Builtins` and the raw buffer types (`__ManagedMemory`, its cursor, and the raw
handle types such as `__ManagedFile`), which only source files in the `stdlib/`, `runtime/` or `maxon-bin/` found above the
running compiler may name. Anywhere else, a copy of those directories compiled by another compiler included,
they are **E3185**, and the message names the safe API that replaces the member, where there is one (`Process.id()` for
`__Builtins.currentProcessId`). `__Raw`, the runtime's machine-level floor, is reachable only from `runtime/`
(**E3152**).

The reserved prefix is a door of its own: **no name beginning with `__` may be written outside those directories**,
whatever it names (a type, a type argument, the target of an `extension`, a `throws` clause, a function, a constant or a
member), and writing one is **E3185**. Four are given to programs: `__DebugStream`, `__EnumLookupError` (which an
interface's lookup requirement names), and the parameter defaults `__file__` and `__line__`. A value whose type has
such a name is used as any other: an error a library function throws is bound by `otherwise (e)` and matched by its
cases.

Programs use the safe library types built on them: `Array`, `File`, `Directory`, the sockets, `Process`,
`Scheduler`, `Clock`, `Console`, `Math` and `HeapStats`.

A plain enum value comes from `Enum.fromRawValue(raw)`, which throws `noSuchRawValue` for a value no case carries,
and a union value from its case constructor; a cast from an integer is **E3009**.

### Stacks

Each green thread has a stack of its own: each coroutine that `async` starts, each part of a parallel loop that another
processor takes, each message that a service handles, and `main` itself where the program starts any of these or waits
for something. A stack starts small, or on up to 64 KiB where the green threads before needed that, grows as the calls
need, up to 256 MiB, and shrinks again as a green thread waits with most of it unused. What a call lends from its frame lies beside the stack and never moves, so a stack that moves
changes nothing that the program computes. A waiting green thread costs a few kilobytes, so memory alone bounds how many
there are: hundreds of thousands can wait at once. Nothing is to be set.

A recursion can be millions of calls deep. One that passes the most stops the program with `panic: stack overflow`, a
stack trace and exit code 2 ([Panic](#panic)), and so does one whose calls lend one another more than 256 MiB of values.
In a program that neither starts a green thread nor waits, `main` runs on its thread's own stack, which is 256 MiB too.

### Returning Memory to the Operating System

Freeing a value returns its slot to the allocator, not to the operating system, so the next allocation of that size
reuses it. Memory whose values are all freed serves values of every size, and goes back to the operating system: in the
background in a program that runs the scheduler, and in one that does not as it frees more, so that what it freed last
stays with it until then. That release leaves the pages freed since the release before it, and a tenth as many free pages
as are in use.

`HeapStats.scavenge()` gives it all back at once, as Go's `debug.FreeOSMemory` does: it gives the slots the thread freed to
every thread's use, and its kept runs of large values and every page that only freed slots lie in back to the page heap,
decommits every group of free pages (the system's page, at least 16 KB), however lately it was freed, and returns the
bytes it decommitted. One call after a burst of frees gives back the burst. It does not give back what other threads hold for
reuse (their freed slots and kept large runs), a group of pages that holds anything live, the little that the thread and each
processor keep to allocate from next, or what another thread frees while the call runs.

```maxon
function main() returns ExitCode
	// after a burst has been allocated and released
	let released = HeapStats.scavenge()
	print("{released}\n")
	return 0
end 'main'
```

Only the physical backing goes back; the address space stays reserved.

### Heap Statistics

`HeapStats` (module `heap`) reads what the heap counts: the allocations made, freed and live and their bytes, for the
calling green thread (`HeapStats.thread()`, `threadAllocations()`, `threadFrees()`, `threadBytes()`) and for the process
(`HeapStats.process()` and the like). A reading of the thread or the process is a `HeapActivity` with `allocations`,
`frees` and `bytes`. The runtime's own records are not counted, and neither are the records and arrays the compiler
keeps in place, so allocation counts are not something a program may rely on across compilers. Within one compiler they
are a function of the program's requests: a buffer that grows counts one allocation of its new size and one free of the
box it leaves, whether the heap grows it in place or moves it.

### Leaks

A value has one owner and is dropped with it, so ordinary code does not leak. A program built with
`--count-allocations` (for development; `maxon test` and the corpus use it) checks when `main` returns that no heap box
is still live; if one is, it writes `leaked allocations: N` to standard error, then a line for each heap with the figures its count is made of,
and exits with **99** in place of `main`'s exit code. Such a program also exits with 99 when `main` returns leaving a green thread or a service's work live, once each green thread
that runs or is in a blocking call has finished or parked; while a blocking call lasts, events and timers still wake the others. A
message still queued as `main` returns never starts, and the program exits with 99. A
panic or a trap exits at once and skips the check.

## Code Generation

### Native Backend

- Maxon has its own code generator: no LLVM, no external assembler and no linker step.
- It writes each target's executable format directly, producing a standalone executable.
- The supported targets are listed under `--target` in the [CLI reference](CLI_REFERENCE.md).

### Optimizations

The compiler's optimization passes include:

- constant folding and simplification of constant operands
- inlining of small functions and of functions called once
- common subexpression elimination and loop-invariant code motion
- loop unswitching and jump threading
- value-range analysis, which removes range and bounds checks that provably cannot fail
- strength reduction of division and `mod` by constants
- stack promotion of records that do not escape
- dead function and dead global elimination
- hot/cold code layout and jump tables for `match`
- register allocation

Optimizations never change a program's behaviour, including its panics and range checks.

### Runtime Library

- The runtime — memory management, the scheduler, string and arithmetic helpers — is written in Maxon and
  compiled into each program.
- There is no C runtime dependency and nothing to ship beside the executable. A program with a
  [foreign type](#foreign-libraries) loads the system's C library in its workers, `ucrtbase.dll` on Windows, and needs the
  dynamic libraries that it names. A [static library](#static-libraries) that it names is inside the executable.

---

## Foreign Libraries

A **foreign type** is a C library that a program calls: Maxon's safe FFI. It exists to interface with a legacy library
that for some reason cannot be implemented again in Maxon. It is not a road for ordinary work. One call is meant to be a
large piece of work, so its overhead is trivial and is accepted, and nothing in it is there to make a small call faster.
A program that needs many small calls writes a small C library of its own that makes them all, and
[calls that once](#many-small-calls-made-one).

C never runs in the program's own process: the library runs in a **worker**, a second process of the program's own
executable. This is a rule of the language, and nothing turns it off. Foreign types are for
[x64-windows, x64-linux, arm64-linux and arm64-macos](#targets-of-a-foreign-type).

A library is a dynamic library, which the worker loads, or a [static library](#static-libraries), which is linked into the
program's executable. The C of both runs in the worker.

### Declaring a Foreign Type

```maxon
#if os(Windows)
	let mathsLibrary = "ucrtbase.dll"
#elseif os(macOS)
	let mathsLibrary = "/usr/lib/libSystem.B.dylib"
#else
	let mathsLibrary = "libm.so.6"
#endif

#if os(Windows) or os(Linux) or os(macOS)
	foreign type Maths has library mathsLibrary
		foreign function cos(x CDouble) returns CDouble
		foreign function pow(x CDouble, y CDouble) returns CDouble
		foreign function squareRoot(x CDouble) returns CDouble has symbol "sqrt"
	end 'Maths'
#endif

function main() returns ExitCode
	#if os(Windows) or os(Linux) or os(macOS)
		var maths = try Maths.open() otherwise return 1
		let one = try maths.cos(0.0) otherwise 0.0
		let kilo = try maths.pow(2.0, y: 10.0) otherwise 0.0
		let three = try maths.squareRoot(9.0) otherwise 0.0
		print("{one} {kilo} {three}\n") // 1.0 1024.0 3.0
		maths.close()
	#endif
	return 0
end 'main'
```

`[export|public] foreign type Name has library <constant>` declares the type. Each
`[export|public] foreign function name(parameters) [returns T] [has symbol "<name>"]` in it declares a function of the
library, and has no body and no `end`. The type may also hold what a `type` does: fields, typealiases, `static let`s and
methods. A foreign type takes no `implements`, `where` or `is noncopyable`.

The C function that a declaration calls is the one of its own name, or the one that its `has symbol` says, which the
program then calls by the name of the declaration. The symbol is a `String` literal with no interpolation, not empty, with
no white space and no NUL (**E3933**). What speaks of the library or its header names the C function: `open`,
`missingFunctions()`, a [`ForeignError`](#errors-of-a-call), the link of a static library and `maxon safeffi check`. A
foreign type declares each C function once (**E3228**), and two types may each declare one.

The constant after `library` is a `String` literal, a constant that is one, or an array of them, with at least one name
and none empty (**E3933**). A name that ends in `.lib` or `.a`, whatever the case of its letters, is a
[static library](#static-libraries), and any other name is a dynamic one. The dynamic libraries of an array are loaded in
order into the one worker. A function is taken from a static library of the array where one has it, wherever it stands,
and else from the first dynamic library that has it. On Linux and macOS a library also has the functions of the libraries
that it needs. A library's file has another name on each system, so a program for more than one chooses the name under
`#if`, as above.

The compiler cannot check a declaration against the C code. A `foreign function` that differs from the C function it
calls gives wrong values or crashes the worker.

[`maxon safeffi check`](CLI_REFERENCE.md#checking-foreign-declarations) finds a name that its library does not have before
the program runs, by reading the library's file. With
`--header=<file.h>` it compares each declaration with what a C header says:
[Comparing with C Headers](CLI_REFERENCE.md#comparing-with-c-headers). **agrees** means: as the named compiler reads this
header for this target with these defines, C takes and gives each parameter, result, field and function type of the
declaration in the width, with the sign, at the place and in the direction that the declaration says. It says nothing of what
no header shows: how many elements lie behind a pointer and which parameter counts them, what a `void *` points at, whether a
text ends in a zero, whether a pointer may be null, who frees it or how long C keeps it, and whether the library was built from
this header. A line that says "agrees if" is a question for the library's documentation.

[`maxon safeffi generate`](CLI_REFERENCE.md#writing-foreign-declarations) writes a foreign type from a C header and the
library's file, marking each place that the header does not settle. A project that lists the library in
[`foreignLibraries:`](#c-libraries-of-a-project) has its build write that file and compare it with the header.

### Generic Foreign Types

A foreign type takes `uses`, and `Name with A, B` is an instance of it:

```maxon
#if os(Windows)
	let counterLibrary = "ucrtbase.dll"
#else
	let counterLibrary = "libc.so.6"
#endif

#if os(Windows) or os(Linux)
	foreign type Counter uses Label has library counterLibrary
		var label as Label
		foreign function abs(n CInt) returns CInt
	end 'Counter'
#endif

function main() returns ExitCode
	#if os(Windows) or os(Linux)
		var counter = try Counter.open("sizes") otherwise return 1
		let size = try counter.abs(-4) otherwise 0
		print("{counter.label} {size}\n") // sizes 4
		counter.close()
	#endif
	return 0
end 'main'
```

A type parameter may stand in a field, in a method and in the first parameter of a [function that C
calls](#functions-that-c-calls), and never in anything that crosses to C (**E3934**): every instance calls the one C function.
The instances share one table of the C functions and the code that calls them, and differ only in the fields of their values.
`open` takes the fields of its instance, and a method of an extension may `mutates self` as for any type.

What a field cannot hold (**E3935**) is judged at each instance: one whose argument must be ended is refused where it is
written or inferred. Generic code that holds an instance over its own type parameter says that the argument is
droppable, `where T implements Droppable`.

### Opening and Closing

The compiler supplies these members of every foreign type:

| Member | What it does |
|--------|--------------|
| `Name.open(...)` | starts a worker, loads the libraries and looks up the functions; fails with `ForeignOpenError` |
| `value.close()` | ends the worker |
| `value.lastError()` | gives what [C's last error](#the-last-error-of-c) was |
| `value.keep(f)` and `value.release(kept)` | keep a [function that C calls later](#kept-functions), and let it go |
| `value.serve(deadline)` | waits for the [threads of C](#serving-the-threads-of-c) to call the program, and answers them |
| `value.missingFunctions()` | gives the names of the declared C functions that no library of the type has |
| `value.setDeadline(deadline)` | sets the [time that each later call of C may take](#deadlines) |
| `value.allocate(bytes)`, `freeBlock`, `writeBlock`, `readBlock` and `readMemory` | allocate, free and copy [memory that C keeps](#memory-that-c-keeps) |
| `value.ender()` | gives a [`ForeignEnder`](#enders), by which any green thread ends the worker |
| `value.workerId()` | gives the id of the worker's process, for a [debugger of C](#debugging-c) |

The parameters of `open` are the type's fields, in order, and a field with a default may be left out. Only `open` makes a
value: `Name{...}` and `Self{...}` are **E3936**. A field cannot hold a value that must be ended (**E3935**).

`open` looks up each foreign function that the program can reach, so a missing one fails there and not at its first
call. A function that nothing can call is not looked up.

`value.missingFunctions()` looks up every foreign function that the type declares, also one that nothing calls, and gives
an `Array with String` of the names of the C functions that no library of the type has, in the order of their
declarations. It is empty where the libraries have them all. A declaration that a test calls nowhere is checked so against the library that is installed:

```maxon
foreign type Crt has library "ucrtbase.dll"
	foreign function abs(n CInt) returns CInt
	foreign function abz(n CInt) returns CInt
end 'Crt'

function main() returns ExitCode
	var crt = try Crt.open() otherwise panic("no worker")
	let missing = try crt.missingFunctions() otherwise panic("the worker ended")
	print("{missing.joined(", ")}\n") // abz
	crt.close()
	return 0
end 'main'
```

A foreign value is **linear**: it is moved, never copied, and `close` is how it ends. A value that is still open where its
owner ends is **E3919**. `close` is its only destructor: a method that takes `destructs self` is **E3920**. `close` cannot
fail. It asks the worker to end by C's `exit(0)`, which writes out the buffers of C's streams, and ends a worker that has
not ended within 5 seconds by force. The worker has ended when `close` returns.

### What Crosses

The [convention](#parameter-conventions) of a parameter says what C gets. A lend is an address and a move is the value
itself, but a lent number, `bool` or foreign pointer is passed as it stands.

| Written | A number or `bool` | A record | An array | A [foreign pointer](#foreign-pointers) |
|---------|--------------------|----------|----------|----------------------------------------|
| lent (no word) | by value | `const T *` | `const T *` | the pointer |
| `mutates` | `T *`, in and out | `T *`, in and out | `T *`, in and out | refused |
| `consumes` | refused | **by value** | refused | the pointer, which ends |
| result | by value | by value | refused | by value |

A [`ForeignPointer`](#foreignpointer) crosses as a number does, so `mutates` gives C the `void **` that it writes a pointer
through. A `String` and a `WideText` are lent, and a `String` may be a result (see [Texts](#texts)). A function crosses as
one that C calls (see [Functions That C Calls](#functions-that-c-calls)).

**What C writes through a parameter** goes into a `mutates` argument: a variable with a starting value, which C may read
and write over. A [hint](#what-a-function-writes) of the project file has the build write a method that returns what C
writes, so that its caller passes no such variable.

An argument that a C function borrows is copied into the call before C starts, so it may be a part of the foreign value that
the call is made on, and C reads the copy:

```maxon
#if os(Windows)
	let textsLibrary = "ucrtbase.dll"
#else
	let textsLibrary = "libc.so.6"
#endif

#if os(Windows) or os(Linux)
	foreign type Texts has library textsLibrary
		var title as String
		foreign function strlen(text String) returns CSize
	end 'Texts'
#endif

function main() returns ExitCode
	#if os(Windows) or os(Linux)
		var texts = try Texts.open("sizes") otherwise return 1
		let length = try texts.strlen(texts.title) otherwise 0
		print("{length}\n") // 5
		texts.close()
	#endif
	return 0
end 'main'
```

An argument that C changes is no copy, and may not be such a part (**E3186**). The copy is made once every argument
of the call is evaluated, so a later argument that changes the part is refused as in [any call](#exclusivity-no-two-names-reach-one-place),
and so is a use after the call of a `let` that is lent the part. It is made for a C function that the call names, also with
`async`: a Maxon function that is lent a part of the foreign value it changes, a method of the foreign type among them, still
has the part after the change, so it is given a `.clone()`. What a method lends from the foreign value that it is given is such a
part as well: `c.puts(picker.titleOf(c))` is accepted where `titleOf` only reads `c`, and **E3186** where it takes `c` as
`mutates`, since the call holds `c` while its arguments are evaluated.

The value that the call is made on may be a variable, a field, an element (`try libs.get(0) otherwise panic("empty")`) or what
a method lends (`pair.library()`). It is evaluated before the arguments, so where that changes the part, a `let` that was lent
it before the call is refused. A method that lends with `mutates self` counts as one that changes it: declare the method without
`mutates self`, or name the part in the call. A binding of a `match` holds the subject until its arm ends, so `c.puts(note)`
is refused in an arm of `match c.app.note`: match on `c.app.note.clone()`.

#### Numbers

A number crosses as the C type that its typealias names. The C types are typealiases of the library's `foreign` module,
used with no import:

| Maxon | C | Bytes |
|-------|---|-------|
| `CInt8`, `CUint8` | `int8_t`, `uint8_t` | 1 |
| `CInt16`, `CUint16` | `int16_t`, `uint16_t` | 2 |
| `CInt32`, `CUint32` | `int32_t`, `uint32_t` | 4 |
| `CInt64`, `CUint64` | `int64_t`, `uint64_t` | 8 |
| `CInt`, `CUint` | `int`, `unsigned int` | 4 |
| `CLong`, `CUlong` | `long`, `unsigned long` | 4 on Windows, 8 on Linux and macOS |
| `CSize` | `size_t` | 8 |
| `CFloat` | `float` | 4 |
| `CDouble` | `double` | 8 |
| `bool` | `bool` | 1 |
| `ForeignPointer` | `void *` | 8 |
| `String` | `const char *`, UTF-8 | 8 |
| `WideText`, never a result | `const wchar_t *`: UTF-16 on Windows, UTF-32 on Linux and macOS | 8 |

A typealias of your own crosses when it [`implements`](#subtypes-with-implements) one of the C types, and it crosses as
that type:

```maxon
typealias Volume = int(0 to 100) implements CInt
```

**A range alone names no C type**, not even where it is exactly a C type's. With `typealias Shade = int(0 to 255)`, a
`Shade` does not cross (**E3934**): taken for a `uint8_t` by its range, it would be one byte where C may have an `int`,
and every later field of a record would then be read from the wrong place. The refusal names the C types that hold the
range. The rule is the same wherever a number crosses: a parameter, what a `mutates` parameter points at, a
field of a record, an element of an array and a result.

`bool` is C's one-byte `bool`: 0 from C is `false` and any other byte is `true`. Windows' `BOOL` is an `int`, so declare
it `CInt`. NaN and the infinities cross where the range of the type is all of `CFloat` or of `CDouble`.

`CFloat` is `float32(f32.min to f32.max)`, the whole of [`float32`](#single-precision--float32), so a typealias of your
own that crosses as C's `float` is a `float32` range that implements it:

```maxon
typealias Gain = float32(0.0 to 4.0) implements CFloat
```

A `Gain` goes where a `CFloat` is declared with no cast, is calculated with in single precision, and crosses with its 32
bits, with no rounding and no conversion. What C gives is checked against the range in single precision. A `float`
crosses after `as`, which rounds it to the nearest float32 (`level as CFloat`), and a `float` range that implements
`CFloat` is refused (**E3178**).

#### Records

A record crosses when it is a `type` with no type parameters and no [destructor](#destructors), has at least one field,
and every field of it crosses: a number, a `bool`, a `ForeignPointer`, another such record, or a
[`FixedArray`](#fixed-arrays-and-proven-indices) of any of these, so a `FixedArray with 32 CUint8` is C's `uint8_t[32]`.
A record that goes to C, lent or moved with `consumes`, may also hold a `String` or a `WideText`, which C gets as a
pointer to the text, good for the call.

**C's layout.** In C the record has C's natural layout: the fields in the order of their declaration, each at the next
multiple of its own alignment, and a size that is a multiple of the largest. The program's own record need not be laid
out that way, and the call converts. A union, a bit field or a packed layout has no Maxon declaration: use a fixed array of
bytes, or C of your own.

A record is lent or `mutates` by its address. `consumes` passes it to C by value, and a function may return one by
value. A record that crosses by value has at most 65536 bytes in C, padding counted.

A record crosses only where all its fields, those of the records in it too, are visible at the foreign function's
declaration (see [Composite Types](#composite-types)). **E3934** names a field that is not, and its module: C would read
or make a value whose own module lets no code there do so.

```maxon
#if os(Windows)
	let cLibraries = ["ucrtbase.dll"]
#elseif os(macOS)
	let cLibraries = ["/usr/lib/libSystem.B.dylib"]
#else
	let cLibraries = ["libc.so.6", "libm.so.6"]
#endif

// C's `div_t`.
type Division
	export var quotient as CInt
	export var remainder as CInt
end 'Division'

// C's `double _Complex`, which the calling conventions pass as a record of two doubles.
type Complex
	export var real as CDouble
	export var imaginary as CDouble

	static function of(real CDouble, imaginary CDouble) returns Self
		return Self{real: real, imaginary: imaginary}
	end 'of'
end 'Complex'

#if os(Windows) or os(Linux) or os(macOS)
	foreign type Numbers has library cLibraries
		foreign function div(dividend CInt, divisor CInt) returns Division
		foreign function cabs(consumes z Complex) returns CDouble
		foreign function memcpy(mutates to Complex, from Complex, bytes CSize) returns ForeignPointer
	end 'Numbers'
#endif

function main() returns ExitCode
	#if os(Windows) or os(Linux) or os(macOS)
		var numbers = try Numbers.open() otherwise return 1
		var divided = try numbers.div(17, divisor: 5) otherwise panic("no quotient")
		print("{divided.quotient} {divided.remainder}\n") // 3 2
		let length = try numbers.cabs(Complex.of(3.0, imaginary: 4.0)) otherwise 0.0
		print("{length}\n") // 5.0
		let source = Complex.of(3.0, imaginary: 4.0)
		var copy = Complex.of(0.0, imaginary: 0.0)
		_ = try numbers.memcpy(copy, from: source, bytes: 16) otherwise panic("not copied")
		print("{copy.real} {copy.imaginary}\n") // 3.0 4.0
		numbers.close()
	#endif
	return 0
end 'main'
```

#### Arrays

An `Array` crosses as the address of its elements, lent or `mutates`, when its element is what a field of a record can be,
a text apart: a number, a `bool`, a `ForeignPointer`, a record with no text in it, or a `FixedArray` of these. C never
changes the count. A buffer that C fills is therefore an array of the size that C may write, passed `mutates`, which the
program then cuts to the length that C returns. An empty array is a valid address that may not be read.

```maxon
#if os(Windows)
	let cLibrary = "ucrtbase.dll"
#elseif os(macOS)
	let cLibrary = "/usr/lib/libSystem.B.dylib"
#else
	let cLibrary = "libc.so.6"
#endif

typealias Reading = int(0 to 5000) implements CInt

typealias Readings = Array with Reading

typealias Letter = int(0 to u8.max) implements CUint8

typealias Letters = Array with Letter

typealias Length = int(0 to 32767) implements CSize

#if os(Windows) or os(Linux) or os(macOS)
	foreign type Memory has library cLibrary
		foreign function memcpy(mutates to Readings, from Readings, bytes CSize) returns ForeignPointer
		foreign function strncpy(mutates buffer Letters, text String, size CSize) returns ForeignPointer
		foreign function strlen(text Letters) returns Length
	end 'Memory'
#endif

function main() returns ExitCode
	#if os(Windows) or os(Linux) or os(macOS)
		var memory = try Memory.open() otherwise return 1
		var from = [10, 20, 30] as Readings
		var to = Readings.create(4)
		_ = try memory.memcpy(to, from: from, bytes: 12) otherwise ForeignPointer.none
		print("{to.count()}: {to.joined(separator: " ")}\n") // 4: 10 20 30 0
		var buffer = Letters.create(16)
		_ = try memory.strncpy(buffer, text: "Maxon", size: 16) otherwise ForeignPointer.none
		let length = try memory.strlen(buffer) otherwise 0
		buffer.truncate(length as ElementIndex)
		var bytes = ByteArray.create(0)
		for letter in buffer 'each'
			bytes.push(letter as Byte)
		end 'each'
		print("{String.from(bytes)}\n") // Maxon
		memory.close()
	#endif
	return 0
end 'main'
```

#### Null

**`ForeignMaybeNull with T`** is what C may give or take as null: a union of module `foreign`, used with no import, whose
cases are `null` and `value(value T)`. `T` is one of these, and in each place of a declaration for C it may stand for what the
table says:

| `T` | Lent to C | A result of C | A field of a record | Given by C to a function that it calls |
|-----|-----------|---------------|---------------------|------------------------------------------|
| `String` | yes | yes | yes, in a record that goes to C | yes |
| `WideText` | yes | no | yes, in a record that goes to C | yes |
| a record | yes | no | no | yes |
| a [foreign pointer](#foreign-pointers) | yes, also with `consumes` | yes | no | yes, and as the function's result |

`ForeignMaybeNull.null` goes to C as null, and a null from C is that. **A null from C where the declaration has a plain type
fails the call with `nullPointer`.** A number, a `bool` and a function are never null, and a `ForeignPointer` has a null of its
own, `ForeignPointer.none`: around one of these the type is **E3931**.

```maxon
#if os(Windows)
	let cLibrary = "ucrtbase.dll"
#elseif os(macOS)
	let cLibrary = "/usr/lib/libSystem.B.dylib"
#else
	let cLibrary = "libc.so.6"
#endif

#if os(Windows) or os(Linux) or os(macOS)
	union Setting
		unset
		text(text String)
	end 'Setting'

	foreign type Environment has library cLibrary
		foreign function getenv(name String) returns ForeignMaybeNull with String

		export function setting(mutates self, name String) returns Setting throws ForeignError
			return match consumes try self.getenv(name) 'found'
				value(text) gives Setting.text(text)
				null gives Setting.unset
			end 'found'
		end 'setting'
	end 'Environment'
#endif

function main() returns ExitCode
	#if os(Windows) or os(Linux) or os(macOS)
		var environment = try Environment.open() otherwise return 1
		let path = try environment.setting("PATH") otherwise panic("the call failed")
		match path 'path'
			text(text) then print("PATH has {text.byteLength()} bytes\n")
			unset then print("no PATH\n")
		end 'path'
		environment.close()
	#endif
	return 0
end 'main'
```

**It stays at the border to C.** `match` it where C gave it, then throw, or give a union of your own whose cases say what the null
means there. It stands in these places and is **E3931** in every other, written or inferred:

- a parameter or the result of a foreign function;
- a parameter or the result of a function, a closure or a function type that C calls, whose first parameter is `mutates` a
  foreign type;
- a field of a record that C lays out, which is a `type` without type parameters or a destructor whose every field crosses to C;
- a local, and what a closure captures of one or a parallel loop's body reads of it.

So it is no parameter or result of any other function, no error that a function `throws` or a `throw` gives, no element of a
collection or a tuple, no payload of a union, no type argument, no `let` of a module or a type and no field of a foreign type. It has
no methods and nothing extends it. A promise gives none and `exchange` swaps none: where a C function that may give null is
to be started with `async`, start a method of the foreign type like `setting`, which returns a union of your own.

**A record with such a field is confined as it is**, and so is a record that holds that record, at any depth. It may besides be
a parameter or the result of any function and a `let` of a module or a type, so that a function can make one and hand it on. It is in no message
of a service and in no argument of a service's factory, no value of an interface, no element, no payload, no type argument and no field of a type that C
does not lay out.

#### A Record's Layout in C

`Rec.layoutInC` is a [`ForeignLayout`](STDLIB_REFERENCE.md#foreignlayout): C's layout of the record `Rec` for the target
that the program is compiled for, the one by which a call lays it out. `size` is C's `sizeof`, `alignment` its
`_Alignof`, and `offsets` holds C's `offsetof` of each field, in the order of their declaration.

```maxon
type Header
	export var kind as CInt8
	export var length as CInt32
	export var flags as CInt16
end 'Header'

function main() returns ExitCode
	let layout = Header.layoutInC
	let offsets = layout.offsets.joined(separator: ", ")
	print("{layout.size} {layout.alignment} [{offsets}]\n") // 12 4 [0, 4, 8]
	return 0
end 'main'
```

The numbers are those of the target: with a `CLong` field they differ between Windows, where a `long` has 4 bytes, and
Linux and macOS, where it has 8.

The member is on every record that [crosses to C](#records) where it is read, a record with a `String` or a `WideText`
field among them, and inside the type it is `Self.layoutInC`. A type that does not cross is refused at the member with
what the crossing says of it (**E3934**): a generic record, one with a destructor or with no field, and one with a field
that does not cross or that the module may not name. A [`ForeignPointer`](#foreignpointer) is C's `void *` and no record,
and has no layout.

The name is the compiler's on a type that crosses: a field, a method, a static function, a static `let` or a typealias of
that name, in the type or in an `extension`, is **E3006**. A type that does not cross may declare one.

#### What C Writes

What C writes is data from outside. After the call the program reads each result and each value of a `mutates`
parameter once, and checks every number in it, field by field and element by element, against the range of its own type.
One that is outside fails the call with `outOfRange`.

**A call that fails changes nothing**: a `mutates` argument keeps the value it had. What the call `consumes` is gone all
the same.

### Texts

A `String` argument, or a `String` in a record that goes to C, arrives as a `const char *`, UTF-8 with a terminating zero. A function that takes a
`const wchar_t *`, as Windows' `W` functions and C's `wcs` functions do, takes a `WideText`, which `WideText.from(text)`
makes with a terminator, as wide as the system's `wchar_t`: UTF-16 on Windows and UTF-32 on Linux and macOS. A text that
holds a zero fails the call with `textHoldsZero`, and C is not called.

C gets a copy. The pointer is good until the function returns, so the library must not keep it, and what C writes there
never reaches the program's `String`.

The worker copies a returned text before it replies, so the program has a `String` of its own. A function that may
return null is declared `returns ForeignMaybeNull with String` (see [Null](#null)). A null from a function declared
`returns String` fails the call with `nullPointer`. Bytes that are not UTF-8 are kept, as in any `String` made at run time.
Nothing frees C's text: wrap a function whose caller must free the result in a C function of your own.

```maxon
#if os(Windows)
	let cLibrary = "ucrtbase.dll"
#elseif os(macOS)
	let cLibrary = "/usr/lib/libSystem.B.dylib"
#else
	let cLibrary = "libc.so.6"
#endif

#if os(Windows) or os(Linux) or os(macOS)
	foreign type Texts has library cLibrary
		foreign function getenv(name String) returns ForeignMaybeNull with String
		foreign function wcslen(text WideText) returns CSize
	end 'Texts'
#endif

function main() returns ExitCode
	#if os(Windows) or os(Linux) or os(macOS)
		var texts = try Texts.open() otherwise return 1
		let path = try texts.getenv("PATH") otherwise ForeignMaybeNull.null
		match path 'path'
			value(text) then print("PATH has {text.byteLength()} bytes\n")
			null then print("no PATH\n")
		end 'path'
		let units = try texts.wcslen(WideText.from("aé😀")) otherwise 0
		print("{units}\n") // 4 on Windows, 3 on Linux and macOS
		texts.close()
	#endif
	return 0
end 'main'
```

### Foreign Pointers

A **foreign pointer** is a pointer of a C library's that the program holds and gives back to it, such as sqlite's
`sqlite3 *` or C's `FILE *`. Its declaration is one line at the top level of a module:

```text
[ visibility ] 'foreign' 'pointer' Name
```

Only C makes its values: as the result of a foreign function, or of an address that C wrote, which
[`taking`](#an-address-that-c-may-leave-null) makes one of. `Name{...}` is **E3936**. A value belongs to
the worker that gave it, since its address means something there alone. `pointer` is a word only after `foreign`. A foreign
pointer may be declared on every target, though only a [foreign type](#targets-of-a-foreign-type) calls C.

**It is never copied or dropped.** It moves as a record does, and it is ended by a C function that `consumes` it, or by
`value.abandon()`, which calls no C and says on purpose that C ends the pointer itself, or that what it points at dies
with the library. A value that is still there where its owner ends is **E3919**, and the message names the C functions
that consume it. A call that consumes it ends it even where the call fails, a call of a dead worker too.

```maxon
foreign pointer Database

typealias SqliteStatus = int(0 to 10000) implements CInt

typealias RowCount = int(0 to i32.max) implements CInt

#if os(Windows)
	let sqliteLibrary = "sqlite3.dll"
#elseif os(macOS)
	let sqliteLibrary = "/usr/lib/libsqlite3.dylib"
#else
	let sqliteLibrary = "libsqlite3.so.0"
#endif

#if os(Windows) or os(Linux) or os(macOS)
	foreign type Sqlite has library sqliteLibrary
		foreign function sqlite3_open(path String, mutates db ForeignPointer) returns SqliteStatus
		foreign function sqlite3_changes(db Database) returns RowCount
		foreign function sqlite3_close(consumes db Database) returns SqliteStatus

		export function opened(mutates self, path String) returns Database throws ForeignError
			var address = ForeignPointer.none
			let status = try self.sqlite3_open(path, db: address)
			if status != 0 then panic("sqlite3_open gave {status}")
			return try Database.taking(address)
		end 'opened'
	end 'Sqlite'
#endif

function main() returns ExitCode
	#if os(Windows) or os(Linux) or os(macOS)
		var sqlite = try Sqlite.open() otherwise return 1
		let db = try sqlite.opened(":memory:") otherwise panic("no database")
		let changed = try sqlite.sqlite3_changes(db) otherwise 0
		let closed = try sqlite.sqlite3_close(db) otherwise panic("the database was not closed")
		print("{changed} {closed}\n") // 0 0
		sqlite.close()
	#endif
	return 0
end 'main'
```

Without the call of `sqlite3_close`, `db` is left over: **E3919**. `sqlite3_open` writes the pointer through a parameter,
which [`taking`](#an-address-that-c-may-leave-null) makes a `Database` of. A [hint](#what-a-function-writes) of the project
file has the build write such a method.

The compiler gives every foreign pointer these. An extension may add members, but none of the name `abandon`, `pointer`,
`equals` or `taking` (**E3006**):

| Member | What it does |
|--------|--------------|
| `value.abandon()` | ends the value, with no call of C |
| `value.pointer()` | gives its bare address, a [`ForeignPointer`](#foreignpointer) |
| `a == b` | whether two have the same address in the same worker |
| `Name.taking(address)` | makes a value of an [address that C set](#an-address-that-c-may-leave-null) |

**Another foreign value's pointer.** A call that passes a pointer to a foreign value other than the one that gave it, one
that was opened later among them, fails with `ForeignError.pointerOfAnother`, and C is not called.

A foreign pointer can be a field of a type, which then must be ended as well: the field is
[moved out](#moving-fields-out-and-match-consumes) to the C function that consumes it, or abandoned. A result that may be
null is a [`ForeignMaybeNull`](#null) with the foreign pointer, and `match consumes` takes the pointer out of it to be ended.

#### An Address That C May Leave Null

A result of a foreign pointer's type takes null as a failure, `nullPointer`. A pointer that C writes through a parameter
goes into a `mutates` [`ForeignPointer`](#foreignpointer) that starts at `ForeignPointer.none`, since `mutates` on a foreign
pointer is **E3934**: C could put another pointer in the place of the first, which would be left with no end.
**`Name.taking(address)`** makes the address a value of the foreign pointer `Name`, which then has to be ended as any other.
It takes `try`: `ForeignPointer.none` fails with `nullPointer("Name.taking")`, and a constant of C's with
`pointerOfAnother("Name.taking")`. It calls no C, so an address of another worker is taken, and the first call that is given
the value fails with `pointerOfAnother`.

The declarations of the C functions alone say that C gave an address up, so `taking` is called only in a method, static or not, in the body
of a `foreign type`: anywhere else, in an extension of the foreign type too, is **E3188**. It is no function value and meets no
requirement of an interface.

**The method answers for the address, which the compiler cannot check.** Take an address once, and only one that C has just given up to the program.
Never take one that `pointer()` gave: that foreign pointer still has to be ended, or C has freed what it names, and the second value would
end it again. A method that takes a `ForeignPointer` from its caller and calls `taking` on it hands this duty to the caller, so call the C
function that sets the address and `taking` in one method, as `opened` does here.

```maxon
foreign pointer Stream

#if os(Windows)
	foreign type Files has library "ucrtbase.dll"
		foreign function fopen_s(mutates stream ForeignPointer, path String, mode String) returns CInt
		foreign function fclose(consumes stream Stream) returns CInt

		export function opened(mutates self, path String, mode String) returns Stream throws ForeignError
			var address = ForeignPointer.none
			_ = try self.fopen_s(address, path: path, mode: mode)
			return try Stream.taking(address)
		end 'opened'
	end 'Files'
#endif

function main() returns ExitCode
	#if os(Windows)
		var files = try Files.open() otherwise return 1
		let sink = try files.opened("NUL", mode: "w") otherwise panic("not opened")
		_ = try files.fclose(sink) otherwise panic("not closed")
		let missing = try files.opened("no-such-directory/file", mode: "r") otherwise (failure) 'failed'
			print("{failure}\n")
			files.close()
			return 0
		end 'failed'
		missing.abandon()
		files.close()
	#endif
	return 0
end 'main'
```

#### `ForeignPointer`

`value.pointer()` gives a **`ForeignPointer`**, a bare address. It is what a C function takes as a `void *`, returns, or
writes through a `mutates` parameter, and what a record holds as a field. It is a record of the library's, so
`let b = a` moves it and `a.clone()` copies it. `ForeignPointer.none` is C's null. The program can only pass it on and
compare it with `==`: it reads nothing through it itself, and [`readMemory`](#memory-that-c-keeps) has the worker copy what lies
there. It keeps the number of its worker, and a call checks it as it checks a
foreign pointer, in a record or an array too. `ForeignPointer.none` belongs to every worker. Taking an address ends
nothing: the foreign pointer it came from still has to be ended.

**A pointer constant of C's** is `ForeignPointer.constant(<number>)`, C's `(void *)<number>`, as SQLite's
`SQLITE_TRANSIENT` is `-1` and Windows' `INVALID_HANDLE_VALUE` is too. The number is written in the source, from
-2147483648 to 65535: a literal, the name of a constant or of an enum's case, or arithmetic over them. A number that the
program works out, a local or a parameter among them, is refused (E3992), and so is one outside the range: the address of
memory is one that C gives. A negative number stands for all its bits, so `constant(-1)` is the pointer whose bits are all
set; C's `(HANDLE)(DWORD)-1`, which sets the low 32 alone, is 4294967295, no number that `constant` takes. `constant(0)`
is `none`. A constant belongs to every worker, and may be the value of a top-level or a static `let`. The function is
called with its number written out: it is no function value and meets no requirement of an interface.

**`==` asks for the address, and for the worker too where the address is outside -2147483648 to 65535.** Two pointers
whose address is inside that range are equal when the addresses are, so a constant equals the one that any worker's C
gives back: a result, a value set through a parameter, a field of a record or an argument of a callback. That comparison
is C's own answer on every target, whatever the system maps there. So two small handles 64 and 64 of two workers are
equal too, though each may only be passed to the worker that gave it, as every pointer may. A pointer of C's that happens
to be such a number is passed back to its own worker alone: a program that wants to pass it to every worker passes the
constant.

**A text that C keeps.** A `String` or a `WideText` argument is C's [for the one call](#for-one-call). A C function that
keeps the pointer, and copies the text only when asked to, takes the constant that asks: SQLite's `sqlite3_bind_text`
copies it when its destructor is `SQLITE_TRANSIENT`.

```maxon
#if os(Windows)
	let sqlite = "winsqlite3.dll"
#elseif os(macOS)
	let sqlite = "/usr/lib/libsqlite3.dylib"
#else
	let sqlite = "libsqlite3.so.0"
#endif

#if os(Windows) or os(Linux) or os(macOS)
	foreign type Database has library sqlite
		foreign function sqlite3_bind_text(statement ForeignPointer, column CInt, text String, bytes CInt, destructor ForeignPointer) returns CInt
	end 'Database'

	let transient = ForeignPointer.constant(-1)

	function bind(mutates database Database, statement ForeignPointer, name String) throws ForeignError
		_ = try database.sqlite3_bind_text(statement, column: 1, text: name, bytes: -1, destructor: transient)
	end 'bind'
#endif

function main() returns ExitCode
	return 0
end 'main'
```

**A constant as a typed handle.** A function that returns a foreign pointer may return a constant in its place, as
`CreateFileW` returns `INVALID_HANDLE_VALUE`: compare its address, `file.pointer() == ForeignPointer.constant(-1)`. A
declared foreign pointer's own `==` asks for the worker whatever the address. A constant is no value of a foreign pointer,
so a parameter that C gives constants, as the `HKEY_CURRENT_USER` of `RegOpenKeyExW` or the `HWND_TOPMOST` of
`SetWindowPos`, is declared a `ForeignPointer`, and takes `pointer()` of a handle.

```maxon
foreign pointer File

#if os(Windows)
	let cLibrary = "ucrtbase.dll"

	let nullDevice = "NUL"
#elseif os(macOS)
	let cLibrary = "/usr/lib/libSystem.B.dylib"

	let nullDevice = "/dev/null"
#else
	let cLibrary = "libc.so.6"

	let nullDevice = "/dev/null"
#endif

#if os(Windows) or os(Linux) or os(macOS)
	foreign type Files has library cLibrary
		foreign function fopen(path String, mode String) returns ForeignMaybeNull with File
		foreign function fflush(stream ForeignPointer) returns CInt
		foreign function fclose(consumes stream File) returns CInt
	end 'Files'

	function report(failure ForeignError)
		match failure 'failure'
			pointerOfAnother(name) then print("{name} was given another worker's pointer\n")
			default panic("the call failed otherwise")
		end 'failure'
	end 'report'

	function flushElsewhere(mutates other Files, address ForeignPointer) throws ForeignError
		_ = try other.fflush(address)
	end 'flushElsewhere'
#endif

function main() returns ExitCode
	#if os(Windows) or os(Linux) or os(macOS)
		var files = try Files.open() otherwise return 1
		let sink = match consumes try files.fopen(nullDevice, mode: "w") otherwise panic("the call failed") 'opened'
			value(stream) gives stream
			null gives panic("no null device")
		end 'opened'
		let address = sink.pointer()
		let flushed = try files.fflush(address) otherwise -1
		print("{flushed} {address != ForeignPointer.none}\n") // 0 true
		var second = try Files.open() otherwise panic("no second worker")
		try flushElsewhere(second, address: address) otherwise (failure) 'refused'
			report(failure) // fflush was given another worker's pointer
		end 'refused'
		second.close()
		sink.abandon() // the stream ends with the worker
		match consumes try files.fopen("no-such-directory/file", mode: "r") otherwise panic("the call failed") 'missing'
			value(stream) then _ = try files.fclose(stream) otherwise panic("not closed")
			null then print("no such file\n")
		end 'missing'
		files.close()
	#endif
	return 0
end 'main'
```

### Memory That C Keeps

What a call lends C is C's for that call alone. Memory that C keeps past it is the worker's own, which these members of every foreign
type allocate and copy to and from:

| Member | What it does |
|--------|--------------|
| `value.allocate(bytes)` | gives a `ForeignBlock` of `bytes` bytes of zeros, aligned as C's `malloc` aligns; a block of 0 bytes is a block too |
| `value.freeBlock(block)` | frees the block, which ends it |
| `value.writeBlock(block, at: offset, bytes: data)` | copies the `ByteArray` `data` into the block, from `offset` on |
| `value.readBlock(block, at: offset, count: n)` | gives a copy of the `n` bytes of the block from `offset` on, as a `ByteArray` |
| `value.readMemory(pointer, count: n)` | gives a copy of the `n` bytes at a [`ForeignPointer`](#foreignpointer) of C's, as a `ByteArray` |

Each can fail with `ForeignError`, so it takes `try`. The worker takes the memory from C's allocator, `calloc` on Linux and macOS
and the process's heap on Windows. C gets a block by its `pointer()`, as a parameter or in the field of a record, and may use that
address during any later call of the value, until the block is freed. A program copies in and out of a block and holds no view of
it. Each member asks the worker, so it costs what a call does, and it may be used in a function that C calls, while C runs.

```maxon
#if os(Windows)
	let wordsLibrary = "ucrtbase.dll"
#elseif os(macOS)
	let wordsLibrary = "/usr/lib/libSystem.B.dylib"
#else
	let wordsLibrary = "libc.so.6"
#endif

#if os(Windows) or os(Linux) or os(macOS)
	foreign type Words has library wordsLibrary
		foreign function strtok(text ForeignPointer, delimiters String) returns ForeignPointer
		foreign function strlen(text ForeignPointer) returns CSize
	end 'Words'

	function wordAt(mutates words Words, start ForeignPointer) returns String throws ForeignError
		let length = try words.strlen(start) as Count
		return String.from(try words.readMemory(start, count: length))
	end 'wordAt'

	// C keeps a pointer into the block from one call of `strtok` to the next.
	function split(mutates words Words, block ForeignBlock) throws ForeignError
		try words.writeBlock(block, at: 0, bytes: "alpha,beta".toByteArray())
		let first = try words.strtok(block.pointer(), delimiters: ",")
		try words.writeBlock(block, at: 6, bytes: "BETA".toByteArray())
		let second = try words.strtok(ForeignPointer.none, delimiters: ",")
		print("{try wordAt(words, start: first)} {try wordAt(words, start: second)}\n")
	end 'split'
#endif

function main() returns ExitCode
	#if os(Windows) or os(Linux) or os(macOS)
		var words = try Words.open() otherwise return 1
		let block = try words.allocate(11) otherwise panic("no memory in the worker")
		try split(words, block: block) otherwise (failure) 'failed'
			print("failed: {failure}\n")
		end 'failed'
		try words.freeBlock(block) otherwise ignore
		words.close()
	#endif
	return 0
end 'main'
```
```stdout
alpha BETA
```

**A block has one owner**, as a [`Kept`](#kept-functions) has: it is moved and never copied (**E3918**), and only `freeBlock` ends
it, so one that is left over is **E3919**. No field of a foreign type holds one (**E3935**). C gets `block.pointer()` and never
the block: a `ForeignBlock` as a parameter of a C function, or in a record or an array that crosses, is **E3934**.

**The bounds are checked in the program**, against the length that the block was allocated with, before anything is asked of the
worker: a `writeBlock` or a `readBlock` that reaches past the block's end fails with `outOfRange` and copies nothing. More bytes
than one call can pass, about 1 GiB, or more than C's allocator gives, fail with `tooLarge`.

**Another foreign value's block** fails with `pointerOfAnother`, and so does `readMemory` of a pointer that another value gave.
`freeBlock` has then ended the block all the same, and its memory stays until the worker that has it ends. `readMemory` of
`ForeignPointer.none` fails with `nullPointer`. An address at which the worker has no memory ends the worker, and the worker alone:
`crashed`.

On a worker that the program knows to have ended, `freeBlock` does not fail, and the others fail with `ended`. A worker that died
between two calls is found by the next request, `freeBlock` among them, which [fails as a call would](#errors-of-a-call).

### Functions That C Calls

A C function that takes a function, as `qsort` takes its comparison, is given one of the program's. The function runs in the
program, never in the worker: while the call of C runs, C's call comes back to the program, the function answers it, and C goes
on. C can call a program on every [target of a foreign type](#targets-of-a-foreign-type).

```maxon
#if os(Windows)
	let cLibrary = "ucrtbase.dll"
#elseif os(macOS)
	let cLibrary = "/usr/lib/libSystem.B.dylib"
#else
	let cLibrary = "libc.so.6"
#endif

#if os(Windows) or os(Linux) or os(macOS)
	typealias CIntArray = Array with CInt

	// The layout of a C int behind a pointer.
	type Cell
		export let value as CInt
	end 'Cell'

	typealias Compare = function(mutates Libc, Cell, Cell) returns CInt

	foreign type Libc has library cLibrary
		foreign function qsort(mutates values CIntArray, count CSize, width CSize, compare Compare)
	end 'Libc'
#endif

function main() returns ExitCode
	#if os(Windows) or os(Linux) or os(macOS)
		var c = try Libc.open() otherwise return 1
		var values = CIntArray from [5, -3, 9, 1]
		try c.qsort(values, count: 4, width: 4, compare: function(_, a, b) gives -1 if a.value < b.value else 1) otherwise (e) 'failed'
			print("qsort: {e}\n")
		end 'failed'
		for v in values 'each'
			print("{v}\n") // -3, 1, 5, 9
		end 'each'
		c.close()
	#endif
	return 0
end 'main'
```

**The type of such a function** is a function type whose first parameter is `mutates` the foreign type, an instance of it for a
generic one. C has no such parameter: it is the library value that the call runs in, which the function may call and whose fields
it may change. The parameters after it are what C gives. Anything else is **E3934**, which names the part:

| Part of the type | What it may be |
|------------------|----------------|
| the first parameter | `mutates` the foreign type. In the body of a generic foreign type write a typealias with `mutates Self`, and outside it name the instance, as `mutates Win32 with Screen` |
| a parameter after it | what a C function may be lent: a number, a `bool`, a record, a text, a `ForeignPointer`, a foreign pointer, or a `ForeignMaybeNull` that stands for [null](#null). It has no convention: the function gets a copy. An array is a `ForeignPointer`, since C gives an address and no length. A text is read up to its zero; one that C gives with its length is a `ForeignPointer` |
| the result | nothing, a number, a `bool`, a record by value, a `ForeignPointer` or a foreign pointer. A text or an array is refused, since C would hold a pointer whose end nobody knows |

The function type that C declares must not be variadic, which is not refused, since nothing in a declaration tells one: on macOS
the function does not find variadic arguments, which Apple passes on the stack.

What C gives is checked before the function runs, and what the function gives before C gets it. What does not fit **ends the worker**,
since C waits for an answer and there is none to give: the call that C ran in fails with the error of the table, every call around it
with `ended`, and so does each later one. `type` is the name of the function's type.

| What does not fit | `ForeignError` |
|-------------------|----------------|
| C gave a number outside its type's range | `outOfRange(type)` |
| C gave null where the type has no `ForeignMaybeNull` | `nullPointer(type)` |
| C gave texts and records for which the call has no room left | `tooLarge(function)`, with the name of the C function |
| the function gave a pointer that belongs to another foreign value | `pointerOfAnother(type)` |

A panic in the function ends the program, as everywhere. An error that the function meets is its own to handle, in what it gives C or in a
field of the library value.

There are two ways to give C a function.

#### For One Call

A parameter of a C function whose type is a function type takes a function that C calls **until the call returns**: a function by
its name, a closure or any other function value.

A closure given so borrows, as one given to `sortBy` does, a parameter, `self`, a match binding or a loop variable, and a
`mutates captures` closure borrows a `var` too. Any other local that owns something the closure takes whole, also where it only
reads a part of it: [Closures](#closures) says how the function keeps such a local.

- C never gets null for one. Where C may be given null, or where it stores the function, declare the parameter a
  `ForeignPointer`, and pass `ForeignPointer.none`, a constant of C's (`ForeignPointer.constant`, as `SIG_IGN` is) or the
  address of a [kept function](#kept-functions). A function in a record, in an array or as a result, and `consumes` on one,
  are **E3934**, and a `ForeignMaybeNull` of a function type is **E3931**.
- A function that changes what it captured says so, as anywhere: its type ends in `mutates captures`, and the parameter is
  `mutates compare Counting`. C may not call such a function again while it runs, on the same
  [thread](#threads-that-c-starts) or on another. That ends the worker: the call of C that the running function had made fails with `protocolBroken`, and the call around it with `ended`. Any other function may be entered again, by a call of C that it makes itself: keep the state of such a one in the
  fields of the library value.
- The call holds the library value, and lends it to the function. So a closure does not capture the value, which it is given, and a
  function in a field of the value is passed as a `clone()` (**E3186**).

**It may wait.** The function is the code of the caller: it may await a service's reply, sleep or read a file, where the caller may.
Nothing can wait for ever by that, since nobody but the waiting caller holds the library value: no other green thread can need
the value to go on, and no service that is asked can call back into it. In a message the caller holds its service, so there a function
that may wait on another party is **E3221**, as
[everywhere](#holders-never-wait).

**What a call by C costs** is about 0.3 microseconds there and back on Windows, 0.4 on macOS, and about 1.3 on Linux, a system
call included, where C calls again at once: a `qsort` of 10,000 numbers takes about 40 milliseconds on Windows, 50 on macOS and
about 150 on Linux. After 20 microseconds without a message each side sleeps, and the next call or answer then costs about 10 on
Windows.

#### Kept Functions

A library that stores a function and calls it later, as Windows does with a window procedure, takes a **kept** function. The compiler
gives every foreign type these two:

| Member | What it does |
|--------|--------------|
| `value.keep(f)` | gives a `Kept` of the function's type, by whose `pointer()` C calls `f` during any later call of `value` |
| `value.release(kept)` | ends the `Kept`, after which C may not call the function |

Both can fail with `ForeignError`, so they take `try`, and neither waits for C. C gets `kept.pointer()`, a
[`ForeignPointer`](#foreignpointer): as a parameter, or in the field of a record that stands for a function pointer.

```maxon
#if os(Windows)
	foreign pointer Window

	type WindowClass // WNDCLASSW
		export let style as CUint
		export let procedure as ForeignPointer
		export let classExtra as CInt
		export let windowExtra as CInt
		export let instance as ForeignPointer
		export let icon as ForeignPointer
		export let cursor as ForeignPointer
		export let background as ForeignPointer
		export let menu as ForeignMaybeNull with WideText
		export let name as WideText

		static function of(consumes procedure ForeignPointer, name WideText) returns Self
			return Self{style: 0, procedure: procedure, classExtra: 0, windowExtra: 0, instance: ForeignPointer.none, icon: ForeignPointer.none, cursor: ForeignPointer.none, background: ForeignPointer.none, menu: ForeignMaybeNull.null, name: name.clone()}
		end 'of'
	end 'WindowClass'

	type Message // MSG
		export let window as ForeignPointer
		export let kind as CUint
		export let wide as CUint64
		export let long as CInt64
		export let time as CUint32
		export let x as CInt32
		export let y as CInt32

		static function empty() returns Self
			return Self{window: ForeignPointer.none, kind: 0, wide: 0, long: 0, time: 0, x: 0, y: 0}
		end 'empty'
	end 'Message'

	foreign type Win32 uses App has library "user32.dll"
		export var app as App
		foreign function RegisterClassW(class WindowClass) returns CUint16
		foreign function CreateWindowExW(extended CUint32, class WideText, title WideText, style CUint32, x CInt, y CInt, width CInt, height CInt, parent ForeignMaybeNull with Window, menu ForeignPointer, instance ForeignPointer, parameter ForeignPointer) returns Window
		foreign function DefWindowProcW(window Window, kind CUint, wide CUint64, long CInt64) returns CInt64
		foreign function GetMessageW(mutates message Message, window ForeignMaybeNull with Window, first CUint, last CUint) returns CInt
		foreign function DispatchMessageW(message Message) returns CInt64
		foreign function PostQuitMessage(code CInt)
	end 'Win32'

	typealias Clicks = int(0 to u32.max)

	type Screen
		export var clicks as Clicks

		static function create() returns Self
			return Self{clicks: 0}
		end 'create'
	end 'Screen'

	let messageDestroy = 0x0002 as CUint

	let messageButtonDown = 0x0201 as CUint

	let overlappedVisible = 0x10CF0000 as CUint32

	let useDefault = -2147483648 as CInt

	// Windows calls it for each message of the window.
	function onMessage(mutates win Win32 with Screen, window Window, kind CUint, wide CUint64, long CInt64) returns CInt64
		if kind == messageDestroy 'over'
			try win.PostQuitMessage(0) otherwise ignore
			return 0
		end 'over'
		if kind == messageButtonDown 'click'
			win.app.clicks = try win.app.clicks + 1 otherwise win.app.clicks
		end 'click'
		return try win.DefWindowProcW(window, kind: kind, wide: wide, long: long) otherwise 0
	end 'onMessage'

	function runWindow(mutates win Win32 with Screen, consumes procedure ForeignPointer) throws ForeignError
		let name = WideText.from("maxon")
		_ = try win.RegisterClassW(WindowClass.of(procedure, name: name))
		let window = try win.CreateWindowExW(0, class: name, title: name, style: overlappedVisible, x: useDefault, y: 0, width: 640, height: 480, parent: ForeignMaybeNull.null, menu: ForeignPointer.none, instance: ForeignPointer.none, parameter: ForeignPointer.none)
		window.abandon() // Windows destroys it when its user closes it
		while true 'messages'
			var message = Message.empty()
			let more = try win.GetMessageW(message, window: ForeignMaybeNull.null, first: 0, last: 0)
			if more <= 0 then break
			_ = try win.DispatchMessageW(message) // onMessage runs in here
		end 'messages'
	end 'runWindow'

	function show(mutates win Win32 with Screen) throws ForeignError
		let procedure = try win.keep(onMessage)
		try runWindow(win, procedure: procedure.pointer()) otherwise (e) 'failed'
			try win.release(procedure)
			throw e
		end 'failed'
		try win.release(procedure)
	end 'show'
#endif

function main() returns ExitCode
	#if os(Windows)
		var win = try Win32.open(Screen.create()) otherwise return 1
		try show(win) otherwise (e) 'failed'
			print("the window failed: {e}\n")
		end 'failed'
		print("{win.app.clicks} clicks\n")
		win.close()
	#endif
	return 0
end 'main'
```

**What may be kept** is a function by its name, or a closure written in the call of `keep`. `keep` takes the function over, so
the closure owns what it captured, and one that borrows is **E3925**. C may call it during any later call of the value, or `serve`, whoever makes
that call, a message of a service among them. So a kept function is held to a message's rules where it is kept: it waits on no other party
(**E3210**), what it sends names a backlog policy (**E3957**), and it calls nothing that the check cannot see. Such a call, and a
function value whose function the check does not know, a parameter for one, is **E3221**.

**A `Kept` has one owner.** It is moved and never copied, and only `release` ends it, by the library value that kept the function: one
that is left over is **E3919**. `keep(f)` gives a `Kept` of the type that `f` has, so a field or a parameter that is declared `Kept with
Procedure` takes `keep(onMessage as Procedure)`. A foreign type has no field of one (**E3935**): the `Kept` lies beside the library value,
in a variable or in a record that owns it. `release` ends the `Kept` also where it fails: with `pointerOfAnother` where another
value kept the function, which stays kept there until that value closes. On a worker that has died it frees the function and does not fail.
`close` ends every function that is still kept, but no `Kept`: release each before you close the value, since nothing can afterwards.
A function may be released while it runs: C may not call it from then on, and what it captured is dropped when its last run returns.

**C calls only what it was given.** A call by the address of a function that was released, or that was given for one call that has
returned, ends the worker, and the call that C ran in fails with `callbackEnded`. A value gives C at most **1,024** functions at a
time. A function that captures nothing takes one place, however often it is given, and it holds the place until the value closes. A closure
that captures takes one for each time it is given or kept, until its call returns or it is released. The places of these are given again,
the longest free first, so C reaches another closure by an old address only once all the others have been used. With none left, `keep` or the
call fails with `callbacksFull`, and C is not called.

**C calls the program back while a call of C runs**, on the thread of that call or on [one that C started](#threads-that-c-starts),
and a call of C returns only after each function that was called during it on the same thread. What breaks this ends the
worker, and the call that C
ran in fails with `protocolBroken`:

- a `longjmp` past a function of the program's, or the end of the thread that called one before it has returned to C;
- on Linux and macOS a call from a handler of a signal that came while no code of C's ran on its thread, as while C waits for a
  function of the program's;
- a call of C that returns while a function that was called during it on the same thread still waits, or that returns on another
  thread than it was called on.

An exception of C's goes no further than the function of the program's that C called, even where C would catch it further out. It is
then one that nothing catches:

- On Linux and macOS the language that threw it is told so. C++ and Objective-C call their terminate handler, which writes the
  exception's text and ends the worker by `abort`: the call that it was thrown in fails with `crashed(6)`. A handler that the library has
  set may end it in another way, as by `exit(3)`, for which the call fails with `exited(3)`. Code that raises an exception by
  `_Unwind_RaiseException` itself gets that function's answer, and where it goes on, so does the call.
- On Windows the exception ends the worker, and the call that it was thrown in fails with its code: `crashed(0xE06D7363)` for one of
  C++, and `exited(1722)` for a `RaiseException(1722, ...)`. Only where C++ built with `/EHa` would take a fault or such an exception by a
  `catch (...)` further out does the call fail with `protocolBroken`.

However C's process ends, by a fault, `abort`, `exit`, a kill or such an exception, the call in which it ends says how, as it does where C waits for
no function of the program's. Each call around that one fails with `ended`.

Where C jumps out of a call that a function of the program's made, by `longjmp` for example, and then calls back again, the function may
run again for each such call before the worker is ended. No answer of C's is taken, and the call that C left fails with `protocolBroken`.

A handler of a signal may call the program where the signal came while C ran, on whatever stack it runs. In a process that C made by `fork`
or `vfork` there is no program to answer: a call of one of its functions ends that process, with 0, and the worker goes on.

**Fibers** of a thread may call the program, each while a function that another one called waits: a library that runs its work on fibers
needs nothing more. The functions of the program are answered in the order of one stack, the last one called first, whichever fiber
each was called on. So a fiber on which a function waits may be left for others and must be gone back to, and the function answered, before the
call around it returns. A call that returns first, as after the fiber was deleted or was left for good, fails with `protocolBroken`. A
fiber that comes to its end ends its thread, as Windows has it, and with the thread the worker: the call fails with `exited`. `lastError`
is that of the fiber on which C returned. On Linux and macOS a stack that C switches to by itself, as with `swapcontext`, is such a fiber.

### Threads That C Starts

A library may start threads of its own, and each of them calls the program as the thread of a call does, on every
[target of a foreign type](#targets-of-a-foreign-type). The function runs in the program, on the green thread that makes the
call of C, whichever thread of C's called.

- **A callback is answered while the program waits for C**, in a call or a [`serve`](#serving-the-threads-of-c). The callbacks of several threads are
  answered one at a time, in the order in which the threads called: a function runs until it returns or makes a call of C of
  its own, during which another thread's callback may be answered. A thread that calls at another time
  waits in C for the next of these.
- **A call of C that such a function makes runs on the thread that called back.** `errno`, and on Windows `GetLastError`, are
  each thread's own, and a callback leaves them as the thread had them.
- **A call of C returns to the program** once the functions that threads called before C came back have returned.
- **A function that changes what it captured is not entered while it runs**, by another thread either, which could enter only during a
  call of C that the function makes: the worker ends, that call fails with `protocolBroken`, and the program's call around it with
  `ended`. Where several threads of a library call such a function, give C one that changes no
  capture and keeps its state in the fields of the library value, or have the C library hold a lock of its own around the
  call.
- **At most 1,023 threads that C started call the program at once**, those that wait for their turn among them. One more ends
  the worker, and the call fails with `tooLarge`, whose text says so.
- **A thread that leaves a function of the program's**, by a `longjmp` past it, or by ending before the
  function has returned to C, in a call that the function made or not, ends the worker with `protocolBroken`. A leave that unwinds the
  stack is seen at once. Any other is seen once the thread calls back from a place on its stack that lies over what it left, as the call
  on that thread returns, or as the thread ends by `pthread_exit`, `ExitThread`, a cancel or the return of its function. Until then the
  function may run again at each call, and a thread that calls back from deeper frames may go on so until a [deadline](#deadlines) or an
  [ender](#enders) ends it. Nothing tells the rest from a thread that is still at work: one that
  jumps out, lives on and calls no more, one that ends itself on Linux by the bare system call `exit`, and one that
  `TerminateThread` ends on Windows. The call then waits until a deadline or an ender ends it.
- **A real-time thread may call.** Its callback takes no lock but the order of the callbacks, and takes no memory from the
  heap for the first seven callbacks of the thread that lie one within another. It waits for as long as the program makes no
  call and for as long as the callbacks before it take, so no time is promised.
- **`close` answers no callback that waits.** An exit handler of the library that waits for a thread which does, as a join of
  it, never ends: the close then takes 5 seconds and ends the worker by force, and what C had not yet written out is lost.
  Stop a library's threads before the value's `close`.
- **A thread that calls while it holds a lock of C's own library** can stop the worker: the loader's, as in `DllMain` or in a
  function that `dl_iterate_phdr` calls, or the allocator's. The thread whose turn it is may need that lock before this one
  gets its turn. A deadline or an ender ends such a call.

### Serving the Threads of C

`value.serve(deadline)` is for the time in which the program has nothing to ask of C. It takes `mutates self`, can fail
with `ForeignError`, so it takes `try`, and gives nothing: what was done is what the program's functions did, as to the
fields of the library value. The deadline is a [`WaitDeadline`](STDLIB_REFERENCE.md#waitdeadline).

- **It waits** while no thread of C's calls back, and answers each callback as it comes.
- **It returns** once it has answered what was waiting: a callback, and those that waited as that one's answer was given.
  A thread that calls back again at once is answered later, so threads that never pause do not hold it. A thread that calls
  back while a function that the `serve` runs calls C is answered during that call.
- **At its deadline it returns** though nothing came. Where nothing was answered by then, it first answers what waits at
  that moment, and a function that runs as the deadline passes runs to its end. With `WaitDeadline.none` it waits until
  there was something to answer. The worker keeps this time: one that does not, as while the system holds it stopped, is ended once the
  `serve` has waited for it for 5 seconds more, and the `serve` fails with `deadlinePassed`.
- **It is no call of C.** The value's [deadline](#deadlines) does not bound it, and [`lastError`](#the-last-error-of-c)
  stays that of the last call.
- **It fails as a call does**: with `crashed` or `exited` where the worker dies during it or has died since the last call,
  with `ended` where an [ender](#enders) ends it or the worker is known to have ended, and with the error of a callback that
  does not fit.
- **A function that C calls may serve** too, and the call of C that it runs in goes on after it.
- **A message of a service may serve**, as it may call C: it holds its service while it waits. That is no **E3221**, which
  is for a wait on a reply or on another service.

A library value whose C was given no function has nothing to answer: its `serve` returns at its deadline, and with
`WaitDeadline.none` only an [ender](#enders) or the end of the worker ends it.

This program has three threads of the system's own report in, and serves until each has:

```maxon
#if os(Windows)
	let threadLibrary = "kernel32.dll"
#elseif os(macOS)
	let threadLibrary = "/usr/lib/libSystem.B.dylib"
#else
	let threadLibrary = "libc.so.6"
#endif

typealias Reports = int(0 to 100)

let threads = 3 as Reports

#if os(Windows)
	typealias Work = function(mutates Pool, ForeignPointer) returns CUint32

	foreign type Pool has library threadLibrary
		export var reports as Reports
		foreign function CreateThread(attributes ForeignPointer, stackSize CSize, start ForeignPointer, argument ForeignPointer, flags CUint32, id ForeignPointer) returns ForeignPointer
		foreign function CloseHandle(handle ForeignPointer) returns CInt

		function start(mutates self, work ForeignPointer) throws ForeignError
			let thread = try self.CreateThread(ForeignPointer.none, stackSize: 0, start: work, argument: ForeignPointer.none, flags: 0, id: ForeignPointer.none)
			if thread == ForeignPointer.none then panic("no thread was started")
			_ = try self.CloseHandle(thread)
		end 'start'
	end 'Pool'

	// A thread of C's calls it.
	function work(mutates pool Pool, argument ForeignPointer) returns CUint32
		pool.reports = try pool.reports + 1 otherwise pool.reports
		return 0
	end 'work'
#elseif os(Linux) or os(macOS)
	typealias Work = function(mutates Pool, ForeignPointer) returns ForeignPointer

	foreign type Pool has library threadLibrary
		export var reports as Reports
		foreign function pthread_create(mutates thread CUlong, attributes ForeignPointer, start ForeignPointer, argument ForeignPointer) returns CInt
		foreign function pthread_detach(thread CUlong) returns CInt

		function start(mutates self, work ForeignPointer) throws ForeignError
			var thread = 0 as CUlong
			let refused = try self.pthread_create(thread, attributes: ForeignPointer.none, start: work, argument: ForeignPointer.none)
			if refused != 0 then panic("no thread was started: error {refused}")
			_ = try self.pthread_detach(thread)
		end 'start'
	end 'Pool'

	// A thread of C's calls it.
	function work(mutates pool Pool, argument ForeignPointer) returns ForeignPointer
		pool.reports = try pool.reports + 1 otherwise pool.reports
		return ForeignPointer.none
	end 'work'
#endif

#if os(Windows) or os(Linux) or os(macOS)
	function gather(mutates pool Pool, work ForeignPointer) throws ForeignError
		for _ in 0 upto threads 'starting'
			try pool.start(work)
		end 'starting'
		while pool.reports < threads 'serving'
			try pool.serve(WaitDeadline.within(1000))
		end 'serving'
	end 'gather'

	function run(mutates pool Pool) throws ForeignError
		let kept = try pool.keep(work)
		try gather(pool, work: kept.pointer()) otherwise (failure) 'failed'
			try pool.release(kept)
			throw failure
		end 'failed'
		try pool.release(kept)
	end 'run'
#endif

function main() returns ExitCode
	#if os(Windows) or os(Linux) or os(macOS)
		var pool = try Pool.open(0) otherwise return 1
		try run(pool) otherwise (failure) 'failed'
			print("{failure}\n")
		end 'failed'
		print("{pool.reports}\n") // 3
		pool.close()
	#endif
	return 0
end 'main'
```

A thread may call back before the call that started it returns, so the loop may have less to serve than there are threads,
or nothing.

### Errors of a Call

Every foreign function can fail with `ForeignError`, so a call without `try` is **E3057**, and so can `keep`, `release`, `serve`, `missingFunctions` and the
members about [memory that C keeps](#memory-that-c-keeps). `open`
fails with `ForeignOpenError`. `close` and `lastError` cannot fail. Where an error names a C function, it names it as the
library does, by the symbol of its declaration.

| `ForeignError` | When |
|----------------|------|
| `crashed(code)` | a fault ended the worker during the call, such as an access violation, a stack overflow or a corrupt heap, or on Linux and macOS any signal did |
| `exited(code)` | the library ended the worker during the call, by `exit`, by ending the process itself or by ending the thread of the call |
| `ended` | the worker had already died, so no call was made; also a call of C during which an [ender](#enders) ended the worker, or a function that it called made a call that ended it |
| `nullPointer(function)` | C gave null where the declaration has no `ForeignMaybeNull`: a `String` result, or a foreign pointer that it returned; where it gave null to a [function that it calls](#functions-that-c-calls), the name is that function's type's and the worker is ended; or `readMemory` was given `ForeignPointer.none`, or [`taking`](#an-address-that-c-may-leave-null) was, and then the name is `Name.taking` |
| `textHoldsZero` | a text the call lends, by itself or in a record, holds a zero, so C was not called |
| `tooLarge(function)` | the arguments of the call with what they point at, or the text it returns, are more than the 1 GiB that a call can pass, or the system refused the memory for them or for the table of the functions that C may call, which macOS does not do; where it is the returned text, C has already run; where it is what C gave a function that it calls, the worker is ended; or `allocate`, `writeBlock`, `readBlock` or `readMemory` was given more bytes than that, or `allocate` more than C's allocator gives; or more than 1,023 [threads that C started](#threads-that-c-starts) called the program at once, which the text says after the function's name, and the worker is ended |
| `outOfRange(function)` | a number that C returned or wrote is outside its type's range; for one that C gave a function that it calls, the name is that function's type's and the worker is ended; or `writeBlock` or `readBlock` reaches past the end of the block |
| `pointerOfAnother(function)` | a pointer that the call passes belongs to another foreign value, or to one that was opened before this one, so C was not called; or `release` was given what another value keeps, or `freeBlock`, `writeBlock`, `readBlock` or `readMemory` a block or a pointer of another's; or a function that C calls gave such a pointer, and then the name is that function's type's and the worker is ended |
| `callbackEnded(function)` | C called a function that was released, or that was given for one call that has returned; the name is that of the function's type, and the worker is ended |
| `protocolBroken` | C called the program while no code of C's ran on its thread, left a function of the program's by a `longjmp`, ended a thread within a call that such a function made, ended a call while a function that was called later on its thread waited on another fiber, or on another thread than it was called on, or called one that changes what it captured while it ran; the worker is ended. [Threads That C Starts](#threads-that-c-starts) says when a leave is seen |
| `callbacksFull(function)` | the value has given C as many functions as it can, 1,024, so C was not called |
| `deadlinePassed` | the request spent the value's [deadline](#deadlines), or the worker did not end a [`serve`](#serving-the-threads-of-c) within 5 seconds of its time, and the worker was ended |

`code` says how the worker's process ended:

| | On Windows | On Linux and macOS |
|---|---|---|
| `crashed(code)` | the exit code of the process, from `0xC0000000` to `0xCFFFFFFF`, `0x80000001` to `0x80000004`, or `0xE06D7363`, a C++ exception | the number of the signal that ended it: 11 for a bad address (on macOS 10 for a write to a constant), 6 for `abort` |
| `exited(code)` | any other exit code | the code that was given to `exit`, 0 to 255 |

On macOS `crashed(4)` is an illegal instruction, which is also what a floating-point trap that C turned on raises.
`crashed(9)` is a kill, which macOS sends to a process that runs a page of code that does not match its
[signature](#how-a-library-is-found), and to one that it ends for want of memory.

The program also checks every reply of the worker, and ends a worker that writes a malformed one: the call fails with
`crashed`, and the code is `0xC000003E` on Windows and 9 on Linux and macOS.

A call that fails after C has run gives none of the pointers that C made. A function that writes a pointer through a
parameter and also fails with `outOfRange` leaves C's object in the worker, where `close` ends it.

The worker runs each call on one thread of its own, and ends when that thread does, whatever other threads
the library has. A call that a function of the program's makes for a [thread that C started](#threads-that-c-starts) runs on that one
instead, and fails with `protocolBroken` where it ends during the call. C may end the worker's own thread
alone: by `ExitThread` or a fiber that comes to its end on Windows, by `pthread_exit` or the system call `exit` on Linux, by
`pthread_exit` or `pthread_cancel` on macOS. The call on it then fails with `exited`, and `code` is what the thread ended with, which is 0
after a `pthread_exit` or a cancel. On macOS the library's other threads get a second to end first; one that calls `exit` with another code
later than that does not change the 0, and what C's streams still hold is lost where a thread goes on, an idle one of a dispatch queue
among them ([What Is Isolated](#what-is-isolated) has the ends that are not seen there). On Linux it is also 0 where the
library has made its process undumpable (`prctl` with `PR_SET_DUMPABLE`), whose codes the system hides. A library that executes another
program, from any of its threads, puts that program in the worker's place, and `code` is what the program exits with.

The call during which the worker dies fails with `crashed` or `exited`, with `deadlinePassed` where its [deadline](#deadlines)
ended it, or with `ended` where an [ender](#enders) did, and every later call with `ended`. A worker that
dies between two calls is found by the next one, which fails as the call during which it died would. A dead worker is
never started again: the value still has to be closed, and `open` makes another.

| `ForeignOpenError` | When |
|--------------------|------|
| `libraryNotFound(name, reason)` | a library of the type could not be loaded; `name` is as the program wrote it, and `reason` names the places where the runtime looked for the library itself, with why it did not open there, and holds what the system's loader said |
| `symbolNotFound(name)` | no library of the type has a function of this name, or, where a static library of the type uses the name, neither one of the type's dynamic libraries nor the system has it |
| `workerNotStarted(reason)` | the worker could not be started, it died while it loaded a library, looked up a function or started the static libraries of the type, or the system refused what they need; on Linux also where a library of the system's that they use cannot be loaded, and the reason is then the loader's text |

A failed `open` gives no value, so there is nothing to close.

```maxon
#if os(Windows)
	let cLibrary = "ucrtbase.dll"
#elseif os(macOS)
	let cLibrary = "/usr/lib/libSystem.B.dylib"
#else
	let cLibrary = "libc.so.6"
#endif

#if os(Windows) or os(Linux) or os(macOS)
	foreign type Runtime has library cLibrary
		foreign function exit(code CInt)
		foreign function abs(n CInt) returns CInt
	end 'Runtime'

	function report(failure ForeignError)
		match failure 'failure'
			crashed(code) then print("crashed {code}\n")
			exited(code) then print("exited {code}\n")
			ended then print("ended\n")
			nullPointer(name) then print("{name} returned null\n")
			tooLarge(name) then print("{name} passes too much\n")
			outOfRange(name) then print("{name} gave a wrong value\n")
			textHoldsZero then print("a zero in a text\n")
			pointerOfAnother(name) then print("{name} was given another worker's pointer\n")
			callbackEnded(name) then print("C called {name}, which had ended\n")
			protocolBroken then print("C left a call in no way that C returns\n")
			callbacksFull(name) then print("{name} was given too many functions\n")
			deadlinePassed then print("C took too long\n")
		end 'failure'
	end 'report'
#endif

function main() returns ExitCode
	#if os(Windows) or os(Linux) or os(macOS)
		var runtime = try Runtime.open() otherwise (failure) 'unopened'
			match failure 'why'
				libraryNotFound(name, reason) then print("{name}: {reason}\n")
				symbolNotFound(name) then print("no function {name}\n")
				workerNotStarted(reason) then print("no worker: {reason}\n")
			end 'why'
			return 1
		end 'unopened'
		try runtime.exit(7) otherwise (failure) 'left'
			report(failure) // exited 7
		end 'left'
		let distance = try runtime.abs(-5) otherwise (failure) 'gone'
			report(failure) // ended
			runtime.close()
			return 0
		end 'gone'
		print("{distance}\n")
		runtime.close()
	#endif
	return 0
end 'main'
```

### Deadlines

A call of a C function takes as long as C takes, so C that hangs holds its caller. `value.setDeadline(deadline)` sets how long
each later request of the value may take, as a [`WaitDeadline`](STDLIB_REFERENCE.md#waitdeadline):
`WaitDeadline.within(ms)`, or `WaitDeadline.none`, which a value has from its `open`. It takes `mutates self`, cannot fail and
asks the worker nothing. It holds for each request that begins after it.

```maxon
#if os(Windows)
	foreign type Sleeper has library "kernel32.dll"
		foreign function Sleep(milliseconds CUint32)

		function sleepsAMinute(mutates self) throws ForeignError
			try self.Sleep(60000)
		end 'sleepsAMinute'
	end 'Sleeper'
#elseif os(Linux) or os(macOS)
	#if os(macOS)
		let cLibrary = "/usr/lib/libSystem.B.dylib"
	#else
		let cLibrary = "libc.so.6"
	#endif

	foreign type Sleeper has library cLibrary
		foreign function sleep(seconds CUint32) returns CUint32

		function sleepsAMinute(mutates self) throws ForeignError
			_ = try self.sleep(60)
		end 'sleepsAMinute'
	end 'Sleeper'
#endif

function main() returns ExitCode
	#if os(Windows) or os(Linux) or os(macOS)
		var sleeper = try Sleeper.open() otherwise return 1
		sleeper.setDeadline(WaitDeadline.within(100))
		try sleeper.sleepsAMinute() otherwise (failure) 'late'
			print("{failure}\n") // deadlinePassed
		end 'late'
		sleeper.close()
	#endif
	return 0
end 'main'
```

A request that has spent its deadline fails with `deadlinePassed`, and its worker is ended by force: what C had not yet written
out is lost, and every later call of the value fails with `ended`. `close` the value, and `open` another to go on.

- **Which requests keep to it**: a call of a C function, `allocate`, `freeBlock`, `writeBlock`, `readBlock`, `readMemory` and
  `missingFunctions`, each with the whole of it. `missingFunctions` asks for each function that the type declares by a request of its own,
  and each of these has the whole of it. `open` comes before one can be set, a `serve` has a time of its own, and `close`
  has its 5 seconds.
- **What counts** is all the time in which the request waits for C, however quickly C calls the program back, on the clock that
  [`Clock`](STDLIB_REFERENCE.md#clock) reads, which a change of the date does not move.
- **The program's own functions do not count.** While a [function that C calls](#functions-that-c-calls) runs, the deadline of
  the call that C runs in stands still, however long the function takes and whatever it waits for.
- **A function that C asks for as the time runs out still runs**, once. After it the call takes C's return alone, so a library
  that calls back without a pause ends at its deadline.
- **A request that such a function makes has a deadline of its own**: the whole of the time that its value has as it begins.
  Where such a request of the same value passes it, it fails with `deadlinePassed`, and the calls of C around it with `ended`.

A request fails with `deadlinePassed` once its worker has ended, and waits 5 seconds at the most for that end after the deadline. A
worker that the system holds in a call of its own, as in a read of a drive that does not answer, goes when the system lets it.

### Enders

`value.ender()` gives a `ForeignEnder`, by which another green thread ends a value's worker while the value's own waits for C, as
a service that keeps the time, or that a user's cancel reaches, does. It is a small value of its own: `clone()` copies it, a
message of a [service](#services--spawn) may carry it, and it holds nothing of the value, which may be lent and closed as ever. It is no
argument of a C function and no field of what C is given (**E3934**). `ender()` only borrows the value, cannot fail and asks the
worker nothing.

`ender.end()` ends the worker by force: what C had not yet written out is lost. It returns nothing, cannot fail and waits for
nothing, so a [message](#holders-never-wait) may call it. It does nothing where an ender has ended the worker already, and after
the value's `close`.

```maxon
#if os(Windows)
	foreign type Sleeper has library "kernel32.dll"
		foreign function Sleep(milliseconds CUint32)

		function sleepsAMinute(mutates self) throws ForeignError
			try self.Sleep(60000)
		end 'sleepsAMinute'
	end 'Sleeper'
#elseif os(Linux) or os(macOS)
	#if os(macOS)
		let cLibrary = "/usr/lib/libSystem.B.dylib"
	#else
		let cLibrary = "libc.so.6"
	#endif

	foreign type Sleeper has library cLibrary
		foreign function sleep(seconds CUint32) returns CUint32

		function sleepsAMinute(mutates self) throws ForeignError
			_ = try self.sleep(60)
		end 'sleepsAMinute'
	end 'Sleeper'
#endif

service Canceller has stopPolicy Drain
	static function create() returns Self
		return Self{}
	end 'create'

	export function cancelAfter(pause Milliseconds, consumes ender ForeignEnder)
		sleep(pause)
		ender.end()
	end 'cancelAfter'
end 'Canceller'

function main() returns ExitCode
	#if os(Windows) or os(Linux) or os(macOS)
		var sleeper = try Sleeper.open() otherwise return 1
		let canceller = spawn Canceller.create()
		try canceller.cancelAfter(100, ender: sleeper.ender()) otherwise panic("the service has stopped")
		try sleeper.sleepsAMinute() otherwise (failure) 'cancelled'
			print("{failure}\n") // ended
		end 'cancelled'
		canceller.stop()
		sleeper.close()
	#endif
	return 0
end 'main'
```

- **A call of C that the worker runs fails with `ended`**, as does a [`serve`](#serving-the-threads-of-c) that waits, and the
  value has ended: `close` it, and `open` another to go on.
- **`end()` waits for nothing**, so a call made right after it, or one whose reply was there already, may still give its result,
  and the calls after it fail with `ended`.
- **A worker that C had crashed first says `crashed`**, and one that had exited says `exited`: the call is told how the worker
  ended.
- **While a [function that C calls](#functions-that-c-calls) runs**, the function runs to its end, its calls of C fail with
  `ended`, and then so does the call that C runs in.
- **A deadline and an ender may meet.** The call says what it finds first: `deadlinePassed` where its own
  [deadline](#deadlines) passed first, and else `ended`.
- **A worker that the system holds in a call of its own**, as in a read of a drive that does not answer, goes when the system
  lets it, and the call that waits for it waits until then.

### Debugging C

The C code of a value runs in the worker's process, so a debugger of C attaches to that and not to the program.
`value.workerId()` gives its id, a `Pid`:

```maxon
foreign type Crt has library "ucrtbase.dll"
	foreign function abs(n CInt) returns CInt
end 'Crt'

function main() returns ExitCode
	var crt = try Crt.open() otherwise panic("no worker")
	print("attach a debugger of C to the process {crt.workerId()}\n")
	_ = try crt.abs(-3) otherwise panic("the call failed")
	crt.close()
	return 0
end 'main'
```

`workerId()` only borrows the value, cannot fail and asks the worker nothing. After the worker's end it gives the id that the
process had, which the system may give to another process once the value is closed. A debugger that holds the worker stops the
time of no call: a [deadline](#deadlines) that passes meanwhile ends the worker.

**Attaching a C debugger.** Start the program with `MAXON_FOREIGN_DEBUGGER` set to the name of the foreign type, as its
declaration writes it. Each worker of that type then waits, before any library that the type names is loaded, and the `open`
with it, while the program says which process to attach to:

```text
$ MAXON_FOREIGN_DEBUGGER=Libc ./program
Libc: the worker, process 4242, waits for a debugger (MAXON_FOREIGN_DEBUGGER)
```

The worker looks for a debugger several times a second and goes on by itself once it sees one. These debuggers stop the worker as
they attach, so a breakpoint that is set then, before the worker runs on, also stops in what the library does as it is loaded:

| Debugger | 1. Attach | 2. Set a breakpoint in a library that is yet to be loaded | 3. Go on |
|----------|-----------|-----------------------------------------------------------|----------|
| lldb | `lldb -p 4242` | `breakpoint set --name parse_line` | `continue` |
| gdb | `gdb -p 4242` | `set breakpoint pending on`, then `break parse_line` | `continue` |
| WinDbg | `windbg -p 4242` | `bu parser!parse_line` | `g` |

In Visual Studio set the breakpoint first, by Debug, New Breakpoint, Function Breakpoint, and then attach to the process 4242 by
Debug, Attach to Process, with the kind of code left to Visual Studio: the worker may run on as soon as it is attached to.

These are commands of other programs, which their manuals describe and which may change with them. The row of WinDbg is taken from
its manual alone.

- The wait has no limit of time, and ends with the program: one that ends or is killed leaves no worker behind. Where standard
  error is closed, the worker waits all the same and nothing says so.
- A debugger that attaches and leaves again before the worker has run on may go unseen. The worker then still waits, without
  a new line, and a debugger can attach again.
- Every `open` of the type waits. Where two modules each declare a foreign type of the name, those of both do. A name that no
  foreign type has does nothing.
- The program's own clocks go on. While the debugger holds the worker, a [deadline](#deadlines) that passes ends it, and
  `close` ends a worker that does not answer within 5 seconds.
- A program that this one starts inherits the variable, unless it is given another environment.
- On Linux and macOS a program that is set-user-ID or set-group-ID, or on Linux has file capabilities, does not obey the variable
  where that gives it other rights than who started it has. The programs that it starts inherit the variable and may obey it.
- **On Linux** the worker lets any process of the same user attach while it waits, also where the system lets only a process's
  parent do so (Yama's `ptrace_scope` of 1), and no longer once a debugger is attached. Detached, a debugger needs that right of the
  system to attach again. Where only an administrator may attach (`ptrace_scope` of 2) the debugger has to run as one, and
  where nobody may (`ptrace_scope` of 3) the worker waits until its program ends. A debugger outside of the worker's container is
  not seen.
- **On macOS** a program that is signed with the hardened runtime lets a debugger attach only with the entitlement
  `com.apple.security.get-task-allow`.

A green thread that waits for C is listed with the call that it waits in, `waits for a foreign call of Libc.qsort`, the names
of the type and of the member as the program declares them: in the [dump of a program that hangs](CLI_REFERENCE.md#stack-traces),
and by the `threads` of `maxon debug`.

### The Last Error of C

`value.lastError()` gives a `ForeignLastError`: what C's `errno` was right after the last call that C returned from, as
its field `errno`, a `CInt`. It calls nothing, needs no `try` and does not wait. `errno` is cleared before each call.
A method that a [hint](#what-a-function-writes) with `success:` writes may call its `endsWith:` function before it throws,
and `lastError` then gives what that call left.

On Windows it also has `windowsError`, a `CUint32`, as `GetLastError` was then. `windowsError` exists on Windows alone: a
program that reads it elsewhere does not compile. `GetLastError` is not cleared before a call, so read `windowsError`
only where the function's result says that it failed.

On Windows `errno` is that of `ucrtbase.dll`. A library that has a C runtime of its own, linked into it or `msvcrt.dll`,
sets that runtime's `errno`, which `lastError` does not see: it gives such a library's `GetLastError`, and no `errno`.

```maxon
#if os(Windows)
	let cLibrary = "ucrtbase.dll"
#elseif os(macOS)
	let cLibrary = "/usr/lib/libSystem.B.dylib"
#else
	let cLibrary = "libc.so.6"
#endif

#if os(Windows) or os(Linux) or os(macOS)
	foreign type Numbers has library cLibrary
		foreign function strtol(text String, rest ForeignPointer, base CInt) returns CLong
	end 'Numbers'
#endif

#if os(Windows)
	foreign type Errors has library "kernel32.dll"
		foreign function SetLastError(code CUint32)
	end 'Errors'
#endif

function main() returns ExitCode
	#if os(Windows) or os(Linux) or os(macOS)
		var numbers = try Numbers.open() otherwise return 1
		let big = try numbers.strtol("99999999999999999999", rest: ForeignPointer.none, base: 10) otherwise 0
		print("{big} {numbers.lastError().errno}\n") // the largest long, and 34: out of range
		numbers.close()
	#endif
	#if os(Windows)
		var errors = try Errors.open() otherwise return 1
		try errors.SetLastError(5) otherwise ignore
		print("{errors.lastError().windowsError}\n") // 5
		errors.close()
	#endif
	return 0
end 'main'
```

### How a Library Is Found

The worker gives the name of each dynamic library to the system's loader, so a library is found as any program of the
system finds one, save that on macOS the worker looks in the program's directory itself. The current directory and the
environment are those that the program has at `open`, a `PATH`, an `LD_LIBRARY_PATH` or a `DYLD_LIBRARY_PATH` that the
program has changed among them. A later change does not reach the worker. A [static library](#static-libraries) is not
looked for so: the build reads its file.

**On Windows** the loader is `LoadLibraryExW`, with no flags, so a library is found as `LoadLibraryW` finds it. Windows
looks in the program's directory, the system directories, the Windows directory, the current directory and the
directories of `PATH`, in that order. Its redirections and known libraries apply, and it adds `.dll` to a name that has
no ending. A path is taken as Windows takes it.

So **the current directory and `PATH` are searched**. A program that must have one certain library names it by its
absolute path. The libraries that this one needs are still found by the order above, which does not include its
directory.

The bare name `ucrtbase.dll` is always the system's: the worker has loaded it for itself, and Windows answers a bare name
with the library of that name that is loaded. A copy of your own is named by its path.

**On Linux and macOS** the loader is `dlopen`, with `RTLD_NOW` and `RTLD_LOCAL`: every symbol that a library needs is bound
as it is loaded, so a library that takes a symbol from another one must name that one among those it needs.

- A name with a `/` is a path, from the current directory where it is relative.
- Nothing is added to a name. It is the file's whole name, with its version, as `libm.so.6`.
- The program's directory is that of the executable's file: a program started through a symbolic link finds what lies
  beside the file.

**On Linux** a name with no `/` is looked for in the directories of `LD_LIBRARY_PATH`, then in **the program's own
directory**, then in the loader's cache and the system directories. The current directory is not searched, and neither is
`PATH`.

- A file beside the program that cannot be read, or a link there that leads nowhere, is passed over, and the search goes
  on.
- **A shipped library that needs another** that is shipped beside it carries a search path of its own: link it with
  `-Wl,-rpath,'$ORIGIN'`. musl's loader searches the program's directory for it too, glibc's does not. Without either,
  `open` fails with `libraryNotFound`, whose reason names the library that is missing.
- **The C library** of the worker is found by the same order, so do not ship a file beside the program under one of the
  names `libc.so.6`, `libdl.so.2` and `libpthread.so.0`: glibc would take it for the system's.

A library must be built for the system's C library, glibc or musl, and for the program's processor.

**On macOS** a name with no `/` is looked for in this order, and `PATH` is not searched:

1. the directories of `DYLD_LIBRARY_PATH`;
2. **the program's own directory**;
3. **the current directory**, which comes before the system's libraries: a `libz.1.dylib` that lies where the program was
   started is loaded in place of the system's, so **name a system library by its path**, as `/usr/lib/libSystem.B.dylib`;
4. the system's libraries, then the directories of `DYLD_FALLBACK_LIBRARY_PATH`.

- **`DYLD_LIBRARY_PATH` comes before a path too**: a file in it with the path's last name is loaded in the path's place.
- Beside the program, a pipe, a directory or a socket that has the library's name gives `libraryNotFound` with the reason
  `<path> is not a file`, and any other file that cannot be loaded, or one that the system refuses to tell of, gives
  `libraryNotFound` too. Only where nothing is there, or a link to nothing, does the search go on.
- `/usr/local/lib` and Homebrew's directories are not searched: name a library that lies there by its path.
- "Beside the program" is the directory of the name that the program was started by, or of a name that its file still has
  if that one is gone.
- **A shipped library that needs another** that is shipped beside it names it `@loader_path/<file>`: build the second one
  with that as its `-install_name`. A bare name is not looked for beside the library that needs it.
- A library must be built for arm64.

**Signatures.** macOS, as it is set by default, refuses a library without a signature (`libraryNotFound`, whose reason says
so). It kills a worker that runs into a page of a library that does not match its signature: `open` fails with
`workerNotStarted`, or a call with `crashed(9)`. With System Integrity Protection off it may load both. A program that you
sign with the hardened runtime, as for notarisation, needs the entitlement
`com.apple.security.cs.disable-library-validation` to load a library that neither Apple nor the program's team signed, and
its worker takes no `DYLD_` variable and no relative path, so it searches no current directory.

```maxon
#if os(Windows)
	let sqlite = "C:\\tools\\sqlite\\sqlite3.dll"
#elseif os(macOS)
	let sqlite = "/opt/homebrew/opt/sqlite/lib/libsqlite3.dylib"
#else
	let sqlite = "/opt/sqlite/libsqlite3.so.0"
#endif

#if os(Windows) or os(Linux) or os(macOS)
	foreign type Sqlite has library sqlite
		foreign function sqlite3_libversion() returns String
	end 'Sqlite'
#endif
```

**The reason of `libraryNotFound`** says first what the program knows itself: that the library is not in its own directory, in
the current one or at the path that names it, or what is wrong with the file there. What the system's loader says of a file is
given in the loader's own words, for the loader alone knows where its variables, a path such as `$ORIGIN/lib/two.so` or
`@rpath/two.dylib` and the system's directories lead.

| Reason | The library |
|--------|-------------|
| `no such file in the program's directory (/app) or in the current directory (/work); the system finds none` | is in none of them, and the loader found no file in any place where it looks; Linux does not look in the current directory |
| `no such file in the program's directory (C:\app) or in the current directory (C:\work); the system finds none, or not all that it needs (os error 126)` | is in neither of them; Windows has one code for a library that is missing and for one that needs a missing one |
| `no such file at /work/lib/two.dylib` | is named by a path, and no file is there |
| `/app/two.so is built for x86, and the program for x64`, `C:\app\two.dll refused to start (os error 1114)` | is beside the program, and is refused there |
| `/app/two.dylib is not a file` | is a directory, a pipe or a socket |
| `no such file in the program's directory (/app); dlopen(two.dylib, 0x0006): tried: '/first/two.dylib' (...), ...` | was found and refused, which dyld says of each file |
| `libone.so: cannot open shared object file: No such file or directory` | needs `libone.so`, which the loader does not find |

The program looks at its directory and the current one again after the system refused, so a file that came or went meanwhile is told
as it is then.

### Static Libraries

A library's name that ends in `.lib` or `.a` is a static library: an archive of object files. The build reads it and links
what the program needs of it into the program's executable, so that nothing more is shipped. No C compiler and no other
linker is needed, and every host can build for every target that takes one. It is the way to ship C of your own, as the C
that makes [many small calls](#many-small-calls-made-one).

| Target | A static library holds | As |
|--------|------------------------|----|
| x64-windows | COFF objects for x64, as `cl`, `clang-cl` and `ml64` write them | `lib` and `llvm-lib` make it |
| x64-linux | ELF objects for x64 Linux, as `gcc` and `clang` write them with `-fPIC` | `ar rcs` and `llvm-ar rcs` make it |
| arm64-linux | ELF objects for arm64 Linux, the same | the same |
| arm64-macos | Mach-O objects for arm64 macOS, as `clang` writes them | `ar rcs` and `libtool -static` make it |

The ending of the name says that a library is static, and the file says what it holds, so a program with a library for each
of several targets chooses among them under `#if os(...)` and `#if arch(...)`. An array may name several static libraries, and
dynamic ones beside them, as `["glue.a", "legacy.a", "libz.so.1"]`. The static libraries of one type are linked as one: a member of
one may use what another defines and what a dynamic library exports.

**The file.** The name is a path of the target's system, from the directory of the source file that declares the type, also
where a constant of another file gives it, or a whole path:

| | A program for Windows | A program for Linux or macOS |
|---|---|---|
| parts the names | `/` or `\` | `/` |
| begins a whole path | a drive, as `C:/`, or a share | `/` |
| refused (**E3932**) | a path that rests on the working directory or the current drive, as `C:glue.lib` or `/glue.lib` | a name with a `\` in it, or one that begins with a drive, as `C:/glue.a` |

Every host reads a name the same way, so on a Windows host a whole path of Linux or macOS names no file. `.` and `..` are
taken out of the path before the file is looked for. No directory is searched for the file. A foreign type of a scriptlib
package names a library inside its package. A file that is not there or cannot be read is **E3932**, which gives the full
path. `build`, `check`, `lint` and the language server read the file and refuse it in the same words, and [`maxon safeffi
check`](CLI_REFERENCE.md#checking-foreign-declarations) looks the declared functions up in it. A build records the bytes that
it read: a library that changed links the program again, compiling no Maxon module.

**A program for one system** names its static library with no `#if` around it. `check` and `build` for another system or
processor refuse the file, and [`lint`](CLI_REFERENCE.md#commands) and `fix`, which judge every target that a program may run
on, take a target whose only wrong libraries are those of other targets, each of which some target takes, as one that the
program does not run on. A library that no target takes is an error. So `lint` is clean for such a program, but in two cases,
where a target refuses the name before it reads the file:

- a `\` in the name, which Linux and macOS refuse: a program for Windows writes `/` between the names;
- a whole path of Linux or macOS, as `/opt/legacy/legacy.a`, which Windows refuses: a program that names one declares the
  type, and uses it, under `#if os(Linux)` or `#if os(macOS)`.

**What is linked.** A member of a library is taken when it defines a name that is wanted: a declared function, or a name that
a member already taken uses, or, on Windows, asks for by `#pragma comment(linker, "/include:...")`. Of a member that is
taken, a COMDAT section that nothing refers to is left out, as `cl /O2` makes of each function, and on macOS a weak
definition; everything else is linked. A name that only code which is left out uses is not looked for. Where two static
libraries of an array define a name, the first of them gives it. The libraries of a foreign type that no code opens are
linked into the executable too.

On Windows a variable that a C file declares outside its functions with neither a value nor `extern`, as `int count;`, may be
defined in several files, and is one variable. Such a declaration takes no member, as with `link.exe`: a member that defines
the variable with a value, as `int count = 5;`, is left out where nothing else asks for it, and the variable starts at 0.
Give the variable its value in one file, and declare it `extern` in the others.

On Linux and macOS only a file built with `-fcommon` makes such a variable. It starts at the value that another member of the
type's static libraries gives it, whatever their order, as with GNU's linker and Apple's: that member is taken for the name.
It starts at 0 where no member gives one, and where only a function has the name, or on Linux a weak definition. A variable
of C's own library, as `optind`, that a file declares so is the static library's own and starts at 0: declare it `extern` to
have C's.

The static libraries of a program may take 1 GiB of memory, counted with the room that their alignments leave empty, and
those of one type at most 128 MiB of code on arm64, the reach of a branch. On macOS those of a program may have at most
16 MiB of call frames, and those of one type at most three personality routines together, as C++'s, that of C's attribute
`cleanup` and one more: name the libraries in two foreign types where there are more.

**C for Linux** is compiled with `-fPIC`. What `gcc` and `clang` write with it and their other default switches is linked, on
both processors, also what a distribution's `gcc` adds by itself: the checks of `_FORTIFY_SOURCE`, the protection of the
stack and of the control flow. Such an object needs no library named for them, but for `longjmp` and the `obstack` print
functions, whose checked forms need `-U_FORTIFY_SOURCE` or `libc.so.6` in the array. The default of an x64 `gcc` that makes
position-independent programs, `-fPIE`, is not enough, since such an object reads a variable of the C library, as `stdout`,
as if the program held it. On arm64 `-fpic` in place of `-fPIC` is refused.

**C for macOS** is compiled for arm64 with Apple's `clang` and its default switches. Compile it with
`-mmacosx-version-min=13.0`, the oldest macOS that a Maxon program is for, or with that of the oldest one that yours is for:
`clang` else takes the macOS that it runs on, and may call what an older one lacks. Of a universal archive the part for arm64
is read. Maxon has no target for x64 macOS, so a part for x64 is not used. Static libraries are tested on macOS 15 and 27,
and not on 13 and 14.

**What the C code gets on Windows.** A name that the code uses is looked for in this order:

1. what the C support library that comes with the compiler defines itself: the security cookie and the checks of `/GS`,
   `atexit`, `at_quick_exit` and `_onexit`, the pointers that `/guard:cf` and `/guard:xfg` call through (they pass each call on: the worker
   has no table of guarded calls), clang's helpers for 128-bit integers and `_Complex` numbers, what gives a thread its
   thread-local variables, what initializes a local `static` of C++ once, what `std::call_once` asks for, and what else
   the code of C++ calls that Visual C++ has in no DLL, as the algorithms of its standard library;
2. the static libraries of the type, in their order;
3. what the C support library has as another name of something: `__chkstk`, `_fltused`, the old names of Microsoft's
   `oldnames.lib` whose function `ucrtbase.dll` has with an underscore, as `strdup`, `stricmp`, `access` or `fileno`, and
   what Visual C++ has in no DLL: the forms of `operator new` and `delete`, of which a library's own take their place, and
   what `type_info` asks for;
4. what `ucrtbase.dll`, `kernel32.dll` and `ntdll.dll` export, by a list of their names that ships with the compiler: the C
   standard library, and the functions of Windows that these have;
5. the dynamic libraries that the type names, which are asked when the program opens the type: a name that none of them
   has fails `open` with `symbolNotFound`. What Visual C++ keeps in no DLL is not looked for there, and is **E3914**.

So the program has one of each of the first: a member of a library of the type that is taken and defines one of them too is
**E3915**, and a library of a C runtime that is named beside your C, as `msvcrt.lib`, gives no `atexit` of its own. Of the
others, a library's own comes first. So a library compiled with `/MD` and one compiled with `/MT` work alike: the functions of
the C runtime are the system's. Any other library that the code needs, as `user32.dll`, is named in the array. A library that
an object asks a linker for, as by `#pragma comment(lib, "user32")`, is not looked for; the error for a name that is missing
quotes what is asked for. A variable of a DLL is declared `__declspec(dllimport)`, as the DLL's header declares it. A function
of the three DLLs that the user's Windows lacks fails `open` with `symbolNotFound`.

A static library finds what the start of a program sets up for C. Its `printf` and `scanf` families do what they do in a
program that Visual C++ builds: a `%s` of a wide one, as `swprintf`, is a wide string, and a value half way between two
rounds to the even one. `__argc`, `__argv`, `__wargv`, `_pgmptr`, `_environ` and `_wenviron` hold the program's arguments
and environment, and a failed `assert` writes to standard error and ends the worker. A `_matherr` that the library defines
is not asked, and a handler that `signal` sets for a fault of the processor runs only on a thread that the library started
with `_beginthread` or `_beginthreadex`.

**What the C code gets on Linux.** A name that the code uses is looked for in this order:

1. the static libraries of the type, in their order;
2. what the C support library that comes with the compiler has, listed below; a member of yours that defines a name of
   Maxon's own, one that begins with `__maxon_` or is `__dso_handle`, is **E3915**;
3. what glibc and musl both have in `libc.so.6`, `libm.so.6`, `libpthread.so.0`, `libdl.so.2`, `librt.so.1` and
   `libutil.so.1`, by a list of their names that ships with the compiler;
4. the dynamic libraries that the type names, which are asked when the program opens the type: a name that none of them
   has fails `open` with `symbolNotFound`.

So for what a library of yours calls, your own function of a name comes before the support library's; the functions of the
support library themselves always call the system's. The names of 3 are looked up as the program opens the type, as in any
program, so a library that `LD_PRELOAD` names stands in for them. One that the user's C library lacks fails `open` with
`symbolNotFound`.

The support library has:

- `atexit`, and `stat`, `fstat`, `lstat`, `fstatat`, `mknod` and `mknodat`;
- the `64` names of the calls for large files, as `fopen64` and `lseek64`, and `strlcpy`, `strlcat`, `wcslcpy`, `wcslcat` and
  `wmempcpy`;
- the helpers that `gcc` and `clang` call for 128-bit integers, the product and quotient of `_Complex` numbers,
  `__builtin_popcount` and `__builtin_powi`, and on arm64 their atomic operations and `__builtin___clear_cache`;
- the names that glibc's headers put in place of the ones that a program writes, which the two C libraries do not both have:
  the checked forms of `_FORTIFY_SOURCE`, as `__printf_chk`, which end the worker with a line on standard error where a
  result would pass the end of its buffer, and the functions of C23, as `__isoc23_strtol`.

Maxon's checked `printf` family does not check, as glibc's does, that a format with `%n` lies in constant memory. In what is
compiled as C23, `strtol` reads `0b` in base 0 and 2, and the `scanf` family reads `0b` numbers with `%i` and `%b`, and the
lengths `%wN` and `%wfN`, on every C library. `%b` and `%wN` of the `printf` family are the system's `printf`'s to know, so
they need a glibc or musl that has them.

The list has what glibc 2.31 and musl 1.2.5 both have. For a name of glibc's that it has not, name the library of glibc's
that has it, as `libc.so.6` or `libcrypt.so.1`: the program then opens the type only where that library has the name. What C needs of a
runtime beyond the C library is in a library that the array names:

| The C needs | Name in the array |
|---|---|
| C++'s runtime: `new`, `throw`, the standard library | `libstdc++.so.6`, or `libc++.so.1` for a library compiled with `-stdlib=libc++` |
| the unwinder, as C++ exceptions and `-fexceptions` do; arithmetic of `__float128` and of arm64's `long double`; `-ftrapv`; `_Float16` on x64 | `libgcc_s.so.1` |
| 16-byte atomics, `__atomic_*` | `libatomic.so.1` |
| OpenMP, `-fopenmp` | `libgomp.so.1` for GCC, `libomp.so.5` for clang |
| `__builtin_cpu_supports` and `__builtin_cpu_is`; `_Decimal32`, `_Decimal64`, `_Decimal128` | the compiler's `libgcc.a`, a static library, by the path that `gcc -print-file-name=libgcc.a` says |
| `pthread_atfork`, `at_quick_exit` | glibc's `libc_nonshared.a`, a static library, by the path that `gcc -print-file-name=libc_nonshared.a` says |
| `pthread_cleanup_push` without `-fexceptions` | `libpthread.so.0` |

A variable of a dynamic library is declared as a variable, as its header does.

**What the C code gets on macOS.** A name that the code uses is looked for in this order:

1. the static libraries of the type, in their order;
2. what the C support library that comes with the compiler has: the quotients of `_Complex` numbers, the atomic operations
   that `-moutline-atomics` calls, what `__builtin_available` asks, and what gives a thread its thread-local variables. A
   member of yours that defines a name of Maxon's own, one that begins with `__maxon_`, is **E3915**;
3. what `/usr/lib/libSystem.B.dylib` exports, by a list of its names that ships with the compiler: the C standard library,
   POSIX, `libdispatch` and blocks;
4. the dynamic libraries that the type names, which are asked when the program opens the type: a name that none of them
   has fails `open` with `symbolNotFound`.

A function of libSystem that the user's macOS lacks fails `open` with `symbolNotFound` too. Any other library that the code
needs is named in the array by its path, a framework too, as `["glue.a",
"/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation"]`. The error for a name that is missing says which
library of the system has it, where its spelling tells, and quotes the `-l` and `-framework` that an object asks a linker
for, which are not looked for.

| The C needs | Name in the array |
|---|---|
| C++'s runtime: `new`, `throw`, the standard library | `/usr/lib/libc++.1.dylib` |
| `-ftrapv`, `_Float16` or the product and quotient of 128-bit integers, in some uses | the compiler's `libclang_rt.osx.a`, a static library, by the path that `clang -print-file-name=libclang_rt.osx.a` says |
| OpenMP, `-fopenmp` | `libomp.dylib` for clang, `libgomp.1.dylib` for GCC, by its path |
| Objective-C's runtime, as `objc_msgSend` called from C | `/usr/lib/libobjc.A.dylib` |

A file of Objective-C goes into no static library (**E3913**). Make it a dynamic one, as
`clang -fobjc-arc -dynamiclib window.m -framework AppKit -o libwindow.dylib`, and name that
([How a Library Is Found](#how-a-library-is-found)). Plain C that calls Objective-C through `objc_msgSend` does go into a
static library, which is linked into the program: the array names `/usr/lib/libobjc.A.dylib` and the frameworks that the C
uses.

#### C++ in a Static Library

A static library is for C, and C++ works in it where the type names C++'s runtime in its array, beside the library, as
`["glue.lib", "msvcp140.dll"]`:

| Target | Name in the array | Compile the C++ with |
|--------|-------------------|----------------------|
| x64-windows | `msvcp140.dll`, which the Visual C++ Redistributable installs | `/MD` |
| x64-linux, arm64-linux | `libstdc++.so.6`, or `libc++.so.1` for a library compiled with `-stdlib=libc++` | `-fPIC` |
| arm64-macos | `/usr/lib/libc++.1.dylib` | Apple's `clang++` as it is |

Exceptions that are thrown and caught inside the library, virtual destructors and a local `static` with a constructor
then work. A missing function that a library defines as a C++ function is said to be one: declare it `extern "C"`.

On Windows C++ cannot have `std::filesystem` or `std::stacktrace`, which Visual C++ keeps in no DLL and Maxon does not
supply, nor the debug heap's `new` of `_CRTDBG_MAP_ALLOC`: such a use is **E3914**, which says the way out. What of the
standard library `msvcp140.dll` does not export and Maxon does not supply, as `std::pmr`, is **E3914** too, unless the array names a DLL besides
Microsoft's C and C++ runtime and the system's, which is then asked for it as the type opens: name the DLL that has it,
or make a dynamic library of the code that uses it.

**An exception that leaves the library** ends the worker, and nothing of the program's takes it:

- out of a function that the program calls, one that nothing in the library catches fails the call with
  `crashed(0xE06D7363)` on Windows and `crashed(6)` on Linux and macOS;
- on a thread that the library started, C++ then ends the process by `std::terminate`, and the call during which it does
  fails with `crashed(0xC0000409)` on Windows and `crashed(6)` on Linux and macOS;
- one that would pass a function of the program's that C called is not caught further out by the library, and the call that it was
  thrown in fails as one out of a function that the program calls ([Functions That C Calls](#functions-that-c-calls));
- a terminate handler that the library has set, by `std::set_terminate`, is asked in each of these on Linux and macOS, and where it
  calls `exit` the call fails with `exited`.

#### Thread-Local Variables

The `thread_local`, `_Thread_local`, `__thread` and `__declspec(thread)` variables of a static library are linked on
every target: each thread that runs its code has its own copy, with the first values that the C gives. A thread destroys
its `thread_local` objects of C++ as it ends, and those of the thread that opened the type are destroyed at the close.

- **On Windows** a thread that is there as the type opens gets the first values then, and one that starts later as it
  starts, where the callbacks of `.CRT$XL*` run too and C++'s `thread_local` objects are constructed, as in every program
  of Windows. A thread that was there constructs such an object as it first uses one. A variable may be aligned to 16
  bytes at most. A library that registers a callback asks for the thread-local directory of the image, as by
  `#pragma comment(linker, "/include:_tls_used")`: Maxon makes the directory itself.
- **On Linux** a thread-local variable of a dynamic library, as those of libstdc++ by which `std::call_once` hands over
  its function, is reached by general dynamic, which GCC and clang write on x64 with `-fPIC`, and GCC on arm64 with
  `-fPIC -mtls-dialect=trad`. Where a first value is the address of a name of a dynamic library, as of `malloc`, `open`
  fails with `workerNotStarted` if a library of the type has started a thread.
- **On macOS** each thread gets its copy as it first uses one of the variables, so a thread that a library started before
  the open has the right values too, and C++'s `thread_local` object of a thread is made at its first use.

A build reads no dynamic library, so it cannot see that C declares a library's thread-local variable as an ordinary
`extern` one: such C links, and all its threads then use the copy of the thread that opened the type.

**What the program's own threads pay on Windows.** Where a static library of the program has thread-local variables,
Windows gives every thread that the program starts, and every thread of its workers, a block of the size of the variables
of the foreign type that has the most, and 16 bytes, whether the thread runs a library or not. A program whose static
libraries have none pays nothing.

**Switches that add names or forms.** Some switches of a C compiler make an object that cannot be linked, or calls to routines
of the compiler's own runtime that nothing supplies. The build fails with **E3913** or **E3914**, and the error says what to
compile without, or what to name. On Windows:

| Compiled with | Names | What to do |
|---------------|-------|------------|
| `cl /O2`, where a loop of calls such as `ceil`, or with `/fp:fast` of `sin`, works on several numbers at once | `__vdecl_*`, `__libm_*` | compile with `/Oi-` after `/O2` |
| `/RTC1`, `/RTCs`, `/RTCc` | `_RTC_*` | compile without them |
| `/MDd` or `/MTd`, where the code reports through `<crtdbg.h>`, as C++'s containers do | `_CrtDbgReport*` | compile without `/MDd`, `/MTd` and `/D_DEBUG` |
| `/fsanitize=address` | `__asan_*`, and the directive `/InferAsanLibs` | compile without it |
| `-fsanitize=undefined` | `__ubsan_*` | compile without it |
| `/fsanitize=fuzzer` | `__sanitizer_cov_*` | compile without it |
| `--coverage` | `llvm_gcov_*`, `llvm_gcda_*` | compile without it |
| `-finstrument-functions` | `__cyg_profile_func_*` | compile without it |
| `/Gh`, `/GH` | `_penter`, `_pexit` | compile without them |
| `cl /openmp` | `_vcomp_*` | compile without it, or name `vcomp140.dll` in the array too |
| `/openmp:llvm`, or clang's `/openmp` | `__kmpc_*` | compile without it |

A library of Visual Studio's Debug configuration links once its *Basic Runtime Checks* are at their default, which is no
`/RTC1`: `/ZI`, `/JMC`, `/sdl` and `/MDd` need no change in C that reports nothing through `<crtdbg.h>`.

On Linux:

| Compiled with | What to do |
|---------------|------------|
| `-fno-pic`; `-mcmodel=large`, and `-mcmodel=medium` where the data is large; x64's `-fPIE` where the C uses a variable of the C library | compile with `-fPIC`, without a code model |
| `-fpic` on arm64 | compile with `-fPIC` |
| `-flto`, which writes LLVM bitcode or GCC's own form | compile without it |
| `-fsanitize=memory` | compile without it |
| `-mapxf` on x64; `-mcmodel=tiny`, `-mtls-size` and `-mllvm -aarch64-elf-ldtls-generation` on arm64; where the C has thread-local variables | compile without them |
| on x64, `-fPIE`, which a distribution's compiler does unasked, `-ftls-model=initial-exec` or `-mtls-dialect=gnu2`, where the C uses a thread-local variable of a dynamic library, as for `std::call_once` of libstdc++ | compile with `-fPIC` and without the other two, or make a dynamic library of the archive |
| on arm64, the same variable, which GCC and clang reach otherwise unless GCC is told | compile with GCC, `-fPIC` and `-mtls-dialect=trad`, or make a dynamic library of the archive |
| `target_clones` or the attribute `ifunc` | compile without them |
| a nested function of GCC whose address is taken | take no address of a nested function |
| a section `.init` or `.fini` | give the function the attribute `constructor` or `destructor` |
| `-fsanitize=address`, `hwaddress`, `thread`, `undefined`, `safe-stack`, `fuzzer` or `-fsanitize-coverage` | compile without them |
| `--coverage`, `-fprofile-generate`, `-pg`, `-finstrument-functions`, `-fsplit-stack` | compile without them |
| `.symver` | take it out |

On macOS:

| Compiled with | What to do |
|---------------|------------|
| `-flto`, which writes LLVM bitcode | compile without it |
| `target_clones`, `target_version` or the attribute `ifunc` | compile without them |
| `-fno-register-global-dtors-with-atexit`, `-mkernel`, `-fapple-kext`, where the C has destructors | compile without them |
| `-fsanitize=address`, `thread`, `undefined`, `type`, `fuzzer` or `-fsanitize-coverage` | compile without them |
| `--coverage`, `-fprofile-generate`, `-fprofile-instr-generate`, `-finstrument-functions` | compile without them |

**What is refused.** Each error names the library, the member where there is one, and what to do. Only a member that is
taken is judged.

| Refused | Code |
|---------|------|
| a file that cannot be read, or that lies outside its scriptlib package; a name that is no path of the target's system, or that rests on the working directory or the current drive | **E3932** |
| a file that is no static library: not an archive, a thin archive, a damaged one, a linker script, as glibc's `libm.a`, a universal file of macOS in a program for another system, one with no part for arm64, an import library, where the DLL is what to name, or a whole C library, as a `libc.a` | **E3912** |
| a member for another system or processor, or compiled for link-time optimisation (`/GL`, `-flto`) or for .NET (`/clr`) | **E3913** |
| on Windows, a member that uses a thread-local variable as though it were not one, or the other way round, that aligns one past 16 bytes, or that defines `_tls_used`, the thread-local directory, which Maxon makes itself | **E3913** |
| on Linux, a member that uses a thread-local variable of a dynamic library otherwise than by general dynamic (on x64 as `-fPIE`, `-ftls-model=initial-exec` and `-mtls-dialect=gnu2` write it, on arm64 as GCC and clang do unless GCC is told `-fPIC -mtls-dialect=trad`), or one as though it were not thread-local, or that asks for one weakly which nothing defines, keeps an offset of one in its data, reaches one in a form that is not linked, or aligns one past a page | **E3913** |
| on macOS, a member that uses a thread-local variable of a dynamic library, or one as though it were not thread-local, or that asks for one weakly which nothing defines, reaches one in a form that is not linked, or aligns one past a page | **E3913** |
| a member with code that may be written to, or with an address that an image which moves cannot hold, as a 32-bit one, or on Linux one compiled without `-fPIC` | **E3913** |
| on Windows, a member with a section of functions to run as the program ends (`.CRT$XT*`), where `atexit` registers them, or one that uses a variable of a DLL of Windows without `__declspec(dllimport)` | **E3913** |
| on Linux, a member with a function that is chosen when the program starts (`ifunc`), that asks for a stack that runs code, or with a piece of C's own start or end (`.init`, `.fini`) | **E3913** |
| on macOS, a member of Objective-C or of Swift, whose classes and types only an image that macOS loads registers, where a dynamic library made of it is what to name; one for arm64e, iOS, its simulator or Mac Catalyst; one with a function that is chosen when the program starts, or with functions that a loader is to run at the end | **E3913** |
| on macOS, a member with a word of data that is the distance of two names which both stand elsewhere, where one of them has to stand beside the word, or with a symbol that is another name of a symbol, which needs a definition of its own | **E3913** |
| a member with anything else that the link does not know, as a relocation, a section or a directive | **E3913** |
| a name that nothing defines, where the type names no dynamic library, a declared function among them; a declared name that is a variable. The functions of a library for x86 are among them, since its names are others, and the error says which processor it is for | **E3914** |
| a name that two of the members that are taken define, or a definition of a name that is Maxon's own, as `_tls_index` of Windows and a name that begins with `__maxon_` | **E3915** |

#### A Dynamic Library Made of an Archive

An archive that is refused can be made a dynamic library instead, and the type names that. Each command takes every member of
the archive into it.

**On Linux**, where the objects are compiled with `-fPIC`, and none with `-ftls-model=local-exec`:

```sh
cc -shared -Wl,--whole-archive x.a -Wl,--no-whole-archive -o libx.so
```

Name after `--no-whole-archive` what the objects use beyond the C library, as `-lstdc++` for C++. The type then names
`"libx.so"`, which is looked for beside the program, as [How a Library Is Found](#how-a-library-is-found) says.

**On macOS**:

```sh
clang++ -dynamiclib -Wl,-force_load,x.a -o libx.dylib
```

`clang++` names libc++ itself; give it what else the objects use, as to any link. The library is made for the macOS that links
it: add `-mmacosx-version-min=` for an older one. The type then names `"libx.dylib"`.

**On Windows**, in a developer prompt of Visual Studio, where the objects are compiled with `/MD`:

```sh
link /DLL /WHOLEARCHIVE:x.lib msvcrt.lib /EXPORT:first /EXPORT:second /OUT:x.dll
```

Give an `/EXPORT:` for each function that the type declares: without it the DLL exports nothing. The type then names
`"x.dll"`.

#### In the Running Program

**Isolation.** C runs in the worker alone. On Windows a static library's code and data are sections of the executable without
any access, which the program and every worker close as they start, before anything else of theirs runs; where Windows refuses
to close them, the process ends and says so. Only the worker of the type opens them. It fills in the addresses and the names,
makes the code executable and never writable and the constants read-only, and runs the initializers. Where the program's
process may run no code but that of its files (`ProhibitDynamicCode`), Windows refuses the worker the code, and `open` fails
with `workerNotStarted`, which says so.

On Linux the code and data of a static library are segments of the executable, which the program removes from its memory
before `main`, as every process of the executable that is no worker does; where Linux refuses, as under a filter of system
calls that denies `munmap`, the process ends with exit code 127 and says so. In a worker the static libraries of the other
types are gone too: their code is not there, and their data reads as zeros. The system has mapped its own type's code
executable from the file, so it opens where the system forbids making memory executable (`PR_SET_MDWE`).

On macOS they are the segments `__FOREIGN_TEXT`, `__FOREIGN_CONST`, `__FOREIGN_RELRO` and `__FOREIGN_DATA` of the executable,
which `otool -l` and a crash report show. Before anything of the program runs, it lowers the access that macOS may give to
them to none, and no later call gets one back; where macOS refuses that, the process ends with exit code 127 and says so.
A worker closes those of the other types in the same way, and its own type's code is executable from the file and never
writable.

On Linux and macOS the initializers of a dynamic library that the type names run in the worker while the static libraries of
every type are still mapped there, not yet ready to run. They can read them, and what one copies or maps elsewhere stays.

So a read, write or jump of the program into the C faults, as into any unmapped memory. That holds from the program's first
code on: what the system's loader runs in the process before it, as a library that `DYLD_INSERT_LIBRARIES` puts in, can read
the static libraries. This keeps no secret: the executable is a file that can be read, by the program too. Nor is the address
held for good: the program's own memory may be mapped there later, though not on macOS, where the pages stay the library's
and closed. And it confines the C in no way beyond [what is isolated](#what-is-isolated).

**Initializers and ends.** On Windows the initializers that the library has for C's start (`.CRT$XI*`, then `.CRT$XC*`, as
`#pragma section` writes them) run in the worker before `open` returns. One of `.CRT$XI*` that returns other than 0 ends the
worker, and `open` fails with `workerNotStarted`. What the C registers with `atexit` runs at `close`, after the
destructors of the `thread_local` objects of the thread that opened the type. On Linux the functions
with the attribute `constructor` and C++'s static constructors run in the worker before `open` returns, in the order of their
priorities, and `__attribute__((destructor))` and static destructors run at `close`, after what the C registered with `atexit`.
On macOS they run before `open` returns too, by the order of the libraries in the array and in one library by that in which
its members are taken, and the destructors and what the C registered with `atexit` run at `close`, the last registered first.
An initializer that ends or crashes the worker fails `open` with `workerNotStarted`.

On Windows C's `__try`, and `setjmp` with `longjmp`, work inside the library, and a stack that C asks for itself, as with
`CaptureStackBackTrace`, ends after one frame. On Linux and macOS `setjmp` with `longjmp` works, and a walk of the stack that
C asks for, as with `_Unwind_Backtrace` (of `libgcc_s.so.1` on Linux) or `backtrace`, goes through the library's functions.

### What Is Isolated

The worker keeps these apart from the program:

- **Memory.** C reads and writes the worker's memory, and is given no address of the program's. The two share a section
  of memory for arguments and results, and the program reads what the worker writes there as data from outside, once,
  into its own memory, and checks it. A [foreign pointer](#foreign-pointers) is an address of the worker's, which the
  program passes back to it and reads nothing through. What a large call took of the section stays in use until `close`.
  On Linux and macOS a library cannot shorten the section. Where Linux writes core files, a worker that crashes leaves one
  with all of its memory but that section. On macOS the worker writes none, and a process that C starts inherits that limit
  of 0.
- **The life of the process.** A crash, an `exit` or a missing function is the error of a call or of `open`, never the end
  of the program. The worker ends when the program ends, however it ends. On macOS there is an exception: where a library
  has taken the worker out of its run's process group (`setsid`, `setpgid`), or has killed the process that holds that
  group, and the program is then killed, the worker ends only when the call that it is in returns, and processes that the
  library started may go on.
- **The keys of the terminal.** Ctrl-C and Ctrl-Break on Windows, and Ctrl-C and Ctrl-\ on Linux and macOS, are the
  program's to act on, by an `InterruptWatch`: the worker takes no notice of them. On Windows and Linux a library that sets
  a handler of its own gets them, and on Linux the signal still breaks off a wait of C's, such as `sleep` or `poll`, which
  returns early with `EINTR`. On macOS the worker is in a process group of its own, behind the terminal, where no key
  reaches it unless a library puts that group in front: Ctrl-C and Ctrl-\ then end the worker, and the program gets
  neither.
- **The other ends of a process.** The close of the console, a logoff and a shutdown on Windows, and on Linux another
  signal that is sent to the program's process group, such as `SIGTERM` or `SIGHUP`, end the worker as they would any
  process, even where the program watches them. On macOS a signal that is sent to the program's group does not reach the
  worker.
- **The program's version.** The worker is the program's own executable, started again. Another version of the program is
  never its worker: where the file has been replaced by one while the program runs, `open` fails with `workerNotStarted`.
  The worker compares the build ID of its own code with the program's. That tells another version, and is no protection
  against a file that someone has changed.

The worker does not keep C from what the user may do. **The library has the user's rights**: it can read, write and delete files,
open connections and start programs. Call only a library that you would run yourself. Nor can the program know that a
value in range is the right one. A library whose thread reads the worker's own socket, overwrites the memory it shares
with the program, or swaps a descriptor as the worker uses it can hang its own call. So can a library on macOS that ends the
thread of the call in a way that C's library does not see, while another of its threads goes on: by `thread_terminate`
or the bare system call that ends a thread, after it has cleared thread-specific values that are not its own, or where a
destructor of such a value starts that other thread in the last round of them. Such a call is held until the worker's
process ends, which it need not do by itself: without a [deadline](#deadlines) or an [ender](#enders), either of which ends such a
call, it can then be held for as long as the program runs.

A process that the library starts belongs to the worker: one that still runs is ended by `close`, or by the end of the
program, so a library cannot leave a server or a viewer running. [`Process.endDescendants()`](STDLIB_REFERENCE.md#process)
ends such a process too, and leaves the worker, so the library stays open. macOS is the exception: there the close of a foreign
value ends the worker and every process in its run's group, in which the worker was started, or in the group that the
worker leads; a process that made a session or a group of its own, as a server does by `setsid`, goes on. On macOS the
close also ends any process that joined the group that the worker leads, another library's worker or a run of the program's
among them; it does not end what is in a group that the worker led and has left again.

The worker has the program's standard input, output and error, save that on macOS, where the program's standard input is
its controlling terminal, the worker's is the null device: a read of it meets the end of the input.

When a foreign library's worker ends or is closed, the program has its terminal back if the group in front is one that
the worker, or a process that it started, made and that the system still ties to it; in any other case the program
leaves the terminal alone. A program that ends without closing the library leaves the terminal where the library put it,
and one that reads the terminal while the library has it is stopped.

A text that C prints goes to the program's standard output when C writes out its own buffer, which for C's streams, those
of `ucrtbase.dll` on Windows, is at `close` at the latest. A worker that crashes loses what the buffer holds.

### Calls, Threads and Processes

The program's calls of one value run on the main thread of its worker, and a call that a function makes while it answers a
thread of C's runs on that thread. A foreign function changes its value, as a method with
`mutates self` does, so the value takes one call at a time and must be a `var`.

An event loop that the system runs on a process's main thread, as AppKit's on macOS, runs on the worker's, and moves only
while a call of C turns it: not between two calls, and [`serve`](#serving-the-threads-of-c) does not turn it. So a program
with such a loop calls a function of C's that turns it for a short time, again and again.

Two values are two workers, two processes: what C holds in its variables in one is not in the other. Nothing is shared.

A program that was started with the signal `SIGCHLD` ignored has the signal's default action from its first `open` on, on Linux
and macOS: the system would else reap the workers by itself.

A function that is lent a foreign value, by a `mutates` parameter or as the `self` of its method, may change it and lend it
on, and never replaces the whole of it, since a call of C that has not returned may be running in the value's worker. So it
gives the value to no parameter whose function may replace what it is given, which is **E2013**:

- `exchange`, and a generic function that gives its `mutates` parameter to `exchange`, itself or through others, which the
  message names;
- a method of an interface whose `mutates` parameter is a type parameter, as `mutates place T` in an `interface Taker uses T`,
  since any method may meet it. Declare that parameter with the foreign type, as `mutates maths Maths`, and each method that
  meets it is held to the rule instead;
- a method that an extension of an interface adds and that may replace its own `self`, called on the value, or meeting a
  requirement for the foreign type.

The value is the same place in parentheses, under a cast that changes nothing (`maths as Maths`), as either value of a
`try` that falls back to another place, and where a method lends its whole receiver back. Generic code is judged without
the types it is used with, so a place whose type is a type parameter counts as the whole value that lends it:
`exchange(c.me(), value: v)` over a `T implements Me with E` may replace `c`, since `E` may be `T`. Where the type is
known, as `Count` in `T implements Me with Count`, the place is a part and is replaced as any.

No method lends the whole `self` of a foreign type to be changed (**E3926**): return a field, or make the change in the
method. What a method lends only to be read is not replaced through the lend, whichever value it lies in (**E2013**).

A `mutates` parameter of the foreign type itself always takes the value, and so does a generic function that keeps it, as
`describe` does in [Testing Code That Uses a Library](#testing-code-that-uses-a-library). A closure in generic code that may
replace what it is lent is refused where the code is used with a foreign type. What a function owns, a `var` of its own or
what one holds, `exchange` replaces as any value; a function that has to replace a value it is given takes it `consumes` and
returns the one to use from then on.

A call waits for C as a read of a file does, for as long as C takes, up to the value's [deadline](#deadlines) or to the end that an
[ender](#enders) makes: the green thread that calls is blocked, and the coroutines that it started with `async` wait with it,
while other green threads, as those of services and parallel loops, run on. While a [function that C
calls](#functions-that-c-calls) runs, the green thread is not blocked, so when that function waits, the coroutines that the green
thread started run, as at any wait. They cannot reach the library value, which is lent to the call. Each call crosses to another
process and back, as does each call that C makes of the program, and `open` starts a process.

### What a Crossing Costs

An array that is lent to a call is copied once, into the memory that the program and the worker share, where C reads it. A
library that keeps it past the call copies it again. A `mutates` array is copied there and back.
[`writeBlock`](#memory-that-c-keeps) copies twice too, into the shared memory and from there into the block, so a block saves
no copy of a large frame: it is for memory that C must keep.

Measured, each the best of five batches:

| Machine | A call | 8 MiB lent | 8 MiB lent, which C copies | 8 MiB lent with `mutates` | 8 MiB by `writeBlock` |
|---------|--------|------------|----------------------------|---------------------------|-----------------------|
| Apple M3, macOS | 5.6 µs | 0.16 ms | 0.32 ms | 0.30 ms | 0.36 ms |
| AMD Ryzen 7 5800X, Windows 11 | 9.0 µs | 0.36 ms | 0.74 ms | 0.84 ms | 0.83 ms |

A call that C makes of the program costs less: [For One Call](#for-one-call).

### Autorelease Pools on macOS

The worker pushes no autorelease pool around a call. What a C function of Objective-C or Core Foundation autoreleases outside
a pool of its own is never released while the worker lives, and stays good for later calls. It concerns a result that the
caller does not own, as the string of Foundation's `NSHomeDirectory` or `NSUserName`, and what a C function gives through
`CFAutorelease`.

A C function of your own that uses Objective-C has an `@autoreleasepool` of its own, and retains there what it gives back. A
program that calls the system's functions directly declares libobjc's push and pop, with a
[foreign pointer](#foreign-pointers) for the pool, so a pool that is not popped is **E3919**, on a path that fails too. What is
to live past the pop is retained before it, as by `CFRetain`, or copied into a value of the program's. A function that C calls
pops only a pool that it pushed.

```maxon
#if os(macOS)
	foreign pointer Pool

	let systemLibraries = ["/System/Library/Frameworks/Foundation.framework/Foundation", "/usr/lib/libobjc.A.dylib"]

	foreign type Foundation has library systemLibraries
		foreign function objc_autoreleasePoolPush() returns Pool
		foreign function objc_autoreleasePoolPop(consumes pool Pool)
		foreign function NSHomeDirectory() returns ForeignPointer
		foreign function CFStringGetLength(string ForeignPointer) returns CLong

		function homeLength(mutates self) returns CLong throws ForeignError
			let pool = try self.objc_autoreleasePoolPush()
			let length = try self.lengthOfHome() otherwise (e) 'failed'
				try self.objc_autoreleasePoolPop(pool) otherwise ignore
				throw e
			end 'failed'
			try self.objc_autoreleasePoolPop(pool)
			return length
		end 'homeLength'

		// Runs while the pool is held, whose pop releases the string.
		function lengthOfHome(mutates self) returns CLong throws ForeignError
			let home = try self.NSHomeDirectory()
			return try self.CFStringGetLength(home)
		end 'lengthOfHome'
	end 'Foundation'
#endif

function main() returns ExitCode
	#if os(macOS)
		var foundation = try Foundation.open() otherwise return 1
		let length = try foundation.homeLength() otherwise 0
		print("{length > 0}\n") // true
		foundation.close()
	#endif
	return 0
end 'main'
```

### Names That Collide

The compiler supplies `open`, `close`, `lastError`, `keep`, `release`, `serve`, `missingFunctions`, `setDeadline`, `ender`, `workerId`, `allocate`, `freeBlock`,
`writeBlock`, `readBlock` and `readMemory`, so no member of a foreign type has one of these names (**E3006**). Nor has a member the
name of its type (**E2081**). A C function of such a name, and one whose name Maxon cannot write or keeps for itself, as a
name that starts with `__`, is declared under a name of the program's own, with [`has symbol`](#declaring-a-foreign-type):

```maxon
foreign type Device has library "device.dll"
	foreign function openPort(port CInt) returns CInt has symbol "open"
	foreign function closePort() returns CInt has symbol "close"
end 'Device'

function main() returns ExitCode
	return 0
end 'main'
```

A foreign type declares a name once, as any type does, and a C function once (**E3228**). Of two libraries of one type
that have a function of the same name, the first in the array is called, save that a [static library](#static-libraries)
comes before every dynamic one.

### What Does Not Cross

**E3934** names the parameter, field, element or result that does not cross, what C would get, and what to write instead.

| Refused (**E3934**) | Write instead |
|---------------------|---------------|
| a ranged alias that names no C type | a typealias that `implements` a C type that holds the range |
| an enum, a union, a tuple, a service or a foreign type | a number that names a C type, a `bool`, or a `type` of these |
| a function type whose first parameter is not `mutates` the foreign type, or another part of which C cannot give or take | the type that [Functions That C Calls](#functions-that-c-calls) describes |
| a function in a record or an array, as a result, or with `consumes`; a `Kept` | a `ForeignPointer`, which takes `pointer()` of a [kept function](#kept-functions), `ForeignPointer.none` or a `ForeignPointer.constant` |
| a function whose type `mutates captures`, lent, and `mutates` on any other | `mutates` with the one, and no word with the other |
| `mutates` on a foreign pointer | lend it, or end it with `consumes`; take a pointer that C writes into a `mutates` `ForeignPointer`, then [`Name.taking`](#an-address-that-c-may-leave-null) |
| `mutates` or `consumes` on a text, and a `WideText` result | an `Array` of `CUint8` or `CUint16` that C fills as `mutates`, or a `ForeignPointer` result |
| `consumes` on an `Array`, and an `Array` result | no word, or an array of the size that C may write as `mutates`; a `ForeignPointer` result |
| `consumes` on a number, a `bool` or a `ForeignPointer` | no word or `mutates`; where C ends what a `ForeignPointer` points at, the foreign pointer itself, with `consumes` |
| a `lazy` parameter | the parameter without `lazy` |
| a `FixedArray` by itself | an `Array`, or a `type` with the `FixedArray` as its field |
| an `Array` as a field of a record | a `FixedArray` with its count, or a `ForeignPointer` |
| a foreign pointer in a record or an array | a `ForeignPointer` |
| a [`ForeignBlock`](#memory-that-c-keeps) | a `ForeignPointer`, which takes its `pointer()` |
| a [`ForeignEnder`](#enders) | nothing: it ends a worker of the program's, which C cannot do with it |
| a text in a record that C writes or returns, or in an array | a `ForeignPointer`, or in a record a `FixedArray` of `CUint8` |
| a user-defined union for a nullable parameter | [`ForeignMaybeNull`](#null) with a text, a record or a foreign pointer; `ForeignPointer.none` for a `ForeignPointer` |
| `mutates` on a `ForeignMaybeNull` of a foreign pointer | `mutates` on a `ForeignPointer`, then [`Name.taking`](#an-address-that-c-may-leave-null) |
| a record with type parameters, a destructor or no field | a `type` without them |
| a type parameter of the foreign type | the type that C takes; every instance calls the one C function |
| a record of more than 1048576 numbers | an `Array` |
| a record of more than 65536 bytes by value | lend it, or take it from C with `mutates` |
| a record with a field that is not visible at the declaration | a record whose fields are visible there |

Also refused:

- a literal of a foreign type or of a foreign pointer (**E3936**);
- an argument for `mutates` that is a part of the foreign value itself, which the call already changes, a function
  that lies in a field of it, and a closure that captures it (**E3186**);
- `consumes` on a foreign pointer that is only borrowed (**E3900**), a foreign pointer left over (**E3919**), and its
  `clone()` (**E3918**).

A variadic function, as `printf`, is not refused: nothing in a declaration tells one. Do not declare one, and wrap it in a
C function of your own. On macOS such a function does not even find its variadic arguments, which Apple passes on the
stack.

### Targets of a Foreign Type

A foreign type is for x64-windows, x64-linux, arm64-linux and arm64-macos. Declaring one in a program for any other
target is **E3104**, so a program that is built for more targets declares it, and uses it, inside
`#if os(Windows) or os(Linux) or os(macOS)`. A [`foreign pointer`](#foreign-pointers) and `ForeignPointer` may be named
on every target. `maxon-dev interp` runs no C: a program it runs stops at `open`.

| Target | Dynamic libraries | [Static libraries](#static-libraries) |
|--------|-------------------|------------------------------------|
| x64-windows | yes | yes |
| x64-linux | yes | yes |
| arm64-linux | yes | yes |
| arm64-macos | yes | yes |

On Linux a program is one executable with no C library in it, which the kernel starts as a static one. Only its worker has
a C library: the worker is the same file, started by the loader of the system's C library. `open` fails with
`workerNotStarted`, which says why, and the rest of the program runs, where:

- there is no loader: neither glibc's (`/lib64/ld-linux-x86-64.so.2`, on arm64 `/lib/ld-linux-aarch64.so.1`) nor musl's
  (`/lib/ld-musl-x86_64.so.1`, on arm64 `/lib/ld-musl-aarch64.so.1`);
- `/proc` is not mounted, so that the program cannot read the path of its own file;
- `/dev/null` is missing, without which no program is started on Linux but a detached one;
- an emulator runs the program, as `qemu-user` does: an emulated program cannot open a foreign type;
- the program's file was replaced or removed while it ran;
- a limit of the process is too low: below 1 GiB for the length of a file (`ulimit -f`) or for the address space
  (`ulimit -v`), of which hardly any is ever stored, or too few files or processes;
- the program is set-user-id or set-group-id and `LD_LIBRARY_PATH` is set, where the system's loader may end the worker as
  it starts. Remove the variable from the environment first.

On macOS `open` fails with `workerNotStarted` where the program's file was replaced or removed while it ran, or where a
limit of the process is too low: below 1 GiB for the length of a file (`ulimit -f`), or too few files or processes. A
program that is killed as `open` makes the shared section, before the section's name is withdrawn, leaves that name, of an
empty object, until the system restarts.

A worker is one process. Where a C function forks on Linux or macOS and returns in the new process too, that process ends
there and answers nothing.

### Many Small Calls Made One

A legacy library's `legacy_price` would be called once for each of a million items, and each call crosses to the worker.
The program's author writes a C library that loops and returns the sum:

```c
/* prices_all.c: the user's own library, which makes the small calls */
#include "legacy_prices.h"
#ifdef _WIN32
#define EXPORT __declspec(dllexport)
#else
#define EXPORT
#endif
EXPORT double total_of_file(const char *path) {
	double sum = 0;
	legacy_list *list = legacy_open(path);
	for (int i = 0; i < legacy_count(list); i++) sum += legacy_price(list, i);
	legacy_close(list);
	return sum;
}
```

The program declares that one function, and calls it once:

```maxon
#if os(Windows)
	let pricesLibrary = "prices_all.dll"
#elseif os(macOS)
	let pricesLibrary = "libprices_all.dylib"
#else
	let pricesLibrary = "libprices_all.so"
#endif

#if os(Windows) or os(Linux) or os(macOS)
	foreign type Prices has library pricesLibrary
		foreign function total_of_file(path String) returns CDouble
	end 'Prices'
#endif

function main() returns ExitCode
	#if os(Windows) or os(Linux) or os(macOS)
		var prices = try Prices.open() otherwise return 1
		let total = try prices.total_of_file("prices.dat") otherwise 0.0
		print("{total}\n")
		prices.close()
	#endif
	return 0
end 'main'
```

On every target of a foreign type the user's library can be a [static one](#static-libraries), which is linked into the
program: no dynamic library of its own is written or shipped, and the C needs no `__declspec(dllexport)`. Here is a whole
one, whose C reads a file of prices and adds them up:

```c
/* prices.c: the program's own C, which makes the many small calls */
#include <stdio.h>

double total_of_file(const char *path) {
	double sum = 0, price;
	FILE *file = fopen(path, "r");
	if (file == NULL) return -1;
	while (fscanf(file, "%lf", &price) == 1) sum += price;
	fclose(file);
	return sum;
}
```

For Windows, compile it and put the object into a library, in a developer prompt of Visual Studio, with `cl`:

```powershell
cl /c /O2 prices.c
lib /OUT:prices.lib prices.obj
```

or with `clang-cl`:

```powershell
clang-cl /c /O2 prices.c
llvm-lib /OUT:prices.lib prices.obj
```

For Linux, an archive for each processor, the second here with a cross compiler:

```bash
gcc -c -O2 -fPIC prices.c -o prices-x64.o
ar rcs prices-x64.a prices-x64.o
aarch64-linux-gnu-gcc -c -O2 -fPIC prices.c -o prices-arm64.o
aarch64-linux-gnu-ar rcs prices-arm64.a prices-arm64.o
```

For macOS, in a terminal:

```bash
clang -c -O2 -mmacosx-version-min=13.0 prices.c -o prices-macos.o
ar rcs prices-macos.a prices-macos.o
```

With the libraries beside the program's source file, the program names the one of its target, by its path from the
directory of that file:

```maxon
#if os(Windows)
	let pricesLibrary = "prices.lib"
#elseif os(Linux) and arch(x64)
	let pricesLibrary = "prices-x64.a"
#elseif os(Linux) and arch(arm64)
	let pricesLibrary = "prices-arm64.a"
#elseif os(macOS)
	let pricesLibrary = "prices-macos.a"
#endif
```

and then:

<!-- within:
// The documents ship no static library, so a dynamic library that no compile reads stands for the ones of the block above.
#if os(Windows)
	let pricesLibrary = "ucrtbase.dll"
#elseif os(Linux)
	let pricesLibrary = "libc.so.6"
#elseif os(macOS)
	let pricesLibrary = "/usr/lib/libSystem.B.dylib"
#endif

...
-->
```maxon fragment
#if os(Windows) or os(Linux) or os(macOS)
	foreign type Prices has library pricesLibrary
		foreign function total_of_file(path String) returns CDouble
	end 'Prices'
#endif

function main() returns ExitCode
	#if os(Windows) or os(Linux) or os(macOS)
		var prices = try Prices.open() otherwise return 1
		let total = try prices.total_of_file("prices.dat") otherwise 0.0
		print("{total}\n")
		prices.close()
	#endif
	return 0
end 'main'
```

A legacy library that is itself a static one stands beside the user's in the array, as `["prices_all.lib",
"legacy_prices.lib"]` on Windows and `["prices_all.a", "legacy_prices.a"]` on Linux and macOS, with the dynamic libraries
that the two need after them.

### Testing Code That Uses a Library

Code that uses a library is tested without the library, through an interface:

- the interface declares what the code needs, its methods `mutates self`, since a call changes the foreign value;
- an extension makes the foreign type implement it;
- the code takes a type parameter bounded by it, as `where T implements Powers`;
- in a test, a type without C takes the library's place.

The methods may `throw`, as a foreign function does. What C writes through a parameter, the method of the extension
returns.

```maxon
typealias Real = float(f64.min to f64.max) implements CDouble

typealias Exponent = int(-1100 to 1100) implements CInt

interface Powers
	function power(mutates self, x Real, y Real) returns Real throws ForeignError
	function split(mutates self, x Real) returns (Real, Exponent) throws ForeignError
end 'Powers'

#if os(Windows)
	let mathsLibrary = "ucrtbase.dll"
#elseif os(macOS)
	let mathsLibrary = "/usr/lib/libSystem.B.dylib"
#else
	let mathsLibrary = "libm.so.6"
#endif

#if os(Windows) or os(Linux) or os(macOS)
	foreign type Maths has library mathsLibrary
		foreign function pow(x Real, y Real) returns Real
		foreign function frexp(x Real, mutates exponent Exponent) returns Real
	end 'Maths'

	extension Maths implements Powers
		function power(mutates self, x Real, y Real) returns Real throws ForeignError
			return try self.pow(x, y: y)
		end 'power'

		function split(mutates self, x Real) returns (Real, Exponent) throws ForeignError
			var exponent = 0 as Exponent
			let fraction = try self.frexp(x, exponent: exponent)
			return (fraction, exponent)
		end 'split'
	end 'Maths'
#endif

// Takes the library's place where there is no C: it knows the answers for one number.
type StandIn implements Powers
	static function make() returns Self
		return Self{}
	end 'make'

	function power(mutates self, x Real, y Real) returns Real throws ForeignError
		return 256.0
	end 'power'

	function split(mutates self, x Real) returns (Real, Exponent) throws ForeignError
		return (0.5, 4)
	end 'split'
end 'StandIn'

function describe(mutates powers T) uses T returns String where T implements Powers
	let (fraction, exponent) = try powers.split(8.0) otherwise return "no split"
	let power = try powers.power(2.0, y: 8.0) otherwise return "no power"
	return "{fraction} times 2 to the {exponent}, and {power}"
end 'describe'

function main() returns ExitCode
	#if os(Windows) or os(Linux) or os(macOS)
		var maths = try Maths.open() otherwise return 1
		print("{describe(maths)}\n") // 0.5 times 2 to the 4, and 256.0
		maths.close()
	#endif
	var standIn = StandIn.make()
	print("{describe(standIn)}\n") // 0.5 times 2 to the 4, and 256.0
	return 0
end 'main'
```

The interface bounds a type parameter, and is not the type of a parameter here: a foreign value passed where a parameter's
type is the interface itself is **E3005**. Only the foreign type and its extension stand inside `#if`, so the code under
test and the stand-in compile on every target, and `maxon-dev interp` runs them, since they call no C.

---

## Common Patterns

### Program Template

```maxon
function main() returns ExitCode
	print("Hello, world!\n")
	return 0
end 'main'
```

### Loop With an Early Exit

```maxon
function main() returns ExitCode
	var i = 0 as Count
	while true 'forever'
		if i >= 3 'done'
			break
		end 'done'
		print("{i}\n")
		i = i + 1
	end 'forever'
	return 0
end 'main'
```

### Iterating With an Index

```maxon
function main() returns ExitCode
	let names = ["ada", "alan", "grace"]
	for (i, name) in names.enumerated() 'each'
		print("{i}: {name}\n")
	end 'each'
	return 0
end 'main'
```

### Recursion

```maxon
typealias Operand = int(i64.min to i64.max)

function factorial(n Operand) returns Operand
	if n <= 1 'base'
		return 1
	end 'base'
	return try n * factorial(n - 1) otherwise panic("overflow")
end 'factorial'

function main() returns ExitCode
	print("{factorial(5)}\n") // 120
	return 0
end 'main'
```

### Building a String

`String` has no `+` and no `append`; interpolate, and assign the result back to build in place:

```maxon
function main() returns ExitCode
	var csv = ""
	for n in 1 to 3 'each'
		csv = "{csv}{n},"
	end 'each'
	print("{csv}\n") // 1,2,3,
	return 0
end 'main'
```

### A Lookup With a Fallback

```maxon
typealias Age = int(0 to 150)

typealias Ages = Map with (String, Age)

function main() returns ExitCode
	var ages = Ages.create()
	ages.upsert("ada", value: 36)
	let known = try ages.get("ada") otherwise 0
	let unknown = try ages.get("bob") otherwise 0
	print("{known} {unknown}\n") // 36 0
	return 0
end 'main'
```

### A Factory That Validates

```maxon
typealias Percent = int(0 to 100)

enum PercentError implements Error
	outOfRange
end 'PercentError'

type Progress
	export let done as Percent

	static function create(done Percent) returns Self
		return Self{done: done}
	end 'create'

	static function parse(text String) returns Self throws PercentError
		let value = try int.fromString(text) otherwise throw PercentError.outOfRange
		if value < 0 or value > 100 'range'
			throw PercentError.outOfRange
		end 'range'
		return Self{done: value as Percent}
	end 'parse'
end 'Progress'

function main() returns ExitCode
	let p = try Progress.parse("42") otherwise Progress.create(0)
	print("{p.done}%\n") // 42%
	return 0
end 'main'
```

---

## Common Errors

### Compile-Time Errors

A compile reports every independent error in the program at once. An error that follows from another is
covered by it: a call to a function whose declaration was refused, an argument typed by that function's
result, a closure written for its parameter, a conformance a refused `extension` would supply, or a use
of a binding whose initializer was refused, is reported through that refusal. A parse error abandons the
function body, initializer, member or declaration it is in, and the rest of its file is checked: a type,
union, interface or extension keeps its other members, and a use of the abandoned one, or a conformance
it was to supply, is reported through that error. One inside a
generic function's body, or one that leaves the file's block structure unreadable, fails the whole file. A
generic function's body is parsed for each instantiation, so it is checked once something instantiates it;
a generic type's methods are parsed with the type. An
abandoned body is unknown: what it waits for, writes and returns fits every check made of its callers and
its results. A type name that denotes nothing is reported where it is written, and a value of that type
is unresolved, so each use of it is covered by that report. An error inside one method's body covers that
method, and the rest of its type is checked. Dropped promises (**E3212**, **E3213**), target
refusals and the checks made while generating code are reported once the program has no other error, so
fixing every reported error can surface more.

Each example below is refused with the diagnostic shown.

**Type mismatch**

<!-- within:
function main() returns ExitCode
	...
	return 0
end 'main'
-->
```maxon error
let x = 5 + "string" // E2004: Cannot operate on int and String
```

**Missing return**

<!-- within:
typealias Tally = int(0 to 1000)

...
-->
```maxon error
function compute() returns Tally // E3013: missing return statement: 'compute'
	print("working\n")
end 'compute'
```

**Assigning to a `let`, or changing what it holds**

<!-- within:
function main() returns ExitCode
	...
	return 0
end 'main'
-->
```maxon error
let x = 5
x = 10 // E2013: 'x' is a let and cannot be reassigned
```

**A `var` started from a bare number**

<!-- within:
function main() returns ExitCode
	...
	return 0
end 'main'
-->
```maxon error
var total = 0 // E2004: A var cannot start from a bare number: write 'var name = expr as Type'.
```

**A value that stands alone as a statement**

<!-- within:
function main() returns ExitCode
	...
	return 0
end 'main'
-->
```maxon error
let z = 3
z // E2001: only a call can stand alone as a statement; bind the value with 'let', or discard it with '_ ='
```

**A missing `try`**

<!-- within:
enum ParseError implements Error
	empty
	invalidSyntax
end 'ParseError'

typealias Number = int(0 to 1000000)

function parseDigit(text String) returns Number throws ParseError
	if text == "" then throw ParseError.empty
	if text == "7" then return 7
	throw ParseError.invalidSyntax
end 'parseDigit'

function main() returns ExitCode
	...
	return 0
end 'main'
-->
```maxon error
let d = parseDigit("7") // E3057: throwing function requires try: 'parseDigit'
```

**An arithmetic operation that can fail, with no `try`**

<!-- within:
typealias Score = int(0 to 100)

...
-->
```maxon error
function bump(s Score) returns Score
	return s + 1 // E3057: the result of '+' may be above the maximum of Score, 100; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
end 'bump'
```

**Using a moved value**

<!-- within:
typealias Coordinate = int(0 to 100)

type Point
	export var x as Coordinate

	static function create(x Coordinate) returns Self
		return Self{x: x}
	end 'create'
end 'Point'

function main() returns ExitCode
	...
	return 0
end 'main'
-->
```maxon error
var a = Point.create(1)
var b = a
print("{a.x}\n") // E3102: use of moved value 'a': its ownership moved to another binding at an earlier bind or assignment
```

**Reaching raw memory from a program**

<!-- within:
function main() returns ExitCode
	...
	return 0
end 'main'
-->
```maxon error
// E3185: call to '__Builtins.currentProcessId' from outside the library tiers: '__Builtins' names a raw runtime intrinsic
let pid = __Builtins.currentProcessId()
```

The message ends with the call to write instead, `Process.id()`.

**A bare primitive type**

```maxon error
// E3005: Cannot use bare 'int' as a type. Define a typealias with range constraints
function half(n int) returns int
	return n
end 'half'
```

**Mixing typealiases**

<!-- within:
typealias Score = int(0 to 100)

typealias Meters = int(0 to 1000)

function main() returns ExitCode
	let score = 30 as Score
	let meters = 5 as Meters
	...
	return 0
end 'main'
-->
```maxon error
let bad = score + meters // E3005: operator '+' requires both operands to be the same type: 'Score' and 'Meters' are different typealiases — cast one side with 'as'
```

**A mismatched block label**

<!-- within:
typealias Key = int(0 to 10)

function report(x Key)
	...
end 'report'
-->
```maxon error
match x 'check'
	1 then print("one\n")
	default then print("other\n")
end 'wrong' // E2008: Mismatched end label: expected 'check', got 'wrong'
```

**An empty block**

<!-- within:
typealias Key = int(0 to 10)

function report(x Key)
	...
end 'report'
-->
```maxon error
if x > 0 'check'
end 'check' // E3082: empty block: 'check'
```

A block holding only a comment is empty too.

**A non-exhaustive match**

<!-- within:
enum Level
	trace
	info
	error
end 'Level'

function report(level Level)
	...
end 'report'
-->
```maxon error
match level 'filter'
	error then print("error!\n")
end 'filter' // E2026: match on enum 'Level' is not exhaustive, missing: trace, info
```

### Run-Time Behavior

Nothing in Maxon is undefined behaviour. An operation that can fail is covered by a `try` or proven safe at compile time (see [Range Checks](#range-checks)), so the events below are what is left at run time:

| Event | Behavior |
|-------|----------|
| `panic("…")` | the program prints `panic at <file>:<line>: <message>` to stderr and exits with code **2** |
| a recursion that outgrows its thread's stack | a panic: `stack overflow` |
| an index that may be past the end of a collection | `get`/`set` throw `ArrayError.indexOutOfBounds`, handled with `try`; an index the compiler proves inside needs no `try` |
| integer division or `mod` by zero, an integer result outside its range | throws `ArithmeticError`, handled with `try` |
| a second green thread calling `Scheduler.quiesce()` while another is waiting in it | `fatal error: runtime abort 123 (schedulerQuiesceWaiterTaken)` and exit code **2** |
| a broken runtime invariant — a bug in the compiler or its runtime | the program prints `fatal error: <reason>` to stderr and exits with code **2** |
| deadlock | `fatal error: all green threads are asleep - deadlock!`, a blank line and a line for each green thread that waits, naming what it waits for (`main awaits a reply of Keeper.later`, `main waits for the lock of the file data.lock, which this program holds`), and exit code **2** |

`maxon execute` and `maxon test` report these exit codes; see the [CLI reference](CLI_REFERENCE.md).

---

## Best Practices for AI Agents

These rules cover the mistakes code generators make most often when writing Maxon.

1. **Label every block and repeat the label on `end`.** `if x > 0 'positive'` … `end 'positive'`. Choose
   labels that say what the block does.

2. **Never use bare `int`, `float` or `float32` in a declaration.** Declare a typealias named for the purpose and use
   it for parameters, returns, fields and type arguments:

   ```maxon
   typealias Tally = int(0 to u64.max)

   typealias TallyArray = Array with Tally
   ```

3. **Pass the first argument positionally and name the rest.** `connect("localhost", port: 8080)`. The
   first argument may be named only when its parameter has a default.

4. **Construct records through a static factory.** `Point{x: 1}` is legal only inside `Point`'s own body;
   elsewhere call `Point.create(1)`.

5. **Prefer `let`.** Make a name a `var` only when it is reassigned: writing through a name (`push`, a field store)
   is not a reassignment. The compiler reports neither a `var` that is never reassigned nor a name that is never used,
   so this is the author's discipline; write `_` for a value you do not need.

6. **Handle every throwing call.** Write `try call() otherwise <fallback>`, `otherwise panic("why")` when
   failure is impossible, or a bare `try` inside a function that `throws` the same error type.

7. **Access collections through methods, with `try`.** There is no `items[i]`:

   <!-- within:
   typealias Level = int(0 to 100)

   typealias Levels = Array with Level

   function pick(items Levels, index ElementIndex)
   	...
   end 'pick'
   -->
   ```maxon fragment
   let value = try items.get(index) otherwise 0
   ```

8. **Guard divisions.** Use `try (a / b) otherwise …`, or give the divisor a range that excludes zero.

9. **Build strings with interpolation.** `"{name}: {count}"`; there is no `+` on `String`.

10. **Match exhaustively.** Name every enum or union case; put several on one arm with `or`, one per line;
    use `default panic("…")` or `default throws` instead of a plain `default`.

11. **Cast between typealiases explicitly.** Aliases with no common ancestor never mix; write `value as Target`.

12. **Use `clone()` for an independent copy.** Assigning a record moves it.

13. **Keep tests in `*.maxtest` files.** A test body calls assertions without `try`:

    ```maxon
    test 'adds two numbers'
    	Expect.equal(2 + 2, expected: 4)
    end 'adds two numbers'
    ```

---

## The Runtime Tier

This section is for contributors to the compiler and runtime; ordinary programs never meet these rules.

`runtime/` sits at the checkout root beside `stdlib/`, and the compiler loads both on every compile. Its
`.maxon` files are a privileged source tier: they parse, type-check and lower like any other file, but the
runtime compiled into every program is written there, in Maxon, rather than built as IR inside the compiler.
Two rules that hold everywhere else are lifted for these files, and two that hold nowhere else are imposed on
them.

**The two directories travel together.** The compiler finds `stdlib/` by walking up from its own executable
and reaches `runtime/` as its sibling, so a compiler with only one of them beside it cannot compile anything.
Release archives, the install scripts, the Docker image and the Homebrew formula all ship both.

### What a Runtime File May Do

| Privilege | Why |
|-----------|-----|
| Declare a `__`-prefixed name — the **E2051** reservation that keeps other code out of that space is lifted | the prefix is the runtime's own name space |
| Declare `maxon_force_segfault` — the one runtime entry without the prefix, because a backtrace prints it; E2051 reserves the name everywhere else | a second free function of that name would rename the runtime's symbol |
| Call a `__Raw.*` intrinsic — the closed table of raw machine and OS operations | a runtime is written on that floor |

A `__Raw` call from outside `runtime/` is **E3152**; a test of the runtime, a file below `tests/runtime/`, is compiled
as one more file of the tier by every command and may call it. The privilege belongs to the tier, so no wrapper or
re-export carries it out. A runtime entry is unreachable from outside the tier: calling one is **E3004**, and
naming one as a function value (`let f = __parallel_boundary`) is **E3155**.

### What a Runtime File May Not Do

| Restriction | Code |
|-------------|------|
| Use a managed value — in a type it spells (a field, return, parameter or cast target) or in a binding whose type is inferred — because reference counting calls into the runtime this tier defines | **E3153** |
| Declare anything `export` or `public` — `runtime/` is linked into every program, so an `export` or `public` name would collide with the programs it is part of | **E3154** |
