# gzip: the spec against the readers

Written by readers_gzip.py, from the vectors of make_gzip.py. Expected answers come from the description each file is built from.

Readers: Python 3.12 `gzip` (`python`: GzipFile; `python-decompress`: gzip.decompress), zlib 1.3 with windowBits 31, one member at a time with
inflateGetHeader (`zlib`), Java 21 GZIPInputStream (`java`), Go 1.27 compress/gzip (`go`: as one stream, and member by member for the fields),
GNU gzip 1.12 `gzip -dc` (`gzip`), libdeflate 1.19, one member at a time (`libdeflate`).
`python`, `python-decompress`, `zlib` and `java` inflate with zlib, so they count as one reader. Go, gzip and libdeflate have their own code.
Node was left out: it reads through zlib's own gzip code.

A reader agrees with a result when everything it can state is the same: the content, the number of members and the header fields it gives.
It agrees with an error when it refuses the input, for whatever reason: the readers do not share our error names. No reader takes a limit
(only libdeflate is told the room it has), so a reader agrees with `ContentTooLong` when it gives more content than the limit allows.

## What was measured

- **No bytes.** Only Python accepts them, as empty content.
- **Zero bytes after a member.** gzip 1.12 and both of Python's paths accept any number of zeros; Java ignores whatever follows.
  zlib, Go and libdeflate refuse them. Between two members, Python skips zeros; gzip 1.12 warns and drops the second member.
- **A later member.** Java ends without a word at a later member whose header it cannot read, also one with a wrong method, a wrong CRC16 or a cut header.
- **Reserved flag bits.** zlib, gzip and libdeflate refuse them. Both of Python's paths, Java and Go read on.
- **The header CRC.** zlib, Java, gzip and Go check it, over the bytes of the member's own header. Python and libdeflate skip it.
- **A cut trailer.** zlib judges the CRC-32 as soon as its four bytes are there, before the size has come, so for `read-err-cut-after-wrong-crc` it
  says `incorrect data check` where the spec says `Truncated`: the spec reads the trailer of 8 bytes as one piece.
- **The limit.** `gzip.decompress` gives all of the content or none, and libdeflate, which takes a member whole, gives nothing of a cut one.
  So they show no content past the limit for `read-err-limit-before-crc` (the first) and `read-err-limit-before-cut` (both).
- **Long names.** Go refuses a name or a comment of 512 bytes or more; 511 is the most it takes. The others take a name of 512 bytes and a comment of 1000.
- **libarchive pads a .tar.gz** that it writes to a pipe with zeros, so this spec refuses that file (see the table of writers).
  A file written by libarchive to a file, or by GNU tar to a pipe, is not padded.

## The size field over 4 GiB

A file of 2^32 + 5 zero bytes, made with `gzip -1`, ends with the size field `05 00 00 00`; `gzip -dc`, Go and Python's `gzip` read all 4294967301 bytes of it as a stream and accept it.

## RFC 1952

Each cited section was compared with the text of the RFC, as zlib's sources carry it (doc/rfc1952.txt).

## Bytes after the last member, and no bytes

What each reader does; "bytes" counts the content it gave. A member here is the file of the vector `read-minimal`,
with 5 bytes of content.

| Reader | no bytes at all | member, 1 zero byte | member, 512 zero bytes | member, 1 zero byte, member |
|---|---|---|---|---|
| python | accepts, 0 bytes | accepts, 5 bytes | accepts, 5 bytes | accepts, 10 bytes |
| python-decompress | accepts, 0 bytes | accepts, 5 bytes | accepts, 5 bytes | accepts, 10 bytes |
| zlib | refuses after 0 bytes (needs more input) | refuses after 5 bytes (needs more input) | refuses after 5 bytes (incorrect header check) | refuses after 5 bytes (incorrect header check) |
| java | refuses after 0 bytes (EOFException: null) | accepts, 5 bytes | accepts, 5 bytes | accepts, 5 bytes |
| go | refuses after 0 bytes (EOF) | refuses after 5 bytes (unexpected EOF) | refuses after 5 bytes (gzip: invalid header) | refuses after 5 bytes (gzip: invalid header) |
| gzip | refuses after 0 bytes (exit 1, unexpected end of file) | accepts, 5 bytes | accepts, 5 bytes | accepts, 5 bytes and warns (exit 2, decompression OK, trailing garbage ignored) |
| libdeflate | refuses after 0 bytes (LIBDEFLATE_BAD_DATA) | refuses after 5 bytes (LIBDEFLATE_BAD_DATA) | refuses after 5 bytes (LIBDEFLATE_BAD_DATA) | refuses after 5 bytes (LIBDEFLATE_BAD_DATA) |

