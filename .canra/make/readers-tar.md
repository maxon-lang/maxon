# Readers against the tar spec

Written by `readers_tar.py`: the text before the counts is by hand, the rest is measured. Working paper, not published.

**Readers.** Python 3.12.3 `tarfile`; Go 1.27.5 `archive/tar` (`readtar/main.go`); GNU tar 1.35; libarchive 3.7.2, Ubuntu's unchanged library; BusyBox 1.36.1; 7-Zip 23.01.
No two share code.

**Work directory.** The script takes the environment variable `S`, a directory outside the tree. Before a run it must hold `sources/plain-libarchive`: a plain, unchanged build of libarchive, unpacked so that the library is `x/usr/lib/x86_64-linux-gnu/libarchive.so.13` below it. The script calls that library, and `bsdtar` run by hand uses it through `LD_LIBRARY_PATH`. The script writes its builds and temporary files to `tar-work` under `S`.

- Python is driven one header at a time, through `TarInfo.fromtarfile`. `TarFile.next` hides an error after the first entry.
- libarchive is called as a library (`archive_read_next_header`, `archive_read_data`), so all fields and contents are seen. It is what `bsdtar` uses. A warning is not a refusal.
- GNU tar and BusyBox are listed, and their contents go to a pipe (`-xO`). GNU tar's listing is wrong for a fraction of a time before 1970, so that is not compared.
- A line that GNU tar marks `--Volume Header--` is not counted as an entry.
- 7-Zip and BusyBox show few fields. An odd name can make their listing unreadable.
- For an error, a reader agrees when it refuses, whatever its reason. It agrees on a value only as far as it states it: Go, GNU tar and libarchive keep nine digits of a time, Python a floating-point number.
- `parse_number` vectors of 8 and 12 bytes are put in the fields `uid` and `mtime` of a second entry. `pax_record` vectors are compared with the bytes that Go and Python write.
- `round_trip` vectors: the archive that the writer of `tar_ref.py` makes is given to the readers.
- `check_names` has no reader; `check_tar.py` runs `check_names_ref.py` on its vectors.

## Rules of the design that were changed

1. **A NUL in a PAX value** was to be `BadExtendedHeader`. POSIX decides it: "NULs shall not delimit values; all characters within the value field shall be considered data". It is returned, `check_names` flags it, and a writer refuses it. `pax-nul`, `t-nul-in-name`.
2. **A header number that a PAX record replaces** was to be judged. POSIX: pax "shall ignore the contents of that header block field". It is not read. libarchive agrees, 7-Zip for uid and gid. `pax-replaces-junk`, `pax-replaces-size`.
3. **Other fields of an extension header** were to be judged. POSIX: they "are not meaningful". Only its size is. GNU tar and libarchive agree. `pax-header-fields`.
4. **What follows a number and a NUL** was to be `BadNumber`. The four readers that show the number (Python, Go, GNU tar, libarchive) ignore it and give the same one, and the other two do not refuse. (libarchive refuses it in the first header only; Go refuses it when a space comes before the NUL.) It is ignored. `n-digit-after-nul`, `n-junk-after-nul`. A NUL before the digits stays an error: 420 or 0.
5. **A global header with no entry after it** was to be `BadExtendedHeader`. `git archive` of an empty commit writes exactly that, and only Python refuses it. It is accepted. `global-only`. For `x`, `L` and `K` the rule stands.
6. **A size on a symbolic link, device or fifo** in the header is ignored: POSIX says that no data records follow, and five of six readers find the next header (`size-ignored`). `BadSize` is kept for a PAX size there, where three readers skip data and three do not, for a hard link, and for a directory by its trailing slash.
7. **A GNU volume label** (`V`) was to be `Unsupported`. It is no entry and says nothing about one, and `tar --format=gnu --label` writes it in ordinary archives. It is skipped. In such an archive made by GNU tar 1.35 the header has no magic: libarchive and GNU tar pass over it, Python, Go and 7-Zip return an empty file, BusyBox refuses. `tar --format=posix --label` writes a global record `GNU.volume.label` instead, which all six ignore. `label`, `label-global-keyword`.
8. **Extension headers before a label** do not carry over past it, so they are `BadExtendedHeader`. All six readers give an `x` or `L` header to the label; libarchive and BusyBox carry a `K` header over to the next entry. `label-after-pax`, `label-after-long-name`, `label-after-long-link`.
9. **Continued volumes in the pax format** were not named. GNU tar 1.35 (`--format=posix -M`) begins volume 2 with a `g` header of `GNU.volume.filename`, `size` and `offset`, then a File with the rest of the content, which read as a sound file. The `GNU.volume.` records other than `label` are `Unsupported`. `volume-continued`, `volume-size`.
10. **Types `A` and `E`** (Solaris access control lists and attributes) were unknown types, so File. Their content is not that of the file they name. `Unsupported`, like `X`. `type-a`, `type-e`. Other unknown types stay File.
11. **A writer** refused a name ending in `/` for a File only. It refuses it for every kind but Directory, and writes no `g` header. `t-symlink-slash`.

## Rules that were to be measured

