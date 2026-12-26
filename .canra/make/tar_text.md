+++
name = "tar"
version = "1"
title = "tar Archives: Reading and Writing (ustar, pax and GNU long names)"
keywords = ["tar", "ustar", "pax", "gnu-tar", "archive", "posix", "checksum", "base-256", "path-traversal"]

[api]
functions = ["read", "parse_number", "checksum", "pax_record", "round_trip", "check_names"]
types = ["TarArchive", "TarEntry", "NewEntry", "TarError", "NumberError", "Checksums", "RecordError", "EntryError", "NameEntry", "NameFlag"]

[references]
items = [
  { label = "POSIX.1-2017, pax utility (ustar and pax interchange formats)", url = "https://pubs.opengroup.org/onlinepubs/9699919799/utilities/pax.html" },
  { label = "GNU tar manual, Basic Tar Format", url = "https://www.gnu.org/software/tar/manual/html_node/Standard.html" },
  { label = "GNU tar manual, GNU Extensions to the Archive Format", url = "https://www.gnu.org/software/tar/manual/html_node/Extensions.html" },
  { label = "libarchive, tar(5)", url = "https://github.com/libarchive/libarchive/blob/master/libarchive/tar.5" },
]

[test-vectors]
inline = true
+++

## Overview

A tar archive is a sequence of 512-byte blocks. Each file has one header block, followed by the blocks of its content. This spec defines how to read and write such archives, as six pure functions of bytes:

- **read** -- reads a whole archive and returns its entries in order, or the first error.
- **parse_number** -- reads one number field of a header, octal or base-256.
- **checksum** -- computes the two checksums of a header block.
- **pax_record** -- writes one record of a PAX extended header.
- **round_trip** -- writes entries as an archive and reads it back. It pins what a writer must preserve and what it must refuse.
- **check_names** -- reports, for each entry, which properties make its name or link target unsafe to extract.

**Formats.** `read` reads the ustar and pax interchange formats of POSIX.1-2017, the older format without a magic value, and the GNU format with its base-256 numbers and its long names (types `L` and `K`). A GNU volume label (type `V`) is not an entry: `read` skips it.

**Parts.** `parse_number`, `checksum`, `pax_record` and `check_names` stand alone. `read` uses `parse_number` and `checksum`. `round_trip` uses `read`; a writer also needs `pax_record`.

**Names are bytes.** tar does not state an encoding for names in a header. `read` returns names, link targets and owner names as the bytes the archive holds, and never changes them. It returns unsafe names too, such as `../x`: a program that extracts to disk needs `check_names` or a check of its own.

**Out of scope:** sparse files, continued volumes and the incremental types of GNU tar, which `read` refuses by name as `Unsupported`; the extended headers, access control lists and extended attributes of Solaris (types `X`, `A`, `E`), refused likewise; compression around the archive; cpio; the PAX records for extended attributes, access control lists, and access and change times, which `read` ignores; extracting to a file system.

## Types

### JSON forms

- `Bytes` is a string of lower-case hex digits, two for each byte, and the field that holds it has the suffix `_hex`. So the field `name` of a type is `name_hex` in a vector, and the argument `archive` is `archive_hex`. No bytes is the empty string `""`.
- `Int` is a JSON integer. It can need the whole signed 64-bit range, so the JSON parser must not round it to a floating-point number. An argument of `round_trip` may lie outside that range, to be refused.
- `Bytes?` and `Int?` are optional. A value that is absent is `null`. Every field of an object is always present, except in NameEntry, where `link_target_hex` may be left out.
- Kinds, ends and errors are their names as strings.

### TarArchive

```pseudocode
type TarArchive = {
  entries: [TarEntry],   // in archive order; two entries can have the same name
  end: ArchiveEnd,       // how the archive ends
}

type ArchiveEnd =
  | TwoZeroBlocks        // two zero blocks, as POSIX requires
  | OneZeroBlock         // one zero block, then no more bytes
  | None                 // no zero block: the bytes stop where a header could begin
```

### TarEntry

```pseudocode
type TarEntry = {
  name: Bytes,
  kind: EntryKind,
  link_target: Bytes?,   // for HardLink and Symlink; null for every other kind
  size: Int,             // the number of bytes in content; 0 for a kind without content
  mode: Int,             // 0 to 4095: the twelve permission bits
  uid: Int,              // signed 64-bit
  gid: Int,              // signed 64-bit
  uname: Bytes,          // the owner's name; empty when the archive has none
  gname: Bytes,          // the group's name; empty when the archive has none
  mtime: String,         // seconds since 1970-01-01T00:00:00Z, canonical decimal text
  dev_major: Int?,       // for CharDevice and BlockDevice; null for every other kind
  dev_minor: Int?,       // likewise
  content: Bytes?,       // for File; null for every other kind
}

type EntryKind =
  | File | HardLink | Symlink | CharDevice | BlockDevice | Directory | Fifo
```

**Canonical decimal text** is the exact value of `mtime` in this form: `-` for a value below zero, then the whole seconds without leading zeros (at least one digit), then, only when the fraction is not zero, `.` and the fraction without trailing zeros. Zero is `0`. The value is a plain decimal number, so `-1.5` is one and a half seconds before 1970.

### NewEntry

```pseudocode
type NewEntry = TarEntry without the field size
```

