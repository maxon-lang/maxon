+++
name = "zip"
version = "1"
title = "ZIP Archives: Reading, Writing and Safe Names (APPNOTE)"
keywords = ["zip", "archive", "appnote", "pkzip", "zip64", "deflate", "crc32", "dos-time", "central-directory", "zip-slip", "path-traversal", "symlink", "file-format"]

[api]
functions = ["read", "crc32", "dos_time", "round_trip", "check_names"]
types = ["ZipArchive", "ZipEntry", "ExtraField", "ZipError", "DosTime", "DosTimeError", "NewEntry", "NewEntryError", "NameEntry", "NameFlag"]

[references]
items = [
  { label = "PKWARE APPNOTE.TXT (.ZIP File Format Specification)", url = "https://pkware.cachefly.net/webdocs/casestudies/APPNOTE.TXT" },
  { label = "RFC 1951 (DEFLATE)", url = "https://www.rfc-editor.org/rfc/rfc1951.html" },
  { label = "RFC 3629 (UTF-8)", url = "https://www.rfc-editor.org/rfc/rfc3629.html" },
  { label = "Info-ZIP extrafld.txt (extra field 0x5455)" },
]

[test-vectors]
inline = true
+++

## Overview

This spec defines the ZIP archive format of PKWARE's APPNOTE as pure functions of bytes:

- **read** -- reads a whole archive and returns its entries, in the order of the central directory, with their contents.
- **crc32** -- the checksum the format uses.
- **dos_time** -- turns the two date and time numbers of an entry into calendar fields.
- **round_trip** -- writes an archive and reads it back. It pins what a writer must do, without fixing the bytes it writes.
- **check_names** -- finds the names and links of an archive that are not safe to extract.

Section numbers in this spec, such as "4.3.7", are those of APPNOTE 6.3.4 and 6.3.9, which agree on every rule used here.

**One reading only.** A ZIP archive states most facts twice: in the central directory and in front of each file. Many readers look at one of the two places and ignore the other, so one file can show two programs different contents.
This spec reads both places and refuses an archive in which they disagree on the name, also the one in a usable Unicode Path field, on the method, the flags that change how an entry is read, the CRC-32 or the sizes.
Nothing else in front of a file is compared: the version needed, the time and the other extra fields may differ, and a ZIP64 item there is read only for a size field that is all ones.
For the same reason as above it refuses gaps in the directory, overlapping entries and a second end record.

**Take only the parts you need.** `crc32`, `dos_time` and `check_names` stand alone. `read` needs `crc32` and a DEFLATE decoder (RFC 1951). `round_trip` needs `read` and a writer.

**Names are not changed.** `read` returns names as the bytes the archive holds, also dangerous ones such as `../x`. A program that extracts to disk needs `check_names` as well.

**Covered:** the methods Stored (0) and Deflated (8), ZIP64, data descriptors, data in front of the archive, the UTF-8 flag, the Unicode Path field (0x7075), the time field 0x5455, directories, and symbolic links as Unix writers store them.

**Out of scope:** encryption, split archives and other compression methods, which `read` refuses by name; the checking of digital signatures; central directories that are compressed or encrypted; reading from a stream without the central directory; adding to or changing an existing archive.
The inside of a DEFLATE stream is RFC 1951's matter.

## Types

`Bytes` fields are written in test vectors as lower-case hex, two digits for each byte, in a field with `_hex` added to its name. An absent value is `null`; a field is never left out, except `link_target_hex` of a NameEntry. Every `Int` is not negative, except `unix_mtime`.

### ZipArchive

```pseudocode
type ZipArchive = {
  entries: [ZipEntry],        // in the order of the central directory
  comment: Bytes,             // the archive comment
}

type ZipEntry = {
  name: Bytes,                // as stored, never changed
  utf8: Bool,                 // flag bit 11: name and comment are UTF-8
  unicode_path: Bytes?,       // the name in a valid Unicode Path field, else null
  kind: String,               // "File", "Directory" or "Symlink"
  method: Int,                // 0 or 8
  crc32: Int,                 // the CRC-32 of content
  dos_date: Int,              // the 16-bit date, as stored
  dos_time: Int,              // the 16-bit time, as stored
  unix_mtime: Int?,           // seconds since 1970-01-01 00:00:00 UTC, from extra field 0x5455, else null
  made_by: Int,               // the 16-bit "version made by", as stored
  external_attributes: Int,   // 32 bits, as stored
  extra: [ExtraField],        // every extra field of the directory entry, in stored order
  comment: Bytes,             // the entry's comment
  content: Bytes,             // the uncompressed content; the target, for a Symlink
}

type ExtraField = {
  id: Int,                    // the 16-bit header ID
  data: Bytes,                // without the ID and the size
}
```

Every field of a `ZipEntry` except `content` comes from the central directory. In a test vector the archive is `{"entries": [...], "comment_hex": "..."}`, and an entry has the fields `name_hex`, `utf8`, `unicode_path_hex`, `kind`, `method`, `crc32`, `dos_date`, `dos_time`, `unix_mtime`, `made_by`, `external_attributes`, `extra`, `comment_hex` and `content_hex`.
An extra field is `{"id": 1, "data_hex": "..."}`.

### ZipError

