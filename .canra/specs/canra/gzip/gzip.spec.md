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

```test-vectors
{"id": "read-minimal", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": null, "comment_hex": null, "content_hex": "68656c6c6f"}]}}, "tags": ["header"]}
{"id": "read-content-empty", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ff03000000000000000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": null, "comment_hex": null, "content_hex": ""}]}}, "tags": ["header"]}
{"id": "read-text-flag", "function": "read", "input": {"args": {"data_hex": "1f8b08010000000000ff010700f8ff610d0a620a00ff83c639f707000000", "limit": null}}, "expected": {"result": {"members": [{"text": true, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": null, "comment_hex": null, "content_hex": "610d0a620a00ff"}]}}, "tags": ["header", "flags"]}
{"id": "read-mtime", "function": "read", "input": {"args": {"data_hex": "1f8b08000066ee5f00ffcb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 1609459200, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": null, "comment_hex": null, "content_hex": "68656c6c6f"}]}}, "tags": ["header", "mtime"]}
{"id": "read-mtime-high-bit", "function": "read", "input": {"args": {"data_hex": "1f8b08000000008000ffcb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 2147483648, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": null, "comment_hex": null, "content_hex": "68656c6c6f"}]}}, "tags": ["header", "mtime"]}
{"id": "read-mtime-max", "function": "read", "input": {"args": {"data_hex": "1f8b0800ffffffff00ffcb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 4294967295, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": null, "comment_hex": null, "content_hex": "68656c6c6f"}]}}, "tags": ["header", "mtime"]}
{"id": "read-xfl-slowest-unix", "function": "read", "input": {"args": {"data_hex": "1f8b0800000000000203cb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 0, "xfl": 2, "os": 3, "extra_hex": null, "name_hex": null, "comment_hex": null, "content_hex": "68656c6c6f"}]}}, "tags": ["header"]}
{"id": "read-xfl-fastest-fat", "function": "read", "input": {"args": {"data_hex": "1f8b0800000000000400cb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 0, "xfl": 4, "os": 0, "extra_hex": null, "name_hex": null, "comment_hex": null, "content_hex": "68656c6c6f"}]}}, "tags": ["header"]}
{"id": "read-xfl-os-unassigned", "function": "read", "input": {"args": {"data_hex": "1f8b080000000000ffc8cb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 0, "xfl": 255, "os": 200, "extra_hex": null, "name_hex": null, "comment_hex": null, "content_hex": "68656c6c6f"}]}}, "tags": ["header"]}
{"id": "read-extra", "function": "read", "input": {"args": {"data_hex": "1f8b08040000000000ff070041700300616263cb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": "41700300616263", "name_hex": null, "comment_hex": null, "content_hex": "68656c6c6f"}]}}, "tags": ["header", "extra"]}
{"id": "read-extra-empty", "function": "read", "input": {"args": {"data_hex": "1f8b08040000000000ff0000cb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": "", "name_hex": null, "comment_hex": null, "content_hex": "68656c6c6f"}]}}, "tags": ["header", "extra"]}
{"id": "read-extra-300", "function": "read", "input": {"args": {"data_hex": "1f8b08040000000000ff2c014c672801000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9fa0a1a2a3a4a5a6a7a8a9aaabacadaeafb0b1b2b3b4b5b6b7b8b9babbbcbdbebfc0c1c2c3c4c5c6c7c8c9cacbcccdcecfd0d1d2d3d4d5d6d7d8d9dadbdcdddedfe0e1e2e3e4e5e6e7e8e9eaebecedeeeff0f1f2f3f4f5f6f7f8f9fa000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2ccb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": "4c672801000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9fa0a1a2a3a4a5a6a7a8a9aaabacadaeafb0b1b2b3b4b5b6b7b8b9babbbcbdbebfc0c1c2c3c4c5c6c7c8c9cacbcccdcecfd0d1d2d3d4d5d6d7d8d9dadbdcdddedfe0e1e2e3e4e5e6e7e8e9eaebecedeeeff0f1f2f3f4f5f6f7f8f9fa000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c", "name_hex": null, "comment_hex": null, "content_hex": "68656c6c6f"}]}}, "tags": ["header", "extra"]}
{"id": "read-extra-broken-subfield", "function": "read", "input": {"args": {"data_hex": "1f8b08040000000000ff07004170c800616263cb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": "4170c800616263", "name_hex": null, "comment_hex": null, "content_hex": "68656c6c6f"}]}}, "tags": ["header", "extra"]}
{"id": "read-name", "function": "read", "input": {"args": {"data_hex": "1f8b08080000000000ff68656c6c6f2e74787400cb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": "68656c6c6f2e747874", "comment_hex": null, "content_hex": "68656c6c6f"}]}}, "tags": ["header", "name"]}
{"id": "read-name-empty", "function": "read", "input": {"args": {"data_hex": "1f8b08080000000000ff00cb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": "", "comment_hex": null, "content_hex": "68656c6c6f"}]}}, "tags": ["header", "name"]}
{"id": "read-name-latin1", "function": "read", "input": {"args": {"data_hex": "1f8b08080000000000ff636166e92080ff2e74787400cb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": "636166e92080ff2e747874", "comment_hex": null, "content_hex": "68656c6c6f"}]}}, "tags": ["header", "name", "latin-1"]}
{"id": "read-name-path", "function": "read", "input": {"args": {"data_hex": "1f8b08080000000000ff2e2e2f612f625c6300cb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": "2e2e2f612f625c63", "comment_hex": null, "content_hex": "68656c6c6f"}]}}, "tags": ["header", "name"]}
{"id": "read-name-511", "function": "read", "input": {"args": {"data_hex": "1f8b08080000000000ff6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e00cb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": "6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e", "comment_hex": null, "content_hex": "68656c6c6f"}]}}, "tags": ["header", "name", "long"]}
{"id": "read-name-512", "function": "read", "input": {"args": {"data_hex": "1f8b08080000000000ff6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e00cb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": "6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e", "comment_hex": null, "content_hex": "68656c6c6f"}]}}, "tags": ["header", "name", "long"]}
{"id": "read-comment", "function": "read", "input": {"args": {"data_hex": "1f8b08100000000000ff6120636f6d6d656e7400cb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": null, "comment_hex": "6120636f6d6d656e74", "content_hex": "68656c6c6f"}]}}, "tags": ["header", "comment"]}
{"id": "read-comment-empty", "function": "read", "input": {"args": {"data_hex": "1f8b08100000000000ff00cb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": null, "comment_hex": "", "content_hex": "68656c6c6f"}]}}, "tags": ["header", "comment"]}
{"id": "read-comment-latin1-lines", "function": "read", "input": {"args": {"data_hex": "1f8b08100000000000ff6c696e65206f6e650a7a77f66c6620b50d0a00cb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": null, "comment_hex": "6c696e65206f6e650a7a77f66c6620b50d0a", "content_hex": "68656c6c6f"}]}}, "tags": ["header", "comment", "latin-1"]}
{"id": "read-comment-long", "function": "read", "input": {"args": {"data_hex": "1f8b08100000000000ff6c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e672000cb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": null, "comment_hex": "6c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e67206c6f6e6720", "content_hex": "68656c6c6f"}]}}, "tags": ["header", "comment", "long"]}
{"id": "read-header-crc", "function": "read", "input": {"args": {"data_hex": "1f8b08020000000000ff90c9cb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": null, "comment_hex": null, "content_hex": "68656c6c6f"}]}}, "tags": ["header", "header-crc"]}
{"id": "read-all-flags", "function": "read", "input": {"args": {"data_hex": "1f8b081f0066ee5f0203070041700300616263612e7478740061626f75742061001e74cb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"result": {"members": [{"text": true, "mtime": 1609459200, "xfl": 2, "os": 3, "extra_hex": "41700300616263", "name_hex": "612e747874", "comment_hex": "61626f75742061", "content_hex": "68656c6c6f"}]}}, "tags": ["header", "flags", "header-crc"]}
{"id": "read-empty-fields-header-crc", "function": "read", "input": {"args": {"data_hex": "1f8b081e0000000000ff000000005635cb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": "", "name_hex": "", "comment_hex": "", "content_hex": "68656c6c6f"}]}}, "tags": ["header", "flags", "header-crc"]}
{"id": "read-stored", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ff010500faff68656c6c6f86a6103605000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": null, "comment_hex": null, "content_hex": "68656c6c6f"}]}}, "tags": ["deflate"]}
{"id": "read-flush", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffca48cdc9c907000000ffff030086a6103605000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": null, "comment_hex": null, "content_hex": "68656c6c6f"}]}}, "tags": ["deflate"]}
{"id": "read-dynamic", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ff1d8cb10d00300cc2f67e893cf000ffab109604c70ab2d2a0742aa6a00911c586d41096db3ce7f8c1b87507d044cfedb23fef03695bdf335b000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": null, "comment_hex": null, "content_hex": "6361676174747474636174617474617467636167616161617463746163747463676363746761746163676167746367677474617463747463676761746163746774617461677463636361636374676774676174636374617467630a"}]}}, "tags": ["deflate"]}
{"id": "read-padding-bits", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c907fc86a6103605000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": null, "comment_hex": null, "content_hex": "68656c6c6f"}]}}, "tags": ["deflate"]}
{"id": "read-content-is-gzip", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ff011900e6ff1f8b08000000000000ffcb48cdc9c9070086a6103605000000457231b519000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": null, "comment_hex": null, "content_hex": "1f8b08000000000000ffcb48cdc9c9070086a6103605000000"}]}}, "tags": ["deflate", "members"]}
{"id": "read-members-two", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c9070086a61036050000001f8b08000000000000ff4b4c4a4ec486b80093836b8a19000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": null, "comment_hex": null, "content_hex": "68656c6c6f"}, {"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": null, "comment_hex": null, "content_hex": "6162636162636162636162636162636162636162636162630a"}]}}, "tags": ["members"]}
{"id": "read-members-three-headers", "function": "read", "input": {"args": {"data_hex": "1f8b08080100000000036100cb48cdc9c9070086a61036050000001f8b08110000000000ff7365636f6e64004b4c4a4ec486b80093836b8a190000001f8b08040000000002ff0700417003006162631d8cb10d00300cc2f67e893cf000ffab109604c70ab2d2a0742aa6a00911c586d41096db3ce7f8c1b87507d044cfedb23fef03695bdf335b000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 1, "xfl": 0, "os": 3, "extra_hex": null, "name_hex": "61", "comment_hex": null, "content_hex": "68656c6c6f"}, {"text": true, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": null, "comment_hex": "7365636f6e64", "content_hex": "6162636162636162636162636162636162636162636162630a"}, {"text": false, "mtime": 0, "xfl": 2, "os": 255, "extra_hex": "41700300616263", "name_hex": null, "comment_hex": null, "content_hex": "6361676174747474636174617474617467636167616161617463746163747463676363746761746163676167746367677474617463747463676761746163746774617461677463636361636374676774676174636374617467630a"}]}}, "tags": ["members"]}
{"id": "read-members-header-crc", "function": "read", "input": {"args": {"data_hex": "1f8b080a0000000000ff610058a2cb48cdc9c9070086a61036050000001f8b080a0000000000ff62009bf1cb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": "61", "comment_hex": null, "content_hex": "68656c6c6f"}, {"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": "62", "comment_hex": null, "content_hex": "68656c6c6f"}]}}, "tags": ["members", "header-crc"]}
{"id": "read-members-first-empty", "function": "read", "input": {"args": {"data_hex": "1f8b08080000000000ff6500030000000000000000001f8b08000000000000ffcb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": "65", "comment_hex": null, "content_hex": ""}, {"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": null, "comment_hex": null, "content_hex": "68656c6c6f"}]}}, "tags": ["members"]}
{"id": "read-members-middle-empty", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c9070086a61036050000001f8b08000000000000ff030000000000000000001f8b08000000000000ff4b4c4a4ec486b80093836b8a19000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": null, "comment_hex": null, "content_hex": "68656c6c6f"}, {"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": null, "comment_hex": null, "content_hex": ""}, {"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": null, "comment_hex": null, "content_hex": "6162636162636162636162636162636162636162636162630a"}]}}, "tags": ["members"]}
{"id": "read-members-last-empty", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c9070086a61036050000001f8b08000000000000ff03000000000000000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": null, "comment_hex": null, "content_hex": "68656c6c6f"}, {"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": null, "comment_hex": null, "content_hex": ""}]}}, "tags": ["members"]}
{"id": "read-members-both-empty", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ff030000000000000000001f8b08000000000000ff03000000000000000000", "limit": null}}, "expected": {"result": {"members": [{"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": null, "comment_hex": null, "content_hex": ""}, {"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": null, "comment_hex": null, "content_hex": ""}]}}, "tags": ["members"]}
{"id": "read-limit-exact", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c9070086a6103605000000", "limit": 5}}, "expected": {"result": {"members": [{"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": null, "comment_hex": null, "content_hex": "68656c6c6f"}]}}, "tags": ["limit"]}
{"id": "read-limit-zero-empty", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ff03000000000000000000", "limit": 0}}, "expected": {"result": {"members": [{"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": null, "comment_hex": null, "content_hex": ""}]}}, "tags": ["limit"]}
{"id": "read-limit-members-exact", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c9070086a61036050000001f8b08000000000000ff4b4c4a4ec486b80093836b8a190000001f8b08000000000000ff03000000000000000000", "limit": 30}}, "expected": {"result": {"members": [{"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": null, "comment_hex": null, "content_hex": "68656c6c6f"}, {"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": null, "comment_hex": null, "content_hex": "6162636162636162636162636162636162636162636162630a"}, {"text": false, "mtime": 0, "xfl": 0, "os": 255, "extra_hex": null, "name_hex": null, "comment_hex": null, "content_hex": ""}]}}, "tags": ["limit", "members"]}
```
### read errors

