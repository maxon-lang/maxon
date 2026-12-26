# zip: the spec against the readers

Written by readers_zip.py, from the vectors of make_zip.py. Expected answers come from the description each archive is built from.

Readers: Python 3.12 zipfile, Go 1.27 archive/zip, Java 21 java.util.zip (`java`: ZipFile; `java-stream`: ZipInputStream), Info-ZIP unzip 6.00,
7-Zip 23.01, libarchive 3.7.2 as Ubuntu builds it (`bsdtar`: from a file; `bsdtar-pipe`: from a pipe), BusyBox 1.36.1.
The two forms of Java and of libarchive count as one reader each. The stream forms do not see the directory, or see it last.

A reader agrees with a result when everything it can state is the same: names, contents, and for Python, Go and Java the other fields.
It agrees with an error when it refuses the archive, for whatever reason: the readers do not share our error names.
A refusal that has nothing to do with the vector is not counted: BusyBox knows no ZIP64, and ZipInputStream takes no stored entry with a descriptor.
Java's ZipFile does not check the CRC-32. `bsdtar -xO` prints zeros for the content of a link, so its listing is compared instead.

## Rules of the plan that were changed, and why

- **Bytes after the end record.** The plan: the comment ends exactly at the end of the file. Now zero bytes may follow. libarchive's writer pads
  its output to 10,240 bytes with zeros when it writes to a pipe, and every reader accepts the padding. Other bytes stay `NoEndRecord`.
- **ZIP64 item where no ordinary field is all ones.** The plan: values that disagree are `BadStructure`. No reader consults the item there
  (`read-zip64-entry-not-needed` holds wrong values and all agree), so there is one reading, and it is ignored. For the end records the rule stays:
  Python takes the ZIP64 values and Go the ordinary ones.
- **ZIP64 locator with 0 disks.** The plan: 1 in the total. 0 is accepted too: only Go and BusyBox refuse it.
- **Digital signature record (4.3.13).** The plan: the directory's size must fit exactly. The format itself puts this record inside the directory, so one
  that fills the rest exactly is accepted. Go and unzip accept it.
- **Unicode Path in a local header.** The plan: the local extra field is not judged. A usable Unicode Path there must now name what the directory
  names: it is a second name of the file. Info-ZIP's zip writes the same field in both places, and its archives with non-ASCII names are accepted
  (tried with names of two bytes a letter, also to a pipe and copied).
- **Method 8 with no data at all** for empty content is accepted: 4.3.8 forbids data for empty files. Python and libarchive accept it, the others do not.
- **round_trip has a second parameter**, the archive comment: otherwise the refusal of a comment that makes a second end record could not be tested.
- **A writer refuses** names with a leading slash, a drive letter or a backslash: 4.4.17.1 is a "MUST NOT" for them.

## Rules that were to be measured

- ZIP64 end records that no ordinary field needs: accepted by all but BusyBox when they agree; refused when they disagree.
- A non-zero value in the local header beside flag bit 3: accepted by all when right; when wrong, only libarchive refuses it.
  It must agree. Info-ZIP (to a pipe) and libarchive leave right sizes there; no writer below leaves a wrong one.
- An extra item that runs past the end: Python, Java and libarchive refuse it, Go, unzip, 7-Zip and BusyBox do not. Refused.
- The other flag bits: 0, 3, 5, 6 and 11 must agree in the two headers, because they change what is read. No writer below lets them differ.

## APPNOTE sections

Every cited section was compared word by word in 6.3.4 and 6.3.9: all exist in both. They differ only in 4.4.4 (what bit 14 is reserved for),
4.4.6 (a remark on the MS-DOS time) and in "should"/"MUST" of 4.5.1. No section that is only in 6.3.9 is cited.
For orientation: 4.4.5.1, 4.5.17 to 4.5.19 and 4.6.11 are only in 6.3.9.

## Vectors that no two readers confirm

169 of the 198 `read` vectors are confirmed by two or more readers that share no code. These are not:

| Vector | Agrees | Why it stays |
|---|---|---|
| read-err-trailing-byte | none | The plan: the end record ends the file. Every reader accepts it. The layout of 4.3.6 has nothing after the end record, and with any bytes allowed the inner end record of a stored zip would count too. Zero bytes are now allowed (see above). |
| read-err-two-end-records | busybox | 4.3.1 allows one only. Readers return different archives: no entry, or a.txt. |
| read-err-two-end-records-padding | busybox | The same with zeros after the inner record. Again some return no entry and some a.txt. |
| read-err-count-here | 7z | The two counts of a one-disk archive contradict each other (4.4.21, 4.4.22). The others look at one count. |
| read-err-extra-repeated | none | Two readings: Python and unzip show the name c, 7-Zip b, the rest a.txt. |
| read-err-extra-repeated-time | none | Go takes the last time. No reader was seen to take the first, so this rests on treating the three IDs alike. |
| read-err-comment-not-utf8 | java | 4.4.4 demands UTF-8 for the comment as for the name; the name's vector is confirmed. |
| read-err-directory-content | go | 4.3.8. The readers either drop the content without a word or return it: two readings. |
| read-err-zip64-disagree-count-here-record | unzip | 4.4.21: the count of one disk in the ZIP64 record contradicts the end record. The others look at one count. |
| read-err-zip64-local-repeated | none | Two ZIP64 items: the same case as in the directory. |
| read-err-zip64-local-broken | bsdtar | An extra list with an item that runs past the end is malformed, and here its sizes are needed. |
| read-err-zip64-entry-repeated | go | Two readings: Go takes the last item and fails on the CRC-32, the others the first. |
| read-err-zip64-local-short | java | 4.5.3: the local item MUST hold both sizes. The others read the one that is there or do not look. |
| read-err-split-directory-disk | none | 4.4.20: the directory is on another disk. No reader looks at this field. |
| read-err-split-entry | 7z | 4.4.13: the entry is on another disk. Only 7-Zip looks at this field. |
| read-err-split-zip64-end-directory | unzip | The second disk number of the end record, with ZIP64 records present. |
| read-err-split-zip64-directory | none | The same field in the ZIP64 end record. |
| read-err-unicode-path-local | none | Two names: a program that takes the name from the local header sees another than one that reads the directory. |
| read-err-unicode-path-local-before-broken | bsdtar | The same, with a broken item after the field. A program can read the field before it meets the broken item. |
| read-err-unicode-path-local-only | none | The same, where only the local header has the field. |
| read-err-descriptor-local-csize | bsdtar | The same for the compressed size. |
| read-err-local-name | python | Two readings: a reader of the stream shows b.txt, a reader of the directory a.txt. unzip warns. |
| read-err-local-bit-11 | none | The two headers give the name in two encodings. unzip warns. |
| read-err-local-bit-5 | 7z | One header says the data is a patch, the other a file. |
| read-err-local-bit-6 | 7z | One header says the data is encrypted, the other not. The same case for bit 0 is confirmed. |
| read-err-local-zeros | 7z | Two readings: unzip, BusyBox and the stream readers return an empty file, the others hello. |
| read-err-descriptor-local-crc | bsdtar | 4.4.4 wants 0 there. A wrong value tells a reader of the stream another CRC-32 than the directory. Only libarchive compares. |
| read-err-descriptor-local-size | bsdtar | The same for a size. |
| read-err-patched | python | 4.4.4, bit 5: the content is a patch. Only Python looks at the bit. |