- Version after `ustar` NUL: nobody checks it. Accepted.
- Base-256 first bytes other than 80 and ff: Python and GNU tar refuse. Go and libarchive read them, with the same value (libarchive not in the first header). `BadNumber`.
- A trailing slash: type 0 is a directory for GNU tar, libarchive and 7-Zip, a file for Python, Go and BusyBox; type NUL a directory for all but BusyBox; type 7 a file for all but libarchive. Directory for 0 and NUL.
- Unknown types: POSIX has a "shall" (read as a regular file), and five of six readers do it. File.
- An empty PAX value: POSIX has it delete the field. Empty for the four texts; an error for the four numbers, where nothing says what is left and three answers exist.
- `x` after `x`, `L` after `L`, `L` beside a `path` record: readers differ on the winner. `BadExtendedHeader`. `x`, `g`, entry: POSIX applies both, and Python, GNU tar and BusyBox do. Accepted.
- An empty `L` or `K`: four readers take the empty text. Accepted as empty.
- Leading zeros in a record's length, and an extended header with no records: all six accept them. Accepted.

## Counts

| Group | Vectors | Two or more readers agree |
|---|---|---|
| read | 84 | 77 |
| read errors | 107 | 74 |
| parse_number | 26 | 19 |
| checksum | 5 | 0 |
| pax_record | 14 | 10 |
| round_trip | 16 | 16 |
| round_trip errors | 28 | 0 |

## Vectors that no two readers confirm