```pseudocode
type ZipError =
  | NoEndRecord         // no end record with only zero bytes, or nothing, after it
  | Truncated           // a local header or an entry's data runs past the end of the file
  | BadStructure        // a record is malformed, or two records contradict each other
  | SplitArchive        // the archive is a part of a split or spanned archive
  | HeaderMismatch      // a local header or data descriptor does not agree with the directory
  | Overlap             // two entries, or an entry and the directory, share bytes
  | Encrypted           // an entry is encrypted
  | UnsupportedMethod   // an entry uses a method other than 0 and 8
  | BadDeflate          // the compressed data is not exactly one valid DEFLATE stream
  | SizeMismatch        // the content does not have the stated size
  | CrcMismatch         // the content does not have the stated CRC-32
```

A library SHOULD say more than the variant: the entry, the method number, the field. Test vectors compare the variant alone.

### DosTime

```pseudocode
type DosTime = { year: Int, month: Int, day: Int, hour: Int, minute: Int, second: Int }

type DosTimeError =
  | InvalidTime         // the numbers name no date and time of the calendar
```

`month` and `day` count from 1.

### NewEntry

```pseudocode
type NewEntry = {
  name: Bytes, utf8: Bool, method: Int, dos_date: Int, dos_time: Int, made_by: Int,
  external_attributes: Int, extra: [ExtraField], comment: Bytes, content: Bytes,
}

type NewEntryError =
  | InvalidEntry        // an entry or the archive comment cannot be written
```

The fields mean what they mean in `ZipEntry`. The other fields of a `ZipEntry` follow from these: `kind` from the name, `made_by` and `external_attributes`; `crc32` from the content; `unix_mtime` and `unicode_path` from `extra`.

{{names:types}}
### Records

All numbers are unsigned and little-endian (4.3.3, 4.4.1.1), unless this spec says otherwise. A record begins with its 4-byte signature; the tables give the signature as a number, so 0x04034b50 is the bytes `50 4b 03 04`. "At" is the offset from the start of the record.

An archive looks like this (4.3.6): for each entry a local header, the data and perhaps a data descriptor; then the central directory; then, for ZIP64, the ZIP64 end record and its locator; then the end record.

#### Local header (4.3.7)

| At | Size | Field |
|---|---|---|
| 0 | 4 | signature 0x04034b50 |
| 4 | 2 | version needed |
| 6 | 2 | flags |
| 8 | 2 | method |
| 10 | 2 | time |
| 12 | 2 | date |
| 14 | 4 | CRC-32 |
| 18 | 4 | compressed size |
| 22 | 4 | uncompressed size |
| 26 | 2 | length n of the name |
| 28 | 2 | length m of the extra field |
| 30 | n + m | the name, then the extra field |

The entry's data follows at once.

#### Data descriptor (4.3.9)

It follows the data when flag bit 3 is set. It has four forms, because the signature is optional (4.3.9.3) and because the sizes have 4 bytes or, for ZIP64, 8 bytes (4.3.9.1):

| Form | Bytes | Fields in order |
|---|---|---|
| 1 | 16 | signature 0x08074b50, CRC-32, compressed size (4), uncompressed size (4) |
| 2 | 24 | signature 0x08074b50, CRC-32, compressed size (8), uncompressed size (8) |
| 3 | 12 | CRC-32, compressed size (4), uncompressed size (4) |
| 4 | 20 | CRC-32, compressed size (8), uncompressed size (8) |

#### Directory entry (4.3.12)

| At | Size | Field |
|---|---|---|
| 0 | 4 | signature 0x02014b50 |
| 4 | 2 | version made by |
| 6 | 2 | version needed |
| 8 | 2 | flags |
| 10 | 2 | method |
| 12 | 2 | time |
| 14 | 2 | date |
| 16 | 4 | CRC-32 |
| 20 | 4 | compressed size |
| 24 | 4 | uncompressed size |
| 28 | 2 | length n of the name |
| 30 | 2 | length m of the extra field |
| 32 | 2 | length k of the comment |
| 34 | 2 | number of the disk the entry starts on |
| 36 | 2 | internal attributes |
| 38 | 4 | external attributes |
| 42 | 4 | offset of the local header |
| 46 | n + m + k | the name, the extra field, the comment |

#### ZIP64 end record (4.3.14)

| At | Size | Field |
|---|---|---|
| 0 | 8 + 4 | signature 0x06064b50 (4 bytes), then the size S of the record after these 12 bytes (8 bytes) |
| 12 | 2 | version made by |
| 14 | 2 | version needed |
| 16 | 4 | number of this disk |
| 20 | 4 | number of the disk where the directory starts |
| 24 | 8 | entries on this disk |
| 32 | 8 | entries in total |
| 40 | 8 | size of the directory |
| 48 | 8 | offset of the directory |
| 56 | S - 44 | extensible data, ignored |

#### ZIP64 locator (4.3.15)

| At | Size | Field |
|---|---|---|
| 0 | 4 | signature 0x07064b50 |
| 4 | 4 | number of the disk with the ZIP64 end record |
| 8 | 8 | offset of the ZIP64 end record |
| 16 | 4 | number of disks |

#### End record (4.3.16)

