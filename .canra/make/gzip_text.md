+++
name = "gzip"
version = "1"
title = "gzip Files: Members, Header Fields and Checks (RFC 1952)"
keywords = ["gzip", "gz", "tar-gz", "rfc1952", "deflate", "crc32", "compression", "decompression", "multi-member", "file-format"]

[api]
functions = ["read", "crc32", "round_trip"]
types = ["Member", "RoundTrip", "GzipError"]

[references]
items = [
  { label = "RFC 1952 (GZIP file format specification)", url = "https://www.rfc-editor.org/rfc/rfc1952.html" },
  { label = "RFC 1951 (DEFLATE compressed data format)", url = "https://www.rfc-editor.org/rfc/rfc1951.html" },
]

[test-vectors]
inline = true
+++

## Overview

This spec defines the gzip file format of RFC 1952 as pure functions of bytes:

- **read** -- reads a whole gzip file and returns its members, with their header fields and contents.
- **crc32** -- the checksum the format uses.
- **round_trip** -- writes data as a gzip file and reads it back. It pins what a writer must do, without fixing the bytes it writes.

Section numbers in this spec, such as "2.3.1", are those of RFC 1952. Sections of RFC 1951 are named as such.

**One reading only.** A gzip file is a row of members, one right after the other (2.2). `read` takes every byte of the input as part of a member, or it refuses the input.
It checks every check value that the file holds, the CRC of a header too, and it never returns a part of a file.

**Take only the parts you need.** `crc32` stands alone. `read` needs `crc32` and a DEFLATE decoder, the function `inflate` of the spec canra/deflate. `round_trip` needs `read` and a writer.

**Names are not used.** A member can carry a file name. `read` returns it as bytes, also a dangerous one such as `../x`, and writes nothing to disk. A program that makes a file must judge the name itself.

**Covered:** members and files of several members, every header field and flag, the header CRC, the trailer, and a limit on the size of the content.

**Out of scope:** the inside of a DEFLATE stream (canra/deflate, RFC 1951), the meaning of the subfields of the extra field, the zlib wrapper and preset dictionaries (RFC 1950), other compression methods (which `read` refuses), and reading a file piece by piece.

## Types

`Bytes` fields are written in test vectors as lower-case hex, two digits for each byte, in a field with `_hex` added to its name. An `Int` is not negative. `Int?` is an `Int` or `null`, and so with `Bytes?`. An absent value is `null`; a field is never left out.

### Member

```pseudocode
type Member = {
  text: Bool,        // flag FTEXT: the writer took the content for text
  mtime: Int,        // seconds since 1970-01-01 00:00:00 UTC; 0 means no time stamp
  xfl: Int,          // the extra flags byte, 0 to 255
  os: Int,           // the operating system byte, 0 to 255
  extra: Bytes?,     // the extra field without its length; null when flag FEXTRA is clear
  name: Bytes?,      // the file name without its ending zero; null when flag FNAME is clear
  comment: Bytes?,   // the comment without its ending zero; null when flag FCOMMENT is clear
  content: Bytes,    // the uncompressed data of this member
}
```

A field that is there and empty is not the same as an absent one: it is `""` in a test vector, not `null`.
In a test vector the result of `read` is `{"members": [...]}`, and a member has the fields `text`, `mtime`, `xfl`, `os`, `extra_hex`, `name_hex`, `comment_hex` and `content_hex`.

### RoundTrip

```pseudocode
type RoundTrip = {
  content: Bytes,   // what the written file holds
}
```

### GzipError

```pseudocode
type GzipError =
  | NotGzip             // one of the first two bytes is there and is not 1f, then 8b
  | UnsupportedMethod   // the compression method of a member is not 8
  | ReservedFlag        // a reserved bit of the flags byte is set
  | HeaderCrcMismatch   // the CRC in a header is not that of the header
  | BadDeflate          // the compressed data is not a valid DEFLATE stream
  | ContentTooLong      // the content of the members is longer than the limit
  | CrcMismatch         // a content does not have the CRC-32 of its trailer
  | SizeMismatch        // a content does not have the length of its trailer
  | TrailingData        // after a member follow bytes that do not begin another member
  | Truncated           // the input ends where more is needed
```

