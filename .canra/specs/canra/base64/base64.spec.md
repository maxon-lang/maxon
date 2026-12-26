+++
name = "base64"
version = "1"
title = "Base64, Base64url, Base32 and Base16 (RFC 4648)"
keywords = ["base64", "base64url", "base32", "base16", "hex", "encoding", "binary-to-text", "rfc4648", "padding"]

[api]
functions = ["encode", "decode"]
types = ["Encoding", "DecodeMode", "Base64Error"]

[references]
items = [
  { label = "RFC 4648 -- The Base16, Base32, and Base64 Data Encodings", url = "https://www.rfc-editor.org/rfc/rfc4648.html" },
]

[test-vectors]
inline = true
+++

## Overview

This spec defines the four binary-to-text encodings of RFC 4648 behind two functions:

- **encode** -- converts bytes to text in one of four encodings: `base64`, `base64url`, `base32`, `base16`. The option `pad` (default `true`) controls whether `=` padding is written; it has no effect on `base16`.
- **decode** -- converts text in one of the four encodings back to bytes. The option `mode` is `"strict"` (default) or `"lenient"`.

**Strict** decoding is the canonical-form decoder: it accepts only text that `encode` could have produced, so every byte string has exactly one accepted text (two for `base64url`, which may be padded or unpadded). It rejects whitespace, lowercase `base32` and `base16`, missing or wrong padding, and non-zero pad bits. Use it for anything compared, hashed, signed or deduplicated.

**Lenient** decoding is the tolerant decoder for human- and legacy-produced text (MIME and PEM line wrapping, lowercase hex, stripped padding): it ignores ASCII whitespace, makes padding optional, folds case for `base32` and `base16`, and discards non-zero pad bits. It still rejects every other deviation.

Both modes report failures with one error type, `Base64Error`, whose variants are `InvalidCharacter`, `InvalidLength`, `InvalidPadding` and `NonCanonical`.

**Out of scope:**

- `base32hex` (RFC 4648 section 7) and every other alphabet (crypt, bcrypt, z-base-32, base58, base85).
- MIME-style line wrapping on encode: `encode` never writes line breaks or any other character outside the alphabet and `=`. A caller that needs wrapping splits the output itself.
- Streaming and incremental APIs; this spec is whole-buffer only.
- Reading or writing files, sockets or strings in a particular text encoding. `encode` returns ASCII text and `decode` takes text.

## Types

### Encoding

One of four string constants naming the encoding. Any other value is a caller error: an implementation MUST reject it with whatever argument-error mechanism the language uses and MUST NOT fall back to another encoding. It is not a `Base64Error`.

```pseudocode
type Encoding = "base64" | "base64url" | "base32" | "base16"
```

| Encoding | RFC 4648 | Alphabet (value 0 first) | Bits per symbol `w` | Group: bytes -> symbols (`B`) | Legal pad counts |
|---|---|---|---|---|---|
| `base64` | section 4 | `A-Z` (0-25), `a-z` (26-51), `0-9` (52-61), `+` (62), `/` (63) | 6 | 3 -> 4 | 1, 2 |
| `base64url` | section 5 | same as `base64` but `-` (62) and `_` (63) | 6 | 3 -> 4 | 1, 2 |
| `base32` | section 6 | `A-Z` (0-25), `2-7` (26-31) | 5 | 5 -> 8 | 1, 3, 4, 6 |
| `base16` | section 8 | `0-9` (0-9), `A-F` (10-15) | 4 | 1 -> 2 | none |

The pad character is `=` (U+003D). `base16` has no padding. 

Each encoding has exactly one alphabet: `+` and `/` are not in the `base64url` alphabet and `-` and `_` are not in the `base64` alphabet, so text that mixes the two sets is rejected by both.

The symbol sets are case-sensitive: lowercase letters are not in the `base32` or `base16` alphabet. Only `decode` in lenient mode folds case, and only for those two encodings. For `base64` and `base64url`, `A` and `a` are different symbols (values 0 and 26) in both modes.

### DecodeMode

```pseudocode
type DecodeMode = "strict" | "lenient"
```

An unknown mode is a caller error, like an unknown `Encoding`.

### Base64Error

```pseudocode
type Base64Error =
  | InvalidCharacter   // a character that is not allowed in this encoding and mode
  | InvalidLength      // the text length cannot be the encoding of any byte string
  | InvalidPadding     // "=" in a wrong place or in a wrong count
  | NonCanonical       // strict mode only: the pad bits of the last symbol are not all zero
```

Every failing input yields exactly one variant, chosen by the order of checks in `decode`.

### Bytes and text

`Bytes` is a sequence of octets of any length, including zero. Text is a sequence of characters. A valid encoded text contains only ASCII characters. A decoder that is handed raw bytes instead of characters treats every byte of `0x80` or above as a character outside the alphabet.

## Functions

### encode

```pseudocode
encode(data: Bytes, encoding: Encoding, pad: Bool = true) -> String
```

Encodes `data` in the named encoding. There is no error case for valid arguments.

**Parameters:**

| Name | Type | Required | Description |
|---|---|---|---|
| `data` | Bytes | yes | Bytes to encode, any length including zero |
| `encoding` | Encoding | yes | `"base64"`, `"base64url"`, `"base32"` or `"base16"` |
| `pad` | Bool | no | Default `true`. When `true`, `=` is appended to `base64`, `base64url` and `base32` output until its length is a multiple of `B` (4 or 8). When `false`, no `=` is written. Ignored for `base16`. |

An implementation MAY take `pad` as a member of an options object instead of a separate parameter; the name and default are the same.

**Returns:** The encoded text. It contains only symbols of the alphabet and, when padded, trailing `=`; it never contains whitespace or line breaks.

**Algorithm:**

1. Write the bytes as one bit string, the most significant bit of each byte first (big-endian bit order). The first byte supplies the first 8 bits.
2. Cut the bit string into groups of `w` bits from the left (`w` is 6, 5 or 4 as in the table). If the last group has fewer than `w` bits, append zero bits on its right until it has `w`. These appended bits are the pad bits; they MUST be zero.
3. Output, for each group in order, the alphabet symbol whose value is the group read as an unsigned integer. There are `ceil(8 * length(data) / w)` symbols.
4. If `pad` is `true` and the encoding is not `base16`, append `=` until the output length is a multiple of `B`.

The number of data symbols and `=` characters by remainder of `length(data)`:

| Encoding | `length(data)` mod group | Data symbols | `=` appended when `pad` is `true` |
|---|---|---|---|
| `base64`, `base64url` | 0 | 4 per 3 bytes | 0 |
| | 1 | 2 | 2 |
| | 2 | 3 | 1 |
| `base32` | 0 | 8 per 5 bytes | 0 |
| | 1 | 2 | 6 |
| | 2 | 4 | 4 |
| | 3 | 5 | 3 |
| | 4 | 7 | 1 |
| `base16` | any | 2 per byte | 0 (never padded) |

`base16` output is uppercase (`0-9A-F`). Output length is `4 * ceil(n / 3)` for padded `base64` and `base64url`, `8 * ceil(n / 5)` for padded `base32`, and `2 * n` for `base16`, where `n = length(data)`.

### decode

```pseudocode
decode(text: String, encoding: Encoding, mode: DecodeMode = "strict") -> Bytes | Base64Error
```

Decodes `text` in the named encoding.

**Parameters:**

| Name | Type | Required | Description |
|---|---|---|---|
| `text` | String | yes | The encoded text |
| `encoding` | Encoding | yes | `"base64"`, `"base64url"`, `"base32"` or `"base16"` |
| `mode` | DecodeMode | no | Default `"strict"`. `"lenient"` selects the tolerant rules below. |

An implementation MAY take `mode` as a member of an options object instead of a separate parameter; the name and default are the same.

**Returns:** The decoded bytes, or a `Base64Error`.

**Padding policy.** Padding is *required* when the encoding is `base64` or `base32` and the mode is `"strict"`. Padding is *optional* (present or absent, but exact when present) for `base64url` in strict mode and for `base64`, `base64url` and `base32` in lenient mode. `base16` has no padding in either mode.

**Algorithm:** The steps run in this order, and the first step that fails decides the error. Let `w` and `B` be taken from the encoding table.

1. **Normalize (lenient only).** Delete every space (0x20), horizontal tab (0x09), line feed (0x0A) and carriage return (0x0D) from `text`, wherever it occurs, including between `=` characters. For `base32` and `base16`, also replace each `a`-`z` with the matching `A`-`Z`. No other character is deleted or folded; in particular vertical tab, form feed and non-ASCII whitespace such as U+00A0 are kept and fail step 2. In strict mode nothing is normalized.
2. **Characters.** Every character must be a symbol of the encoding's alphabet or, except for `base16`, `=`. Otherwise return `InvalidCharacter`. (So in strict mode whitespace and lowercase `base32` or `base16` letters fail here; `=` in `base16` text fails here.)
3. **Padding placement.** Let `p` be the number of `=` characters at the very end of the text and `body` the text without them. If `body` contains any `=`, return `InvalidPadding`. Let `n = length(body)`.
4. **Length and pad count.**
   - If `p > 0`: if `(n + p) mod B != 0`, return `InvalidLength`. Otherwise `p` MUST be one of the encoding's legal pad counts (1 or 2 for `base64` and `base64url`; 1, 3, 4 or 6 for `base32`), else return `InvalidPadding`.
   - If `p == 0` and `n mod B == 0`: continue.
   - If `p == 0` and `n mod B != 0`: if padding is required, return `InvalidLength`. Otherwise compute `t = (n * w) mod 8` (the number of leftover bits, see step 5); if `t >= w`, return `InvalidLength`. (This rejects the lengths no byte string encodes to: `n mod 4 == 1` for `base64` and `base64url`; `n mod 8` of 1, 3 or 6 for `base32`; an odd `n` for `base16`. Padded text with such a data-symbol count fails the pad-count test above instead.)