| At | Size | Field |
|---|---|---|
| 0 | 4 | signature 0x06054b50 |
| 4 | 2 | number of this disk |
| 6 | 2 | number of the disk where the directory starts |
| 8 | 2 | entries on this disk |
| 10 | 2 | entries in total |
| 12 | 4 | size of the directory |
| 16 | 4 | offset of the directory |
| 20 | 2 | length of the comment |
| 22 | | the archive comment |

#### Extra fields (4.5.1)

An extra field is a list. Each item is a 2-byte ID, a 2-byte size and that many bytes of data. The list ends when fewer than 4 bytes are left; those bytes are ignored. An item whose data runs past the end makes the list malformed.

| ID | Meaning | Data |
|---|---|---|
| 0x0001 | ZIP64 values (4.5.3) | in this order: uncompressed size (8), compressed size (8), offset of the local header (8), disk number (4) |
| 0x5455 | Time, by Info-ZIP | one byte of flags, then times of 4 bytes each; if flag bit 0 is set, the first is the modification time |
| 0x7075 | Unicode Path (4.6.9) | one byte version, the CRC-32 of the stored name (4), then the name in UTF-8 |

#### Flags (4.4.4)

| Bit | Meaning |
|---|---|
| 0 | the data is encrypted |
| 3 | a data descriptor follows the data |
| 5 | the data is a patch, not a file |
| 6 | the data is encrypted by the strong method |
| 11 | the name and the comment are UTF-8 |

`read` ignores every other flag bit.

## Functions

### read

```pseudocode
read(archive: Bytes) -> ZipArchive | ZipError
```

**Parameters:**

| Name | Type | Required | Description |
|---|---|---|---|
| `archive` | Bytes | yes | The whole file |

**Returns:** The archive, or the first error in the order of the steps below. There is no partial result.

The steps run in this order: the end records, then the whole directory, then every local header, then the overlaps, and only then the contents. Inside a step, entries are taken in directory order, and all checks of one entry come before the next entry. All sums are exact: they never wrap around, even when a stated value is near 2^64.
"All ones" means 0xFFFF for a 2-byte field and 0xFFFFFFFF for a 4-byte field.

**Step 1: find the end record.** A candidate is an offset `p` where the bytes `50 4b 05 06` stand and at least 22 bytes are left. Let `e` be `p + 22` plus the comment length at `p + 20`. For a candidate, `e` is at most the length of `archive`, and every byte from `e` on is 0. In most archives there is no such byte.

1. No candidate: `NoEndRecord`.
2. More than one candidate: `BadStructure`.
3. The comment of the archive is the bytes from `p + 22` to `e`.

**Step 2: ZIP64.** Let `L = p - 20`. If `L` is not negative and the locator's signature stands at `L`, the archive has ZIP64 records:

1. If the locator's number of the disk with the ZIP64 end record is not 0, or its number of disks is greater than 1: `SplitArchive`.
2. Let `r` be the locator's offset. The ZIP64 end record starts at `z = r` if `r + 56 <= L` and its signature stands at `r`. Otherwise it starts at `z = L - 56` if that is not negative and its signature stands there. Otherwise: `BadStructure`.
3. If `z + 12 + S` is not `L`: `BadStructure`.
4. If one of the two disk numbers of the ZIP64 end record is not 0: `SplitArchive`. If one of the two disk numbers of the end record is neither 0 nor all ones: `SplitArchive`.
5. For the two entry counts, the directory size and the directory offset: a field of the end record that is all ones is replaced by the ZIP64 value. A field that is not all ones and differs from the ZIP64 value: `BadStructure`.
6. The directory ends at `D = z`.

Without a locator, every field of the end record counts as it stands, also when it is all ones. If one of its two disk numbers is not 0: `SplitArchive`. The directory ends at `D = p`.

**Step 3: place the directory.**

1. If the two entry counts, as step 2 leaves them, differ: `BadStructure`.
2. The directory starts at `C = D - size`. If `C` is negative or less than the stated offset: `BadStructure`.
3. `prefix = C - offset`. This is the number of bytes in front of the archive that its offsets do not count. It is added to the offset of every local header.
4. With ZIP64 records: if `r + prefix` is not `z`: `BadStructure`.

**Step 4: read the directory.** Read as many entries as the count says, one after the other, from `C`. For each entry:

1. If the 46 fixed bytes, or the name, extra field and comment, do not fit before `D`, or the signature is wrong: `BadStructure`.
2. If the extra field is a malformed list, or holds two items with the same ID 0x0001, 0x5455 or 0x7075: `BadStructure`.
3. Take the ZIP64 values. The fields, in this order, are: uncompressed size, compressed size, offset, disk number. If at least one of them is all ones:
   - There must be an item 0x0001, else `BadStructure`.
   - Read a value from the item's data, one after the other, for each field that is all ones, and for no other field. Too few bytes: `BadStructure`.
   - If bytes are left over, and a field that is not all ones stands before one that is all ones in the order above: `BadStructure`. Otherwise the bytes left over are ignored.

   If none of the fields is all ones, an item 0x0001 has no effect.
