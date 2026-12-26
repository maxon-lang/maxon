# deflate: the spec against the readers

Written by readers_deflate.py, from the vectors of make_deflate.py. Expected answers come from the description each stream is built from.

## Readers

Four readers that share no code:

| Reader | What | Bytes used | Output limit | Errors it names |
|---|---|---|---|---|
| zlib | zlib 1.3 through Python, raw (wbits -15) | yes (`unused_data`) | `max_length`, asked for one byte more than the limit | yes, by its message |
| go | Go 1.27 compress/flate | yes (what is left in the source) | none of its own: the caller reads one byte more | cut short, or corrupt |
| libdeflate | libdeflate 1.19 | yes | the size of the output buffer | too long, or bad data |
| fflate | fflate 0.8.4 (JavaScript) | no | none that stops it (see below) | by number |

fflate takes an output buffer, but with one of the limit's size it gives no error: it returns as many bytes as the buffer holds for content one byte longer. The limit
is therefore applied to what it returns. Java's Inflater and Node's zlib are zlib and are not counted again.

A reader confirms a result when its content is the same and, where it says it, so is the count of bytes used. It confirms an error when it refuses
and says nothing against the name: zlib's message must stand for the same name; Go, libdeflate and fflate must call a stream cut short, or too long,
exactly when the spec does, as far as they can tell the two from a bad stream. libdeflate says "bad data" for a stream that is cut short.

## What was measured for the choices of the spec

- All four accept, and give the expected content: symbol 284 with extra 31 as 258; a literal/length code or a distance code of a single bit;
  an empty distance code; bits of any value after the last block in its byte and before LEN; bytes after the stream.
- 31 or 32 distance codes, which 3.2.7 permits by the letter, are refused by zlib and Go and accepted by libdeflate and fflate.
- Every reader accepts every vector that the spec accepts: no difference below is on a vector with a result.


## Differences

- NLEN is not compared with LEN (3.2.4). The fourth vector has no content, so it is taken as cut short; the fifth has a limit, and the output is found too long.
  - fflate: `inflate-err-stored-nlen` `inflate-err-stored-nlen-high-bit` `inflate-err-stored-nlen-equals-len` `inflate-err-stored-nlen-no-content` `inflate-err-stored-length-before-limit`
- 287 or 288 literal/length codes, and 31 or 32 distance codes, are accepted (3.2.7).
  - libdeflate: `inflate-err-287-literal-codes` `inflate-err-288-literal-codes` `inflate-err-31-distance-codes` `inflate-err-32-distance-codes`
  - fflate: `inflate-err-287-literal-codes` `inflate-err-288-literal-codes` `inflate-err-31-distance-codes` `inflate-err-32-distance-codes`
- A code that leaves part of the code space unused is used as it is, also a single code of two bits.
  - fflate: `inflate-err-lengths-code-incomplete` `inflate-err-literal-code-incomplete` `inflate-err-literal-code-incomplete-15` `inflate-err-end-code-alone-2-bits` `inflate-err-distance-code-incomplete` `inflate-err-distance-code-single-2-bits`
- An over-full code is not refused as such. The second one is taken as cut short.
  - fflate: `inflate-err-literal-code-over-full` `inflate-err-lengths-code-over-full`
- A repeat with no length before it, or past the last length, is accepted.
  - fflate: `inflate-err-repeat-nothing-before` `inflate-err-repeat-16-past-end` `inflate-err-repeat-17-past-end` `inflate-err-repeat-18-past-end`
- An empty code of code lengths is read on: each length takes one bit and is 0, so the refusal waits for the missing end code, and data that ends before it is a cut stream.
  - zlib: `inflate-err-lengths-code-empty`
- A single one-bit code is accepted for the code of code lengths as for the others. No block can be sound with such a code, so the difference shows only when the data ends early.
  - go: `inflate-err-lengths-code-single-then-end`
  - fflate: `inflate-err-lengths-code-single-then-end`
- A literal/length code without the symbol 256 is not refused; the block is read until the data ends.
  - go: `inflate-err-no-end-code` `inflate-err-one-literal-and-no-end`
  - fflate: `inflate-err-no-end-code` `inflate-err-one-literal-and-no-end`
