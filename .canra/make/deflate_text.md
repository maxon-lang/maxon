+++
name = "deflate"
version = "1"
title = "DEFLATE Decompression (RFC 1951)"
keywords = ["deflate", "inflate", "rfc1951", "compression", "decompression", "huffman", "lz77", "zlib", "gzip", "zip", "png", "file-format"]

[api]
functions = ["inflate", "round_trip"]
types = ["Inflated", "RoundTrip", "InflateError"]

[references]
items = [
  { label = "RFC 1951 (DEFLATE Compressed Data Format Specification version 1.3)", url = "https://www.rfc-editor.org/rfc/rfc1951.html" },
]

[test-vectors]
inline = true
+++

## Overview

This spec defines the reading of DEFLATE streams (RFC 1951) as pure functions of bytes:

- **inflate** -- decodes the one stream that begins the data, up to a limit on the size of the content, and says how many bytes the stream takes up.
- **round_trip** -- writes a stream and reads it back. It pins what a compressor must do, without fixing the bytes it writes.

Section numbers in this spec, such as "3.2.7", are those of RFC 1951.

**The stream ends itself.** Its last block is marked, and `inflate` looks at nothing behind it. A caller for whom the data must be exactly one stream compares `used` with `length(data)` and refuses what is left over.

**The limit.** A small stream can hold a very large content: more than a thousand bytes for each of its own. `limit` bounds the content, and nothing is decoded after it is passed.

**One reading only.** RFC 1951 leaves open what a reader does with code tables that are incomplete, with symbols that no stream may hold and with other faults, and readers differ. This spec gives every input one answer. Its choices are listed under Implementation Notes.

**Take only the parts you need.** `inflate` stands alone. `round_trip` needs `inflate` and a compressor; the smallest one writes stored blocks only.

**Out of scope:** the zlib wrapper (RFC 1950) and the gzip wrapper (RFC 1952), preset dictionaries, Deflate64, reading a stream piece by piece, and how a compressor searches for matches.

## Types

`Bytes` values are written in test vectors as lower-case hex, two digits for each byte, in a field with `_hex` added to its name.
Where a `Bytes` argument is too long for one line, the field `data_runs` stands in place of `data_hex`: it is a list of `[hex, times]` pairs, and the bytes are each `hex` repeated `times` times, joined in the order of the list.
An `Int` is not negative. `Int?` is an `Int` or `null`.

### Inflated and RoundTrip

```pseudocode
type Inflated = {
  content: Bytes,   // what the stream holds
  used: Int,        // the number of bytes of data that the stream takes up
}

type RoundTrip = {
  content: Bytes,   // what the written stream holds
}
```

### InflateError

```pseudocode
type InflateError =
  | Truncated              // the data ends before the stream does
  | InvalidBlockType       // a block of type 3
  | StoredLengthMismatch   // the two lengths of a stored block do not agree
  | InvalidCodeTable       // the header of a dynamic block does not give usable codes
  | InvalidSymbol          // a code that no symbol has, or a symbol that no stream may hold
  | InvalidDistance        // a distance that reaches back before the start of the content
  | ContentTooLong         // the content is longer than the limit
```

A library SHOULD say more than the variant, for example the position in the data. Test vectors compare the variant alone.

### Bits (3.1.1)

The bytes are read in order, and each byte from its least significant bit (bit 0) to its most significant bit (bit 7).

- A **number** of `n` bits is read least significant bit first.
- A **Huffman code** is read most significant bit first: the first bit read is the first bit of the code.

### Blocks (3.2.3)

A stream is a sequence of blocks. A block begins with 3 bits, wherever the block before it ended:

| Field | Bits | Meaning |
|---|---|---|
| BFINAL | 1 | 1 for the last block of the stream |
| BTYPE | 2 | 0 stored, 1 fixed codes, 2 dynamic codes, 3 reserved |

The content of the stream is the content of its blocks, one after the other.

### Stored blocks (3.2.4)