- `read-050` (`pax-nul`); agrees: Python. POSIX, pax Extended Header: NULs shall not delimit values, all characters are data. GNU tar and libarchive cut, Go refuses.
- `read-053` (`pax-replaces-size`); agrees: libarchive. POSIX, pax Extended Header: pax shall ignore the contents of an overridden field. For uid and gid 7-Zip agrees too.
- `read-063` (`global-size`); agrees: GNU tar. POSIX, pax Header Block: a global value shall affect all subsequent files. Go, libarchive, BusyBox and 7-Zip ignore global records; Python takes the size for the content but not for the position. With an x header in between, Python agrees (global-size-own).
- `read-076` (`label-fields`); agrees: 7-Zip. A label is no entry, so only its checksum and size are judged. Python, Go and BusyBox read it as a file and refuse its numbers; GNU tar and libarchive refuse too.
- `read-077` (`label-global-size`); agrees: libarchive. A record describes entries, and a label is none. libarchive ignores all global records. Python, Go and 7-Zip return the label as a file of 5 bytes; GNU tar skips five bytes that are not there.
- `read-079` (`symlink-size-record-over-bad-field`); agrees: libarchive. POSIX, as pax-replaces-size: an overridden field is ignored. libarchive agrees; Python, Go, GNU tar and BusyBox still refuse the field, and 7-Zip skips the next header.
- `read-081` (`label-keeps-global`); agrees: GNU tar. A label is no entry, so a global record still applies after it. GNU tar agrees; libarchive ignores all global records, and Python, Go and 7-Zip return the label as a file.
- `read-err-009` (`lone-zero`); agrees: Go. The archive has two readings: Python, GNU tar, libarchive and 7-Zip stop, BusyBox reads on.
- `read-err-010` (`lone-zero-first`); agrees: Go. As lone-zero.
- `read-err-038` (`record-nul-padding`); agrees: Go. Two readings: four readers use the records before the NULs, libarchive drops them all.
- `read-err-046` (`value-uid-plus`); agrees: GNU tar. POSIX: a decimal number using digits. 7-Zip and libarchive do not take the value 5 either, but do not stop.
- `read-err-047` (`value-mtime-empty`); agrees: GNU tar. POSIX does not say what time is left. Python and libarchive take 0, Go the header's time, GNU tar reports an error.
- `read-err-051` (`value-mtime-below`); agrees: GNU tar. The limit of the signed 64-bit range. Go's result wraps around to a time in the far future.
- `read-err-052` (`value-not-last`); agrees: GNU tar. Chosen: every record is judged. The other readers judge the last value only.
- `read-err-057` (`pax-twice`); agrees: none. The readers disagree on which one counts (table below), so the archive has two readings. POSIX has one optional extended header for a file.
- `read-err-058` (`long-name-twice`); agrees: none. The readers disagree on which one counts (table below), so the archive has two readings.
- `read-err-059` (`long-name-and-path`); agrees: none. The readers disagree on which one counts (table below), so the archive has two readings.
- `read-err-060` (`path-and-long-name`); agrees: none. The readers disagree on which one counts (table below), so the archive has two readings.
- `read-err-061` (`global-path-and-long-name`); agrees: none. The readers disagree on which one counts (table below), so the archive has two readings.
- `read-err-064` (`hard-link-size`); agrees: none. All readers assume that no content follows. POSIX (pax Header Block) allows content here, and nothing in the archive says which it is; with content, five of six readers lose their place (hard-link-content).
- `read-err-065` (`pax-size-symlink`); agrees: none. Two readings: Python, Go and BusyBox find the entry b, GNU tar, libarchive and 7-Zip skip it.
- `read-err-067` (`pax-size-fifo`); agrees: none. As pax-size-symlink, with a global record.
- `read-err-068` (`slash-content`); agrees: libarchive. Two readings: libarchive takes a directory without content and loses its place; the others skip the content.
- `read-err-069` (`slash-nul-content`); agrees: BusyBox. Two readings: Python, Go and libarchive find the entry b, GNU tar and 7-Zip skip it. BusyBox refuses the old format.
- `read-err-070` (`size-rule-before-cut`); agrees: 7-Zip. The order of two errors, which no reader states.
- `read-err-073` (`label-size`); agrees: libarchive. Two readings: libarchive takes the content for the next header, the other readers skip it.
- `read-err-074` (`type-d`); agrees: BusyBox. Refused by name: the content is a list of names. GNU tar and libarchive make it a directory, the others a file.
- `read-err-075` (`type-n`); agrees: BusyBox. Refused by name: the content is a list of renamings. The others return a file.
- `read-err-079` (`sparse-version-1`); agrees: none. The archive is a small, sound sparse file. Four readers rebuild it, 7-Zip and BusyBox return the map as content.
- `read-err-082` (`label-after-pax`); agrees: BusyBox. BusyBox refuses only because this label has no magic. No reader refuses the order: each gives the header to the label, so the entry after it is read without it.
- `read-err-083` (`label-after-long-name`); agrees: BusyBox. As label-after-pax.
- `read-err-084` (`label-after-long-link`); agrees: BusyBox. As label-after-pax, except that libarchive carries the target over to the next entry, and BusyBox does so after a label with a magic value.
- `read-err-086` (`volume-continued`); agrees: none. Chosen: refused by name. All six return the rest of a continued file as a whole file when they read this volume alone.
- `read-err-087` (`volume-size`); agrees: none. As volume-continued: all six ignore the record.
- `read-err-088` (`type-a`); agrees: BusyBox. Refused by name: the content is the access control list of the file the header names. libarchive takes it as data of the next entry, BusyBox refuses, the others return a file.
- `read-err-089` (`type-e`); agrees: BusyBox. Refused by name: the content is attributes of a file. Only BusyBox refuses; the others return a file.
- `read-err-092` (`dup-k`); agrees: none. The readers disagree on which one counts (table below), so the archive has two readings.
- `read-err-093` (`k-global-linkpath`); agrees: none. The readers disagree on which one counts (table below), so the archive has two readings.
- `read-err-100` (`global-bad-value`); agrees: GNU tar. A global record is judged like any record. GNU tar agrees; the others ignore the record or all global records.
- `read-err-101` (`global-sparse`); agrees: none. A sparse record is refused in a global header too. No reader does.
- `parse-number-010` (`n-no-bytes`); agrees: none. The rule for blank fields, for a field without bytes. Python's function needs one byte.
- `parse-number-011` (`n-octal-max`); agrees: Python. A header has no number field of this length, so only Python's own function could be asked. The value is arithmetic.
- `parse-number-016` (`n-binary-one-byte`); agrees: Python. A header has no number field of this length, so only Python's own function could be asked. The value is arithmetic.
- `parse-number-020` (`n-nul-first`); agrees: none. Two readings: Go and GNU tar give 420, Python and libarchive 0.
- `parse-number-021` (`n-tab`); agrees: Go. POSIX: octal digits, filled with zeros. Spaces are old practice, tabs are not. Go refuses; the others skip a tab.
- `parse-number-022` (`n-octal-overflow`); agrees: none. A header has no number field of this length, so only Python's own function could be asked. The value is arithmetic.
- `parse-number-026` (`n-ff-alone`); agrees: Python. A header has no number field of this length, so only Python's own function could be asked. The value is arithmetic.
- `checksum-001` (`c-zero`); agrees: Python. Python's own function gives both sums. No other reader shows its sums, but the vectors signed-checksum and all sound archives confirm both in two or more readers.
- `checksum-002` (`c-ascii`); agrees: Python. Python's own function gives both sums. No other reader shows its sums, but the vectors signed-checksum and all sound archives confirm both in two or more readers.
- `checksum-003` (`c-high-bytes`); agrees: Python. Python's own function gives both sums. No other reader shows its sums, but the vectors signed-checksum and all sound archives confirm both in two or more readers.
- `checksum-004` (`c-field-ignored`); agrees: Python. Python's own function gives both sums. No other reader shows its sums, but the vectors signed-checksum and all sound archives confirm both in two or more readers.
- `checksum-005` (`c-all-ff`); agrees: Python. Python's own function gives both sums. No other reader shows its sums, but the vectors signed-checksum and all sound archives confirm both in two or more readers.
- `pax-record-011` (`r-bytes`); agrees: Go. Go writes the same bytes. Python adds a hdrcharset record for a value that is not UTF-8.
- `pax-record-012` (`r-no-key`); agrees: Go. Go's writer refuses. Python's writer checks nothing.
- `pax-record-013` (`r-equals-in-key`); agrees: Go. As r-no-key. POSIX: a keyword shall not include an equals sign.
- `pax-record-014` (`r-equals-last`); agrees: Go. As r-equals-in-key.
- `round-trip-err-001` (`t-empty-name`); agrees: none. A rule for writers. No reader can state it; other writers were not asked.
- `round-trip-err-002` (`t-nul-in-name`); agrees: none. A rule for writers. No reader can state it; other writers were not asked.
- `round-trip-err-003` (`t-nul-in-target`); agrees: none. A rule for writers. No reader can state it; other writers were not asked.
- `round-trip-err-004` (`t-nul-in-uname`); agrees: none. A rule for writers. No reader can state it; other writers were not asked.
- `round-trip-err-005` (`t-file-slash`); agrees: none. A rule for writers. No reader can state it; other writers were not asked.
- `round-trip-err-006` (`t-no-target`); agrees: none. A rule for writers. No reader can state it; other writers were not asked.
- `round-trip-err-007` (`t-empty-target`); agrees: none. A rule for writers. No reader can state it; other writers were not asked.
- `round-trip-err-008` (`t-target-of-file`); agrees: none. A rule for writers. No reader can state it; other writers were not asked.
- `round-trip-err-009` (`t-no-content`); agrees: none. A rule for writers. No reader can state it; other writers were not asked.
- `round-trip-err-010` (`t-content-of-directory`); agrees: none. A rule for writers. No reader can state it; other writers were not asked.
- `round-trip-err-011` (`t-mode-4096`); agrees: none. A rule for writers. No reader can state it; other writers were not asked.
- `round-trip-err-012` (`t-uid-overflow`); agrees: none. A rule for writers. No reader can state it; other writers were not asked.
- `round-trip-err-013` (`t-mtime-text`); agrees: none. A rule for writers. No reader can state it; other writers were not asked.
- `round-trip-err-014` (`t-mtime-overflow`); agrees: none. A rule for writers. No reader can state it; other writers were not asked.
- `round-trip-err-015` (`t-device-of-file`); agrees: none. A rule for writers. No reader can state it; other writers were not asked.
- `round-trip-err-016` (`t-no-device`); agrees: none. A rule for writers. No reader can state it; other writers were not asked.
- `round-trip-err-017` (`t-device-overflow`); agrees: none. A rule for writers. No reader can state it; other writers were not asked.
- `round-trip-err-018` (`t-symlink-slash`); agrees: none. A rule for writers. No reader can state it; other writers were not asked.
- `round-trip-err-019` (`t-nul-in-gname`); agrees: none. A rule for writers. No reader can state it; other writers were not asked.
- `round-trip-err-020` (`t-symlink-null`); agrees: none. A rule for writers. No reader can state it; other writers were not asked.
- `round-trip-err-021` (`t-gid-overflow`); agrees: none. A rule for writers. No reader can state it; other writers were not asked.
- `round-trip-err-022` (`t-mode-negative`); agrees: none. A rule for writers. No reader can state it; other writers were not asked.
- `round-trip-err-023` (`t-no-major`); agrees: none. A rule for writers. No reader can state it; other writers were not asked.
- `round-trip-err-024` (`t-major-of-file`); agrees: none. A rule for writers. No reader can state it; other writers were not asked.
- `round-trip-err-025` (`t-minor-of-file`); agrees: none. A rule for writers. No reader can state it; other writers were not asked.
- `round-trip-err-026` (`t-major-negative`); agrees: none. A rule for writers. No reader can state it; other writers were not asked.
- `round-trip-err-027` (`t-minor-negative`); agrees: none. A rule for writers. No reader can state it; other writers were not asked.
- `round-trip-err-028` (`t-minor-overflow`); agrees: none. A rule for writers. No reader can state it; other writers were not asked.