A library SHOULD say more than the variant: the number of the member and the place in the input. Test vectors compare the variant alone.

### The layout of a member

A member is a header of 10 bytes, up to four optional fields, the compressed data and a trailer of 8 bytes (2.3). All numbers are unsigned and little-endian (2.1).

| At | Size | Field |
|---|---|---|
| 0 | 1 | ID1, the byte 0x1f |
| 1 | 1 | ID2, the byte 0x8b |
| 2 | 1 | CM, the compression method: 8 is DEFLATE |
| 3 | 1 | FLG, the flags |
| 4 | 4 | MTIME, the modification time |
| 8 | 1 | XFL, the extra flags |
| 9 | 1 | OS, the operating system |

The optional fields follow in this order, each only when its flag is set:

| Flag | Size | Field |
|---|---|---|
| FEXTRA | 2 + XLEN | XLEN (2 bytes), then XLEN bytes, the extra field |
| FNAME | name + 1 | the file name, ended by a zero byte |
| FCOMMENT | comment + 1 | the comment, ended by a zero byte |
| FHCRC | 2 | CRC16, the low 16 bits of the CRC-32 of the header |

Then come the DEFLATE stream and the trailer: CRC32, the CRC-32 of the content (4 bytes), and ISIZE, the length of the content modulo 2^32 (4 bytes).

The bits of FLG (2.3.1), from the lowest:

| Bit | Value | Name | Meaning |
|---|---|---|---|
| 0 | 0x01 | FTEXT | the content is probably text |
| 1 | 0x02 | FHCRC | a CRC16 ends the header |
| 2 | 0x04 | FEXTRA | an extra field is there |
| 3 | 0x08 | FNAME | a file name is there |
| 4 | 0x10 | FCOMMENT | a comment is there |
| 5, 6, 7 | 0x20, 0x40, 0x80 | reserved | must be zero |

**The other fields** (2.3.1). MTIME is in seconds since 1970 UTC, and 0 means that there is no time stamp. With method 8, XFL 2 says that the writer compressed as much as it could, and XFL 4 that it compressed fast.
OS names the type of file system on which the content was compressed, for example 0 (FAT), 3 (Unix), 7 (Macintosh), 11 (NTFS) and 255 (unknown). `read` returns these numbers as they are, listed in the RFC or not.

**Text.** The name and the comment are ISO 8859-1 (Latin-1), one byte a character (2.3.1). Neither can hold a zero byte. The RFC asks that a line of the comment ends with a single line feed (10). `read` returns both as the bytes of the file.

**The extra field** is a list of subfields: two ID bytes SI1 and SI2, a length of 2 bytes, and that many bytes of data (2.3.1.1). `read` returns the field whole and does not judge it.

## Functions

### read

```pseudocode
read(data: Bytes, limit: Int?) -> [Member] | GzipError
```

**Parameters:**

| Name | Type | Required | Description |
|---|---|---|---|
| `data` | Bytes | yes | The whole file |
| `limit` | Int? | yes | The most bytes of content allowed, over all members together, 0 or more; `null` for no limit |

**Returns:** The members in the order of the file, at least one, or the first error in reading order. There is no partial result.

**Algorithm:** read one member after another. Each step below reads one item or more. An item is needed whole: if the input ends before the item does, the answer is `Truncated`, and the check of the item is not made.

