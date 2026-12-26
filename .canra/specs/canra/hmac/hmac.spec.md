+++
name = "hmac"
version = "2"
title = "HMAC and HKDF (RFC 2104, RFC 5869)"
keywords = ["mac", "hmac", "hkdf", "kdf", "key-derivation", "authentication", "sha256", "sha384", "sha512", "constant-time", "cryptography"]

[api]
functions = ["hmac", "constant_time_equal", "hkdf_extract", "hkdf_expand", "hkdf"]
types = ["HmacError"]

[references]
items = [
  { label = "RFC 2104", url = "https://www.rfc-editor.org/rfc/rfc2104.html" },
  { label = "FIPS 198-1", url = "https://nvlpubs.nist.gov/nistpubs/FIPS/NIST.FIPS.198-1.pdf" },
  { label = "RFC 4231", url = "https://www.rfc-editor.org/rfc/rfc4231.html" },
  { label = "RFC 5869", url = "https://www.rfc-editor.org/rfc/rfc5869.html" },
  { label = "Project Wycheproof test vectors", url = "https://github.com/C2SP/wycheproof/tree/main/testvectors_v1" },
  { label = "sha-2 (Canra spec)" },
]

[test-vectors]
inline = true
+++

## Overview

This spec defines HMAC (RFC 2104, FIPS 198-1) over the SHA-2 hashes SHA-256, SHA-384 and SHA-512, a constant-time byte comparison for checking a received tag, and HKDF (RFC 5869), the extract-and-expand key derivation function built on that HMAC:

- **hmac** -- computes the full-length HMAC of a message under a key.
- **constant_time_equal** -- compares two byte strings in time that depends only on their lengths.
- **hkdf_extract** -- condenses input keying material and an optional salt into a pseudorandom key (PRK).
- **hkdf_expand** -- stretches a PRK and context information into output keying material (OKM) of a requested length.
- **hkdf** -- `hkdf_extract` followed by `hkdf_expand`, in one call.

The hash functions are those of the `sha-2` spec. HKDF uses this spec's own `hmac` function as its pseudorandom function.

**Out of scope:** HMAC or HKDF over SHA-1, SHA-224, SHA-512/t, MD5 or SHA-3; truncated HMAC output (callers truncate, see Edge Cases); an incremental (streaming) HMAC interface; streaming HKDF output; tag verification as a single call (compose `hmac` and `constant_time_equal`); key generation and key storage; other KDFs (PBKDF2, scrypt, Argon2, the TLS 1.3 `HKDF-Expand-Label` wrapper, NIST SP 800-108 counter mode); password hashing.

## Types

### Algorithm names

`algorithm` is one of exactly three lowercase strings, taken by every function that has an `algorithm` parameter. `B` is the hash block size and `L` its output size (called `HashLen` in RFC 5869):

| `algorithm` | Hash | Block size `B` | Output size `L` | Maximum HKDF `length` (`255 * L`) |
|---|---|---|---|---|
| `"sha256"` | SHA-256 | 64 bytes | 32 bytes | 8160 |
| `"sha384"` | SHA-384 | 128 bytes | 48 bytes | 12240 |
| `"sha512"` | SHA-512 | 128 bytes | 64 bytes | 16320 |

A statically typed implementation MAY use an enumeration instead of a string; it then has no `UnsupportedAlgorithm` case at run time, and the vectors that expect it are rejected at compile time instead.

### HmacError

One error type covers every function of this spec:

```pseudocode
type HmacError =
  | UnsupportedAlgorithm   // algorithm is not one of "sha256", "sha384", "sha512"
  | OutputTooLong          // hkdf_expand or hkdf: length > 255 * L
```

`hmac` and `hkdf_extract` can return at most `UnsupportedAlgorithm`, and `constant_time_equal` returns no error. Only `hkdf_expand` and `hkdf` can return `OutputTooLong`.

## Functions

### hmac

```pseudocode
hmac(algorithm: String, key: Bytes, message: Bytes) -> Bytes | HmacError
```

Computes `HMAC-H(key, message)`.

**Parameters:**

| Name | Type | Required | Description |
|---|---|---|---|
| `algorithm` | String | yes | `"sha256"`, `"sha384"` or `"sha512"` |
| `key` | Bytes | yes | The secret key, of any length including zero |
| `message` | Bytes | yes | The message, of any length including zero |

**Returns:** The `L`-byte tag (32, 48 or 64 bytes), or `UnsupportedAlgorithm`.

**Algorithm:**

1. If `algorithm` is not exactly `"sha256"`, `"sha384"` or `"sha512"`, return `UnsupportedAlgorithm`. Let `H`, `B` and `L` be its hash, block size and output size.
2. If `length(key) > B`, set `key = H(key)`.
3. Right-pad `key` with zero bytes to exactly `B` bytes, giving `K0`.
4. `ipad_key = K0 XOR (0x36 repeated B times)`; `opad_key = K0 XOR (0x5c repeated B times)`.
5. `inner = H(ipad_key || message)`.
6. Return `H(opad_key || inner)`.

### constant_time_equal

```pseudocode
constant_time_equal(a: Bytes, b: Bytes) -> Bool
```

Returns true when `a` and `b` have the same length and the same bytes.

**Parameters:**

| Name | Type | Required | Description |
|---|---|---|---|
| `a` | Bytes | yes | First byte string, typically the expected tag |
| `b` | Bytes | yes | Second byte string, typically the received tag |

**Returns:** `true` if equal, otherwise `false`. There is no error case.

**Algorithm:**

1. If `length(a) != length(b)`, return `false`.
2. `diff = 0`.
3. For each index `i` in `0 .. length(a)-1`: `diff = diff OR (a[i] XOR b[i])`.
4. Return `diff == 0`.

### hkdf_extract

```pseudocode
hkdf_extract(algorithm: String, salt: Bytes, ikm: Bytes) -> Bytes | HmacError
```

HKDF-Extract (RFC 5869 section 2.2).

**Parameters:**

| Name | Type | Required | Description |
|---|---|---|---|
| `algorithm` | String | yes | `"sha256"`, `"sha384"` or `"sha512"` |
| `salt` | Bytes | yes | Optional salt; pass empty bytes for "no salt" |
| `ikm` | Bytes | yes | Input keying material, any length including zero |

**Returns:** The `L`-byte PRK, or `UnsupportedAlgorithm`.

**Algorithm:**

1. If `algorithm` is not exactly `"sha256"`, `"sha384"` or `"sha512"`, return `UnsupportedAlgorithm`.
2. If `salt` is empty, set `salt` to `L` zero bytes.
3. Return `hmac(algorithm, key = salt, message = ikm)`.

### hkdf_expand

```pseudocode
hkdf_expand(algorithm: String, prk: Bytes, info: Bytes, length: Int) -> Bytes | HmacError
```

HKDF-Expand (RFC 5869 section 2.3).

**Parameters:**

| Name | Type | Required | Description |
|---|---|---|---|
| `algorithm` | String | yes | `"sha256"`, `"sha384"` or `"sha512"` |
| `prk` | Bytes | yes | Pseudorandom key, normally the output of `hkdf_extract` |
| `info` | Bytes | yes | Context and application-specific information; MAY be empty |
| `length` | Int | yes | Number of output bytes, `0 <= length <= 255 * L` |

**Returns:** Exactly `length` bytes of OKM, or `UnsupportedAlgorithm`, or `OutputTooLong`.

**Algorithm:**

1. If `algorithm` is not supported, return `UnsupportedAlgorithm`.
2. If `length > 255 * L`, return `OutputTooLong`.
3. `N = ceil(length / L)`; `T = empty`; `okm = empty`.
4. For `i` in `1 .. N`: `T = hmac(algorithm, key = prk, message = T || info || byte(i))`; `okm = okm || T`.
5. Return the first `length` bytes of `okm`. For `length == 0` this is empty and no HMAC is computed.

### hkdf