4. If the disk number is not 0: `SplitArchive`.
5. If flag bit 11 is set, and the name or the comment is not valid UTF-8 (RFC 3629: no surrogates, no overlong forms, nothing above U+10FFFF): `BadStructure`.
6. Find the kind. A name that ends in `/` is a `Directory`. Otherwise the entry is a `Symlink` if the upper byte of "version made by" is 3 (Unix) and the upper 16 bits of the external attributes, ANDed with 0xF000, are 0xA000. Otherwise it is a `File`.
7. If a `Directory` has an uncompressed size other than 0: `BadStructure`.
8. `unicode_path` is the name in the item 0x7075, if the item has at least 6 bytes, its version is 1, its CRC-32 is that of the stored name, and its name is valid UTF-8. Otherwise it is null; that is not an error.
9. `unix_mtime` is the 4 bytes after the flags byte of the item 0x5455, as a signed number, if the item has at least 5 bytes and bit 0 of its flags is set. Otherwise it is null.

After the last entry, the directory must end exactly at `D`, or one digital signature record must fill the rest exactly: the signature 0x05054b50, a 2-byte size, and that many bytes (4.3.13). That record is ignored. Anything else: `BadStructure`.

**Step 5: check the local headers.** For each entry, the local header starts at `h = offset + prefix`.

1. If `h + 30` is past the end of `archive`: `Truncated`.
2. If the signature is wrong: `BadStructure`.
3. If the name or the extra field runs past the end of `archive`: `Truncated`.
4. If the flag bits 0, 3, 5, 6 or 11, the method, or the bytes of the name differ from the directory: `HeaderMismatch`.
5. If one of the two sizes is all ones, the local extra field must be a well-formed list with exactly one item 0x0001 of at least 16 bytes, else `BadStructure`. The item holds the uncompressed and then the compressed size (4.5.3). A size that is all ones is replaced by its value there.
6. Compare the CRC-32 and the two sizes with the directory. With flag bit 3 set, a value that is 0, for a size after the replacement of check 5, states nothing and agrees with everything. Any other difference: `HeaderMismatch`.
7. Take each item 0x7075 of the local extra field that is usable by the conditions of step 4.8. In a malformed list, take the items before the one that runs past the end. Its name must equal `unicode_path` of the directory entry, or, where that is null, the name of the entry. Otherwise: `HeaderMismatch`. An item that is not usable, or that runs past the end, counts as absent.
8. The data starts after the extra field and has the compressed size of the directory. If it runs past the end of `archive`: `Truncated`.
9. With flag bit 3 set, a data descriptor follows the data. Try the forms 1, 2, 3 and 4 of the table in that order. The first form that fits into `archive` and holds exactly the CRC-32 and the sizes of the directory (and the signature, in forms 1 and 2) is the descriptor. If there is none: `HeaderMismatch`.

Nothing else in the local header is compared: the version needed, the time, the date and the other extra fields may differ. The local extra field is looked at only in checks 5 and 7.

**Step 6: check the overlaps.** The extent of an entry runs from its local header to the end of its data, or of its data descriptor if it has one. If two extents share a byte, or an extent reaches past `C`: `Overlap`. Bytes that belong to no extent are allowed.

**Step 7: read the contents.** For each entry, with the values of the directory:

1. If flag bit 0 or 6 is set: `Encrypted`.
2. If the method is neither 0 nor 8, or flag bit 5 is set: `UnsupportedMethod`.
3. Method 0: if the two sizes differ: `SizeMismatch`. The content is the data.
4. Method 8, both sizes 0: the content is empty.
5. Method 8 otherwise: the data is a DEFLATE stream (RFC 1951). Decode it.
   - As soon as the output is longer than the uncompressed size: `SizeMismatch`, whatever follows.
   - If the stream is invalid, or the data ends before the stream does: `BadDeflate`.
   - If bytes are left over after the byte that holds the end of the final block: `BadDeflate`.
   - If the output is shorter than the uncompressed size: `SizeMismatch`.
6. If `crc32(content)` is not the CRC-32 of the directory: `CrcMismatch`. This also holds when the stated value is 0.

### crc32

```pseudocode
crc32(data: Bytes) -> Int
```

**Parameters:**

| Name | Type | Required | Description |
|---|---|---|---|
| `data` | Bytes | yes | Any bytes, also none |

**Returns:** The CRC-32 of 4.4.7, from 0 to 0xFFFFFFFF.

**Algorithm:**

1. `c = 0xFFFFFFFF`.
2. For each byte `b`: `c = c XOR b`. Then do 8 times: if the lowest bit of `c` is 1, `c = (c >> 1) XOR 0xEDB88320`, else `c = c >> 1`.
3. Return `c XOR 0xFFFFFFFF`.

### dos_time

```pseudocode
dos_time(date: Int, time: Int) -> DosTime | DosTimeError
```

**Parameters:**

| Name | Type | Required | Description |
|---|---|---|---|
| `date` | Int | yes | `dos_date` of an entry, 0 to 0xFFFF |
| `time` | Int | yes | `dos_time` of an entry, 0 to 0xFFFF |

**Returns:** The calendar fields, or `InvalidTime`. The format has no time zone: the fields are local time of the machine that wrote the entry.

**Algorithm:** the format is that of MS-DOS (4.4.6).

1. `year = 1980 + (date >> 9)`, `month = (date >> 5) & 15`, `day = date & 31`.
2. `hour = time >> 11`, `minute = (time >> 5) & 63`, `second = 2 * (time & 31)`.
3. Return `InvalidTime` unless `month` is 1 to 12, `day` is 1 to the length of that month in that year of the Gregorian calendar, `hour` is at most 23, `minute` is at most 59 and `second` is at most 58.