The argument of `round_trip` is a list of these. A writer takes the size from `content`.

### Errors

```pseudocode
type TarError =
  | Truncated            // the archive stops inside a block, a content or its padding
  | LoneZeroBlock        // one zero block, then a block that is not zero
  | BadChecksum          // the checksum field is not a number or not the header's sum
  | BadNumber            // a number field that is not a number, or a negative size
  | BadExtendedHeader    // a PAX or GNU extension that is malformed, contradictory or without an entry
  | BadSize              // content is stated for an entry or a volume label that cannot have any
  | Unsupported          // a type or a sparse format this spec does not read

type NumberError = BadNumber
type RecordError = InvalidRecord
type EntryError = InvalidEntry

type Checksums = { unsigned: Int, signed: Int }
```

A library SHOULD add what it met to an error: the offset of the block, the name of the entry, the field, the key or the type. The vectors compare only the name of the error.

### Header block

A header is one block of 512 bytes with these fields:

| Field | Offset | Length | Content |
|---|---|---|---|
| `name` | 0 | 100 | text |
| `mode` | 100 | 8 | number |
| `uid` | 108 | 8 | number |
| `gid` | 116 | 8 | number |
| `size` | 124 | 12 | number |
| `mtime` | 136 | 12 | number |
| `chksum` | 148 | 8 | octal number |
| `typeflag` | 156 | 1 | one byte |
| `linkname` | 157 | 100 | text |
| `magic` | 257 | 6 | see below |
| `version` | 263 | 2 | see below |
| `uname` | 265 | 32 | text |
| `gname` | 297 | 32 | text |
| `devmajor` | 329 | 8 | number |
| `devminor` | 337 | 8 | number |
| `prefix` | 345 | 155 | text |
| (unused) | 500 | 12 | ignored |

- A **text** field holds the bytes before its first NUL (0x00), or all of its bytes when it has no NUL. What follows the NUL is ignored.
- A **number** field is read by `parse_number`.

`magic` and `version` select the **format** of the header:

| Bytes 257 to 264 | Format | Fields that count |
|---|---|---|
| `ustar`, NUL, then any two bytes | ustar | all |
| `ustar`, two spaces, NUL | GNU | all but `prefix`, whose area holds other GNU fields |
| anything else | old | those before `magic`; `uname` and `gname` are empty, the device numbers are 0 |

The format decides only which fields count. PAX and GNU extensions apply to entries of every format.

### Type flags

| `typeflag` | Meaning |
|---|---|
| `0`, NUL, `7` | File; see "Name and kind" for `0` and NUL with a name that ends in `/` |
| `1` | HardLink |
| `2` | Symlink |
| `3` | CharDevice |
| `4` | BlockDevice |
| `5` | Directory |
| `6` | Fifo |
| `x` | PAX extended header for the next entry |
| `g` | PAX global extended header for all later entries |
| `L` | GNU: the content is the name of the next entry |
| `K` | GNU: the content is the link target of the next entry |
| `V` | GNU volume label: a name for the archive; not an entry |
| `S`, `M`, `D`, `N`, `X`, `A`, `E` | `Unsupported` |
| any other byte | File, as POSIX requires for a type that a reader does not know |

The types in the row of `S` are extensions whose content is not that of a file: sparse file, continued volume, directory listing, old long names, and the extended header, access control list and extended attributes of Solaris.

{{names types}}

## Functions

### read

```pseudocode
read(archive: Bytes) -> TarArchive | TarError
```

**Parameters:**

| Name | Type | Required | Description |
|---|---|---|---|
| `archive` | Bytes | yes | The whole archive, not compressed; may be empty |

**Returns:** the archive, or the first error in the order of the steps below. An error discards the entries before it.

**State.** `position` starts at 0. `global` is a map from PAX key to value and starts empty. The *pending* values belong to the next entry and start absent: `local`, a map from PAX key to value; `long_name`; `long_link`.

**Algorithm.** Repeat these steps. Each step stands at a block boundary, where a header can begin.

1. **End of the bytes.** When no bytes are left: if any pending value is present, `BadExtendedHeader`; otherwise return the entries with the end `None`. When fewer than 512 bytes are left, `Truncated`.
2. **Zero blocks.** When all 512 bytes of the block are zero:
   1. If any pending value is present, `BadExtendedHeader`.
   2. If no bytes follow the block, return the entries with the end `OneZeroBlock`.
   3. If fewer than 512 bytes follow, `Truncated`.
   4. If the next block is all zero too, return the entries with the end `TwoZeroBlocks`. Nothing after it is read.
   5. Otherwise `LoneZeroBlock`.
3. **Checksum.** `chksum` must be an octal number by the rules of `parse_number` (base-256 is not allowed here), and equal to the `unsigned` or the `signed` sum that `checksum` gives. Otherwise `BadChecksum`.
4. **Type.** If `typeflag` is in the `Unsupported` row of the table, `Unsupported`.
5. **Volume label.** If `typeflag` is `V`:
   1. If any pending value is present, `BadExtendedHeader`.
   2. Read `size`. If `parse_number` fails or the number is negative, `BadNumber`. If it is not 0, `BadSize`.
   3. Start again at step 1 with the next block. No other field is read, no PAX record applies to the label, and `global` stays as it is.