1. **ID1**, one byte. If the input has ended: after a member, return the members; before the first member, `Truncated`. A byte other than 0x1f is `NotGzip` in the first member and `TrailingData` in a later one.
2. **ID2**, one byte. A byte other than 0x8b is `NotGzip` in the first member and `TrailingData` in a later one.
3. **CM**, one byte. A value other than 8 is `UnsupportedMethod`.
4. **FLG**, one byte. If bit 5, 6 or 7 is set: `ReservedFlag` (2.3.1.2).
5. **MTIME, XFL and OS**, 6 bytes, one item. Every value is accepted.
6. If FEXTRA is set: **XLEN**, 2 bytes, one item, then **XLEN bytes**.
7. If FNAME is set: the bytes up to and with the first zero byte. The name is what stands before the zero.
8. If FCOMMENT is set: the comment, in the same way.
9. If FHCRC is set: **CRC16**, 2 bytes, one item. It must be the low 16 bits of `crc32` of all bytes of this member before it, from ID1 on; otherwise `HeaderCrcMismatch`.
10. **The compressed data.** Decode it as `inflate` of canra/deflate does, from this place on. Its limit is `limit` less the length of the content of the members before, or `null` when `limit` is `null`.
    Its error `Truncated` stays `Truncated`, its error `ContentTooLong` stays `ContentTooLong`, and every other error of it is `BadDeflate`.
    The member goes on after the `used` bytes of the stream: after the byte that holds the last bit of the last block.
11. **The trailer**, 8 bytes, one item. First, CRC32 must be `crc32(content)`, else `CrcMismatch`. Then ISIZE must be the length of the content modulo 2^32, else `SizeMismatch`.
12. The next member, if there is one, begins with the next byte, at step 1.

**What step 10 needs from DEFLATE.** A stream ends itself, with a block that is marked as the last, so the data carries no length for it. Each member has a stream of its own: a distance cannot reach into the content of an earlier member.
The unused bits of the last byte of the stream are ignored. The limit is passed by the first byte or match that goes beyond it, as `inflate` says, and that error comes before a fault that stands later in the input.

### crc32

```pseudocode
crc32(data: Bytes) -> Int
```

**Parameters:**

| Name | Type | Required | Description |
|---|---|---|---|
| `data` | Bytes | yes | Any bytes, also none |

**Returns:** The CRC-32 of the format (2.3.1, and the sample code in section 8), from 0 to 0xFFFFFFFF.

**Parameters of the CRC:** polynomial 0x04C11DB7, processed reflected (the reflected form is 0xEDB88320); initial value 0xFFFFFFFF; input and output reflected; final XOR with 0xFFFFFFFF. The check value, the CRC of the nine ASCII bytes `123456789`, is 0xCBF43926.

**Algorithm:**

1. `c = 0xFFFFFFFF`.
2. For each byte `b`: `c = c XOR b`. Then do 8 times: if the lowest bit of `c` is 1, `c = (c >> 1) XOR 0xEDB88320`, else `c = c >> 1`.
3. Return `c XOR 0xFFFFFFFF`.

### round_trip

```pseudocode
round_trip(data: Bytes) -> RoundTrip
```

**Parameters:**

| Name | Type | Required | Description |
|---|---|---|---|
| `data` | Bytes | yes | The content to write, may be empty |

**Returns:** A library's writer makes a gzip file from `data`. `read` of that file, with `limit` equal to the length of `data`, returns a list of one member, and the result is the `content` of that member. It equals `data`.
A library offers the writer; `round_trip` is how the vectors test it, because two right writers can make different bytes.

**What the writer MUST hold to** (2.3.1.2). The vectors see only what `read` refuses or returns, not every rule:

1. It writes ID1 0x1f, ID2 0x8b and CM 8.
2. It leaves the reserved bits of FLG zero.
3. It sets each of FEXTRA, FNAME, FCOMMENT and FHCRC exactly when it writes the field of that flag. A CRC16 that it writes is right (2.3.1).
4. It writes the CRC-32 of the content and its length modulo 2^32 in the trailer.
5. It writes a DEFLATE stream that canra/deflate accepts: what a writer of such a stream must hold to is said there.
6. It writes one member and nothing after it.

