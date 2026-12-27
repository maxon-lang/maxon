+++
name = "json"
version = "6"
title = "JSON (JavaScript Object Notation)"
keywords = ["serialization", "data-interchange", "text-format"]

[api]
functions = ["parse", "serialize"]
types = ["JsonValue", "JsonError"]

[references]
items = [
  { label = "RFC 8259", url = "https://www.rfc-editor.org/rfc/rfc8259.html" },
  { label = "ECMA-404", url = "https://www.ecma-international.org/publications-and-standards/standards/ecma-404/" },
]

[test-vectors]
inline = true
+++

## Overview

This spec defines a JSON library with two functions:

- **parse** -- reads a UTF-8 JSON string and returns the equivalent native data structure.
- **serialize** -- takes a native data structure and produces a conforming UTF-8 JSON string.

Covers the complete JSON grammar as defined in RFC 8259 / ECMA-404.

**Out of scope:** JSON Pointer (RFC 6901), JSON Patch (RFC 6902), JSON Schema, JSON5, JSONC, JSON Lines / NDJSON, streaming / incremental APIs, JSON-LD.

## Types

### JsonValue

A tagged union representing any JSON value. Map to the language's native representation (e.g., `any` in Go, with an ordered type for Objects because a Go map loses key order, `serde_json::Value` in Rust, `any` in TypeScript).

```pseudocode
type JsonValue =
  | Null
  | Bool(Bool)
  | Number(Float)                     // IEEE 754 double-precision
  | String(String)                    // Unicode string
  | Array([JsonValue])
  | Object(Map<String, JsonValue>)    // ordered by insertion
```

**Language mapping guidance:**

- Sum types (Rust, Haskell): use an enum directly.
- Dynamic typing (Python, JS): use native types (dict, list, str, float, bool, None).
- Interface types (Go, Java): use an interface with type assertion/switch.

### JsonError

```pseudocode
type JsonError =
  | SyntaxError(message: String, offset: Int, line: Int, column: Int)
  | DepthLimitExceeded(limit: Int)
  | InvalidUtf8(offset: Int)
  | InvalidSurrogate(offset: Int)
  | NumberOverflow(raw: String)
  | SerializeError(message: String)
```

Implementations MAY collapse this into a single error type with a code/kind field. The fields that say where:

- `offset` is the 0-based offset in bytes of the UTF-8 text, a skipped BOM included.
- `line` is 1 plus the number of LF characters before `offset`. A CR alone starts no line.
- `column` is 1 plus the number of bytes between the last LF before `offset` (or the start of the text) and `offset`.
- A host whose strings are not indexed by byte MAY count `offset` and `column` in its own unit (UTF-16 code units in JavaScript, code points in Python). It documents which.

**Limits fixed by this spec:**

| Name | Value | Meaning |
|---|---|---|
| `MAX_DEPTH` | 512 | Deepest container nesting `parse` accepts and `serialize` emits. |

**When each variant is returned:**

| Variant | Function | Returned when |
|---|---|---|
| `SyntaxError` | `parse` | The input violates the grammar, is empty or whitespace-only, or has anything but whitespace after the value. This is also the error for a malformed escape, an unescaped control character and a bad `\u` escape that is not a surrogate problem. |
| `DepthLimitExceeded` | `parse`, `serialize` | Containers nest deeper than `MAX_DEPTH`. `limit` is 512. |
| `InvalidUtf8` | `parse` (byte-oriented entry points only) | The input bytes are not well-formed UTF-8, a surrogate code point's bytes included. `offset` is the first byte of the ill-formed sequence. |
| `InvalidSurrogate` | `parse` | A `\u` escape is an unpaired surrogate (rules under parse), or the host's string holds a raw one. |
| `NumberOverflow` | `parse` | A number's value rounds to infinity as an IEEE 754 double. `raw` is the number's text. |
| `SerializeError` | `serialize` | A Number is NaN or an infinity, a String (a key included) is not well-formed Unicode, or `indent` is negative. |

**Depth.** A scalar has depth 0. An Array or Object has depth 1 plus the greatest depth of its elements or member values, so `[]` and `{}` have depth 1 and `[[]]` has depth 2. A value is within the limit when its depth is at most `MAX_DEPTH`. Depth is nesting, not a count: sibling containers and brackets inside strings never add to it.

## Functions

### parse

```pseudocode
parse(input: String) -> JsonValue | JsonError
```

Reads a UTF-8 JSON text and returns the parsed value.

**Parameters:**

| Name | Type | Required | Description |
|---|---|---|---|
| `input` | String | yes | A UTF-8 encoded JSON text |

**Returns:** `JsonValue` on success, `JsonError` on failure.

**Algorithm:**

1. Skip optional UTF-8 BOM (bytes `EF BB BF`) at start of input.
2. Skip whitespace (space, tab, LF, CR).
3. Parse a single JSON value according to the grammar:
   - `{` -- parse object: alternating string keys, `:`, values, separated by `,`
   - `[` -- parse array: values separated by `,`
   - `"` -- parse string: handle escape sequences (`\\`, `\"`, `\/`, `\b`, `\f`, `\n`, `\r`, `\t`, `\uXXXX` with surrogate pair decoding)
   - `-` or `0`-`9` -- parse number: sign, integer part (no leading zeros), optional fraction, optional exponent
   - `t` -- parse `true`
   - `f` -- parse `false`
   - `n` -- parse `null`
4. Skip trailing whitespace.
5. If any input remains after the value, return `SyntaxError`.
6. If the input is empty or whitespace-only, return `SyntaxError`.

**Rules the steps above rely on:**

- **Whitespace** is exactly space (U+0020), tab (U+0009), LF (U+000A) and CR (U+000D), wherever the grammar's `ws` appears. Every other character (vertical tab, form feed, no-break space, an ideographic space, NUL) is not whitespace and is a `SyntaxError` outside a string.
- **Top level.** Any JSON value may be the whole text (`42`, `"x"`, `null`), per RFC 8259. Exactly one value is allowed: `{}{}`, `[1][2]` and newline-separated values are a `SyntaxError`.
- **Keywords** are exactly lowercase `true`, `false`, `null`, and each must end the token: `truee` and `nulll` are a `SyntaxError`, as are `True`, `NULL`, `nil`, `NaN`, `Infinity`, `-Infinity` and `undefined`.
- **Strings, raw characters.** An unescaped character is any of U+0020-U+0021, U+0023-U+005B and U+005D onward (including U+007F and every non-ASCII character).
- **Strings, control characters.** A raw character below U+0020 (NUL, LF, TAB, CR, ...) inside a string is a `SyntaxError`; it must be written as an escape. An unterminated string is a `SyntaxError`.
- **Strings, escapes.** A backslash followed by any character other than `"`, `\`, `/`, `b`, `f`, `n`, `r`, `t` or `u` is a `SyntaxError` (so `\a`, `\'`, `\0`, `\x41` and an uppercase `\U` are).
- **Strings, `\u`.** `\u` must be followed by exactly four hexadecimal digits, upper or lower case, and each must be a hex digit (`\u+041` and `\u 041` are a `SyntaxError`).
- **Surrogate pairs.** After decoding a `\uXXXX` escape with XXXX in D800-DBFF (a high surrogate), the next six characters MUST be a `\u` escape with XXXX in DC00-DFFF (a low surrogate); the two decode to one code point (U+10000-U+10FFFF).
- **Lone high surrogate.** If the six characters after a high surrogate are anything else (end of the string, another character, a different escape, an escape that is not a low surrogate, or a truncated or malformed escape), return `InvalidSurrogate` at the high surrogate's escape, without examining what follows.
- **Lone low surrogate.** A low surrogate escape (DC00-DFFF) that did not just complete a pair is `InvalidSurrogate`. Escapes just outside the range (`\uD7FF`, `\uE000`) are ordinary characters. All of this applies to object keys as well as values.
- **Numbers, grammar.** Follow the grammar exactly: an optional `-`, then `0` or a nonzero digit followed by digits (so `00`, `-00`, `01` are a `SyntaxError`), then an optional `.` with one or more digits (`5.`, `.5`, `-.5`, `1.e3` are a `SyntaxError`), then an optional `e`/`E` with an optional sign and one or more digits (`1e`, `1e+` are a `SyntaxError`).
- **Numbers, forbidden forms.** A leading `+`, a hex, octal or binary prefix, digit separators and whitespace after `-` are a `SyntaxError`.
- **Numbers, value.** The value is the nearest IEEE 754 double (round to nearest, ties to even). A value too small to represent rounds to zero (`1e-999` is `0`, not an error), and a zero mantissa never overflows (`0e999999` is `0`).
- **Numbers, overflow.** If the nearest double is infinite, return `NumberOverflow` with `raw` set to the number's text. A magnitude of 1.797693134862315808e308 or more is always infinite, one of 1.797693134862315807e308 or less is always finite, and the largest finite double is 1.7976931348623157e308; use a correctly rounded conversion for values in between.
- **Numbers, integers.** Overflow applies to integer literals too: `1` followed by 308 zeros is accepted and `1` followed by 309 zeros is `NumberOverflow`. A number that is finite but loses precision (an integer above 2^53 that is not a double) is not covered by this spec: see Edge Cases.
- **Nesting.** The depth of the value under construction MUST NOT exceed `MAX_DEPTH`. Entering the 513th nested Array or Object (the `[` or `{` that would make the depth 513) returns `DepthLimitExceeded` with `limit` 512 at once, without reading further; exactly 512 levels is accepted.
- **Stack safety.** Implementations MUST NOT use native recursion deep enough to exhaust the stack on a deeply nested input: an input nested thousands of levels deep returns `DepthLimitExceeded` like any other.
- **Comments** (`//`, `/* */`, `#`) are not part of JSON; they are a `SyntaxError`.

**Error order.** `parse` reads left to right and reports the first problem it meets. When an input has several, the one at the smallest offset wins, and the offset of each kind is:

| Error | Offset |
|---|---|
| `SyntaxError` | The first byte that cannot continue a valid text; for text that ends early (an unclosed array, a missing value), the input length. |
| `DepthLimitExceeded` | The `[` or `{` that opens the 513th level. |
| `InvalidSurrogate` | The `\` that starts the offending escape (for a high surrogate that is not followed by a low one, the high surrogate's escape). |
| `NumberOverflow` | The first character of the number. |
| `InvalidUtf8` | The first byte of the ill-formed sequence. |

So `[x,"\uD800"]` is a `SyntaxError` (offset 1) but `["\uD800",x]` is `InvalidSurrogate` (offset 2, the `\`, before the `x`), and 513 `[` characters alone are `DepthLimitExceeded` (the 513th `[` comes before the end of input) while 512 `[` followed by `x` are a `SyntaxError`.

A number is `NumberOverflow` only when it is complete. Read it by the grammar: a `.` after the integer part always starts a fraction, and an `e` or `E` after the integer part or the fraction always starts an exponent. If a part that has started gets no digit, the number breaks off, and that is a `SyntaxError` however large the number is. With 400 digits written as `9...9`:

| Text | Error | Why |
|---|---|---|
| `9...9.` and `9...9e+` | `SyntaxError` | The fraction or the exponent has no digit. |
| `9...9.5e` | `SyntaxError` | The fraction is complete, but the exponent has no digit. |
| `9...9.5` | `NumberOverflow` | The number is complete. |
| `1e999.`, `1e999.5` and `1e999e` | `NumberOverflow` | Nothing can follow an exponent, so the number `1e999` is complete and what follows it comes later. |

Where two kinds share an offset (an ill-formed byte outside a string is both `InvalidUtf8` and `SyntaxError`) this spec does not say which wins and no vector uses such an input. For a variant with no `offset` field, the table only decides which error comes first.

**JSON Grammar (ABNF, RFC 8259):**

```abnf
; RFC 5234 core rules:
;   DIGIT  = %x30-39            ; 0-9
;   HEXDIG = DIGIT / "A"-"F"   ; case-insensitive

JSON-text = ws value ws

begin-array     = ws %x5B ws    ; [
begin-object    = ws %x7B ws    ; {
end-array       = ws %x5D ws    ; ]
end-object      = ws %x7D ws    ; }
name-separator  = ws %x3A ws    ; :
value-separator = ws %x2C ws    ; ,

ws = *(%x20 / %x09 / %x0A / %x0D)

value = false / null / true / object / array / number / string

false = %x66.61.6C.73.65       ; false
null  = %x6E.75.6C.6C          ; null
true  = %x74.72.75.65          ; true

object = begin-object [ member *( value-separator member ) ] end-object
member = string name-separator value

array = begin-array [ value *( value-separator value ) ] end-array

number = [ minus ] int [ frac ] [ exp ]
decimal-point = %x2E
digit1-9      = %x31-39
e             = %x65 / %x45
exp           = e [ minus / plus ] 1*DIGIT
frac          = decimal-point 1*DIGIT
int           = zero / ( digit1-9 *DIGIT )
minus         = %x2D
plus          = %x2B
zero          = %x30

string = quotation-mark *char quotation-mark
char = unescaped /
    escape (
        %x22 / %x5C / %x2F / %x62 / %x66 /
        %x6E / %x72 / %x74 / %x75 4HEXDIG
    )
escape         = %x5C
quotation-mark = %x22
unescaped      = %x20-21 / %x23-5B / %x5D-10FFFF
```

### serialize

```pseudocode
serialize(value: JsonValue, indent: Int = 0) -> String | JsonError
```

Produces a conforming UTF-8 JSON text from a `JsonValue`.

**Parameters:**

| Name | Type | Required | Default | Description |
|---|---|---|---|---|
| `value` | JsonValue | yes | -- | The value to serialize |
| `indent` | Int | no | 0 | Spaces per indentation level. 0 = compact (no extra whitespace). Must not be negative. |

**Returns:** `String` on success, `JsonError` on failure.

**Algorithm:**

1. Match on the type of `value`:
   - **Null**: emit `null`
   - **Bool**: emit `true` or `false`
   - **Number**: if it is NaN or an infinity, return `SerializeError`. Otherwise emit the shortest decimal representation that round-trips without precision loss. No leading zeros (except `0` itself and `0.x`). No trailing decimal point.
   - **String**: emit `"`, then for each character:
     - `"` -> `\"`
     - `\` -> `\\`
     - `\b` (U+0008), `\f` (U+000C), `\n`, `\r`, `\t` -> the shorthand `\b`, `\f`, `\n`, `\r`, `\t`
     - Any other control char U+0000-U+001F -> `\u00XX` with XX two lowercase hex digits (`\u0000`, `\u001f`)
     - All other characters -> verbatim UTF-8, including `/` (never `\/`), U+007F and every non-ASCII character
     - An unpaired surrogate, or bytes that are not well-formed UTF-8 (possible only where the host string type can hold them) -> return `SerializeError`
     - Emit closing `"`
   - **Array**: emit `[`, recursively serialize each element separated by `,`, emit `]`
   - **Object**: emit `{`, for each key-value pair emit the key as a JSON string (escaped as above), `:`, the serialized value, separated by `,`, emit `}`
2. If `indent > 0`, pretty-print as described under Layout below; if `indent == 0` emit no whitespace at all (no space after `:` or `,`).
3. Encode output as UTF-8 without BOM.

**Layout when `indent > 0`:**

- After `[` or `{` of a non-empty container emit a newline and `indent * level` spaces. Level is 1 for the elements of the top-level container, 2 for the elements of a container inside it, and so on.
- After each `,` emit a newline and the same spaces.
- Before the closing `]` or `}` emit a newline and `indent * (level - 1)` spaces.
- Emit one space after each `:`.
- An empty Array or Object is `[]` or `{}` at any `indent`.
- No trailing newline, no trailing spaces.

**Errors and order.** Before anything else, if `indent < 0` return `SerializeError`. Then walk the value in document order (array elements in order, object members in insertion order) and return the first problem met.
Entering a container that would make the depth exceed `MAX_DEPTH` (512) returns `DepthLimitExceeded` with `limit` 512, and a NaN, an infinity or a String that is not well-formed Unicode returns `SerializeError`.
No partial output is returned with an error. The nesting limit mirrors `parse`: whatever `serialize` returns, `parse` accepts.

## Resource Limits

JSON often comes from someone else, so each resource it can use up has a rule:

- **Stack.** Nesting is limited to `MAX_DEPTH` (512), counting Arrays and Objects together, in `parse` and in `serialize`. Past it the error is `DepthLimitExceeded`. No other nesting limit is allowed.
- **Memory.** This spec sets no limit on the length of the input, of a string or of a number, or on the count of elements and members. An implementation MAY set one. It then documents the limit and returns an error for input past it, and never truncates. It SHOULD let the caller bound the input's length.
- **Time.** `parse` and `serialize` MUST take time proportional to the length of the text. The inputs that break this in an obvious implementation are a string of many escapes, where each one copies the string so far; a number of many digits, converted with arithmetic on a growing integer; and an Object of many members, where each key is compared with all earlier ones.

**Measuring time.** For each vector tagged `growth`, build the input three times, with its largest count as it stands, times 4 and times 16, and time `parse`. Do the same for an Object with 20,000 members `"k0":0`, `"k1":1` and so on, and for `serialize` of each result. Take the best of five runs. Each step may take at most 8 times as long as the one before it: linear work takes about 4 times as long, quadratic work 16 times. Raise the counts if the first size takes under a millisecond.

## Behavioral Contracts

### parse()

**MUST:**

1. `parse()` MUST accept all inputs conforming to the ABNF grammar and return the correct `JsonValue`.
2. `parse()` MUST return `SyntaxError` for inputs that violate the grammar, including: trailing commas, single-quoted strings, unquoted keys, comments, bare identifiers (`undefined`, `NaN`, `Infinity`), leading zeros on numbers (`01`), leading decimal points (`.5`), trailing decimal points (`5.`).
3. `parse()` MUST decode `\uXXXX` escape sequences as UTF-16 code units and MUST decode surrogate pairs (high surrogate `\uD800`-`\uDBFF` followed by low surrogate `\uDC00`-`\uDFFF`) into the corresponding Unicode code point.
4. `parse()` MUST return `InvalidSurrogate` for lone surrogates.
5. `parse()` MUST return `SyntaxError` for empty input or whitespace-only input.
6. `parse()` MUST handle all escape sequences: `\"`, `\\`, `\/`, `\b`, `\f`, `\n`, `\r`, `\t`, `\uXXXX`.
7. `parse()` MUST NOT accept a string containing a raw character below U+0020, and MUST accept U+007F and every other unescaped character verbatim.
8. `parse()` MUST NOT treat anything but space, tab, LF and CR as whitespace.
9. `parse()` MUST return `SyntaxError` for an escape other than the nine above (including `\U`, `\'`, `\0`, `\x41`), for a `\u` not followed by four hex digits, and for an unterminated string.
10. `parse()` MUST return `SyntaxError` when anything but whitespace follows the first value, including a second value, a stray closing bracket and a NUL character.
11. `parse()` MUST return `InvalidSurrogate` for a high surrogate escape not immediately followed by a low surrogate escape (including when the next escape is truncated or malformed) and for a low surrogate escape not preceded by a high one, in keys as well as values; it MUST accept `\uD7FF`, `\uE000` and a pair that decodes to U+10FFFF.
12. `parse()` MUST accept nesting of exactly 512 levels and MUST return `DepthLimitExceeded` (limit 512) for 513, without exhausting the stack however deep the input nests. Sibling containers and brackets inside strings do not count toward depth.
13. `parse()` MUST return `NumberOverflow` for a number whose nearest double is infinite, MUST NOT return an infinity or NaN, MUST accept the largest finite double, and MUST return zero (not an error) for a nonzero number too small to represent.
14. `parse()` MUST report the error at the smallest offset when an input has several errors (the Error order table under parse), and MUST return `SyntaxError`, not `NumberOverflow`, for a number that breaks off.
15. `parse()` MUST return either a complete `JsonValue` or a `JsonError`, never a partial value.
16. `parse()` MUST take time proportional to the length of the input (Resource Limits).

**SHOULD:**

1. `parse()` SHOULD silently skip a UTF-8 BOM (`EF BB BF`) at the start of input.
2. `parse()` SHOULD preserve the distinction between integer and floating-point where the host language supports it (e.g., `1` vs `1.0`).
3. `parse()` SHOULD preserve object key order as encountered in the input.

**MAY:**

1. `parse()` MAY impose limits on string length or total input size (Resource Limits says how), and MAY accept an integer above 2^53 with or without precision loss (see Edge Cases). It MUST NOT apply a nesting limit other than 512 or reject a finite number.

### serialize()

**MUST:**

1. `serialize()` MUST produce output conforming to the ABNF grammar.
2. `serialize()` MUST encode output as UTF-8 without BOM.
3. `serialize()` MUST escape `"`, `\`, and all control characters (U+0000-U+001F) within strings.
4. `serialize()` MUST emit `null`, `true`, `false` in exact lowercase.
5. `serialize()` MUST represent numbers without leading zeros in the integer part. The grammar allows them in an exponent (`1e-07`).
6. `serialize()` MUST return `SerializeError` for NaN, +Infinity and -Infinity, and MUST NOT emit `NaN`, `Infinity` or any other non-JSON token for them.
7. `serialize()` MUST return `SerializeError` for a negative `indent`.
8. `serialize()` MUST return `DepthLimitExceeded` (limit 512) for a value nested more than 512 levels, and MUST accept exactly 512.
9. `serialize()` MUST write every control character without a shorthand as `\u00XX` with lowercase hex digits, MUST NOT escape `/`, U+007F or non-ASCII characters, and MUST follow the layout in step 2 of the algorithm for `indent > 0` (one space after `:`, `[]` and `{}` for empty containers, no trailing newline).
10. `serialize()` MUST report the first problem in document order (the Errors and order paragraph under serialize).
11. `serialize()` MUST return `SerializeError` for a String or key that is not well-formed Unicode, and MUST NOT write it with a replacement character.

**SHOULD:**

1. `serialize()` SHOULD NOT produce objects with duplicate keys.
2. `serialize()` SHOULD use the shortest number representation that round-trips without loss.

**MAY:**

1. `serialize()` MAY sort object keys for deterministic output.

## Edge Cases

- **Number precision.** `parse("9007199254740993")` involves an integer beyond IEEE 754 double precision (2^53). Implementations SHOULD return an error or document the precision loss.
  No error variant is defined for it (`NumberOverflow` is only for a value that rounds to infinity), and no vector covers a number that loses precision; `parse("9007199254740992")`, which is exactly a double, is covered.
  A reader that needs large whole numbers exactly (ids, 64-bit counters) keeps the number's text beside the double, or reads it as an integer when it has no fraction or exponent; reading the double back as an integer silently gives a different number.
- **Number output.** `serialize()` SHOULD use the shortest representation that preserves the stored value. The text of an exponent in the output (`1e+21` or `1e21`) and whether an integral double is written `1` or `1.0` are implementation-defined provided the text matches the grammar and round-trips; no vector depends on either.
- **Negative zero.** `parse("-0")` is valid. The parsed value is IEEE 754 negative zero. `serialize()` MAY emit `0` or `-0` depending on language semantics.
- **Duplicate keys.** `parse("{\"a\":1,\"a\":2}")` is syntactically valid per the grammar. Behavior is implementation-defined. Implementations SHOULD document whether they keep first, keep last, or reject.
- **Deep nesting.** Recursive descent parsers consume stack proportional to nesting depth. The limit is fixed at 512: 512 levels parse, 513 return `DepthLimitExceeded`, and the same holds for `serialize`. A parser MUST count nesting, not the number of containers (`[[],[],[]]` has depth 2), and MUST stop at the 513th level instead of recursing on. A 3000-level input must return `DepthLimitExceeded`, not crash.
- **Deep nesting in serialize.** `serialize` returns `DepthLimitExceeded` for a value nested more than 512 levels, but no vector can give it one (vector values are capped at 20 levels), so that case has no vector.
- **BOM.** `parse()` SHOULD silently skip a leading UTF-8 BOM, and only one, only at the start. `serialize()` MUST NOT emit a BOM.
- **Exponent overflow.** `parse("1e999999")` is syntactically valid but not representable as a finite double. It MUST return `NumberOverflow`. So do `1e309`, `-1e309`, `1.7976931348623159e308` and an integer of 310 digits; `1e308`, `1.7976931348623157e308` and an integer of 309 digits are accepted. `1e-999` is zero, and `0e999999` is zero.
- **Invalid UTF-8.** `InvalidUtf8` needs a byte-oriented entry point: decoded text cannot hold malformed bytes. The vectors with `input_hex` cover it. An implementation that accepts bytes, or whose String can hold any bytes, MUST return `InvalidUtf8` for the cases listed under UTF-8 Validation.
- **Raw lone surrogate in input.** A raw, unpaired surrogate inside the `input` String itself (not an escape) is not portable to ship either; where the host's string is made of code units or code points and can hold one, `parse` MUST return `InvalidSurrogate` at its offset. The same surrogate as bytes is `InvalidUtf8` (see UTF-8 Validation).
- **Ill-formed strings in serialize.** `serialize()` MUST return `SerializeError` for a String holding an unpaired surrogate or bytes that are not UTF-8 (only hosts whose strings can hold them are affected). The vectors with `$utf8_hex` and `$utf16_hex` cover it.
- **Round-trip fidelity.** `parse(serialize(parse(input)))` SHOULD produce the same `JsonValue` as `parse(input)` for all valid inputs.
- **Large strings.** Multi-megabyte strings, with or without escapes, take linear time (Resource Limits).

## Implementation Notes

### Implementing Part of This Spec

A program that only reads JSON, or only writes it, needs only that half.

- **Reading.** All of `parse` applies, with every `parse` vector, however few members the program looks at: the other side chooses the input, so the whole text must be checked before any of it is used. What can be left out is the value model: `parse` may return an index into the text with accessors for just what the program asks (see Decoding on Demand).
- **Writing.** `serialize` applies only for the kinds of value written. A writer that always writes compactly has no `indent`, and with it goes that error; one that never writes a Number has no non-finite error; one whose values have a fixed shape needs no depth check.
- **Writing strings only**, to put text into a JSON template. The String rule of `serialize` applies in full, and its vectors are the `serialize` ones whose `value` is a String and whose `indent` is 0. Never build JSON by joining unescaped text.

### Decoding on Demand

`parse` need not build every value. One pass can check the whole text and record, for each value in document order, its kind, where its bytes start and end, and for a container where its contents end. Strings are then unescaped, and numbers converted, when they are read. This saves most of the time when a program reads a few members of a large document.
Record for each string whether it holds an escape: one without is a plain slice of the text. Every error is still found by `parse`, never by a later read, and that includes `NumberOverflow`.

### Parser Architecture

Recursive descent is recommended: one function per grammar rule (`parse_value`, `parse_object`, `parse_array`, `parse_string`, `parse_number`). Each function consumes input and returns the parsed value. This approach produces excellent error messages and is easy to reason about.

A state-machine / table-driven approach avoids recursion (constant stack usage) and is suitable for environments with limited stack space, but is harder to implement.

### String Performance

Strings are performance-critical. Use a fast path: scan for `\` or `"` and copy bytes in bulk until found. Pre-allocate a buffer using the distance to the closing quote as an upper bound on decoded string length.

The scan can test eight bytes at once: in a 64-bit word, look for a byte that is `"`, `\`, below 0x20 or above 0x7F, and step by eight while there is none. Look at the bytes one by one only in a word that has one. A writer can copy in bulk the same way, between the characters it must escape.

### Number Parsing

Parse sign, integer part, fraction, and exponent as separate components. Enforce the no-leading-zeros rule during integer parsing. Use a fast integer path when there is no fraction or exponent and the value fits in 64 bits. For accurate float conversion, consider the Eisel-Lemire algorithm.

A number may have any count of digits, and a digit far behind can decide the rounding. A point halfway between two doubles has at most 768 significant digits. An implementation can keep the first 768 and whether any later digit is not 0, and stay exact in linear time. One that forgets the later digits rounds a number just above such a point as if it were the point.

### Error Messages

Include byte offset, line number, column number, and a description of what was expected vs. what was found (e.g., "expected ':' after object key, found ','").

### UTF-8 Validation

JSON text MUST be UTF-8 (RFC 8259 Section 8.1). Which errors a String can cause depends on what the host's string type can hold:

| Host string | Examples | `parse` | `serialize` |
|---|---|---|---|
| Always well-formed | Rust, Swift | Nothing to validate | Nothing to validate |
| Code units or code points, may hold an unpaired surrogate | JavaScript, Java, C#, Python | A raw unpaired surrogate is `InvalidSurrogate` at its offset | `SerializeError` |
| Unchecked bytes, and every byte buffer | Go, Lua, C, Maxon | A byte-oriented entry point: any ill-formed sequence is `InvalidUtf8` | `SerializeError` |

Ill-formed UTF-8 is: overlong encodings, surrogate code points (`ED A0 80` through `ED BF BF`), code points beyond U+10FFFF, invalid or missing continuation bytes, and bytes that can never occur in UTF-8 (`C0`, `C1`, `F5` through `FF`). In a byte stream these surrogates are `InvalidUtf8`, not `InvalidSurrogate`, which is for `\u` escapes and for hosts of the second row.
The `offset` of `InvalidUtf8` is that of the first byte of the ill-formed sequence: `E2 28 A1` is reported at the `E2`, not at the `28`.
Validate in the scanning loop. A separate pass over the whole text beforehand is allowed only if its error still loses to an earlier one: `[x,"` followed by `FF` is a `SyntaxError` at offset 1. A leading BOM (`EF BB BF`) is skipped before the rest is validated.

### Limits and Error Order

Keep a depth counter that increments on each `[` or `{` the parser opens and decrements on each close; fail the moment it would reach 513. Scanning strings in their own loop, so brackets inside a string never reach the depth counter, is what keeps a string of 600 `[` characters inside an array at depth 1. An iterative parser with an explicit stack must apply the same limit, otherwise a deeply nested input exhausts memory instead of returning `DepthLimitExceeded`.

Because errors are reported in input order, a single left-to-right pass that returns on the first problem gives the right answer without extra bookkeeping: it fails at the offending character, not after reading the whole text. Do not decode all strings first and validate afterwards, or a later syntax error can mask an earlier surrogate or overflow error.

Check number overflow with the host's correctly rounded string-to-double conversion and test the result for infinity (for example `float("1e999")` is infinity in Python, and `strtod` returns `HUGE_VAL`). Convert the whole text, and check what the host does with very long numbers: Go's `strconv.ParseFloat` returns infinity for `1`, 100,000 zeros and `e-100000`, whose value is 1, and 0 for the same number written as a fraction.
Where the host has such a limit, first drop the zeros at either end of the digits and adjust the exponent to match.
Do not compare the exponent to 308 by hand: `0e999999` is zero and `1e-999` is zero, while `1.7976931348623159e308` overflows with a small exponent.

Most numbers need no conversion for this check. With W digits before the point and exponent E (0 when absent), a number with W + E at most 308 is always finite. Convert the others: many of them are finite too, such as `0.001e310`. Cap E while reading it, so that an exponent of many digits does not overflow the counter.

### Choices

- **Choices where the sources are silent or disagree:**
  - Nesting is limited to 512. RFC 8259 Section 9 lets a parser set a limit and names none (parse-047, parse-048, parse-err-146, parse-err-147).
  - A number past the largest double is an error, not an infinity. RFC 8259 Section 6 leaves range to the implementation (parse-044, parse-err-120).
  - An unpaired surrogate escape is an error. RFC 8259 Section 8.2 calls the behaviour unpredictable; JavaScript's `JSON.parse` and Python's `json` accept it (parse-err-131, parse-err-134).
  - With several errors, the one at the smallest offset wins, and a number that breaks off is a `SyntaxError` before its size is considered (parse-err-166, parse-err-169, parse-err-174, parse-err-176).
  - NaN and the infinities are an error in `serialize`. JavaScript writes `null` for them (ser-err-001).
  - Offsets, lines and columns count as described under JsonError (parse-pos-004, parse-pos-006, parse-pos-007).

## References

- [RFC 8259 -- The JSON Data Interchange Format](https://www.rfc-editor.org/rfc/rfc8259.html) -- the governing specification.
- [ECMA-404 -- The JSON Data Interchange Syntax](https://www.ecma-international.org/publications-and-standards/standards/ecma-404/) -- equivalent specification from ECMA International.
- [RFC 5234 -- ABNF](https://www.rfc-editor.org/rfc/rfc5234.html) -- defines the DIGIT and HEXDIG rules used in the grammar.
- [JSONTestSuite](https://github.com/nst/JSONTestSuite) -- comprehensive test suite for evaluating JSON parser conformance.

## Test Vectors

**Conventions used by the vectors.**

- `parse` vectors give the JSON text as the string `input`. A success vector's `expected.result` is the parsed value written as JSON (an integral Number below 1e16 is written without a fraction, so `100` stands for the double 100.0 and `0` for either zero). An error vector's `expected.error` is the variant name.
  Where the vector also gives fields of the variant (`offset`, `line`, `column`, `limit`, `raw`), they are tested too. Offsets and columns count bytes; a host that counts in another unit converts them first.
- `serialize` vectors give the value as `value` and the spaces per level as `indent`. `expected.result` is the exact output text.
- JSON cannot write a non-finite Number. In a `serialize` vector, the object `{"$nonfinite": "NaN"}` (likewise `"Infinity"` and `"-Infinity"`) stands for that Number. A runner converts it to the host's non-finite double before the call; it never means an Object with that key.
- The content rules cap value nesting inside a vector at 20 levels, so a success vector whose result is deeper (the 512-level documents) states `expected.assertion` over `result` instead, using `len(x)` (element count) and `depth(x)` (0 for a scalar, otherwise 1 plus the greatest `depth` of an element or member value; `[]` has depth 1).
- A `parse` vector with `input_hex` gives the text as bytes. Run it through the byte-oriented entry point. An implementation that takes only decoded Strings decodes the well-formed ones first (keeping the BOM) and skips the ill-formed ones. One that does not skip a BOM, which is a SHOULD, skips the vectors tagged `bom`.
- A `parse` vector with `input_parts` gives a long text as a list of `[text, count]` pairs: repeat each text count times and join them. `len(x)` of a String is its number of characters.
- Four more objects stand for `serialize` values that JSON cannot write. `{"$nested": n}` is n Arrays, each the only element of the one around it, the innermost empty. `{"$utf8_hex": h}` is a String of those bytes, and `{"$utf16_hex": h}` one of those big-endian UTF-16 code units. `{"$object": [[key, value], ...]}` is an Object of those members.
- A host whose strings cannot hold the content of a `$utf8_hex` or `$utf16_hex` skips that vector. Skipped vectors are reported as skipped, never as passed.
- Not covered by any vector, by design: duplicate object keys and numbers that lose precision (both implementation-defined), a raw unpaired surrogate in a `parse` String (JSON text cannot carry one portably), and linear time, which Resource Limits says how to measure.

### parse()

```test-vectors
{"id": "parse-001", "function": "parse", "input": {"args": {"input": "{}"}}, "expected": {"result": {}}, "tags": ["object"]}
{"id": "parse-002", "function": "parse", "input": {"args": {"input": "[]"}}, "expected": {"result": []}, "tags": ["array"]}
{"id": "parse-003", "function": "parse", "input": {"args": {"input": "\"hello\""}}, "expected": {"result": "hello"}, "tags": ["string"]}
{"id": "parse-004", "function": "parse", "input": {"args": {"input": "42"}}, "expected": {"result": 42}, "tags": ["number"]}
{"id": "parse-005", "function": "parse", "input": {"args": {"input": "true"}}, "expected": {"result": true}, "tags": ["boolean"]}
{"id": "parse-006", "function": "parse", "input": {"args": {"input": "false"}}, "expected": {"result": false}, "tags": ["boolean"]}
{"id": "parse-007", "function": "parse", "input": {"args": {"input": "null"}}, "expected": {"result": null}, "tags": ["null"]}
{"id": "parse-008", "function": "parse", "input": {"args": {"input": "-1"}}, "expected": {"result": -1}, "tags": ["number"]}
{"id": "parse-009", "function": "parse", "input": {"args": {"input": "3.14e10"}}, "expected": {"result": 31400000000}, "tags": ["number", "exponent"]}
{"id": "parse-010", "function": "parse", "input": {"args": {"input": "{\"a\":{\"b\":{\"c\":1}}}"}}, "expected": {"result": {"a": {"b": {"c": 1}}}}, "tags": ["nesting"]}
{"id": "parse-011", "function": "parse", "input": {"args": {"input": "[1,\"two\",true,null,{},[]]"}}, "expected": {"result": [1, "two", true, null, {}, []]}, "tags": ["array", "mixed"]}
{"id": "parse-012", "function": "parse", "input": {"args": {"input": "\"\\\"\\\\\\/ \\b\\f\\n\\r\\t\""}}, "expected": {"result": "\"\\/ \b\f\n\r\t"}, "tags": ["escapes"]}
{"id": "parse-013", "function": "parse", "input": {"args": {"input": "\"\\u00e9\""}}, "expected": {"result": "\u00e9"}, "tags": ["unicode"]}
{"id": "parse-014", "function": "parse", "input": {"args": {"input": "\"\\uD83D\\uDE00\""}}, "expected": {"result": "\ud83d\ude00"}, "tags": ["unicode", "surrogate-pair"]}
{"id": "parse-015", "function": "parse", "input": {"args": {"input": "  { \n \"a\" \t:\r\n 1 \n} "}}, "expected": {"result": {"a": 1}}, "tags": ["whitespace"]}
{"id": "parse-016", "function": "parse", "input": {"args": {"input": "0"}}, "expected": {"result": 0}, "tags": ["number"]}
{"id": "parse-017", "function": "parse", "input": {"args": {"input": "\"\""}}, "expected": {"result": ""}, "tags": ["string", "empty"]}
{"id": "parse-018", "function": "parse", "input": {"args": {"input": "1e-3"}}, "expected": {"result": 0.001}, "tags": ["number", "exponent"]}
{"id": "parse-019", "function": "parse", "input": {"args": {"input": "1E+2"}}, "expected": {"result": 100}, "tags": ["number", "exponent"]}
{"id": "parse-020", "function": "parse", "input": {"args": {"input": "[[[[[1]]]]]"}}, "expected": {"result": [[[[[1]]]]]}, "tags": ["nesting"]}
```

```test-vectors
{"id": "parse-err-001", "function": "parse", "input": {"args": {"input": "{\"a\":1,}"}}, "expected": {"error": "SyntaxError"}, "tags": ["trailing-comma"]}
{"id": "parse-err-002", "function": "parse", "input": {"args": {"input": "[1,2,]"}}, "expected": {"error": "SyntaxError"}, "tags": ["trailing-comma"]}
{"id": "parse-err-003", "function": "parse", "input": {"args": {"input": "'hello'"}}, "expected": {"error": "SyntaxError"}, "tags": ["single-quotes"]}
{"id": "parse-err-004", "function": "parse", "input": {"args": {"input": "{key: 1}"}}, "expected": {"error": "SyntaxError"}, "tags": ["unquoted-key"]}
{"id": "parse-err-005", "function": "parse", "input": {"args": {"input": "01"}}, "expected": {"error": "SyntaxError"}, "tags": ["leading-zero"]}
{"id": "parse-err-006", "function": "parse", "input": {"args": {"input": "-01"}}, "expected": {"error": "SyntaxError"}, "tags": ["leading-zero"]}
{"id": "parse-err-007", "function": "parse", "input": {"args": {"input": "+1"}}, "expected": {"error": "SyntaxError"}, "tags": ["invalid-number"]}
{"id": "parse-err-008", "function": "parse", "input": {"args": {"input": "\"\\uD800\""}}, "expected": {"error": "InvalidSurrogate"}, "tags": ["lone-surrogate"]}
{"id": "parse-err-009", "function": "parse", "input": {"args": {"input": "\"\\uDC00\""}}, "expected": {"error": "InvalidSurrogate"}, "tags": ["lone-surrogate"]}
{"id": "parse-err-010", "function": "parse", "input": {"args": {"input": "undefined"}}, "expected": {"error": "SyntaxError"}, "tags": ["bare-identifier"]}
{"id": "parse-err-011", "function": "parse", "input": {"args": {"input": "NaN"}}, "expected": {"error": "SyntaxError"}, "tags": ["bare-identifier"]}
{"id": "parse-err-012", "function": "parse", "input": {"args": {"input": "Infinity"}}, "expected": {"error": "SyntaxError"}, "tags": ["bare-identifier"]}
{"id": "parse-err-013", "function": "parse", "input": {"args": {"input": ""}}, "expected": {"error": "SyntaxError"}, "tags": ["empty"]}
{"id": "parse-err-014", "function": "parse", "input": {"args": {"input": "   \n\t  "}}, "expected": {"error": "SyntaxError"}, "tags": ["empty"]}
{"id": "parse-err-015", "function": "parse", "input": {"args": {"input": ".5"}}, "expected": {"error": "SyntaxError"}, "tags": ["invalid-number"]}
{"id": "parse-err-016", "function": "parse", "input": {"args": {"input": "5."}}, "expected": {"error": "SyntaxError"}, "tags": ["invalid-number"]}
{"id": "parse-err-017", "function": "parse", "input": {"args": {"input": "{\"a\":1} // comment"}}, "expected": {"error": "SyntaxError"}, "tags": ["comments"]}
{"id": "parse-err-018", "function": "parse", "input": {"args": {"input": "/* comment */ {\"a\":1}"}}, "expected": {"error": "SyntaxError"}, "tags": ["comments"]}
{"id": "parse-err-019", "function": "parse", "input": {"args": {"input": "0xFF"}}, "expected": {"error": "SyntaxError"}, "tags": ["hex-literal"]}
```

```test-vectors
{"id": "parse-ext-001", "function": "parse", "input": {"args": {"input": "{}"}}, "expected": {"result": {}}, "tags": ["object"]}
{"id": "parse-ext-002", "function": "parse", "input": {"args": {"input": "[]"}}, "expected": {"result": []}, "tags": ["array"]}
{"id": "parse-ext-003", "function": "parse", "input": {"args": {"input": "\"hello\""}}, "expected": {"result": "hello"}, "tags": ["string"]}
{"id": "parse-ext-004", "function": "parse", "input": {"args": {"input": "0"}}, "expected": {"result": 0}, "tags": ["number"]}
{"id": "parse-ext-005", "function": "parse", "input": {"args": {"input": "-42"}}, "expected": {"result": -42}, "tags": ["number"]}
{"id": "parse-ext-006", "function": "parse", "input": {"args": {"input": "3.14"}}, "expected": {"result": 3.14}, "tags": ["number"]}
{"id": "parse-ext-007", "function": "parse", "input": {"args": {"input": "1.5e10"}}, "expected": {"result": 15000000000}, "tags": ["number", "exponent"]}
{"id": "parse-ext-008", "function": "parse", "input": {"args": {"input": "1e-10"}}, "expected": {"result": 1e-10}, "tags": ["number", "exponent"]}
{"id": "parse-ext-009", "function": "parse", "input": {"args": {"input": "1E+2"}}, "expected": {"result": 100}, "tags": ["number", "exponent"]}
{"id": "parse-ext-010", "function": "parse", "input": {"args": {"input": "-0"}}, "expected": {"result": 0}, "tags": ["number", "edge"]}
{"id": "parse-ext-011", "function": "parse", "input": {"args": {"input": "0.0"}}, "expected": {"result": 0}, "tags": ["number"]}
{"id": "parse-ext-012", "function": "parse", "input": {"args": {"input": "0e0"}}, "expected": {"result": 0}, "tags": ["number", "exponent"]}
{"id": "parse-ext-013", "function": "parse", "input": {"args": {"input": "true"}}, "expected": {"result": true}, "tags": ["boolean"]}
{"id": "parse-ext-014", "function": "parse", "input": {"args": {"input": "false"}}, "expected": {"result": false}, "tags": ["boolean"]}
{"id": "parse-ext-015", "function": "parse", "input": {"args": {"input": "null"}}, "expected": {"result": null}, "tags": ["null"]}
{"id": "parse-ext-016", "function": "parse", "input": {"args": {"input": "{\"key\":\"value\"}"}}, "expected": {"result": {"key": "value"}}, "tags": ["object"]}
{"id": "parse-ext-017", "function": "parse", "input": {"args": {"input": "{\"a\":1,\"b\":2,\"c\":3}"}}, "expected": {"result": {"a": 1, "b": 2, "c": 3}}, "tags": ["object"]}
{"id": "parse-ext-018", "function": "parse", "input": {"args": {"input": "{\"a\":{\"b\":{\"c\":1}}}"}}, "expected": {"result": {"a": {"b": {"c": 1}}}}, "tags": ["nesting"]}
{"id": "parse-ext-019", "function": "parse", "input": {"args": {"input": "[1,2,3]"}}, "expected": {"result": [1, 2, 3]}, "tags": ["array"]}
{"id": "parse-ext-020", "function": "parse", "input": {"args": {"input": "[1,\"two\",true,null,3.14]"}}, "expected": {"result": [1, "two", true, null, 3.14]}, "tags": ["array", "mixed"]}
{"id": "parse-ext-021", "function": "parse", "input": {"args": {"input": "[[1,[2,[3]]]]"}}, "expected": {"result": [[1, [2, [3]]]]}, "tags": ["nesting"]}
{"id": "parse-ext-022", "function": "parse", "input": {"args": {"input": "[[[[[[1]]]]]]"}}, "expected": {"result": [[[[[[1]]]]]]}, "tags": ["nesting", "deep"]}
{"id": "parse-ext-023", "function": "parse", "input": {"args": {"input": "\"\""}}, "expected": {"result": ""}, "tags": ["string", "empty"]}
{"id": "parse-ext-024", "function": "parse", "input": {"args": {"input": "\"hello world\""}}, "expected": {"result": "hello world"}, "tags": ["string"]}
{"id": "parse-ext-025", "function": "parse", "input": {"args": {"input": "\"he said \\\"hi\\\"\""}}, "expected": {"result": "he said \"hi\""}, "tags": ["string", "escapes"]}
{"id": "parse-ext-026", "function": "parse", "input": {"args": {"input": "\"back\\\\slash\""}}, "expected": {"result": "back\\slash"}, "tags": ["string", "escapes"]}
{"id": "parse-ext-027", "function": "parse", "input": {"args": {"input": "\"forward\\/slash\""}}, "expected": {"result": "forward/slash"}, "tags": ["string", "escapes"]}
{"id": "parse-ext-028", "function": "parse", "input": {"args": {"input": "\"\\u0041\""}}, "expected": {"result": "A"}, "tags": ["string", "unicode"]}
{"id": "parse-ext-029", "function": "parse", "input": {"args": {"input": "\"\\uD83D\\uDE00\""}}, "expected": {"result": "\ud83d\ude00"}, "tags": ["string", "unicode", "surrogate-pair"]}
{"id": "parse-ext-030", "function": "parse", "input": {"args": {"input": " { \"a\" : 1 , \"b\" : 2 } "}}, "expected": {"result": {"a": 1, "b": 2}}, "tags": ["whitespace"]}
{"id": "parse-ext-031", "function": "parse", "input": {"args": {"input": "\"\\u0000\""}}, "expected": {"result": "\u0000"}, "tags": ["string", "unicode", "control"]}
{"id": "parse-ext-032", "function": "parse", "input": {"args": {"input": "{\"s\":\"str\",\"n\":42,\"f\":1.5,\"t\":true,\"x\":false,\"z\":null,\"a\":[],\"o\":{}}"}}, "expected": {"result": {"s": "str", "n": 42, "f": 1.5, "t": true, "x": false, "z": null, "a": [], "o": {}}}, "tags": ["mixed"]}
{"id": "parse-ext-033", "function": "parse", "input": {"args": {"input": "[{\"a\":1},{\"b\":2}]"}}, "expected": {"result": [{"a": 1}, {"b": 2}]}, "tags": ["mixed", "nesting"]}
{"id": "parse-ext-034", "function": "parse", "input": {"args": {"input": "[{},{},{},{}]"}}, "expected": {"result": [{}, {}, {}, {}]}, "tags": ["array"]}
{"id": "parse-err-ext-001", "function": "parse", "input": {"args": {"input": "{\"a\":1,}"}}, "expected": {"error": "SyntaxError"}, "tags": ["trailing-comma"]}
{"id": "parse-err-ext-002", "function": "parse", "input": {"args": {"input": "[1,]"}}, "expected": {"error": "SyntaxError"}, "tags": ["trailing-comma"]}
{"id": "parse-err-ext-003", "function": "parse", "input": {"args": {"input": "[,1]"}}, "expected": {"error": "SyntaxError"}, "tags": ["comma"]}
{"id": "parse-err-ext-004", "function": "parse", "input": {"args": {"input": "[1,,2]"}}, "expected": {"error": "SyntaxError"}, "tags": ["comma"]}
{"id": "parse-err-ext-005", "function": "parse", "input": {"args": {"input": "{'a':1}"}}, "expected": {"error": "SyntaxError"}, "tags": ["single-quotes"]}
{"id": "parse-err-ext-006", "function": "parse", "input": {"args": {"input": "{a:1}"}}, "expected": {"error": "SyntaxError"}, "tags": ["unquoted-key"]}
{"id": "parse-err-ext-007", "function": "parse", "input": {"args": {"input": "01"}}, "expected": {"error": "SyntaxError"}, "tags": ["leading-zero"]}
{"id": "parse-err-ext-008", "function": "parse", "input": {"args": {"input": "-01"}}, "expected": {"error": "SyntaxError"}, "tags": ["leading-zero"]}
{"id": "parse-err-ext-009", "function": "parse", "input": {"args": {"input": "+1"}}, "expected": {"error": "SyntaxError"}, "tags": ["invalid-number"]}
{"id": "parse-err-ext-010", "function": "parse", "input": {"args": {"input": ".5"}}, "expected": {"error": "SyntaxError"}, "tags": ["invalid-number"]}
{"id": "parse-err-ext-011", "function": "parse", "input": {"args": {"input": "5."}}, "expected": {"error": "SyntaxError"}, "tags": ["invalid-number"]}
{"id": "parse-err-ext-012", "function": "parse", "input": {"args": {"input": "\"\\uD800\""}}, "expected": {"error": "InvalidSurrogate"}, "tags": ["lone-surrogate"]}
{"id": "parse-err-ext-013", "function": "parse", "input": {"args": {"input": "\"\\uDC00\""}}, "expected": {"error": "InvalidSurrogate"}, "tags": ["lone-surrogate"]}
{"id": "parse-err-ext-014", "function": "parse", "input": {"args": {"input": "\"\\uDC00\\uD800\""}}, "expected": {"error": "InvalidSurrogate"}, "tags": ["reversed-surrogate"]}
{"id": "parse-err-ext-015", "function": "parse", "input": {"args": {"input": "undefined"}}, "expected": {"error": "SyntaxError"}, "tags": ["bare-identifier"]}
{"id": "parse-err-ext-016", "function": "parse", "input": {"args": {"input": "NaN"}}, "expected": {"error": "SyntaxError"}, "tags": ["bare-identifier"]}
{"id": "parse-err-ext-017", "function": "parse", "input": {"args": {"input": "Infinity"}}, "expected": {"error": "SyntaxError"}, "tags": ["bare-identifier"]}
{"id": "parse-err-ext-018", "function": "parse", "input": {"args": {"input": "-Infinity"}}, "expected": {"error": "SyntaxError"}, "tags": ["bare-identifier"]}
{"id": "parse-err-ext-019", "function": "parse", "input": {"args": {"input": ""}}, "expected": {"error": "SyntaxError"}, "tags": ["empty"]}
{"id": "parse-err-ext-020", "function": "parse", "input": {"args": {"input": "   "}}, "expected": {"error": "SyntaxError"}, "tags": ["empty"]}
{"id": "parse-err-ext-021", "function": "parse", "input": {"args": {"input": "{\"a\":1"}}, "expected": {"error": "SyntaxError"}, "tags": ["unclosed"]}
{"id": "parse-err-ext-022", "function": "parse", "input": {"args": {"input": "[1,2"}}, "expected": {"error": "SyntaxError"}, "tags": ["unclosed"]}
{"id": "parse-err-ext-023", "function": "parse", "input": {"args": {"input": "\"hello"}}, "expected": {"error": "SyntaxError"}, "tags": ["unclosed"]}
{"id": "parse-err-ext-024", "function": "parse", "input": {"args": {"input": "[1]]"}}, "expected": {"error": "SyntaxError"}, "tags": ["extra-bracket"]}
{"id": "parse-err-ext-025", "function": "parse", "input": {"args": {"input": "[1}"}}, "expected": {"error": "SyntaxError"}, "tags": ["mismatch"]}
{"id": "parse-err-ext-026", "function": "parse", "input": {"args": {"input": "1 2"}}, "expected": {"error": "SyntaxError"}, "tags": ["multiple-values"]}
{"id": "parse-err-ext-027", "function": "parse", "input": {"args": {"input": "\"\\a\""}}, "expected": {"error": "SyntaxError"}, "tags": ["invalid-escape"]}
{"id": "parse-err-ext-028", "function": "parse", "input": {"args": {"input": "\"\\u00\""}}, "expected": {"error": "SyntaxError"}, "tags": ["truncated-unicode"]}
{"id": "parse-err-ext-029", "function": "parse", "input": {"args": {"input": "\"\\u00GG\""}}, "expected": {"error": "SyntaxError"}, "tags": ["invalid-unicode-hex"]}
{"id": "parse-err-ext-030", "function": "parse", "input": {"args": {"input": "-"}}, "expected": {"error": "SyntaxError"}, "tags": ["bare-minus"]}
{"id": "parse-err-ext-031", "function": "parse", "input": {"args": {"input": "1e"}}, "expected": {"error": "SyntaxError"}, "tags": ["exponent-no-digits"]}
{"id": "parse-err-ext-032", "function": "parse", "input": {"args": {"input": "True"}}, "expected": {"error": "SyntaxError"}, "tags": ["capitalized-keyword"]}
{"id": "parse-err-ext-033", "function": "parse", "input": {"args": {"input": "NULL"}}, "expected": {"error": "SyntaxError"}, "tags": ["capitalized-keyword"]}
{"id": "parse-err-ext-034", "function": "parse", "input": {"args": {"input": "0xFF"}}, "expected": {"error": "SyntaxError"}, "tags": ["hex-literal"]}
{"id": "parse-err-ext-035", "function": "parse", "input": {"args": {"input": "0o77"}}, "expected": {"error": "SyntaxError"}, "tags": ["octal-literal"]}
{"id": "parse-err-ext-036", "function": "parse", "input": {"args": {"input": "{/* comment */}"}}, "expected": {"error": "SyntaxError"}, "tags": ["comment"]}
{"id": "parse-err-ext-037", "function": "parse", "input": {"args": {"input": "{// comment\n}"}}, "expected": {"error": "SyntaxError"}, "tags": ["comment"]}
```

Further `parse` successes: number forms, string forms and escapes, whitespace, the number limit's last valid values, and the nesting limit's last valid depth (512).

```test-vectors
{"id": "parse-021", "function": "parse", "input": {"args": {"input": "-0.5"}}, "expected": {"result": -0.5}, "tags": ["number", "negative"]}
{"id": "parse-022", "function": "parse", "input": {"args": {"input": "1e5"}}, "expected": {"result": 100000}, "tags": ["number", "exponent"]}
{"id": "parse-023", "function": "parse", "input": {"args": {"input": "1.5E-2"}}, "expected": {"result": 0.015}, "tags": ["number", "exponent"]}
{"id": "parse-024", "function": "parse", "input": {"args": {"input": "0.1"}}, "expected": {"result": 0.1}, "tags": ["number"]}
{"id": "parse-025", "function": "parse", "input": {"args": {"input": "\"\\u00E9\""}}, "expected": {"result": "\u00e9"}, "tags": ["unicode", "uppercase-hex"]}
{"id": "parse-026", "function": "parse", "input": {"args": {"input": "\"\\ud83d\\ude00\""}}, "expected": {"result": "\ud83d\ude00"}, "tags": ["unicode", "surrogate-pair", "lowercase-hex"]}
{"id": "parse-027", "function": "parse", "input": {"args": {"input": "\"\\uDBFF\\uDFFF\""}}, "expected": {"result": "\udbff\udfff"}, "tags": ["unicode", "surrogate-pair", "max-code-point"]}
{"id": "parse-028", "function": "parse", "input": {"args": {"input": "\"\\uD7FF\""}}, "expected": {"result": "\ud7ff"}, "tags": ["unicode", "surrogate-boundary"]}
{"id": "parse-029", "function": "parse", "input": {"args": {"input": "\"\\uE000\""}}, "expected": {"result": "\ue000"}, "tags": ["unicode", "surrogate-boundary"]}
{"id": "parse-030", "function": "parse", "input": {"args": {"input": "\"\\u007f\""}}, "expected": {"result": "\u007f"}, "tags": ["unicode", "control"]}
{"id": "parse-031", "function": "parse", "input": {"args": {"input": "\"\u007f\""}}, "expected": {"result": "\u007f"}, "tags": ["string", "del"]}
{"id": "parse-032", "function": "parse", "input": {"args": {"input": "\"\u00e9\""}}, "expected": {"result": "\u00e9"}, "tags": ["string", "non-ascii"]}
{"id": "parse-033", "function": "parse", "input": {"args": {"input": "\"\ud83d\ude00\""}}, "expected": {"result": "\ud83d\ude00"}, "tags": ["string", "non-ascii", "astral"]}
{"id": "parse-034", "function": "parse", "input": {"args": {"input": "\"\\u0000\\u001f\""}}, "expected": {"result": "\u0000\u001f"}, "tags": ["string", "escapes", "control"]}
{"id": "parse-035", "function": "parse", "input": {"args": {"input": "\t\n\r [1]\t\n\r "}}, "expected": {"result": [1]}, "tags": ["whitespace"]}
{"id": "parse-036", "function": "parse", "input": {"args": {"input": "[ ]"}}, "expected": {"result": []}, "tags": ["array", "whitespace", "empty"]}
{"id": "parse-037", "function": "parse", "input": {"args": {"input": "{ }"}}, "expected": {"result": {}}, "tags": ["object", "whitespace", "empty"]}
{"id": "parse-038", "function": "parse", "input": {"args": {"input": "{\"\\u0061\":1}"}}, "expected": {"result": {"a": 1}}, "tags": ["object", "key-escape"]}
{"id": "parse-039", "function": "parse", "input": {"args": {"input": "{\"b\":1,\"a\":2}"}}, "expected": {"result": {"b": 1, "a": 2}}, "tags": ["object", "key-order"]}
{"id": "parse-040", "function": "parse", "input": {"args": {"input": "  42  "}}, "expected": {"result": 42}, "tags": ["number", "whitespace"]}
{"id": "parse-041", "function": "parse", "input": {"args": {"input": "9007199254740992"}}, "expected": {"result": 9007199254740992}, "tags": ["number", "integer", "exact-double"]}
{"id": "parse-042", "function": "parse", "input": {"args": {"input": "1e308"}}, "expected": {"result": 1e+308}, "tags": ["number", "limit", "max-magnitude"]}
{"id": "parse-043", "function": "parse", "input": {"args": {"input": "100000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000"}}, "expected": {"result": 1e+308}, "tags": ["number", "limit", "max-magnitude", "integer"]}
{"id": "parse-044", "function": "parse", "input": {"args": {"input": "1.7976931348623157e308"}}, "expected": {"result": 1.7976931348623157e+308}, "tags": ["number", "limit", "max-finite"]}
{"id": "parse-045", "function": "parse", "input": {"args": {"input": "1e-999"}}, "expected": {"result": 0}, "tags": ["number", "underflow"]}
{"id": "parse-046", "function": "parse", "input": {"args": {"input": "0e999999"}}, "expected": {"result": 0}, "tags": ["number", "zero", "exponent"]}
{"id": "parse-047", "function": "parse", "input": {"args": {"input": "[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[1]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]"}}, "expected": {"assertion": "depth(result) == 512"}, "tags": ["nesting", "limit", "max-depth"]}
{"id": "parse-048", "function": "parse", "input": {"args": {"input": "{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}"}}, "expected": {"assertion": "depth(result) == 512"}, "tags": ["nesting", "limit", "max-depth", "object"]}
{"id": "parse-049", "function": "parse", "input": {"args": {"input": "[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":1}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]"}}, "expected": {"assertion": "depth(result) == 512"}, "tags": ["nesting", "limit", "max-depth", "mixed"]}
{"id": "parse-050", "function": "parse", "input": {"args": {"input": "[[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[],[]]"}}, "expected": {"assertion": "len(result) == 520 and depth(result) == 2"}, "tags": ["nesting", "siblings"]}
{"id": "parse-051", "function": "parse", "input": {"args": {"input": "[\"[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[\"]"}}, "expected": {"assertion": "len(result) == 1 and depth(result) == 1"}, "tags": ["nesting", "brackets-in-string"]}
```

`SyntaxError` for input a lax parser would accept: number grammar, literals, structure, trailing garbage, strings, control characters, escapes, comments and whitespace outside the grammar.

```test-vectors
{"id": "parse-err-020", "function": "parse", "input": {"args": {"input": "00"}}, "expected": {"error": "SyntaxError"}, "tags": ["leading-zero"]}
{"id": "parse-err-021", "function": "parse", "input": {"args": {"input": "-00"}}, "expected": {"error": "SyntaxError"}, "tags": ["leading-zero"]}
{"id": "parse-err-022", "function": "parse", "input": {"args": {"input": "[01]"}}, "expected": {"error": "SyntaxError"}, "tags": ["leading-zero"]}
{"id": "parse-err-023", "function": "parse", "input": {"args": {"input": "0123"}}, "expected": {"error": "SyntaxError"}, "tags": ["leading-zero"]}
{"id": "parse-err-024", "function": "parse", "input": {"args": {"input": "-.5"}}, "expected": {"error": "SyntaxError"}, "tags": ["invalid-number"]}
{"id": "parse-err-025", "function": "parse", "input": {"args": {"input": "1.e3"}}, "expected": {"error": "SyntaxError"}, "tags": ["invalid-number"]}
{"id": "parse-err-026", "function": "parse", "input": {"args": {"input": "1e+"}}, "expected": {"error": "SyntaxError"}, "tags": ["invalid-number", "exponent-no-digits"]}
{"id": "parse-err-027", "function": "parse", "input": {"args": {"input": "1e+x"}}, "expected": {"error": "SyntaxError"}, "tags": ["invalid-number", "exponent-no-digits"]}
{"id": "parse-err-028", "function": "parse", "input": {"args": {"input": "1.5.2"}}, "expected": {"error": "SyntaxError"}, "tags": ["invalid-number"]}
{"id": "parse-err-029", "function": "parse", "input": {"args": {"input": "--1"}}, "expected": {"error": "SyntaxError"}, "tags": ["invalid-number"]}
{"id": "parse-err-030", "function": "parse", "input": {"args": {"input": "- 1"}}, "expected": {"error": "SyntaxError"}, "tags": ["invalid-number"]}
{"id": "parse-err-031", "function": "parse", "input": {"args": {"input": "1_000"}}, "expected": {"error": "SyntaxError"}, "tags": ["invalid-number"]}
{"id": "parse-err-032", "function": "parse", "input": {"args": {"input": "1,000"}}, "expected": {"error": "SyntaxError"}, "tags": ["invalid-number"]}
{"id": "parse-err-033", "function": "parse", "input": {"args": {"input": "0x1p3"}}, "expected": {"error": "SyntaxError"}, "tags": ["hex-literal"]}
{"id": "parse-err-034", "function": "parse", "input": {"args": {"input": "0b1"}}, "expected": {"error": "SyntaxError"}, "tags": ["invalid-number"]}
{"id": "parse-err-035", "function": "parse", "input": {"args": {"input": "[1e5.5]"}}, "expected": {"error": "SyntaxError"}, "tags": ["invalid-number"]}
{"id": "parse-err-036", "function": "parse", "input": {"args": {"input": "+Infinity"}}, "expected": {"error": "SyntaxError"}, "tags": ["bare-identifier"]}
{"id": "parse-err-037", "function": "parse", "input": {"args": {"input": "-NaN"}}, "expected": {"error": "SyntaxError"}, "tags": ["bare-identifier"]}
{"id": "parse-err-038", "function": "parse", "input": {"args": {"input": "[NaN]"}}, "expected": {"error": "SyntaxError"}, "tags": ["bare-identifier"]}
{"id": "parse-err-039", "function": "parse", "input": {"args": {"input": "{\"a\":Infinity}"}}, "expected": {"error": "SyntaxError"}, "tags": ["bare-identifier"]}
{"id": "parse-err-040", "function": "parse", "input": {"args": {"input": "nan"}}, "expected": {"error": "SyntaxError"}, "tags": ["bare-identifier"]}
{"id": "parse-err-041", "function": "parse", "input": {"args": {"input": "inf"}}, "expected": {"error": "SyntaxError"}, "tags": ["bare-identifier"]}
{"id": "parse-err-042", "function": "parse", "input": {"args": {"input": "tru"}}, "expected": {"error": "SyntaxError"}, "tags": ["truncated-literal"]}
{"id": "parse-err-043", "function": "parse", "input": {"args": {"input": "nul"}}, "expected": {"error": "SyntaxError"}, "tags": ["truncated-literal"]}
{"id": "parse-err-044", "function": "parse", "input": {"args": {"input": "fals"}}, "expected": {"error": "SyntaxError"}, "tags": ["truncated-literal"]}
{"id": "parse-err-045", "function": "parse", "input": {"args": {"input": "truee"}}, "expected": {"error": "SyntaxError"}, "tags": ["trailing-garbage", "literal"]}
{"id": "parse-err-046", "function": "parse", "input": {"args": {"input": "nulll"}}, "expected": {"error": "SyntaxError"}, "tags": ["trailing-garbage", "literal"]}
{"id": "parse-err-047", "function": "parse", "input": {"args": {"input": "TRUE"}}, "expected": {"error": "SyntaxError"}, "tags": ["capitalized-keyword"]}
{"id": "parse-err-048", "function": "parse", "input": {"args": {"input": "[Null]"}}, "expected": {"error": "SyntaxError"}, "tags": ["capitalized-keyword"]}
{"id": "parse-err-049", "function": "parse", "input": {"args": {"input": "nil"}}, "expected": {"error": "SyntaxError"}, "tags": ["bare-identifier"]}
{"id": "parse-err-050", "function": "parse", "input": {"args": {"input": "[1 2]"}}, "expected": {"error": "SyntaxError"}, "tags": ["missing-comma"]}
{"id": "parse-err-051", "function": "parse", "input": {"args": {"input": "{\"a\":1 \"b\":2}"}}, "expected": {"error": "SyntaxError"}, "tags": ["missing-comma"]}
{"id": "parse-err-052", "function": "parse", "input": {"args": {"input": "{\"a\" 1}"}}, "expected": {"error": "SyntaxError"}, "tags": ["missing-colon"]}
{"id": "parse-err-053", "function": "parse", "input": {"args": {"input": "{\"a\"}"}}, "expected": {"error": "SyntaxError"}, "tags": ["missing-colon"]}
{"id": "parse-err-054", "function": "parse", "input": {"args": {"input": "{\"a\":}"}}, "expected": {"error": "SyntaxError"}, "tags": ["missing-value"]}
{"id": "parse-err-055", "function": "parse", "input": {"args": {"input": "{:1}"}}, "expected": {"error": "SyntaxError"}, "tags": ["missing-key"]}
{"id": "parse-err-056", "function": "parse", "input": {"args": {"input": "{1:2}"}}, "expected": {"error": "SyntaxError"}, "tags": ["non-string-key"]}
{"id": "parse-err-057", "function": "parse", "input": {"args": {"input": "{\"a\"::1}"}}, "expected": {"error": "SyntaxError"}, "tags": ["double-colon"]}
{"id": "parse-err-058", "function": "parse", "input": {"args": {"input": "{,}"}}, "expected": {"error": "SyntaxError"}, "tags": ["comma"]}
{"id": "parse-err-059", "function": "parse", "input": {"args": {"input": "[,]"}}, "expected": {"error": "SyntaxError"}, "tags": ["comma"]}
{"id": "parse-err-060", "function": "parse", "input": {"args": {"input": "["}}, "expected": {"error": "SyntaxError"}, "tags": ["unclosed"]}
{"id": "parse-err-061", "function": "parse", "input": {"args": {"input": "]"}}, "expected": {"error": "SyntaxError"}, "tags": ["unopened"]}
{"id": "parse-err-062", "function": "parse", "input": {"args": {"input": "{"}}, "expected": {"error": "SyntaxError"}, "tags": ["unclosed"]}
{"id": "parse-err-063", "function": "parse", "input": {"args": {"input": "}"}}, "expected": {"error": "SyntaxError"}, "tags": ["unopened"]}
{"id": "parse-err-064", "function": "parse", "input": {"args": {"input": "[[]"}}, "expected": {"error": "SyntaxError"}, "tags": ["unclosed"]}
{"id": "parse-err-065", "function": "parse", "input": {"args": {"input": "{\"a\":[1}"}}, "expected": {"error": "SyntaxError"}, "tags": ["mismatch"]}
{"id": "parse-err-066", "function": "parse", "input": {"args": {"input": "[1,"}}, "expected": {"error": "SyntaxError"}, "tags": ["truncated"]}
{"id": "parse-err-067", "function": "parse", "input": {"args": {"input": "{\"a\":1,"}}, "expected": {"error": "SyntaxError"}, "tags": ["truncated"]}
{"id": "parse-err-068", "function": "parse", "input": {"args": {"input": "{\"a\""}}, "expected": {"error": "SyntaxError"}, "tags": ["truncated"]}
{"id": "parse-err-069", "function": "parse", "input": {"args": {"input": "{\"a\":1}}"}}, "expected": {"error": "SyntaxError"}, "tags": ["extra-bracket"]}
{"id": "parse-err-070", "function": "parse", "input": {"args": {"input": "[1,2,3,]"}}, "expected": {"error": "SyntaxError"}, "tags": ["trailing-comma"]}
{"id": "parse-err-071", "function": "parse", "input": {"args": {"input": "{\"a\":[1,],\"b\":2}"}}, "expected": {"error": "SyntaxError"}, "tags": ["trailing-comma", "nested"]}
{"id": "parse-err-072", "function": "parse", "input": {"args": {"input": "[1,2]\n[3]"}}, "expected": {"error": "SyntaxError"}, "tags": ["multiple-values"]}
{"id": "parse-err-073", "function": "parse", "input": {"args": {"input": "{}\n{}"}}, "expected": {"error": "SyntaxError"}, "tags": ["multiple-values", "ndjson"]}
{"id": "parse-err-074", "function": "parse", "input": {"args": {"input": "{} x"}}, "expected": {"error": "SyntaxError"}, "tags": ["trailing-garbage"]}
{"id": "parse-err-075", "function": "parse", "input": {"args": {"input": "{}{}"}}, "expected": {"error": "SyntaxError"}, "tags": ["trailing-garbage", "multiple-values"]}
{"id": "parse-err-076", "function": "parse", "input": {"args": {"input": "[] []"}}, "expected": {"error": "SyntaxError"}, "tags": ["trailing-garbage", "multiple-values"]}
{"id": "parse-err-077", "function": "parse", "input": {"args": {"input": "null,"}}, "expected": {"error": "SyntaxError"}, "tags": ["trailing-garbage"]}
{"id": "parse-err-078", "function": "parse", "input": {"args": {"input": "truefalse"}}, "expected": {"error": "SyntaxError"}, "tags": ["trailing-garbage"]}
{"id": "parse-err-079", "function": "parse", "input": {"args": {"input": "[1]x"}}, "expected": {"error": "SyntaxError"}, "tags": ["trailing-garbage"]}
{"id": "parse-err-080", "function": "parse", "input": {"args": {"input": "[1]\u0000"}}, "expected": {"error": "SyntaxError"}, "tags": ["trailing-garbage", "nul"]}
{"id": "parse-err-081", "function": "parse", "input": {"args": {"input": "\"a\nb\""}}, "expected": {"error": "SyntaxError"}, "tags": ["unescaped-control", "newline"]}
{"id": "parse-err-082", "function": "parse", "input": {"args": {"input": "\"a\tb\""}}, "expected": {"error": "SyntaxError"}, "tags": ["unescaped-control", "tab"]}
{"id": "parse-err-083", "function": "parse", "input": {"args": {"input": "\"a\rb\""}}, "expected": {"error": "SyntaxError"}, "tags": ["unescaped-control", "carriage-return"]}
{"id": "parse-err-084", "function": "parse", "input": {"args": {"input": "\"a\u0000b\""}}, "expected": {"error": "SyntaxError"}, "tags": ["unescaped-control", "nul"]}
{"id": "parse-err-085", "function": "parse", "input": {"args": {"input": "\"a\u001fb\""}}, "expected": {"error": "SyntaxError"}, "tags": ["unescaped-control", "limit"]}
{"id": "parse-err-086", "function": "parse", "input": {"args": {"input": "{\"a\nb\":1}"}}, "expected": {"error": "SyntaxError"}, "tags": ["unescaped-control", "key"]}
{"id": "parse-err-087", "function": "parse", "input": {"args": {"input": "\"abc"}}, "expected": {"error": "SyntaxError"}, "tags": ["unclosed", "string"]}
{"id": "parse-err-088", "function": "parse", "input": {"args": {"input": "\"abc\\\""}}, "expected": {"error": "SyntaxError"}, "tags": ["unclosed", "string", "escaped-quote"]}
{"id": "parse-err-089", "function": "parse", "input": {"args": {"input": "\"\\\""}}, "expected": {"error": "SyntaxError"}, "tags": ["unclosed", "string", "escaped-quote"]}
{"id": "parse-err-090", "function": "parse", "input": {"args": {"input": "\"\\"}}, "expected": {"error": "SyntaxError"}, "tags": ["truncated", "escape"]}
{"id": "parse-err-091", "function": "parse", "input": {"args": {"input": "\"\\'\""}}, "expected": {"error": "SyntaxError"}, "tags": ["invalid-escape"]}
{"id": "parse-err-092", "function": "parse", "input": {"args": {"input": "\"\\0\""}}, "expected": {"error": "SyntaxError"}, "tags": ["invalid-escape"]}
{"id": "parse-err-093", "function": "parse", "input": {"args": {"input": "\"\\x41\""}}, "expected": {"error": "SyntaxError"}, "tags": ["invalid-escape"]}
{"id": "parse-err-094", "function": "parse", "input": {"args": {"input": "\"\\U0041\""}}, "expected": {"error": "SyntaxError"}, "tags": ["invalid-escape", "uppercase-u"]}
{"id": "parse-err-095", "function": "parse", "input": {"args": {"input": "\"\\B\""}}, "expected": {"error": "SyntaxError"}, "tags": ["invalid-escape", "uppercase-letter"]}
{"id": "parse-err-096", "function": "parse", "input": {"args": {"input": "\"\\ \""}}, "expected": {"error": "SyntaxError"}, "tags": ["invalid-escape"]}
{"id": "parse-err-097", "function": "parse", "input": {"args": {"input": "\"\\u\""}}, "expected": {"error": "SyntaxError"}, "tags": ["truncated-unicode"]}
{"id": "parse-err-098", "function": "parse", "input": {"args": {"input": "\"\\u12\""}}, "expected": {"error": "SyntaxError"}, "tags": ["truncated-unicode"]}
{"id": "parse-err-099", "function": "parse", "input": {"args": {"input": "\"\\u123\""}}, "expected": {"error": "SyntaxError"}, "tags": ["truncated-unicode", "one-short"]}
{"id": "parse-err-100", "function": "parse", "input": {"args": {"input": "\"\\u12G4\""}}, "expected": {"error": "SyntaxError"}, "tags": ["invalid-unicode-hex"]}
{"id": "parse-err-101", "function": "parse", "input": {"args": {"input": "\"\\u+041\""}}, "expected": {"error": "SyntaxError"}, "tags": ["invalid-unicode-hex"]}
{"id": "parse-err-102", "function": "parse", "input": {"args": {"input": "\"\\u 041\""}}, "expected": {"error": "SyntaxError"}, "tags": ["invalid-unicode-hex"]}
{"id": "parse-err-103", "function": "parse", "input": {"args": {"input": "[\"a\",'b']"}}, "expected": {"error": "SyntaxError"}, "tags": ["single-quotes"]}
{"id": "parse-err-104", "function": "parse", "input": {"args": {"input": "{\"a\":'b'}"}}, "expected": {"error": "SyntaxError"}, "tags": ["single-quotes"]}
{"id": "parse-err-105", "function": "parse", "input": {"args": {"input": "{\"a\":1,'b':2}"}}, "expected": {"error": "SyntaxError"}, "tags": ["single-quotes"]}
{"id": "parse-err-106", "function": "parse", "input": {"args": {"input": "{1.5:2}"}}, "expected": {"error": "SyntaxError"}, "tags": ["non-string-key"]}
{"id": "parse-err-107", "function": "parse", "input": {"args": {"input": "{null:1}"}}, "expected": {"error": "SyntaxError"}, "tags": ["non-string-key"]}
{"id": "parse-err-108", "function": "parse", "input": {"args": {"input": "{a:1,\"b\":2}"}}, "expected": {"error": "SyntaxError"}, "tags": ["unquoted-key"]}
{"id": "parse-err-109", "function": "parse", "input": {"args": {"input": "[1,/*x*/2]"}}, "expected": {"error": "SyntaxError"}, "tags": ["comments"]}
{"id": "parse-err-110", "function": "parse", "input": {"args": {"input": "// c\n1"}}, "expected": {"error": "SyntaxError"}, "tags": ["comments"]}
{"id": "parse-err-111", "function": "parse", "input": {"args": {"input": "# c\n1"}}, "expected": {"error": "SyntaxError"}, "tags": ["comments", "hash"]}
{"id": "parse-err-112", "function": "parse", "input": {"args": {"input": "[1] /* unterminated"}}, "expected": {"error": "SyntaxError"}, "tags": ["comments"]}
{"id": "parse-err-113", "function": "parse", "input": {"args": {"input": "/"}}, "expected": {"error": "SyntaxError"}, "tags": ["comments"]}
{"id": "parse-err-114", "function": "parse", "input": {"args": {"input": "\u000b1"}}, "expected": {"error": "SyntaxError"}, "tags": ["whitespace", "vertical-tab"]}
{"id": "parse-err-115", "function": "parse", "input": {"args": {"input": "\f[]"}}, "expected": {"error": "SyntaxError"}, "tags": ["whitespace", "form-feed"]}
{"id": "parse-err-116", "function": "parse", "input": {"args": {"input": "\u00a0[]"}}, "expected": {"error": "SyntaxError"}, "tags": ["whitespace", "nbsp"]}
{"id": "parse-err-117", "function": "parse", "input": {"args": {"input": "[1,\u00a02]"}}, "expected": {"error": "SyntaxError"}, "tags": ["whitespace", "nbsp"]}
{"id": "parse-err-118", "function": "parse", "input": {"args": {"input": "[1]\u3000"}}, "expected": {"error": "SyntaxError"}, "tags": ["whitespace", "ideographic-space"]}
{"id": "parse-err-119", "function": "parse", "input": {"args": {"input": "\u000b"}}, "expected": {"error": "SyntaxError"}, "tags": ["whitespace", "vertical-tab", "empty"]}
```

`NumberOverflow`: the first invalid magnitudes just past the largest finite double.

```test-vectors
{"id": "parse-err-120", "function": "parse", "input": {"args": {"input": "1e309"}}, "expected": {"error": "NumberOverflow"}, "tags": ["overflow", "limit", "first-invalid"]}
{"id": "parse-err-121", "function": "parse", "input": {"args": {"input": "-1e309"}}, "expected": {"error": "NumberOverflow"}, "tags": ["overflow", "negative"]}
{"id": "parse-err-122", "function": "parse", "input": {"args": {"input": "1E+400"}}, "expected": {"error": "NumberOverflow"}, "tags": ["overflow", "exponent"]}
{"id": "parse-err-123", "function": "parse", "input": {"args": {"input": "1e999999"}}, "expected": {"error": "NumberOverflow"}, "tags": ["overflow", "exponent"]}
{"id": "parse-err-124", "function": "parse", "input": {"args": {"input": "1e99999999999999999999"}}, "expected": {"error": "NumberOverflow"}, "tags": ["overflow", "exponent", "huge-exponent"]}
{"id": "parse-err-125", "function": "parse", "input": {"args": {"input": "1.7976931348623159e308"}}, "expected": {"error": "NumberOverflow"}, "tags": ["overflow", "limit", "first-invalid"]}
{"id": "parse-err-126", "function": "parse", "input": {"args": {"input": "1000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000"}}, "expected": {"error": "NumberOverflow"}, "tags": ["overflow", "integer", "limit", "first-invalid"]}
{"id": "parse-err-127", "function": "parse", "input": {"args": {"input": "-1000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000"}}, "expected": {"error": "NumberOverflow"}, "tags": ["overflow", "integer", "negative"]}
{"id": "parse-err-128", "function": "parse", "input": {"args": {"input": "[1e999]"}}, "expected": {"error": "NumberOverflow"}, "tags": ["overflow", "nested"]}
{"id": "parse-err-129", "function": "parse", "input": {"args": {"input": "{\"a\":-1e999}"}}, "expected": {"error": "NumberOverflow"}, "tags": ["overflow", "nested", "negative"]}
{"id": "parse-err-130", "function": "parse", "input": {"args": {"input": "[1,2,1e999]"}}, "expected": {"error": "NumberOverflow"}, "tags": ["overflow", "nested"]}
```

`InvalidSurrogate`: unpaired and mis-ordered surrogate escapes, and the boundaries of the surrogate range.

```test-vectors
{"id": "parse-err-131", "function": "parse", "input": {"args": {"input": "\"\\uDFFF\""}}, "expected": {"error": "InvalidSurrogate"}, "tags": ["lone-surrogate", "limit"]}
{"id": "parse-err-132", "function": "parse", "input": {"args": {"input": "\"\\uDBFF\""}}, "expected": {"error": "InvalidSurrogate"}, "tags": ["lone-surrogate", "limit"]}
{"id": "parse-err-133", "function": "parse", "input": {"args": {"input": "\"\\ud800\""}}, "expected": {"error": "InvalidSurrogate"}, "tags": ["lone-surrogate", "lowercase-hex"]}
{"id": "parse-err-134", "function": "parse", "input": {"args": {"input": "\"\\uD800\\u0041\""}}, "expected": {"error": "InvalidSurrogate"}, "tags": ["lone-surrogate", "high-then-bmp"]}
{"id": "parse-err-135", "function": "parse", "input": {"args": {"input": "\"\\uD800x\""}}, "expected": {"error": "InvalidSurrogate"}, "tags": ["lone-surrogate", "high-then-char"]}
{"id": "parse-err-136", "function": "parse", "input": {"args": {"input": "\"\\uD800\\n\""}}, "expected": {"error": "InvalidSurrogate"}, "tags": ["lone-surrogate", "high-then-escape"]}
{"id": "parse-err-137", "function": "parse", "input": {"args": {"input": "\"\\uD800\\uD800\""}}, "expected": {"error": "InvalidSurrogate"}, "tags": ["lone-surrogate", "high-then-high"]}
{"id": "parse-err-138", "function": "parse", "input": {"args": {"input": "\"\\uDBFF\\uE000\""}}, "expected": {"error": "InvalidSurrogate"}, "tags": ["lone-surrogate", "high-then-bmp", "near-miss"]}
{"id": "parse-err-139", "function": "parse", "input": {"args": {"input": "\"\\uD83D\\\\uDE00\""}}, "expected": {"error": "InvalidSurrogate"}, "tags": ["lone-surrogate", "escaped-backslash"]}
{"id": "parse-err-140", "function": "parse", "input": {"args": {"input": "\"\\uD83D\\uDE0\""}}, "expected": {"error": "InvalidSurrogate"}, "tags": ["lone-surrogate", "truncated-low"]}
{"id": "parse-err-141", "function": "parse", "input": {"args": {"input": "\"\\uD83D\\uDE00\\uDE00\""}}, "expected": {"error": "InvalidSurrogate"}, "tags": ["lone-surrogate", "extra-low"]}
{"id": "parse-err-142", "function": "parse", "input": {"args": {"input": "\"\\uD83D\\uDE00\\uD83D\""}}, "expected": {"error": "InvalidSurrogate"}, "tags": ["lone-surrogate", "trailing-high"]}
{"id": "parse-err-143", "function": "parse", "input": {"args": {"input": "[\"ok\",\"\\uDC00\"]"}}, "expected": {"error": "InvalidSurrogate"}, "tags": ["lone-surrogate", "nested"]}
{"id": "parse-err-144", "function": "parse", "input": {"args": {"input": "{\"\\uD800\":1}"}}, "expected": {"error": "InvalidSurrogate"}, "tags": ["lone-surrogate", "key"]}
{"id": "parse-err-145", "function": "parse", "input": {"args": {"input": "{\"a\":\"\\uD800\\uDBFF\"}"}}, "expected": {"error": "InvalidSurrogate"}, "tags": ["lone-surrogate", "high-then-high", "nested"]}
```

`DepthLimitExceeded`: nesting of 513 levels, the first invalid depth, for arrays, objects and mixed containers.

```test-vectors
{"id": "parse-err-146", "function": "parse", "input": {"args": {"input": "[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]"}}, "expected": {"error": "DepthLimitExceeded"}, "tags": ["nesting", "limit", "first-invalid"]}
{"id": "parse-err-147", "function": "parse", "input": {"args": {"input": "{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":{\"a\":1}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}"}}, "expected": {"error": "DepthLimitExceeded"}, "tags": ["nesting", "limit", "first-invalid", "object"]}
{"id": "parse-err-148", "function": "parse", "input": {"args": {"input": "[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[{\"a\":[1]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]"}}, "expected": {"error": "DepthLimitExceeded"}, "tags": ["nesting", "limit", "first-invalid", "mixed"]}
{"id": "parse-err-149", "function": "parse", "input": {"args": {"input": "[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[["}}, "expected": {"error": "DepthLimitExceeded"}, "tags": ["nesting", "limit", "first-invalid", "truncated"]}
{"id": "parse-err-150", "function": "parse", "input": {"args": {"input": "[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]"}}, "expected": {"error": "DepthLimitExceeded"}, "tags": ["nesting", "deep"]}
{"id": "parse-err-151", "function": "parse", "input": {"args": {"input": "[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]"}}, "expected": {"error": "DepthLimitExceeded"}, "tags": ["nesting", "deep", "stack"]}
{"id": "parse-err-152", "function": "parse", "input": {"args": {"input": "[1,[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]"}}, "expected": {"error": "DepthLimitExceeded"}, "tags": ["nesting", "limit", "first-invalid", "sibling-prefix"]}
```

Precedence: the error at the earliest offset wins.

```test-vectors
{"id": "parse-err-153", "function": "parse", "input": {"args": {"input": "[x,\"\\uD800\"]"}}, "expected": {"error": "SyntaxError"}, "tags": ["precedence", "syntax-before-surrogate"]}
{"id": "parse-err-154", "function": "parse", "input": {"args": {"input": "[\"\\uD800\",x]"}}, "expected": {"error": "InvalidSurrogate"}, "tags": ["precedence", "surrogate-before-syntax"]}
{"id": "parse-err-155", "function": "parse", "input": {"args": {"input": "[x,1e999]"}}, "expected": {"error": "SyntaxError"}, "tags": ["precedence", "syntax-before-overflow"]}
{"id": "parse-err-156", "function": "parse", "input": {"args": {"input": "[1e999,x]"}}, "expected": {"error": "NumberOverflow"}, "tags": ["precedence", "overflow-before-syntax"]}
{"id": "parse-err-157", "function": "parse", "input": {"args": {"input": "1e999 x"}}, "expected": {"error": "NumberOverflow"}, "tags": ["precedence", "overflow-before-trailing-garbage"]}
{"id": "parse-err-158", "function": "parse", "input": {"args": {"input": "[\"\\uD800\",1e999]"}}, "expected": {"error": "InvalidSurrogate"}, "tags": ["precedence", "surrogate-before-overflow"]}
{"id": "parse-err-159", "function": "parse", "input": {"args": {"input": "[1e999,\"\\uD800\"]"}}, "expected": {"error": "NumberOverflow"}, "tags": ["precedence", "overflow-before-surrogate"]}
{"id": "parse-err-160", "function": "parse", "input": {"args": {"input": "[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[x"}}, "expected": {"error": "SyntaxError"}, "tags": ["precedence", "syntax-at-max-depth"]}
{"id": "parse-err-161", "function": "parse", "input": {"args": {"input": "[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[x"}}, "expected": {"error": "DepthLimitExceeded"}, "tags": ["precedence", "depth-before-syntax"]}
{"id": "parse-err-162", "function": "parse", "input": {"args": {"input": "[x[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[["}}, "expected": {"error": "SyntaxError"}, "tags": ["precedence", "syntax-before-depth"]}
{"id": "parse-err-163", "function": "parse", "input": {"args": {"input": "[\"\\uD800\",[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[["}}, "expected": {"error": "InvalidSurrogate"}, "tags": ["precedence", "surrogate-before-depth"]}
{"id": "parse-err-164", "function": "parse", "input": {"args": {"input": "[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[\"\\uD800\""}}, "expected": {"error": "DepthLimitExceeded"}, "tags": ["precedence", "depth-before-surrogate"]}
{"id": "parse-err-165", "function": "parse", "input": {"args": {"input": "[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[1e999"}}, "expected": {"error": "DepthLimitExceeded"}, "tags": ["precedence", "depth-before-overflow"]}
```

Numbers whose digits and exponent cancel, so that neither alone says whether the number is finite. Then the last finite value before overflow, the smallest nonzero double, and a surrogate pair in a key.

```test-vectors
{"id": "parse-052", "function": "parse", "input": {"args": {"input": "10000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000e-200"}}, "expected": {"result": 1e+200}, "tags": ["number", "exponent", "cancels-digits"]}
{"id": "parse-053", "function": "parse", "input": {"args": {"input": "0.00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000001e500"}}, "expected": {"result": 1e+99}, "tags": ["number", "exponent", "cancels-digits"]}
{"id": "parse-054", "function": "parse", "input": {"args": {"input": "0.001e310"}}, "expected": {"result": 1e+307}, "tags": ["number", "exponent", "cancels-digits"]}
{"id": "parse-055", "function": "parse", "input": {"args": {"input": "[1e-400,0.0e400]"}}, "expected": {"result": [0, 0]}, "tags": ["number", "zero", "nested"]}
{"id": "parse-056", "function": "parse", "input": {"args": {"input": "1.797693134862315807e308"}}, "expected": {"result": 1.7976931348623157e+308}, "tags": ["number", "limit", "max-finite"]}
{"id": "parse-057", "function": "parse", "input": {"args": {"input": "5e-324"}}, "expected": {"result": 5e-324}, "tags": ["number", "limit", "min-nonzero"]}
{"id": "parse-058", "function": "parse", "input": {"args": {"input": "{\"\\uD83D\\uDE00\":1}"}}, "expected": {"result": {"\ud83d\ude00": 1}}, "tags": ["unicode", "surrogate-pair", "key"]}
```

Large numbers that break off are a `SyntaxError`; complete ones are a `NumberOverflow`, whatever follows them. The last one is a lone low surrogate in a key.

```test-vectors
{"id": "parse-err-166", "function": "parse", "input": {"args": {"input": "9999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999."}}, "expected": {"error": "SyntaxError"}, "tags": ["precedence", "broken-number", "invalid-number"]}
{"id": "parse-err-167", "function": "parse", "input": {"args": {"input": "9999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999e"}}, "expected": {"error": "SyntaxError"}, "tags": ["precedence", "broken-number", "exponent-no-digits"]}
{"id": "parse-err-168", "function": "parse", "input": {"args": {"input": "9999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999e+"}}, "expected": {"error": "SyntaxError"}, "tags": ["precedence", "broken-number", "exponent-no-digits"]}
{"id": "parse-err-169", "function": "parse", "input": {"args": {"input": "[9999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999.x]"}}, "expected": {"error": "SyntaxError"}, "tags": ["precedence", "broken-number", "nested"]}
{"id": "parse-err-170", "function": "parse", "input": {"args": {"input": "9999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999.5"}}, "expected": {"error": "NumberOverflow"}, "tags": ["overflow", "fraction"]}
{"id": "parse-err-171", "function": "parse", "input": {"args": {"input": "1e999.5"}}, "expected": {"error": "NumberOverflow"}, "tags": ["precedence", "overflow-before-trailing-garbage"]}
{"id": "parse-err-172", "function": "parse", "input": {"args": {"input": "1e999e1"}}, "expected": {"error": "NumberOverflow"}, "tags": ["precedence", "overflow-before-trailing-garbage"]}
{"id": "parse-err-173", "function": "parse", "input": {"args": {"input": "0.01e311"}}, "expected": {"error": "NumberOverflow"}, "tags": ["overflow", "exponent", "limit"]}
{"id": "parse-err-174", "function": "parse", "input": {"args": {"input": "9999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999.5e"}}, "expected": {"error": "SyntaxError"}, "tags": ["precedence", "broken-number", "exponent-no-digits"]}
{"id": "parse-err-175", "function": "parse", "input": {"args": {"input": "9999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999.5E-"}}, "expected": {"error": "SyntaxError"}, "tags": ["precedence", "broken-number", "exponent-no-digits"]}
{"id": "parse-err-176", "function": "parse", "input": {"args": {"input": "1e999."}}, "expected": {"error": "NumberOverflow"}, "tags": ["precedence", "overflow-before-trailing-garbage"]}
{"id": "parse-err-177", "function": "parse", "input": {"args": {"input": "1e999e"}}, "expected": {"error": "NumberOverflow"}, "tags": ["precedence", "overflow-before-trailing-garbage"]}
{"id": "parse-err-178", "function": "parse", "input": {"args": {"input": "1.797693134862315808e308"}}, "expected": {"error": "NumberOverflow"}, "tags": ["overflow", "limit", "first-invalid"]}
{"id": "parse-err-179", "function": "parse", "input": {"args": {"input": "{\"\\uDC00\":1}"}}, "expected": {"error": "InvalidSurrogate"}, "tags": ["lone-surrogate", "key"]}
```

Error fields: the offset, line and column of a `SyntaxError`, the offset of an `InvalidSurrogate`, the `raw` of a `NumberOverflow` and the `limit` of a `DepthLimitExceeded`.

```test-vectors
{"id": "parse-pos-001", "function": "parse", "input": {"args": {"input": ""}}, "expected": {"error": "SyntaxError", "offset": 0, "line": 1, "column": 1}, "tags": ["empty"]}
{"id": "parse-pos-002", "function": "parse", "input": {"args": {"input": " \n "}}, "expected": {"error": "SyntaxError", "offset": 3, "line": 2, "column": 2}, "tags": ["empty", "line"]}
{"id": "parse-pos-003", "function": "parse", "input": {"args": {"input": "[1,]"}}, "expected": {"error": "SyntaxError", "offset": 3, "line": 1, "column": 4}, "tags": ["trailing-comma"]}
{"id": "parse-pos-004", "function": "parse", "input": {"args": {"input": "[1,\n 2,\n x]"}}, "expected": {"error": "SyntaxError", "offset": 9, "line": 3, "column": 2}, "tags": ["line"]}
{"id": "parse-pos-005", "function": "parse", "input": {"args": {"input": "{\n\t\"a\" 1}"}}, "expected": {"error": "SyntaxError", "offset": 7, "line": 2, "column": 6}, "tags": ["line", "missing-colon"]}
{"id": "parse-pos-006", "function": "parse", "input": {"args": {"input": "[1\r\n,\r\n!]"}}, "expected": {"error": "SyntaxError", "offset": 7, "line": 3, "column": 1}, "tags": ["line", "crlf"]}
{"id": "parse-pos-007", "function": "parse", "input": {"args": {"input": "[1,\r!]"}}, "expected": {"error": "SyntaxError", "offset": 4, "line": 1, "column": 5}, "tags": ["line", "cr-alone"]}
{"id": "parse-pos-008", "function": "parse", "input": {"args": {"input": "[1"}}, "expected": {"error": "SyntaxError", "offset": 2, "line": 1, "column": 3}, "tags": ["end-of-input"]}
{"id": "parse-pos-009", "function": "parse", "input": {"args": {"input": "[1\n"}}, "expected": {"error": "SyntaxError", "offset": 3, "line": 2, "column": 1}, "tags": ["end-of-input", "line"]}
{"id": "parse-pos-010", "function": "parse", "input": {"args": {"input": "\"abc"}}, "expected": {"error": "SyntaxError", "offset": 4, "line": 1, "column": 5}, "tags": ["end-of-input", "unterminated-string"]}
{"id": "parse-pos-011", "function": "parse", "input": {"args": {"input": "\"a\nb\""}}, "expected": {"error": "SyntaxError", "offset": 2, "line": 1, "column": 3}, "tags": ["control", "raw-newline"]}
{"id": "parse-pos-012", "function": "parse", "input": {"args": {"input": "\"a\\qb\""}}, "expected": {"error": "SyntaxError", "offset": 3, "line": 1, "column": 4}, "tags": ["bad-escape"]}
{"id": "parse-pos-013", "function": "parse", "input": {"args": {"input": "\"\\u12G4\""}}, "expected": {"error": "SyntaxError", "offset": 5, "line": 1, "column": 6}, "tags": ["invalid-unicode-hex"]}
{"id": "parse-pos-014", "function": "parse", "input": {"args": {"input": "tru"}}, "expected": {"error": "SyntaxError", "offset": 3, "line": 1, "column": 4}, "tags": ["end-of-input", "literal"]}
{"id": "parse-pos-015", "function": "parse", "input": {"args": {"input": "trux"}}, "expected": {"error": "SyntaxError", "offset": 3, "line": 1, "column": 4}, "tags": ["literal"]}
{"id": "parse-pos-016", "function": "parse", "input": {"args": {"input": "nulL"}}, "expected": {"error": "SyntaxError", "offset": 3, "line": 1, "column": 4}, "tags": ["literal"]}
{"id": "parse-pos-017", "function": "parse", "input": {"args": {"input": "01"}}, "expected": {"error": "SyntaxError", "offset": 1, "line": 1, "column": 2}, "tags": ["leading-zero"]}
{"id": "parse-pos-018", "function": "parse", "input": {"args": {"input": "-x"}}, "expected": {"error": "SyntaxError", "offset": 1, "line": 1, "column": 2}, "tags": ["invalid-number"]}
{"id": "parse-pos-019", "function": "parse", "input": {"args": {"input": "1."}}, "expected": {"error": "SyntaxError", "offset": 2, "line": 1, "column": 3}, "tags": ["end-of-input", "invalid-number"]}
{"id": "parse-pos-020", "function": "parse", "input": {"args": {"input": "[1.e3]"}}, "expected": {"error": "SyntaxError", "offset": 3, "line": 1, "column": 4}, "tags": ["invalid-number"]}
{"id": "parse-pos-021", "function": "parse", "input": {"args": {"input": "1 2"}}, "expected": {"error": "SyntaxError", "offset": 2, "line": 1, "column": 3}, "tags": ["trailing-garbage"]}
{"id": "parse-pos-022", "function": "parse", "input": {"args": {"input": "[1]]"}}, "expected": {"error": "SyntaxError", "offset": 3, "line": 1, "column": 4}, "tags": ["trailing-garbage"]}
{"id": "parse-pos-023", "function": "parse", "input": {"args": {"input": "{\"a\":1,}"}}, "expected": {"error": "SyntaxError", "offset": 7, "line": 1, "column": 8}, "tags": ["trailing-comma"]}
{"id": "parse-pos-024", "function": "parse", "input": {"args": {"input": "{1:2}"}}, "expected": {"error": "SyntaxError", "offset": 1, "line": 1, "column": 2}, "tags": ["non-string-key"]}
{"id": "parse-pos-025", "function": "parse", "input": {"args": {"input": "[\"\\uD800\",x]"}}, "expected": {"error": "InvalidSurrogate", "offset": 2}, "tags": ["lone-surrogate"]}
{"id": "parse-pos-026", "function": "parse", "input": {"args": {"input": "[\n\"ab\\uDC00\"]"}}, "expected": {"error": "InvalidSurrogate", "offset": 5}, "tags": ["lone-surrogate"]}
{"id": "parse-pos-027", "function": "parse", "input": {"args": {"input": "\"\\uD83D\\uDE00\\uDBFF\""}}, "expected": {"error": "InvalidSurrogate", "offset": 13}, "tags": ["lone-surrogate"]}
{"id": "parse-pos-028", "function": "parse", "input": {"args": {"input": "[1,-1e999]"}}, "expected": {"error": "NumberOverflow", "raw": "-1e999"}, "tags": ["overflow", "raw"]}
{"id": "parse-pos-029", "function": "parse", "input": {"args": {"input": "[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[["}}, "expected": {"error": "DepthLimitExceeded", "limit": 512}, "tags": ["nesting", "limit"]}
```

Bytes: a skipped BOM, and the shortest and longest forms UTF-8 allows.

```test-vectors
{"id": "parse-bytes-001", "function": "parse", "input": {"args": {"input_hex": "efbbbf5b315d"}}, "expected": {"result": [1]}, "tags": ["bytes", "bom"]}
{"id": "parse-bytes-002", "function": "parse", "input": {"args": {"input_hex": "22c3a9e282acf09f988022"}}, "expected": {"result": "\u00e9\u20ac\ud83d\ude00"}, "tags": ["bytes", "non-ascii"]}
{"id": "parse-bytes-003", "function": "parse", "input": {"args": {"input_hex": "22c280dfbfe0a080ed9fbfee8080efbfbff0908080f48fbfbf22"}}, "expected": {"result": "\u0080\u07ff\u0800\ud7ff\ue000\uffff\ud800\udc00\udbff\udfff"}, "tags": ["bytes", "limit"]}
```

Bytes that are refused: every kind of ill-formed UTF-8 at its limits, its place in the error order, a misplaced BOM, and positions after non-ASCII text.

```test-vectors
{"id": "parse-bytes-err-001", "function": "parse", "input": {"args": {"input_hex": "228022"}}, "expected": {"error": "InvalidUtf8", "offset": 1}, "tags": ["bytes", "invalid-utf8", "stray-continuation"]}
{"id": "parse-bytes-err-002", "function": "parse", "input": {"args": {"input_hex": "22bf22"}}, "expected": {"error": "InvalidUtf8", "offset": 1}, "tags": ["bytes", "invalid-utf8", "stray-continuation", "limit"]}
{"id": "parse-bytes-err-003", "function": "parse", "input": {"args": {"input_hex": "226162c08022"}}, "expected": {"error": "InvalidUtf8", "offset": 3}, "tags": ["bytes", "invalid-utf8", "overlong"]}
{"id": "parse-bytes-err-004", "function": "parse", "input": {"args": {"input_hex": "226162c1bf22"}}, "expected": {"error": "InvalidUtf8", "offset": 3}, "tags": ["bytes", "invalid-utf8", "overlong", "limit"]}
{"id": "parse-bytes-err-005", "function": "parse", "input": {"args": {"input_hex": "226162e09fbf22"}}, "expected": {"error": "InvalidUtf8", "offset": 3}, "tags": ["bytes", "invalid-utf8", "overlong", "limit"]}
{"id": "parse-bytes-err-006", "function": "parse", "input": {"args": {"input_hex": "226162f08fbfbf22"}}, "expected": {"error": "InvalidUtf8", "offset": 3}, "tags": ["bytes", "invalid-utf8", "overlong", "limit"]}
{"id": "parse-bytes-err-007", "function": "parse", "input": {"args": {"input_hex": "226162eda08022"}}, "expected": {"error": "InvalidUtf8", "offset": 3}, "tags": ["bytes", "invalid-utf8", "surrogate", "limit"]}
{"id": "parse-bytes-err-008", "function": "parse", "input": {"args": {"input_hex": "226162edbfbf22"}}, "expected": {"error": "InvalidUtf8", "offset": 3}, "tags": ["bytes", "invalid-utf8", "surrogate", "limit"]}
{"id": "parse-bytes-err-009", "function": "parse", "input": {"args": {"input_hex": "226162eda0bdedb88022"}}, "expected": {"error": "InvalidUtf8", "offset": 3}, "tags": ["bytes", "invalid-utf8", "surrogate", "pair"]}
{"id": "parse-bytes-err-010", "function": "parse", "input": {"args": {"input_hex": "226162f490808022"}}, "expected": {"error": "InvalidUtf8", "offset": 3}, "tags": ["bytes", "invalid-utf8", "past-max-code-point", "first-invalid"]}
{"id": "parse-bytes-err-011", "function": "parse", "input": {"args": {"input_hex": "226162f580808022"}}, "expected": {"error": "InvalidUtf8", "offset": 3}, "tags": ["bytes", "invalid-utf8", "never-valid"]}
{"id": "parse-bytes-err-012", "function": "parse", "input": {"args": {"input_hex": "226162ff22"}}, "expected": {"error": "InvalidUtf8", "offset": 3}, "tags": ["bytes", "invalid-utf8", "never-valid"]}
{"id": "parse-bytes-err-013", "function": "parse", "input": {"args": {"input_hex": "226162e228a122"}}, "expected": {"error": "InvalidUtf8", "offset": 3}, "tags": ["bytes", "invalid-utf8", "bad-continuation"]}
{"id": "parse-bytes-err-014", "function": "parse", "input": {"args": {"input_hex": "226162e28222"}}, "expected": {"error": "InvalidUtf8", "offset": 3}, "tags": ["bytes", "invalid-utf8", "truncated"]}
{"id": "parse-bytes-err-015", "function": "parse", "input": {"args": {"input_hex": "226162f09f98"}}, "expected": {"error": "InvalidUtf8", "offset": 3}, "tags": ["bytes", "invalid-utf8", "truncated", "end-of-input"]}
{"id": "parse-bytes-err-016", "function": "parse", "input": {"args": {"input_hex": "7b226bff223a317d"}}, "expected": {"error": "InvalidUtf8", "offset": 3}, "tags": ["bytes", "invalid-utf8", "key"]}
{"id": "parse-bytes-err-017", "function": "parse", "input": {"args": {"input_hex": "5b226162636465666768696a6b6c6d6e6f70222c226162636465666768696a6bff6c6d6e6f70225d"}}, "expected": {"error": "InvalidUtf8", "offset": 32}, "tags": ["bytes", "invalid-utf8", "long-string"]}
{"id": "parse-bytes-err-018", "function": "parse", "input": {"args": {"input_hex": "5b782c22ff225d"}}, "expected": {"error": "SyntaxError", "offset": 1, "line": 1, "column": 2}, "tags": ["bytes", "precedence", "syntax-before-utf8"]}
{"id": "parse-bytes-err-019", "function": "parse", "input": {"args": {"input_hex": "5b22ff222c785d"}}, "expected": {"error": "InvalidUtf8", "offset": 2}, "tags": ["bytes", "precedence", "utf8-before-syntax"]}
{"id": "parse-bytes-err-020", "function": "parse", "input": {"args": {"input_hex": "5b225c7544383030222c22ff225d"}}, "expected": {"error": "InvalidSurrogate", "offset": 2}, "tags": ["bytes", "precedence", "surrogate-before-utf8"]}
{"id": "parse-bytes-err-021", "function": "parse", "input": {"args": {"input_hex": "5b31653939392c22ff225d"}}, "expected": {"error": "NumberOverflow", "raw": "1e999"}, "tags": ["bytes", "precedence", "overflow-before-utf8"]}
{"id": "parse-bytes-err-022", "function": "parse", "input": {"args": {"input_hex": "5b22ff222c31653939395d"}}, "expected": {"error": "InvalidUtf8", "offset": 2}, "tags": ["bytes", "precedence", "utf8-before-overflow"]}
{"id": "parse-bytes-err-023", "function": "parse", "input": {"args": {"input_hex": "efbbbf5b785d"}}, "expected": {"error": "SyntaxError", "offset": 4, "line": 1, "column": 5}, "tags": ["bytes", "bom", "position"]}
{"id": "parse-bytes-err-024", "function": "parse", "input": {"args": {"input_hex": "efbbbfefbbbf31"}}, "expected": {"error": "SyntaxError", "offset": 3, "line": 1, "column": 4}, "tags": ["bytes", "bom", "second-bom"]}
{"id": "parse-bytes-err-025", "function": "parse", "input": {"args": {"input_hex": "5b312cefbbbf325d"}}, "expected": {"error": "SyntaxError", "offset": 3, "line": 1, "column": 4}, "tags": ["bytes", "bom", "not-at-start"]}
{"id": "parse-bytes-err-026", "function": "parse", "input": {"args": {"input_hex": "5b22c3a9222c785d"}}, "expected": {"error": "SyntaxError", "offset": 6, "line": 1, "column": 7}, "tags": ["bytes", "non-ascii", "position"]}
{"id": "parse-bytes-err-027", "function": "parse", "input": {"args": {"input_hex": "5b0a22f09f9880222c785d"}}, "expected": {"error": "SyntaxError", "offset": 9, "line": 2, "column": 8}, "tags": ["bytes", "non-ascii", "position", "line"]}
```

Long inputs: numbers whose digits and exponent cancel, inputs that a quadratic implementation cannot finish, and nesting that would exhaust a stack.

```test-vectors
{"id": "parse-long-001", "function": "parse", "input": {"args": {"input_parts": [["1", 1], ["0", 100000], ["e-100000", 1]]}}, "expected": {"result": 1}, "tags": ["number", "exponent", "cancels-digits"]}
{"id": "parse-long-002", "function": "parse", "input": {"args": {"input_parts": [["0.", 1], ["0", 99999], ["1e100000", 1]]}}, "expected": {"result": 1}, "tags": ["number", "exponent", "cancels-digits"]}
{"id": "parse-long-003", "function": "parse", "input": {"args": {"input_parts": [["0.", 1], ["9", 100000]]}}, "expected": {"result": 1}, "tags": ["number", "growth"]}
{"id": "parse-long-004", "function": "parse", "input": {"args": {"input_parts": [["[", 1], ["1,", 200000], ["1]", 1]]}}, "expected": {"assertion": "len(result) == 200001"}, "tags": ["array", "growth"]}
{"id": "parse-long-005", "function": "parse", "input": {"args": {"input_parts": [["\"", 1], ["a", 1000000], ["\"", 1]]}}, "expected": {"assertion": "len(result) == 1000000"}, "tags": ["string", "growth"]}
{"id": "parse-long-006", "function": "parse", "input": {"args": {"input_parts": [["\"", 1], ["\\n", 500000], ["\"", 1]]}}, "expected": {"assertion": "len(result) == 500000"}, "tags": ["string", "escapes", "growth"]}
{"id": "parse-long-007", "function": "parse", "input": {"args": {"input_parts": [["[", 1000000]]}}, "expected": {"error": "DepthLimitExceeded"}, "tags": ["nesting", "stack", "deep"]}
{"id": "parse-long-008", "function": "parse", "input": {"args": {"input_parts": [["{\"a\":", 200000]]}}, "expected": {"error": "DepthLimitExceeded"}, "tags": ["nesting", "stack", "deep", "object"]}
{"id": "parse-long-009", "function": "parse", "input": {"args": {"input_parts": [["1", 1], ["0", 100000]]}}, "expected": {"error": "NumberOverflow"}, "tags": ["overflow", "integer"]}
{"id": "parse-long-010", "function": "parse", "input": {"args": {"input_parts": [["4.45014771701440202508199667279499186358524265859260511351695091228726223124931264069530541271189424317838013700808305231545782515453032382772695923684574304409936197089118747150815050941806048037511737832041185193533879641611520514874130831632725201246060231058690536206311752656217652146466431814205051640436322226680064743260560117135282915796422274554896821334728738317548403413978098469341510556195293821919814730032341053661708792231510873354131880491105553390278848567812190177545006298062245710295816371174594568773301103242116891776567137054973871082078224775842509670618916870627821633352993761380751142008862499795052791018709663463944015644907297315659352441231715398102212132212018470035807616260163568645811358486831521563686919762403704226016998291015625e-308", 1]]}}, "expected": {"result": 4.450147717014402e-308}, "tags": ["number", "rounding", "tie-to-even"]}
{"id": "parse-long-011", "function": "parse", "input": {"args": {"input_parts": [["4.450147717014402025081996672794991863585242658592605113516950912287262231249312640695305412711894243178380137008083052315457825154530323827726959236845743044099361970891187471508150509418060480375117378320411851935338796416115205148741308316327252012460602310586905362063117526562176521464664318142050516404363222266800647432605601171352829157964222745548968213347287383175484034139780984693415105561952938219198147300323410536617087922315108733541318804911055533902788485678121901775450062980622457102958163711745945687733011032421168917765671370549738710820782247758425096706189168706278216333529937613807511420088624997950527910187096634639440156449072973156593524412317153981022121322120184700358076162601635686458113584868315215636869197624037042260169982910156251e-308", 1]]}}, "expected": {"result": 4.4501477170144023e-308}, "tags": ["number", "rounding", "above-tie"]}
{"id": "parse-long-012", "function": "parse", "input": {"args": {"input_parts": [["4.45014771701440202508199667279499186358524265859260511351695091228726223124931264069530541271189424317838013700808305231545782515453032382772695923684574304409936197089118747150815050941806048037511737832041185193533879641611520514874130831632725201246060231058690536206311752656217652146466431814205051640436322226680064743260560117135282915796422274554896821334728738317548403413978098469341510556195293821919814730032341053661708792231510873354131880491105553390278848567812190177545006298062245710295816371174594568773301103242116891776567137054973871082078224775842509670618916870627821633352993761380751142008862499795052791018709663463944015644907297315659352441231715398102212132212018470035807616260163568645811358486831521563686919762403704226016998291015625", 1], ["0", 100000], ["1e-308", 1]]}}, "expected": {"result": 4.4501477170144023e-308}, "tags": ["number", "rounding", "above-tie", "growth"]}
{"id": "parse-long-013", "function": "parse", "input": {"args": {"input_parts": [["4.45014771701440251914764251404153604015403552681397747857675352661202665683499514137081268292064610847821649864407543211202252060024805475438366959278553944287415798167306559780886369972946500822093454616939395562405743247311393587179131470373640557744498962306030263523273266659389190686273844438061610757538988082348741561964516148197776110323581423800429751880383178430296416384978052662540451464236950154372290444819242526339724727755372028367612233140452755328181529638887107210867274745595602918620135732098423503356981704302231953474664667838396644265370703825667756978382676143106568194200775798725448137345332679521829966869966268975935330693818311826037979822904224956476109468201955118135219258317189939548603786162277173854562306587467901408672332763671874", 1], ["9", 1000], ["e-308", 1]]}}, "expected": {"result": 4.4501477170144023e-308}, "tags": ["number", "rounding", "below-tie"]}
{"id": "parse-long-014", "function": "parse", "input": {"args": {"input_parts": [["1.00000000000000011102230246251565404236316680908203125", 1], ["0", 1000]]}}, "expected": {"result": 1}, "tags": ["number", "rounding", "tie-to-even"]}
{"id": "parse-long-015", "function": "parse", "input": {"args": {"input_parts": [["1.00000000000000011102230246251565404236316680908203125", 1], ["0", 1000], ["1", 1]]}}, "expected": {"result": 1.0000000000000002}, "tags": ["number", "rounding", "above-tie"]}
```

### serialize()

```test-vectors
{"id": "ser-001", "function": "serialize", "input": {"args": {"value": {}, "indent": 0}}, "expected": {"result": "{}"}, "tags": ["object", "compact"]}
{"id": "ser-002", "function": "serialize", "input": {"args": {"value": [], "indent": 0}}, "expected": {"result": "[]"}, "tags": ["array", "compact"]}
{"id": "ser-003", "function": "serialize", "input": {"args": {"value": "hello", "indent": 0}}, "expected": {"result": "\"hello\""}, "tags": ["string"]}
{"id": "ser-004", "function": "serialize", "input": {"args": {"value": 42, "indent": 0}}, "expected": {"result": "42"}, "tags": ["number"]}
{"id": "ser-005", "function": "serialize", "input": {"args": {"value": true, "indent": 0}}, "expected": {"result": "true"}, "tags": ["boolean"]}
{"id": "ser-006", "function": "serialize", "input": {"args": {"value": null, "indent": 0}}, "expected": {"result": "null"}, "tags": ["null"]}
{"id": "ser-007", "function": "serialize", "input": {"args": {"value": [1, "two", true, null], "indent": 0}}, "expected": {"result": "[1,\"two\",true,null]"}, "tags": ["array", "mixed"]}
{"id": "ser-008", "function": "serialize", "input": {"args": {"value": {"a": 1}, "indent": 2}}, "expected": {"result": "{\n  \"a\": 1\n}"}, "tags": ["object", "pretty"]}
{"id": "ser-009", "function": "serialize", "input": {"args": {"value": "hello \"world\"", "indent": 0}}, "expected": {"result": "\"hello \\\"world\\\"\""}, "tags": ["string", "escapes"]}
```

```test-vectors
{"id": "ser-ext-001", "function": "serialize", "input": {"args": {"value": {}, "indent": 0}}, "expected": {"result": "{}"}, "tags": ["object", "compact"]}
{"id": "ser-ext-002", "function": "serialize", "input": {"args": {"value": [], "indent": 0}}, "expected": {"result": "[]"}, "tags": ["array", "compact"]}
{"id": "ser-ext-003", "function": "serialize", "input": {"args": {"value": "hello", "indent": 0}}, "expected": {"result": "\"hello\""}, "tags": ["string"]}
{"id": "ser-ext-004", "function": "serialize", "input": {"args": {"value": 42, "indent": 0}}, "expected": {"result": "42"}, "tags": ["number"]}
{"id": "ser-ext-005", "function": "serialize", "input": {"args": {"value": 3.14, "indent": 0}}, "expected": {"result": "3.14"}, "tags": ["number"]}
{"id": "ser-ext-006", "function": "serialize", "input": {"args": {"value": true, "indent": 0}}, "expected": {"result": "true"}, "tags": ["boolean"]}
{"id": "ser-ext-007", "function": "serialize", "input": {"args": {"value": false, "indent": 0}}, "expected": {"result": "false"}, "tags": ["boolean"]}
{"id": "ser-ext-008", "function": "serialize", "input": {"args": {"value": null, "indent": 0}}, "expected": {"result": "null"}, "tags": ["null"]}
{"id": "ser-ext-009", "function": "serialize", "input": {"args": {"value": [1, "two", true, null], "indent": 0}}, "expected": {"result": "[1,\"two\",true,null]"}, "tags": ["array", "mixed"]}
{"id": "ser-ext-010", "function": "serialize", "input": {"args": {"value": {"a": 1}, "indent": 2}}, "expected": {"result": "{\n  \"a\": 1\n}"}, "tags": ["object", "pretty"]}
{"id": "ser-ext-011", "function": "serialize", "input": {"args": {"value": "hello \"world\"", "indent": 0}}, "expected": {"result": "\"hello \\\"world\\\"\""}, "tags": ["string", "escapes"]}
{"id": "ser-ext-012", "function": "serialize", "input": {"args": {"value": "back\\slash", "indent": 0}}, "expected": {"result": "\"back\\\\slash\""}, "tags": ["string", "escapes"]}
{"id": "ser-ext-013", "function": "serialize", "input": {"args": {"value": {"a": {"b": {"c": 1}}}, "indent": 0}}, "expected": {"result": "{\"a\":{\"b\":{\"c\":1}}}"}, "tags": ["nesting", "compact"]}
{"id": "ser-ext-014", "function": "serialize", "input": {"args": {"value": [1, [2, [3]]], "indent": 0}}, "expected": {"result": "[1,[2,[3]]]"}, "tags": ["nesting", "compact"]}
{"id": "ser-ext-015", "function": "serialize", "input": {"args": {"value": "", "indent": 0}}, "expected": {"result": "\"\""}, "tags": ["string", "empty"]}
```

Further `serialize` successes: string escaping, number forms, indentation, empty containers.

```test-vectors
{"id": "ser-010", "function": "serialize", "input": {"args": {"value": "\u0000", "indent": 0}}, "expected": {"result": "\"\\u0000\""}, "tags": ["string", "escapes", "control"]}
{"id": "ser-011", "function": "serialize", "input": {"args": {"value": "\u0001\u001f", "indent": 0}}, "expected": {"result": "\"\\u0001\\u001f\""}, "tags": ["string", "escapes", "control", "limit"]}
{"id": "ser-012", "function": "serialize", "input": {"args": {"value": "\b\f\n\r\t", "indent": 0}}, "expected": {"result": "\"\\b\\f\\n\\r\\t\""}, "tags": ["string", "escapes", "shorthand"]}
{"id": "ser-013", "function": "serialize", "input": {"args": {"value": "a\u000bb\u001bc", "indent": 0}}, "expected": {"result": "\"a\\u000bb\\u001bc\""}, "tags": ["string", "escapes", "control"]}
{"id": "ser-014", "function": "serialize", "input": {"args": {"value": " ~", "indent": 0}}, "expected": {"result": "\" ~\""}, "tags": ["string", "limit", "printable"]}
{"id": "ser-015", "function": "serialize", "input": {"args": {"value": "\u007f", "indent": 0}}, "expected": {"result": "\"\u007f\""}, "tags": ["string", "del", "verbatim"]}
{"id": "ser-016", "function": "serialize", "input": {"args": {"value": "\u00e9", "indent": 0}}, "expected": {"result": "\"\u00e9\""}, "tags": ["string", "non-ascii", "verbatim"]}
{"id": "ser-017", "function": "serialize", "input": {"args": {"value": "\ud83d\ude00", "indent": 0}}, "expected": {"result": "\"\ud83d\ude00\""}, "tags": ["string", "non-ascii", "astral", "verbatim"]}
{"id": "ser-018", "function": "serialize", "input": {"args": {"value": "a/b", "indent": 0}}, "expected": {"result": "\"a/b\""}, "tags": ["string", "solidus", "verbatim"]}
{"id": "ser-019", "function": "serialize", "input": {"args": {"value": "</script>", "indent": 0}}, "expected": {"result": "\"</script>\""}, "tags": ["string", "verbatim"]}
{"id": "ser-020", "function": "serialize", "input": {"args": {"value": "\\\"\\", "indent": 0}}, "expected": {"result": "\"\\\\\\\"\\\\\""}, "tags": ["string", "escapes"]}
{"id": "ser-021", "function": "serialize", "input": {"args": {"value": {"a\"b": 1, "c\nd": 2}, "indent": 0}}, "expected": {"result": "{\"a\\\"b\":1,\"c\\nd\":2}"}, "tags": ["object", "key-escape"]}
{"id": "ser-022", "function": "serialize", "input": {"args": {"value": {"\u00e9": 1}, "indent": 0}}, "expected": {"result": "{\"\u00e9\":1}"}, "tags": ["object", "key", "non-ascii"]}
{"id": "ser-023", "function": "serialize", "input": {"args": {"value": -1.5, "indent": 0}}, "expected": {"result": "-1.5"}, "tags": ["number", "negative"]}
{"id": "ser-024", "function": "serialize", "input": {"args": {"value": 0.1, "indent": 0}}, "expected": {"result": "0.1"}, "tags": ["number"]}
{"id": "ser-025", "function": "serialize", "input": {"args": {"value": -42, "indent": 0}}, "expected": {"result": "-42"}, "tags": ["number", "negative", "integer"]}
{"id": "ser-026", "function": "serialize", "input": {"args": {"value": 0, "indent": 0}}, "expected": {"result": "0"}, "tags": ["number", "zero"]}
{"id": "ser-027", "function": "serialize", "input": {"args": {"value": 123456.789, "indent": 0}}, "expected": {"result": "123456.789"}, "tags": ["number"]}
{"id": "ser-028", "function": "serialize", "input": {"args": {"value": 100, "indent": 0}}, "expected": {"result": "100"}, "tags": ["number", "integer"]}
{"id": "ser-029", "function": "serialize", "input": {"args": {"value": 0.001, "indent": 0}}, "expected": {"result": "0.001"}, "tags": ["number"]}
{"id": "ser-030", "function": "serialize", "input": {"args": {"value": {"a": [], "b": {}}, "indent": 2}}, "expected": {"result": "{\n  \"a\": [],\n  \"b\": {}\n}"}, "tags": ["pretty", "empty-containers"]}
{"id": "ser-031", "function": "serialize", "input": {"args": {"value": [[], {}], "indent": 2}}, "expected": {"result": "[\n  [],\n  {}\n]"}, "tags": ["pretty", "empty-containers"]}
{"id": "ser-032", "function": "serialize", "input": {"args": {"value": {"a": [1, 2], "b": {"c": null}}, "indent": 2}}, "expected": {"result": "{\n  \"a\": [\n    1,\n    2\n  ],\n  \"b\": {\n    \"c\": null\n  }\n}"}, "tags": ["pretty", "nesting"]}
{"id": "ser-033", "function": "serialize", "input": {"args": {"value": [1, [2, [3]]], "indent": 4}}, "expected": {"result": "[\n    1,\n    [\n        2,\n        [\n            3\n        ]\n    ]\n]"}, "tags": ["pretty", "nesting", "indent-4"]}
{"id": "ser-034", "function": "serialize", "input": {"args": {"value": {"a": 1, "b": 2}, "indent": 1}}, "expected": {"result": "{\n \"a\": 1,\n \"b\": 2\n}"}, "tags": ["pretty", "indent-1"]}
{"id": "ser-035", "function": "serialize", "input": {"args": {"value": [{"a": 1}, {"b": [true, false]}], "indent": 2}}, "expected": {"result": "[\n  {\n    \"a\": 1\n  },\n  {\n    \"b\": [\n      true,\n      false\n    ]\n  }\n]"}, "tags": ["pretty", "mixed"]}
{"id": "ser-036", "function": "serialize", "input": {"args": {"value": 42, "indent": 2}}, "expected": {"result": "42"}, "tags": ["pretty", "scalar"]}
{"id": "ser-037", "function": "serialize", "input": {"args": {"value": "x", "indent": 4}}, "expected": {"result": "\"x\""}, "tags": ["pretty", "scalar"]}
{"id": "ser-038", "function": "serialize", "input": {"args": {"value": [], "indent": 4}}, "expected": {"result": "[]"}, "tags": ["pretty", "empty"]}
{"id": "ser-039", "function": "serialize", "input": {"args": {"value": {}, "indent": 4}}, "expected": {"result": "{}"}, "tags": ["pretty", "empty"]}
{"id": "ser-040", "function": "serialize", "input": {"args": {"value": [1, 2], "indent": 0}}, "expected": {"result": "[1,2]"}, "tags": ["compact", "no-whitespace"]}
{"id": "ser-041", "function": "serialize", "input": {"args": {"value": {"a": [1, {"b": 2}]}, "indent": 0}}, "expected": {"result": "{\"a\":[1,{\"b\":2}]}"}, "tags": ["compact", "no-whitespace", "nesting"]}
{"id": "ser-042", "function": "serialize", "input": {"args": {"value": {"a": "line1\nline2"}, "indent": 2}}, "expected": {"result": "{\n  \"a\": \"line1\\nline2\"\n}"}, "tags": ["pretty", "string", "escapes"]}
```

`SerializeError`: non-finite Numbers (alone, nested, with and without `indent`) and a negative `indent`.

```test-vectors
{"id": "ser-err-001", "function": "serialize", "input": {"args": {"value": {"$nonfinite": "NaN"}, "indent": 0}}, "expected": {"error": "SerializeError"}, "tags": ["serialize-error", "nan"]}
{"id": "ser-err-002", "function": "serialize", "input": {"args": {"value": {"$nonfinite": "Infinity"}, "indent": 0}}, "expected": {"error": "SerializeError"}, "tags": ["serialize-error", "infinity"]}
{"id": "ser-err-003", "function": "serialize", "input": {"args": {"value": {"$nonfinite": "-Infinity"}, "indent": 0}}, "expected": {"error": "SerializeError"}, "tags": ["serialize-error", "infinity", "negative"]}
{"id": "ser-err-004", "function": "serialize", "input": {"args": {"value": [1, {"$nonfinite": "NaN"}], "indent": 0}}, "expected": {"error": "SerializeError"}, "tags": ["serialize-error", "nan", "nested"]}
{"id": "ser-err-005", "function": "serialize", "input": {"args": {"value": {"a": {"$nonfinite": "Infinity"}}, "indent": 0}}, "expected": {"error": "SerializeError"}, "tags": ["serialize-error", "infinity", "nested"]}
{"id": "ser-err-006", "function": "serialize", "input": {"args": {"value": {"a": [1, [2, {"$nonfinite": "-Infinity"}]]}, "indent": 0}}, "expected": {"error": "SerializeError"}, "tags": ["serialize-error", "infinity", "deeply-nested"]}
{"id": "ser-err-007", "function": "serialize", "input": {"args": {"value": {"$nonfinite": "NaN"}, "indent": 2}}, "expected": {"error": "SerializeError"}, "tags": ["serialize-error", "nan", "pretty"]}
{"id": "ser-err-008", "function": "serialize", "input": {"args": {"value": [1, 2, {"$nonfinite": "Infinity"}], "indent": 4}}, "expected": {"error": "SerializeError"}, "tags": ["serialize-error", "infinity", "pretty"]}
{"id": "ser-err-009", "function": "serialize", "input": {"args": {"value": [], "indent": -1}}, "expected": {"error": "SerializeError"}, "tags": ["serialize-error", "negative-indent", "limit", "first-invalid"]}
{"id": "ser-err-010", "function": "serialize", "input": {"args": {"value": {"a": 1}, "indent": -2}}, "expected": {"error": "SerializeError"}, "tags": ["serialize-error", "negative-indent"]}
{"id": "ser-err-011", "function": "serialize", "input": {"args": {"value": 1, "indent": -1}}, "expected": {"error": "SerializeError"}, "tags": ["serialize-error", "negative-indent", "scalar"]}
{"id": "ser-err-012", "function": "serialize", "input": {"args": {"value": {"$nonfinite": "NaN"}, "indent": -1}}, "expected": {"error": "SerializeError"}, "tags": ["serialize-error", "negative-indent", "nan"]}
{"id": "ser-err-013", "function": "serialize", "input": {"args": {"value": [1.5, 0, {"$nonfinite": "NaN"}, 2], "indent": 0}}, "expected": {"error": "SerializeError"}, "tags": ["serialize-error", "nan", "after-valid-numbers"]}
```

The nesting limit, Strings that are not well-formed Unicode, and which of two problems is reported.

```test-vectors
{"id": "ser-host-001", "function": "serialize", "input": {"args": {"value": {"$nested": 512}, "indent": 0}}, "expected": {"result": "[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]"}, "tags": ["nesting", "limit", "max-depth"]}
{"id": "ser-host-002", "function": "serialize", "input": {"args": {"value": {"$nested": 513}, "indent": 0}}, "expected": {"error": "DepthLimitExceeded", "limit": 512}, "tags": ["nesting", "limit", "first-invalid"]}
{"id": "ser-host-003", "function": "serialize", "input": {"args": {"value": {"a": {"$nested": 512}}, "indent": 0}}, "expected": {"error": "DepthLimitExceeded", "limit": 512}, "tags": ["nesting", "limit", "first-invalid", "object"]}
{"id": "ser-host-004", "function": "serialize", "input": {"args": {"value": {"$nested": 1000}, "indent": 2}}, "expected": {"error": "DepthLimitExceeded", "limit": 512}, "tags": ["nesting", "deep", "pretty"]}
{"id": "ser-host-005", "function": "serialize", "input": {"args": {"value": [{"$nested": 511}, {"$nested": 511}], "indent": 0}}, "expected": {"result": "[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]],[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]"}, "tags": ["nesting", "siblings", "max-depth"]}
{"id": "ser-host-006", "function": "serialize", "input": {"args": {"value": [{"$nonfinite": "NaN"}, {"$nested": 512}], "indent": 0}}, "expected": {"error": "SerializeError"}, "tags": ["precedence", "nan-before-depth"]}
{"id": "ser-host-007", "function": "serialize", "input": {"args": {"value": [{"$nested": 512}, {"$nonfinite": "NaN"}], "indent": 0}}, "expected": {"error": "DepthLimitExceeded", "limit": 512}, "tags": ["precedence", "depth-before-nan"]}
{"id": "ser-host-008", "function": "serialize", "input": {"args": {"value": {"$utf8_hex": "c3a9"}, "indent": 0}}, "expected": {"result": "\"\u00e9\""}, "tags": ["string", "bytes", "verbatim"]}
{"id": "ser-host-009", "function": "serialize", "input": {"args": {"value": {"$utf8_hex": "ff"}, "indent": 0}}, "expected": {"error": "SerializeError"}, "tags": ["serialize-error", "invalid-utf8"]}
{"id": "ser-host-010", "function": "serialize", "input": {"args": {"value": ["ok", {"$utf8_hex": "61eda080"}], "indent": 0}}, "expected": {"error": "SerializeError"}, "tags": ["serialize-error", "invalid-utf8", "surrogate"]}
{"id": "ser-host-011", "function": "serialize", "input": {"args": {"value": {"$utf8_hex": "6162e282"}, "indent": 0}}, "expected": {"error": "SerializeError"}, "tags": ["serialize-error", "invalid-utf8", "truncated"]}
{"id": "ser-host-012", "function": "serialize", "input": {"args": {"value": {"$object": [[{"$utf8_hex": "c080"}, 1]]}, "indent": 0}}, "expected": {"error": "SerializeError"}, "tags": ["serialize-error", "invalid-utf8", "key"]}
{"id": "ser-host-013", "function": "serialize", "input": {"args": {"value": {"$utf16_hex": "d83dde00"}, "indent": 0}}, "expected": {"result": "\"\ud83d\ude00\""}, "tags": ["string", "surrogate-pair", "verbatim"]}
{"id": "ser-host-014", "function": "serialize", "input": {"args": {"value": {"$utf16_hex": "d800"}, "indent": 0}}, "expected": {"error": "SerializeError"}, "tags": ["serialize-error", "lone-surrogate"]}
{"id": "ser-host-015", "function": "serialize", "input": {"args": {"value": {"$utf16_hex": "0061dc000062"}, "indent": 0}}, "expected": {"error": "SerializeError"}, "tags": ["serialize-error", "lone-surrogate"]}
{"id": "ser-host-016", "function": "serialize", "input": {"args": {"value": {"$utf16_hex": "de00d83d"}, "indent": 0}}, "expected": {"error": "SerializeError"}, "tags": ["serialize-error", "lone-surrogate", "reversed-pair"]}
{"id": "ser-host-017", "function": "serialize", "input": {"args": {"value": {"$object": [[{"$utf16_hex": "dbff"}, 1]]}, "indent": 0}}, "expected": {"error": "SerializeError"}, "tags": ["serialize-error", "lone-surrogate", "key"]}
```