5. **Decode.** Map each symbol of `body` to its value, write each value as `w` bits and concatenate them, first symbol first. The first `floor(n * w / 8)` complete bytes (big-endian bit order, as in `encode`) are the result. The remaining `t = (n * w) mod 8` bits are the pad bits. In strict mode, if any pad bit is `1`, return `NonCanonical`. In lenient mode discard them.
6. Return the bytes.

Leftover pad bits `t` by data-symbol count: `base64`/`base64url` with `n mod 4` of 2 or 3 have 4 or 2; `base32` with `n mod 8` of 2, 4, 5 or 7 have 2, 4, 1 or 3; `base16` and complete groups have none.

The error for an input with several faults is the one of the earliest failing step. Because the test-vector errors each contain exactly one fault, a conforming decoder cannot be told apart from one with a different order by the vectors alone; the order above is nevertheless normative.

## Behavioral Contracts

### encode()

**MUST:**

1. Use the alphabet of the named encoding and write symbols in the bit order of the algorithm (most significant bit first).
2. Set the pad bits of the last symbol to zero (RFC 4648 section 3.5).
3. When `pad` is `true` (the default), append `=` to `base64`, `base64url` and `base32` output until its length is a multiple of 4 (`base64`, `base64url`) or 8 (`base32`).
4. When `pad` is `false`, write no `=`.
5. Ignore `pad` for `base16`; `base16` output is never padded.
6. Write `base16` output in uppercase.
7. Never insert line breaks, whitespace or any other character (RFC 4648 section 3.1).
8. Return the empty string for empty input in every encoding and for either value of `pad`.

### decode()

**MUST (both modes):**

1. Reject any character outside the alphabet (after lenient normalization) and the allowed `=` with `InvalidCharacter`. This includes the other base64 alphabet's `+ / - _`, so alphabets cannot be mixed, and `=` in `base16`.
2. Accept `=` only as a final run of characters, and then only with the pad count that the number of data symbols requires. Any `=` before a data symbol is `InvalidPadding`.
3. Reject a text whose number of data symbols cannot be the encoding of any byte string with `InvalidLength`.
4. Return the empty byte string for empty input.
5. Follow the order of checks in the algorithm.

**MUST (strict):**

6. Accept a text if and only if it equals `encode(b, encoding, true)` for some `b` (`base64`, `base32`, `base16`), or equals `encode(b, "base64url", true)` or `encode(b, "base64url", false)` for some `b` (`base64url`); and then return `b`.
7. Not skip or tolerate whitespace, line breaks, lowercase `base32` or `base16`, or any other character.
8. Require padding for `base64` and `base32`: unpadded text whose length is not a multiple of `B` is `InvalidLength`. For `base64url`, accept both padded and unpadded text.
9. Reject non-zero pad bits with `NonCanonical`.

**MUST (lenient):**

10. Ignore ASCII space, tab, line feed and carriage return everywhere in the text, and no other character.
11. Accept padding that is absent, and padding that is present with the exact count; reject a present but wrong count (`InvalidLength` or `InvalidPadding` per the algorithm).
12. Accept lowercase and mixed-case `base32` and `base16`. `base64` and `base64url` remain case-sensitive.
13. Accept non-zero pad bits and discard them; `NonCanonical` is never returned.

### Both functions

**MUST:**

1. `decode(encode(b, e, p), e, "lenient") == b` for every byte string `b`, every encoding `e` and both values of `p`.
2. `decode(encode(b, e, true), e, "strict") == b` for every `b` and `e`. With `pad = false` strict decoding succeeds for `base64url` and `base16`, and for `base64` and `base32` only when no padding would have been written (`length(b)` is a multiple of 3 or 5).

## Edge Cases

- **Empty input.** `encode` returns `""` for every encoding and `pad`; `decode` of `""` returns empty bytes in both modes, for all four encodings (tags `empty`). In lenient mode, text made only of whitespace is also empty input.
- **Every padding remainder.** `base64` has three remainders (0, 1, 2 bytes: no `=`, `==`, `=`), `base32` five (0 to 4 bytes: no `=`, 6, 4, 3, 1) -- all reached by the RFC vectors (`rfc4648`). `base16` has none.
- **pad = false.** The same symbols without `=` (tag `pad-false`). It does nothing for `base16`. Strict `decode` of that output fails with `InvalidLength` for `base64` and `base32` (tag `missing-padding`) unless the length is already a multiple of `B`; lenient `decode` and strict `base64url` accept it.
- **Non-zero pad bits.** `"Zh=="` has the same data bits as `"Zg=="` (`66`) plus a stray 1 in the last symbol. Strict returns `NonCanonical`; lenient returns the same byte as `"Zg=="` (tag `trailing-bits`). Likewise `"Zm9="`, `"MZ======"` and the unpadded `base64url` text `"Zh"`.
- **Whitespace.** Strict rejects space, tab, LF and CR with `InvalidCharacter`; lenient removes exactly those four, even between `=` characters (`"Zg= ="`), and still rejects vertical tab and U+00A0 (tag `whitespace`). Whitespace is not a way to concatenate padded groups: in lenient mode `"Zg== Zg=="` is `InvalidPadding`.
- **Case.** Strict `base32` and `base16` accept uppercase only; lowercase is `InvalidCharacter` (tag `lowercase`). Lenient folds case (tags `lowercase`, `mixed-case`). `base64` letters are never folded.
- **Wrong pad count.** Too few or too many `=` that make the total length a non-multiple of `B` are `InvalidLength` (`"Zg="`, `"Zg==="`, `"MY====="`; tag `wrong-pad-count`); a total that is a multiple of `B` but has an illegal count is `InvalidPadding` (`"Z==="`, `"Zm9v===="`, `"MZXW6Y=="`; tags `too-much-padding`, `wrong-pad-count`). Lenient mode applies the same rule to padding that is present.
- **Padding in the wrong place.** `"Zg==Zg=="`, `"Zg=a"` and a leading `=` are `InvalidPadding` in both modes (tags `padding-in-middle`, `misplaced-padding`). Some libraries accept the first form as two padded blocks; this spec does not.
- **Alphabet mixing.** `-` and `_` in `base64` text, and `+` and `/` in `base64url` text, are `InvalidCharacter` in both modes, including inside one text that mixes both (`"+_8="`, tag `alphabet-mixing`).
- **Padding in base16.** `"66=="` is `InvalidCharacter` because `=` is not a `base16` symbol (tag `padding-not-allowed`).
- **Impossible lengths.** One data symbol too many or too few for any byte string (`"Zm9vY"`, `"Z"`, `"MZX"`, `"MZXW6Y"`, `"666"`) is `InvalidLength` (tags `impossible-length`, `odd-length`).
- **base64url padding.** Strict `decode` accepts both `"Zg=="` and `"Zg"`; a present but wrong count (`"Zg="`) is still `InvalidLength`; `"Zm9vY"` is `InvalidLength` (tags `padded`, `unpadded`).
- **Non-ASCII.** Any character above U+007F, including U+00A0, is `InvalidCharacter` in both modes (tag `non-ascii`).
- **Bytes 0x00 and 0xFF.** They map to the first and last symbols of each alphabet (`AAAA`, `////`, `____`, `74======`, `00FF`; tags `zero-byte`, `high-bytes`) and must not be confused with an end-of-input marker or a NUL terminator.

## Implementation Notes

- **Do not trust the platform decoder.** Many built-in decoders are lenient by default: Python's `base64.b64decode` without `validate=True` silently discards non-alphabet characters, Go's `encoding/base64` ignores CR and LF, and several runtimes accept unpadded input or do not check pad bits. Implement the algorithm above and test it against the error vectors, or wrap the platform call in the pre-checks of steps 1 to 4.
- **Decode table.** Use a 256-entry table from byte to symbol value, with a sentinel (for example 255) that is distinct from every value 0-63. One table per encoding; a lenient `base32` or `base16` table also maps lowercase letters.
- **Pad bits.** After the last symbol, for `base64`/`base64url` with 2 data symbols in the final group test `value & 0x0f == 0`, with 3 test `value & 0x03 == 0`. For `base32` the final group's last symbol needs `value & 0x03 == 0` (2 symbols), `value & 0x0f == 0` (4), `value & 0x01 == 0` (5) or `value & 0x07 == 0` (7).
- **Bit accumulator.** A simple decoder keeps an integer accumulator, shifts in `w` bits per symbol and emits a byte whenever 8 or more bits are held; the bits left at the end are the pad bits. Use an integer wide enough for the accumulator (32 bits is enough if the accumulator is masked after each byte).
- **Output size.** Pre-size decode output as `floor(n * w / 8)` bytes and encode output from the formulas in `encode`.
- **Choosing a mode.** Use strict for tokens, signatures, hashes and anything compared byte-for-byte: an alternative encoding of the same bytes is a malleability bug. Use lenient only at a boundary where the text is known to be hand-edited, wrapped or normalized by a sloppy producer.
- **Unpadded forms.** `base64url` without padding is common in JWTs, URLs and filenames; RFC 4648 section 5 allows omitting padding when the length is known implicitly. Strict `base64url` accepts it; strict `base64` and `base32` do not, so a caller that receives unpadded `base64` must say so by using lenient mode (or re-pad first).
- **Secrets.** When the text carries key material, a table-free constant-time decoder avoids cache-timing leaks. This is optional and does not change any result.