6. **Extension.** If `typeflag` is `x`, `g`, `L` or `K`, do the steps of "Extension headers", then start again at step 1 with the block after its content.
7. **Entry.** Otherwise do the steps of "Entries", append the entry, clear all pending values, and start again at step 1 with the block after its content.

**Content.** The content of a header with a size of `n` bytes is the `n` bytes after the header block. Padding follows, up to the next multiple of 512. The content and its padding must be there in full, otherwise `Truncated`. The bytes of the padding are ignored. A size can be as large as 2^63 - 1, so compare it with the number of bytes left before adding anything to it.

#### Extension headers

1. For `x`, `L` or `K`: if the same kind of value (`local`, `long_name` or `long_link`) is already pending, `BadExtendedHeader`.
2. Read `size`. If `parse_number` fails or the number is negative, `BadNumber`. No other field of the header is read: PAX records, `global` included, never apply to an extension header itself.
3. Take the content (`Truncated`).
4. For `L` and `K`: the pending value is the content before its first NUL, or all of it when it has no NUL. It may be empty.
5. For `x` and `g`: read the content as records, below. For `x`, the records become `local`, which is then present even with no records. For `g`, each record replaces the value of its key in `global` and leaves the other keys as they are.

#### PAX records

The content is zero or more records, one directly after the other, up to its end. Each record is

```pseudocode
length " " key "=" value LF
```

Read the records in order. For each one, the first rule that fails gives the error:

1. `length` is one or more ASCII digits, followed by one space. Leading zeros are allowed. Its value is the number of bytes of the whole record, from the first digit to the LF (0x0A) inclusive. The record must fit in the rest of the content, and its last byte must be LF. Otherwise `BadExtendedHeader`.
2. The bytes between the space and the LF must hold a `=`, and the first `=` must not be the first byte. `key` is what comes before the first `=`; `value` is all the rest, which may hold `=`, LF and NUL. Otherwise `BadExtendedHeader`.
3. If `key` begins with `GNU.sparse.`, or begins with `GNU.volume.` and is not `GNU.volume.label`, `Unsupported`.
4. The value of these keys must have this form, otherwise `BadExtendedHeader`:

| Key | Form of the value | Range |
|---|---|---|
| `size` | one or more digits | 0 to 2^63 - 1 |
| `uid`, `gid` | optional `-`, one or more digits | -2^63 to 2^63 - 1 |
| `mtime` | optional `-`, one or more digits, then optionally `.` and zero or more digits | at least -2^63, less than 2^63 |

An empty value of these four keys is therefore an error. The number of digits is not limited, and the digits of `mtime` are all kept. Every record is judged, also one that a later record replaces.

The keys `path`, `linkpath`, `uname` and `gname` take any bytes. Every other key that rule 3 does not refuse is ignored, whatever its value: `GNU.volume.label`, `comment`, `atime`, `ctime`, `charset`, `hdrcharset` and those of vendors. Keys are compared byte for byte.

When a key occurs more than once in one header, the last record counts.

#### Entries

A record is **in effect** for a key when `local` has the key, or else when `global` has it. `local` wins.

1. **Two names.** If `long_name` is pending and a `path` record is in effect, `BadExtendedHeader`. If `long_link` is pending and a `linkpath` record is in effect, `BadExtendedHeader`.
2. **Numbers.** Read `mode`, `uid`, `gid`, `size`, `mtime`, in this order, then, for the types `3` and `4` in the ustar and GNU formats, `devmajor` and `devminor`. The first one that `parse_number` refuses, or a `size` below zero, is `BadNumber`. The field `uid`, `gid`, `size` or `mtime` is not read when a record of that name is in effect: the value of the record is used. `mode`, `devmajor` and `devminor` are always read from the header.
3. **Name and kind.** Find the name, the link target and the kind, below.
4. **Size.** Find the size of the content, below (`BadSize`).
5. **Content.** Take the content (`Truncated`).

**Name and kind.** The name is the first of these that is present:

1. the value of the `path` record in effect;
2. `long_name`;
3. in the ustar format, when `prefix` is not empty: `prefix`, `/`, `name`;
4. `name`.

An empty value counts as present: the name is then empty. The link target is, likewise, the `linkpath` record in effect, `long_link`, or `linkname`. It is returned for a HardLink and a Symlink only. A `long_link` or a `linkpath` record before an entry that is not a link is ignored; the conflict of step 1 is judged all the same. `uname` and `gname` are the record in effect, or the field.

The kind follows from the table of type flags, with one exception: for the types `0` and NUL, when the name found above ends in `/`, the kind is Directory.

`mode` is the lowest twelve bits of the number (the number modulo 4096, from 0 to 4095). `mtime` is returned as canonical decimal text.

**Size of the content.**

| Entry | Size of its content |
|---|---|
| File | the `size` record in effect, or the field `size` |
| Directory by the type `5`, Symlink, CharDevice, BlockDevice, Fifo | 0; a `size` record in effect that is not 0 is `BadSize`; the value of the field `size` is ignored |
| HardLink; Directory by a name that ends in `/` | 0; a `size` record in effect that is not 0, or without a record a field that is not 0, is `BadSize` |

### parse_number

```pseudocode
parse_number(field: Bytes) -> Int | NumberError
```

**Parameters:**