### round_trip

```pseudocode
round_trip(entries: [NewEntry], comment: Bytes) -> ZipArchive | NewEntryError
```

**Parameters:**

| Name | Type | Required | Description |
|---|---|---|---|
| `entries` | [NewEntry] | yes | The entries to write, in order; may be empty |
| `comment` | Bytes | yes | The archive comment, often empty |

**Returns:** What `read` returns for the archive that the library's writer makes from `entries` and `comment`, or `InvalidEntry`. A library offers the writer; `round_trip` is how the vectors test it, because two right writers can make different bytes.

**What the writer refuses.** The answer is `InvalidEntry` if any of these holds:

1. `method` is neither 0 nor 8.
2. The name ends in `/` and the content is not empty.
3. The name begins with `/`, or with an ASCII letter and `:`, or holds a backslash (0x5C). The format forbids these (4.4.17.1).
4. `utf8` is true, and the name or the comment of the entry is not valid UTF-8.
5. `extra` holds an item 0x0001, which only the writer can fill in, or two items with the ID 0x5455 or two with the ID 0x7075.
6. The name, the comment of the entry, the archive comment, or `extra` as bytes (4 bytes more than its data for each item, and with the item 0x0001 that the writer may have to add) is longer than 65,535 bytes.
7. A number does not fit its field: 16 bits for `dos_date`, `dos_time`, `made_by` and an `id`, 32 bits for `external_attributes`.
8. The finished archive holds more than one candidate for the end record (step 1 of `read`), as an archive comment can cause.

**What the writer does.**

1. It writes for each entry a local header and the data, and then the directory in the order of `entries` and the end record.
2. It gives the local header the same flags, method and name as the directory entry. It writes the CRC-32 and the sizes in both, or sets flag bit 3 in both, writes zeros in the local header (also when a size needs 8 bytes) and adds a data descriptor of form 1 (form 2 when a size needs 8 bytes).
3. It sets flag bit 11 exactly when `utf8` is true. It writes `extra` into the directory entry unchanged.
4. For method 8 it may choose any valid DEFLATE stream for the content. For empty content it may also write no data at all.
5. It sets "version needed" to 20 or more for method 8 and for directories, and to 45 or more where it uses ZIP64 (4.4.3.2).
6. It uses ZIP64 where a value does not fit, and where a value would be all ones in its ordinary field: it then sets the field to all ones and writes the value in the ZIP64 record (4.4.1.4, 4.5.3). A local header that states the sizes (without flag bit 3) then gets both in its ZIP64 item.
7. It also writes the ZIP64 end record and the locator when the 20 bytes in front of the end record would otherwise begin with the locator's signature. The comment of the last entry can cause that, and `read` would take it for a locator.

The result then has every field as given, with `extra` unchanged as long as no ZIP64 item is needed.

{{names:function}}
## Behavioral Contracts

### read()

**MUST:**

1. MUST return the first error in the order of the steps, so an input with several faults has one expected error.
2. MUST take the entries, and every field but `content`, from the central directory, and MUST NOT look for local headers by their signature.
3. MUST find the end record by its signature and its comment length together, and MUST refuse a file with two candidates.
4. MUST compare each local header, and each data descriptor, with the directory entry as step 5 says.
5. MUST NOT return an archive in which an entry shares bytes with another entry or with the directory.
6. MUST check the CRC-32 of every entry, including empty ones and those with a stated CRC-32 of 0.
7. MUST return names, comments and extra fields byte for byte, and MUST NOT decode, normalise or refuse a name because of what it says.
8. MUST return every entry, also when two have the same name.
9. MUST NOT write or allocate more output for an entry than its data produces, and MUST stop decoding when the output is longer than the stated size.
10. MUST do the sums of offsets and sizes without overflow.

**SHOULD:**

1. A library SHOULD let its caller limit the total size of the contents. A sound small archive can hold a very large file.
2. A caller SHOULD treat an archive with an error as a whole as unusable.

### crc32()

**MUST:**

1. MUST return 0 for no bytes.

### dos_time()

**MUST:**

1. MUST NOT correct an impossible date or time, for example by carrying over into the next month.

### round_trip()

**MUST:**

1. MUST return each entry in the order given, with the given fields unchanged, except that `extra` also holds the item 0x0001 where the writer had to add one.
2. MUST return `InvalidEntry` for each case that the function lists, and MUST NOT write a changed entry instead.
3. MUST write archives that `read` accepts.
4. MUST write exactly one end record.

{{names:contracts}}
## Edge Cases