| Reader | member, newline | member, `garbage` | member, `1f` | member, `1f 00` | member, `1f 8b` |
|---|---|---|---|---|---|
| python | refuses after 5 bytes (BadGzipFile: Not a gzipped file (b'\n')) | refuses after 5 bytes (BadGzipFile: Not a gzipped file (b'ga')) | refuses after 5 bytes (BadGzipFile: Not a gzipped file (b'\x1f')) | refuses after 5 bytes (BadGzipFile: Not a gzipped file (b'\x1f\x00')) | refuses after 5 bytes (EOFError: Compressed file ended before the end-of-stream marker was reached) |
| python-decompress | refuses after 0 bytes (BadGzipFile: Not a gzipped file (b'\n')) | refuses after 0 bytes (BadGzipFile: Not a gzipped file (b'ga')) | refuses after 0 bytes (BadGzipFile: Not a gzipped file (b'\x1f')) | refuses after 0 bytes (BadGzipFile: Not a gzipped file (b'\x1f\x00')) | refuses after 0 bytes (EOFError: Compressed file ended before the end-of-stream marker was reached) |
| zlib | refuses after 5 bytes (needs more input) | refuses after 5 bytes (incorrect header check) | refuses after 5 bytes (needs more input) | refuses after 5 bytes (incorrect header check) | refuses after 5 bytes (needs more input) |
| java | accepts, 5 bytes | accepts, 5 bytes | accepts, 5 bytes | accepts, 5 bytes | accepts, 5 bytes |
| go | refuses after 5 bytes (unexpected EOF) | refuses after 5 bytes (unexpected EOF) | refuses after 5 bytes (unexpected EOF) | refuses after 5 bytes (unexpected EOF) | refuses after 5 bytes (unexpected EOF) |
| gzip | refuses after 5 bytes (exit 1, unexpected end of file) | accepts, 5 bytes and warns (exit 2, decompression OK, trailing garbage ignored) | refuses after 5 bytes (exit 1, unexpected end of file) | accepts, 5 bytes and warns (exit 2, decompression OK, trailing garbage ignored) | refuses after 5 bytes (exit 1, unexpected end of file) |
| libdeflate | refuses after 5 bytes (LIBDEFLATE_BAD_DATA) | refuses after 5 bytes (LIBDEFLATE_BAD_DATA) | refuses after 5 bytes (LIBDEFLATE_BAD_DATA) | refuses after 5 bytes (LIBDEFLATE_BAD_DATA) | refuses after 5 bytes (LIBDEFLATE_BAD_DATA) |

## Vectors that no two readers confirm

106 of the 106 `read` vectors are confirmed by two or more readers that share no code. There is no other one.

## Header fields that one reader alone states

Only zlib and Go give the header fields (Python gives the time). Go gives neither FTEXT nor XFL, and no other reader
does, so these rest on zlib alone for the field, while the rest of each vector has more readers behind it. They stay: FTEXT and XFL
are plain bytes of the header at a fixed place (2.3.1). The `os`, `name` and `comment` rows are the two long fields that Go refuses.

| Field | Vectors where it is set and fewer than two unrelated readers give it |
|---|---|
| text | read-text-flag, read-all-flags, read-members-three-headers |
| mtime | none |
| xfl | read-xfl-slowest-unix, read-xfl-fastest-fat, read-xfl-os-unassigned, read-all-flags, read-members-three-headers |
| os | read-name-512, read-comment-long |
| extra | none |
| name | read-name-512 |
| comment | read-comment-long |

## What the readers call each error

All messages of the vectors of an error on which the reader refuses. A reader that skips a check, or judges a header only
when more bytes are there, can refuse for another reason than the spec names. No reader has an error for `ContentTooLong`;
libdeflate alone says `LIBDEFLATE_INSUFFICIENT_SPACE` when the room it was given is too small.