It MAY leave the other fields of the header at their defaults: OS 255, and 0 for MTIME, XFL and every flag (2.3.1.2).

## Behavioral Contracts

### read()

**MUST:**

1. MUST return the first error in reading order, so that an input with several faults has one expected error.
2. MUST check the CRC-32 and the size of every member, also of an empty one.
3. MUST check the CRC16 of every header that has one.
4. MUST return every member by itself, in order, also an empty one.
5. MUST return `name`, `comment` and `extra` byte for byte, and MUST NOT decode, shorten or refuse one because of what it says.
6. MUST stop decoding when the content would become longer than the limit, and MUST NOT hold more output than the limit allows.
7. MUST NOT take ISIZE for the length of a content: it is not checked before the content is decoded (`read-err-size-over-limit`), and it is only the length modulo 2^32.
8. MUST return no members when it returns an error.

**SHOULD:**

1. A caller SHOULD give a limit for input it does not trust: a small file can hold very much content.
2. A library SHOULD bound what it allocates by the length of the input and the limit, not by a number in the input.

### crc32()

**MUST:**

1. MUST return 0 for no bytes.

### round_trip()

**MUST:**

1. MUST write a file that `read` accepts as one member, whose content is `data`.

## Edge Cases

- **No bytes** are not a gzip file of no members: they are `Truncated` (`read-err-empty-input`). Empty content is a member of its own, with a stream such as `03 00` (`read-content-empty`).
- **Empty and absent.** An extra field of length 0, an empty name and an empty comment are there, and are not `null` (`read-extra-empty`, `read-name-empty`, `read-comment-empty`, `read-empty-fields-header-crc`).
- **Empty members** count like others, wherever they stand (`read-members-first-empty`, `read-members-middle-empty`, `read-members-last-empty`, `read-members-both-empty`).
- **Content that is a gzip file** is content. It is not read again (`read-content-is-gzip`).
- **One byte 0x1f after a member** can be the start of a member, so it is `Truncated`; 0x1f and then a wrong byte is `TrailingData` (`read-err-cut-second-member-after-id1`, `read-err-trailing-wrong-second-byte`).
- **A later member** with a wrong method or a reserved flag has its first two bytes right, so it is not `TrailingData` (`read-err-second-member-method`, `read-err-second-member-reserved`).
- **A field is checked when it is read**, before the input after it: a wrong method or a reserved flag wins over an input that ends soon after (`read-err-method-before-end`, `read-err-reserved-before-end`).
- **A trailer of fewer than 8 bytes** is `Truncated`, also when its first four bytes are a wrong CRC-32 (`read-err-cut-after-wrong-crc`).
- **The limit** can be reached exactly, also before an empty member (`read-limit-members-exact`). One byte more in a later member is `ContentTooLong` (`read-err-limit-used-up`).
- **Sizes over 4 GiB.** ISIZE holds the length modulo 2^32, so a member of 2^32 + 5 bytes states 5. This is right, and `read` accepts it.
  No test vector shows it, because the vector would need more than 4 GiB of content.
- **A long extra field.** XLEN is an unsigned number up to 65,535. The sound vectors stop at 300, because a much longer field does not fit a line of this file; a file that states 65,535 and is cut short is `Truncated` (`read-err-cut-in-extra-longest`).

## Implementation Notes

- **Order of the work.** Header, data and trailer can be read in one pass. A program that hands out content while it decodes learns of a wrong trailer only afterwards; its caller then has to throw away what it got.
- **The limit and several members.** Keep the sum of the content lengths, and give the decoder what is left of the limit.
- **The CRC-32 in code** is normally computed with a table of 256 values or with processor instructions. Only the result counts. The CRC16 of a header is the same CRC, cut to its low 16 bits.
- **Where a member ends.** A DEFLATE decoder that reads ahead must give back what it did not use: the trailer starts at the byte after the last one that the stream used.
- **Zero padding.** Some programs that write blocks of a fixed size add zero bytes after a gzip file: libarchive 3.7.2 does when it writes a `.tar.gz` to a pipe.
  This spec refuses such a file. A caller that must read one removes the padding itself. It must not cut all zero bytes at the end, because a trailer usually ends in zeros.
  With `read` alone, it can cut them all and then give them back one at a time for as long as the answer is `Truncated`.
