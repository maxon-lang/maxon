---
title: Text
description: String, Character, Ascii, Unicode, and CharacterSet.
sidebar:
  order: 2
---

## String

`String` is an immutable-by-default UTF-8 string. Its unit of iteration and counting is the **grapheme
cluster**, a user-perceived character: `"é👍🏽".count()` is 2, although it is 10 bytes and 3 codepoints.
Positions are `StringIndex` values, which carry both a grapheme index and a byte position so stepping
never rescans the string.

`String` implements `Hashable`, `Equatable`, `Comparable` (byte order, a shorter prefix first), `Stringable`, `Iterable`
(over `Character`) and `Cloneable`.

```maxon
function main() returns ExitCode
	let s = "Hello, World"
	let parts = "a,b,,c".split(",")
	print("{parts.count()}\n")
	print("{"x-y-z".replace("-", with: "+")} {"x-y-z".replaceFirst("-", with: "+")}\n")
	let start = s.startIndex()
	let comma = try s.findFirst(",") otherwise s.endIndex()
	let head = s.slice(start, endIndex: comma)
	let five = s.sliceLength(start, length: 5)
	print("{comma.charIndex()} {head} {five}\n")
	for c in "héllo" 'each'
		print("[{c}]")
	end 'each'
	print("\n{"  padded  ".trim()}|{"Hello".toUpper()}\n")
	return 0
end 'main'
```

Output: `4`, `x+y+z x+y-z`, `5 Hello Hello`, `[h][é][l][l][o]`, `padded|HELLO`.

### Construction and conversion

| Member | Returns | Description |
|--------|---------|-------------|
| `String.from(bytes ByteArray)` | `String` | A string over the bytes. The bytes are not validated as UTF-8. |
| `String.init(managed)` | `String` | The compiler's literal initializer, over library-tier storage; programs write a literal. |
| `toByteArray()` | `ByteArray` | The UTF-8 bytes as a new, independent array. |
| `cstr()` | `cstring` | Library tier (E3185 elsewhere): a NUL-terminated view of the bytes, for an intrinsic that takes `cstring`. Valid while the string is alive and unmodified. |
| `clone()` | `String` | An independent copy; writes to either never show through the other. |
| `toString()` | `String` | The string's own text, a copy: what `Stringable` asks of every type. |

### Properties