## Other functions

- `crc32`: Python's zlib and Go's hash/crc32 against 6 vectors; differences: none.
- `dos_time`: the fields as Python's zipfile and Go's archive/zip read them; a time is invalid when Python's datetime refuses it, and when Go's time.Date moves it to another one. 15 vectors; differences: none.
- DEFLATE streams: Python's zlib and Go's compress/flate against the 10 streams of the script; differences: none.
- `round_trip`: the archives that zip_ref.py writes for the 17 vectors with a result, with sizes in the local header and with data descriptors, read by every reader and compared with the expected answer. The `InvalidEntry` vectors are rules for a writer; no reader can speak on them.

Readers that do otherwise on the archives of `round_trip`:

| Archive | Reader | What it does |
|---|---|---|
| round-trip-stored-stream | java-stream | refuses (ZipException: only DEFLATED entries can have EXT descriptor) |
| round-trip-no-content-stream | java-stream | refuses (ZipException: only DEFLATED entries can have EXT descriptor) |
| round-trip-kinds | bsdtar | content 68656c6c6f |
| round-trip-kinds-stream | java-stream | refuses (ZipException: only DEFLATED entries can have EXT descriptor) |
| round-trip-kinds-stream | bsdtar | content 68656c6c6f |
| round-trip-utf8-stream | java-stream | refuses (ZipException: only DEFLATED entries can have EXT descriptor) |
| round-trip-raw-names-stream | java-stream | refuses (ZipException: only DEFLATED entries can have EXT descriptor) |
| round-trip-extra-stream | java-stream | refuses (ZipException: only DEFLATED entries can have EXT descriptor) |
| round-trip-unicode-path-stream | java-stream | refuses (ZipException: only DEFLATED entries can have EXT descriptor) |
| round-trip-unicode-path-stream | unzip | refuses (exit 0/12 ?.txt: mismatching "local" filename (a.txt), continuing with "central" filename version error: inval) |
| round-trip-numbers-stream | java-stream | refuses (ZipException: only DEFLATED entries can have EXT descriptor) |
| round-trip-same-name-stream | java-stream | refuses (ZipException: only DEFLATED entries can have EXT descriptor) |
| round-trip-empty-name | bsdtar | refuses (exit 1/1 bsdtar: Archive entry has empty or unreadable filename ... skipping. bsdtar: Error exit delayed from ) |
| round-trip-empty-name | bsdtar-pipe | refuses (exit 1/1 bsdtar: Archive entry has empty or unreadable filename ... skipping. bsdtar: Error exit delayed from ) |
| round-trip-empty-name-stream | java-stream | refuses (ZipException: only DEFLATED entries can have EXT descriptor) |
| round-trip-empty-name-stream | bsdtar | refuses (exit 1/1 bsdtar: Archive entry has empty or unreadable filename ... skipping. bsdtar: Error exit delayed from ) |
| round-trip-empty-name-stream | bsdtar-pipe | refuses (exit 1/1 bsdtar: Archive entry has empty or unreadable filename ... skipping. bsdtar: Error exit delayed from ) |
| round-trip-parent-name-stream | java-stream | refuses (ZipException: only DEFLATED entries can have EXT descriptor) |
| round-trip-signatures-in-content-stream | java-stream | refuses (ZipException: only DEFLATED entries can have EXT descriptor) |
| round-trip-comment-locator-stream | java-stream | refuses (ZipException: only DEFLATED entries can have EXT descriptor) |
| round-trip-comment-signature | python | reads 0 entries |
| round-trip-comment-signature | go | refuses (zip: not a valid zip file) |
| round-trip-comment-signature | unzip | reads 0 entries |
| round-trip-comment-signature | bsdtar | reads 0 entries |
| round-trip-comment-signature | busybox | refuses (exit 1/1 unzip: short read) |
| round-trip-comment-signature-stream | python | reads 0 entries |
| round-trip-comment-signature-stream | go | refuses (zip: not a valid zip file) |
| round-trip-comment-signature-stream | java-stream | refuses (ZipException: only DEFLATED entries can have EXT descriptor) |
| round-trip-comment-signature-stream | unzip | reads 0 entries |
| round-trip-comment-signature-stream | bsdtar | reads 0 entries |
| round-trip-comment-signature-stream | busybox | refuses (exit 1/1 unzip: short read) |

## Archives of ordinary writers

Each was read with zip_ref.py, the implementation of the spec. The refused one is broken: its end record says that a
ZIP64 end record exists, and there is none. Python, Go, Java, unzip, 7-Zip and BusyBox refuse it too.

| Writer | Result |
|---|---|
| Python zipfile | 4 entries |
| Python zipfile, force_zip64 | 4 entries |
| Python zipfile, to a pipe | 4 entries |
| Python zipfile, to a pipe, force_zip64 | 4 entries |
| Go archive/zip | 3 entries |
| Java ZipOutputStream | 3 entries |
| jar | 7 entries |
| jar, stored | 7 entries |
| Info-ZIP zip | 5 entries |
| Info-ZIP zip -y -0 | 5 entries |
| Info-ZIP zip -fd | 5 entries |
| Info-ZIP zip -fz | 5 entries |
| Info-ZIP zip, to a pipe | 5 entries |
| Info-ZIP zip -fz, to a pipe | REFUSED: BadStructure |
| Info-ZIP zip, from a pipe | 1 entries |
| Info-ZIP zip behind a stub | 5 entries |
| Info-ZIP zip -A | 5 entries |
| Info-ZIP zip -z | 5 entries |
| Info-ZIP zip -d | 4 entries |
| 7-Zip | 5 entries |
| 7-Zip -mcu -snl | 5 entries |
| libarchive | 5 entries |
| libarchive, stored | 5 entries |
| libarchive, to a pipe | 5 entries |