```test-vectors
{"id": "read-err-not-gzip-first-byte", "function": "read", "input": {"args": {"data_hex": "789ccb48cdc9c90700062c0215", "limit": null}}, "expected": {"error": "NotGzip"}, "tags": ["error", "magic"]}
{"id": "read-err-not-gzip-second-byte", "function": "read", "input": {"args": {"data_hex": "1f9d08000000000000ffcb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"error": "NotGzip"}, "tags": ["error", "magic"]}
{"id": "read-err-not-gzip-zero", "function": "read", "input": {"args": {"data_hex": "00", "limit": null}}, "expected": {"error": "NotGzip"}, "tags": ["error", "magic"]}
{"id": "read-err-method-7", "function": "read", "input": {"args": {"data_hex": "1f8b07000000000000ffcb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"error": "UnsupportedMethod"}, "tags": ["error", "method"]}
{"id": "read-err-method-9", "function": "read", "input": {"args": {"data_hex": "1f8b09000000000000ffcb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"error": "UnsupportedMethod"}, "tags": ["error", "method"]}
{"id": "read-err-method-before-end", "function": "read", "input": {"args": {"data_hex": "1f8b00", "limit": null}}, "expected": {"error": "UnsupportedMethod"}, "tags": ["error", "method", "order"]}
{"id": "read-err-method-before-flags", "function": "read", "input": {"args": {"data_hex": "1f8b00e00000000000ffcb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"error": "UnsupportedMethod"}, "tags": ["error", "method", "order"]}
{"id": "read-err-reserved-bit-5", "function": "read", "input": {"args": {"data_hex": "1f8b08200000000000ffcb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"error": "ReservedFlag"}, "tags": ["error", "flags"]}
{"id": "read-err-reserved-bit-6", "function": "read", "input": {"args": {"data_hex": "1f8b08400000000000ffcb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"error": "ReservedFlag"}, "tags": ["error", "flags"]}
{"id": "read-err-reserved-bit-7", "function": "read", "input": {"args": {"data_hex": "1f8b08800000000000ffcb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"error": "ReservedFlag"}, "tags": ["error", "flags"]}
{"id": "read-err-reserved-before-end", "function": "read", "input": {"args": {"data_hex": "1f8b0820", "limit": null}}, "expected": {"error": "ReservedFlag"}, "tags": ["error", "flags", "order"]}
{"id": "read-err-header-crc-wrong", "function": "read", "input": {"args": {"data_hex": "1f8b081a0000000000ff612e7478740061626f75742061001422cb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"error": "HeaderCrcMismatch"}, "tags": ["error", "header-crc"]}
{"id": "read-err-header-crc-fixed-part-only", "function": "read", "input": {"args": {"data_hex": "1f8b081a0000000000ff612e7478740061626f7574206100391bcb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"error": "HeaderCrcMismatch"}, "tags": ["error", "header-crc"]}
{"id": "read-err-header-crc-over-earlier-member", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c9070086a61036050000001f8b080a0000000000ff62009db6cb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"error": "HeaderCrcMismatch"}, "tags": ["error", "header-crc", "members"]}
{"id": "read-err-header-crc-before-data", "function": "read", "input": {"args": {"data_hex": "1f8b08020000000000ff91c9070000000000000000", "limit": null}}, "expected": {"error": "HeaderCrcMismatch"}, "tags": ["error", "header-crc", "order"]}
{"id": "read-err-deflate-block-type", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ff070000000000000000", "limit": null}}, "expected": {"error": "BadDeflate"}, "tags": ["error", "deflate"]}
{"id": "read-err-deflate-stored-length", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ff010500fbff68656c6c6f0000000000000000", "limit": null}}, "expected": {"error": "BadDeflate"}, "tags": ["error", "deflate"]}
{"id": "read-err-deflate-code-table", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000fff500000000000000000000", "limit": null}}, "expected": {"error": "BadDeflate"}, "tags": ["error", "deflate"]}
{"id": "read-err-deflate-symbol", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ff1b03000000000000000000", "limit": null}}, "expected": {"error": "BadDeflate"}, "tags": ["error", "deflate"]}
{"id": "read-err-deflate-distance", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ff4b04420045e598ad04000000", "limit": null}}, "expected": {"error": "BadDeflate"}, "tags": ["error", "deflate"]}
{"id": "read-err-deflate-distance-into-earlier-member", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c9070086a61036050000001f8b08000000000000ff4b04420045e598ad04000000", "limit": null}}, "expected": {"error": "BadDeflate"}, "tags": ["error", "deflate", "members"]}
{"id": "read-err-crc-wrong", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c9070087a6103605000000", "limit": null}}, "expected": {"error": "CrcMismatch"}, "tags": ["error", "trailer"]}
{"id": "read-err-crc-and-size-wrong", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c9070086a610b606000000", "limit": null}}, "expected": {"error": "CrcMismatch"}, "tags": ["error", "trailer", "order"]}
{"id": "read-err-size-one-more", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c9070086a6103606000000", "limit": null}}, "expected": {"error": "SizeMismatch"}, "tags": ["error", "trailer"]}
{"id": "read-err-size-one-less", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c9070086a6103604000000", "limit": null}}, "expected": {"error": "SizeMismatch"}, "tags": ["error", "trailer"]}
{"id": "read-err-size-over-limit", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c9070086a610360f270000", "limit": 5}}, "expected": {"error": "SizeMismatch"}, "tags": ["error", "trailer", "limit", "order"]}
{"id": "read-err-crc-of-empty", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ff03000100000000000000", "limit": null}}, "expected": {"error": "CrcMismatch"}, "tags": ["error", "trailer"]}
{"id": "read-err-size-of-empty", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ff03000000000001000000", "limit": null}}, "expected": {"error": "SizeMismatch"}, "tags": ["error", "trailer"]}
{"id": "read-err-trailing-zero", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c9070086a610360500000000", "limit": null}}, "expected": {"error": "TrailingData"}, "tags": ["error", "trailing"]}
{"id": "read-err-trailing-zeros-512", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c9070086a61036050000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000", "limit": null}}, "expected": {"error": "TrailingData"}, "tags": ["error", "trailing"]}
{"id": "read-err-trailing-newline", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c9070086a61036050000000a", "limit": null}}, "expected": {"error": "TrailingData"}, "tags": ["error", "trailing"]}
{"id": "read-err-trailing-wrong-second-byte", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c9070086a61036050000001f00", "limit": null}}, "expected": {"error": "TrailingData"}, "tags": ["error", "trailing"]}
{"id": "read-err-trailing-zero-before-member", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c9070086a6103605000000001f8b08000000000000ffcb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"error": "TrailingData"}, "tags": ["error", "trailing", "members"]}
{"id": "read-err-trailing-after-two-members", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c9070086a61036050000001f8b08000000000000ffcb48cdc9c9070086a610360500000067617262616765", "limit": null}}, "expected": {"error": "TrailingData"}, "tags": ["error", "trailing", "members"]}
{"id": "read-err-second-member-method", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c9070086a61036050000001f8b07000000000000ffcb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"error": "UnsupportedMethod"}, "tags": ["error", "method", "members"]}
{"id": "read-err-second-member-reserved", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c9070086a61036050000001f8b08800000000000ffcb48cdc9c9070086a6103605000000", "limit": null}}, "expected": {"error": "ReservedFlag"}, "tags": ["error", "flags", "members"]}
{"id": "read-err-empty-input", "function": "read", "input": {"args": {"data_hex": "", "limit": null}}, "expected": {"error": "Truncated"}, "tags": ["error", "truncated"]}
{"id": "read-err-cut-after-id1", "function": "read", "input": {"args": {"data_hex": "1f", "limit": null}}, "expected": {"error": "Truncated"}, "tags": ["error", "truncated"]}
{"id": "read-err-cut-after-id2", "function": "read", "input": {"args": {"data_hex": "1f8b", "limit": null}}, "expected": {"error": "Truncated"}, "tags": ["error", "truncated"]}
{"id": "read-err-cut-after-method", "function": "read", "input": {"args": {"data_hex": "1f8b08", "limit": null}}, "expected": {"error": "Truncated"}, "tags": ["error", "truncated"]}
{"id": "read-err-cut-after-flags", "function": "read", "input": {"args": {"data_hex": "1f8b081e", "limit": null}}, "expected": {"error": "Truncated"}, "tags": ["error", "truncated"]}
{"id": "read-err-cut-in-fixed-fields", "function": "read", "input": {"args": {"data_hex": "1f8b081e0000000000", "limit": null}}, "expected": {"error": "Truncated"}, "tags": ["error", "truncated"]}
{"id": "read-err-cut-before-data", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ff", "limit": null}}, "expected": {"error": "Truncated"}, "tags": ["error", "truncated"]}
{"id": "read-err-cut-in-extra-length", "function": "read", "input": {"args": {"data_hex": "1f8b081e0000000000ff04", "limit": null}}, "expected": {"error": "Truncated"}, "tags": ["error", "truncated", "extra"]}
{"id": "read-err-cut-in-extra-longest", "function": "read", "input": {"args": {"data_hex": "1f8b08040000000000ffffff0000", "limit": null}}, "expected": {"error": "Truncated"}, "tags": ["error", "truncated", "extra", "edge"]}
{"id": "read-err-cut-in-extra", "function": "read", "input": {"args": {"data_hex": "1f8b081e0000000000ff0400417000", "limit": null}}, "expected": {"error": "Truncated"}, "tags": ["error", "truncated", "extra"]}
{"id": "read-err-cut-in-name", "function": "read", "input": {"args": {"data_hex": "1f8b081e0000000000ff040041700000612e747874", "limit": null}}, "expected": {"error": "Truncated"}, "tags": ["error", "truncated", "name"]}
{"id": "read-err-cut-in-comment", "function": "read", "input": {"args": {"data_hex": "1f8b081e0000000000ff040041700000612e7478740061626f75742061", "limit": null}}, "expected": {"error": "Truncated"}, "tags": ["error", "truncated", "comment"]}
{"id": "read-err-cut-in-header-crc", "function": "read", "input": {"args": {"data_hex": "1f8b081e0000000000ff040041700000612e7478740061626f75742061002c", "limit": null}}, "expected": {"error": "Truncated"}, "tags": ["error", "truncated", "header-crc"]}
{"id": "read-err-cut-in-codes", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cd", "limit": null}}, "expected": {"error": "Truncated"}, "tags": ["error", "truncated", "deflate"]}
{"id": "read-err-cut-in-stored-block", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ff010500faff6865", "limit": null}}, "expected": {"error": "Truncated"}, "tags": ["error", "truncated", "deflate"]}
{"id": "read-err-cut-before-trailer", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c90700", "limit": null}}, "expected": {"error": "Truncated"}, "tags": ["error", "truncated", "trailer"]}
{"id": "read-err-cut-in-crc", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c9070086a610", "limit": null}}, "expected": {"error": "Truncated"}, "tags": ["error", "truncated", "trailer"]}
{"id": "read-err-cut-in-size", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c9070086a61036050000", "limit": null}}, "expected": {"error": "Truncated"}, "tags": ["error", "truncated", "trailer"]}
{"id": "read-err-cut-after-wrong-crc", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c9070000000000", "limit": null}}, "expected": {"error": "Truncated"}, "tags": ["error", "truncated", "trailer", "order"]}
{"id": "read-err-cut-second-member-after-id1", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c9070086a61036050000001f", "limit": null}}, "expected": {"error": "Truncated"}, "tags": ["error", "truncated", "members", "trailing"]}
{"id": "read-err-cut-second-member-after-id2", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c9070086a61036050000001f8b", "limit": null}}, "expected": {"error": "Truncated"}, "tags": ["error", "truncated", "members", "trailing"]}
{"id": "read-err-cut-second-member-in-trailer", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c9070086a61036050000001f8b08000000000000ff4b4c4a4ec486b80093836b8a19", "limit": null}}, "expected": {"error": "Truncated"}, "tags": ["error", "truncated", "members"]}
{"id": "read-err-limit-one-less", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c9070086a6103605000000", "limit": 4}}, "expected": {"error": "ContentTooLong"}, "tags": ["error", "limit"]}
{"id": "read-err-limit-zero", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c9070086a6103605000000", "limit": 0}}, "expected": {"error": "ContentTooLong"}, "tags": ["error", "limit"]}
{"id": "read-err-limit-second-member", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c9070086a61036050000001f8b08000000000000ff4b4c4a4ec486b80093836b8a19000000", "limit": 29}}, "expected": {"error": "ContentTooLong"}, "tags": ["error", "limit", "members"]}
{"id": "read-err-limit-used-up", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c9070086a61036050000001f8b08000000000000ff4b04020045e598ad04000000", "limit": 5}}, "expected": {"error": "ContentTooLong"}, "tags": ["error", "limit", "members"]}
{"id": "read-err-limit-before-crc", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c907000000000005000000", "limit": 4}}, "expected": {"error": "ContentTooLong"}, "tags": ["error", "limit", "order"]}
{"id": "read-err-limit-before-cut", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c90700", "limit": 4}}, "expected": {"error": "ContentTooLong"}, "tags": ["error", "limit", "order"]}
{"id": "read-err-crc-before-limit", "function": "read", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c9070000000000050000001f8b08000000000000ffcb48cdc9c9070086a6103605000000", "limit": 7}}, "expected": {"error": "CrcMismatch"}, "tags": ["error", "limit", "order", "members"]}
```
### crc32