| Member | Returns | Description |
|--------|---------|-------------|
| `count()` | `GraphemeIndex` | Number of grapheme clusters. O(n) for non-ASCII text; cache it if you need it repeatedly. |
| `byteLength()` | `BytePos` | Number of UTF-8 bytes. |
| `isEmpty()` | `bool` | True when the string has no bytes. |
| `isAscii()` | `bool` | True when every byte is below 128. |
| `hash()` | `HashValue` | The [`Hasher`](/docs/stdlib/data/#hasher) fold of the string's UTF-8 bytes, so it differs between processes. |
| `equals(other String)` | `bool` | Byte-wise equality; `==` calls it. |
| `compare(other String)` | `Ordering` | Orders by the bytes, a shorter string that the other starts with first; `<`, `<=`, `>` and `>=` call it. |
| `readWord64(at)`, `readWord32(at)`, `readWord16(at)` | `Word64`, `Word32`, `Word16` | The 8, 4 or 2 bytes from byte `at` on as one word. The word is little-endian on every target: the byte at `at` is its least significant byte. A `ByteArray` has the same reads, and `writeWord64(at, value:)`, `writeWord32`, `writeWord16`, `appendWord64(w)`, `appendWord32` and `appendWord16` for writing. |

### Search

| Member | Returns | Description |
|--------|---------|-------------|
| `contains(needle String)` | `bool` | Substring test. |
| `containsCharacter(character Character)` | `bool` | Character test. |
| `startsWith(prefix String)` | `bool` | Prefix test. |
| `endsWith(suffix String)` | `bool` | Suffix test. |
| `findFirst(needle String)` | `StringIndex` | First occurrence. Throws `StringError.notFound`. |
| `findLast(needle String)` | `StringIndex` | Last occurrence. Throws `StringError.notFound`. |

### Indexing and Slicing

| Member | Returns | Description |
|--------|---------|-------------|
| `startIndex()` | `StringIndex` | Index of the first grapheme. |
| `endIndex()` | `StringIndex` | One past the last grapheme. |
| `indexAfter(idx StringIndex)` | `StringIndex` | Next grapheme boundary. Throws `StringError` at `endIndex()`. |
| `indexBefore(idx StringIndex)` | `StringIndex` | Previous grapheme boundary. Throws `StringError` at `startIndex()`. |
| `charAt(idx StringIndex)` | `Character` | The grapheme at `idx`. |
| `slice(start StringIndex, endIndex StringIndex)` | `borrowed String` | A view of the graphemes in `[start, endIndex)`. |
| `sliceLength(start StringIndex, length GraphemeIndex)` | `borrowed String` | A view of `length` graphemes starting at `start`. |
| `sliceBytes(start Count, endPos Count)` | `borrowed String` | A view of the bytes from byte `start` to byte `endPos`. |

A slice, like `trim`, `trimStart` and `trimEnd`, is a view of the receiver's bytes made with no allocation and no copy. A view is read, compared, interpolated and sliced again, and a `let` or `var` that holds one keeps the receiver alive and unchanged until its last use (a change to the receiver first is E3186). Storing a view in a field or an element, returning it or passing it `consumes` is E3901 (E3900 from a `let`); copy it with `.clone()` first.

`StringIndex` implements `Equatable` and `Comparable`:

| `StringIndex` member | Returns | Description |
|----------------------|---------|-------------|
| `charIndex()` | `GraphemeIndex` | Grapheme position. |
| `bytePos()` | `BytePos` | UTF-8 byte offset. |
| `equals(other StringIndex)` | `bool` | True when both have the same grapheme index. |
| `compare(other StringIndex)` | `Ordering` | Orders by grapheme index. |

```maxon
function main() returns ExitCode
	let s = "héllo"
	var i = s.endIndex()
	while i != s.startIndex() 'backwards'
		i = try s.indexBefore(i) otherwise break
		print("{s.charAt(i)}")
	end 'backwards'
	print("\n")
	return 0
end 'main'
```

Output: `olléh`.

### Transforming

| Member | Returns | Description |
|--------|---------|-------------|
| `split(delimiter String)` | `StringArray` | The pieces between delimiters, empty pieces included. An empty delimiter, or an empty string, gives a one-element array. |
| `replace(old String, with String)` | `String` | Every occurrence replaced. An empty `old` returns a copy. |
| `replaceFirst(old String, with String)` | `String` | The first occurrence replaced. |
| `splitOn(chars CharacterSet = CharacterSet.whitespacesAndNewlines)` | `StringArray` | The pieces between runs of the clusters `chars` holds, none empty. |
| `cutPrefix(prefix String)` | `borrowed String` | The string after `prefix`, as Go's `strings.CutPrefix` cuts it, a view of the receiver. Throws `StringError.notFound` where the string does not start with `prefix`; Go's `TrimPrefix` is `try text.cutPrefix(prefix) otherwise text`. |
| `cutSuffix(suffix String)` | `borrowed String` | The string before `suffix`, as `strings.CutSuffix` cuts it. Throws `StringError.notFound` where the string does not end with `suffix`. |
| `lines()` | `StringArray` | The lines as Go's `bufio.ScanLines` reads them: cut at each LF, a CR before it dropped, no line after a final LF (an empty string has none), a CR inside a line kept. Each line is a copy. |
| `repeated(count Count)` | `String` | The string written `count` times. |
| `countOccurrences(needle String)` | `Count` | How many occurrences of `needle` there are that do not overlap. |
| `toLower()` | `String` | ASCII `A`–`Z` lowered; other characters are unchanged. |
| `toUpper()` | `String` | ASCII `a`–`z` raised; other characters are unchanged (`"Héllo".toUpper()` is `"HéLLO"`). |

### Trimming

| Member | Returns | Description |
|--------|---------|-------------|
| `trim(chars CharacterSet = CharacterSet.whitespacesAndNewlines)` | `borrowed String` | Remove characters in `chars` from both ends; by default Unicode whitespace and newlines. |
| `trimStart(chars CharacterSet = CharacterSet.whitespacesAndNewlines)` | `borrowed String` | From the start only. |
| `trimEnd(chars CharacterSet = CharacterSet.whitespacesAndNewlines)` | `borrowed String` | From the end only. |

Trimming walks grapheme clusters, so
`"\r\n"` is one unit: a set holding `'\r'` but not `"\r\n"` trims neither.

### Views

| Member | Returns | Iterates |
|--------|---------|----------|
| `bytes()` | `ByteView` | Each UTF-8 `Byte` |
| `codepoints()` | `CodepointView` | Each `Codepoint` |
| `utf16()` | `UTF16View` | Each UTF-16 code unit |
| `createIterator()` | `StringIterator` | Each `Character` (what `for c in s` uses) |

Each view has `count()` and `createIterator()`, and works in `for`-`in`. A `ByteView`'s `count()` is a
`BytePos`; a `CodepointView`'s and a `UTF16View`'s is a `Count`. A view reads the string's own bytes in place.
`StringIterator` implements `Iterator with String`, each element a view of the string's next grapheme cluster:

| `StringIterator` member | Returns | Throws | Description |
|-------------------------|---------|--------|-------------|
| `current()` | `borrowed String` | — | The grapheme cluster at the position, lent as a view of the string. |
| `advance()` | — | `IterationError` | Moves to the next cluster; `exhausted` at the last. |

### Building a String

There is no `StringBuilder` and no `String.append`. A `String` is built by interpolation, and an interpolation assigned back
to the `String` it starts with, `s = "{s}{x}"`, appends in place: the growth is geometric, so appending in a loop is
amortized constant time per byte, and an interpolation is one allocation with each part written into place.

```maxon
function main() returns ExitCode
	var text = ""
	for i in 1 to 3 'each'
		text = "{text}item {i};"
	end 'each'
	print("{text} {text.isEmpty()}\n")
	return 0
end 'main'
```

Output: `item 1;item 2;item 3; false`.

### Errors and aliases

```maxon
enum StringError implements Error
	notFound
	invalidIndex
end 'StringError'
```

`BytePos` and `GraphemeIndex` are both `int(0 to u64.max)`.

## Character

`Character` is one grapheme cluster: a character literal such as `'é'` or `'👍🏽'`, or what iterating a
`String` yields. It implements `Hashable`, `Equatable`, `Comparable` (byte-wise), `Stringable` and
`Cloneable`, and it works as the bound of a range: `for c in 'a' to 'e'`.

| Member | Returns | Description |
|--------|---------|-------------|
| `byteLength()` | `Count` | UTF-8 bytes in the cluster. |
| `codepoint()` | `Codepoint` | The first codepoint of the cluster. |
| `codepoints()` | `CodepointView` | Every codepoint of the cluster. |
| `bytes()` | `ByteView` | The UTF-8 bytes. |
| `asciiValue()` | `AsciiValue` | The value 0–127 of a single-byte ASCII character. Throws `CharacterError.notAscii` otherwise. |
| `advanceBy(n CodepointDelta)` | `Character` | The character `n` scalar values away, in either direction; the surrogate block U+D800 to U+DFFF is not counted. |
| `Character.fromString(input String)` | `Character` | The character the text is, when the text is exactly one grapheme cluster; an empty text, or one of several clusters, throws `ParseError.invalidFormat`. |
| `clone()` | `Character` | An independent copy. |
| `equals(other Character)`, `compare(other Character)`, `hash()` | | Interface conformances. `hash()` is the `String.hash()` of the cluster's UTF-8 bytes. |

```maxon
enum CharacterError implements Error
	notAscii
end 'CharacterError'
```

`AsciiValue` is `int(0 to 127)`; `Codepoint` is `int(0 to 1114111)`.

```maxon
function main() returns ExitCode
	let e = 'é'
	let a = try 'A'.asciiValue() otherwise 0
	let refused = try e.asciiValue() otherwise 0
	print("{e.codepoint()} {e.byteLength()} {a} {refused}\n")
	return 0
end 'main'
```

Output: `233 2 65 0`.

## Ascii

`Ascii` classifies a `Character` by ASCII rules only; any character outside ASCII answers `false`. For
Unicode classification use [CharacterSet](#characterset).

| Function | True when the character is |
|----------|----------------------------|
| `Ascii.isDigit(c Character)` | `0`–`9` |
| `Ascii.isAlpha(c Character)` | `a`–`z` or `A`–`Z` |
| `Ascii.isAlphanumeric(c Character)` | a letter or a digit |
| `Ascii.isUpper(c Character)` | `A`–`Z` |
| `Ascii.isLower(c Character)` | `a`–`z` |
| `Ascii.isWhitespace(c Character)` | space, tab, `\n` or `\r` |

```maxon
function main() returns ExitCode
	print("{Ascii.isDigit('7')} {Ascii.isAlpha('é')} {Ascii.isUpper('Q')} {Ascii.isWhitespace('\t')}\n")
	return 0
end 'main'
```

Output: `true false true true`.

## Unicode

| Function | Returns | Description |
|----------|---------|-------------|
| `Unicode.isWhitespace(cp Codepoint)` | `bool` | True for every codepoint with the Unicode `White_Space` property: tab through carriage return, space, NEL, no-break space, the U+2000 space block, line and paragraph separators, and the other spaces. |
| `Unicode.isPrint(cp Codepoint)` | `bool` | True for a codepoint that prints, as Go's `unicode.IsPrint` decides it: a letter, mark, number, punctuation or symbol by Unicode 16's general categories, or the space U+0020. No other space, no control or format character, surrogate, private-use or unassigned codepoint prints. |

| Function | Returns | Description |
|----------|---------|-------------|
| `unicodeGeneralCategory(cp Codepoint)` | `GeneralCategory` | The Unicode 16 General_Category of `cp`, the number of its category in the table below. A free function, not a member of `Unicode`. |

| Name | Definition | Description |
|------|------------|-------------|
| `GeneralCategory` | `int(0 to 29)` | A general category's number: 0 `Cn` (unassigned); 1 `Lu`, 2 `Ll`, 3 `Lt`, 4 `Lm`, 5 `Lo`; 6 `Mn`, 7 `Mc`, 8 `Me`; 9 `Nd`, 10 `Nl`, 11 `No`; 12 `Pc`, 13 `Pd`, 14 `Pe`, 15 `Pf`, 16 `Pi`, 17 `Po`, 18 `Ps`; 19 `Sc`, 20 `Sk`, 21 `Sm`, 22 `So`; 23 `Zs`, 24 `Zl`, 25 `Zp`; 26 `Cc`, 27 `Cf`, 28 `Co`, 29 `Cs`. |

```maxon
function main() returns ExitCode
	print("{Unicode.isWhitespace(32)} {Unicode.isWhitespace(160)} {Unicode.isWhitespace(65)}\n")
	print("{Unicode.isPrint(32)} {Unicode.isPrint(160)} {Unicode.isPrint(0x4E2D)}\n")
	return 0
end 'main'
```

Output: `true true false` and `true false true`.

## CharacterSet

A `CharacterSet` is a set of characters defined by Unicode general categories, explicit members, or both.
It is what the `String` trimming methods take. The presets below are `public static let` constants: constant
data, read as `CharacterSet.letters` with no call. `from` builds a set of exactly the characters given.

| Member | Contents |
|--------|----------|
| `CharacterSet.whitespaces` | Space separators (Zs) and tab — no newlines |
| `CharacterSet.newlines` | LF, CR, CRLF, VT, FF, NEL, line and paragraph separators |
| `CharacterSet.whitespacesAndNewlines` | Both of the above |
| `CharacterSet.decimalDigits` | Decimal digits (Nd) |
| `CharacterSet.letters` | Letters and marks (L\*, M\*) |
| `CharacterSet.lowercaseLetters` | Lowercase letters (Ll) |
| `CharacterSet.uppercaseLetters` | Uppercase and titlecase letters (Lu, Lt) |
| `CharacterSet.alphanumerics` | Letters, marks and numbers (L\*, M\*, N\*) |
| `CharacterSet.punctuation` | Punctuation (P\*) |
| `CharacterSet.symbols` | Symbols (S\*) |
| `CharacterSet.controlCharacters` | Control and format characters (Cc, Cf) |
| `CharacterSet.from(chars CharSet)` | A function, not a preset: exactly the characters given; `CharSet` is `Set with Character` |

| Member | Returns | Description |
|--------|---------|-------------|
| `contains(c Character)` | `bool` | True when `c` is a member or falls in one of the set's categories. |

```maxon
function main() returns ExitCode
	var members = CharSet.create()
	members.insert('x')
	members.insert('y')
	let xy = CharacterSet.from(members)
	print("[{"xyhixy".trim(xy)}] [{"123abc456".trim(CharacterSet.decimalDigits)}]\n")
	print("{CharacterSet.symbols.contains('$')} {CharacterSet.lowercaseLetters.contains('ß')}\n")
	return 0
end 'main'
```

Output: `[hi] [abc]` and `true true`.

## Strconv

`Strconv` writes text between quotes with Go's escapes, as Go's `strconv` package quotes a string or a rune: the form
Go's `%q` prints and a Go program reads back. It is not the quoting of a Maxon literal, which `"{text:q}"` writes.

| Member | Returns | Description |
|--------|---------|-------------|
| `Strconv.quote(text String)` | `String` | `text` between double quotes, as Go's `strconv.Quote` writes it. |
| `Strconv.appendQuote(text String, mutates into ByteArray)` | — | The same, written after the bytes of `into` with no String made, as Go's `strconv.AppendQuote`. |
| `Strconv.quoteRune(rune Codepoint)` | `String` | `rune` between single quotes, as Go's `strconv.QuoteRune` writes it. A surrogate is written as U+FFFD. |

What each codepoint is written as:

| Codepoint | Written as |
|-----------|------------|
| The quote (`"`, or `'` in `quoteRune`) and `\` | Itself after a backslash. |
| One that prints (`Unicode.isPrint`) | Itself. |
| BEL, BS, FF, LF, CR, HT and VT | `\a`, `\b`, `\f`, `\n`, `\r`, `\t` and `\v`. |
| Any other control below U+0020, and DEL | `\xNN`. |
| Any other below U+10000 | `\uNNNN`. |
| Any other | `\UNNNNNNNN`. |
| A byte of `text` that starts no well-formed UTF-8 sequence | `\xNN`, that byte alone; the next byte is read afresh. |

The hex digits are lower case. A byte that starts no well-formed sequence is a continuation byte, an overlong form, a
surrogate, a value past U+10FFFF or the start of a sequence the text ends inside.

```maxon
function main() returns ExitCode
	print("{Strconv.quote("tab\there \"é\"")}\n")
	print("{Strconv.quote(String.from(ByteArray from [0x61, 0xFF, 0xC2, 0xA0]))}\n")
	print("{Strconv.quoteRune(0x27)} {Strconv.quoteRune(0x1F600)} {Strconv.quoteRune(0xE0001)}\n")
	return 0
end 'main'
```

Output: `"tab\there \"é\""`, `"a\xff\u00a0"` and `'\'' '😀' '\U000e0001'`.

### Maxon source text

| Function | Returns | Description |
|----------|---------|-------------|
| `writeLineIfs(text String)` | `String` | Maxon text in the formatter's layout with every block `if` that the single-line form says the same written in that form: an `if` with no `else` whose block is one statement that the form takes, with no comment on its lines, none of them inside a byte string or a block comment, no `break` or `continue` in it that names its label, and a single-line form at most 120 columns wide, a tab of its indent taking four. Programs that write Maxon as text (the converter, the generators) put what they write through it. |

## Markdown

`Markdown` reads the structure of a Markdown document (its fenced blocks, the cases of a spec file and its comment
lines) and the white space around a line's content, so that every reader of a document (the compiler's formatter,
its spec runner, the gate's samples step and the converter) finds the same blocks and comment lines. What a
fence's tag means stays with each reader. A comment line is a line that opens with `<!--`; the spec files'
`<!-- test: name -->` and `<!-- env: NAME=VALUE -->` lines are such.

| Member | Returns | Description |
|--------|---------|-------------|
| `Markdown.commentAt(text String, at Count, until Count)` | `Option with MarkdownComment` | The comment that the line of `text` from byte `at` until byte `until` holds, or none when the line, with its trailing white space left out, does not start with `<!--`. |
| `Markdown.commentKey(body String)` | `String` | The word a comment's body starts with, before its first `:`, or the whole body when it has none, with the white space at both ends left out. |
| `Markdown.commentValue(body String)` | `Option with String` | The text after the body's first `:`, with the white space at both ends left out, or none where the body has no `:`. A body that ends at its `:` holds the empty text, which is not none. |
| `Markdown.commentText(body String)` | `String` | The comment line that holds `body`: `<!-- body -->`. |
| `Markdown.commentOpener()` | `String` | What opens a comment, `<!--`. |
| `Markdown.commentCloser()` | `String` | What closes a comment, `-->`. |
| `Markdown.maxonFenceTag()` | `String` | The tag that marks a fenced block as Maxon, `maxon`, and in a spec case its source. |
| `Markdown.testsHeading()` | `String` | The heading of a spec file's section of cases, `## Tests`. |
| `Markdown.caseBlockRole(tag String)` | `CaseBlockRole` | What a fenced block tagged `tag` is to the test of the spec case that holds it: `source` for `maxon`, `prose` for no tag or `text`, and `result` for any other tag, which says what the run must print, exit with or be refused with. |
| `Markdown.indentEnd(text String, begin Count, until Count)` | `Count` | Where the text from `begin` until `until` starts once the spaces and tabs that indent it are left out. |
| `Markdown.trimStart(text String, begin Count, until Count)` | `Count` | Where the text from `begin` until `until` starts once its leading white space (a space, a tab, a line feed, a vertical tab, a form feed and a carriage return) is left out. |
| `Markdown.trimEnd(text String, begin Count, until Count)` | `Count` | Where the text from `begin` until `until` ends once its trailing white space is left out. |
| `Markdown.startsWithAt(text String, at Count, until Count, prefix String)` | `bool` | Whether the text from `at` until `until` starts with `prefix`. |
| `Markdown.indexOfByte(text String, c Byte, at Count, until Count)` | `Count` | Where the first byte `c` of the text from `at` until `until` is, or `until` when there is none. |

### MarkdownComment

A `MarkdownComment` is what `commentAt` finds:

| Member | Type | Description |
|--------|------|-------------|
| `body` | `String` | The text between `<!--` and the `-->` that ends the line, with the white space at both ends left out, so that `<!--  test: x -->` and `<!-- test: x<TAB>-->` read alike. Where the line has no `-->`, the rest of the line. |
| `closed` | `bool` | Whether the line ends with `-->`. |
| `opensCase()` | `bool` | Whether the comment is the marker that opens a spec case: its key is `test`. |
| `caseName()` | `Option with String` | The name the marker gives its case: the text after its `test:`, or none where the marker has no `:`. |

```maxon
function main() returns ExitCode
	let line = "<!--  test: counts in order\t-->"
	let found = Markdown.commentAt(line, at: 0, until: line.byteLength())
	if not found.isSome() then return 1
	let comment = found.unwrap()
	print("{comment.body}|{comment.closed}|{comment.opensCase()}|{comment.caseName().unwrap()}\n")
	print("{Markdown.commentText(Markdown.commentKey("env: A=1"))}\n")
	return 0
end 'main'
```

Output: `test: counts in order|true|true|counts in order` and `<!-- env -->`.

### MarkdownDocument

`MarkdownDocument.scan(text String)` reads a document's structure. A fence of three or more backticks after the
line's indent, then the block's tag, which holds no backtick, opens a fenced block (a line such as
` ```x ``` and more ` is prose with inline code), and a line of at least as many backticks and nothing
else closes it: a line with text after its backticks does not. A block that no line closes runs to the end of the
document. A heading or a comment line counts only outside a fenced block and at the start of its line; a heading
ends the case before it, and only what follows the `## Tests` heading holds cases. Offsets are bytes of the text,
and lines are counted from 1.

| Member | Type | Description |
|--------|------|-------------|
| `MarkdownDocument.scan(text String)` | `MarkdownDocument` | The structure of the document `text`. |
| `blocks` | `Array with FencedBlock` | The document's fenced blocks, in text order. |
| `cases` | `Array with SpecCase` | The spec cases of the `## Tests` section, in text order. |
| `tests` | `Option with Count` | The line of the document's first `## Tests` heading, or none where it has none. |
| `loose` | `Array with PlacedComment` | The comment lines that no case holds: in the Tests section every one, and above it the markers of a case. |

```maxon
function main() returns ExitCode
	let doc = MarkdownDocument.scan("## Tests\n<!-- test: one -->\n  ```maxon\n  main\n  ```\n```stdout\nx\n")
	for block in doc.blocks 'blocks'
		print("{block.tag}|[{block.indent}]|{block.line}|{block.closeLine}|{block.closed}\n")
	end 'blocks'
	print("{doc.cases.count()}\n")
	return 0
end 'main'
```

Output: `maxon|[  ]|3|5|true`, `stdout|[]|6|8|false` (the file ends inside it) and `1`.

### FencedBlock

A `FencedBlock`:

| Member | Type | Description |
|--------|------|-------------|
| `tag` | `String` | The text after the opening fence's backticks, with the white space at both ends left out: empty for a fence with none. |
| `indent` | `String` | The spaces and tabs before the opening fence. |
| `open` | `Count` | Where the opening fence's line starts. |
| `line` | `Count` | The opening fence's line. |
| `begin` | `Count` | Where the block's text starts: the line after the opening fence. |
| `until` | `Count` | Where the block's text ends: where the closing fence's line starts, or the text's length. |
| `after` | `Count` | Where the text after the closing fence's line starts, or the text's length. |
| `closeLine` | `Count` | The closing fence's line, or one past the document's last line when no line closes the block. |
| `closed` | `bool` | Whether a line closes the block. |
| `inCase` | `bool` | Whether the block belongs to a spec case. |
| `inner` | `Option with Count` | The line of the first fence inside the block that has a tag and as many backticks as would close it, one its author meant to open a block of its own; none when the block holds none. |

### SpecCase

A `SpecCase` is a `<!-- test: name -->` line of the `## Tests` section, with the comment lines and the fenced blocks
that follow it up to the next marker or heading:

| Member | Type | Description |
|--------|------|-------------|
| `marker` | `PlacedComment` | The marker's comment line, whose `caseName()` names the case. |
| `next` | `Count` | Where the line after the marker starts. |
| `comments` | `Array with PlacedComment` | The comment lines between the marker and the next marker or heading. |
| `firstBlock`, `untilBlock` | `Count` | The case's blocks are those of the document's `blocks` from `firstBlock` until `untilBlock`. |

### PlacedComment

A `PlacedComment` is a comment line of a document and its line, counted from 1:

| Member | Type | Description |
|--------|------|-------------|
| `comment` | `MarkdownComment` | The comment. |
| `line` | `Count` | Its line. |

### CaseBlockRole

`CaseBlockRole` is what `Markdown.caseBlockRole` answers for a fenced block of a spec case:

```maxon
enum CaseBlockRole
	source
	prose
	result
end 'CaseBlockRole'
```

`source` is the program the test runs, a block tagged `maxon`; `prose` holds nothing of the test; `result` says by its tag what the run must print, exit with or be refused with.