- **The empty archive** is 22 bytes: an end record with zeros (`read-empty`). It may have a comment and a prefix (`read-archive-comment`, `read-prefix-empty`). A file of no bytes is `NoEndRecord` (`read-err-no-bytes`).
- **Zero bytes after the archive** are padding, as some writers add it when they write to a pipe or a tape (`read-padding`, `read-padding-empty`). Any other byte there is an error (`read-err-trailing-byte`).
- **A name used twice** gives two entries (`read-duplicate-names`). Dangerous and empty names are returned as they are (`read-name-unchanged`, `read-name-empty`).
- **A signature in the comment** is harmless when its comment length does not lead to the end of the file (`read-comment-signature`, `read-comment-near-end-record`).
- **Order of the entries.** The directory's order counts, not the order of the local headers (`read-directory-order`).
- **Data in front of the archive.** The offsets may count it or not (`read-prefix`, `read-prefix-counted`).
- **Empty content with method 8** is a DEFLATE stream of its own, such as `03 00`, or no data at all (`read-empty-files`, `read-deflate-no-data`). No data for content that is not empty is `BadDeflate` (`read-err-deflate-no-data`).
- **A directory with a DEFLATE stream** of empty content is sound: some writers make it (`read-directories`).
- **A 64-bit descriptor of an empty file** also holds the 32-bit form in its first bytes. The shorter form is found first, and the rest is a gap (`read-descriptor-empty-file`).
- **A descriptor counts for the overlap.** In `read-err-overlap-descriptor` the first 12 bytes of the directory are also the entry's descriptor.
- **Values near 2^64.** `offset + prefix` and the end of the data must not wrap around (`read-err-offset-overflow`, `read-err-size-overflow`).
- **A stated size of 0xFFFFFFFE, almost 4 GiB, in a file of 115 bytes** must not lead to an allocation of that size (`read-err-deflate-size-huge`).
- **A CRC-32 of 0** can be right (`read-crc-zero`) and can be wrong (`read-err-crc-stated-zero`).
- **Dates of 0** are returned as numbers by `read` (`read-dates`). `dos_time` calls them `InvalidTime` (`dos-time-err-zero`), because the month is 0.
- **Seconds** are even in this format. The stored values 30 and 31 would be 60 and 62, and are `InvalidTime` (`dos-time-err-second`).

These rules have no test vector, because an input that shows them is too long for this file: the length limits of a name, a comment and an extra field in `round_trip`; ZIP64 values that are needed, such as 65,535 entries or 4 GiB of content, and all rules of the writer that depend on them.
The rule on more than one end record is shown only by a comment, because what an entry's content can cause depends on the bytes the writer chooses. That output is limited to the stated size cannot be seen from a result either.

{{names:edge_cases}}
## Implementation Notes