The unread bits of the current byte are skipped; when the block header ends on a byte boundary, there are none and nothing is skipped. Then follow: LEN (2 bytes, least significant first), NLEN (2 bytes, the ones' complement of LEN) and LEN bytes of content.

### Compressed blocks (3.2.5)

A block of type 1 or 2 is a sequence of symbols of the **literal/length** alphabet, coded with that block's literal/length code:

- **0 to 255** is one byte of content.
- **256** ends the block.
- **257 to 285** is a match. After its code follow the extra bits of the length (a number), then a code of the **distance** alphabet, then the extra bits of the distance (a number).

The length or distance is the base of the symbol plus the extra bits. With `s` a literal/length symbol and `d` a distance symbol, the bases and the numbers of extra bits are:

```pseudocode
// for s = 257 .. 285
length_base    = [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258]
length_extra   = [0, 0, 0, 0, 0, 0, 0,  0,  1,  1,  1,  1,  2,  2,  2,  2,  3,  3,  3,  3,  4,  4,  4,   4,   5,   5,   5,   5,   0]

// for d = 0 .. 29
distance_base  = [1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577]
distance_extra = [0, 0, 0, 0, 1, 1, 2,  2,  3,  3,  4,  4,  5,  5,   6,   6,   7,   7,   8,   8,    9,    9,   10,   10,   11,   11,   12,    12,    13,    13]
```

So a length is 3 to 258 and a distance 1 to 32,768. Symbol 284 with its extra bits all ones is a length of 258, as symbol 285 is.

A match of length `L` and distance `D` appends `L` bytes, one at a time, each a copy of the byte `D` places before the end of the content at that moment. `D` may be smaller than `L`: the bytes that the match has just written are then copied again.
`D` may reach into any earlier block, but not before the first byte of the content.

### Codes from lengths (3.2.2)

A code is given by the **code length** of each symbol of its alphabet; the length 0 means that the symbol has no code. The codes follow from the lengths: shorter codes come first, and codes of one length are consecutive numbers in the order of their symbols.

```pseudocode
code = 0
for n = 1 .. 15:
    code = code * 2
    for each symbol s with length n, in increasing order:
        give s the code `code`, written with n bits
        code = code + 1
```

Let `S` be the sum of `2^-n` over all symbols with a length `n` other than 0. The code is

- **complete** when `S = 1`: every sequence of bits begins with exactly one code;
- **over-full** when `S > 1`: there are no such codes;
- **incomplete** when `S < 1`: some sequences of bits begin with no code;
- **empty** when no symbol has a length.

A **single code of one bit** is an incomplete code in which exactly one symbol has a length, and that length is 1. Its code is the bit 0, and no code begins with the bit 1.

### Fixed codes (3.2.6)

A block of type 1 uses these code lengths. Each of the two codes is complete.

| Alphabet | Symbols | Length |
|---|---|---|
| literal/length | 0 to 143 | 8 |
| literal/length | 144 to 255 | 9 |
| literal/length | 256 to 279 | 7 |
| literal/length | 280 to 287 | 8 |
| distance | 0 to 31 | 5 |

The literal/length symbols 286 and 287 and the distance symbols 30 and 31 take part in the codes, but no stream may hold them.

### Dynamic codes (3.2.7)

A block of type 2 states its codes before its symbols:

1. HLIT (5 bits), HDIST (5 bits) and HCLEN (4 bits), all numbers. There are `HLIT + 257` literal/length code lengths, `HDIST + 1` distance code lengths and `HCLEN + 4` entries of the next step.
2. For each of the entries 3 bits, a number: the code length of a symbol of the **code-length alphabet** (0 to 18). The entries belong to the symbols 16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15, in this order. A symbol without an entry has the length 0.
3. The code lengths of the two other alphabets, coded with the code of step 2. They form one sequence: first the literal/length lengths, then the distance lengths.

| Symbol | Then | Meaning |
|---|---|---|
| 0 to 15 | nothing | one code length of that value |
| 16 | 2 bits, `x` | the previous code length `3 + x` times (3 to 6) |
| 17 | 3 bits, `x` | the length 0, `3 + x` times (3 to 10) |
| 18 | 7 bits, `x` | the length 0, `11 + x` times (11 to 138) |

A repeat may begin among the literal/length lengths and end among the distance lengths.

## Functions

### inflate

```pseudocode
inflate(data: Bytes, limit: Int?) -> Inflated | InflateError
```

**Parameters:**

| Name | Type | Required | Description |
|---|---|---|---|
| `data` | Bytes | yes | A stream, perhaps with other bytes behind it |
| `limit` | Int? | yes | The longest content allowed; null for no limit |

**Returns:** The content and `used`, or the first error that reading meets. There is no partial result.

The stream is read from front to back in **items**, named below. When the data ends before all bits of an item are there, the answer is `Truncated`. The checks of an item are made only once it is whole.
A Huffman code is one item. It is `InvalidSymbol` as soon as the bits read can be the start of no code; until then, data that ends inside it is `Truncated`.

For each block:

1. **The block header**, 3 bits. BTYPE 3: `InvalidBlockType`.

For a **stored block**:

2. Skip to the next byte boundary. When the block header ends on one, nothing is skipped. The skipped bits may have any value.
3. **LEN and NLEN**, 4 bytes, one item. If NLEN is not `65535 - LEN`: `StoredLengthMismatch`.
4. **Each content byte** is an item. If the byte is there and the content would become longer than `limit`: `ContentTooLong`.

For a **dynamic block**, first the codes:

5. **HLIT, HDIST and HCLEN**, 14 bits, one item. More than 286 literal/length lengths or more than 30 distance lengths: `InvalidCodeTable`.
6. **The `HCLEN + 4` entries** of the code-length code, one item. That code must be complete. Over-full, incomplete, empty, or a single code of one bit: `InvalidCodeTable`.
7. **Each code-length symbol together with its extra bits** is an item. Symbol 16 with no code length before it, or a repeat that goes past `HLIT + HDIST + 258` lengths in total: `InvalidCodeTable`.
8. After the last length, all of the following must hold, else `InvalidCodeTable`:
   - symbol 256 has a code;
   - the literal/length code is complete, or is a single code of one bit (its symbol is then 256);
   - the distance code is complete, or is a single code of one bit (for any symbol), or is empty.

Then, for a **fixed or dynamic block**, until symbol 256:

9. **A literal/length code.** A pattern that no code has, or symbol 286 or 287: `InvalidSymbol`. A byte that would make the content longer than `limit`: `ContentTooLong`. Symbol 256 ends the block.
10. For a symbol from 257 on, **the extra bits of the length**, one item.
11. **A distance code.** If the distance code is empty: `InvalidSymbol`, without reading a bit. A pattern that no code has, or symbol 30 or 31: `InvalidSymbol`.
12. **The extra bits of the distance**, one item (of no bits for the symbols 0 to 3). Then, in this order:
    - a distance greater than the length of the content so far: `InvalidDistance`;
    - the content with the whole match longer than `limit`: `ContentTooLong`.

**The end.** After a block with BFINAL 0 the next block follows. After the block with BFINAL 1, `used` is the number of bytes up to and including the one that holds the last bit read.
The other bits of that byte may have any value, and bytes after it are no error.

### round_trip

```pseudocode
round_trip(data: Bytes) -> RoundTrip
```

**Parameters:**

| Name | Type | Required | Description |
|---|---|---|---|
| `data` | Bytes | yes | The content to write |

**Returns:** A compressor writes a stream for `data`. `inflate` reads it with `limit = length(data)`. The result holds the content that `inflate` returns, which MUST be `data`. The `used` that `inflate` returns MUST be the length of the whole stream; the result does not show it, so whoever runs the vectors checks it and counts another value as a failure. There are no errors.
The vectors cannot see every rule below: a stream that breaks one, and that `inflate` still reads, passes them.

Which stream the compressor writes is its own choice. The stream MUST hold to all of these:

1. It is one or more blocks, the last one and no other with BFINAL 1, and no byte after the last block's last byte (3.2.3).
2. No block has BTYPE 3 (3.2.3).
3. A stored block has at most 65,535 bytes, and NLEN is the complement of LEN (3.2.4). Longer data takes several blocks.
4. A match has a length of 3 to 258 and a distance of 1 to 32,768 that does not reach before the start of the content (3.2.3, 3.2.5). A length of 258 is written as symbol 285.
5. The symbols 286 and 287 and the distance symbols 30 and 31 do not occur (3.2.6).
6. A dynamic block has at most 286 literal/length lengths and 30 distance lengths (3.2.5, 3.2.7).
7. The codes are those of 3.2.2. No code of the two alphabets of symbols is longer than 15 bits, and no code of the code-length alphabet longer than 7 bits (3.2.7).
8. The code-length code is complete. The literal/length code has a code for 256 and is complete, or is a single code of one bit for 256. The distance code is complete, or a single code of one bit, or empty in a block without matches (3.2.7). For the code-length code this is stricter than the RFC, which says nothing of incomplete ones; see Implementation Notes.
9. Symbol 16 is not the first code-length symbol, and no repeat goes past the last length (3.2.7).

## Behavioral Contracts

### inflate()

**MUST:**

1. MUST return the first error in reading order, so that an input with several faults has one expected answer.
2. MUST NOT produce more than `limit` bytes of content, and MUST stop reading at the first byte or match that passes the limit, whatever follows.
3. MUST NOT read a bit past the end of `data` as if it were 0.
4. MUST count in `used` only the bytes of the stream, also when its decoder has taken in more.
5. MUST NOT return content together with an error.
6. MUST accept a stored block, a fixed block and a dynamic block of any length, in any order (3.3).

**SHOULD:**

1. A caller SHOULD give a limit for data from an untrusted source.
2. A caller that expects nothing behind the stream SHOULD refuse data for which `used < length(data)`.

### round_trip()

**MUST:**

1. MUST write a stream that holds to every rule of the list above, also for empty data and for data that does not compress.

## Edge Cases

- **No data** is `Truncated` (`inflate-err-no-bytes`). The shortest stream for empty content is 2 bytes, `03 00` (`inflate-fixed-empty`).
- **Empty blocks** may stand anywhere: stored (`inflate-flush`, which is how a compressor flushes its output), fixed (`inflate-empty-block-first`) or dynamic with the code for 256 alone (`inflate-dynamic-only-end-not-final`).
- **A stored block whose header ends exactly on a byte boundary** has no bits to skip: LEN is in the next byte (`inflate-stored-header-ends-byte`).
- **Bits that carry nothing** may have any value: before LEN (`inflate-stored-padding-ones`) and behind the last block in its byte (`inflate-last-bits-ones`).
- **Bytes behind the stream** are no part of it, also when they are a stream themselves (`inflate-bytes-after`, `inflate-second-stream-after`).
- **A match may overlap its own output**: distance 1 repeats one byte (`inflate-overlap-1`, `inflate-overlap-2`, `inflate-overlap-3`, `inflate-overlap-by-one`). A distance equal to the length copies each byte once (`inflate-distance-equals-length`).
- **A match may cross blocks**, also into a stored block (`inflate-distance-previous-block`, `inflate-distance-into-stored`, `inflate-distance-across-stored`, `inflate-mixed-blocks`).
- **The farthest distances.** A distance equal to the length of the content is right (`inflate-distance-at-start`, `inflate-distance-32768-at-start`), one more is not (`inflate-err-distance-past-start`, `inflate-err-distance-32768-past-start`).
- **The empty distance code** serves a block of literals only (`inflate-dynamic-no-distance-code`, `inflate-dynamic-no-distance-codes-30`). A match in such a block is an error at once after the extra bits of its length, also when the data ends there (`inflate-err-match-without-distance-code-at-end`).
- **Four entries for the code-length code can give no usable block** (HCLEN = 0). They are for the symbols 16, 17, 18 and 0, with which no code length can be other than 0, so symbol 256 has no code (`inflate-err-4-code-length-lengths`). Five entries suffice (`inflate-dynamic-5-code-length-lengths`).
- **A repeat across the two alphabets** is right (`inflate-dynamic-repeat-into-distances`, `inflate-dynamic-zeros-into-distances`), also as symbol 16 at the first distance length, which repeats the last literal/length length (`inflate-dynamic-repeat-first-distance`).
- **The limit and the end of the data.** A content of exactly `limit` bytes is right, also with more empty blocks behind it (`inflate-limit-exact-then-empty`).
  When the next content byte of a stored block is missing, or a match is cut short, the answer is `Truncated`, not `ContentTooLong` (`inflate-err-cut-at-limit-stored`, `inflate-err-cut-at-limit-match`).
- **The limit and a later fault.** Once the limit is passed, what follows does not matter (`inflate-err-limit-before-block-type`, `inflate-err-limit-before-cut`). A fault that comes first wins (`inflate-err-stored-length-before-limit`, `inflate-err-symbol-before-limit`).
- **A distance that is too far and a match that is too long** at once are `InvalidDistance` (`inflate-err-distance-past-start-and-limit`).
- **A fault in an item that is cut short is not seen.** The answer is `Truncated` also when the bits that are there already show the fault (`inflate-err-cut-counts-too-many`, `inflate-err-cut-lengths-code-bad`, `inflate-err-cut-repeat-nothing-before`, `inflate-err-cut-distance-extra-too-far`).
  The codes of a dynamic block are checked only after the last length (`inflate-err-cut-distance-lengths-no-end-code`), and the missing distance code only after the extra bits of the length (`inflate-err-cut-length-extra-no-distance-code`).

## Implementation Notes

- **Decoding a code.** It is enough to keep, for each length, the number of codes, and the symbols sorted by length and then by number. Read one bit at a time and compare the number read with the first code of its length (3.2.2). Faster decoders use a table of the next 9 or so bits, with further tables for longer codes.
- **Reading ahead.** A table decoder looks at more bits than a code may have. It must accept a code only when all its bits are in the data, and `used` is the number of bits used, divided by 8 and rounded up, not the number of bytes fetched.
- **Completeness in integers.** Count `2^(15 - n)` for every symbol with a length `n`: a complete code gives exactly 32,768.
- **Order of checks.** All faults of the code tables have one name, so the order of the checks inside step 8 cannot be seen.
- **The window.** A reader that hands out its content piece by piece keeps the last 32,768 bytes for matches.
- **The limit and allocation.** Do not allocate `limit` bytes in advance when the limit is large; grow the output as content arrives.
- **Choices where RFC 1951 is silent, or where readers differ.** The behaviour of zlib 1.3, Go 1.27 `compress/flate`, libdeflate 1.19 and fflate 0.8.4 was measured with these vectors.
  - An incomplete code is `InvalidCodeTable`, except the single code of one bit for the two alphabets of symbols. RFC 1951 describes a single code of one bit for the distance alphabet (3.2.7); a literal/length code for 256 alone is the same case, and all four readers accept it.
    fflate accepts the incomplete codes of these vectors, and does not refuse every over-full one. Vectors: `inflate-err-literal-code-incomplete`, `inflate-err-literal-code-incomplete-15`, `inflate-err-distance-code-incomplete`, `inflate-err-distance-code-single-2-bits`, `inflate-err-end-code-alone-2-bits`, `inflate-err-lengths-code-incomplete`, `inflate-err-literal-code-over-full`, `inflate-err-lengths-code-over-full`.
  - The code-length code must be complete: a block with a single code-length symbol cannot be sound, because all its code lengths are equal or 0. zlib refuses it at once; Go and fflate read on, and report a cut stream when the data ends there. Vectors: `inflate-err-lengths-code-single`, `inflate-err-lengths-code-single-then-end`.
  - An empty code-length code is refused at once. zlib reads on, taking every length as 0. Vector: `inflate-err-lengths-code-empty`.
  - The bit that a single code of one bit leaves unused is `InvalidSymbol`. libdeflate reads it as the symbol of the code. Vectors: `inflate-err-end-code-other-bit`, `inflate-err-distance-code-other-bit`.
  - The distance code may be empty, with any number of distance lengths, all 0. 3.2.7 speaks of one length of 0; all four readers accept more. Vectors: `inflate-dynamic-no-distance-code`, `inflate-dynamic-no-distance-codes-30`.
  - A literal/length code without 256 is `InvalidCodeTable`: its block could not end. Go and fflate read the block until the data ends. Vectors: `inflate-err-no-end-code`, `inflate-err-one-literal-and-no-end`.
  - More than 30 distance lengths are `InvalidCodeTable`. This is stricter than the RFC: 3.2.7 gives the count the range 1 to 32, and 3.3 wants a reader to accept every value of that section.
    But the symbols 30 and 31 may not occur (3.2.6), so no compressor needs such a header, and zlib and Go refuse it, so a stream that has one is not portable. libdeflate and fflate accept it.
    More than 286 literal/length lengths are outside the range that 3.2.7 gives. zlib and Go refuse them; libdeflate and fflate accept them.
    Vectors: `inflate-err-31-distance-codes`, `inflate-err-32-distance-codes`, `inflate-err-287-literal-codes`, `inflate-err-288-literal-codes`.
  - The symbols 286, 287, 30 and 31 of the fixed codes are `InvalidSymbol`. libdeflate and fflate read 286 and 287 as lengths, and fflate reads 31 as a distance. Vectors: `inflate-err-literal-286`, `inflate-err-literal-287`, `inflate-err-distance-30`, `inflate-err-distance-31`.
  - Symbol 284 with extra bits 31 is accepted as 258, although the table of 3.2.5 ends the range of 284 at 257: all four readers accept it. Vector: `inflate-length-284-extra-31`.
  - The bits of the last byte behind the last block are not looked at; none of the four readers looks at them. Vector: `inflate-last-bits-ones`.
  - Bytes behind the stream are no error, because wrappers such as gzip and ZIP put their own data there or know where the stream ends; `used` lets the caller decide. Vectors: `inflate-bytes-after`, `inflate-bytes-after-stored`.
  - A NLEN that is not the complement of LEN is `StoredLengthMismatch`. 3.2.4 defines NLEN and names no consequence; fflate does not look at it. Vectors: `inflate-err-stored-nlen`, `inflate-err-stored-nlen-high-bit`, `inflate-err-stored-nlen-equals-len`.
  - No data is `Truncated`: a stream has at least one block. fflate returns empty content. Vector: `inflate-err-no-bytes`.
  - The limit is compared when content would be written: byte by byte in a stored block, and for a match as a whole, after its distance is checked. So the answer does not depend on a stated length that the data does not bear out.
    libdeflate compares the whole length before it looks at the bytes of the block or at the distance. Vectors: `inflate-err-cut-at-limit-stored`, `inflate-err-cut-at-limit-match`, `inflate-err-distance-past-start-and-limit`.
  - Symbol 16 with no code length before it is judged together with its extra bits, so a stream cut between the two is `Truncated`. Go refuses it before it reads them. Vectors: `inflate-err-repeat-nothing-before`, `inflate-err-cut-repeat-nothing-before`.
  - A passed limit ends the reading, so it wins over every later fault. zlib, asked for one byte more than the limit, can still meet a bad header of the next block; fflate has no limit that stops it. Vectors: `inflate-err-limit-before-block-type`, `inflate-err-limit-before-distance`, `inflate-err-limit-before-cut`.

## References

- [RFC 1951](https://www.rfc-editor.org/rfc/rfc1951.html): DEFLATE Compressed Data Format Specification version 1.3. Sections 3.1.1 (bits), 3.2.2 (codes), 3.2.3 to 3.2.7 (blocks) and 3.3 (compliance).

## Test Vectors

Bytes are lower-case hex. Every stream was built bit by bit from a list of its blocks and symbols, and each expected answer comes from the same list.

### Long outputs

A content of more than 4,000 bytes, or one that would not fit on a line, is not written out. The vector then expects an assertion, to keep this file small:

```pseudocode
length(result.content) == N and hex(sha256(result.content)) == '<64 hex digits>' and result.used == U
```

`length` is in bytes, `sha256` is SHA-256 of the whole content (the `sha-2` spec), and `hex` is lowercase hex. The last term is there for `inflate` only: `round_trip` has no `used`.

### inflate

`data_hex`, or `data_runs`, is the data; `limit` is the limit. The result has the fields of `Inflated`.

{{vectors:inflate}}
### inflate errors

{{vectors:inflate-err}}
### round_trip

`data_hex`, or `data_runs`, is the content to write. The result has the field of `RoundTrip`.

{{vectors:round-trip}}