| Name | Type | Required | Description |
|---|---|---|---|
| `field` | Bytes | yes | A whole number field, of any length |

**Returns:** the number, from -2^63 to 2^63 - 1, or `BadNumber`.

**Algorithm:**

1. If the first byte is 0x80 or 0xFF, the field is **base-256**: a big-endian number in the bytes after the first. With 0x80 the number is those bytes, unsigned. With 0xFF and `n` bytes after it, the number is those bytes, unsigned, minus 256^n. A number outside the range is `BadNumber`.
2. Otherwise let `used` be the bytes before the first NUL, or the whole field when it has no NUL. `used` must be zero or more spaces (0x20), then zero or more octal digits (`0` to `7`), then zero or more spaces. If not, `BadNumber`.
3. If `used` holds digits, the number is their value in base 8. A number above 2^63 - 1 is `BadNumber`. What follows the first NUL is ignored.
4. If `used` holds no digits, the field is blank and the number is 0. Then every byte after the first NUL must be a space or a NUL, otherwise `BadNumber`.

A field with no bytes is 0. A field may end with its last digit, without a space or a NUL.

### checksum

```pseudocode
checksum(header: Bytes) -> Checksums
```

**Parameters:**

| Name | Type | Required | Description |
|---|---|---|---|
| `header` | Bytes | yes | One header block, exactly 512 bytes |

**Returns:** both sums of the block. There are no errors; the function is not defined for another length.