## Every `read` vector on which a reader differs

| Vector | Answer | Agree | Others |
|---|---|---|---|
| read-directory-order | 2 entries | python go java unzip 7z busybox | **java-stream** name 'a'; content_hex 776f726c64; name 'b'; content_hex 68656c6c6f; **bsdtar, bsdtar-pipe** content 776f726c6468656c6c6f |
| read-deflate-no-data | 1 entries | python bsdtar bsdtar-pipe | **go** refuses (unexpected EOF); **java** refuses (EOFException: Unexpected end of ZLIB input stream); **java-stream** refuses (ZipException: invalid stored block lengths); **unzip** refuses (exit 0/2 error: invalid compressed data to inflate a.txt); **7z** refuses (exit 0/2 ERROR: Data Error : a.txt); **busybox** refuses (exit 0/1 unzip: unexpected end of file unzip: inflate error) |
| read-directory-by-attribute | 1 entries | python java java-stream unzip 7z bsdtar-pipe busybox | **go** 'd' is a Directory; **bsdtar** d is a Directory |
| read-symlink | 2 entries | python go java java-stream unzip 7z bsdtar busybox | **bsdtar-pipe** s is a File; t is a File |
| read-symlink-other-host | 2 entries | python java java-stream unzip 7z bsdtar bsdtar-pipe busybox | **go** 't' is a Symlink |
| read-name-empty | 1 entries | python go java java-stream unzip 7z busybox | **bsdtar, bsdtar-pipe** refuses (exit 1/1 bsdtar: Archive entry has empty or unreadable filename ... skipping. bsdtar: Error exit delayed from ) |
| read-unicode-path-ignored | 3 entries | go java java-stream 7z bsdtar bsdtar-pipe busybox | **python** refuses (BadZipFile: Corrupt unicode path extra field (0x7075): invalid utf-8 bytes); **unzip** name ? |
| read-unicode-path-short | 2 entries | go java java-stream unzip bsdtar bsdtar-pipe busybox | **python** refuses (BadZipFile: Corrupt unicode path extra field (0x7075)); **7z** name read-unicode-path-short |
| read-unicode-path-local-broken | 1 entries | python go java java-stream unzip 7z busybox | **bsdtar, bsdtar-pipe** refuses (exit 1/1 bsdtar: Extra data overflow: Need 6 bytes but only found 5 bytes bsdtar: Error exit delayed from prev) |
| read-mtime-negative | 1 entries | python java java-stream unzip 7z bsdtar bsdtar-pipe busybox | **go** time 4294967295 |
| read-mtime-absent | 3 entries | python go java java-stream unzip 7z bsdtar-pipe busybox | **bsdtar** refuses (exit 1/1 bsdtar: Incomplete extended time field bsdtar: Error exit delayed from previous errors.) |
| read-zip64-local-plain-differs | 1 entries | python go java java-stream unzip 7z bsdtar bsdtar-pipe | **busybox** refuses (exit 0/1 unzip: short read) |
| read-zip64-local-more | 1 entries | python go java java-stream unzip 7z bsdtar bsdtar-pipe | **busybox** refuses (exit 0/1 unzip: short read) |
| read-zip64-entry-disk | 1 entries | python go java-stream unzip 7z bsdtar bsdtar-pipe busybox | **java** refuses (ZipException: Invalid CEN header (invalid zip64 extra data field size)) |
| read-symlink-mode-bits | 1 entries | python go java java-stream unzip 7z bsdtar busybox | **bsdtar-pipe** s is a File |
| read-mode-not-link | 1 entries | python go java java-stream unzip 7z bsdtar-pipe busybox | **bsdtar** content empty |
| read-local-extra-broken | 2 entries | python go java java-stream unzip 7z busybox | **bsdtar, bsdtar-pipe** refuses (exit 1/1 bsdtar: Extra data overflow: Need 65535 bytes but only found 1 bytes bsdtar: Error exit delayed from ) |
| read-descriptor-sig64 | 2 entries | python go java unzip 7z bsdtar busybox | **java-stream** refuses (ZipException: invalid entry size (expected 0 but got 5 bytes)); **bsdtar-pipe** refuses (exit 0/1 a.txt: ZIP uncompressed data is wrong size (read 5, expected 0)\n: Unknown error -1 bsdtar: Error exi) |
| read-descriptor-raw64 | 2 entries | python go java unzip 7z bsdtar busybox | **java-stream** refuses (ZipException: invalid entry size (expected 0 but got 5 bytes)); **bsdtar-pipe** refuses (exit 0/1 a.txt: ZIP uncompressed data is wrong size (read 5, expected 0)\n: Unknown error -1 bsdtar: Error exi) |
| read-descriptor-stored | 2 entries | python go java unzip 7z bsdtar bsdtar-pipe busybox | **java-stream** refuses (ZipException: only DEFLATED entries can have EXT descriptor) |
| read-descriptor-zip64-local | 1 entries | python go java unzip 7z bsdtar bsdtar-pipe busybox | **java-stream** refuses (ZipException: invalid entry size (expected 0 but got 5 bytes)) |
| read-descriptor-empty-file | 3 entries | python go java unzip 7z bsdtar busybox | **java-stream** refuses (ZipException: only DEFLATED entries can have EXT descriptor); **bsdtar-pipe** refuses (exit 1/1 a: Truncated ZIP file data: Invalid or incomplete multibyte or wide character bsdtar: Error exit dela) |
| read-prefix | 2 entries | python go java unzip bsdtar | **java-stream** reads 0 entries; **7z** refuses (exit 2/0 hellohello); **bsdtar-pipe** refuses (exit 1/1 bsdtar: Error opening archive: Unrecognized archive format); **busybox** refuses (exit 1/1 unzip: zip flag 1 (encryption) is not supported) |
| read-prefix-counted | 2 entries | python go java unzip 7z bsdtar busybox | **java-stream** reads 0 entries; **bsdtar-pipe** refuses (exit 1/1 bsdtar: Error opening archive: Unrecognized archive format) |
| read-prefix-empty | 0 entries | python go java java-stream unzip bsdtar | **7z** refuses (exit 2/0 ); **bsdtar-pipe** refuses (exit 1/1 bsdtar: Error opening archive: Unrecognized archive format); **busybox** refuses (exit 1/1 unzip: short read) |
| read-gaps | 2 entries | python go java unzip 7z bsdtar bsdtar-pipe busybox | **java-stream** reads 0 entries |
| read-comment-signature | 1 entries | go java java-stream unzip 7z bsdtar bsdtar-pipe busybox | **python** refuses (BadZipFile: File is not a zip file) |
| read-comment-near-end-record | 1 entries | java java-stream 7z bsdtar-pipe | **python, unzip, bsdtar** reads 0 entries; **go** refuses (zip: not a valid zip file); **busybox** refuses (exit 1/1 unzip: short read) |
| read-directory-signature | 1 entries | go java-stream unzip bsdtar-pipe | **python** refuses (BadZipFile: Truncated central directory); **java** refuses (ZipException: invalid CEN header (bad header size)); **7z** refuses (exit 2/2 ERRORS: Headers Error); **bsdtar** refuses (exit 1/1 bsdtar: Invalid central directory signature bsdtar: Error exit delayed from previous errors.); **busybox** refuses (exit 1/1 unzip: short read) |
| read-zip64-disk-count-zero | 1 entries | python java java-stream unzip 7z bsdtar bsdtar-pipe | **go** refuses (zip: not a valid zip file); **busybox** refuses (exit 1/1 unzip: short read) |
| read-padding-empty | 0 entries | python go java-stream unzip 7z bsdtar bsdtar-pipe busybox | **java** refuses (ZipException: zip END header not found) |
| read-zip64-end | 2 entries | python go java java-stream unzip 7z bsdtar bsdtar-pipe | **busybox** refuses (exit 1/1 unzip: short read) |
| read-zip64-end-one-field | 1 entries | python go java java-stream unzip 7z bsdtar bsdtar-pipe | **busybox** refuses (exit 1/1 unzip: short read) |
| read-zip64-end-extensible | 1 entries | python go java java-stream unzip 7z bsdtar bsdtar-pipe | **busybox** refuses (exit 1/1 unzip: short read) |
| read-zip64-prefix | 1 entries | python unzip | **go** refuses (zip: not a valid zip file); **java** refuses (ZipException: invalid END header (bad central directory size)); **java-stream** reads 0 entries; **7z** refuses (exit 2/0 hello); **bsdtar, bsdtar-pipe** refuses (exit 1/1 bsdtar: Error opening archive: Unrecognized archive format); **busybox** refuses (exit 1/1 unzip: short read) |
| read-zip64-entry | 1 entries | python go java java-stream unzip 7z bsdtar bsdtar-pipe | **busybox** refuses (exit 1/1 unzip: short read) |
| read-zip64-entry-offset | 2 entries | python go java java-stream unzip 7z bsdtar bsdtar-pipe | **busybox** refuses (exit 1/1 unzip: short read) |
| read-zip64-entry-size | 1 entries | python go java java-stream unzip 7z bsdtar bsdtar-pipe | **busybox** refuses (exit 0/1 unzip: short read) |
| read-zip64-entry-all | 1 entries | python go java java-stream unzip 7z bsdtar bsdtar-pipe | **busybox** refuses (exit 1/1 unzip: short read) |
| read-version-needed | 1 entries | go java java-stream 7z bsdtar bsdtar-pipe busybox | **python** refuses (NotImplementedError: zip file version 10.0); **unzip** refuses (exit 0/81 ) |
| read-err-no-bytes | NoEndRecord | python go java unzip 7z busybox | **java-stream** reads no entries; **bsdtar, bsdtar-pipe** reads 0, content empty |
| read-err-end-cut | NoEndRecord | python go java unzip 7z | **java-stream** reads 'a.txt': 68656c6c6f; **bsdtar, bsdtar-pipe, busybox** reads 1, content 68656c6c6f |
| read-err-end-cut-comment | NoEndRecord | go java 7z | **python, java-stream** reads 'a.txt': 68656c6c6f; **unzip, bsdtar, bsdtar-pipe, busybox** reads 1, content 68656c6c6f |
| read-err-empty-directory-size | BadStructure | python go unzip 7z | **java, java-stream** reads no entries; **bsdtar, bsdtar-pipe, busybox** reads 0, content empty |
| read-err-trailing-byte | NoEndRecord | none | **python, go, java, java-stream** reads 'a.txt': 68656c6c6f; **unzip, 7z, bsdtar, bsdtar-pipe, busybox** reads 1, content 68656c6c6f |
| read-err-two-end-records | BadStructure | busybox | **python, go, java** reads no entries; **java-stream** reads 'a.txt': 68656c6c6f; **unzip** reads 0, content empty, with a warning; **7z, bsdtar-pipe** reads 1, content 68656c6c6f; **bsdtar** reads 0, content empty |
| read-err-two-end-records-padding | BadStructure | busybox | **python, go** reads no entries; **java, java-stream** reads 'a.txt': 68656c6c6f; **unzip** reads 0, content empty, with a warning; **7z, bsdtar-pipe** reads 1, content 68656c6c6f; **bsdtar** reads 0, content empty |
| read-err-directory-too-early | BadStructure | python go java unzip 7z busybox | **java-stream** reads 'a.txt': 68656c6c6f; **bsdtar, bsdtar-pipe** reads 1, content 68656c6c6f |
| read-err-empty-offset | BadStructure | unzip 7z busybox | **python, go, java, java-stream** reads no entries; **bsdtar, bsdtar-pipe** reads 0, content empty |
| read-err-directory-size-short | BadStructure | python java unzip 7z | **go, java-stream** reads 'a.txt': 68656c6c6f; **bsdtar** reads 0, content empty; **bsdtar-pipe, busybox** reads 1, content 68656c6c6f |
| read-err-directory-size-huge | BadStructure | python go java unzip 7z bsdtar | **java-stream** reads 'a.txt': 68656c6c6f; **bsdtar-pipe, busybox** reads 1, content 68656c6c6f |
| read-err-count-low | BadStructure | go unzip 7z | **python, java, java-stream** reads 'a.txt': 68656c6c6f, 'b': 68656c6c6f; **bsdtar, bsdtar-pipe, busybox** reads 2, content 68656c6c6f68656c6c6f |
| read-err-count-high | BadStructure | go java unzip 7z | **python, java-stream** reads 'a.txt': 68656c6c6f; **bsdtar, bsdtar-pipe, busybox** reads 1, content 68656c6c6f |
| read-err-count-here | BadStructure | 7z | **python, go, java, java-stream** reads 'a.txt': 68656c6c6f; **unzip, bsdtar, bsdtar-pipe, busybox** reads 1, content 68656c6c6f |
| read-err-directory-junk | BadStructure | python java 7z bsdtar busybox | **go, java-stream** reads 'a.txt': 68656c6c6f; **unzip** reads 1, content 68656c6c6f, with a warning; **bsdtar-pipe** reads 1, content 68656c6c6f |
| read-err-directory-signature-size | BadStructure | python java 7z bsdtar busybox | **go, java-stream** reads 'a.txt': 68656c6c6f; **unzip** reads 1, content 68656c6c6f, with a warning; **bsdtar-pipe** reads 1, content 68656c6c6f |
| read-err-gap-after-directory | BadStructure | python java unzip 7z busybox | **go, java-stream** reads 'a.txt': 68656c6c6f; **bsdtar** reads 0, content empty; **bsdtar-pipe** reads 1, content 68656c6c6f |
| read-err-central-signature | BadStructure | python go java unzip 7z | **java-stream** reads 'a.txt': 68656c6c6f; **bsdtar** reads 0, content empty; **bsdtar-pipe, busybox** reads 1, content 68656c6c6f |
| read-err-local-signature | BadStructure | python go java unzip 7z bsdtar bsdtar-pipe | **java-stream** reads no entries; **busybox** reads 1, content 68656c6c6f |
| read-err-extra-overrun | BadStructure | python java bsdtar | **go, java-stream** reads 'a.txt': 68656c6c6f; **unzip, 7z, bsdtar-pipe, busybox** reads 1, content 68656c6c6f |
| read-err-extra-repeated | BadStructure | none | **python, go, java, java-stream** reads 'a.txt': 68656c6c6f; **unzip** reads 1, content 68656c6c6f, with a warning; **7z, bsdtar, bsdtar-pipe, busybox** reads 1, content 68656c6c6f |
| read-err-extra-repeated-time | BadStructure | none | **python, go, java, java-stream** reads 'a.txt': 68656c6c6f; **unzip, 7z, bsdtar, bsdtar-pipe, busybox** reads 1, content 68656c6c6f |
| read-err-name-not-utf8 | BadStructure | python java java-stream bsdtar bsdtar-pipe | **go** reads '?': 68656c6c6f; **unzip, 7z, busybox** reads 1, content 68656c6c6f |
| read-err-name-utf8-surrogate | BadStructure | python java java-stream bsdtar bsdtar-pipe | **go** reads '???': 68656c6c6f; **unzip, 7z, busybox** reads 1, content 68656c6c6f |
| read-err-comment-not-utf8 | BadStructure | java | **python, go, java-stream** reads 'a': 68656c6c6f; **unzip, 7z, bsdtar, bsdtar-pipe, busybox** reads 1, content 68656c6c6f |
| read-err-directory-content | BadStructure | go | **python, java, java-stream** reads 'd/': 68656c6c6f; **unzip, busybox** reads 1, content 68656c6c6f; **7z, bsdtar, bsdtar-pipe** reads 1, content empty |
| read-err-zip64-no-locator | BadStructure | python go java unzip 7z | **java-stream** reads 'a.txt': 68656c6c6f; **bsdtar, bsdtar-pipe** reads 1, content 68656c6c6f; **busybox** refuses every ZIP64 end record or entry |
| read-err-zip64-no-record | BadStructure | python go java unzip 7z bsdtar | **java-stream** reads 'a.txt': 68656c6c6f; **bsdtar-pipe** reads 1, content 68656c6c6f; **busybox** refuses every ZIP64 end record or entry |
| read-err-zip64-place | BadStructure | python go java 7z | **java-stream** reads 'a.txt': 68656c6c6f; **unzip, bsdtar, bsdtar-pipe** reads 1, content 68656c6c6f; **busybox** refuses every ZIP64 end record or entry |
| read-err-zip64-record-size | BadStructure | python unzip 7z | **go, java, java-stream** reads 'a.txt': 68656c6c6f; **bsdtar, bsdtar-pipe** reads 1, content 68656c6c6f; **busybox** refuses every ZIP64 end record or entry |
| read-err-zip64-disagree | BadStructure | java unzip | **python, go, java-stream** reads 'a.txt': 68656c6c6f; **7z, bsdtar, bsdtar-pipe** reads 1, content 68656c6c6f; **busybox** reads it |
| read-err-zip64-disagree-end | BadStructure | go java unzip 7z | **python, java-stream** reads 'a.txt': 68656c6c6f; **bsdtar, bsdtar-pipe** reads 1, content 68656c6c6f; **busybox** reads it |
| read-err-zip64-disagree-count-here | BadStructure | unzip 7z | **python, go, java, java-stream** reads 'a.txt': 68656c6c6f; **bsdtar, bsdtar-pipe** reads 1, content 68656c6c6f; **busybox** reads it |
| read-err-zip64-disagree-count | BadStructure | go java unzip 7z | **python, java-stream** reads 'a.txt': 68656c6c6f; **bsdtar, bsdtar-pipe** reads 1, content 68656c6c6f; **busybox** reads it |
| read-err-zip64-disagree-size | BadStructure | java unzip 7z | **python, go, java-stream** reads 'a.txt': 68656c6c6f; **bsdtar, bsdtar-pipe** reads 1, content 68656c6c6f; **busybox** reads it |
| read-err-zip64-disagree-offset | BadStructure | go java unzip 7z | **python, java-stream** reads 'a.txt': 68656c6c6f; **bsdtar, bsdtar-pipe** reads 1, content 68656c6c6f; **busybox** refuses every ZIP64 end record or entry |
| read-err-zip64-disagree-count-here-record | BadStructure | unzip | **python, go, java, java-stream** reads 'a.txt': 68656c6c6f; **7z, bsdtar-pipe** reads 1, content 68656c6c6f; **bsdtar** reads 0, content empty; **busybox** reads it |
| read-err-zip64-disagree-count-record | BadStructure | java unzip | **python, go, java-stream** reads 'a.txt': 68656c6c6f; **7z, bsdtar-pipe** reads 1, content 68656c6c6f; **bsdtar** reads 0, content empty; **busybox** reads it |
| read-err-zip64-disagree-size-record | BadStructure | python java unzip | **go, java-stream** reads 'a.txt': 68656c6c6f; **7z, bsdtar, bsdtar-pipe** reads 1, content 68656c6c6f; **busybox** reads it |
| read-err-zip64-disagree-offset-record | BadStructure | python java unzip bsdtar | **go, java-stream** reads 'a.txt': 68656c6c6f; **7z, bsdtar-pipe** reads 1, content 68656c6c6f; **busybox** reads it |
| read-err-zip64-gap | BadStructure | python 7z | **go, java, java-stream** reads 'a.txt': 68656c6c6f; **unzip, bsdtar, bsdtar-pipe** reads 1, content 68656c6c6f; **busybox** refuses every ZIP64 end record or entry |
| read-err-zip64-place-low | BadStructure | python go java 7z | **java-stream** reads 'a.txt': 68656c6c6f; **unzip, bsdtar, bsdtar-pipe** reads 1, content 68656c6c6f; **busybox** refuses every ZIP64 end record or entry |
| read-err-zip64-place-huge | BadStructure | python go java unzip 7z | **java-stream** reads 'a.txt': 68656c6c6f; **bsdtar, bsdtar-pipe** reads 1, content 68656c6c6f; **busybox** refuses every ZIP64 end record or entry |
| read-err-zip64-prefix-extensible | BadStructure | python go java unzip 7z bsdtar bsdtar-pipe | **java-stream** reads no entries; **busybox** refuses every ZIP64 end record or entry |
| read-err-zip64-local-repeated | BadStructure | none | **python, go, java, java-stream** reads 'a.txt': 68656c6c6f; **unzip, 7z, bsdtar, bsdtar-pipe** reads 1, content 68656c6c6f; **busybox** refuses every ZIP64 end record or entry |
| read-err-zip64-local-broken | BadStructure | bsdtar bsdtar-pipe | **python, go, java, java-stream** reads 'a.txt': 68656c6c6f; **unzip, 7z** reads 1, content 68656c6c6f; **busybox** refuses every ZIP64 end record or entry |
| read-err-zip64-entry-no-field | BadStructure | go 7z bsdtar | **python, java, java-stream** reads 'a.txt': 68656c6c6f; **unzip, bsdtar-pipe** reads 1, content 68656c6c6f; **busybox** reads it |
| read-err-zip64-entry-short | BadStructure | python go 7z bsdtar | **java** reads 'a.txt': 68656c6c6f504b0102140314; **java-stream** reads 'a.txt': 68656c6c6f; **unzip** reads 1, content 68656c6c6f, with a warning; **bsdtar-pipe** reads 1, content 68656c6c6f; **busybox** reads it |
| read-err-zip64-entry-ambiguous | BadStructure | python go java 7z bsdtar | **java-stream** reads 'a.txt': 68656c6c6f; **unzip, bsdtar-pipe** reads 1, content 68656c6c6f; **busybox** reads it |
| read-err-zip64-entry-repeated | BadStructure | go | **python, java, java-stream** reads 'a.txt': 68656c6c6f; **unzip, 7z, bsdtar, bsdtar-pipe** reads 1, content 68656c6c6f; **busybox** reads it |
| read-err-zip64-local-no-field | BadStructure | java-stream unzip 7z bsdtar bsdtar-pipe | **python, go, java** reads 'a.txt': 68656c6c6f; **busybox** refuses every ZIP64 end record or entry |
| read-err-zip64-local-short | BadStructure | java-stream | **python, go, java** reads 'a.txt': 68656c6c6f; **unzip, 7z, bsdtar, bsdtar-pipe** reads 1, content 68656c6c6f; **busybox** refuses every ZIP64 end record or entry |
| read-err-zip64-false-locator | BadStructure | python unzip | **go, java, java-stream** reads 'a.txt': 68656c6c6f; **7z, bsdtar, bsdtar-pipe** reads 1, content 68656c6c6f; **busybox** reads it |
| read-err-split-disk | SplitArchive | unzip 7z | **python, go, java, java-stream** reads 'a.txt': 68656c6c6f; **bsdtar, bsdtar-pipe, busybox** reads 1, content 68656c6c6f |
| read-err-split-directory-disk | SplitArchive | none | **python, go, java, java-stream** reads 'a.txt': 68656c6c6f; **unzip, 7z, bsdtar, bsdtar-pipe, busybox** reads 1, content 68656c6c6f |
| read-err-split-entry | SplitArchive | 7z | **python, go, java, java-stream** reads 'a.txt': 68656c6c6f; **unzip, bsdtar, bsdtar-pipe, busybox** reads 1, content 68656c6c6f |
| read-err-split-entry-zip64 | SplitArchive | java 7z | **python, go, java-stream** reads 'a.txt': 68656c6c6f; **unzip, bsdtar, bsdtar-pipe** reads 1, content 68656c6c6f; **busybox** reads it |
| read-err-split-zip64-end-directory | SplitArchive | unzip | **python, go, java, java-stream** reads 'a.txt': 68656c6c6f; **7z, bsdtar, bsdtar-pipe** reads 1, content 68656c6c6f; **busybox** reads it |
| read-err-split-zip64-disks | SplitArchive | python go | **java, java-stream** reads 'a.txt': 68656c6c6f; **unzip, 7z, bsdtar, bsdtar-pipe** reads 1, content 68656c6c6f; **busybox** refuses every ZIP64 end record or entry |
| read-err-split-zip64-place | SplitArchive | python go unzip 7z | **java, java-stream** reads 'a.txt': 68656c6c6f; **bsdtar, bsdtar-pipe** reads 1, content 68656c6c6f; **busybox** refuses every ZIP64 end record or entry |
| read-err-split-zip64-record | SplitArchive | unzip 7z | **python, go, java, java-stream** reads 'a.txt': 68656c6c6f; **bsdtar, bsdtar-pipe** reads 1, content 68656c6c6f; **busybox** refuses every ZIP64 end record or entry |
| read-err-split-zip64-directory | SplitArchive | none | **python, go, java, java-stream** reads 'a.txt': 68656c6c6f; **unzip, 7z, bsdtar, bsdtar-pipe** reads 1, content 68656c6c6f; **busybox** refuses every ZIP64 end record or entry |
| read-err-split-zip64-end | SplitArchive | unzip 7z | **python, go, java, java-stream** reads 'a.txt': 68656c6c6f; **bsdtar, bsdtar-pipe** reads 1, content 68656c6c6f; **busybox** reads it |
| read-err-local-cut | Truncated | python go java unzip 7z bsdtar busybox | **java-stream** reads 'a.txt': 68656c6c6f; **bsdtar-pipe** reads 1, content 68656c6c6f |
| read-err-local-name-cut | Truncated | python go java-stream unzip 7z bsdtar bsdtar-pipe busybox | **java** reads 'a.txt': empty |
| read-err-data-past-end | Truncated | python go java-stream unzip 7z bsdtar bsdtar-pipe busybox | **java** reads 'a.txt': 68656c6c6f504b0102140314 |
| read-err-offset-overflow | Truncated | python go java unzip 7z bsdtar bsdtar-pipe | **java-stream** reads no entries; **busybox** refuses every ZIP64 end record or entry |
| read-err-size-overflow | Truncated | python go java unzip 7z bsdtar bsdtar-pipe | **java-stream** reads 'a.txt': empty; **busybox** refuses every ZIP64 end record or entry |
| read-err-local-at-directory | BadStructure | python go java unzip 7z bsdtar busybox | **java-stream** reads 'a.txt': 68656c6c6f; **bsdtar-pipe** reads 1, content 68656c6c6f |
| read-err-data-ends-at-end | Overlap | python go java-stream unzip 7z bsdtar bsdtar-pipe | **java** reads 'a.txt': 68656c6c6f504b0102140314; **busybox** reads 1, content 68656c6c6f504b01021403140000000000c42864 |
| read-err-local-name-into-directory | HeaderMismatch | python go java-stream unzip 7z bsdtar bsdtar-pipe | **java** reads 'a.txt': 0000000000; **busybox** reads 1, content 0000000000 |
| read-err-unicode-path-local | HeaderMismatch | none | **python, go, java, java-stream** reads 'a.txt': 68656c6c6f; **unzip** reads 1, content 68656c6c6f, with a warning; **7z, bsdtar, bsdtar-pipe, busybox** reads 1, content 68656c6c6f |
| read-err-unicode-path-local-before-broken | HeaderMismatch | bsdtar bsdtar-pipe | **python, go, java, java-stream** reads 'a.txt': 68656c6c6f; **unzip** reads 1, content 68656c6c6f, with a warning; **7z, busybox** reads 1, content 68656c6c6f |
| read-err-unicode-path-local-only | HeaderMismatch | none | **python, go, java, java-stream** reads 'a.txt': 68656c6c6f; **unzip** reads 1, content 68656c6c6f, with a warning; **7z, bsdtar, bsdtar-pipe, busybox** reads 1, content 68656c6c6f |
| read-err-descriptor-local-csize | HeaderMismatch | bsdtar | **python, go, java, java-stream** reads 'a.txt': 68656c6c6f; **unzip, 7z, bsdtar-pipe, busybox** reads 1, content 68656c6c6f |
| read-err-local-name | HeaderMismatch | python | **go, java** reads 'a.txt': 68656c6c6f; **java-stream** reads 'b.txt': 68656c6c6f; **unzip** reads 1, content 68656c6c6f, with a warning; **7z, bsdtar, bsdtar-pipe, busybox** reads 1, content 68656c6c6f |
| read-err-local-method | HeaderMismatch | java-stream unzip 7z bsdtar bsdtar-pipe | **python, go, java** reads 'a.txt': 68656c6c6f; **busybox** reads 1, content cb48cdc9c9 |
| read-err-local-encrypted | HeaderMismatch | java-stream 7z bsdtar bsdtar-pipe busybox | **python, go, java** reads 'a.txt': 68656c6c6f; **unzip** reads 1, content 68656c6c6f |
| read-err-central-encrypted | HeaderMismatch | python java unzip 7z | **go, java-stream** reads 'a.txt': 68656c6c6f; **bsdtar, bsdtar-pipe, busybox** reads 1, content 68656c6c6f |
| read-err-local-bit-3 | HeaderMismatch | unzip 7z bsdtar-pipe | **python, go, java** reads 'a.txt': 68656c6c6f; **java-stream** refuses every stored entry with a descriptor; **bsdtar, busybox** reads 1, content 68656c6c6f |
| read-err-central-bit-3 | HeaderMismatch | go 7z | **python, java, java-stream** reads 'a.txt': 68656c6c6f; **unzip, bsdtar, bsdtar-pipe, busybox** reads 1, content 68656c6c6f |
| read-err-local-bit-11 | HeaderMismatch | none | **python, go, java, java-stream** reads 'a.txt': 68656c6c6f; **unzip** reads 1, content 68656c6c6f, with a warning; **7z, bsdtar, bsdtar-pipe, busybox** reads 1, content 68656c6c6f |
| read-err-local-bit-5 | HeaderMismatch | 7z | **python, go, java, java-stream** reads 'a.txt': 68656c6c6f; **unzip, bsdtar, bsdtar-pipe, busybox** reads 1, content 68656c6c6f |
| read-err-local-bit-6 | HeaderMismatch | 7z | **python, go, java, java-stream** reads 'a.txt': 68656c6c6f; **unzip, bsdtar, bsdtar-pipe, busybox** reads 1, content 68656c6c6f |
| read-err-local-crc | HeaderMismatch | java-stream unzip 7z bsdtar bsdtar-pipe | **python, go, java** reads 'a.txt': 68656c6c6f; **busybox** reads 1, content 68656c6c6f |
| read-err-local-csize | HeaderMismatch | unzip 7z bsdtar bsdtar-pipe | **python, go, java, java-stream** reads 'a.txt': 68656c6c6f; **busybox** reads 1, content 68656c6c6f |
| read-err-local-usize | HeaderMismatch | java-stream 7z bsdtar bsdtar-pipe | **python, go, java** reads 'a.txt': 68656c6c6f; **unzip** reads 1, content 68656c6c6f, with a warning; **busybox** reads 1, content 68656c6c |
| read-err-local-zeros | HeaderMismatch | 7z | **python, go, java** reads 'a.txt': 68656c6c6f; **java-stream** reads 'a.txt': empty; **unzip, bsdtar-pipe, busybox** reads 1, content empty; **bsdtar** reads 1, content 68656c6c6f |
| read-err-local-zip64-size | HeaderMismatch | unzip 7z bsdtar bsdtar-pipe | **python, go, java, java-stream** reads 'a.txt': 68656c6c6f; **busybox** refuses every ZIP64 end record or entry |
| read-err-descriptor-local-crc | HeaderMismatch | bsdtar | **python, go, java, java-stream** reads 'a.txt': 68656c6c6f; **unzip, 7z, bsdtar-pipe, busybox** reads 1, content 68656c6c6f |
| read-err-descriptor-local-size | HeaderMismatch | bsdtar | **python, go, java, java-stream** reads 'a.txt': 68656c6c6f; **unzip, 7z, bsdtar-pipe, busybox** reads 1, content 68656c6c6f |
| read-err-descriptor-crc | HeaderMismatch | go java-stream bsdtar-pipe | **python, java** reads 'a.txt': 68656c6c6f; **unzip, 7z, bsdtar, busybox** reads 1, content 68656c6c6f |
| read-err-descriptor-csize | HeaderMismatch | java-stream bsdtar-pipe | **python, go, java** reads 'a.txt': 68656c6c6f; **unzip, 7z, bsdtar, busybox** reads 1, content 68656c6c6f |
| read-err-descriptor-usize | HeaderMismatch | java-stream bsdtar-pipe | **python, go, java** reads 'a.txt': 68656c6c6f; **unzip, 7z, bsdtar, busybox** reads 1, content 68656c6c6f |
| read-err-descriptor-missing | HeaderMismatch | go java-stream unzip bsdtar-pipe | **python, java** reads 'a.txt': 68656c6c6f, 'b': 68656c6c6f; **7z, bsdtar, busybox** reads 2, content 68656c6c6f68656c6c6f |
| read-err-overlap-same | Overlap | python unzip | **go, java** reads 'a.txt': 68656c6c6f, 'a.txt': 68656c6c6f; **java-stream** reads 'a.txt': 68656c6c6f; **7z, busybox** reads 2, content 68656c6c6f68656c6c6f; **bsdtar, bsdtar-pipe** reads 1, content 68656c6c6f |
| read-err-overlap-inside | Overlap | python unzip | **go, java** reads 'a': 504b0304140000000000c428, 'b': 68656c6c6f; **java-stream** reads 'a': 504b0304140000000000c428; **7z, bsdtar, busybox** reads 2, content 504b0304140000000000c428645286a610360500; **bsdtar-pipe** reads 1, content 504b0304140000000000c428645286a610360500 |
| read-err-overlap-by-one | Overlap | python go java-stream unzip 7z bsdtar bsdtar-pipe | **java** reads 'a': 68656c6c50, 'b': 68656c6c6f; **busybox** reads 2, content 68656c6c5068656c6c6f |
| read-err-overlap-directory | Overlap | python go java-stream unzip 7z bsdtar bsdtar-pipe | **java** reads 'a.txt': 68656c6c50; **busybox** reads 1, content 68656c6c50 |
| read-err-overlap-descriptor | Overlap | unzip bsdtar-pipe | **python, go, java** reads 'a.txt': 646573634ad12f67; **java-stream** refuses every stored entry with a descriptor; **7z, bsdtar, busybox** reads 1, content 646573634ad12f67 |
| read-err-encrypted-strong | Encrypted | python go java-stream unzip 7z bsdtar bsdtar-pipe | **java** reads 'a.txt': 000000000000000000000000; **busybox** reads 1, content 0000000000 |
| read-err-patched | UnsupportedMethod | python | **go, java, java-stream** reads 'a.txt': 68656c6c6f; **unzip, 7z, bsdtar, bsdtar-pipe, busybox** reads 1, content 68656c6c6f |
| read-err-deflate-left-over | BadDeflate | java-stream 7z bsdtar bsdtar-pipe | **python, go, java** reads 'a.txt': 68656c6c6f; **unzip, busybox** reads 1, content 68656c6c6f |
| read-err-deflate-no-data | BadDeflate | python go java java-stream unzip 7z busybox | **bsdtar, bsdtar-pipe** reads 1, content empty |
| read-err-stored-size | SizeMismatch | go unzip 7z bsdtar bsdtar-pipe | **python, java-stream** reads 'a.txt': 68656c6c6f; **java** reads 'a.txt': 68656c6c6f21; **busybox** reads 1, content 68656c6c6f |
| read-err-deflate-longer | SizeMismatch | go java-stream unzip 7z bsdtar bsdtar-pipe busybox | **python** reads 'a.txt': 68656c6c; **java** reads 'a.txt': 68656c6c6f |
| read-err-deflate-shorter | SizeMismatch | python go java-stream unzip 7z bsdtar bsdtar-pipe busybox | **java** reads 'a.txt': 68656c6c6f |
| read-err-deflate-size-huge | SizeMismatch | go java-stream 7z bsdtar bsdtar-pipe | **python, java** reads 'a.txt': 68656c6c6f; **unzip, busybox** reads 1, content 68656c6c6f |
| read-err-deflate-longer-then-cut | SizeMismatch | go java java-stream unzip 7z bsdtar bsdtar-pipe busybox | **python** reads 'a.txt': 6865 |
| read-err-deflate-shorter-left-over | BadDeflate | python go java-stream unzip 7z bsdtar bsdtar-pipe busybox | **java** reads 'a.txt': 68656c6c6f |
| read-err-crc | CrcMismatch | python go java-stream unzip 7z bsdtar bsdtar-pipe | **java** reads 'a.txt': 68656c6c6f; **busybox** reads 1, content 68656c6c6f |
| read-err-crc-stated-zero | CrcMismatch | python java-stream unzip 7z bsdtar bsdtar-pipe | **go, java** reads 'a.txt': 68656c6c6f; **busybox** reads 1, content 68656c6c6f |
| read-err-crc-empty | CrcMismatch | python go unzip 7z | **java, java-stream** reads 'a.txt': empty; **bsdtar, bsdtar-pipe, busybox** reads 1, content empty |
| read-err-order-structure-first | HeaderMismatch | python go java-stream unzip 7z bsdtar bsdtar-pipe | **java** reads 'a.txt': 68656c6c6f, 'b': 68656c6c6f; **busybox** reads 2, content 68656c6c6f68656c6c6f |
| read-err-order-locals | BadStructure | python go java unzip 7z bsdtar bsdtar-pipe | **java-stream** reads no entries; **busybox** reads 2, content 68656c6c6f68656c6c6f |
| read-err-order-disk | BadStructure | python java java-stream 7z bsdtar bsdtar-pipe | **go** reads '?': empty, 'b': 68656c6c6f; **unzip, busybox** reads 2, content 68656c6c6f |