## Where a reader differs from the answer

`=` agrees, `-` was not asked or states nothing about it. A cell says the first thing that differs.

| Vector | Answer | Python | Go | GNU tar | libarchive | BusyBox | 7-Zip |
|---|---|---|---|---|---|---|---|
| `read-002` empty | no entries | = | = | refuses: This does not look like a tar archive | = | refuses: tar: short read | refuses: Errors: 1 |
| `read-005` end-none | File `a` | = | = | = | = | = | refuses: Unexpected end of archive |
| `read-010` size-513 | File `f`, File `b` | = | = | = | = | = | refuses: Unexpected end of archive |
| `read-011` zero-content | File `f`, File `b` | = | = | = | = | = | refuses: Unexpected end of archive |
| `read-015` unknown-types | File `e`, File `z`, File `b` | = | = | = | = | refuses: tar: unknown typeflag: 0x38 | = |
| `read-016` slash-0 | Directory `d/`, File `b` | `d/`: File | `d/`: File | = | = | `d/`: File | = |
| `read-017` slash-nul | Directory `d/`, File `b` | = | = | = | = | refuses: tar: invalid tar magic | = |
| `read-018` slash-7 | File `d/`, File `b` | = | = | other contents | refuses: Damaged tar archive | = | = |
| `read-019` slash-final-name | File `f`, Directory `d/` | `d/`: File | = | = | = | `d/`: File | refuses: Unexpected end of archive |
| `read-021` size-ignored | Symlink `s`, CharDevice `c`, BlockDevice `k`, Fifo `p`, File `b` | = | = | = | = | = | reads 3 entries, not 5 |
| `read-023` bytes-after-nul | File `p/n` | = | = | = | = | HardLink | = |
| `read-024` prefix-slash | File `p//n` | = | = | = | name `p/n` | name `p/n` | = |
| `read-025` empty-name | File empty, File `b` | = | = | = | = | reads 1 entries, not 2 | = |
| `read-026` name-bytes | File `\xff\xe9 \n`, File `../../C:\\x` | = | = | = | = | cannot be told from its listing | cannot be told from its listing |
| `read-028` gnu-magic | File `n` | name `14523770742/n` | = | = | = | name `14523770742/n` | name `14523770742/n` |
| `read-029` old-format | File `n`, CharDevice `c` | `n`: name `p/n` | = | = | = | refuses: tar: invalid tar magic | = |
| `read-030` magic-near | File `n`, File `o` | `n`: name `p/n` | = | = | `n`: name `p/n` | `n`: name `p/n` | `n`: name `p/n` |
| `read-031` spaces | File `n`, File `b` | = | = | = | = | refuses: tar: invalid tar magic | = |
| `read-032` blank-numbers | File `n`, File `b` | = | = | refuses: Blanks in header where numeric uid_t value expected | = | = | = |
| `read-033` base-256 | File `n`, File `b` | = | = | refuses: Archive value -2 is out of gid_t range 0..4294967295 | = | = | = |
| `read-035` mode-bits | File `n`, File `o` | `n`: mode 35309 | `n`: mode 35309 | = | = | = | refuses: Headers Error |
| `read-036` device-numbers | CharDevice `c` | = | = | = | = | = | refuses: Errors: 1 |
| `read-037` device-field-of-file | File `a`, File `n` | refuses: InvalidHeaderError: invalid header | refuses: invalid tar header | = | = | refuses: tar: corrupted octal value in tar header | refuses: Headers Error |
| `read-038` signed-checksum | File `\xe9\xff\x80`, File `b` | = | = | = | = | refuses: tar: invalid tar header checksum | = |
| `read-041` pax-bytes | File `\xc3\xa9\xe4\xb8\xad`, File `\xff\xe9` | = | = | = | = | = | refuses: Unexpected end of archive |
| `read-042` pax-size-larger | File `f`, File `b` | = | = | = | = | reads 3 entries, not 2 | refuses: Unexpected end of archive |
| `read-043` pax-size-smaller | File `f`, File `b` | = | = | = | = | reads 1 entries, not 2 | = |
| `read-044` pax-size-zero | File `f`, File `b` | = | = | = | = | reads 1 entries, not 2 | = |
| `read-046` pax-ignored | File `a` | = | refuses: invalid tar header | refuses: Malformed extended header: invalid atime=zzz | = | = | = |
| `read-047` pax-value | File `a=b\n9 c=d\n` | = | = | = | = | cannot be told from its listing | cannot be told from its listing |
| `read-048` pax-length-forms | File `one`, File `o` | = | = | = | = | = | refuses: Unexpected end of archive |
| `read-050` pax-nul | Symlink `a\x00b` | = | refuses: invalid tar header | name `a` | name `a` | cannot be told from its listing | cannot be told from its listing |
| `read-051` pax-empty-values | Symlink empty | = | name `n` | name `n` | name `n` | = | = |
| `read-052` pax-replaces-junk | File `n` | refuses: SubsequentHeaderError: invalid header | refuses: invalid tar header | refuses: Archive contains 'junk' where numeric uid_t value expected | = | refuses: tar: corrupted octal value in tar header | = |
| `read-053` pax-replaces-size | File `n`, File `b` | refuses: SubsequentHeaderError: invalid header | refuses: invalid tar header | refuses: Archive contains 'junk' where numeric off_t value expected | = | refuses: tar: corrupted octal value in tar header | reads 1 entries, not 2 |
| `read-054` pax-header-fields | File `a`, File `p` | refuses: InvalidHeaderError: invalid header | refuses: invalid tar header | = | = | refuses: tar: corrupted octal value in tar header | refuses: Headers Error |
| `read-055` pax-times | File `n`, File `o` | = | = | `o`: mtime 0.25 | `n`: mtime -0.5 | = | refuses: Unexpected end of archive |
| `read-056` pax-time-forms | File `n`, File `o` | = | = | = | = | = | refuses: Unexpected end of archive |
| `read-058` pax-time-limits | File `n`, File `o` | = | = | = | `o`: mtime -9223372036854775807 | = | refuses: Unexpected end of archive |
| `read-059` pax-id-limits | File `n` | = | = | refuses: Extended header uid=9223372036854775807 is out of range 0..4294967295 | = | = | = |
| `read-060` global | File `n`, File `o`, File `p` | = | `n`: uname `u` | = | `n`: uname `u` | = | refuses: Unexpected end of archive |
| `read-061` global-per-key | File `n` | = | uname empty | = | uname empty | = | = |
| `read-062` global-empty | File `n`, File `o` | = | `n`: uname `u` | = | `n`: uname `u` | = | = |
| `read-063` global-size | File `n`, File `o` | refuses: InvalidHeaderError: bad checksum | refuses: invalid tar header | = | refuses: Damaged tar archive | refuses: tar: invalid tar magic | refuses: Headers Error |
| `read-064` global-size-own | File `longer` | = | refuses: invalid tar header | = | refuses: Damaged tar archive | refuses: tar: invalid tar magic | refuses: Headers Error |
| `read-065` local-global-entry | File `p`, File `b` | = | `p`: name `n` | = | `p`: uname empty | = | refuses: Unexpected end of archive |
| `read-066` global-only | no entries | refuses: SubsequentHeaderError: end of file header | = | = | = | = | = |
| `read-070` long-no-nul | File `lng`, File `one` | = | = | = | = | = | refuses: Unexpected end of archive |
| `read-071` long-empty | File empty, Symlink `s` | = | empty: name `n` | = | = | = | refuses: Unexpected end of archive |
| `read-072` long-link-of-file | File `a`, File `b` | = | = | = | = | `a`: HardLink | = |
| `read-073` long-and-pax | File `lng`, File `b` | = | = | = | = | refuses: tar: invalid tar magic | = |
| `read-074` label | File `a` | reads 2 entries, not 1 | reads 2 entries, not 1 | = | = | refuses: tar: invalid tar magic | reads 2 entries, not 1 |
| `read-075` label-alone | no entries | reads 1 entries, not 0 | reads 1 entries, not 0 | = | = | refuses: tar: invalid tar magic | reads 1 entries, not 0 |
| `read-076` label-fields | File `a` | refuses: InvalidHeaderError: invalid header | refuses: invalid tar header | refuses: Archive contains 'junk' where numeric mode_t value expected | refuses: Unrecognized archive format | refuses: tar: corrupted octal value in tar header | = |
| `read-077` label-global-size | File `a` | reads 2 entries, not 1 | reads 2 entries, not 1 | refuses: Skipping to next header | = | refuses: tar: invalid tar magic | reads 2 entries, not 1 |
| `read-079` symlink-size-record-over-bad-field | Symlink `s`, File `b` | refuses: SubsequentHeaderError: invalid header | refuses: invalid tar header | refuses: Archive contains 'xxxxxxxxxxxx' where numeric off_t value expected | = | refuses: tar: corrupted octal value in tar header | reads 1 entries, not 2 |
| `read-080` old-format-pax-uname | File `n` | = | = | = | = | refuses: tar: invalid tar magic | = |
| `read-081` label-keeps-global | File `n` | reads 2 entries, not 1 | reads 2 entries, not 1 | = | uname empty | refuses: tar: invalid tar magic | reads 2 entries, not 1 |
| `read-083` dirname-record-0 | Directory `d/`, File `b` | `d/`: File | `d/`: File | = | = | reads 1 entries, not 2 | = |
| `read-084` unknown-type-slash | File `d/`, File `b` | = | = | = | refuses: Damaged tar archive | refuses: tar: unknown typeflag: 0x5a | = |
| `read-err-001` cut-1 | `Truncated` | = | = | reads `a` | = | = | = |
| `read-err-002` cut-511 | `Truncated` | = | = | reads `a` | = | = | = |
| `read-err-004` cut-padding | `Truncated` | = | reads `a` | = | = | reads `a` | = |
| `read-err-005` cut-zero-block | `Truncated` | reads `a` | = | reads `a` | reads `a` | = | reads `a` |
| `read-err-008` cut-after-pax | `Truncated` | = | = | reads no entries | = | = | = |
| `read-err-009` lone-zero | `LoneZeroBlock` | reads `a` | = | reads `a` | reads `a` | reads `a`, `b` | reads `a` |
| `read-err-010` lone-zero-first | `LoneZeroBlock` | reads no entries | = | reads no entries | reads no entries | reads `a` | reads no entries |
| `read-err-014` sum-base-256 | `BadChecksum` | reads `b` | = | = | = | reads `b` | = |
| `read-err-015` nearly-zero | `BadChecksum` | = | = | = | = | reads `a` | = |
| `read-err-018` number-sign | `BadNumber` | reads `n` | = | = | = | reads `n` | reads `n` |
| `read-err-021` number-mtime-overflow | `BadNumber` | reads `n` | = | = | reads `n` | reads `n` | = |
| `read-err-022` number-first-byte | `BadNumber` | = | reads `n` | = | = | reads `n` | reads `n` |
| `read-err-024` number-pax-other | `BadNumber` | = | = | = | reads `n` | = | reads `n` |
| `read-err-026` number-pax-header | `BadNumber` | = | = | = | = | = | reads `a` |
| `read-err-027` number-long-name | `BadNumber` | = | = | = | = | = | reads `a` |
| `read-err-029` record-no-newline | `BadExtendedHeader` | = | = | = | reads `a` | reads `abc` | reads `a` |
| `read-err-030` record-too-long | `BadExtendedHeader` | = | = | = | reads `a` | reads `a` | reads `a` |
| `read-err-031` record-too-short | `BadExtendedHeader` | = | = | = | reads `a` | reads `ab` | reads `a` |
| `read-err-032` record-no-equals | `BadExtendedHeader` | = | = | = | reads `a` | reads `a` | reads `a` |
| `read-err-033` record-no-space | `BadExtendedHeader` | = | = | = | reads `a` | reads `a` | reads `a` |
| `read-err-034` record-empty-key | `BadExtendedHeader` | = | = | reads `a` | = | reads `a` | reads `a` |
| `read-err-035` record-plus | `BadExtendedHeader` | = | reads `abc` | = | reads `a` | reads `a` | reads `a` |
| `read-err-036` record-leading-space | `BadExtendedHeader` | = | = | reads `abc` | reads `a` | reads `a` | reads `a` |
| `read-err-037` record-huge | `BadExtendedHeader` | = | = | = | reads `a` | reads `a` | reads `a` |
| `read-err-038` record-nul-padding | `BadExtendedHeader` | reads `abc` | = | reads `abc` | reads `a` | reads `abc` | reads `abc` |
| `read-err-039` record-global | `BadExtendedHeader` | = | = | = | reads `a` | reads `a` | reads `a` |
| `read-err-040` value-size-empty | `BadExtendedHeader` | = | reads `a` | = | = | reads `a` | reads `a` |
| `read-err-041` value-size-negative | `BadExtendedHeader` | = | = | = | = | reads `a` | reads `a` |
| `read-err-042` value-size-overflow | `BadExtendedHeader` | = | = | = | = | reads `a` | = |
| `read-err-043` value-size-decimal | `BadExtendedHeader` | = | = | = | reads `a` | reads `a` | reads `a` |
| `read-err-044` value-uid-space | `BadExtendedHeader` | reads `a` | = | = | reads `a` | reads `a` | reads `a` |
| `read-err-045` value-gid-overflow | `BadExtendedHeader` | reads `a` | = | = | reads `a` | reads `a` | reads `a` |
| `read-err-046` value-uid-plus | `BadExtendedHeader` | reads `a` | reads `a` | = | reads `a` | reads `a` | reads `a` |
| `read-err-047` value-mtime-empty | `BadExtendedHeader` | reads `a` | reads `a` | = | reads `a` | reads `a` | reads `a` |
| `read-err-048` value-mtime-no-digit | `BadExtendedHeader` | reads `a` | = | = | reads `a` | reads `a` | reads `a` |
| `read-err-049` value-mtime-exponent | `BadExtendedHeader` | reads `a` | = | = | reads `a` | reads `a` | reads `a` |
| `read-err-050` value-mtime-overflow | `BadExtendedHeader` | reads `a` | = | = | reads `a` | reads `a` | reads `a` |
| `read-err-051` value-mtime-below | `BadExtendedHeader` | reads `a` | reads `a` | = | reads `a` | reads `a` | reads `a` |
| `read-err-052` value-not-last | `BadExtendedHeader` | reads `a` | reads `a` | = | reads `a` | reads `a` | reads `a` |
| `read-err-053` pax-then-end | `BadExtendedHeader` | = | reads `a` | reads `a` | = | = | = |
| `read-err-054` pax-then-lone-zero | `BadExtendedHeader` | = | = | reads no entries | = | = | reads `a` |
| `read-err-055` long-name-then-end | `BadExtendedHeader` | = | reads `a` | reads `a` | = | = | = |
| `read-err-056` long-link-then-nothing | `BadExtendedHeader` | = | reads `a` | reads `a` | = | reads `a` | = |
| `read-err-057` pax-twice | `BadExtendedHeader` | reads `one` | reads `a` | reads `a` | reads `a` | reads `one` | reads `a` |
| `read-err-058` long-name-twice | `BadExtendedHeader` | reads `one` | reads `two` | reads `two` | reads `two` | reads `two` | reads `two` |
| `read-err-059` long-name-and-path | `BadExtendedHeader` | reads `lng` | reads `lng` | reads `p` | reads `lng` | reads `p` | reads `p` |
| `read-err-060` path-and-long-name | `BadExtendedHeader` | reads `p` | reads `lng` | reads `p` | reads `p` | reads `lng` | reads `p` |
| `read-err-061` global-path-and-long-name | `BadExtendedHeader` | reads `lng` | reads `lng` | reads `p` | reads `lng` | reads `lng` | reads `lng` |
| `read-err-062` long-link-and-linkpath | `BadExtendedHeader` | = | = | = | reads `s` | = | reads `s` |
| `read-err-064` hard-link-size | `BadSize` | reads `a`, `h`, `b` | reads `a`, `h`, `b` | reads `a`, `h`, `b` | reads `a`, `h`, `b` | reads `a`, `h`, `b` | reads `a`, `h`, `b` |
| `read-err-065` pax-size-symlink | `BadSize` | reads `s`, `b` | reads `s`, `b` | reads `s` | reads `s` | reads `s`, `b` | reads `s` |
| `read-err-066` pax-size-directory | `BadSize` | reads `d`, `hidden` | reads `d`, `hidden` | = | = | reads `d`, `hidden` | = |
| `read-err-067` pax-size-fifo | `BadSize` | reads `p` | reads `p` | reads `p` | reads `p` | reads `p` | reads `p` |
| `read-err-068` slash-content | `BadSize` | reads `d/`, `b` | reads `d/`, `b` | reads `d/`, `b` | = | reads `d/`, `b` | reads `d`, `b` |
| `read-err-069` slash-nul-content | `BadSize` | reads `d`, `b` | reads `d/`, `b` | reads `d/` | reads `d/`, `b` | = | reads `d` |
| `read-err-070` size-rule-before-cut | `BadSize` | reads `h` | reads `h` | reads `h` | reads `h` | reads `h` | = |
| `read-err-071` type-s | `Unsupported` | reads `n` | = | reads `n` | reads `n` | = | reads `n` |
| `read-err-072` type-m | `Unsupported` | reads `n` | reads `n` | = | reads `n` | = | reads `n` |
| `read-err-073` label-size | `BadSize` | reads `VOL`, `a` | reads `VOL`, `a` | reads `a` | = | reads `a` | reads `VOL`, `a` |
| `read-err-074` type-d | `Unsupported` | reads `n` | reads `n` | reads `n` | reads `n` | = | reads `n` |
| `read-err-075` type-n | `Unsupported` | reads `n` | reads `n` | reads `n` | reads `n` | = | reads `n` |
| `read-err-076` type-x | `Unsupported` | = | reads `n` | reads no entries | = | = | = |
| `read-err-078` sparse-map | `Unsupported` | reads `a` | = | = | reads `a` | reads `a` | reads `a` |
| `read-err-079` sparse-version-1 | `Unsupported` | reads `p` | reads `p` | reads `p` | reads `p` | reads `p` | reads `p` |
| `read-err-080` records-in-order | `Unsupported` | = | = | = | = | reads `a` | reads `a` |
| `read-err-081` label-number-size | `BadNumber` | = | = | = | reads `a` | reads `a` | reads `a` |
| `read-err-082` label-after-pax | `BadExtendedHeader` | reads `p`, `a` | reads `p`, `a` | reads `a` | reads `p` | = | reads `p`, `a` |
| `read-err-083` label-after-long-name | `BadExtendedHeader` | reads `lng`, `a` | reads `lng`, `a` | reads `a` | reads `lng` | = | reads `lng`, `a` |
| `read-err-084` label-after-long-link | `BadExtendedHeader` | reads `VOL`, `s` | reads `VOL`, `s` | reads `s` | reads `s` | = | reads `VOL`, `s` |
| `read-err-085` label-after-pax-sized | `BadExtendedHeader` | = | = | = | reads `p` | = | = |
| `read-err-086` volume-continued | `Unsupported` | reads `src/GNUFileParts/big.2` | reads `src/GNUFileParts/big.2` | reads `src/GNUFileParts/big.2` | reads `src/GNUFileParts/big.2` | reads `src/GNUFileParts/big.2` | reads `src/GNUFileParts/big.2` |
| `read-err-087` volume-size | `Unsupported` | reads `a` | reads `a` | reads `a` | reads `a` | reads `a` | reads `a` |
| `read-err-088` type-a | `Unsupported` | reads `n`, `a` | reads `n`, `a` | reads `n`, `a` | reads `a` | = | reads `n`, `a` |
| `read-err-089` type-e | `Unsupported` | reads `n`, `a` | reads `n`, `a` | reads `n`, `a` | reads `n`, `a` | = | reads `n`, `a` |
| `read-err-090` symlink-negative-field-size | `BadNumber` | reads `s` | reads `s` | = | = | reads `s` | = |
| `read-err-091` mode-record-ignored | `BadNumber` | = | = | = | reads `n` | = | = |
| `read-err-092` dup-k | `BadExtendedHeader` | reads `s` | reads `s` | reads `s` | reads `s` | reads `s` | reads `s` |
| `read-err-093` k-global-linkpath | `BadExtendedHeader` | reads `s` | reads `s` | reads `s` | reads `s` | reads `s` | reads `s` |
| `read-err-094` empty-x-then-end | `BadExtendedHeader` | = | reads no entries | reads no entries | = | reads no entries | = |
| `read-err-095` length-0 | `BadExtendedHeader` | = | = | = | reads `a` | reads `a` | reads `a` |
| `read-err-096` length-only-digits | `BadExtendedHeader` | = | = | = | reads `a` | reads `a` | reads `a` |
| `read-err-097` mtime-low | `BadExtendedHeader` | reads `a` | = | = | reads `a` | reads `a` | reads `a` |
| `read-err-098` mtime-two-points | `BadExtendedHeader` | reads `a` | = | = | reads `a` | reads `a` | reads `a` |
| `read-err-099` mtime-letter | `BadExtendedHeader` | reads `a` | = | = | reads `a` | reads `a` | reads `a` |
| `read-err-100` global-bad-value | `BadExtendedHeader` | reads `a` | reads `a` | = | reads `a` | reads `a` | reads `a` |
| `read-err-101` global-sparse | `Unsupported` | reads `a` | reads `a` | reads `a` | reads `a` | reads `a` | reads `a` |
| `read-err-102` label-size-bad | `BadNumber` | = | = | = | = | = | reads `a` |
| `read-err-105` hardlink-size-record | `BadSize` | = | = | reads `h` | reads `h` | = | reads `h` |
| `read-err-106` dirname-size-record | `BadSize` | reads `d/` | reads `d/` | reads `d/` | = | = | reads `d` |
| `read-err-107` char-size-record | `BadSize` | = | = | reads `c` | reads `c` | = | reads `c` |
| `parse-number-007` n-all-spaces | File `a`, File `n` | = | = | refuses: Blanks in header where numeric uid_t value expected | = | - | - |
| `parse-number-010` n-no-bytes | a value | refuses: index out of range | - | - | - | - | - |
| `parse-number-013` n-binary-negative | File `a`, File `n` | = | = | refuses: Archive value -2 is out of uid_t range 0..4294967295 | = | - | - |
| `parse-number-017` n-digit-8 | `BadNumber` | = | = | = | reads `a`, `n` | = | reads `a`, `n` |
| `parse-number-018` n-minus | `BadNumber` | reads `a`, `n` | = | = | reads `a`, `n` | reads `a`, `n` | reads `a`, `n` |
| `parse-number-019` n-digit-after-space | `BadNumber` | = | = | reads `a`, `n` | reads `a`, `n` | reads `a`, `n` | reads `a`, `n` |
| `parse-number-020` n-nul-first | `BadNumber` | reads `a`, `n` | reads `a`, `n` | reads `a`, `n` | reads `a`, `n` | reads `a`, `n` | reads `a`, `n` |
| `parse-number-021` n-tab | `BadNumber` | reads `a`, `n` | = | reads `a`, `n` | reads `a`, `n` | reads `a`, `n` | reads `a`, `n` |
| `parse-number-022` n-octal-overflow | `BadNumber` | gives 9223372036854775808 | - | - | - | - | - |
| `parse-number-023` n-binary-81 | `BadNumber` | = | reads `a`, `n` | = | reads `a`, `n` | reads `a`, `n` | reads `a`, `n` |
| `parse-number-024` n-binary-overflow | `BadNumber` | reads `a`, `n` | = | = | reads `a`, `n` | reads `a`, `n` | = |
| `parse-number-025` n-binary-underflow | `BadNumber` | reads `a`, `n` | = | = | reads `a`, `n` | reads `a`, `n` | = |
| `pax-record-011` r-bytes | a value | writes other bytes | = | - | - | - | - |
| `pax-record-012` r-no-key | `InvalidRecord` | writes it | = | - | - | - | - |
| `pax-record-013` r-equals-in-key | `InvalidRecord` | writes it | = | - | - | - | - |
| `pax-record-014` r-equals-last | `InvalidRecord` | writes it | = | - | - | - | - |
| `round-trip-010` t-name-bytes | File `\xff\xe9\n =b\x80\x80\x80\x80...(106)`, File `/../a\\b//c` | = | = | = | = | cannot be told from its listing | cannot be told from its listing |
| `round-trip-011` t-ids | File `a`, File `b` | = | = | refuses: Extended header uid=9223372036854775807 is out of range 0..4294967295 | = | = | = |
| `round-trip-013` t-mtime-fraction | File `a`, File `b` | = | = | `b`: mtime 0.75 | `b`: mtime 0.75 | = | = |
| `round-trip-015` t-device-limits | CharDevice `c`, BlockDevice `d` | = | = | refuses: Archive value 72057594037927935 is out of major_t range -2147483648..2147483647 | = | = | refuses: Errors: 1 |