## References

- [RFC 4648 -- The Base16, Base32, and Base64 Data Encodings](https://www.rfc-editor.org/rfc/rfc4648.html) -- section 3.1 (no line feeds), 3.2 (padding), 3.3 (non-alphabet characters), 3.5 (canonical encoding and pad bits), 4 (base64), 5 (base64url), 6 (base32), 8 (base16), 10 (test vectors).
- [data-encoding (Rust crate)](https://docs.rs/data-encoding) -- the reference implementation the test vectors were generated with, configured for the strict and lenient modes above.

## Test Vectors

Conventions:

- Bytes cross the vector boundary as lowercase hex: the `data_hex` argument of `encode` and the `result_hex` of `decode`. Empty bytes are the empty string.
- `encoding` is one of the four `Encoding` strings. `pad` and `mode` are the option arguments; when a vector omits `pad` it is `true`, and when it omits `mode` it is `"strict"`.
- `text` and `result` are JSON strings. `\n`, `\r`, `\t` are line feed, carriage return and tab; a JSON escape of the form backslash, `u` and four hex digits stands for one character: `u000b` is vertical tab (U+000B), `u00a0` the no-break space (U+00A0) and `u00e9` the letter e with acute accent (U+00E9).
- The tags `strict` and `lenient` repeat the mode a `decode` vector runs in (a vector without a `mode` argument is `strict`).
- Every error vector contains exactly one fault.

Sources:

- RFC 4648 section 10 supplies the inputs `""`, `"f"`, `"fo"`, `"foo"`, `"foob"`, `"fooba"`, `"foobar"` for `base64`, `base32` and `base16` (tag `rfc4648`). The same inputs are encoded with `pad = false` in the `pad-false` vectors.
- `all-byte-values` vectors encode and decode the 256 bytes `00 01 .. ff` in order in each encoding.
- The remaining inputs are chosen to reach every alphabet end (`alphabet-edge`), the zero and `ff` bytes, every padding remainder, and each error variant in each mode.

### encode()

```test-vectors
{"id": "encode-001", "function": "encode", "input": {"args": {"data_hex": "", "encoding": "base64"}}, "expected": {"result": ""}, "tags": ["base64", "rfc4648", "empty"]}
{"id": "encode-002", "function": "encode", "input": {"args": {"data_hex": "66", "encoding": "base64"}}, "expected": {"result": "Zg=="}, "tags": ["base64", "rfc4648"]}
{"id": "encode-003", "function": "encode", "input": {"args": {"data_hex": "666f", "encoding": "base64"}}, "expected": {"result": "Zm8="}, "tags": ["base64", "rfc4648"]}
{"id": "encode-004", "function": "encode", "input": {"args": {"data_hex": "666f6f", "encoding": "base64"}}, "expected": {"result": "Zm9v"}, "tags": ["base64", "rfc4648"]}
{"id": "encode-005", "function": "encode", "input": {"args": {"data_hex": "666f6f62", "encoding": "base64"}}, "expected": {"result": "Zm9vYg=="}, "tags": ["base64", "rfc4648"]}
{"id": "encode-006", "function": "encode", "input": {"args": {"data_hex": "666f6f6261", "encoding": "base64"}}, "expected": {"result": "Zm9vYmE="}, "tags": ["base64", "rfc4648"]}
{"id": "encode-007", "function": "encode", "input": {"args": {"data_hex": "666f6f626172", "encoding": "base64"}}, "expected": {"result": "Zm9vYmFy"}, "tags": ["base64", "rfc4648"]}
{"id": "encode-008", "function": "encode", "input": {"args": {"data_hex": "", "encoding": "base32"}}, "expected": {"result": ""}, "tags": ["base32", "rfc4648", "empty"]}
{"id": "encode-009", "function": "encode", "input": {"args": {"data_hex": "66", "encoding": "base32"}}, "expected": {"result": "MY======"}, "tags": ["base32", "rfc4648"]}
{"id": "encode-010", "function": "encode", "input": {"args": {"data_hex": "666f", "encoding": "base32"}}, "expected": {"result": "MZXQ===="}, "tags": ["base32", "rfc4648"]}
{"id": "encode-011", "function": "encode", "input": {"args": {"data_hex": "666f6f", "encoding": "base32"}}, "expected": {"result": "MZXW6==="}, "tags": ["base32", "rfc4648"]}
{"id": "encode-012", "function": "encode", "input": {"args": {"data_hex": "666f6f62", "encoding": "base32"}}, "expected": {"result": "MZXW6YQ="}, "tags": ["base32", "rfc4648"]}
{"id": "encode-013", "function": "encode", "input": {"args": {"data_hex": "666f6f6261", "encoding": "base32"}}, "expected": {"result": "MZXW6YTB"}, "tags": ["base32", "rfc4648"]}
{"id": "encode-014", "function": "encode", "input": {"args": {"data_hex": "666f6f626172", "encoding": "base32"}}, "expected": {"result": "MZXW6YTBOI======"}, "tags": ["base32", "rfc4648"]}
{"id": "encode-015", "function": "encode", "input": {"args": {"data_hex": "", "encoding": "base16"}}, "expected": {"result": ""}, "tags": ["base16", "rfc4648", "empty"]}
{"id": "encode-016", "function": "encode", "input": {"args": {"data_hex": "66", "encoding": "base16"}}, "expected": {"result": "66"}, "tags": ["base16", "rfc4648"]}
{"id": "encode-017", "function": "encode", "input": {"args": {"data_hex": "666f", "encoding": "base16"}}, "expected": {"result": "666F"}, "tags": ["base16", "rfc4648"]}
{"id": "encode-018", "function": "encode", "input": {"args": {"data_hex": "666f6f", "encoding": "base16"}}, "expected": {"result": "666F6F"}, "tags": ["base16", "rfc4648"]}
{"id": "encode-019", "function": "encode", "input": {"args": {"data_hex": "666f6f62", "encoding": "base16"}}, "expected": {"result": "666F6F62"}, "tags": ["base16", "rfc4648"]}
{"id": "encode-020", "function": "encode", "input": {"args": {"data_hex": "666f6f6261", "encoding": "base16"}}, "expected": {"result": "666F6F6261"}, "tags": ["base16", "rfc4648"]}
{"id": "encode-021", "function": "encode", "input": {"args": {"data_hex": "666f6f626172", "encoding": "base16"}}, "expected": {"result": "666F6F626172"}, "tags": ["base16", "rfc4648"]}
{"id": "encode-022", "function": "encode", "input": {"args": {"data_hex": "68656c6c6f20776f726c64", "encoding": "base64", "pad": true}}, "expected": {"result": "aGVsbG8gd29ybGQ="}, "tags": ["base64", "multi-block", "explicit-pad"]}
{"id": "encode-023", "function": "encode", "input": {"args": {"data_hex": "68656c6c6f20776f726c64", "encoding": "base32"}}, "expected": {"result": "NBSWY3DPEB3W64TMMQ======"}, "tags": ["base32", "multi-block"]}
{"id": "encode-024", "function": "encode", "input": {"args": {"data_hex": "68656c6c6f20776f726c64", "encoding": "base16"}}, "expected": {"result": "68656C6C6F20776F726C64"}, "tags": ["base16", "multi-block"]}
{"id": "encode-025", "function": "encode", "input": {"args": {"data_hex": "fbff", "encoding": "base64"}}, "expected": {"result": "+/8="}, "tags": ["base64", "alphabet-edge", "plus-slash"]}
{"id": "encode-026", "function": "encode", "input": {"args": {"data_hex": "fbff", "encoding": "base64url"}}, "expected": {"result": "-_8="}, "tags": ["base64url", "alphabet-edge", "minus-underscore"]}
{"id": "encode-027", "function": "encode", "input": {"args": {"data_hex": "fbff", "encoding": "base64url", "pad": false}}, "expected": {"result": "-_8"}, "tags": ["base64url", "pad-false", "alphabet-edge"]}
{"id": "encode-028", "function": "encode", "input": {"args": {"data_hex": "ffffff", "encoding": "base64url"}}, "expected": {"result": "____"}, "tags": ["base64url", "alphabet-edge", "high-bytes"]}
{"id": "encode-029", "function": "encode", "input": {"args": {"data_hex": "3e3fbe", "encoding": "base64url"}}, "expected": {"result": "Pj--"}, "tags": ["base64url", "alphabet-edge"]}
{"id": "encode-030", "function": "encode", "input": {"args": {"data_hex": "66", "encoding": "base64url"}}, "expected": {"result": "Zg=="}, "tags": ["base64url", "rfc4648", "padded-default"]}
{"id": "encode-031", "function": "encode", "input": {"args": {"data_hex": "666f6f626172", "encoding": "base64url"}}, "expected": {"result": "Zm9vYmFy"}, "tags": ["base64url", "rfc4648"]}
{"id": "encode-032", "function": "encode", "input": {"args": {"data_hex": "66", "encoding": "base64", "pad": false}}, "expected": {"result": "Zg"}, "tags": ["base64", "pad-false", "rfc4648"]}
{"id": "encode-033", "function": "encode", "input": {"args": {"data_hex": "666f", "encoding": "base64", "pad": false}}, "expected": {"result": "Zm8"}, "tags": ["base64", "pad-false", "rfc4648"]}
{"id": "encode-034", "function": "encode", "input": {"args": {"data_hex": "666f6f", "encoding": "base64", "pad": false}}, "expected": {"result": "Zm9v"}, "tags": ["base64", "pad-false", "rfc4648"]}
{"id": "encode-035", "function": "encode", "input": {"args": {"data_hex": "666f6f62", "encoding": "base64", "pad": false}}, "expected": {"result": "Zm9vYg"}, "tags": ["base64", "pad-false", "rfc4648"]}
{"id": "encode-036", "function": "encode", "input": {"args": {"data_hex": "66", "encoding": "base32", "pad": false}}, "expected": {"result": "MY"}, "tags": ["base32", "pad-false", "rfc4648"]}
{"id": "encode-037", "function": "encode", "input": {"args": {"data_hex": "666f", "encoding": "base32", "pad": false}}, "expected": {"result": "MZXQ"}, "tags": ["base32", "pad-false", "rfc4648"]}
{"id": "encode-038", "function": "encode", "input": {"args": {"data_hex": "666f6f", "encoding": "base32", "pad": false}}, "expected": {"result": "MZXW6"}, "tags": ["base32", "pad-false", "rfc4648"]}
{"id": "encode-039", "function": "encode", "input": {"args": {"data_hex": "666f6f62", "encoding": "base32", "pad": false}}, "expected": {"result": "MZXW6YQ"}, "tags": ["base32", "pad-false", "rfc4648"]}
{"id": "encode-040", "function": "encode", "input": {"args": {"data_hex": "666f6f6261", "encoding": "base32", "pad": false}}, "expected": {"result": "MZXW6YTB"}, "tags": ["base32", "pad-false", "rfc4648"]}
{"id": "encode-041", "function": "encode", "input": {"args": {"data_hex": "666f6f626172", "encoding": "base32", "pad": false}}, "expected": {"result": "MZXW6YTBOI"}, "tags": ["base32", "pad-false", "rfc4648"]}
{"id": "encode-042", "function": "encode", "input": {"args": {"data_hex": "666f6f626172", "encoding": "base16", "pad": false}}, "expected": {"result": "666F6F626172"}, "tags": ["base16", "pad-false", "pad-ignored", "rfc4648"]}
{"id": "encode-043", "function": "encode", "input": {"args": {"data_hex": "00", "encoding": "base64"}}, "expected": {"result": "AA=="}, "tags": ["base64", "zero-byte"]}
{"id": "encode-044", "function": "encode", "input": {"args": {"data_hex": "ff", "encoding": "base64"}}, "expected": {"result": "/w=="}, "tags": ["base64", "high-bytes"]}
{"id": "encode-045", "function": "encode", "input": {"args": {"data_hex": "000000", "encoding": "base64"}}, "expected": {"result": "AAAA"}, "tags": ["base64", "zero-byte"]}
{"id": "encode-046", "function": "encode", "input": {"args": {"data_hex": "ffffff", "encoding": "base64"}}, "expected": {"result": "////"}, "tags": ["base64", "high-bytes", "alphabet-edge"]}
{"id": "encode-047", "function": "encode", "input": {"args": {"data_hex": "00", "encoding": "base32"}}, "expected": {"result": "AA======"}, "tags": ["base32", "zero-byte"]}
{"id": "encode-048", "function": "encode", "input": {"args": {"data_hex": "ff", "encoding": "base32"}}, "expected": {"result": "74======"}, "tags": ["base32", "high-bytes"]}
{"id": "encode-049", "function": "encode", "input": {"args": {"data_hex": "ffffffffff", "encoding": "base32"}}, "expected": {"result": "77777777"}, "tags": ["base32", "high-bytes", "full-block"]}
{"id": "encode-050", "function": "encode", "input": {"args": {"data_hex": "00ffab", "encoding": "base16"}}, "expected": {"result": "00FFAB"}, "tags": ["base16", "uppercase", "high-bytes"]}
{"id": "encode-051", "function": "encode", "input": {"args": {"data_hex": "000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9fa0a1a2a3a4a5a6a7a8a9aaabacadaeafb0b1b2b3b4b5b6b7b8b9babbbcbdbebfc0c1c2c3c4c5c6c7c8c9cacbcccdcecfd0d1d2d3d4d5d6d7d8d9dadbdcdddedfe0e1e2e3e4e5e6e7e8e9eaebecedeeeff0f1f2f3f4f5f6f7f8f9fafbfcfdfeff", "encoding": "base64"}}, "expected": {"result": "AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8gISIjJCUmJygpKissLS4vMDEyMzQ1Njc4OTo7PD0+P0BBQkNERUZHSElKS0xNTk9QUVJTVFVWV1hZWltcXV5fYGFiY2RlZmdoaWprbG1ub3BxcnN0dXZ3eHl6e3x9fn+AgYKDhIWGh4iJiouMjY6PkJGSk5SVlpeYmZqbnJ2en6ChoqOkpaanqKmqq6ytrq+wsbKztLW2t7i5uru8vb6/wMHCw8TFxsfIycrLzM3Oz9DR0tPU1dbX2Nna29zd3t/g4eLj5OXm5+jp6uvs7e7v8PHy8/T19vf4+fr7/P3+/w=="}, "tags": ["base64", "all-byte-values"]}
{"id": "encode-052", "function": "encode", "input": {"args": {"data_hex": "000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9fa0a1a2a3a4a5a6a7a8a9aaabacadaeafb0b1b2b3b4b5b6b7b8b9babbbcbdbebfc0c1c2c3c4c5c6c7c8c9cacbcccdcecfd0d1d2d3d4d5d6d7d8d9dadbdcdddedfe0e1e2e3e4e5e6e7e8e9eaebecedeeeff0f1f2f3f4f5f6f7f8f9fafbfcfdfeff", "encoding": "base64url"}}, "expected": {"result": "AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8gISIjJCUmJygpKissLS4vMDEyMzQ1Njc4OTo7PD0-P0BBQkNERUZHSElKS0xNTk9QUVJTVFVWV1hZWltcXV5fYGFiY2RlZmdoaWprbG1ub3BxcnN0dXZ3eHl6e3x9fn-AgYKDhIWGh4iJiouMjY6PkJGSk5SVlpeYmZqbnJ2en6ChoqOkpaanqKmqq6ytrq-wsbKztLW2t7i5uru8vb6_wMHCw8TFxsfIycrLzM3Oz9DR0tPU1dbX2Nna29zd3t_g4eLj5OXm5-jp6uvs7e7v8PHy8_T19vf4-fr7_P3-_w=="}, "tags": ["base64url", "all-byte-values"]}
{"id": "encode-053", "function": "encode", "input": {"args": {"data_hex": "000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9fa0a1a2a3a4a5a6a7a8a9aaabacadaeafb0b1b2b3b4b5b6b7b8b9babbbcbdbebfc0c1c2c3c4c5c6c7c8c9cacbcccdcecfd0d1d2d3d4d5d6d7d8d9dadbdcdddedfe0e1e2e3e4e5e6e7e8e9eaebecedeeeff0f1f2f3f4f5f6f7f8f9fafbfcfdfeff", "encoding": "base32"}}, "expected": {"result": "AAAQEAYEAUDAOCAJBIFQYDIOB4IBCEQTCQKRMFYYDENBWHA5DYPSAIJCEMSCKJRHFAUSUKZMFUXC6MBRGIZTINJWG44DSOR3HQ6T4P2AIFBEGRCFIZDUQSKKJNGE2TSPKBIVEU2UKVLFOWCZLJNVYXK6L5QGCYTDMRSWMZ3INFVGW3DNNZXXA4LSON2HK5TXPB4XU634PV7H7AEBQKBYJBMGQ6EITCULRSGY5D4QSGJJHFEVS2LZRGM2TOOJ3HU7UCQ2FI5EUWTKPKFJVKV2ZLNOV6YLDMVTWS23NN5YXG5LXPF5X274BQOCYPCMLRWHZDE4VS6MZXHM7UGR2LJ5JVOW27MNTWW33TO55X7A4HROHZHF43T6R2PK5PWO33XP6DY7F47U6X3PP6HZ7L57Z7P674======"}, "tags": ["base32", "all-byte-values"]}
{"id": "encode-054", "function": "encode", "input": {"args": {"data_hex": "000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9fa0a1a2a3a4a5a6a7a8a9aaabacadaeafb0b1b2b3b4b5b6b7b8b9babbbcbdbebfc0c1c2c3c4c5c6c7c8c9cacbcccdcecfd0d1d2d3d4d5d6d7d8d9dadbdcdddedfe0e1e2e3e4e5e6e7e8e9eaebecedeeeff0f1f2f3f4f5f6f7f8f9fafbfcfdfeff", "encoding": "base16"}}, "expected": {"result": "000102030405060708090A0B0C0D0E0F101112131415161718191A1B1C1D1E1F202122232425262728292A2B2C2D2E2F303132333435363738393A3B3C3D3E3F404142434445464748494A4B4C4D4E4F505152535455565758595A5B5C5D5E5F606162636465666768696A6B6C6D6E6F707172737475767778797A7B7C7D7E7F808182838485868788898A8B8C8D8E8F909192939495969798999A9B9C9D9E9FA0A1A2A3A4A5A6A7A8A9AAABACADAEAFB0B1B2B3B4B5B6B7B8B9BABBBCBDBEBFC0C1C2C3C4C5C6C7C8C9CACBCCCDCECFD0D1D2D3D4D5D6D7D8D9DADBDCDDDEDFE0E1E2E3E4E5E6E7E8E9EAEBECEDEEEFF0F1F2F3F4F5F6F7F8F9FAFBFCFDFEFF"}, "tags": ["base16", "all-byte-values"]}
```

### decode() in strict mode

```test-vectors
{"id": "decode-001", "function": "decode", "input": {"args": {"text": "", "encoding": "base64"}}, "expected": {"result_hex": ""}, "tags": ["base64", "strict", "rfc4648", "empty"]}
{"id": "decode-002", "function": "decode", "input": {"args": {"text": "Zg==", "encoding": "base64"}}, "expected": {"result_hex": "66"}, "tags": ["base64", "strict", "rfc4648"]}
{"id": "decode-003", "function": "decode", "input": {"args": {"text": "Zm8=", "encoding": "base64"}}, "expected": {"result_hex": "666f"}, "tags": ["base64", "strict", "rfc4648"]}
{"id": "decode-004", "function": "decode", "input": {"args": {"text": "Zm9v", "encoding": "base64", "mode": "strict"}}, "expected": {"result_hex": "666f6f"}, "tags": ["base64", "strict", "rfc4648"]}
{"id": "decode-005", "function": "decode", "input": {"args": {"text": "Zm9vYg==", "encoding": "base64"}}, "expected": {"result_hex": "666f6f62"}, "tags": ["base64", "strict", "rfc4648"]}
{"id": "decode-006", "function": "decode", "input": {"args": {"text": "Zm9vYmE=", "encoding": "base64"}}, "expected": {"result_hex": "666f6f6261"}, "tags": ["base64", "strict", "rfc4648"]}
{"id": "decode-007", "function": "decode", "input": {"args": {"text": "Zm9vYmFy", "encoding": "base64"}}, "expected": {"result_hex": "666f6f626172"}, "tags": ["base64", "strict", "rfc4648"]}
{"id": "decode-008", "function": "decode", "input": {"args": {"text": "", "encoding": "base32"}}, "expected": {"result_hex": ""}, "tags": ["base32", "strict", "rfc4648", "empty"]}
{"id": "decode-009", "function": "decode", "input": {"args": {"text": "MY======", "encoding": "base32"}}, "expected": {"result_hex": "66"}, "tags": ["base32", "strict", "rfc4648"]}
{"id": "decode-010", "function": "decode", "input": {"args": {"text": "MZXQ====", "encoding": "base32"}}, "expected": {"result_hex": "666f"}, "tags": ["base32", "strict", "rfc4648"]}
{"id": "decode-011", "function": "decode", "input": {"args": {"text": "MZXW6===", "encoding": "base32", "mode": "strict"}}, "expected": {"result_hex": "666f6f"}, "tags": ["base32", "strict", "rfc4648"]}
{"id": "decode-012", "function": "decode", "input": {"args": {"text": "MZXW6YQ=", "encoding": "base32"}}, "expected": {"result_hex": "666f6f62"}, "tags": ["base32", "strict", "rfc4648"]}
{"id": "decode-013", "function": "decode", "input": {"args": {"text": "MZXW6YTB", "encoding": "base32"}}, "expected": {"result_hex": "666f6f6261"}, "tags": ["base32", "strict", "rfc4648"]}
{"id": "decode-014", "function": "decode", "input": {"args": {"text": "MZXW6YTBOI======", "encoding": "base32"}}, "expected": {"result_hex": "666f6f626172"}, "tags": ["base32", "strict", "rfc4648"]}
{"id": "decode-015", "function": "decode", "input": {"args": {"text": "", "encoding": "base16"}}, "expected": {"result_hex": ""}, "tags": ["base16", "strict", "rfc4648", "empty"]}
{"id": "decode-016", "function": "decode", "input": {"args": {"text": "66", "encoding": "base16"}}, "expected": {"result_hex": "66"}, "tags": ["base16", "strict", "rfc4648"]}
{"id": "decode-017", "function": "decode", "input": {"args": {"text": "666F", "encoding": "base16"}}, "expected": {"result_hex": "666f"}, "tags": ["base16", "strict", "rfc4648"]}
{"id": "decode-018", "function": "decode", "input": {"args": {"text": "666F6F", "encoding": "base16", "mode": "strict"}}, "expected": {"result_hex": "666f6f"}, "tags": ["base16", "strict", "rfc4648"]}
{"id": "decode-019", "function": "decode", "input": {"args": {"text": "666F6F62", "encoding": "base16"}}, "expected": {"result_hex": "666f6f62"}, "tags": ["base16", "strict", "rfc4648"]}
{"id": "decode-020", "function": "decode", "input": {"args": {"text": "666F6F6261", "encoding": "base16"}}, "expected": {"result_hex": "666f6f6261"}, "tags": ["base16", "strict", "rfc4648"]}
{"id": "decode-021", "function": "decode", "input": {"args": {"text": "666F6F626172", "encoding": "base16"}}, "expected": {"result_hex": "666f6f626172"}, "tags": ["base16", "strict", "rfc4648"]}
{"id": "decode-022", "function": "decode", "input": {"args": {"text": "Zm9vYmFy", "encoding": "base64url"}}, "expected": {"result_hex": "666f6f626172"}, "tags": ["base64url", "strict", "rfc4648"]}
{"id": "decode-023", "function": "decode", "input": {"args": {"text": "Zg==", "encoding": "base64url"}}, "expected": {"result_hex": "66"}, "tags": ["base64url", "strict", "padded"]}
{"id": "decode-024", "function": "decode", "input": {"args": {"text": "Zg", "encoding": "base64url"}}, "expected": {"result_hex": "66"}, "tags": ["base64url", "strict", "unpadded"]}
{"id": "decode-025", "function": "decode", "input": {"args": {"text": "Zm9vYmE", "encoding": "base64url"}}, "expected": {"result_hex": "666f6f6261"}, "tags": ["base64url", "strict", "unpadded"]}
{"id": "decode-026", "function": "decode", "input": {"args": {"text": "-_8=", "encoding": "base64url"}}, "expected": {"result_hex": "fbff"}, "tags": ["base64url", "strict", "alphabet-edge", "padded"]}
{"id": "decode-027", "function": "decode", "input": {"args": {"text": "-_8", "encoding": "base64url"}}, "expected": {"result_hex": "fbff"}, "tags": ["base64url", "strict", "alphabet-edge", "unpadded"]}
{"id": "decode-028", "function": "decode", "input": {"args": {"text": "", "encoding": "base64url"}}, "expected": {"result_hex": ""}, "tags": ["base64url", "strict", "empty"]}
{"id": "decode-029", "function": "decode", "input": {"args": {"text": "+/8=", "encoding": "base64"}}, "expected": {"result_hex": "fbff"}, "tags": ["base64", "strict", "alphabet-edge"]}
{"id": "decode-030", "function": "decode", "input": {"args": {"text": "////", "encoding": "base64"}}, "expected": {"result_hex": "ffffff"}, "tags": ["base64", "strict", "high-bytes", "alphabet-edge"]}
{"id": "decode-031", "function": "decode", "input": {"args": {"text": "AAAA", "encoding": "base64"}}, "expected": {"result_hex": "000000"}, "tags": ["base64", "strict", "zero-byte", "alphabet-edge"]}
{"id": "decode-032", "function": "decode", "input": {"args": {"text": "/w==", "encoding": "base64"}}, "expected": {"result_hex": "ff"}, "tags": ["base64", "strict", "high-bytes"]}
{"id": "decode-033", "function": "decode", "input": {"args": {"text": "74======", "encoding": "base32"}}, "expected": {"result_hex": "ff"}, "tags": ["base32", "strict", "high-bytes"]}
{"id": "decode-034", "function": "decode", "input": {"args": {"text": "00FF", "encoding": "base16"}}, "expected": {"result_hex": "00ff"}, "tags": ["base16", "strict", "zero-byte", "high-bytes"]}
{"id": "decode-035", "function": "decode", "input": {"args": {"text": "AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8gISIjJCUmJygpKissLS4vMDEyMzQ1Njc4OTo7PD0+P0BBQkNERUZHSElKS0xNTk9QUVJTVFVWV1hZWltcXV5fYGFiY2RlZmdoaWprbG1ub3BxcnN0dXZ3eHl6e3x9fn+AgYKDhIWGh4iJiouMjY6PkJGSk5SVlpeYmZqbnJ2en6ChoqOkpaanqKmqq6ytrq+wsbKztLW2t7i5uru8vb6/wMHCw8TFxsfIycrLzM3Oz9DR0tPU1dbX2Nna29zd3t/g4eLj5OXm5+jp6uvs7e7v8PHy8/T19vf4+fr7/P3+/w==", "encoding": "base64", "mode": "strict"}}, "expected": {"result_hex": "000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9fa0a1a2a3a4a5a6a7a8a9aaabacadaeafb0b1b2b3b4b5b6b7b8b9babbbcbdbebfc0c1c2c3c4c5c6c7c8c9cacbcccdcecfd0d1d2d3d4d5d6d7d8d9dadbdcdddedfe0e1e2e3e4e5e6e7e8e9eaebecedeeeff0f1f2f3f4f5f6f7f8f9fafbfcfdfeff"}, "tags": ["base64", "strict", "all-byte-values"]}
{"id": "decode-036", "function": "decode", "input": {"args": {"text": "AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8gISIjJCUmJygpKissLS4vMDEyMzQ1Njc4OTo7PD0-P0BBQkNERUZHSElKS0xNTk9QUVJTVFVWV1hZWltcXV5fYGFiY2RlZmdoaWprbG1ub3BxcnN0dXZ3eHl6e3x9fn-AgYKDhIWGh4iJiouMjY6PkJGSk5SVlpeYmZqbnJ2en6ChoqOkpaanqKmqq6ytrq-wsbKztLW2t7i5uru8vb6_wMHCw8TFxsfIycrLzM3Oz9DR0tPU1dbX2Nna29zd3t_g4eLj5OXm5-jp6uvs7e7v8PHy8_T19vf4-fr7_P3-_w", "encoding": "base64url", "mode": "strict"}}, "expected": {"result_hex": "000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9fa0a1a2a3a4a5a6a7a8a9aaabacadaeafb0b1b2b3b4b5b6b7b8b9babbbcbdbebfc0c1c2c3c4c5c6c7c8c9cacbcccdcecfd0d1d2d3d4d5d6d7d8d9dadbdcdddedfe0e1e2e3e4e5e6e7e8e9eaebecedeeeff0f1f2f3f4f5f6f7f8f9fafbfcfdfeff"}, "tags": ["base64url", "strict", "all-byte-values"]}
{"id": "decode-037", "function": "decode", "input": {"args": {"text": "AAAQEAYEAUDAOCAJBIFQYDIOB4IBCEQTCQKRMFYYDENBWHA5DYPSAIJCEMSCKJRHFAUSUKZMFUXC6MBRGIZTINJWG44DSOR3HQ6T4P2AIFBEGRCFIZDUQSKKJNGE2TSPKBIVEU2UKVLFOWCZLJNVYXK6L5QGCYTDMRSWMZ3INFVGW3DNNZXXA4LSON2HK5TXPB4XU634PV7H7AEBQKBYJBMGQ6EITCULRSGY5D4QSGJJHFEVS2LZRGM2TOOJ3HU7UCQ2FI5EUWTKPKFJVKV2ZLNOV6YLDMVTWS23NN5YXG5LXPF5X274BQOCYPCMLRWHZDE4VS6MZXHM7UGR2LJ5JVOW27MNTWW33TO55X7A4HROHZHF43T6R2PK5PWO33XP6DY7F47U6X3PP6HZ7L57Z7P674======", "encoding": "base32", "mode": "strict"}}, "expected": {"result_hex": "000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9fa0a1a2a3a4a5a6a7a8a9aaabacadaeafb0b1b2b3b4b5b6b7b8b9babbbcbdbebfc0c1c2c3c4c5c6c7c8c9cacbcccdcecfd0d1d2d3d4d5d6d7d8d9dadbdcdddedfe0e1e2e3e4e5e6e7e8e9eaebecedeeeff0f1f2f3f4f5f6f7f8f9fafbfcfdfeff"}, "tags": ["base32", "strict", "all-byte-values"]}
{"id": "decode-038", "function": "decode", "input": {"args": {"text": "000102030405060708090A0B0C0D0E0F101112131415161718191A1B1C1D1E1F202122232425262728292A2B2C2D2E2F303132333435363738393A3B3C3D3E3F404142434445464748494A4B4C4D4E4F505152535455565758595A5B5C5D5E5F606162636465666768696A6B6C6D6E6F707172737475767778797A7B7C7D7E7F808182838485868788898A8B8C8D8E8F909192939495969798999A9B9C9D9E9FA0A1A2A3A4A5A6A7A8A9AAABACADAEAFB0B1B2B3B4B5B6B7B8B9BABBBCBDBEBFC0C1C2C3C4C5C6C7C8C9CACBCCCDCECFD0D1D2D3D4D5D6D7D8D9DADBDCDDDEDFE0E1E2E3E4E5E6E7E8E9EAEBECEDEEEFF0F1F2F3F4F5F6F7F8F9FAFBFCFDFEFF", "encoding": "base16", "mode": "strict"}}, "expected": {"result_hex": "000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9fa0a1a2a3a4a5a6a7a8a9aaabacadaeafb0b1b2b3b4b5b6b7b8b9babbbcbdbebfc0c1c2c3c4c5c6c7c8c9cacbcccdcecfd0d1d2d3d4d5d6d7d8d9dadbdcdddedfe0e1e2e3e4e5e6e7e8e9eaebecedeeeff0f1f2f3f4f5f6f7f8f9fafbfcfdfeff"}, "tags": ["base16", "strict", "all-byte-values"]}
```

### decode() in lenient mode

```test-vectors
{"id": "decode-lenient-001", "function": "decode", "input": {"args": {"text": "Zm9vYmFy", "encoding": "base64", "mode": "lenient"}}, "expected": {"result_hex": "666f6f626172"}, "tags": ["base64", "lenient", "canonical"]}
{"id": "decode-lenient-002", "function": "decode", "input": {"args": {"text": "Zm9v\r\nYmFy\r\n", "encoding": "base64", "mode": "lenient"}}, "expected": {"result_hex": "666f6f626172"}, "tags": ["base64", "lenient", "whitespace", "crlf"]}
{"id": "decode-lenient-003", "function": "decode", "input": {"args": {"text": " Zm9v YmFy ", "encoding": "base64", "mode": "lenient"}}, "expected": {"result_hex": "666f6f626172"}, "tags": ["base64", "lenient", "whitespace", "space"]}
{"id": "decode-lenient-004", "function": "decode", "input": {"args": {"text": "Zm\t9v\nYm\rFy", "encoding": "base64", "mode": "lenient"}}, "expected": {"result_hex": "666f6f626172"}, "tags": ["base64", "lenient", "whitespace", "tab"]}
{"id": "decode-lenient-005", "function": "decode", "input": {"args": {"text": "\t\r\n ", "encoding": "base64", "mode": "lenient"}}, "expected": {"result_hex": ""}, "tags": ["base64", "lenient", "whitespace", "empty"]}
{"id": "decode-lenient-006", "function": "decode", "input": {"args": {"text": "", "encoding": "base64", "mode": "lenient"}}, "expected": {"result_hex": ""}, "tags": ["base64", "lenient", "empty"]}
{"id": "decode-lenient-007", "function": "decode", "input": {"args": {"text": "Zg", "encoding": "base64", "mode": "lenient"}}, "expected": {"result_hex": "66"}, "tags": ["base64", "lenient", "unpadded"]}
{"id": "decode-lenient-008", "function": "decode", "input": {"args": {"text": "Zm8", "encoding": "base64", "mode": "lenient"}}, "expected": {"result_hex": "666f"}, "tags": ["base64", "lenient", "unpadded"]}
{"id": "decode-lenient-009", "function": "decode", "input": {"args": {"text": "Zm9vYg", "encoding": "base64", "mode": "lenient"}}, "expected": {"result_hex": "666f6f62"}, "tags": ["base64", "lenient", "unpadded"]}
{"id": "decode-lenient-010", "function": "decode", "input": {"args": {"text": "Zm9vYmE", "encoding": "base64", "mode": "lenient"}}, "expected": {"result_hex": "666f6f6261"}, "tags": ["base64", "lenient", "unpadded"]}
{"id": "decode-lenient-011", "function": "decode", "input": {"args": {"text": "Zg==", "encoding": "base64", "mode": "lenient"}}, "expected": {"result_hex": "66"}, "tags": ["base64", "lenient", "padded"]}
{"id": "decode-lenient-012", "function": "decode", "input": {"args": {"text": "Zg= =", "encoding": "base64", "mode": "lenient"}}, "expected": {"result_hex": "66"}, "tags": ["base64", "lenient", "whitespace", "padded"]}
{"id": "decode-lenient-013", "function": "decode", "input": {"args": {"text": "Zh==", "encoding": "base64", "mode": "lenient"}}, "expected": {"result_hex": "66"}, "tags": ["base64", "lenient", "trailing-bits"]}
{"id": "decode-lenient-014", "function": "decode", "input": {"args": {"text": "Zm9", "encoding": "base64", "mode": "lenient"}}, "expected": {"result_hex": "666f"}, "tags": ["base64", "lenient", "trailing-bits", "unpadded"]}
{"id": "decode-lenient-015", "function": "decode", "input": {"args": {"text": "-_8", "encoding": "base64url", "mode": "lenient"}}, "expected": {"result_hex": "fbff"}, "tags": ["base64url", "lenient", "alphabet-edge", "unpadded"]}
{"id": "decode-lenient-016", "function": "decode", "input": {"args": {"text": "-_ 8 =", "encoding": "base64url", "mode": "lenient"}}, "expected": {"result_hex": "fbff"}, "tags": ["base64url", "lenient", "alphabet-edge", "whitespace", "padded"]}
{"id": "decode-lenient-017", "function": "decode", "input": {"args": {"text": "mzxw6ytboi======", "encoding": "base32", "mode": "lenient"}}, "expected": {"result_hex": "666f6f626172"}, "tags": ["base32", "lenient", "lowercase"]}
{"id": "decode-lenient-018", "function": "decode", "input": {"args": {"text": "MzXw6YtBoI", "encoding": "base32", "mode": "lenient"}}, "expected": {"result_hex": "666f6f626172"}, "tags": ["base32", "lenient", "mixed-case", "unpadded"]}
{"id": "decode-lenient-019", "function": "decode", "input": {"args": {"text": "MZXW6YTBOI", "encoding": "base32", "mode": "lenient"}}, "expected": {"result_hex": "666f6f626172"}, "tags": ["base32", "lenient", "unpadded"]}
{"id": "decode-lenient-020", "function": "decode", "input": {"args": {"text": "MZXW6YQ", "encoding": "base32", "mode": "lenient"}}, "expected": {"result_hex": "666f6f62"}, "tags": ["base32", "lenient", "unpadded"]}
{"id": "decode-lenient-021", "function": "decode", "input": {"args": {"text": "MZXW6YTB\nOI======", "encoding": "base32", "mode": "lenient"}}, "expected": {"result_hex": "666f6f626172"}, "tags": ["base32", "lenient", "whitespace", "padded"]}
{"id": "decode-lenient-022", "function": "decode", "input": {"args": {"text": "MY", "encoding": "base32", "mode": "lenient"}}, "expected": {"result_hex": "66"}, "tags": ["base32", "lenient", "unpadded"]}
{"id": "decode-lenient-023", "function": "decode", "input": {"args": {"text": "MZ", "encoding": "base32", "mode": "lenient"}}, "expected": {"result_hex": "66"}, "tags": ["base32", "lenient", "trailing-bits", "unpadded"]}
{"id": "decode-lenient-024", "function": "decode", "input": {"args": {"text": "666f6f626172", "encoding": "base16", "mode": "lenient"}}, "expected": {"result_hex": "666f6f626172"}, "tags": ["base16", "lenient", "lowercase"]}
{"id": "decode-lenient-025", "function": "decode", "input": {"args": {"text": "66 6F\n6f 62\r\n61 72", "encoding": "base16", "mode": "lenient"}}, "expected": {"result_hex": "666f6f626172"}, "tags": ["base16", "lenient", "whitespace", "mixed-case"]}
{"id": "decode-lenient-026", "function": "decode", "input": {"args": {"text": "", "encoding": "base16", "mode": "lenient"}}, "expected": {"result_hex": ""}, "tags": ["base16", "lenient", "empty"]}
```

### decode() errors

Error vectors are grouped by variant: `InvalidCharacter` (001-024), `InvalidLength` (025-045), `InvalidPadding` (046-062), `NonCanonical` (063-072).

```test-vectors
{"id": "decode-err-001", "function": "decode", "input": {"args": {"text": "Zm 9", "encoding": "base64"}}, "expected": {"error": "InvalidCharacter"}, "tags": ["base64", "strict", "whitespace"]}
{"id": "decode-err-002", "function": "decode", "input": {"args": {"text": "Zm9\n", "encoding": "base64", "mode": "strict"}}, "expected": {"error": "InvalidCharacter"}, "tags": ["base64", "strict", "whitespace", "line-break"]}
{"id": "decode-err-003", "function": "decode", "input": {"args": {"text": "Zm9!", "encoding": "base64"}}, "expected": {"error": "InvalidCharacter"}, "tags": ["base64", "strict", "symbol"]}
{"id": "decode-err-004", "function": "decode", "input": {"args": {"text": "Zm9-", "encoding": "base64"}}, "expected": {"error": "InvalidCharacter"}, "tags": ["base64", "strict", "alphabet-mixing", "url-safe-in-standard"]}
{"id": "decode-err-005", "function": "decode", "input": {"args": {"text": "Zm9_", "encoding": "base64"}}, "expected": {"error": "InvalidCharacter"}, "tags": ["base64", "strict", "alphabet-mixing", "url-safe-in-standard"]}
{"id": "decode-err-006", "function": "decode", "input": {"args": {"text": "Zm9+", "encoding": "base64url"}}, "expected": {"error": "InvalidCharacter"}, "tags": ["base64url", "strict", "alphabet-mixing", "standard-in-url-safe"]}
{"id": "decode-err-007", "function": "decode", "input": {"args": {"text": "Zm9/", "encoding": "base64url"}}, "expected": {"error": "InvalidCharacter"}, "tags": ["base64url", "strict", "alphabet-mixing", "standard-in-url-safe"]}
{"id": "decode-err-008", "function": "decode", "input": {"args": {"text": "+_8=", "encoding": "base64"}}, "expected": {"error": "InvalidCharacter"}, "tags": ["base64", "strict", "alphabet-mixing", "mixed-in-one-text"]}
{"id": "decode-err-009", "function": "decode", "input": {"args": {"text": "-/8=", "encoding": "base64url"}}, "expected": {"error": "InvalidCharacter"}, "tags": ["base64url", "strict", "alphabet-mixing", "mixed-in-one-text"]}
{"id": "decode-err-010", "function": "decode", "input": {"args": {"text": "Zm9\u00e9", "encoding": "base64"}}, "expected": {"error": "InvalidCharacter"}, "tags": ["base64", "strict", "non-ascii"]}
{"id": "decode-err-011", "function": "decode", "input": {"args": {"text": "Zm9\u00a0", "encoding": "base64", "mode": "lenient"}}, "expected": {"error": "InvalidCharacter"}, "tags": ["base64", "lenient", "non-ascii", "non-breaking-space"]}
{"id": "decode-err-012", "function": "decode", "input": {"args": {"text": "Zm9\u000b", "encoding": "base64", "mode": "lenient"}}, "expected": {"error": "InvalidCharacter"}, "tags": ["base64", "lenient", "whitespace", "vertical-tab"]}
{"id": "decode-err-013", "function": "decode", "input": {"args": {"text": "Zm9!", "encoding": "base64", "mode": "lenient"}}, "expected": {"error": "InvalidCharacter"}, "tags": ["base64", "lenient", "symbol"]}
{"id": "decode-err-014", "function": "decode", "input": {"args": {"text": "Zm9+", "encoding": "base64url", "mode": "lenient"}}, "expected": {"error": "InvalidCharacter"}, "tags": ["base64url", "lenient", "alphabet-mixing", "standard-in-url-safe"]}
{"id": "decode-err-015", "function": "decode", "input": {"args": {"text": "mzxw6ytb", "encoding": "base32"}}, "expected": {"error": "InvalidCharacter"}, "tags": ["base32", "strict", "lowercase"]}
{"id": "decode-err-016", "function": "decode", "input": {"args": {"text": "MZXW6YT1", "encoding": "base32"}}, "expected": {"error": "InvalidCharacter"}, "tags": ["base32", "strict", "symbol", "digit-1"]}
{"id": "decode-err-017", "function": "decode", "input": {"args": {"text": "MZXW6Y28", "encoding": "base32"}}, "expected": {"error": "InvalidCharacter"}, "tags": ["base32", "strict", "symbol", "digit-8"]}
{"id": "decode-err-018", "function": "decode", "input": {"args": {"text": "MZXW6YT!", "encoding": "base32", "mode": "lenient"}}, "expected": {"error": "InvalidCharacter"}, "tags": ["base32", "lenient", "symbol"]}
{"id": "decode-err-019", "function": "decode", "input": {"args": {"text": "MZXW6YT0", "encoding": "base32", "mode": "lenient"}}, "expected": {"error": "InvalidCharacter"}, "tags": ["base32", "lenient", "symbol", "digit-0"]}
{"id": "decode-err-020", "function": "decode", "input": {"args": {"text": "666f", "encoding": "base16"}}, "expected": {"error": "InvalidCharacter"}, "tags": ["base16", "strict", "lowercase"]}
{"id": "decode-err-021", "function": "decode", "input": {"args": {"text": "6G", "encoding": "base16"}}, "expected": {"error": "InvalidCharacter"}, "tags": ["base16", "strict", "symbol"]}
{"id": "decode-err-022", "function": "decode", "input": {"args": {"text": "6\n6F", "encoding": "base16"}}, "expected": {"error": "InvalidCharacter"}, "tags": ["base16", "strict", "whitespace"]}
{"id": "decode-err-023", "function": "decode", "input": {"args": {"text": "66==", "encoding": "base16"}}, "expected": {"error": "InvalidCharacter"}, "tags": ["base16", "strict", "padding-not-allowed"]}
{"id": "decode-err-024", "function": "decode", "input": {"args": {"text": "66==", "encoding": "base16", "mode": "lenient"}}, "expected": {"error": "InvalidCharacter"}, "tags": ["base16", "lenient", "padding-not-allowed"]}
{"id": "decode-err-025", "function": "decode", "input": {"args": {"text": "Zg", "encoding": "base64"}}, "expected": {"error": "InvalidLength"}, "tags": ["base64", "strict", "missing-padding"]}
{"id": "decode-err-026", "function": "decode", "input": {"args": {"text": "Zg=", "encoding": "base64"}}, "expected": {"error": "InvalidLength"}, "tags": ["base64", "strict", "wrong-pad-count", "too-few"]}
{"id": "decode-err-027", "function": "decode", "input": {"args": {"text": "Zg===", "encoding": "base64"}}, "expected": {"error": "InvalidLength"}, "tags": ["base64", "strict", "wrong-pad-count", "too-many"]}
{"id": "decode-err-028", "function": "decode", "input": {"args": {"text": "Zm9vY", "encoding": "base64"}}, "expected": {"error": "InvalidLength"}, "tags": ["base64", "strict", "impossible-length"]}
{"id": "decode-err-029", "function": "decode", "input": {"args": {"text": "Zm9vYmFy=", "encoding": "base64"}}, "expected": {"error": "InvalidLength"}, "tags": ["base64", "strict", "wrong-pad-count"]}
{"id": "decode-err-030", "function": "decode", "input": {"args": {"text": "Zm9vY", "encoding": "base64url"}}, "expected": {"error": "InvalidLength"}, "tags": ["base64url", "strict", "impossible-length", "unpadded"]}
{"id": "decode-err-031", "function": "decode", "input": {"args": {"text": "Z", "encoding": "base64url"}}, "expected": {"error": "InvalidLength"}, "tags": ["base64url", "strict", "impossible-length", "unpadded"]}
{"id": "decode-err-032", "function": "decode", "input": {"args": {"text": "Zg=", "encoding": "base64url"}}, "expected": {"error": "InvalidLength"}, "tags": ["base64url", "strict", "wrong-pad-count", "too-few"]}
{"id": "decode-err-033", "function": "decode", "input": {"args": {"text": "Zm9vY", "encoding": "base64", "mode": "lenient"}}, "expected": {"error": "InvalidLength"}, "tags": ["base64", "lenient", "impossible-length"]}
{"id": "decode-err-034", "function": "decode", "input": {"args": {"text": "Zg=", "encoding": "base64", "mode": "lenient"}}, "expected": {"error": "InvalidLength"}, "tags": ["base64", "lenient", "wrong-pad-count", "too-few"]}
{"id": "decode-err-035", "function": "decode", "input": {"args": {"text": "Zg===", "encoding": "base64", "mode": "lenient"}}, "expected": {"error": "InvalidLength"}, "tags": ["base64", "lenient", "wrong-pad-count", "too-many"]}
{"id": "decode-err-036", "function": "decode", "input": {"args": {"text": "Z", "encoding": "base64", "mode": "lenient"}}, "expected": {"error": "InvalidLength"}, "tags": ["base64", "lenient", "impossible-length"]}
{"id": "decode-err-037", "function": "decode", "input": {"args": {"text": "MY", "encoding": "base32"}}, "expected": {"error": "InvalidLength"}, "tags": ["base32", "strict", "missing-padding"]}
{"id": "decode-err-038", "function": "decode", "input": {"args": {"text": "MZXW6YT", "encoding": "base32"}}, "expected": {"error": "InvalidLength"}, "tags": ["base32", "strict", "missing-padding"]}
{"id": "decode-err-039", "function": "decode", "input": {"args": {"text": "MY=====", "encoding": "base32"}}, "expected": {"error": "InvalidLength"}, "tags": ["base32", "strict", "wrong-pad-count", "too-few"]}
{"id": "decode-err-040", "function": "decode", "input": {"args": {"text": "MY=======", "encoding": "base32"}}, "expected": {"error": "InvalidLength"}, "tags": ["base32", "strict", "wrong-pad-count", "too-many"]}
{"id": "decode-err-041", "function": "decode", "input": {"args": {"text": "MZX", "encoding": "base32", "mode": "lenient"}}, "expected": {"error": "InvalidLength"}, "tags": ["base32", "lenient", "impossible-length"]}
{"id": "decode-err-042", "function": "decode", "input": {"args": {"text": "MZXW6Y", "encoding": "base32", "mode": "lenient"}}, "expected": {"error": "InvalidLength"}, "tags": ["base32", "lenient", "impossible-length"]}
{"id": "decode-err-043", "function": "decode", "input": {"args": {"text": "M", "encoding": "base32", "mode": "lenient"}}, "expected": {"error": "InvalidLength"}, "tags": ["base32", "lenient", "impossible-length"]}
{"id": "decode-err-044", "function": "decode", "input": {"args": {"text": "666", "encoding": "base16"}}, "expected": {"error": "InvalidLength"}, "tags": ["base16", "strict", "odd-length"]}
{"id": "decode-err-045", "function": "decode", "input": {"args": {"text": "6", "encoding": "base16", "mode": "lenient"}}, "expected": {"error": "InvalidLength"}, "tags": ["base16", "lenient", "odd-length"]}
{"id": "decode-err-046", "function": "decode", "input": {"args": {"text": "Zg==Zg==", "encoding": "base64"}}, "expected": {"error": "InvalidPadding"}, "tags": ["base64", "strict", "padding-in-middle"]}
{"id": "decode-err-047", "function": "decode", "input": {"args": {"text": "Zg==Zg==", "encoding": "base64", "mode": "lenient"}}, "expected": {"error": "InvalidPadding"}, "tags": ["base64", "lenient", "padding-in-middle"]}
{"id": "decode-err-048", "function": "decode", "input": {"args": {"text": "Zg== Zg==", "encoding": "base64", "mode": "lenient"}}, "expected": {"error": "InvalidPadding"}, "tags": ["base64", "lenient", "padding-in-middle", "whitespace"]}
{"id": "decode-err-049", "function": "decode", "input": {"args": {"text": "Zg==Zg==", "encoding": "base64url"}}, "expected": {"error": "InvalidPadding"}, "tags": ["base64url", "strict", "padding-in-middle"]}
{"id": "decode-err-050", "function": "decode", "input": {"args": {"text": "Zg=a", "encoding": "base64"}}, "expected": {"error": "InvalidPadding"}, "tags": ["base64", "strict", "misplaced-padding"]}
{"id": "decode-err-051", "function": "decode", "input": {"args": {"text": "=Zm9", "encoding": "base64"}}, "expected": {"error": "InvalidPadding"}, "tags": ["base64", "strict", "misplaced-padding", "leading-padding"]}
{"id": "decode-err-052", "function": "decode", "input": {"args": {"text": "Z===", "encoding": "base64"}}, "expected": {"error": "InvalidPadding"}, "tags": ["base64", "strict", "too-much-padding"]}
{"id": "decode-err-053", "function": "decode", "input": {"args": {"text": "====", "encoding": "base64"}}, "expected": {"error": "InvalidPadding"}, "tags": ["base64", "strict", "too-much-padding", "only-padding"]}
{"id": "decode-err-054", "function": "decode", "input": {"args": {"text": "Zm9v====", "encoding": "base64"}}, "expected": {"error": "InvalidPadding"}, "tags": ["base64", "strict", "too-much-padding"]}
{"id": "decode-err-055", "function": "decode", "input": {"args": {"text": "Zm9v====", "encoding": "base64", "mode": "lenient"}}, "expected": {"error": "InvalidPadding"}, "tags": ["base64", "lenient", "too-much-padding"]}
{"id": "decode-err-056", "function": "decode", "input": {"args": {"text": "Zm9vY===", "encoding": "base64url"}}, "expected": {"error": "InvalidPadding"}, "tags": ["base64url", "strict", "too-much-padding"]}
{"id": "decode-err-057", "function": "decode", "input": {"args": {"text": "MY======MY======", "encoding": "base32"}}, "expected": {"error": "InvalidPadding"}, "tags": ["base32", "strict", "padding-in-middle"]}
{"id": "decode-err-058", "function": "decode", "input": {"args": {"text": "MZXW6Y==", "encoding": "base32"}}, "expected": {"error": "InvalidPadding"}, "tags": ["base32", "strict", "wrong-pad-count"]}
{"id": "decode-err-059", "function": "decode", "input": {"args": {"text": "MZX=====", "encoding": "base32"}}, "expected": {"error": "InvalidPadding"}, "tags": ["base32", "strict", "wrong-pad-count"]}
{"id": "decode-err-060", "function": "decode", "input": {"args": {"text": "MZXW6YTB========", "encoding": "base32"}}, "expected": {"error": "InvalidPadding"}, "tags": ["base32", "strict", "too-much-padding"]}
{"id": "decode-err-061", "function": "decode", "input": {"args": {"text": "MZXW6Y==", "encoding": "base32", "mode": "lenient"}}, "expected": {"error": "InvalidPadding"}, "tags": ["base32", "lenient", "wrong-pad-count"]}
{"id": "decode-err-062", "function": "decode", "input": {"args": {"text": "MZXW6YTB========", "encoding": "base32", "mode": "lenient"}}, "expected": {"error": "InvalidPadding"}, "tags": ["base32", "lenient", "too-much-padding"]}
{"id": "decode-err-063", "function": "decode", "input": {"args": {"text": "Zh==", "encoding": "base64"}}, "expected": {"error": "NonCanonical"}, "tags": ["base64", "strict", "trailing-bits"]}
{"id": "decode-err-064", "function": "decode", "input": {"args": {"text": "Zm9=", "encoding": "base64"}}, "expected": {"error": "NonCanonical"}, "tags": ["base64", "strict", "trailing-bits"]}
{"id": "decode-err-065", "function": "decode", "input": {"args": {"text": "//==", "encoding": "base64"}}, "expected": {"error": "NonCanonical"}, "tags": ["base64", "strict", "trailing-bits", "high-bytes"]}
{"id": "decode-err-066", "function": "decode", "input": {"args": {"text": "Zh", "encoding": "base64url"}}, "expected": {"error": "NonCanonical"}, "tags": ["base64url", "strict", "trailing-bits", "unpadded"]}
{"id": "decode-err-067", "function": "decode", "input": {"args": {"text": "Zm9", "encoding": "base64url"}}, "expected": {"error": "NonCanonical"}, "tags": ["base64url", "strict", "trailing-bits", "unpadded"]}
{"id": "decode-err-068", "function": "decode", "input": {"args": {"text": "Zh==", "encoding": "base64url"}}, "expected": {"error": "NonCanonical"}, "tags": ["base64url", "strict", "trailing-bits", "padded"]}
{"id": "decode-err-069", "function": "decode", "input": {"args": {"text": "MZ======", "encoding": "base32"}}, "expected": {"error": "NonCanonical"}, "tags": ["base32", "strict", "trailing-bits"]}
{"id": "decode-err-070", "function": "decode", "input": {"args": {"text": "MZXR====", "encoding": "base32"}}, "expected": {"error": "NonCanonical"}, "tags": ["base32", "strict", "trailing-bits"]}
{"id": "decode-err-071", "function": "decode", "input": {"args": {"text": "MZXW6YR=", "encoding": "base32"}}, "expected": {"error": "NonCanonical"}, "tags": ["base32", "strict", "trailing-bits"]}
{"id": "decode-err-072", "function": "decode", "input": {"args": {"text": "MZXW6YTBOJ======", "encoding": "base32"}}, "expected": {"error": "NonCanonical"}, "tags": ["base32", "strict", "trailing-bits"]}
```