- The symbols 286 and 287 of the fixed code are read as lengths (3.2.6). In the third vector libdeflate then finds the output too long.
  - libdeflate: `inflate-err-literal-286` `inflate-err-literal-287` `inflate-err-symbol-before-limit`
  - fflate: `inflate-err-literal-286` `inflate-err-literal-287`
- The distance code 31 of the fixed code is read as a distance. The code 30 is refused.
  - fflate: `inflate-err-distance-31`
- Where a code has one symbol of one bit, the other bit is read as that symbol too.
  - libdeflate: `inflate-err-end-code-other-bit` `inflate-err-distance-code-other-bit`
- No bytes at all are empty content.
  - fflate: `inflate-err-no-bytes`
- The limit is compared with the whole length of a stored block or of a match as soon as the length is read, so the output is too long also when the block is cut short or the distance is bad.
  - libdeflate: `inflate-err-cut-at-limit-stored` `inflate-err-cut-at-limit-match` `inflate-err-distance-past-start-and-limit`
- Asked for one byte more than the limit, zlib reads on after that byte, without needing room, and meets the bad header of the next block.
  - zlib: `inflate-err-limit-before-block-type`
- Symbol 16 with no code length before it is refused as soon as its code is read, before its two extra bits.
  - go: `inflate-err-cut-repeat-nothing-before`
- The missing extra bits of a length are not noticed before the distance code, which is empty, is used.
  - fflate: `inflate-err-cut-length-extra-no-distance-code`
- There is no limit that stops the reading, so a fault after it is what is reported.
  - fflate: `inflate-err-limit-before-block-type` `inflate-err-limit-before-distance` `inflate-err-limit-before-cut` `inflate-err-limit-before-stored-cut`

## Vectors that fewer than two unrelated readers confirm

151 of the 152 `inflate` vectors are confirmed by two or more of the four readers. These are not:

| Vector | Agrees | Why it stays |
|---|---|---|
| inflate-err-lengths-code-single-then-end | zlib | RFC 1951 speaks of a single code of one bit for the distance alphabet only (3.2.7). No block can be sound with one as the code-length code, so it is refused where it stands: zlib does so. Go and fflate read on and report a cut stream. libdeflate says bad data for a cut stream too, so it confirms nothing here. |

## round_trip

- The streams of both writers of deflate_ref.py (stored blocks; fixed codes with matches) for the 10 vectors, 20 streams, read by the four readers; differences: none.
- The streams that other writers give for the same contents, 20 writers and 200 streams (zlib level 0, zlib level 1, zlib level 6, zlib level 9, zlib fixed codes, zlib Huffman only, zlib run lengths, libdeflate level 0, libdeflate level 1, libdeflate level 6, libdeflate level 12, go level Huffman only, go level 0, go level 1, go level default, go level 9, fflate level 0, fflate level 1, fflate level 6, fflate level 9), read by deflate_ref.py with the limit equal to the length; refused or different: none.

## Every `inflate` vector on which a reader differs