| Error | Reader | Messages |
|---|---|---|
| NotGzip | zlib | incorrect header check; needs more input |
| NotGzip | python | BadGzipFile: Not a gzipped file (b'\x00'); BadGzipFile: Not a gzipped file (b'\x1f\x9d'); BadGzipFile: Not a gzipped file (b'x\x9c') |
| NotGzip | java | EOFException: null; ZipException: Not in GZIP format |
| NotGzip | go | gzip: invalid header; unexpected EOF |
| NotGzip | gzip | exit 1, corrupt input.; exit 1, not in gzip format |
| NotGzip | libdeflate | LIBDEFLATE_BAD_DATA |
| UnsupportedMethod | zlib | needs more input; unknown compression method |
| UnsupportedMethod | python | BadGzipFile: Unknown compression method; EOFError: Compressed file ended before the end-of-stream marker was reached |
| UnsupportedMethod | java | ZipException: Unsupported compression method |
| UnsupportedMethod | go | gzip: invalid header; unexpected EOF |
| UnsupportedMethod | gzip | exit 1, unknown method ... -- not supported |
| UnsupportedMethod | libdeflate | LIBDEFLATE_BAD_DATA |
| ReservedFlag | zlib | unknown header flags set |
| ReservedFlag | gzip | exit 1, has flags ... -- not supported; exit 1, stdin is encrypted -- not supported |
| ReservedFlag | libdeflate | LIBDEFLATE_BAD_DATA |
| ReservedFlag | python | EOFError: Compressed file ended before the end-of-stream marker was reached |
| ReservedFlag | java | EOFException: null |
| ReservedFlag | go | unexpected EOF |
| HeaderCrcMismatch | zlib | header crc mismatch |
| HeaderCrcMismatch | java | ZipException: Corrupt GZIP header |
| HeaderCrcMismatch | go | gzip: invalid header |
| HeaderCrcMismatch | gzip | exit 1, header checksum 0x1b39 != computed checksum 0x2213; exit 1, header checksum 0x2214 != computed checksum 0x2213; exit 1, header checksum 0xb69d != computed checksum 0xf19b; exit 1, header checksum 0xc991 != computed checksum 0xc990 |
| HeaderCrcMismatch | python | error: Error -3 while decompressing data: invalid block type |
| HeaderCrcMismatch | libdeflate | LIBDEFLATE_BAD_DATA |
| BadDeflate | zlib | invalid block type; invalid distance too far back; invalid literal/length code; invalid stored block lengths; too many length or distance symbols |
| BadDeflate | python | error: Error -3 while decompressing data: invalid block type; error: Error -3 while decompressing data: invalid distance too far back; error: Error -3 while decompressing data: invalid literal/length code; error: Error -3 while decompressing data: invalid stored block lengths; error: Error -3 while decompressing data: too many length or distance symbols |
| BadDeflate | java | ZipException: invalid block type; ZipException: invalid distance too far back; ZipException: invalid literal/length code; ZipException: invalid stored block lengths; ZipException: too many length or distance symbols |
| BadDeflate | go | flate: corrupt input before offset 1; flate: corrupt input before offset 2; flate: corrupt input before offset 3; flate: corrupt input before offset 5 |
| BadDeflate | gzip | exit 1, invalid compressed data--crc error; exit 1, invalid compressed data--format violated |
| BadDeflate | libdeflate | LIBDEFLATE_BAD_DATA |
| CrcMismatch | zlib | incorrect data check |
| CrcMismatch | python | BadGzipFile: CRC check failed 0x0 != 0x3610a686; BadGzipFile: CRC check failed 0x1 != 0x0; BadGzipFile: CRC check failed 0x3610a687 != 0x3610a686; BadGzipFile: CRC check failed 0xb610a686 != 0x3610a686 |
| CrcMismatch | java | ZipException: Corrupt GZIP trailer |
| CrcMismatch | go | gzip: invalid checksum |
| CrcMismatch | gzip | exit 1, invalid compressed data--crc error; exit 1, invalid compressed data--crc error invalid compressed data--length error |
| CrcMismatch | libdeflate | LIBDEFLATE_BAD_DATA |
| SizeMismatch | zlib | incorrect length check |
| SizeMismatch | python | BadGzipFile: Incorrect length of data produced |
| SizeMismatch | java | ZipException: Corrupt GZIP trailer |
| SizeMismatch | go | gzip: invalid checksum |
| SizeMismatch | gzip | exit 1, invalid compressed data--length error |
| SizeMismatch | libdeflate | LIBDEFLATE_BAD_DATA |
| TrailingData | zlib | incorrect header check; needs more input |
| TrailingData | go | gzip: invalid header; unexpected EOF |
| TrailingData | libdeflate | LIBDEFLATE_BAD_DATA |
| TrailingData | python | BadGzipFile: Not a gzipped file (b'\n'); BadGzipFile: Not a gzipped file (b'\x1f\x00'); BadGzipFile: Not a gzipped file (b'ga') |
| TrailingData | gzip | exit 1, unexpected end of file |
| Truncated | zlib | incorrect data check; needs more input |
| Truncated | java | EOFException: Unexpected end of ZLIB input stream; EOFException: null; ZipException: Corrupt GZIP trailer |
| Truncated | go | EOF; unexpected EOF |
| Truncated | gzip | exit 1, unexpected end of file |
| Truncated | libdeflate | LIBDEFLATE_BAD_DATA |
| Truncated | python | BadGzipFile: Not a gzipped file (b'\x1f'); EOFError: Compressed file ended before the end-of-stream marker was reached |

## Other functions

- `crc32`: Python's zlib, Go's hash/crc32 and libdeflate against 8 vectors; differences: none.
- The DEFLATE streams of the script, each read alone by zlib, Go's compress/flate and libdeflate: 13 streams; differences: none.
- `round_trip`: the files that gzip_ref.py writes (one member, stored blocks) for the 7 vectors, read by every reader; differences: none.