- **Why this differs from a ZIP archive.** The spec canra/zip accepts zero bytes after an archive. The ZIP format has an end record, and its text does not speak of bytes after it.
  RFC 1952 does speak, plainly: nothing stands before, between or after the members (2.2). And a gzip file has no end mark, so each byte after a member is the start of the next one.
- **Choices where the RFC is silent or readers differ.** The readers named here are Python 3.12 `gzip`, zlib 1.3, Java 21 `GZIPInputStream`, Go 1.27 `compress/gzip`, GNU gzip 1.12 and libdeflate 1.19.
  - No input is `Truncated`: a gzip file has at least one member here. Python returns empty content; zlib, Java, Go, gzip 1.12 and libdeflate refuse it. Vector: `read-err-empty-input`.
  - Zero bytes after a member are `TrailingData`, by 2.2. gzip 1.12 and Python accept them, Java ignores every byte that follows, and zlib, Go and libdeflate refuse them.
    Vectors: `read-err-trailing-zero`, `read-err-trailing-zeros-512`, `read-err-trailing-zero-before-member`.
  - Other bytes after a member are `TrailingData`. Java ignores them. gzip 1.12 keeps the content and warns for some, such as `garbage`, and refuses others, such as one line feed.
    Vectors: `read-err-trailing-newline`, `read-err-trailing-after-two-members`.
  - A reserved flag bit is an error, as 2.3.1.2 demands, because an unknown field could stand before the data. Python, Java and Go read on. Vectors: `read-err-reserved-bit-5`, `read-err-reserved-bit-6`, `read-err-reserved-bit-7`.
  - The CRC16 of a header is checked. The RFC lets a reader skip it, and Python and libdeflate do. Vectors: `read-err-header-crc-wrong`, `read-err-header-crc-fixed-part-only`, `read-err-header-crc-before-data`.
  - The CRC16 covers the header of its own member only, from ID1 on. Vectors: `read-members-header-crc`, `read-err-header-crc-over-earlier-member`.
  - A name and a comment have no length limit. Go refuses one of 512 bytes or more. Vectors: `read-name-511`, `read-name-512`, `read-comment-long`.
  - The trailer is one item, and the CRC-32 is judged before the size. zlib judges the CRC-32 before the size has arrived. Vectors: `read-err-cut-after-wrong-crc`, `read-err-crc-and-size-wrong`.
  - The limit counts the content of all members, because a caller cares about what it receives. Vectors: `read-err-limit-second-member`, `read-err-limit-used-up`.
  - A limit that is passed wins over a fault further on, and a fault that comes first wins over the limit, so that a reader can stop at once. Vectors: `read-err-limit-before-crc`, `read-err-limit-before-cut`, `read-err-crc-before-limit`.

## References

- [RFC 1952](https://www.rfc-editor.org/rfc/rfc1952.html): GZIP file format specification version 4.3.
- [RFC 1951](https://www.rfc-editor.org/rfc/rfc1951.html): DEFLATE compressed data format specification.

## Test Vectors

Bytes are lower-case hex. Every file was built byte by byte from a description of its members, and each expected answer comes from the same description.

### read

`data_hex` is the whole file. The result is the list of the members, in the field `members`.

{{vectors:read}}
### read errors

{{vectors:read-err}}
### crc32

{{vectors:crc32}}
### round_trip

`data_hex` is the content to write. The result is the content that `read` returns for the written file.

{{vectors:round-trip}}