| Vector | Answer | Agree | Others |
|---|---|---|---|
| inflate-err-stored-nlen | StoredLengthMismatch | zlib go libdeflate | **fflate** accepts it (content length 5) |
| inflate-err-stored-nlen-high-bit | StoredLengthMismatch | zlib go libdeflate | **fflate** accepts it (content length 5) |
| inflate-err-stored-nlen-equals-len | StoredLengthMismatch | zlib go libdeflate | **fflate** accepts it (content length 0) |
| inflate-err-stored-nlen-no-content | StoredLengthMismatch | zlib go libdeflate | **fflate** finds the stream cut short |
| inflate-err-287-literal-codes | InvalidCodeTable | zlib go | **libdeflate, fflate** accepts it (content length 1) |
| inflate-err-288-literal-codes | InvalidCodeTable | zlib go | **libdeflate, fflate** accepts it (content length 1) |
| inflate-err-31-distance-codes | InvalidCodeTable | zlib go | **libdeflate, fflate** accepts it (content length 5) |
| inflate-err-32-distance-codes | InvalidCodeTable | zlib go | **libdeflate, fflate** accepts it (content length 5) |
| inflate-err-lengths-code-over-full | InvalidCodeTable | zlib go libdeflate | **fflate** finds the stream cut short |
| inflate-err-lengths-code-incomplete | InvalidCodeTable | zlib go libdeflate | **fflate** accepts it (content length 2) |
| inflate-err-lengths-code-empty | InvalidCodeTable | go libdeflate fflate | **zlib** finds the stream cut short |
| inflate-err-lengths-code-single-then-end | InvalidCodeTable | zlib | **go, fflate** finds the stream cut short |
| inflate-err-repeat-nothing-before | InvalidCodeTable | zlib go libdeflate | **fflate** accepts it (content length 1) |
| inflate-err-repeat-16-past-end | InvalidCodeTable | zlib go libdeflate | **fflate** accepts it (content length 2) |
| inflate-err-repeat-17-past-end | InvalidCodeTable | zlib go libdeflate | **fflate** accepts it (content length 2) |
| inflate-err-repeat-18-past-end | InvalidCodeTable | zlib go libdeflate | **fflate** accepts it (content length 2) |
| inflate-err-no-end-code | InvalidCodeTable | zlib libdeflate | **go, fflate** finds the stream cut short |
| inflate-err-literal-code-over-full | InvalidCodeTable | zlib go libdeflate | **fflate** accepts it (content length 0) |
| inflate-err-literal-code-incomplete | InvalidCodeTable | zlib go libdeflate | **fflate** accepts it (content length 2) |
| inflate-err-literal-code-incomplete-15 | InvalidCodeTable | zlib go libdeflate | **fflate** accepts it (content length 1) |
| inflate-err-end-code-alone-2-bits | InvalidCodeTable | zlib go libdeflate | **fflate** accepts it (content length 0) |
| inflate-err-one-literal-and-no-end | InvalidCodeTable | zlib libdeflate | **go, fflate** finds the stream cut short |
| inflate-err-distance-code-incomplete | InvalidCodeTable | zlib go libdeflate | **fflate** accepts it (content length 5) |
| inflate-err-distance-code-single-2-bits | InvalidCodeTable | zlib go libdeflate | **fflate** accepts it (content length 5) |
| inflate-err-literal-286 | InvalidSymbol | zlib go | **libdeflate** accepts it (content length 259); **fflate** accepts it (content length 261) |
| inflate-err-literal-287 | InvalidSymbol | zlib go | **libdeflate** accepts it (content length 259); **fflate** accepts it (content length 262) |
| inflate-err-distance-31 | InvalidSymbol | zlib go libdeflate | **fflate** accepts it (content length 4) |
| inflate-err-end-code-other-bit | InvalidSymbol | zlib go fflate | **libdeflate** accepts it (content length 0) |
| inflate-err-distance-code-other-bit | InvalidSymbol | zlib go fflate | **libdeflate** accepts it (content length 5) |
| inflate-err-distance-past-start-and-limit | InvalidDistance | zlib go fflate | **libdeflate** finds the output too long |
| inflate-err-limit-before-block-type | ContentTooLong | go libdeflate | **zlib** refuses (invalid block type); **fflate** refuses (code 1 invalid block type) |
| inflate-err-limit-before-distance | ContentTooLong | zlib go libdeflate | **fflate** refuses (code 3 invalid distance) |
| inflate-err-limit-before-cut | ContentTooLong | zlib go libdeflate | **fflate** finds the stream cut short |
| inflate-err-limit-before-stored-cut | ContentTooLong | zlib go libdeflate | **fflate** finds the stream cut short |
| inflate-err-stored-length-before-limit | StoredLengthMismatch | zlib go libdeflate | **fflate** finds the output too long |
| inflate-err-symbol-before-limit | InvalidSymbol | zlib go fflate | **libdeflate** finds the output too long |
| inflate-err-cut-at-limit-stored | Truncated | zlib go fflate | **libdeflate** finds the output too long |
| inflate-err-cut-at-limit-match | Truncated | zlib go fflate | **libdeflate** finds the output too long |
| inflate-err-no-bytes | Truncated | zlib go libdeflate | **fflate** accepts it (content length 0) |
| inflate-err-cut-repeat-nothing-before | Truncated | zlib libdeflate fflate | **go** refuses (corrupt) |
| inflate-err-cut-length-extra-no-distance-code | Truncated | zlib go libdeflate | **fflate** refuses (code 3 invalid distance) |