## Files of ordinary writers

Each was read with gzip_ref.py, the implementation of the spec.

| Writer | Result |
|---|---|
| gzip -1, of a file | 1 member; set: mtime xfl os name |
| gzip -9, of a file | 1 member; set: mtime xfl os name |
| gzip -n, of a file | 1 member; set: os |
| gzip, from a pipe | 1 member; set: os |
| two gzip outputs joined | 2 members; set: mtime xfl os name |
| Python gzip.compress | 1 member; set: xfl os |
| Python GzipFile with a name | 1 member; set: mtime xfl os name |
| zlib, every optional field and the header CRC | 1 member; set: text mtime xfl os extra name comment |
| Go gzip.Writer, two members with fields | 2 members; set: mtime os extra name comment |
| Java GZIPOutputStream | 1 member; set: os |
| libdeflate | 1 member; set: os |
| GNU tar -z, to a pipe | 1 member; set: os |
| libarchive bsdtar -z, to a pipe | REFUSED: TrailingData (10131 zero bytes after the member) |
| libarchive bsdtar -z, to a file | 1 member; set: mtime os |

## Every `read` vector on which a reader differs

| Vector | Answer | Agree | Others |
|---|---|---|---|
| read-name-512 | 1 members | python python-decompress zlib java gzip libdeflate | **go** refuses (gzip: invalid header) |
| read-comment-long | 1 members | python python-decompress zlib java gzip libdeflate | **go** refuses (gzip: invalid header) |
| read-err-reserved-bit-5 | ReservedFlag | zlib gzip libdeflate | **python, python-decompress, java, go** reads 5 bytes |
| read-err-reserved-bit-6 | ReservedFlag | zlib gzip libdeflate | **python, python-decompress, java, go** reads 5 bytes |
| read-err-reserved-bit-7 | ReservedFlag | zlib gzip libdeflate | **python, python-decompress, java, go** reads 5 bytes |
| read-err-header-crc-wrong | HeaderCrcMismatch | zlib java go gzip | **python, python-decompress, libdeflate** reads 5 bytes |
| read-err-header-crc-fixed-part-only | HeaderCrcMismatch | zlib java go gzip | **python, python-decompress, libdeflate** reads 5 bytes |
| read-err-header-crc-over-earlier-member | HeaderCrcMismatch | zlib go gzip | **python, python-decompress, libdeflate** reads 10 bytes; **java** reads 5 bytes |
| read-err-trailing-zero | TrailingData | zlib go libdeflate | **python, python-decompress, java, gzip** reads 5 bytes |
| read-err-trailing-zeros-512 | TrailingData | zlib go libdeflate | **python, python-decompress, java, gzip** reads 5 bytes |
| read-err-trailing-newline | TrailingData | python python-decompress zlib go gzip libdeflate | **java** reads 5 bytes |
| read-err-trailing-wrong-second-byte | TrailingData | python python-decompress zlib go libdeflate | **java** reads 5 bytes; **gzip** reads 5 bytes, with a warning (exit 2, decompression OK, trailing garbage ignored) |
| read-err-trailing-zero-before-member | TrailingData | zlib go libdeflate | **python, python-decompress** reads 10 bytes; **java** reads 5 bytes; **gzip** reads 5 bytes, with a warning (exit 2, decompression OK, trailing garbage ignored) |
| read-err-trailing-after-two-members | TrailingData | python python-decompress zlib go libdeflate | **java** reads 10 bytes; **gzip** reads 10 bytes, with a warning (exit 2, decompression OK, trailing garbage ignored) |
| read-err-second-member-method | UnsupportedMethod | python python-decompress zlib go gzip libdeflate | **java** reads 5 bytes |
| read-err-second-member-reserved | ReservedFlag | zlib gzip libdeflate | **python, python-decompress, java, go** reads 10 bytes |
| read-err-empty-input | Truncated | zlib java go gzip libdeflate | **python, python-decompress** reads 0 bytes |
| read-err-cut-second-member-after-id1 | Truncated | python python-decompress zlib go gzip libdeflate | **java** reads 5 bytes |
| read-err-cut-second-member-after-id2 | Truncated | python python-decompress zlib go gzip libdeflate | **java** reads 5 bytes |
| read-err-limit-before-crc | ContentTooLong | python zlib java go gzip libdeflate | **python-decompress** refuses (BadGzipFile: CRC check failed) |
| read-err-limit-before-cut | ContentTooLong | python zlib java go gzip | **python-decompress** refuses (EOFError: Compressed file ended before the end-of-stream marker was reached); **libdeflate** refuses (LIBDEFLATE_BAD_DATA) |