```pseudocode
hkdf(algorithm: String, salt: Bytes, ikm: Bytes, info: Bytes, length: Int) -> Bytes | HmacError
```

Full HKDF: `hkdf_expand(algorithm, hkdf_extract(algorithm, salt, ikm), info, length)`.

**Parameters:**

| Name | Type | Required | Description |
|---|---|---|---|
| `algorithm` | String | yes | `"sha256"`, `"sha384"` or `"sha512"` |
| `salt` | Bytes | yes | Optional salt; empty means `L` zero bytes |
| `ikm` | Bytes | yes | Input keying material |
| `info` | Bytes | yes | Context information; MAY be empty |
| `length` | Int | yes | Number of output bytes, `0 <= length <= 255 * L` |

**Returns:** Exactly `length` bytes of OKM, or `UnsupportedAlgorithm`, or `OutputTooLong`.

**Algorithm:**

1. If `algorithm` is not supported, return `UnsupportedAlgorithm`.
2. If `length > 255 * L`, return `OutputTooLong`, before computing anything.
3. `prk = hkdf_extract(algorithm, salt, ikm)`.
4. Return `hkdf_expand(algorithm, prk, info, length)`.

## Behavioral Contracts

### hmac()

**MUST:**

1. MUST produce the value RFC 2104 / FIPS 198-1 define, at full length `L`; it MUST NOT truncate.
2. MUST accept keys of every length: an empty key, a key shorter than `B`, exactly `B` bytes, and longer than `B` (hashed first).
3. MUST accept an empty message.
4. MUST match `algorithm` exactly and case-sensitively; `"SHA256"`, `"sha-256"` and `""` are `UnsupportedAlgorithm`.
5. MUST NOT modify `key` or `message`.

**SHOULD:**

1. SHOULD overwrite its copies of the padded key and intermediate hash values before returning.
2. SHOULD offer a way to precompute the inner and outer hash states for a key that signs many messages; the result MUST be identical.

### constant_time_equal()

**MUST:**

1. MUST return `false` for inputs of different lengths, `true` for two empty inputs, and otherwise `true` exactly when every byte matches.
2. For inputs of equal length, the running time and memory access pattern MUST NOT depend on the byte values or on the position of the first difference: no early exit, no data-dependent branch, no data-dependent table lookup.

**MAY:**

1. MAY return early when the lengths differ: the length of a tag is not secret.

### hkdf_extract()

**MUST:**

1. MUST return `HMAC-Hash(salt, ikm)`: the salt is the HMAC key and the IKM is the message, in that order.
2. MUST treat an empty salt exactly as `L` zero bytes; both MUST give the same PRK.
3. MUST accept an empty IKM.

### hkdf_expand()

**MUST:**

1. MUST return exactly `length` bytes for every `length` from 0 to `255 * L` inclusive.
2. MUST return `OutputTooLong` for any `length` greater than `255 * L`; it MUST NOT wrap the one-byte block counter or return a shorter output.
3. MUST use the block counter as a single byte starting at `0x01`, appended after `info`.
4. MUST accept a PRK of any length: it is an HMAC key. RFC 5869 asks callers for a PRK of at least `L` bytes; enforcing that is the caller's concern.
5. The output for a given `length` MUST be a prefix of the output for any greater `length` with the same inputs.

### hkdf()

**MUST:**

1. MUST equal `hkdf_expand(algorithm, hkdf_extract(algorithm, salt, ikm), info, length)` for all inputs.
2. MUST check `length` before deriving anything.

**SHOULD:**

1. SHOULD overwrite the PRK and intermediate blocks before returning.

### Common to hkdf_extract, hkdf_expand and hkdf

**MUST:**

1. Every one of these functions MUST match `algorithm` exactly and case-sensitively, and return `UnsupportedAlgorithm` for anything else, before any other check (so an unsupported `algorithm` with an over-long `length` is `UnsupportedAlgorithm`).

## Edge Cases

### HMAC

- **Truncated tags (RFC 4231 test case 5).** `hmac` always returns the full `L` bytes. A protocol that sends a truncated tag truncates the output itself (take the leftmost bytes, never fewer than half of `L` and never fewer than 10 bytes per RFC 2104 section 5), and the receiver compares the same number of leftmost bytes with `constant_time_equal`.
- **Empty key.** It is zero-padded to `B` bytes like any short key, so HMAC with an empty key equals HMAC with `B` zero bytes. The empty key is legal, though weak.
- **Key exactly `B` bytes.** It is used as is, not hashed; the `key-one-block` vectors catch an off-by-one in the `length(key) > B` test.
- **Key longer than `B`.** It is replaced by `H(key)`, which is shorter than `B` and then zero-padded (test cases 6 and 7). Two keys `k` and `H(k)` therefore produce the same tag; this is a known property of HMAC, not a bug.
- **Algorithm name spelling.** Only the three lowercase names are accepted; aliases such as `"SHA-256"` or `"sha2-256"` are `UnsupportedAlgorithm` rather than being guessed. This applies to the HKDF functions as well.
- **Comparing tags of different lengths.** `constant_time_equal` returns `false` without comparing bytes.
- **Comparing two empty strings.** `constant_time_equal("", "")` is `true`. A verifier MUST still reject an empty received tag on its own, because any expected tag from `hmac` is non-empty.

### HKDF

- **Empty salt.** Becomes `L` zero bytes. Because HMAC zero-pads a short key to the block size, any all-zero salt no longer than the block size gives the same PRK as the empty salt.
- **Length 0.** Returns empty bytes and is not an error.
- **Length exactly `255 * L`.** Valid: the counter reaches `0xff`.
- **Length `255 * L + 1`.** `OutputTooLong`, for `hkdf_expand` and for `hkdf`, for every algorithm.
- **Negative length.** `length` is a non-negative count, and an implementation SHOULD give it an unsigned or range-restricted type so a negative value cannot be passed. Where the type admits negatives, a negative `length` MUST fail loudly as an argument error; it MUST NOT be treated as 0 or wrap to a large value. It is a type error, not a vector.
- **Long salt.** A salt longer than the hash block size is hashed by HMAC first (Wycheproof `salt-longer-than-block`).
- **Empty IKM and empty info.** Both are legal.

## Implementation Notes

- **Never compare tags with ordinary equality.** A byte-by-byte comparison that stops at the first mismatch lets an attacker learn a valid tag one byte at a time from response timing. Use `constant_time_equal`.
- **Defeat the optimizer.** Compilers can turn the accumulate-OR loop back into an early-exit loop. Use the platform primitive where one exists (for example `crypto/subtle.ConstantTimeCompare` in Go, `hmac.compare_digest` in Python, `CRYPTO_memcmp` in OpenSSL, `crypto.timingSafeEqual` in Node.js), or an optimization barrier on `diff`.
- **Hash the long key with the same algorithm.** A key longer than `B` is hashed with `H`, not with a fixed hash.
- **Block size, not output size.** The key is padded to the block size `B` (64 or 128), not to the output size `L`. SHA-384 has `B = 128`, the same as SHA-512.
- **Reuse.** For many messages under one key, precompute the hash states after absorbing `ipad_key` and `opad_key`, and copy them per message.
- **Argument order in hkdf_extract.** RFC 5869 writes `HMAC-Hash(salt, IKM)`: salt is the key. Swapping them fails the `rfc5869-a1` vectors.
- **Counter placement.** The counter byte follows `info`: `T(i) = HMAC(PRK, T(i-1) || info || i)`, with `T(0)` empty. Starting the counter at 0 or placing it before `info` is a common bug.
- **Counter width.** The counter is one byte. The 255-block limit is why the output is capped; never widen it.
- **PRK reuse.** When deriving several keys from one secret, call `hkdf_extract` once and `hkdf_expand` once per `info` value.
- **Not for passwords.** HKDF is fast by design. Low-entropy passwords need a slow password hash, not HKDF.

## References