```test-vectors
{"id": "crc32-empty", "function": "crc32", "input": {"args": {"data_hex": ""}}, "expected": {"result": 0}, "tags": ["crc32"]}
{"id": "crc32-zero-byte", "function": "crc32", "input": {"args": {"data_hex": "00"}}, "expected": {"result": 3523407757}, "tags": ["crc32"]}
{"id": "crc32-letter", "function": "crc32", "input": {"args": {"data_hex": "61"}}, "expected": {"result": 3904355907}, "tags": ["crc32"]}
{"id": "crc32-check-value", "function": "crc32", "input": {"args": {"data_hex": "313233343536373839"}}, "expected": {"result": 3421780262}, "tags": ["crc32"]}
{"id": "crc32-zeros-4", "function": "crc32", "input": {"args": {"data_hex": "00000000"}}, "expected": {"result": 558161692}, "tags": ["crc32"]}
{"id": "crc32-ones-32", "function": "crc32", "input": {"args": {"data_hex": "ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff"}}, "expected": {"result": 4285311755}, "tags": ["crc32"]}
{"id": "crc32-all-bytes", "function": "crc32", "input": {"args": {"data_hex": "000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9fa0a1a2a3a4a5a6a7a8a9aaabacadaeafb0b1b2b3b4b5b6b7b8b9babbbcbdbebfc0c1c2c3c4c5c6c7c8c9cacbcccdcecfd0d1d2d3d4d5d6d7d8d9dadbdcdddedfe0e1e2e3e4e5e6e7e8e9eaebecedeeeff0f1f2f3f4f5f6f7f8f9fafbfcfdfeff"}}, "expected": {"result": 688229491}, "tags": ["crc32"]}
{"id": "crc32-sentence", "function": "crc32", "input": {"args": {"data_hex": "54686520717569636b2062726f776e20666f78206a756d7073206f76657220746865206c617a7920646f67"}}, "expected": {"result": 1095738169}, "tags": ["crc32"]}
```
### round_trip