**Algorithm:** replace the eight bytes of `chksum` (offsets 148 to 155) by spaces (0x20). `unsigned` is the sum of all 512 bytes, each from 0 to 255. `signed` is the sum of all 512 bytes, each from -128 to 127 (two's complement).

POSIX defines the unsigned sum. Some old writers used signed characters, so readers accept the signed one too. The two are equal when no byte is above 0x7F.

### pax_record

```pseudocode
pax_record(key: Bytes, value: Bytes) -> Bytes | RecordError
```

**Parameters:**

| Name | Type | Required | Description |
|---|---|---|---|
| `key` | Bytes | yes | The keyword, such as `path` |
| `value` | Bytes | yes | The value; may be empty and may hold any bytes |

**Returns:** the bytes of one record, `length key=value LF` as in "PAX records", or `InvalidRecord` when `key` is empty or holds a `=`.

**Algorithm:** let `rest` be the length of `key` plus the length of `value` plus 3 (the space, the `=` and the LF). `length` is the smallest number `n` for which `n` equals `rest` plus the number of decimal digits of `n`. Write `n` in decimal without leading zeros, then a space, `key`, `=`, `value` and LF.

The word "smallest" matters: with a `rest` of 8, both `9` and `10` count themselves correctly. The record then begins with `9`.

`pax_record` does not know the meaning of keys. It writes `size=x` too, which `read` refuses.

### round_trip

```pseudocode
round_trip(entries: [NewEntry]) -> TarArchive | EntryError
```

**Parameters:**

| Name | Type | Required | Description |
|---|---|---|---|
| `entries` | [NewEntry] | yes | The entries to write, in order |

**Returns:** `read(write(entries))`, where `write` is the writer under test, or `InvalidEntry` when an entry must be refused. The result has the same entries, each with its `size` added and its `mtime` in canonical form. The end is `TwoZeroBlocks`.

The bytes of the archive are not compared, because correct writers differ in padding, in field spelling and in the choice of extension.

**Refusal.** A writer MUST refuse an entry with `InvalidEntry`, and write nothing for it, when one of these holds:

1. `name` is empty.
2. `name`, `link_target`, `uname` or `gname` holds a NUL.
3. `kind` is not Directory and `name` ends in `/`.
4. `link_target` is null or empty for a HardLink or a Symlink, or not null for another kind.
5. `content` is null for a File, or not null for another kind.
6. `dev_major` or `dev_minor` is null for a CharDevice or a BlockDevice, or not null for another kind.
7. `mode` is not from 0 to 4095; `uid` or `gid` is not from -2^63 to 2^63 - 1; a device number is not from 0 to 2^56 - 1.
8. `mtime` does not have the form and the range of an `mtime` record.

**Writing.** One way that satisfies every rule of this spec:

1. For each entry, collect PAX records for the values that the ustar header cannot hold, as the table shows. If there are any, write an `x` header with them before the entry's own header.
2. Write the entry's header in the ustar format, with the type flag of its kind (`0` for a File), the unsigned checksum, and the size of the content (0 for every kind but File).
3. Write the content and pad it with zero bytes to a multiple of 512.
4. After the last entry, write two zero blocks. More zero blocks may follow, to fill a larger record.

| Value | Fits in the header when | Otherwise |
|---|---|---|
| `name` | it has at most 100 bytes; or it splits at a `/` into a prefix of 1 to 155 bytes and a name of 1 to 100 bytes | `path` |
| `link_target` | it has at most 100 bytes | `linkpath` |
| `uname`, `gname` | it has at most 31 bytes, so that a NUL follows | `uname`, `gname` |
| `uid`, `gid` | it is from 0 to 2097151 | `uid`, `gid` |
| `size` | it is at most 8589934591 | `size` |
| `mtime` | it is a whole number from 0 to 8589934591 | `mtime` |
| `dev_major`, `dev_minor` | it is at most 2097151 | base-256 in the field; POSIX has no PAX record |

A header field whose value stands in a record is still written, with a valid value: a number as zeros, a text cut to the length of the field.

{{names function}}

## Behavioral Contracts

### read()

**MUST:**

1. MUST accept the ustar, pax, GNU and old formats, mixed in one archive.
2. MUST judge the checksum of a header before any other field of it.
3. MUST accept a header whose checksum field equals the unsigned or the signed sum.
4. MUST return the first error in the order of the algorithm, and MUST NOT return entries together with an error.
5. MUST use the size in effect both for the content and for the place of the next header. A `size` record that replaces the content's length but not the position, or the reverse, makes a reader see entries that are not there.
6. MUST ignore the value of the field `size` of a Symlink, a CharDevice, a BlockDevice, a Fifo and a Directory of type `5`, and look for the next header in the next block. The field must still be a number that is not negative, unless a `size` record is in effect.
7. MUST read an entry of an unknown type as a File.
8. MUST apply a global record to every later entry, and MUST NOT apply it to an extension header or a volume label.
9. MUST return names, link targets and owner names as the bytes of the archive, without decoding, normalising, joining or removing anything. The trailing `/` of a directory stays.
10. MUST return entries of the same name separately.
11. MUST ignore every byte after two zero blocks.
12. MUST NOT return a volume label as an entry, and MUST refuse an `x`, `L` or `K` header that stands before one.

**MUST NOT:**

1. MUST NOT accept an archive that stops inside a header, a content or its padding.
2. MUST NOT continue after a lone zero block.
3. MUST NOT skip a damaged header and search for the next good one.
4. MUST NOT cut a PAX value at a NUL.
5. MUST NOT round `mtime`.

**SHOULD:**

1. A library SHOULD let its caller limit the size of an extended header and of a content before it allocates memory for them.
2. A reader that extracts to disk SHOULD call `check_names`, or apply the same rules, before it creates anything.

### parse_number()

1. MUST accept leading spaces, and a field without a terminator.
2. MUST accept base-256 only with a first byte of 0x80 or 0xFF.
3. MUST ignore what follows a number and a NUL.
4. MUST NOT accept a sign, a tab, a digit after a number and a space, a NUL before the digits, or a number outside the signed 64-bit range.

### checksum()

1. MUST count the field `chksum` as eight spaces, whatever it holds.
2. MUST return both sums.

### pax_record()

1. MUST count the digits of the length in the length, and MUST choose the smallest length that fits.
2. MUST NOT write a record with an empty key or with a `=` in its key.
3. MUST NOT change or escape the value.

### round_trip()

1. MUST return every field of every entry as it was given, except for `mtime`, which becomes canonical.
2. MUST refuse the entries listed under "Refusal", and MUST NOT repair them.
3. A writer MUST NOT shorten a value that does not fit in a header field unless an extension holds the whole value.
4. A writer MUST NOT use the GNU type `L` or `K` and a `path` or `linkpath` record for the same value.
5. A writer MUST NOT let a record for one entry reach another entry.
6. A writer MUST NOT add a `/` to the name of a Directory, or change a name in any other way.
7. A writer MUST NOT write a `g` header.
8. A writer SHOULD write PAX records rather than base-256 numbers and GNU types where a record exists.

{{names contracts}}

## Edge Cases

### read()

- An archive of zero bytes has no entries and the end `None` ([[empty]]).
- Content that is all zero is content, not the end of the archive ([[zero-content]]).
- A block with one byte that is not zero is a header with a bad checksum, not a zero block ([[nearly-zero]]).
- A name can fill all 100 bytes, a prefix all 155 and an owner name all 32, without a NUL ([[full-fields]]).
- A prefix that ends in `/` gives a name with `//` ([[prefix-slash]]).
- An entry can have an empty name, from an empty field ([[empty-name]]), an empty `path` record ([[pax-empty-values]]) or an empty `L` ([[long-empty]]). `check_names` flags it.
- The type `I` of star is an unknown type here, so it gives a File ([[unknown-types]] shows the rule).
- The kind Directory follows from the final name: a `path` record can add or remove the `/` that decides it ([[slash-final-name]]).
- A PAX record can hold a line feed, a `=` or what looks like another record ([[pax-value]]).
- `13  path=abc` with two spaces is a sound record whose key is ` path`, which is unknown. An `x` header with no records is sound too, and changes nothing ([[pax-no-records]]).
- A `size` record of a global header applies to every later file, but not to a later `x` header ([[global-size]], [[global-size-own]]).
- A global header may be the last header, or the only one. Git writes such an archive for an empty commit ([[global-only]]).
- The content of a file can itself be a tar archive. Only the size says where it ends ([[pax-size-larger]], [[t-tar-in-tar]]).
- GNU tar writes a volume label as the first header, without a magic value and with most fields empty ([[label]]). Only its checksum and its size are judged ([[label-fields]]). An archive can hold a label and no entry ([[label-alone]]).
- In the pax format GNU tar writes the label as the record `GNU.volume.label` of a global header. It is an unknown key, so it is ignored ([[label-global-keyword]]).
- A size of 2^63 - 1 is a valid number, so the error is `Truncated` ([[cut-huge-size]]).
- **Not testable:** a content of more than 8589934591 bytes, for which a writer needs a `size` record, is too large for a vector. A limit that a library sets on memory is not part of this spec.

### Other functions

- `parse_number` of an empty field, or of spaces and NULs only, is 0 ([[n-no-bytes]], [[n-space-nul]]).
- The signed sum of a header can be negative ([[c-all-ff]]). Such a header can match only its unsigned sum, because the field `chksum` holds no sign.
- A record of 10, 100 or 1000 bytes is never the smallest one: the lengths go from 9 to 11, from 99 to 101 and from 999 to 1001 ([[r-nine]], [[r-eleven]], [[r-99]], [[r-101]], [[r-999]], [[r-1001]]). `read` accepts a record of 10 bytes that counts itself correctly ([[pax-length-forms]]).
- A Directory whose name has no `/` at the end keeps that name ([[t-directory-no-slash]]).

### check_names()

{{names edge_cases}}

## Implementation Notes

- **Desynchronisation.** Two readers that disagree on where the next header is see different archives. The causes are a `size` record applied to the content but not to the position, a size on a link or a directory, and a damaged header that one reader skips. The vectors with the tag `desync` hold a header inside a content, which a wrong reader returns as an entry.
- **Read sizes before names.** Keep one function that gives the size in effect, and use it for the content and for the position.
- **Use the whole header checksum.** Do not test only the magic: archives of the old format have none.
- **Exact times.** A 64-bit floating-point number cannot hold `mtime` with nanoseconds. Keep whole seconds and the digits of the fraction apart. For `-1.5`, the sign belongs to the whole value: a reader that takes -1 second and adds half a second is one second off.
- **Rounding a time.** POSIX requires that a time with more digits than the file system holds is rounded down, towards the past. That is a step of extraction, after `read`.
- **Owner names.** POSIX prefers `uname` and `gname` to the numbers when the system knows the names. `read` returns both and does not choose.
- **Long records.** Numbers in a record can have any number of leading zeros and digits. Check the range without overflow.
- **Other readers of your archives.** Many readers stop at a NUL in a name, take a name that ends in `/` as a directory whatever its type, or ignore global headers. The rules for writers avoid all three: a writer refuses a NUL in a name and a name ending in `/` on anything but a Directory, and writes no global header. A name that is cut to fill the header field, because a record holds the whole name, SHOULD not end in `/` either.
- **Cost.** The value of a global record comes back with every later entry. One long `uname` in a `g` header, followed by many small entries, gives entries far larger than the archive. A library SHOULD share the bytes of a global value among the entries, not copy them. In `check_names`, keep the names in a tree of components: the work is then linear in the total length of the names.
- **Character sets.** POSIX states UTF-8 for PAX values unless `hdrcharset` is `BINARY`. A writer that puts names that are not UTF-8 in records SHOULD add a `hdrcharset=BINARY` record. `read` returns the same bytes either way.
- **Name of an extension header.** A reader that does not know the type `x` extracts its records as a file, so a writer SHOULD give that header a name that cannot do harm, for example `PaxHeaders/` followed by the last part of the entry's name.

- **Rules of POSIX that widely used readers do not follow.** An implementer who ports from one of them has to change this:
  - Global headers: Go and libarchive ignore their records ([[global]], [[global-size]]).
  - An empty value of `path`, `linkpath`, `uname` or `gname` deletes the value of the header: Go and libarchive keep it, and GNU tar keeps the name ([[pax-empty-values]], [[global-empty]]).
  - A header field that a record replaces is ignored: Python, Go and GNU tar still refuse a bad one ([[pax-replaces-junk]], [[pax-replaces-size]]).
  - A NUL in a PAX value is data: GNU tar and libarchive stop there, and Go refuses the archive ([[pax-nul]]).
  - A negative time is a plain decimal number: libarchive reads `-1.5` as half a second before 1970 ([[pax-times]]).

{{names notes}}

- **Choices where the sources are silent or disagree**
  - An archive may end without zero blocks, or with one. POSIX requires two, but truncated tails are common and nothing is lost; `end` reports it. Vectors: [[end-none]], [[end-one]], [[empty]]. GNU tar, BusyBox and 7-Zip refuse an archive of zero bytes, and 7-Zip reports every archive without a zero block.
  - One zero block and then a block that is not zero is an error. Python's `tarfile`, GNU tar and libarchive stop at the first zero block, BusyBox goes on after it, and Go's `archive/tar` refuses. A refusal cannot be read in two ways. Vectors: [[lone-zero]], [[lone-zero-first]].
  - A cut in the padding is `Truncated`, even when the content is whole. Go and BusyBox accept it. Vector: [[cut-padding]].
  - Two errors in one archive give the first in the order of the algorithm. Vectors: [[sum-before-number]], [[type-before-number]], [[number-before-size-rule]], [[size-rule-before-cut]], [[records-in-order]], [[pax-then-lone-zero]], [[cut-after-pax]], [[long-link-and-linkpath]].
  - The signed checksum is accepted, as in Python, Go, GNU tar and libarchive. POSIX defines the unsigned one only. Vector: [[signed-checksum]]. The checksum must be octal; Python and BusyBox accept base-256. Vector: [[sum-base-256]].
  - The `version` field of a ustar header is not checked. POSIX says that it is `00`; no known reader refuses other bytes. Vector: [[version]].
  - Any magic value but the two in the table is the old format, also `ustar` followed by another byte. Go and GNU tar do the same; Python, libarchive and BusyBox accept some of them as ustar. Vectors: [[old-format]], [[magic-near]].
  - The GNU format has no `prefix`. Python, BusyBox and 7-Zip put the bytes of that area before the name. Vector: [[gnu-magic]].
  - Blank number fields are 0, because writers leave unused fields blank. GNU tar reports an error for a field of spaces only. Vectors: [[blank-numbers]], [[n-all-spaces]].
  - What follows the digits and a NUL in a number field is ignored, as in a text field. Python, Go, GNU tar and libarchive read the same number; only Go refuses it when a space comes before the NUL, and only libarchive in the first header of an archive. Vectors: [[n-digit-after-nul]], [[n-junk-after-nul]].
  - A NUL before the digits is an error: Go and GNU tar skip it, Python and libarchive read 0. Digits after a number and a space are an error too: Python and Go refuse them, GNU tar ignores them. Vectors: [[n-nul-first]], [[n-digit-after-space]].
  - Only spaces may come before the digits. Python, GNU tar and libarchive skip tabs too; Go refuses them. Vector: [[n-tab]].
  - Base-256 begins with 0x80 or 0xFF only, as GNU tar writes it. Python refuses other first bytes too; Go and libarchive read every first byte with its top bit set as part of the number. Vectors: [[number-first-byte]], [[n-binary-81]].
  - Numbers have the signed 64-bit range. Python has no limit, and libarchive uses the nearest limit for a time. Vectors: [[number-mtime-overflow]], [[n-octal-overflow]], [[n-binary-overflow]], [[n-binary-underflow]].
  - `mode` is reduced to twelve bits, since POSIX defines twelve and old writers added the file type. Python and Go return all bits. Vector: [[mode-bits]].
  - Device numbers are judged for devices only. Python and Go refuse a bad one in every header. Vector: [[device-field-of-file]].
  - Only the size of an extension header is judged, because POSIX says that its other fields have no meaning. Python and Go judge them all. Vector: [[pax-header-fields]].
  - A File of type `0` or NUL whose name ends in `/` is a Directory, the convention of archives from before the type `5`. GNU tar, libarchive and 7-Zip agree; Python and Go do so for NUL only. It decides by the final name. For the type `7`, only libarchive does it when it lists the archive. Vectors: [[slash-0]], [[slash-nul]], [[slash-7]], [[slash-final-name]].
  - Such a Directory with a size is `BadSize`: readers disagree on whether its content follows. Vectors: [[slash-content]], [[slash-nul-content]].
  - A HardLink with a size is `BadSize`. The ustar format says that no content follows, the pax format allows content, and some old writers state a size without content. The archive does not say which holds. Most readers assume no content. Vectors: [[hard-link-content]], [[hard-link-size]].
  - A field whose value is ignored must still be a number that is not negative: the `size` of a Symlink, a device, a Fifo or a Directory. Vectors: [[number-directory-size]], [[symlink-negative-field-size]], [[symlink-size-record-over-bad-field]].
  - A record replaces the fields `uid`, `gid`, `size` and `mtime` only. A record with the key `mode`, `devmajor` or `devminor` is an unknown key. Vector: [[mode-record-ignored]].
  - A `size` record other than 0 on an entry without content is `BadSize`. GNU tar, libarchive and 7-Zip then skip that many bytes; Python, Go and BusyBox do not. Vectors: [[pax-size-symlink]], [[pax-size-directory]], [[pax-size-fifo]].
  - The types `S`, `M`, `D`, `N`, `X`, `A` and `E`, and the `GNU.sparse.` records, are refused, although POSIX would have an unknown type read as a file. They are known, and as files they would give wrong content: an `A` or `E` header of Solaris has the name of the real file, and its content is that file's access control list or attributes. Vectors: [[type-s]], [[type-m]], [[type-d]], [[type-n]], [[type-x]], [[type-a]], [[type-e]], [[sparse-map]], [[sparse-version-1]].
  - The `GNU.volume.` records other than `GNU.volume.label` are refused. In the pax format GNU tar begins a later volume of a split archive with a global header that holds `GNU.volume.filename`, `GNU.volume.size` and `GNU.volume.offset`; the entry after it is only the rest of a file. Vectors: [[volume-continued]], [[volume-size]].
  - The pax format of `bsdtar` writes `GNU.sparse.` records for a sparse file without being asked, so one sparse file makes `read` refuse the whole archive.
  - A volume label (`V`) is skipped, although POSIX would have an unknown type read as a file. It names the archive and says nothing about any file, so nothing is lost. libarchive skips it, GNU tar lists it as a volume header, and Python, Go and 7-Zip return an empty file. BusyBox skips one with a magic value, but refuses the one GNU tar writes, which has none. Vectors: [[label]], [[label-alone]], [[label-fields]].
  - No PAX record applies to a volume label, since it is no entry. GNU tar applies a global `size` record to it. Vector: [[label-global-size]].
  - A volume label with a size other than 0 is `BadSize`: libarchive does not skip content there, other readers do. Vector: [[label-size]].
  - `x`, `L` or `K` directly before a volume label is an error: it has no entry. All six readers give an `x` or `L` header to the label, not to the entry after it. libarchive and BusyBox carry a `K` header over to that entry. Vectors: [[label-after-pax]], [[label-after-long-name]], [[label-after-long-link]], [[label-after-pax-sized]].
  - A malformed record is an error, never skipped. libarchive warns and ignores the rest of the header; GNU tar reports it and goes on. NULs that the size counts after the last record are malformed too; Python and GNU tar accept them. Vectors: [[record-no-newline]], [[record-nul-padding]].
  - An `x` or `g` header with no records is accepted, although POSIX asks for one or more. All known readers accept it. Leading zeros in a length are accepted for the same reason. Vectors: [[pax-no-records]], [[pax-length-forms]].
  - An empty key is an error. GNU tar ignores such a record. Vector: [[record-empty-key]].
  - An empty value of `size`, `uid`, `gid` or `mtime` is an error. POSIX says that an empty value deletes the field, but not what a file without a size or a time then has. Python takes 0, Go keeps the header's value, GNU tar reports an error. Vectors: [[value-size-empty]], [[value-mtime-empty]].
  - The numbers in records have no spaces, no `+` and no exponent, and a time has a digit before its point. A negative `uid` or `gid` is accepted, because Python and Go write one; GNU tar refuses it. Vectors: [[value-uid-space]], [[value-uid-plus]], [[value-mtime-exponent]], [[value-mtime-no-digit]], [[pax-id-limits]].
  - The whole part of `mtime` has the signed 64-bit range, and its fraction has no limit. Go, GNU tar and libarchive keep nine digits. Vectors: [[pax-time-limits]], [[value-mtime-overflow]], [[value-mtime-below]], [[pax-time-digits]].
  - A value is judged even when a later record of the same key replaces it. Python, Go and libarchive judge only the last. Vector: [[value-not-last]].
  - A second `x`, `L` or `K` before the entry is an error. POSIX has one optional extended header for a file. Python uses the first, other readers the last. Vectors: [[pax-twice]], [[long-name-twice]].
  - A `g` header may stand between an `x` header and its entry, and both apply. Go drops the `x` header there. Vector: [[local-global-entry]].
  - `L` together with a `path` record is an error, and `K` together with `linkpath`. Readers disagree on which one wins, some by their order. Vectors: [[long-name-and-path]], [[path-and-long-name]], [[global-path-and-long-name]], [[long-link-and-linkpath]].
  - `x`, `L` or `K` with no entry after it is an error, because a part of the archive is missing. Go and GNU tar ignore it. `g` is accepted there, since Git writes it; Python refuses that. Vectors: [[pax-then-end]], [[long-name-then-end]], [[long-link-then-nothing]], [[global-only]].
  - An empty `L` or `K` gives an empty name or target, like an empty `path` record. Go keeps the header's. Vector: [[long-empty]].
  - A writer refuses a NUL in a name. `read` returns one from a record, as POSIX says, but GNU tar and libarchive cut the name there and Go refuses the archive. Vectors: [[t-nul-in-name]], [[pax-nul]].
  - A writer refuses an empty name or link target, and a name ending in `/` on anything but a Directory: `read` gives a File of such a name back as a Directory, many readers take any such entry for a directory, and other readers replace or refuse an empty name. Vectors: [[t-empty-name]], [[t-empty-target]], [[t-file-slash]], [[t-symlink-slash]].
  - A writer writes no `g` header, since widely used readers ignore its records.
  - Device numbers end at 2^56 - 1, the largest that base-256 holds in eight bytes. POSIX has no PAX record for them. Records that other tools write for device numbers, such as `SCHILY.devmajor` and `SCHILY.devminor`, are ignored, and the field counts. Vectors: [[t-device-limits]], [[t-device-overflow]].
{{names choices}}

## References

- [POSIX.1-2017, pax](https://pubs.opengroup.org/onlinepubs/9699919799/utilities/pax.html), under EXTENDED DESCRIPTION: "ustar Interchange Format" (header fields, type flags, checksum, end of archive), "pax Interchange Format", "pax Header Block" (types `x` and `g`), "pax Extended Header" (records and keywords), "pax Extended Header Keyword Precedence" and "pax Extended Header File Times".
- [GNU tar manual](https://www.gnu.org/software/tar/manual/html_node/Standard.html): "Basic Tar Format" and "GNU Extensions to the Archive Format" (types `L`, `K`, `S`, `M`, `V`, `D`; the GNU magic), and "Large or Negative Values" (base-256).
- [libarchive, tar(5)](https://github.com/libarchive/libarchive/blob/master/libarchive/tar.5): the older formats, numeric extensions, vendor keywords, and type flags of other systems.

## Test Vectors

Arguments and results have the JSON forms of "Types". Each archive was built block by block from a description that also states the expected answer; no tar library produced an answer.

- An archive in a vector often stops without zero blocks, to keep the line short. Its `end` is then `None`.
- The tag `invalid` marks every vector whose result is an error. The tag `precedence` marks an input with two faults. The tag `near-miss` marks an input that is one step from another rule. The tag `limit` marks a value at, or one past, a limit.

### read

{{vectors read}}

### read errors

{{vectors read errors}}

### parse_number

{{vectors parse_number}}

### checksum

{{vectors checksum}}

### pax_record

{{vectors pax_record}}

### round_trip

{{vectors round_trip}}

### round_trip errors

{{vectors round_trip errors}}

{{names test_vectors}}