- [RFC 2104 -- HMAC: Keyed-Hashing for Message Authentication](https://www.rfc-editor.org/rfc/rfc2104.html) -- the construction and the truncation guidance (section 5).
- [FIPS 198-1 -- The Keyed-Hash Message Authentication Code (HMAC)](https://nvlpubs.nist.gov/nistpubs/FIPS/NIST.FIPS.198-1.pdf) -- the NIST definition, identical in output.
- [RFC 4231 -- Identifiers and Test Vectors for HMAC-SHA-224, HMAC-SHA-256, HMAC-SHA-384, and HMAC-SHA-512](https://www.rfc-editor.org/rfc/rfc4231.html) -- test cases 1 to 7.
- [RFC 5869 -- HMAC-based Extract-and-Expand Key Derivation Function (HKDF)](https://www.rfc-editor.org/rfc/rfc5869.html) -- the governing specification for HKDF and its appendix A test cases.
- [NIST CAVP Message Authentication test vectors](https://csrc.nist.gov/projects/cryptographic-algorithm-validation-program/message-authentication) -- `HMAC.rsp`, source of the block-sized-key vectors.
- [Project Wycheproof](https://github.com/C2SP/wycheproof/tree/main/testvectors_v1) -- source of the HMAC empty-message vectors (`hmac_sha256_test.json`, `hmac_sha384_test.json`, `hmac_sha512_test.json`) and of the HKDF vectors (`hkdf_sha256_test.json`, `hkdf_sha384_test.json`, `hkdf_sha512_test.json`).
- The `sha-2` Canra spec -- the SHA-256, SHA-384 and SHA-512 hash functions.

## Test Vectors

Binary arguments are lowercase hex in `key_hex`, `message_hex`, `a_hex`, `b_hex`, `salt_hex`, `ikm_hex`, `prk_hex` and `info_hex`; `length` is an integer. Expected output is `result_hex`. Vector ids keep the names they had before the HMAC and HKDF specs were merged: `hmac-`, `hmac-err-`, `cte-`, `extract-`, `expand-`, `derive-` (the `hkdf` function) and `hkdf-err-`.

### Sources: hmac

- `rfc4231-case-N` vectors are RFC 4231 section 4 test cases 1 to 7, each for SHA-256, SHA-384 and SHA-512. RFC 4231 prints test case 3's key line without its `=` sign; the key is twenty `0xaa` bytes as stated.
- Test case 5 (tagged `untruncated`) is published only as the first 128 bits of each tag, because RFC 4231 uses it to illustrate truncation. This spec never truncates, so its vectors carry the full tag; the first 16 bytes of each equal the RFC 4231 value (`a3b6167473100ee06e0c796c2955552b`, `3abf34c3503b2a23a46efc619baef897` and `415fad6271580a531d4179bc891d87a6`).
- `empty-message` vectors are Wycheproof `hmac_sha256_test.json`, `hmac_sha384_test.json` and `hmac_sha512_test.json`, tcId 1.
- `key-one-block` vectors are the first full-length entries with `Klen` equal to the block size (64 for SHA-256, 128 for SHA-384/512) in the NIST CAVP `HMAC.rsp` file.
- `empty-key` vectors use an empty key and an empty message. The SHA-256 value is the widely published `HMAC_SHA256("", "")`; the SHA-384 and SHA-512 values were computed from the definition with two independent implementations.

### Sources: HKDF

- `rfc5869-a1` to `rfc5869-a3` are RFC 5869 appendix A.1 to A.3 (SHA-256), each as a `hkdf_extract` (PRK), `hkdf_expand` (OKM) and `hkdf` (OKM) vector.
- `wycheproof-tc-N` vectors are from Project Wycheproof `hkdf_sha256_test.json`, `hkdf_sha384_test.json` and `hkdf_sha512_test.json` (test-case id `N`). Those files give `hkdf` outputs only.
- `zero-salt-equals-empty-salt` vectors pair with an `empty-salt` vector of the same IKM and info, and expect the same output. For SHA-256 the pair is RFC 5869 A.3 (as `hkdf_extract`) and Wycheproof tcId 76/77; for SHA-384 and SHA-512 it is Wycheproof tcId 73/74.
- `length-zero` vectors take the inputs of Wycheproof tcId 1 (or RFC 5869 A.1 for `hkdf_expand`) with `length` 0; the empty output follows directly from the definition.

#### Maximum-length vectors

The `maximum-length` vectors request `255 * L` bytes (Wycheproof "maximal output size"). Their output (8160, 12240 or 16320 bytes) exceeds the 10,000-character string limit of the vector format as hex, so they use an assertion instead of `result_hex`:

```pseudocode
length(result) == N and hex(sha256(result)) == '<64 hex digits>'
```

`length(result)` is the output length in bytes, `sha256` is SHA-256 of the whole output (the `sha-2` spec), and `hex` is lowercase hex. The digest was computed over the Wycheproof `okm` value, which was itself recomputed and matched.

### hmac()

```test-vectors
{"id": "hmac-001", "function": "hmac", "input": {"args": {"algorithm": "sha256", "key_hex": "0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b", "message_hex": "4869205468657265"}}, "expected": {"result_hex": "b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7"}, "tags": ["rfc4231", "rfc4231-case-1"]}
{"id": "hmac-002", "function": "hmac", "input": {"args": {"algorithm": "sha384", "key_hex": "0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b", "message_hex": "4869205468657265"}}, "expected": {"result_hex": "afd03944d84895626b0825f4ab46907f15f9dadbe4101ec682aa034c7cebc59cfaea9ea9076ede7f4af152e8b2fa9cb6"}, "tags": ["rfc4231", "rfc4231-case-1"]}
{"id": "hmac-003", "function": "hmac", "input": {"args": {"algorithm": "sha512", "key_hex": "0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b", "message_hex": "4869205468657265"}}, "expected": {"result_hex": "87aa7cdea5ef619d4ff0b4241a1d6cb02379f4e2ce4ec2787ad0b30545e17cdedaa833b7d6b8a702038b274eaea3f4e4be9d914eeb61f1702e696c203a126854"}, "tags": ["rfc4231", "rfc4231-case-1"]}
{"id": "hmac-004", "function": "hmac", "input": {"args": {"algorithm": "sha256", "key_hex": "4a656665", "message_hex": "7768617420646f2079612077616e7420666f72206e6f7468696e673f"}}, "expected": {"result_hex": "5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843"}, "tags": ["rfc4231", "rfc4231-case-2"]}
{"id": "hmac-005", "function": "hmac", "input": {"args": {"algorithm": "sha384", "key_hex": "4a656665", "message_hex": "7768617420646f2079612077616e7420666f72206e6f7468696e673f"}}, "expected": {"result_hex": "af45d2e376484031617f78d2b58a6b1b9c7ef464f5a01b47e42ec3736322445e8e2240ca5e69e2c78b3239ecfab21649"}, "tags": ["rfc4231", "rfc4231-case-2"]}
{"id": "hmac-006", "function": "hmac", "input": {"args": {"algorithm": "sha512", "key_hex": "4a656665", "message_hex": "7768617420646f2079612077616e7420666f72206e6f7468696e673f"}}, "expected": {"result_hex": "164b7a7bfcf819e2e395fbe73b56e0a387bd64222e831fd610270cd7ea2505549758bf75c05a994a6d034f65f8f0e6fdcaeab1a34d4a6b4b636e070a38bce737"}, "tags": ["rfc4231", "rfc4231-case-2"]}
{"id": "hmac-007", "function": "hmac", "input": {"args": {"algorithm": "sha256", "key_hex": "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", "message_hex": "dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd"}}, "expected": {"result_hex": "773ea91e36800e46854db8ebd09181a72959098b3ef8c122d9635514ced565fe"}, "tags": ["rfc4231", "rfc4231-case-3"]}
{"id": "hmac-008", "function": "hmac", "input": {"args": {"algorithm": "sha384", "key_hex": "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", "message_hex": "dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd"}}, "expected": {"result_hex": "88062608d3e6ad8a0aa2ace014c8a86f0aa635d947ac9febe83ef4e55966144b2a5ab39dc13814b94e3ab6e101a34f27"}, "tags": ["rfc4231", "rfc4231-case-3"]}
{"id": "hmac-009", "function": "hmac", "input": {"args": {"algorithm": "sha512", "key_hex": "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", "message_hex": "dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd"}}, "expected": {"result_hex": "fa73b0089d56a284efb0f0756c890be9b1b5dbdd8ee81a3655f83e33b2279d39bf3e848279a722c806b485a47e67c807b946a337bee8942674278859e13292fb"}, "tags": ["rfc4231", "rfc4231-case-3"]}
{"id": "hmac-010", "function": "hmac", "input": {"args": {"algorithm": "sha256", "key_hex": "0102030405060708090a0b0c0d0e0f10111213141516171819", "message_hex": "cdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcd"}}, "expected": {"result_hex": "82558a389a443c0ea4cc819899f2083a85f0faa3e578f8077a2e3ff46729665b"}, "tags": ["rfc4231", "rfc4231-case-4"]}
{"id": "hmac-011", "function": "hmac", "input": {"args": {"algorithm": "sha384", "key_hex": "0102030405060708090a0b0c0d0e0f10111213141516171819", "message_hex": "cdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcd"}}, "expected": {"result_hex": "3e8a69b7783c25851933ab6290af6ca77a9981480850009cc5577c6e1f573b4e6801dd23c4a7d679ccf8a386c674cffb"}, "tags": ["rfc4231", "rfc4231-case-4"]}
{"id": "hmac-012", "function": "hmac", "input": {"args": {"algorithm": "sha512", "key_hex": "0102030405060708090a0b0c0d0e0f10111213141516171819", "message_hex": "cdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcd"}}, "expected": {"result_hex": "b0ba465637458c6990e5a8c5f61d4af7e576d97ff94b872de76f8050361ee3dba91ca5c11aa25eb4d679275cc5788063a5f19741120c4f2de2adebeb10a298dd"}, "tags": ["rfc4231", "rfc4231-case-4"]}
{"id": "hmac-013", "function": "hmac", "input": {"args": {"algorithm": "sha256", "key_hex": "0c0c0c0c0c0c0c0c0c0c0c0c0c0c0c0c0c0c0c0c", "message_hex": "546573742057697468205472756e636174696f6e"}}, "expected": {"result_hex": "a3b6167473100ee06e0c796c2955552bfa6f7c0a6a8aef8b93f860aab0cd20c5"}, "tags": ["rfc4231", "rfc4231-case-5", "untruncated"]}
{"id": "hmac-014", "function": "hmac", "input": {"args": {"algorithm": "sha384", "key_hex": "0c0c0c0c0c0c0c0c0c0c0c0c0c0c0c0c0c0c0c0c", "message_hex": "546573742057697468205472756e636174696f6e"}}, "expected": {"result_hex": "3abf34c3503b2a23a46efc619baef897f4c8e42c934ce55ccbae9740fcbc1af4ca62269e2a37cd88ba926341efe4aeea"}, "tags": ["rfc4231", "rfc4231-case-5", "untruncated"]}
{"id": "hmac-015", "function": "hmac", "input": {"args": {"algorithm": "sha512", "key_hex": "0c0c0c0c0c0c0c0c0c0c0c0c0c0c0c0c0c0c0c0c", "message_hex": "546573742057697468205472756e636174696f6e"}}, "expected": {"result_hex": "415fad6271580a531d4179bc891d87a650188707922a4fbb36663a1eb16da008711c5b50ddd0fc235084eb9d3364a1454fb2ef67cd1d29fe6773068ea266e96b"}, "tags": ["rfc4231", "rfc4231-case-5", "untruncated"]}
{"id": "hmac-016", "function": "hmac", "input": {"args": {"algorithm": "sha256", "key_hex": "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", "message_hex": "54657374205573696e67204c6172676572205468616e20426c6f636b2d53697a65204b6579202d2048617368204b6579204669727374"}}, "expected": {"result_hex": "60e431591ee0b67f0d8a26aacbf5b77f8e0bc6213728c5140546040f0ee37f54"}, "tags": ["rfc4231", "rfc4231-case-6"]}
{"id": "hmac-017", "function": "hmac", "input": {"args": {"algorithm": "sha384", "key_hex": "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", "message_hex": "54657374205573696e67204c6172676572205468616e20426c6f636b2d53697a65204b6579202d2048617368204b6579204669727374"}}, "expected": {"result_hex": "4ece084485813e9088d2c63a041bc5b44f9ef1012a2b588f3cd11f05033ac4c60c2ef6ab4030fe8296248df163f44952"}, "tags": ["rfc4231", "rfc4231-case-6"]}
{"id": "hmac-018", "function": "hmac", "input": {"args": {"algorithm": "sha512", "key_hex": "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", "message_hex": "54657374205573696e67204c6172676572205468616e20426c6f636b2d53697a65204b6579202d2048617368204b6579204669727374"}}, "expected": {"result_hex": "80b24263c7c1a3ebb71493c1dd7be8b49b46d1f41b4aeec1121b013783f8f3526b56d037e05f2598bd0fd2215d6a1e5295e64f73f63f0aec8b915a985d786598"}, "tags": ["rfc4231", "rfc4231-case-6"]}
{"id": "hmac-019", "function": "hmac", "input": {"args": {"algorithm": "sha256", "key_hex": "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", "message_hex": "5468697320697320612074657374207573696e672061206c6172676572207468616e20626c6f636b2d73697a65206b657920616e642061206c6172676572207468616e20626c6f636b2d73697a6520646174612e20546865206b6579206e6565647320746f20626520686173686564206265666f7265206265696e6720757365642062792074686520484d414320616c676f726974686d2e"}}, "expected": {"result_hex": "9b09ffa71b942fcb27635fbcd5b0e944bfdc63644f0713938a7f51535c3a35e2"}, "tags": ["rfc4231", "rfc4231-case-7"]}
{"id": "hmac-020", "function": "hmac", "input": {"args": {"algorithm": "sha384", "key_hex": "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", "message_hex": "5468697320697320612074657374207573696e672061206c6172676572207468616e20626c6f636b2d73697a65206b657920616e642061206c6172676572207468616e20626c6f636b2d73697a6520646174612e20546865206b6579206e6565647320746f20626520686173686564206265666f7265206265696e6720757365642062792074686520484d414320616c676f726974686d2e"}}, "expected": {"result_hex": "6617178e941f020d351e2f254e8fd32c602420feb0b8fb9adccebb82461e99c5a678cc31e799176d3860e6110c46523e"}, "tags": ["rfc4231", "rfc4231-case-7"]}
{"id": "hmac-021", "function": "hmac", "input": {"args": {"algorithm": "sha512", "key_hex": "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", "message_hex": "5468697320697320612074657374207573696e672061206c6172676572207468616e20626c6f636b2d73697a65206b657920616e642061206c6172676572207468616e20626c6f636b2d73697a6520646174612e20546865206b6579206e6565647320746f20626520686173686564206265666f7265206265696e6720757365642062792074686520484d414320616c676f726974686d2e"}}, "expected": {"result_hex": "e37b6a775dc87dbaa4dfa9f96e5e3ffddebd71f8867289865df5a32d20cdc944b6022cac3c4982b10d5eeb55c3e4de15134676fb6de0446065c97440fa8c6a58"}, "tags": ["rfc4231", "rfc4231-case-7"]}
{"id": "hmac-022", "function": "hmac", "input": {"args": {"algorithm": "sha256", "key_hex": "1e225cafb90339bba1b24076d4206c3e79c355805d851682bc818baa4f5a7779", "message_hex": ""}}, "expected": {"result_hex": "b175b57d89ea6cb606fb3363f2538abd73a4c00b4a1386905bac809004cf1933"}, "tags": ["empty-message", "edge", "wycheproof"]}
{"id": "hmac-023", "function": "hmac", "input": {"args": {"algorithm": "sha384", "key_hex": "ee8df067857df2300fa71a10c30997178bb3796127b5ece5f2ccc170932be0e78ea9b0a5936c09157e671ce7ec9fc510", "message_hex": ""}}, "expected": {"result_hex": "a655184daf3346ffc6629d493c8442644e4996a2799e42e3306fa6f5b0967b6cf3a6f819bab89bce297d1d1a5907b2d0"}, "tags": ["empty-message", "edge", "wycheproof"]}
{"id": "hmac-024", "function": "hmac", "input": {"args": {"algorithm": "sha512", "key_hex": "5365244bb43f23f18dfc86c09d62db4741138bec1fbddc282d295e0a098eb5c3e37bd6f4cc16d5ce7d77b1d474a1eb4db313cc0c24e48992ac125196549df9a8", "message_hex": ""}}, "expected": {"result_hex": "d0a556bd1afa8df1ebf9e3ee683a8a2450a7c83eba2daf2e2ff2f953f0cd64da216e67134cf55578b205c8a1e241ba1369516a5ef4298b9c1d31e9d59fc04fe4"}, "tags": ["empty-message", "edge", "wycheproof"]}
{"id": "hmac-025", "function": "hmac", "input": {"args": {"algorithm": "sha256", "key_hex": "992868504d2564c4fb47bcbd4ae482d8fb0e8e56d7b81864e61986a0e25682daeb5b50177c095edc9e971da95c3210c376e723365ac33d1b4f391817f4c35124", "message_hex": "ed4f269a8851eb3154771516b27228155200778049b2dc1963f3ac32ba46ea1387cfbb9c39151a2cc406cdc13c3c9860a27eb0b7fe8a7201ad11552afd041e33f70e53d97c62f17194b66117028fa9071cc0e04bd92de4972cd54f719010a694e414d4977abed7ca6b90ba612df6c3d467cded85032598a48546804f9cf2ecfe"}}, "expected": {"result_hex": "2f8321f416b9bb249f113b13fc12d70e1668dc332839c10daa5717896cb70ddf"}, "tags": ["key-one-block", "edge", "nist-cavp"]}
{"id": "hmac-026", "function": "hmac", "input": {"args": {"algorithm": "sha384", "key_hex": "b619d9d07461c11bc9fb66117d61ed90001366bbffdbff583556777584b0d65244af5c7bdbf3b7358d7c791b966cc809760e57398d1896ace72d26cc59a6904fcd92365edafb8af7986c7d90b2af3bfdbcdb1593c78fbe8e3378bbb0c519152bf9cb51c19a02a12a8fd35cb6f8b3ac337a828711d6c8e0c4c13e1e6af090cdae", "message_hex": "5a81e711adfe5077dd8c8b57c95e8e1f3de39f4fc448c523bd3e7c72b1fdacd6e489dc0d2a34a39ffc6460c1cb962b7a94a30c04b5426a75ffcfc69f0c4ba934d3a3da2e7935d56d6b9079a2a97b016d653a35c2cc0ce19124f887a617c951ce4e58493b4209cc294f983cc20b16f63fd52e8451b1ad13bf5342275079818deb"}}, "expected": {"result_hex": "8b4258be4c094aa4056f332ede8c733772664b088ba22ef8caae7cefd77eceb35e83af8d9c1283cbbffe4a372b699c21"}, "tags": ["key-one-block", "edge", "nist-cavp"]}
{"id": "hmac-027", "function": "hmac", "input": {"args": {"algorithm": "sha512", "key_hex": "e9e4480d1c4a621e0c4e1505992556347a7ab34fd2b289910474766cc969116f8040d96dc5f66cdc4454fa7bcfb9f838af19195038467ab8a16e1cbc12e598e6fd250e21b2145f1e2e859cf73400be12a0c69749f7100847429875351d5a76970b9ccf700c2ca3ad72e9e4c0f0840e8cf488158136989b0891f867211350134a", "message_hex": "b82eefb2081bd14dab0e9e345248a34ade73f3291886b91ea3e8cc742fd884f6ee0ccdaf4c9879f4db12dba58cf491af2541a1d5ef6cc8b1af750ef5d8559ef7ff9cd56d8f599974be3aecd8c0f4c08f3ae50d86f9f822a1e4ca39fd2f0b4d78d22630733a24d8d63ecdf9555411daf205a761c39ef46ff6292e74129bc13a7f"}}, "expected": {"result_hex": "90093bdcc45da7338bd2efe92e30933b14f75582739c747f7572b3270b104f33af0c939e3c8ae53b2066fc8c97ccf38785cd2ec3d79e6946499d36121e44a3e7"}, "tags": ["key-one-block", "edge", "nist-cavp"]}
{"id": "hmac-028", "function": "hmac", "input": {"args": {"algorithm": "sha256", "key_hex": "", "message_hex": ""}}, "expected": {"result_hex": "b613679a0814d9ec772f95d778c35fc5ff1697c493715653c6c712144292c5ad"}, "tags": ["empty-key", "empty-message", "edge"]}
{"id": "hmac-029", "function": "hmac", "input": {"args": {"algorithm": "sha384", "key_hex": "", "message_hex": ""}}, "expected": {"result_hex": "6c1f2ee938fad2e24bd91298474382ca218c75db3d83e114b3d4367776d14d3551289e75e8209cd4b792302840234adc"}, "tags": ["empty-key", "empty-message", "edge"]}
{"id": "hmac-030", "function": "hmac", "input": {"args": {"algorithm": "sha512", "key_hex": "", "message_hex": ""}}, "expected": {"result_hex": "b936cee86c9f87aa5d3c6f2e84cb5a4239a5fe50480a6ec66b70ab5b1f4ac6730c6c515421b327ec1d69402e53dfb49ad7381eb067b338fd7b0cb22247225d47"}, "tags": ["empty-key", "empty-message", "edge"]}
```

### hmac() errors

```test-vectors
{"id": "hmac-err-001", "function": "hmac", "input": {"args": {"algorithm": "sha1", "key_hex": "0b0b0b0b", "message_hex": "6869"}}, "expected": {"error": "UnsupportedAlgorithm"}, "tags": ["unsupported-algorithm"]}
{"id": "hmac-err-002", "function": "hmac", "input": {"args": {"algorithm": "md5", "key_hex": "0b0b0b0b", "message_hex": "6869"}}, "expected": {"error": "UnsupportedAlgorithm"}, "tags": ["unsupported-algorithm"]}
{"id": "hmac-err-003", "function": "hmac", "input": {"args": {"algorithm": "SHA256", "key_hex": "0b0b0b0b", "message_hex": "6869"}}, "expected": {"error": "UnsupportedAlgorithm"}, "tags": ["unsupported-algorithm"]}
{"id": "hmac-err-004", "function": "hmac", "input": {"args": {"algorithm": "sha-256", "key_hex": "0b0b0b0b", "message_hex": "6869"}}, "expected": {"error": "UnsupportedAlgorithm"}, "tags": ["unsupported-algorithm"]}
{"id": "hmac-err-005", "function": "hmac", "input": {"args": {"algorithm": "sha224", "key_hex": "0b0b0b0b", "message_hex": "6869"}}, "expected": {"error": "UnsupportedAlgorithm"}, "tags": ["unsupported-algorithm"]}
{"id": "hmac-err-006", "function": "hmac", "input": {"args": {"algorithm": "", "key_hex": "0b0b0b0b", "message_hex": "6869"}}, "expected": {"error": "UnsupportedAlgorithm"}, "tags": ["unsupported-algorithm"]}
```

### constant_time_equal()

```test-vectors
{"id": "cte-001", "function": "constant_time_equal", "input": {"args": {"a_hex": "000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f", "b_hex": "000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f"}}, "expected": {"result": true}, "tags": ["equal"]}
{"id": "cte-002", "function": "constant_time_equal", "input": {"args": {"a_hex": "00", "b_hex": "00"}}, "expected": {"result": true}, "tags": ["equal", "one-byte"]}
{"id": "cte-003", "function": "constant_time_equal", "input": {"args": {"a_hex": "000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f", "b_hex": "000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e20"}}, "expected": {"result": false}, "tags": ["unequal", "last-byte"]}
{"id": "cte-004", "function": "constant_time_equal", "input": {"args": {"a_hex": "000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f", "b_hex": "800102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f"}}, "expected": {"result": false}, "tags": ["unequal", "first-byte"]}
{"id": "cte-005", "function": "constant_time_equal", "input": {"args": {"a_hex": "000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f", "b_hex": "fffefdfcfbfaf9f8f7f6f5f4f3f2f1f0efeeedecebeae9e8e7e6e5e4e3e2e1e0"}}, "expected": {"result": false}, "tags": ["unequal", "all-bytes"]}
{"id": "cte-006", "function": "constant_time_equal", "input": {"args": {"a_hex": "", "b_hex": ""}}, "expected": {"result": true}, "tags": ["empty", "edge"]}
{"id": "cte-007", "function": "constant_time_equal", "input": {"args": {"a_hex": "", "b_hex": "00"}}, "expected": {"result": false}, "tags": ["empty", "different-length", "edge"]}
{"id": "cte-008", "function": "constant_time_equal", "input": {"args": {"a_hex": "000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f", "b_hex": "000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e"}}, "expected": {"result": false}, "tags": ["different-length", "prefix", "edge"]}
{"id": "cte-009", "function": "constant_time_equal", "input": {"args": {"a_hex": "000102030405060708090a0b0c0d0e0f", "b_hex": "000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f"}}, "expected": {"result": false}, "tags": ["different-length", "prefix", "edge"]}
```

### hkdf_extract()

```test-vectors
{"id": "extract-001", "function": "hkdf_extract", "input": {"args": {"algorithm": "sha256", "salt_hex": "000102030405060708090a0b0c", "ikm_hex": "0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b"}}, "expected": {"result_hex": "077709362c2e32df0ddc3f0dc47bba6390b6c73bb50f9c3122ec844ad7c2b3e5"}, "tags": ["rfc5869", "rfc5869-a1"]}
{"id": "extract-002", "function": "hkdf_extract", "input": {"args": {"algorithm": "sha256", "salt_hex": "606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9fa0a1a2a3a4a5a6a7a8a9aaabacadaeaf", "ikm_hex": "000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f"}}, "expected": {"result_hex": "06a6b88c5853361a06104c9ceb35b45cef760014904671014a193f40c15fc244"}, "tags": ["rfc5869", "rfc5869-a2"]}
{"id": "extract-003", "function": "hkdf_extract", "input": {"args": {"algorithm": "sha256", "salt_hex": "", "ikm_hex": "0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b"}}, "expected": {"result_hex": "19ef24a32c717b167f33a91d6f648bdf96596776afdb6377ac434c1c293ccb04"}, "tags": ["rfc5869", "rfc5869-a3", "empty-salt", "empty-info"]}
{"id": "extract-004", "function": "hkdf_extract", "input": {"args": {"algorithm": "sha256", "salt_hex": "0000000000000000000000000000000000000000000000000000000000000000", "ikm_hex": "0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b"}}, "expected": {"result_hex": "19ef24a32c717b167f33a91d6f648bdf96596776afdb6377ac434c1c293ccb04"}, "tags": ["rfc5869", "rfc5869-a3", "zero-salt-equals-empty-salt", "edge"]}
```

### hkdf_expand()

```test-vectors
{"id": "expand-001", "function": "hkdf_expand", "input": {"args": {"algorithm": "sha256", "prk_hex": "077709362c2e32df0ddc3f0dc47bba6390b6c73bb50f9c3122ec844ad7c2b3e5", "info_hex": "f0f1f2f3f4f5f6f7f8f9", "length": 42}}, "expected": {"result_hex": "3cb25f25faacd57a90434f64d0362f2a2d2d0a90cf1a5a4c5db02d56ecc4c5bf34007208d5b887185865"}, "tags": ["rfc5869", "rfc5869-a1"]}
{"id": "expand-002", "function": "hkdf_expand", "input": {"args": {"algorithm": "sha256", "prk_hex": "06a6b88c5853361a06104c9ceb35b45cef760014904671014a193f40c15fc244", "info_hex": "b0b1b2b3b4b5b6b7b8b9babbbcbdbebfc0c1c2c3c4c5c6c7c8c9cacbcccdcecfd0d1d2d3d4d5d6d7d8d9dadbdcdddedfe0e1e2e3e4e5e6e7e8e9eaebecedeeeff0f1f2f3f4f5f6f7f8f9fafbfcfdfeff", "length": 82}}, "expected": {"result_hex": "b11e398dc80327a1c8e7f78c596a49344f012eda2d4efad8a050cc4c19afa97c59045a99cac7827271cb41c65e590e09da3275600c2f09b8367793a9aca3db71cc30c58179ec3e87c14c01d5c1f3434f1d87"}, "tags": ["rfc5869", "rfc5869-a2"]}
{"id": "expand-003", "function": "hkdf_expand", "input": {"args": {"algorithm": "sha256", "prk_hex": "19ef24a32c717b167f33a91d6f648bdf96596776afdb6377ac434c1c293ccb04", "info_hex": "", "length": 42}}, "expected": {"result_hex": "8da4e775a563c18f715f802a063c5a31b8a11f5c5ee1879ec3454e5f3c738d2d9d201395faa4b61a96c8"}, "tags": ["rfc5869", "rfc5869-a3", "empty-salt", "empty-info"]}
{"id": "expand-004", "function": "hkdf_expand", "input": {"args": {"algorithm": "sha256", "prk_hex": "077709362c2e32df0ddc3f0dc47bba6390b6c73bb50f9c3122ec844ad7c2b3e5", "info_hex": "f0f1f2f3f4f5f6f7f8f9", "length": 0}}, "expected": {"result_hex": ""}, "tags": ["length-zero", "edge"]}
```

### hkdf()

```test-vectors
{"id": "derive-001", "function": "hkdf", "input": {"args": {"algorithm": "sha256", "salt_hex": "000102030405060708090a0b0c", "ikm_hex": "0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b", "info_hex": "f0f1f2f3f4f5f6f7f8f9", "length": 42}}, "expected": {"result_hex": "3cb25f25faacd57a90434f64d0362f2a2d2d0a90cf1a5a4c5db02d56ecc4c5bf34007208d5b887185865"}, "tags": ["rfc5869", "rfc5869-a1"]}
{"id": "derive-002", "function": "hkdf", "input": {"args": {"algorithm": "sha256", "salt_hex": "606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9fa0a1a2a3a4a5a6a7a8a9aaabacadaeaf", "ikm_hex": "000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f", "info_hex": "b0b1b2b3b4b5b6b7b8b9babbbcbdbebfc0c1c2c3c4c5c6c7c8c9cacbcccdcecfd0d1d2d3d4d5d6d7d8d9dadbdcdddedfe0e1e2e3e4e5e6e7e8e9eaebecedeeeff0f1f2f3f4f5f6f7f8f9fafbfcfdfeff", "length": 82}}, "expected": {"result_hex": "b11e398dc80327a1c8e7f78c596a49344f012eda2d4efad8a050cc4c19afa97c59045a99cac7827271cb41c65e590e09da3275600c2f09b8367793a9aca3db71cc30c58179ec3e87c14c01d5c1f3434f1d87"}, "tags": ["rfc5869", "rfc5869-a2"]}
{"id": "derive-003", "function": "hkdf", "input": {"args": {"algorithm": "sha256", "salt_hex": "", "ikm_hex": "0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b", "info_hex": "", "length": 42}}, "expected": {"result_hex": "8da4e775a563c18f715f802a063c5a31b8a11f5c5ee1879ec3454e5f3c738d2d9d201395faa4b61a96c8"}, "tags": ["rfc5869", "rfc5869-a3", "empty-salt", "empty-info"]}
{"id": "derive-004", "function": "hkdf", "input": {"args": {"algorithm": "sha256", "salt_hex": "", "ikm_hex": "3ee1fc0d8fac49d494c4a1b8cf6bf290a4a2c19a27c3ab1914d0d21c841577e0", "info_hex": "4dc991623624fadef207587e42776cf3e0fdf4e5", "length": 32}}, "expected": {"result_hex": "f41f703259063d401de67cea9192038ddddc71ede5cdb383aad71894c1a39e8c"}, "tags": ["wycheproof", "empty-salt", "edge", "wycheproof-tc-76"]}
{"id": "derive-005", "function": "hkdf", "input": {"args": {"algorithm": "sha256", "salt_hex": "0000000000000000000000000000000000000000000000000000000000000000", "ikm_hex": "3ee1fc0d8fac49d494c4a1b8cf6bf290a4a2c19a27c3ab1914d0d21c841577e0", "info_hex": "4dc991623624fadef207587e42776cf3e0fdf4e5", "length": 32}}, "expected": {"result_hex": "f41f703259063d401de67cea9192038ddddc71ede5cdb383aad71894c1a39e8c"}, "tags": ["wycheproof", "zero-salt-equals-empty-salt", "edge", "wycheproof-tc-77"]}
{"id": "derive-006", "function": "hkdf", "input": {"args": {"algorithm": "sha384", "salt_hex": "", "ikm_hex": "24aeff2645e3e0f5494a9a102778c43a", "info_hex": "", "length": 20}}, "expected": {"result_hex": "4b7045423d9156424b0b85d95a7d602fba3924b1"}, "tags": ["wycheproof", "wycheproof-tc-1"]}
{"id": "derive-007", "function": "hkdf", "input": {"args": {"algorithm": "sha384", "salt_hex": "", "ikm_hex": "d04f44faa4542b34f958d8a863801f2c", "info_hex": "ff6b5b655cbf2421a66d2f28408395a2ce57264f76bd60befd51cbfd9474faa47a97a9aa0f0e4338635633023cb36da12a3051f1f369355b687304e74c5218b315", "length": 80}}, "expected": {"result_hex": "77565d63e3ca67928bb69a3ac37b19014f77a48a0faae7310730b5186f31498e9797120eab415d26d0084662174cd1d589f0c6d8226ce9870ebdd19b84838e047bb5613eb530a3ebd50be02b2e984a74"}, "tags": ["wycheproof", "empty-salt", "edge", "wycheproof-tc-23"]}
{"id": "derive-008", "function": "hkdf", "input": {"args": {"algorithm": "sha384", "salt_hex": "", "ikm_hex": "b77c1b4a865339d78c8e3ed7454ac6823b678d81126ce613c9e82ffab9e38ea88328d9eab8e88b409c1cedba7a74e8d7", "info_hex": "6a5253cb802bf83c3b3941aabc08d524beedf003", "length": 32}}, "expected": {"result_hex": "e376973755ee66c610613b236f3e1f999ed724d5651c79fdbd0389180be39cda"}, "tags": ["wycheproof", "empty-salt", "edge", "wycheproof-tc-73"]}
{"id": "derive-009", "function": "hkdf", "input": {"args": {"algorithm": "sha384", "salt_hex": "000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000", "ikm_hex": "b77c1b4a865339d78c8e3ed7454ac6823b678d81126ce613c9e82ffab9e38ea88328d9eab8e88b409c1cedba7a74e8d7", "info_hex": "6a5253cb802bf83c3b3941aabc08d524beedf003", "length": 32}}, "expected": {"result_hex": "e376973755ee66c610613b236f3e1f999ed724d5651c79fdbd0389180be39cda"}, "tags": ["wycheproof", "zero-salt-equals-empty-salt", "edge", "wycheproof-tc-74"]}
{"id": "derive-010", "function": "hkdf", "input": {"args": {"algorithm": "sha384", "salt_hex": "1ce459b88ed2529c24ade0334476e89f869de08e7814604027a9aa1cbbed99b5691898ea46c8ca8f51ab970d6bffb6983a8158b0b82bdbcb98e3014e41d6e625c7", "ikm_hex": "b77c1b4a865339d78c8e3ed7454ac6823b678d81126ce613c9e82ffab9e38ea88328d9eab8e88b409c1cedba7a74e8d7", "info_hex": "6a5253cb802bf83c3b3941aabc08d524beedf003", "length": 32}}, "expected": {"result_hex": "7d3f1a70a9190cd64613f5eb9d18b6f050b4113cba21a99b68c0af395dd7601e"}, "tags": ["wycheproof", "salt-longer-than-block", "wycheproof-tc-75"]}
{"id": "derive-011", "function": "hkdf", "input": {"args": {"algorithm": "sha512", "salt_hex": "", "ikm_hex": "24aeff2645e3e0f5494a9a102778c43a", "info_hex": "", "length": 20}}, "expected": {"result_hex": "dd2599840b09699c6200b5cba79002b3aa75c61b"}, "tags": ["wycheproof", "wycheproof-tc-1"]}
{"id": "derive-012", "function": "hkdf", "input": {"args": {"algorithm": "sha512", "salt_hex": "", "ikm_hex": "d04f44faa4542b34f958d8a863801f2c", "info_hex": "ff6b5b655cbf2421a66d2f28408395a2ce57264f76bd60befd51cbfd9474faa47a97a9aa0f0e4338635633023cb36da12a3051f1f369355b687304e74c5218b315", "length": 80}}, "expected": {"result_hex": "76ebb3133cbf07afb653393bea4e4ecdab9d8e8fcc5e79e67d5346312ce9e46e937b3393170b811e25f7621923f74e519b604ae2b9884fe2d7202782ee9e20100f95341d8b6ff1f39db23bab7b7edcd6"}, "tags": ["wycheproof", "empty-salt", "edge", "wycheproof-tc-23"]}
{"id": "derive-013", "function": "hkdf", "input": {"args": {"algorithm": "sha512", "salt_hex": "", "ikm_hex": "ddba77f227f237c791c07ee7e1ce9d933ecad3614212cc98d4f12afc90a3b21f4c7c3b4c54f44ad7d1e8ce45cd36aad5cb0bbf84e90cb054a1e7dc558690c5fa", "info_hex": "6b478027231379b6bbed6c61732aad5636b5aab2", "length": 32}}, "expected": {"result_hex": "1a4d9bb4aebb50780a57fe8e922dfbf5ba6018236b2196a0f96d704b063f739e"}, "tags": ["wycheproof", "empty-salt", "edge", "wycheproof-tc-73"]}
{"id": "derive-014", "function": "hkdf", "input": {"args": {"algorithm": "sha512", "salt_hex": "00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000", "ikm_hex": "ddba77f227f237c791c07ee7e1ce9d933ecad3614212cc98d4f12afc90a3b21f4c7c3b4c54f44ad7d1e8ce45cd36aad5cb0bbf84e90cb054a1e7dc558690c5fa", "info_hex": "6b478027231379b6bbed6c61732aad5636b5aab2", "length": 32}}, "expected": {"result_hex": "1a4d9bb4aebb50780a57fe8e922dfbf5ba6018236b2196a0f96d704b063f739e"}, "tags": ["wycheproof", "zero-salt-equals-empty-salt", "edge", "wycheproof-tc-74"]}
{"id": "derive-015", "function": "hkdf", "input": {"args": {"algorithm": "sha512", "salt_hex": "bd37d35e915d6a3431e8ab0fe1f1a3d129d9b6dfcdcb627ae7eb6d15068145cff05fa37e6bca0721e9ae696281759f6f1f6784db7c8d30c4b75342ec6d6a1cc2af", "ikm_hex": "ddba77f227f237c791c07ee7e1ce9d933ecad3614212cc98d4f12afc90a3b21f4c7c3b4c54f44ad7d1e8ce45cd36aad5cb0bbf84e90cb054a1e7dc558690c5fa", "info_hex": "6b478027231379b6bbed6c61732aad5636b5aab2", "length": 32}}, "expected": {"result_hex": "54b3b9a5d7f1713194b8e0621d8d33c6f2034b5005d47bbc90e5883d6af9bc42"}, "tags": ["wycheproof", "salt-longer-than-block", "wycheproof-tc-75"]}
{"id": "derive-016", "function": "hkdf", "input": {"args": {"algorithm": "sha256", "salt_hex": "000102030405060708090a0b0c", "ikm_hex": "0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b", "info_hex": "f0f1f2f3f4f5f6f7f8f9", "length": 0}}, "expected": {"result_hex": ""}, "tags": ["length-zero", "edge"]}
{"id": "derive-017", "function": "hkdf", "input": {"args": {"algorithm": "sha384", "salt_hex": "", "ikm_hex": "24aeff2645e3e0f5494a9a102778c43a", "info_hex": "", "length": 0}}, "expected": {"result_hex": ""}, "tags": ["length-zero", "edge"]}
{"id": "derive-018", "function": "hkdf", "input": {"args": {"algorithm": "sha512", "salt_hex": "", "ikm_hex": "24aeff2645e3e0f5494a9a102778c43a", "info_hex": "", "length": 0}}, "expected": {"result_hex": ""}, "tags": ["length-zero", "edge"]}
{"id": "derive-019", "function": "hkdf", "input": {"args": {"algorithm": "sha256", "salt_hex": "ccdc54836e6046d5c851f917c37b0baeabd225e996b8f71d452cff5036345c3e", "ikm_hex": "91556a70e96dccb6a2fbee28250bdbd5", "info_hex": "2b90f142b2310b23", "length": 8160}}, "expected": {"assertion": "length(result) == 8160 and hex(sha256(result)) == 'a14afe5e70c25e95339abe6739f41cd27b0ab5f87480ee7e22edb5d419abaeab'"}, "tags": ["maximum-length", "edge", "wycheproof", "wycheproof-tc-24"]}
{"id": "derive-020", "function": "hkdf", "input": {"args": {"algorithm": "sha384", "salt_hex": "be99dc17920c2da449ed11592d1a134f5d97b631ce06a8b4070113ca5f18e6aa7b129a2c8d2120b38779c6ec8ac43e08", "ikm_hex": "d19f24915e80b5ba3b0a9f87b9acd21b", "info_hex": "aecafc9c85b224c2", "length": 12240}}, "expected": {"assertion": "length(result) == 12240 and hex(sha256(result)) == 'ab5f06d6c2745381d8ae492f43ed951d772d8146c5d9fc0a2616adc78f2bef7d'"}, "tags": ["maximum-length", "edge", "wycheproof", "wycheproof-tc-21"]}
{"id": "derive-021", "function": "hkdf", "input": {"args": {"algorithm": "sha512", "salt_hex": "7ea9bd3ed65fdbec456e4859209d0e87336b0a04bd342fccede6fa4cb12331789a9af13d3c96e955a74550883aa5a80e055ad7682a26c8b2343088d05f15f80d", "ikm_hex": "83c6fa101a922bf4e0ab38c1853b82f8", "info_hex": "c893d162bf0036e4", "length": 16320}}, "expected": {"assertion": "length(result) == 16320 and hex(sha256(result)) == 'f1d2571780c8a83db38dd812b9cab70a8c2e66bfaf1a2fb3632a154ce63a524a'"}, "tags": ["maximum-length", "edge", "wycheproof", "wycheproof-tc-21"]}
```

### HKDF errors

```test-vectors
{"id": "hkdf-err-001", "function": "hkdf", "input": {"args": {"algorithm": "sha256", "salt_hex": "d5efc88adf3d5afc970284aab51690bdfedfa40be98e374efa3060ccf97fc650", "ikm_hex": "db89f54af757f8c7e57248a1718105b1", "info_hex": "134f085797b1ae2e", "length": 8161}}, "expected": {"error": "OutputTooLong"}, "tags": ["output-too-long", "wycheproof", "wycheproof-tc-25"]}
{"id": "hkdf-err-002", "function": "hkdf", "input": {"args": {"algorithm": "sha384", "salt_hex": "519ba8ec8bbccca06a7dbb54ea2dd6fc7074a7caa700101092272ec85113d0fff39a32d960d4ccc4990a3467ec935bd8", "ikm_hex": "2ea7f38feeb05b81dcae938af2f8e5ab", "info_hex": "7bd521a6fc9c4e24", "length": 12241}}, "expected": {"error": "OutputTooLong"}, "tags": ["output-too-long", "wycheproof", "wycheproof-tc-22"]}
{"id": "hkdf-err-003", "function": "hkdf", "input": {"args": {"algorithm": "sha512", "salt_hex": "c4aed79aa346a7914b43668ddc839a249652dcf11b8aa051bcd1796d1ef5e5f766380b4349333359a1177d0c082b1f0de90bdff1fb60646ede4f08a2b1f63786", "ikm_hex": "68563b0e902eb3cc65fbf7f115845b12", "info_hex": "b0aaceb3b0b8c885", "length": 16321}}, "expected": {"error": "OutputTooLong"}, "tags": ["output-too-long", "wycheproof", "wycheproof-tc-22"]}
{"id": "hkdf-err-004", "function": "hkdf_expand", "input": {"args": {"algorithm": "sha256", "prk_hex": "19ef24a32c717b167f33a91d6f648bdf96596776afdb6377ac434c1c293ccb04", "info_hex": "", "length": 8161}}, "expected": {"error": "OutputTooLong"}, "tags": ["output-too-long"]}
{"id": "hkdf-err-005", "function": "hkdf_expand", "input": {"args": {"algorithm": "sha384", "prk_hex": "10e40cf072a4c5626e43dd22c1cf727d4bb140975c9ad0cbc8e45b40068f8f0ba57cdb598af9dfa6963a96899af047e5", "info_hex": "", "length": 12241}}, "expected": {"error": "OutputTooLong"}, "tags": ["output-too-long"]}
{"id": "hkdf-err-006", "function": "hkdf_expand", "input": {"args": {"algorithm": "sha512", "prk_hex": "fd200c4987ac491313bd4a2a13287121247239e11c9ef82802044b66ef357e5b194498d0682611382348572a7b1611de54764094286320578a863f36562b0df6", "info_hex": "", "length": 16321}}, "expected": {"error": "OutputTooLong"}, "tags": ["output-too-long"]}
{"id": "hkdf-err-007", "function": "hkdf_extract", "input": {"args": {"algorithm": "sha1", "salt_hex": "", "ikm_hex": "0b0b0b0b"}}, "expected": {"error": "UnsupportedAlgorithm"}, "tags": ["unsupported-algorithm"]}
{"id": "hkdf-err-008", "function": "hkdf_expand", "input": {"args": {"algorithm": "SHA256", "prk_hex": "077709362c2e32df0ddc3f0dc47bba6390b6c73bb50f9c3122ec844ad7c2b3e5", "info_hex": "", "length": 32}}, "expected": {"error": "UnsupportedAlgorithm"}, "tags": ["unsupported-algorithm"]}
{"id": "hkdf-err-009", "function": "hkdf", "input": {"args": {"algorithm": "md5", "salt_hex": "", "ikm_hex": "0b0b0b0b", "info_hex": "", "length": 16}}, "expected": {"error": "UnsupportedAlgorithm"}, "tags": ["unsupported-algorithm"]}
```