`data_hex` is the content to write. The result is the content that `read` returns for the written file.

```test-vectors
{"id": "round-trip-empty", "function": "round_trip", "input": {"args": {"data_hex": ""}}, "expected": {"result": {"content_hex": ""}}, "tags": ["round-trip"]}
{"id": "round-trip-one-byte", "function": "round_trip", "input": {"args": {"data_hex": "00"}}, "expected": {"result": {"content_hex": "00"}}, "tags": ["round-trip"]}
{"id": "round-trip-hello", "function": "round_trip", "input": {"args": {"data_hex": "68656c6c6f"}}, "expected": {"result": {"content_hex": "68656c6c6f"}}, "tags": ["round-trip"]}
{"id": "round-trip-all-bytes", "function": "round_trip", "input": {"args": {"data_hex": "000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9fa0a1a2a3a4a5a6a7a8a9aaabacadaeafb0b1b2b3b4b5b6b7b8b9babbbcbdbebfc0c1c2c3c4c5c6c7c8c9cacbcccdcecfd0d1d2d3d4d5d6d7d8d9dadbdcdddedfe0e1e2e3e4e5e6e7e8e9eaebecedeeeff0f1f2f3f4f5f6f7f8f9fafbfcfdfeff"}}, "expected": {"result": {"content_hex": "000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9fa0a1a2a3a4a5a6a7a8a9aaabacadaeafb0b1b2b3b4b5b6b7b8b9babbbcbdbebfc0c1c2c3c4c5c6c7c8c9cacbcccdcecfd0d1d2d3d4d5d6d7d8d9dadbdcdddedfe0e1e2e3e4e5e6e7e8e9eaebecedeeeff0f1f2f3f4f5f6f7f8f9fafbfcfdfeff"}}, "tags": ["round-trip"]}
{"id": "round-trip-repeats", "function": "round_trip", "input": {"args": {"data_hex": "616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263"}}, "expected": {"result": {"content_hex": "616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263616263"}}, "tags": ["round-trip"]}
{"id": "round-trip-gzip-file", "function": "round_trip", "input": {"args": {"data_hex": "1f8b08000000000000ffcb48cdc9c9070086a6103605000000"}}, "expected": {"result": {"content_hex": "1f8b08000000000000ffcb48cdc9c9070086a6103605000000"}}, "tags": ["round-trip"]}
{"id": "round-trip-trailing-zeros", "function": "round_trip", "input": {"args": {"data_hex": "7461696c0000000000000000"}}, "expected": {"result": {"content_hex": "7461696c0000000000000000"}}, "tags": ["round-trip"]}
```