- **Work on the whole file.** The format is read from its end. A reader that starts at the front and trusts the local headers sees deleted entries, and misses that an entry is not in the directory.
- **Search for the end record** backwards. First skip the zero bytes at the end of the file, and let `t` be the offset after the last byte that is not 0. A candidate lies between `t - 65,557` (22 bytes and the longest comment) and `t - 4`. Look at every signature there, not only at the last.
- **Do not trust counts.** Check a stated count or size against the bytes that are there before you allocate memory for it. A directory entry has at least 46 bytes.
- **Overlaps.** Sort the extents by their start and compare neighbours. This keeps the check fast for many entries.
- **The CRC-32 in code** is normally done with a table of 256 values, or with processor instructions. Only the result counts.
- **DEFLATE decoders** often read ahead. To find bytes left over, ask the decoder how many input bytes it used.
- **Method 8 and `utf8` when writing.** Set `utf8` whenever the name is UTF-8 with bytes above 0x7F. Without the flag, readers take the name for code page 437 (Appendix D) or for the encoding of their system.
- **Two names.** When `unicode_path` is not null, a program may use it instead of `name`. It then has to give `check_names` the name it uses: a safe `name` says nothing about `unicode_path`. A usable Unicode Path in a local header names the same bytes (step 5, check 7).
- **What the time means.** Use `unix_mtime` when it is there; it is UTC. `dos_date` and `dos_time` have no zone and a step of 2 seconds.
- **File modes.** When the upper byte of `made_by` is 3, the upper 16 bits of `external_attributes` are the Unix mode. Take only the permission bits from it, without set-user-ID and set-group-ID. Whether an entry is a link or a directory is `kind` alone. Otherwise do not read these bits as a mode.
{{names:notes}}
- **Choices where the sources are silent or disagree:**
  - After the end record and its comment, only zero bytes may follow. libarchive pads its output with zeros when it writes to a pipe, so they are accepted. Any other byte is `NoEndRecord`: otherwise the end record of an inner archive, or bytes in a comment, could count as the end record too. The readers that were tried accept any bytes there. Vectors: `read-padding`, `read-padding-empty`, `read-err-trailing-byte`, `read-err-end-cut`, `read-comment-near-end-record`.
  - Two candidates for the end record are `BadStructure`. 4.3.1 allows one end record but does not say what a reader does with two. Python, Go, Java and Info-ZIP take the last, 7-Zip the first. Vectors: `read-err-two-end-records`, `read-err-two-end-records-padding`.
  - Bytes in front of the archive are accepted, whether the offsets count them or not, because self-extracting archives are made in both ways. Vectors: `read-prefix`, `read-prefix-counted`, `read-zip64-prefix`.
  - The directory ends where the end records begin, and its size and count must fit exactly. Go ignores the size, and Python and Java the count, in some cases. Vectors: `read-err-count-low`, `read-err-count-high`, `read-err-directory-size-short`, `read-err-directory-junk`, `read-err-gap-after-directory`.
  - The two entry counts of an end record must be equal, because there is only one disk. Most readers look at one of them. Vector: `read-err-count-here`.
  - ZIP64 end records may be present when no field needs them, but then the ordinary fields must agree with them. 4.4.1.4 speaks only of fields that are too small. Python takes the ZIP64 values, Go the ordinary ones. Vectors: `read-zip64-end-not-needed`, `read-err-zip64-disagree`, `read-err-zip64-disagree-end`.
  - The ZIP64 end record is looked for where the locator says and then right before the locator, so a prefix does no harm. Go and Java look in the first place only. Vectors: `read-zip64-prefix`, `read-err-zip64-place`.
  - A locator may state 0 disks. Several readers accept it, and it cannot mean a split archive. Go does not. Vector: `read-zip64-disk-count-zero`.
  - Any 20 bytes in front of the end record that begin with the locator's signature are a locator, also when they are the comment of the last entry. Nothing in the format tells the two apart. Vectors: `read-err-zip64-false-locator`, `round-trip-comment-locator`.
  - A ZIP64 item in an entry that needs no value from it is ignored, whatever it holds: every reader tried does so. Vector: `read-zip64-entry-not-needed`.
  - A ZIP64 item with more values than needed is accepted when the needed ones come first, because writers in wide use make it. When a value that is not needed might stand before a needed one, two readings are possible, and the answer is `BadStructure`. Vectors: `read-zip64-entry-more`, `read-err-zip64-entry-ambiguous`.
  - Two items with the ID 0x0001, 0x5455 or 0x7075 in one extra field are `BadStructure`: of two paths, Python and Info-ZIP take the last and 7-Zip the first, and of two ZIP64 items Go takes the last and others the first. Repeated items of other IDs are returned as they are. Vectors: `read-err-zip64-entry-repeated`, `read-err-extra-repeated`, `read-err-extra-repeated-time`, `read-extra-order`.
  - Up to 3 bytes after the last extra item are ignored, because alignment tools pad so. An item that runs past the end is `BadStructure`; Go and 7-Zip ignore it. Vectors: `read-extra-padding`, `read-err-extra-overrun`.
  - A local ZIP64 item must hold both sizes, as 4.5.3 says, also when only one is needed. Vectors: `read-zip64-entry-size`, `read-err-zip64-local-short`.
  - Of the local extra field only two things are judged: the ZIP64 sizes where they are needed, and a Unicode Path, because nothing else in it changes what the entry is. Vectors: `read-local-differs`, `read-local-extra-broken`, `read-err-zip64-local-no-field`, `read-zip64-local-plain-differs`.
  - A usable Unicode Path in a local header must name what the directory names, because a program that reads local headers takes its name from there. Vectors: `read-unicode-path-local`, `read-unicode-path-local-only`, `read-err-unicode-path-local`, `read-err-unicode-path-local-only`.
  - A Unicode Path in a local header that is stale or cannot be used is ignored, as 4.6.9 says. In a malformed local list the items before the broken one count, because a program can read them first. Vectors: `read-unicode-path-local-ignored`, `read-unicode-path-local-broken`, `read-err-unicode-path-local-before-broken`.
  - The local header must agree with the directory in the name, the method, the CRC-32 and the sizes. The format does not say what to do otherwise. Python compares only the name; Go and Java compare nothing. Vectors: `read-err-local-name`, `read-err-local-method`, `read-err-local-crc`, `read-err-local-csize`, `read-err-local-usize`, `read-err-local-zeros`.
  - Of the flags, the bits 0, 3, 5, 6 and 11 must agree, because they change how the entry is read. The others are hints for the decoder or have no meaning for methods 0 and 8. Vectors: `read-err-local-encrypted`, `read-err-central-encrypted`, `read-err-local-bit-3`, `read-err-central-bit-3`, `read-err-local-bit-5`, `read-err-local-bit-6`, `read-err-local-bit-11`, `read-flag-hints`.
  - With bit 3, 4.4.4 wants zeros in the local header. Values that are right are accepted, because writers leave them there; wrong ones are `HeaderMismatch`. Vectors: `read-descriptor-stated`, `read-err-descriptor-local-crc`, `read-err-descriptor-local-size`.
  - All four forms of the data descriptor are accepted for every entry, because writers do not follow 4.3.9.2 on the size of the fields. The forms with the signature are tried first, and of each pair the shorter one first, so an entry does not claim bytes it may not own. Forms of both pairs can fit only when the CRC-32 is 0x08074b50, the number of the signature. Vectors: `read-descriptor-sig64`, `read-descriptor-raw64`, `read-descriptor-empty-file`.
  - A missing or different data descriptor is `HeaderMismatch`. Most readers that use the directory do not look at it. Vectors: `read-err-descriptor-missing`, `read-err-descriptor-crc`, `read-err-descriptor-csize`, `read-err-descriptor-usize`.
  - Overlapping entries are `Overlap`. They are the means of small archives that expand without limit. Go, Java and 7-Zip read them. Vectors: `read-err-overlap-same`, `read-err-overlap-inside`, `read-err-overlap-descriptor`.
  - Bytes between the entries are allowed, because 4.3.1 allows deleting entries, and signing tools put data before the directory. Vector: `read-gaps`.
  - Bytes that are not UTF-8 under flag bit 11 are `BadStructure`, for the name and the comment. 4.4.4 demands UTF-8 but names no consequence. Go, Info-ZIP and 7-Zip accept them. Vectors: `read-err-name-not-utf8`, `read-err-name-utf8-surrogate`, `read-err-comment-not-utf8`.
  - A Unicode Path item that cannot be used gives null, whatever the reason. 4.6.9 says to ignore one with another CRC-32. Python refuses the archive when the item is too short or not UTF-8. Vectors: `read-unicode-path-ignored`, `read-unicode-path-short`.
  - `unix_mtime` is signed, as Info-ZIP's text says, so it reaches back before 1970 and ends in 2038. Go reads it as unsigned. Vector: `read-mtime-negative`.
  - Only the final `/` of the name makes a directory. The attributes are not asked, since readers differ on them. Go and libarchive also look at the Unix mode. Vector: `read-directory-by-attribute`.
  - Only host 3 has symbolic links. APPNOTE does not describe links at all; Unix writers use this form. Go also takes host 19. Vectors: `read-symlink`, `read-symlink-other-host`.
  - A directory with content is `BadStructure` (4.3.8), but compressed data that gives no content is accepted, because Java's tools have written it. Vectors: `read-err-directory-content`, `read-directories`.
  - A method 8 entry with no data and no content is accepted, because 4.3.8 forbids data for empty files. Go, Java, Info-ZIP and 7-Zip want a stream. Vector: `read-deflate-no-data`.
  - Bytes left over after the DEFLATE stream are `BadDeflate`. Python, Go and Info-ZIP ignore them. Vector: `read-err-deflate-left-over`.
  - An output that is too long is `SizeMismatch` even when the stream is broken later. Bytes left over come before an output that is too short. Vectors: `read-err-deflate-longer-then-cut`, `read-err-deflate-shorter-left-over`.
  - A stated CRC-32 of 0 is checked like any other. Go skips it. Vector: `read-err-crc-stated-zero`.
  - The version needed to extract is not looked at, because flags, methods and fields say more exactly what is needed. Python refuses values above 63. Vector: `read-version-needed`.
  - A digital signature after the last directory entry (4.3.13) is accepted and not checked. Python and Java refuse it. Vector: `read-directory-signature`, `read-err-directory-signature-size`.
  - Flag bit 5 is `UnsupportedMethod`, because a patch is not the content of the file. Bit 6 is `Encrypted`, even without bit 0. Vectors: `read-err-patched`, `read-err-encrypted-strong`.
  - `Encrypted` comes before `UnsupportedMethod`, because encrypting writers may also change the method. Vector: `read-err-encrypted-method`.
  - The structure of the whole archive is checked before any content, so a reader that only lists entries finds the same errors up to that point. Vectors: `read-err-order-structure-first`, `read-err-order-contents`, `read-err-order-overlap-first`, `read-err-order-locals`, `read-err-order-disk`.
  - `dos_time` refuses impossible values instead of carrying over, as Go does. Vectors: `dos-time-err-zero`, `dos-time-err-day-30`, `dos-time-err-leap-2100`.
  - A writer refuses names that 4.4.17.1 forbids, but not other unsafe ones, such as `../x`: those are for `check_names`. Vectors: `round-trip-err-absolute`, `round-trip-err-drive`, `round-trip-err-backslash`, `round-trip-parent-name`.
  - Refused although a writer may make them. The first is a count or a size kept modulo 2^16 or 2^32 without ZIP64 records: the true value would have to be guessed (`BadStructure`, `Truncated` or `HeaderMismatch`; vector `read-err-count-low`).
  - The second is bytes after the archive, such as a code signature: the reason is that of the first choice above (`NoEndRecord`; vector `read-err-trailing-byte`). Data in front of an archive is still accepted.
  - The third is a ZIP64 end record with extensible data behind a prefix that the offsets do not count: the record would have to be searched for (`BadStructure`; vector `read-err-zip64-prefix-extensible`).
{{names:choices}}

## References

- [PKWARE APPNOTE.TXT](https://pkware.cachefly.net/webdocs/casestudies/APPNOTE.TXT): the ZIP file format. Sections 4.3 (records), 4.4 (fields), 4.5 and 4.6 (extra fields) and Appendix D (UTF-8).
- [RFC 1951](https://www.rfc-editor.org/rfc/rfc1951.html): the DEFLATE compressed data format.
- [RFC 3629](https://www.rfc-editor.org/rfc/rfc3629.html): UTF-8.
- Info-ZIP `extrafld.txt`, part of the unzip sources: the extra field 0x5455 ("extended timestamp").

## Test Vectors

Bytes are lower-case hex. Every archive was built byte by byte from a description of its records, and each expected answer comes from the same description.

### read

`archive_hex` is the whole file. The result has the fields listed under ZipArchive.

{{vectors:read}}
### read errors

{{vectors:read-err}}
### crc32

{{vectors:crc32}}
### dos_time

{{vectors:dos-time}}
### round_trip

`entries` is a list of NewEntry objects with the fields `name_hex`, `utf8`, `method`, `dos_date`, `dos_time`, `made_by`, `external_attributes`, `extra`, `comment_hex` and `content_hex`; `comment_hex` is the archive comment. The result is that of `read`.

{{vectors:round-trip}}
### round_trip errors

{{vectors:round-trip-err}}
{{names:test_vectors}}
