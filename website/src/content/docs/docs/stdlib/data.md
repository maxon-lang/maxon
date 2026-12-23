---
title: Data, Encoding & Crypto
description: JSON, Base64, PEM, the SHA-2 hash functions, HMAC, HKDF, and seeded hashing.
sidebar:
  order: 6
---

## Json

An RFC 8259 JSON parser and serializer. A `JsonDoc` owns a flat arena of `JsonNode`s; an array or object
refers to its children by `JsonNodeId`. Walk a document through the `JsonDoc` accessors.

### Json

| Method | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Json.parse(text String)` | `JsonDoc` | `JsonError` | Parse a document; `doc.root` is the top-level value. A number reads as the float nearest its decimal value; one too large for a float is `invalidNumber`, and one too small reads as zero. |
| `Json.stringify(doc JsonDoc)` | `String` | — | Compact output of the tree at `doc.root`. NaN and infinities are written as `null`. |
| `Json.stringifyPrettyNode(doc JsonDoc, root JsonNodeId)` | `String` | — | Indented output (two spaces per level) of the subtree at `root`. |
| `Json.quote(text String)` | `String` | — | `text` as one quoted JSON string value, with `"`, `\` and control characters escaped. |
| `Json.appendQuoted(text String, mutates into ByteArray)` | — | — | `Json.quote(text)` written after the bytes of `into`, with no `String` made. |

### JsonDoc

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `JsonDoc.create()` | `JsonDoc` | — | An empty document. |
| `nodes` | field, `Array with JsonNode` | — | The arena. |
| `root` | field, `JsonNodeId` | — | The top-level node's id, set by a parse. For an array or object it is the last node added, because children are added before their parent. Assign it when building. |
| `add(consumes node JsonNode)` | `JsonNodeId` | — | Move the node into the arena and return its id. |
| `get(id JsonNodeId)` | `borrowed JsonNode` | — | The node, lent in place (`clone()` it to keep a copy); an id outside the arena panics. |
| `rootKind()` | `JsonKind` | — | The kind of the root node. |
| `getChild(parent JsonNodeId, key String)` | `JsonNodeId` | `JsonAccessError` | An object member's id: `notObject` or `missingKey`. |
| `hasChild(parent JsonNodeId, key String)` | `bool` | — | Whether `parent` is an object holding `key`; `false` for any other kind of node. |
| `getString(parent, key:)` | `String` | `JsonAccessError` | A string member; `wrongType` for another kind. |
| `getInt(parent, key:)` | `int(i64.min to i64.max)` | `JsonAccessError` | A number member, truncated toward zero. |
| `getBool(parent, key:)` | `bool` | `JsonAccessError` | A boolean member. |
| `arrayLength(id JsonNodeId)` | `Count` | `JsonAccessError` | `notArray` for another kind. |
| `arrayAt(id JsonNodeId, index)` | `JsonNodeId` | `JsonAccessError` | `outOfBounds` past the end. |

### JsonNode

| Member | Description |
|--------|-------------|
| `kind` | `JsonKind` |
| `boolValue` | Set for `jsonBool` |
| `numberValue` | Set for `jsonNumber` (a `JsonFloat`) |
| `stringValue` | Set for `jsonString` |
| `children` | `JsonNodeIdArray`, for `jsonArray` and `jsonObject` |
| `keys` | `StringArray`, parallel to `children`, for `jsonObject` |
| `JsonNode.nullNode()` | A `null` |
| `JsonNode.boolNode(value bool)` | A boolean |
| `JsonNode.numberNode(value JsonFloat)` | A number |
| `JsonNode.stringNode(consumes value String)` | A string |
| `JsonNode.arrayNode(consumes children JsonNodeIdArray)` | An array of already-added nodes |
| `JsonNode.objectNode(consumes keys StringArray, consumes children JsonNodeIdArray)` | An object; the key at index `i` names the child at index `i` |

### JsonKind

`JsonKind` tells which payload field of a `JsonNode` holds its value; `match` on it before reading one.

```maxon
enum JsonKind
	jsonNull
	jsonBool
	jsonNumber
	jsonString
	jsonArray
	jsonObject
end 'JsonKind'
```

### JsonError

`JsonError` is what `Json.parse` throws.

```maxon
enum JsonError implements Error
	unexpectedChar
	unexpectedEof
	invalidEscape
	invalidNumber
	invalidSurrogate
	trailingContent
end 'JsonError'
```

### JsonAccessError

`JsonAccessError` is what the typed accessors of `JsonDoc` throw.

```maxon
enum JsonAccessError implements Error
	notObject
	notArray
	missingKey
	wrongType
	outOfBounds
end 'JsonAccessError'
```

### Aliases

| Name | Definition |
|------|------------|
| `JsonNodeId` | `int(0 to u64.max)`, implementing `ElementIndex` |
| `JsonNodeIdArray` | `Array with JsonNodeId` |
| `JsonInt` | `int(i64.min to i64.max)` |
| `JsonFloat` | `float(f64.min to f64.max)` |
| `IndentDepth` | `int(0 to u64.max)` |

### UTF-8 helpers

The text scanners of the library are public so that a program scanning a `String` by byte steps by the same rule.

| Function | Returns | Description |
|----------|---------|-------------|
| `utf8SequenceWidth(s String, pos BytePos)` | `Utf8SequenceWidth` | The number of bytes of the well-formed UTF-8 sequence (RFC 3629) that starts at the byte `pos` of `s`, 1 to 4, or 0 where none does: a continuation byte, a lead no sequence starts with, an overlong form, a surrogate, a value past U+10FFFF, or a sequence the string ends inside. |
| `utf8ByteLengthAt(s String, pos BytePos)` | `ByteWidth`, 1 to 4 | The width `utf8SequenceWidth` gives, and 1 where it gives 0, so a scan that steps by it moves past a malformed byte alone. |
| `utf8DecodeAt(s String, pos BytePos)` | `Codepoint` | The code point of the sequence that starts at `pos`, and for a byte that starts no well-formed sequence that byte itself. |
| `utf8AppendCodepoint(codepoint Codepoint, mutates out ByteArray)` | — | Appends the UTF-8 encoding of `codepoint` to `out`. A surrogate (U+D800 to U+DFFF) has no encoding and panics. |

| Name | Definition |
|------|------------|
| `Utf8SequenceWidth` | `int(0 to 4)` |

### Parsing and building a document

```maxon
function main() returns ExitCode
	let doc = try Json.parse("\{\"name\": \"maxon\", \"stars\": 42, \"tags\": [\"a\", \"b\"]\}") otherwise (e) 'bad'
		print("invalid JSON: {e}\n")
		return 1
	end 'bad'
	let name = try doc.getString(doc.root, key: "name") otherwise "?"
	let stars = try doc.getInt(doc.root, key: "stars") otherwise 0
	let tags = try doc.getChild(doc.root, key: "tags") otherwise 0
	let second = try doc.arrayAt(tags, index: 1) otherwise 0
	print("{doc.rootKind()} {name} {stars} {doc.get(second).stringValue}\n")
	var built = JsonDoc.create()
	var keys = StringArray.create(0)
	var children = JsonNodeIdArray.create(0)
	keys.push("ok")
	children.push(built.add(JsonNode.boolNode(true)))
	keys.push("score")
	children.push(built.add(JsonNode.numberNode(1.5)))
	let root = built.add(JsonNode.objectNode(keys, children: children))
	built.root = root
	print("{Json.stringify(built)}\n")
	return 0
end 'main'
```

Output: `jsonObject maxon 42 b` and `{"ok":true,"score":1.5}`.

## Base64

`Base64` converts between bytes and base64 text with the standard alphabet and `=` padding (RFC 4648
section 4).

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Base64.encode(data ByteArray)` | `String` | — | The canonical encoding: padded to a multiple of 4 characters, on one line, with the unused bits of the last symbol zero. |
| `Base64.decode(text String)` | `ByteArray` | `Base64Error` | The bytes `text` encodes. It accepts exactly the strings `encode` produces. |

### Base64Error

`Base64Error` is what `Base64.decode` throws. Decoding is strict, and its checks run in a fixed order, so every input has exactly one error:

| `Base64Error` case | When |
|--------------------|------|
| `invalidSymbol` | A character outside the alphabet, whitespace and line breaks included. |
| `invalidLength` | A length other than a multiple of 4, unpadded input included. |
| `invalidPadding` | `=` anywhere but as one or two final characters, or non-zero pad bits in the last symbol. |

```maxon
function main() returns ExitCode
	let text = Base64.encode("Maxon".toByteArray())
	let back = try Base64.decode(text) otherwise return 1
	print("{text} {String.from(back)}\n")
	let unpadded = try Base64.decode("TWF4b24") otherwise (e) 'refused'
		print("{e}\n")
		return 0
	end 'refused'
	print("{unpadded.count()}\n")
	return 1
end 'main'
```

Output: `TWF4b24= Maxon` and `invalidLength`.

## Hex

`Hex` converts between bytes and hexadecimal text, two digits to a byte with the high digit first, as Go's
`encoding/hex` does.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Hex.encode(data ByteArray)` | `String` | — | The digits of `data`, two to a byte, in lower case. |
| `Hex.decode(text String)` | `ByteArray` | `HexError` | The bytes `text` spells, each digit in either case. |

### HexError

`HexError` is what `Hex.decode` throws.

| `HexError` case | When |
|-----------------|------|
| `invalidSymbol` | A byte that is no hexadecimal digit, wherever it stands, whitespace and a `0x` prefix included. |
| `invalidLength` | An odd number of digits, where every byte is a digit. |

```maxon
function main() returns ExitCode
	let text = Hex.encode("Maxon".toByteArray())
	let back = try Hex.decode("4D61786F6E") otherwise return 1
	print("{text} {String.from(back)}\n")
	let odd = try Hex.decode("abc") otherwise (e) 'refused'
		print("{e}\n")
		return 0
	end 'refused'
	print("{odd.count()}\n")
	return 1
end 'main'
```

Output: `4d61786f6e Maxon` and `invalidLength`.

## Pem

`Pem` reads and writes PEM text (RFC 7468): the `-----BEGIN CERTIFICATE-----` blocks that carry
certificates and keys, each a label and a base64 body.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Pem.decode(text String)` | `PemBlocks` | `PemError` | Every block in `text`, in order, duplicate labels kept. A text with no blocks gives an empty list. |
| `Pem.encode(label String, data ByteArray)` | `String` | `PemError` | One block: the BEGIN line, the base64 of `data` in lines of 64 characters, and the END line, each ending in LF. |

### PemBlock

A `PemBlock` is one block of PEM text.

| Member | Returns | Description |
|--------|---------|-------------|
| `label` | field, `String` | The text between `-----BEGIN ` and `-----`, such as `CERTIFICATE`. |
| `bytes` | field, `ByteArray` | The decoded body. |

| Name | Definition |
|------|------------|
| `PemBlocks` | `Array with PemBlock` |

### PemError

`PemError` is what `Pem.decode` and `Pem.encode` throw.

`decode` accepts LF and CRLF line endings and a last line with no line break. Text before, between and
after blocks is skipped, including a stray END line and a malformed BEGIN line. Trailing spaces and tabs
after a boundary's `-----` are allowed, and whitespace anywhere in a body is removed before the body is
decoded with `Base64.decode`.

| `PemError` case | When |
|-----------------|------|
| `unterminatedBlock` | A BEGIN line with no END line before the next BEGIN line or the end of the text. |
| `labelMismatch` | A line inside a block that starts with `-----END ` and names anything but the block's exact label. |
| `invalidBody` | A body that fails strict base64 decoding once whitespace is removed. |
| `invalidLabel` | `encode` only: a label RFC 7468 refuses. A label is empty, or printable ASCII characters joined by single spaces or hyphens. |

### Writing and reading a block

```maxon
function main() returns ExitCode
	let text = try Pem.encode("PUBLIC KEY", data: "key bytes".toByteArray()) otherwise return 1
	print(text)
	let blocks = try Pem.decode("a comment line\n{text}") otherwise return 1
	for block in blocks 'each'
		print("{block.label}: {String.from(block.bytes)}\n")
	end 'each'
	return 0
end 'main'
```

Output:

```
-----BEGIN PUBLIC KEY-----
a2V5IGJ5dGVz
-----END PUBLIC KEY-----
PUBLIC KEY: key bytes
```

## Der

`DerReader` reads DER, the strict binary encoding of ASN.1 (ITU-T X.690 section 10) that certificates and
keys use, one element at a time. Each read consumes the next element, checks its tag, and checks it against
the DER rules; a constructed element is entered as a new reader over its content.

### DerReader

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `DerReader.create(bytes ByteArray)` | `DerReader` | — | A reader positioned at the first element of `bytes`. |
| `isAtEnd()` | `bool` | — | Whether every element has been read. |
| `finish()` | — | `DerError` | `trailingData` unless every element has been read. |
| `peekHeader()` | `DerHeader` | `DerError` | The next element's header, leaving the element unread. |
| `enterSequence()` | `DerReader` | `DerError` | A reader over the content of the next element, a SEQUENCE. |
| `enterSet()` | `DerReader` | `DerError` | A reader over the content of the next element, a SET. The order of a SET OF is not checked. |
| `enterExplicit(tagNumber DerTagNumber)` | `DerReader` | `DerError` | A reader over the content of the next element, a constructed context-specific `[tagNumber]`, the explicit tag X.509 writes. |
| `readInteger()` | `ByteArray` | `DerError` | A non-negative INTEGER's big-endian magnitude, without its sign octet. Zero is one zero octet. |
| `readObjectIdentifier()` | `ByteArray` | `DerError` | An OBJECT IDENTIFIER's content octets, such as `2a864886f70d010101` for `rsaEncryption`. |
| `readNull()` | — | `DerError` | Consumes a NULL. |
| `readBitString()` | `DerBitString` | `DerError` | A primitive BIT STRING. |
| `readOctetString()` | `ByteArray` | `DerError` | A primitive OCTET STRING's content. |
| `readUtcTime()` | `UnixSeconds` | `DerError` | A UTCTime `YYMMDDHHMMSSZ`. Years `50` to `99` are 1950 to 1999 and `00` to `49` are 2000 to 2049 (RFC 5280 section 4.1.2.5.1). |
| `readGeneralizedTime()` | `UnixSeconds` | `DerError` | A GeneralizedTime `YYYYMMDDHHMMSSZ`. Fractional seconds, which RFC 5280 forbids, are refused. |
| `readSignedInteger()` | `ByteArray` | `DerError` | An INTEGER of either sign, as its content octets: minimal big-endian two's complement. |
| `readBoolean()` | `bool` | `DerError` | A BOOLEAN, whose one content octet is `00` or `ff`. |
| `readString()` | `String` | `DerError` | A UTF8String, PrintableString, IA5String, TeletexString (each octet one ISO 8859-1 character), BMPString (UTF-16BE) or UniversalString (UTF-32BE), decoded. |
| `readElement()` | `ByteArray` | `DerError` | The next element, whatever its tag, as its whole encoding: identifier, length and content octets. |
| `readImplicit(tagNumber DerTagNumber)` | `ByteArray` | `DerError` | The content of a primitive context-specific `[tagNumber]`, the implicit tag X.509 writes on a key identifier or a dNSName. |
| `readImplicitBitString(tagNumber DerTagNumber)` | `DerBitString` | `DerError` | A primitive context-specific `[tagNumber]` holding an implicitly tagged BIT STRING. |
| `readImplicitSignedInteger(tagNumber DerTagNumber)` | `ByteArray` | `DerError` | A primitive context-specific `[tagNumber]` holding an implicitly tagged INTEGER, as `readSignedInteger` answers it. |

### DerHeader

A `DerHeader` is the identifier and length octets of one element, as `peekHeader` returns them.

| Member | Returns | Description |
|--------|---------|-------------|
| `tagClass` | field, `DerTagClass` | The class of the tag. |
| `tagNumber` | field, `DerTagNumber` | The tag number within its class. |
| `length` | field, `DerLength` | The number of content octets. |
| `isConstructed()` | `bool` | Whether the element holds further elements rather than content octets. |

### DerBitString

A `DerBitString` is a BIT STRING's content: whole octets, the last of which may carry unused low bits, always zero.

| Member | Returns | Description |
|--------|---------|-------------|
| `bytes()` | `ByteArray` | The octets after the unused-bits octet. |
| `unusedBits` | field, `DerUnusedBits` | How many low bits of the last octet are not part of the string. |

### DerTagClass

`DerTagClass` is the class bits of an identifier octet (X.690 section 8.1.2.2).

```maxon
enum DerTagClass
	universal
	application
	contextSpecific
	private
end 'DerTagClass'
```

| Name | Definition |
|------|------------|
| `DerTagNumber` | `int(0 to u32.max)` |
| `DerLength` | `int(0 to u64.max)`, implementing `Count` |
| `DerUnusedBits` | `int(0 to 7)` |

### DerError

`DerError` is what a `DerReader` throws when the element it was asked to read breaks the rules.

| `DerError` case | When |
|-----------------|------|
| `truncated` | The input ends inside a header, or an element's content runs past the input or past the element holding it. |
| `indefiniteLength` | The length octet `0x80`, BER's indefinite form. |
| `nonMinimalLength` | A long-form length the short form or fewer octets could carry. |
| `nonMinimalTagNumber` | A high-tag-number form holding a number below 31, or one with a leading `0x80` octet. |
| `tagNumberTooLarge` | A tag number above `DerTagNumber`. |
| `unexpectedTag` | The element is not the type the read asked for, the constructed form of a primitive type included. |
| `trailingData` | `finish` found an element left. |
| `emptyInteger` | An INTEGER with no content octets. |
| `nonMinimalInteger` | An INTEGER with a redundant leading `00` or `ff` octet. |
| `negativeInteger` | An INTEGER whose sign bit is set. |
| `invalidNull` | A NULL with content. |
| `invalidBitString` | A BIT STRING with no unused-bits octet, more than 7 unused bits, unused bits and no data, or a set unused bit. |
| `invalidObjectIdentifier` | An empty OBJECT IDENTIFIER, a subidentifier with a leading `0x80` octet, or a last octet with its continuation bit set. |
| `invalidTime` | A time not in the form above, or a date or clock time that does not exist. |
| `invalidBoolean` | A BOOLEAN that is not one octet of `00` or `ff`. |
| `invalidString` | Text outside its string type: malformed UTF-8, a PrintableString character outside `A-Z a-z 0-9`, space and `' ( ) + , - . / : = ?`, an IA5String octet above `7f`, a BMPString or UniversalString of partial units, or a surrogate or a value above U+10FFFF. |

### Reading a SEQUENCE

```maxon
function main() returns ExitCode
	var outer = DerReader.create(ByteArray from [0x30, 0x06, 0x02, 0x01, 0x05, 0x02, 0x01, 0x80])
	var numbers = try outer.enterSequence() otherwise return 1
	let first = try numbers.readInteger() otherwise return 1
	print("{Hex.encode(first)} {numbers.isAtEnd()}\n")
	_ = try numbers.readInteger() otherwise (e) 'refused'
		print("{e}\n")
		return 0
	end 'refused'
	return 1
end 'main'
```

Output: `05 false` and `negativeInteger`.

## Key material

Where the CPU has the instructions they need, `Aes`, `AesGcm`, `ChaCha20`, `ChaCha20Poly1305`'s encryption, `Hmac`, `Hkdf`
and Ed25519's hashes of the private key and of its nonce's input do their work on a key in routines of the runtime that clear
what they used. Once such a routine has returned, it leaves nothing of a key on the thread's stack, on its signal stack or in
the registers a call may change.

The promise ends there. None of the following is cleared:

- **Memory the program owns.** Key arrays, the key schedules and other values a cipher holds, and arrays derived from a key
  keep their bytes when they are dropped.
- **What `sha256`, `sha384`, `sha512`, `sha1` and a `Digest` hash.** They take data that is no key: a secret hashed by
  them directly is not cleared. `hmac` and `hkdf` take a key and clear what the CPU's instructions used of it.
- **The library's portable code**, whose stack frames keep what it computed with: the bitsliced AES and GHASH, the portable
  ChaCha20 and SHA rounds (which run where the CPU lacks the instructions), Poly1305, the elliptic curves, RSA, DER and PEM
  reading, and TLS's key schedule and PRF.
- **A program run by `maxon interp` or built for `wasm32-wasi`**, which run the portable code alone.
- **A process that a panic ends**, which stops before anything is cleared.

## Sha2

The SHA-2 hash functions of FIPS 180-4. `sha256`, `sha384` and `sha512` hash a whole `ByteArray`; a
`Digest` takes the message in chunks. SHA-256 runs on the CPU's SHA-256 instructions where it has them
(SHA-NI on x64, the ARMv8 SHA2 extension on arm64) and in portable code elsewhere, with the same digest
either way.

| Function | Returns | Description |
|----------|---------|-------------|
| `sha256(data ArrayView with Byte)` | `ByteArray` | The 32-byte SHA-256 digest. |
| `sha384(data ArrayView with Byte)` | `ByteArray` | The 48-byte SHA-384 digest. |
| `sha512(data ArrayView with Byte)` | `ByteArray` | The 64-byte SHA-512 digest. |
| `sha1(data ArrayView with Byte)` | `ByteArray` | The 20-byte SHA-1 digest. SHA-1 is broken: two messages with one digest can be made, so it is here only to work with what names things by it (git's object names, old protocols), never to protect anything; use `sha256` there. |

### HashAlgorithm

`HashAlgorithm` names one of the SHA-2 functions for `Digest`, [`hmac`](#hmac) and the [HKDF](#hkdf)
functions.

```maxon
enum HashAlgorithm
	sha256
	sha384
	sha512
end 'HashAlgorithm'
```

| Member | Returns | Description |
|--------|---------|-------------|
| `blockBytes()` | `HashBlockBytes` | The block the function compresses: 64 bytes for `sha256`, 128 for `sha384` and `sha512`. |
| `digestBytes()` | `HashDigestBytes` | The digest size: 32, 48 or 64 bytes. |

| Name | Definition |
|------|------------|
| `HashBlockBytes` | `int(64 to 128)`, implementing `Count` |
| `HashDigestBytes` | `int(32 to 64)`, implementing `Count` |

### Digest

A `Digest` hashes a message fed in chunks. The digest depends only on the bytes passed to `update`, so
every way of splitting a message gives its one-call digest.

| Member | Returns | Description |
|--------|---------|-------------|
| `Digest.create(algorithm HashAlgorithm)` | `Digest` | A new hash of the empty message, sharing nothing with any other. |
| `Digest.createSha1()` | `Digest` | A new SHA-1 hash of the empty message; see `sha1` for why SHA-1 is only for work that names things by it. |
| `usesHardware()` | `bool` | Whether this digest uses the processor's SHA instructions for compression. The choice is made when the digest is created and depends on the algorithm and processor. |
| `update(data ArrayView with Byte)` | — | Feed `data` into the hash. An empty `data` leaves it unchanged. |
| `finalize()` | `ByteArray` | The digest of every byte passed to `update`, in order. |

`finalize` ends a `Digest`: a later `update` or `finalize` on it panics.

```maxon
function main() returns ExitCode
	var digest = Digest.create(HashAlgorithm.sha256)
	digest.update("a".toByteArray())
	digest.update("bc".toByteArray())
	print("{Hex.encode(digest.finalize())}\n")
	print("{sha384("abc".toByteArray()).count()} {sha512("abc".toByteArray()).count()}\n")
	return 0
end 'main'
```

Output: `ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad`, the SHA-256 digest of `abc`,
and `48 64`.

## Hmac

`hmac` computes a message authentication code (RFC 2104, FIPS 198-1) over a SHA-2 function, and
`constantTimeEqual` checks a received code against the computed one.

| Function | Returns | Description |
|----------|---------|-------------|
| `hmac(algorithm HashAlgorithm, key ByteArray, message ByteArray)` | `ByteArray` | The full-length HMAC of `message` under `key`: `algorithm.digestBytes()` bytes. A key of any length is accepted; one longer than `algorithm.blockBytes()` is hashed first. |
| `constantTimeEqual(a ByteArray, b ByteArray)` | `bool` | Whether `a` and `b` hold the same bytes. For equal lengths every byte pair is compared, so the running time reveals the length and nothing else. |

Compare codes with `constantTimeEqual`: a comparison that stops at the first differing byte tells an
attacker how much of a forged code was right.

```maxon
function main() returns ExitCode
	let key = "Jefe".toByteArray()
	let tag = hmac(HashAlgorithm.sha256, key: key, message: "what do ya want for nothing?".toByteArray())
	let received = hmac(HashAlgorithm.sha256, key: key, message: "what do ya want for nothing?".toByteArray())
	print("{Hex.encode(tag)} {constantTimeEqual(tag, b: received)}\n")
	return 0
end 'main'
```

Output: `5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843 true`.

## Hkdf

HKDF (RFC 5869) derives keys from secret input: `hkdfExtract` concentrates it into a pseudorandom key,
and `hkdfExpand` stretches that key into the bytes asked for, bound to an `info` string. `hkdf` does
both.

| Function | Returns | Throws | Description |
|----------|---------|--------|-------------|
| `hkdfExtract(algorithm HashAlgorithm, salt ByteArray, inputKeyMaterial ByteArray)` | `ByteArray` | — | The pseudorandom key: the HMAC of `inputKeyMaterial` keyed by `salt`. An empty salt gives the same key as `algorithm.digestBytes()` zero bytes. |
| `hkdfExpand(algorithm HashAlgorithm, pseudoRandomKey ByteArray, info ByteArray, length HkdfOutputLength)` | `ByteArray` | `HkdfError` | `length` bytes of key material. A shorter output is a prefix of a longer one from the same inputs. |
| `hkdf(algorithm HashAlgorithm, salt ByteArray, inputKeyMaterial ByteArray, info ByteArray, length HkdfOutputLength)` | `ByteArray` | `HkdfError` | `hkdfExpand` of `hkdfExtract`, with `length` checked before anything is derived. |

`length` reaches 255 times `algorithm.digestBytes()`: 8160 bytes for SHA-256, 12240 for SHA-384 and
16320 for SHA-512. A longer one throws `HkdfError.outputTooLong`.

| Name | Definition |
|------|------------|
| `HkdfOutputLength` | `int(0 to 16321)`, implementing `Count` |

### HkdfError

`HkdfError` is what `hkdfExpand` and `hkdf` throw.

```maxon
enum HkdfError implements Error
	outputTooLong
end 'HkdfError'
```

### Deriving a key

```maxon
function main() returns ExitCode
	let secret = "shared secret".toByteArray()
	let key = try hkdf(HashAlgorithm.sha256, salt: ByteArray.create(0), inputKeyMaterial: secret, info: "client key".toByteArray(), length: 16) otherwise return 1
	print("{key.count()}\n")
	_ = try hkdf(HashAlgorithm.sha256, salt: ByteArray.create(0), inputKeyMaterial: secret, info: ByteArray.create(0), length: 8161) otherwise (e) 'refused'
		print("{e}\n")
		return 0
	end 'refused'
	return 1
end 'main'
```

Output: `16` and `outputTooLong`.

## Rsa

`Rsa` verifies RSA signatures under RSASSA-PKCS1-v1_5 and RSASSA-PSS, and makes signatures under both
(RFC 8017), over SHA-256, SHA-384 or SHA-512. PSS uses MGF1 over the same hash and a salt as long as the
digest, the parameters of TLS 1.3's `rsa_pss_rsae_*` schemes; PKCS #1 v1.5 is the `rsa_pkcs1_*` schemes of
TLS 1.2.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Rsa.verifyPkcs1v15(publicKey ByteArray, hash HashAlgorithm, message ByteArray, signature ByteArray)` | `bool` | `RsaError` | Whether `signature` is the PKCS #1 v1.5 signature of `message`. The expected encoded block is built and compared whole, so no lenient parse of the signature's block can accept a forgery. |
| `Rsa.verifyPss(publicKey ByteArray, hash HashAlgorithm, message ByteArray, signature ByteArray)` | `bool` | `RsaError` | Whether `signature` is the PSS signature of `message`. A signature made with another salt length is `false`. |
| `Rsa.signPkcs1v15(privateKey ByteArray, hash HashAlgorithm, message ByteArray)` | `ByteArray` | `RsaError` | The PKCS #1 v1.5 signature of `message`, exactly as long as the modulus. The signature is a function of the key, the hash and the message alone. |
| `Rsa.signPss(privateKey ByteArray, hash HashAlgorithm, message ByteArray, salt ByteArray)` | `ByteArray` | `RsaError` | The PSS signature of `message`, exactly as long as the modulus. Pass `hash.digestBytes()` fresh bytes from `Random.bytes` as `salt` for every signature. |

A public key is a DER SubjectPublicKeyInfo (RFC 5280), the form a certificate carries: `rsaEncryption` with
NULL parameters, a modulus of 2048 to 4096 bits that is odd, and an odd exponent `e` with `3 <= e < n`. A
private key is a DER PKCS #8 `PrivateKeyInfo` without attributes, holding a two-prime `RSAPrivateKey` with
the same modulus and exponent rules whose values agree: `p * q == n`, `e * d == 1` modulo `p - 1` and
`q - 1`, `dP` and `dQ` are `d` reduced modulo `p - 1` and `q - 1`, and `qInv * q == 1` modulo `p`. PEM keys
are decoded with [`Pem`](#pem) first.

### RsaError

`RsaError` is what the `Rsa` functions throw. The checks run in order and the first that fails is thrown:

| `RsaError` case | When |
|-----------------|------|
| `invalidPublicKey` | The public key breaks any rule above, or is not strict DER. |
| `invalidPrivateKey` | The private key breaks any rule above, or is not strict DER. |
| `invalidSignatureLength` | Verification only: the signature is not exactly as long as the modulus. |
| `invalidSaltLength` | `signPss` only: the salt is not exactly `hash.digestBytes()` long. |

Every other wrong signature, including one whose value is not below the modulus, verifies as `false`.

`signPkcs1v15` and `signPss` take time independent of the private key: the exponentiation walks the
exponent in fixed 4-bit windows, picks each table entry by masking every entry, and never branches or
indexes memory on a secret value. The input is blinded by a random factor drawn from `Random.bytes`, and
the signature is checked with the public exponent before it is returned. When the operating system cannot
supply random bytes, `signPkcs1v15` and `signPss` panic.

```maxon
function main() returns ExitCode
	let message = "hello".toByteArray()
	_ = try Rsa.verifyPss(ByteArray.create(0), hash: HashAlgorithm.sha256, message: message, signature: ByteArray.create(0)) otherwise (e) 'refused'
		print("{e}\n")
		return 0
	end 'refused'
	return 1
end 'main'
```

Output: `invalidPublicKey`.

## AesGcm

AES-GCM (NIST SP 800-38D) with a 12-byte nonce and a 16-byte tag, implementing [`Aead`](#aead).
`AesGcm.create(key ByteArray)` takes a 16-, 24- or 32-byte key and throws `AeadError.invalidKeyLength`
for any other. `seal` accepts up to 2^36 − 32 bytes of plaintext, the most its 32-bit block counter
covers. The AES block, counter-mode and Galois-mode (GHASH) operations run on AES-NI on x64 (with PCLMULQDQ, SSSE3 and SSE4.1)
and on the ARMv8 Crypto extension on arm64 (with PMULL) when the CPU provides them, and on a
constant-time software cipher otherwise, including on `wasm32-wasi`; on either path the time taken does
not depend on the key or the data. For `open` the result is also the authentication check.

`sealInto(output ByteArray, at ElementIndex, nonce ByteArray, plaintext ByteArray, additionalData ByteArray)`
writes what `seal` returns into `output` from index `at`, an array the caller owns and may reuse from one call
to the next: the bytes before `at` stay, `output` ends with the tag, and an `output` that ends before `at` is
zero-filled up to it. It throws the errors `seal` throws, and leaves `output` as it was when it does. On the
hardware path `sealInto` allocates nothing when `output` already has the sealed length. `nonce`, `plaintext` and
`additionalData` are read as they were at the call, including when one of them is `output` itself.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `AesGcm.create(key ByteArray)` | `AesGcm` | `AeadError` | The cipher for a 16-, 24- or 32-byte `key`; any other length is `invalidKeyLength`. |
| `seal(nonce ArrayView with Byte, plaintext ArrayView with Byte, additionalData ArrayView with Byte)` | `ByteArray` | `AeadError` | The ciphertext of `plaintext` followed by the 16-byte tag over it and `additionalData`; a nonce of any size but 12 bytes is `invalidNonceLength`. |
| `sealInto(mutates output ByteArray, at ElementIndex, nonce ArrayView with Byte, plaintext ArrayView with Byte, additionalData ArrayView with Byte)` | — | `AeadError` | What `seal` returns, written into `output` from index `at`, as described above. |
| `open(nonce ArrayView with Byte, sealed ArrayView with Byte, additionalData ArrayView with Byte)` | `ByteArray` | `AeadError` | The plaintext of what `seal` returned, or `authenticationFailed` when the tag does not match; no plaintext is released on failure. |
| `sealInPlace(mutates buffer ByteArray, from ElementIndex, until ElementIndex, nonce ArrayView with Byte, additionalData ArrayView with Byte)` | — | `AeadError` | Encrypts `buffer`'s bytes from `from` to `until` where they are and writes the 16-byte tag into the 16 bytes from `until`; the buffer is never grown. On any error `buffer` is exactly as given. |
| `openInPlace(mutates buffer ByteArray, from ElementIndex, until ElementIndex, nonce ArrayView with Byte, additionalData ArrayView with Byte)` | — | `AeadError` | Decrypts the ciphertext in `buffer`'s bytes from `from` to `until` - 16 where it is, checking the 16-byte tag that follows it. A tag that does not match zeroes that range before `authenticationFailed` is thrown. |

### Aes

`Aes` is the AES block cipher (FIPS 197) under one key. `Aes.create(key ByteArray)` takes a 16-, 24- or 32-byte
key and throws `AesError.invalidKeyLength` for any other. A block is a `ByteArray` of exactly 16 bytes; any other
length throws `AesError.invalidBlockLength`. The cipher runs on AES-NI on x64 and on the ARMv8 Crypto extension on
arm64 when the CPU provides them, and on a constant-time software cipher otherwise, including on `wasm32-wasi`;
on either path the time taken is independent of the key and the data.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Aes.create(key ByteArray)` | `Aes` | `AesError` | The cipher for a 16-, 24- or 32-byte `key` (AES-128, AES-192 or AES-256); any other length is `invalidKeyLength`. |
| `encryptBlock(block ByteArray)` | `ByteArray` | `AesError` | The encryption of one block. |
| `decryptBlock(block ByteArray)` | `ByteArray` | `AesError` | The decryption of one block. |
| `encryptBlockInto(block ByteArray, output ByteArray, at ElementIndex)` | nothing | `AesError` | Writes the encryption of `block` into `output` at index `at`. |
| `decryptBlockInto(block ByteArray, output ByteArray, at ElementIndex)` | nothing | `AesError` | Writes the decryption of `block` into `output` at index `at`. |
| `xorKeyStream(nonce ByteArray, counter AesCounter, data ByteArray)` | `ByteArray` | `AesKeyStreamError` | `data` XORed with the counter-mode key stream of a 12-byte `nonce`, the first block's counter being `counter`. Encryption and decryption are the same call. |

The `Into` forms reuse an array the caller owns: they grow `output` to `at + 16` bytes, zero-filled, when it is
shorter, keep the bytes outside the block, and leave `output` as it was when they throw.

The `Into` forms of `encryptBlock`, `decryptBlock` and `xorKeyStream` write the caller's array.

| Name | Definition |
|------|------------|
| `AesCounter` | `int(0 to u32.max)`, the 32-bit big-endian block counter of counter mode |

| Function | Returns | Description |
|----------|---------|-------------|
| `aesHardwareAvailable()` | `bool` | Whether the CPU has the AES instructions `Aes` and `AesGcm` then run on (AES-NI on x64, the ARMv8 Crypto extension on arm64); `false` on every other target. |

### AesError

```maxon
enum AesError implements Error
	invalidKeyLength
	invalidBlockLength
end 'AesError'
```

`AesError` is what `Aes` throws for a key or a block of the wrong size.

### AesKeyStreamError

```maxon
enum AesKeyStreamError implements Error
	invalidNonceLength
	counterOverflow
end 'AesKeyStreamError'
```

`invalidNonceLength` is a nonce of a size other than 12 bytes, and `counterOverflow` is a stream that would carry the
counter past 2^32 − 1.

### Aead

`Aead` is authenticated encryption with associated data: `seal` encrypts a message and appends a 16-byte
tag over it and the associated data, and `open` checks the tag before decrypting. [`AesGcm`](#aesgcm) and
[`ChaCha20Poly1305`](#chacha20poly1305) implement it. Every key, nonce and message is a `ByteArray`, and
the work takes the same time whatever the key and the data hold.

| Requirement | Returns | Throws | Description |
|-------------|---------|--------|-------------|
| `seal(nonce ArrayView with Byte, plaintext ArrayView with Byte, additionalData ArrayView with Byte)` | `ByteArray` | `AeadError` | The ciphertext of `plaintext`, as long as it, followed by the tag. `additionalData` is authenticated and not encrypted. |
| `open(nonce ArrayView with Byte, sealed ArrayView with Byte, additionalData ArrayView with Byte)` | `ByteArray` | `AeadError` | The plaintext of what `seal` returned, given the same nonce and associated data. |
| `sealInPlace(mutates buffer ByteArray, from ElementIndex, until ElementIndex, nonce ArrayView with Byte, additionalData ArrayView with Byte)` | — | `AeadError` | Encrypts `buffer`'s bytes from `from` to `until` where they are and writes the 16-byte tag over them and `additionalData` into the 16 bytes from `until`. The buffer is never grown; on any error it is exactly as given. |
| `openInPlace(mutates buffer ByteArray, from ElementIndex, until ElementIndex, nonce ArrayView with Byte, additionalData ArrayView with Byte)` | — | `AeadError` | Decrypts the ciphertext in the bytes from `from` to `until` - 16 where it is, checking the tag in the last 16. A tag that does not match zeroes that range before `authenticationFailed` is thrown, so no unauthenticated plaintext is given back. |

The range of an offset form, `from` to `until` and for a seal the 16 bytes after it, must lie in the buffer; that is the
caller's obligation, stated by the requirements `from <= until` and `until <= buffer.count() - 16` (`until <= buffer.count()`
for `openInPlace`), which every call proves at compile time, and not an error the cipher reports.

### AeadError

```maxon
enum AeadError implements Error
	invalidKeyLength
	invalidNonceLength
	plaintextTooLong
	authenticationFailed
end 'AeadError'
```

`AeadError` has four cases: `invalidKeyLength` and `invalidNonceLength` for a key or a 12-byte nonce of
the wrong size, `plaintextTooLong` from `seal` past the cipher's limit, and `authenticationFailed` from
`open` when the tag does not match or `sealed` is shorter than a tag. `open` returns no plaintext unless
the tag matches.

A nonce must never be used twice under one key: two messages sealed under one key and nonce reveal the
XOR of their plaintexts, and let an attacker forge tags.

```maxon
function main() returns ExitCode
	let key = ByteArray.create(32)
	let nonce = ByteArray.create(12)
	let aead = try ChaCha20Poly1305.create(key) otherwise return 1
	let sealed = try aead.seal(nonce, plaintext: "hello".toByteArray(), additionalData: "v1".toByteArray()) otherwise return 1
	let opened = try aead.open(nonce, sealed: sealed, additionalData: "v1".toByteArray()) otherwise return 1
	print("{sealed.count()} {opened.count()}\n")
	let forged = try aead.open(nonce, sealed: sealed, additionalData: "v2".toByteArray()) otherwise (e) 'refused'
		print("{e}\n")
		return 0
	end 'refused'
	print("{forged.count()}\n")
	return 1
end 'main'
```

Output: `21 5` and `authenticationFailed`.

## ChaCha20Poly1305

ChaCha20-Poly1305 (RFC 8439) with a 12-byte nonce and a 16-byte tag, implementing [`Aead`](#aead).
`ChaCha20Poly1305.create(key ByteArray)` takes a 32-byte key, keeping its own copy, and throws
`AeadError.invalidKeyLength` for any other. `seal` accepts up to 2^38 − 64 bytes of plaintext.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `ChaCha20Poly1305.create(key ByteArray)` | `ChaCha20Poly1305` | `AeadError` | The cipher for a copy of a 32-byte `key`; any other length is `invalidKeyLength`. |
| `seal(nonce ArrayView with Byte, plaintext ArrayView with Byte, additionalData ArrayView with Byte)` | `ByteArray` | `AeadError` | The ciphertext of `plaintext` followed by the 16-byte tag over it and `additionalData`; a nonce of any size but 12 bytes is `invalidNonceLength`. |
| `open(nonce ArrayView with Byte, sealed ArrayView with Byte, additionalData ArrayView with Byte)` | `ByteArray` | `AeadError` | The plaintext of what `seal` returned, or `authenticationFailed` when the tag does not match; no plaintext is released on failure. |
| `sealInPlace(mutates buffer ByteArray, from ElementIndex, until ElementIndex, nonce ArrayView with Byte, additionalData ArrayView with Byte)` | — | `AeadError` | Encrypts `buffer`'s bytes from `from` to `until` where they are and writes the 16-byte tag into the 16 bytes from `until`; the buffer is never grown. On any error `buffer` is exactly as given. |
| `openInPlace(mutates buffer ByteArray, from ElementIndex, until ElementIndex, nonce ArrayView with Byte, additionalData ArrayView with Byte)` | — | `AeadError` | Decrypts the ciphertext in `buffer`'s bytes from `from` to `until` - 16 where it is, checking the 16-byte tag that follows it. A tag that does not match zeroes that range before `authenticationFailed` is thrown. |

### ChaCha20

`ChaCha20` is the ChaCha20 stream cipher (RFC 8439) with a 12-byte nonce and a 32-bit block counter.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `ChaCha20.xorKeyStream(key ByteArray, nonce ArrayView with Byte, counter ChaCha20Counter, data ArrayView with Byte)` | `ByteArray` | `ChaCha20Error` | `data` XORed with the key stream of a 32-byte `key` and a 12-byte `nonce`, starting at block `counter`. Encryption and decryption are the same call. |

| Name | Definition |
|------|------------|
| `ChaCha20Counter` | `int(0 to u32.max)`, the ChaCha20 block counter |

### ChaCha20Error

`ChaCha20Error` is what `ChaCha20.xorKeyStream` throws.

```maxon
enum ChaCha20Error implements Error
	invalidKeyLength
	invalidNonceLength
	counterOverflow
end 'ChaCha20Error'
```

`invalidKeyLength` is a key of a size other than 32 bytes, `invalidNonceLength` a nonce of a size other than 12 bytes, and
`counterOverflow` a stream that would carry the counter past 2^32 − 1.

### Poly1305

`Poly1305` is the Poly1305 one-time authenticator (RFC 8439): a 16-byte tag under a 32-byte key used for one message.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Poly1305.mac(key ByteArray, message ByteArray)` | `ByteArray` | `Poly1305Error` | The 16-byte tag of `message` under a 32-byte one-time `key`. A key must never tag two messages. |

### Poly1305Error

`Poly1305Error` is what `Poly1305.mac` throws.

```maxon
enum Poly1305Error implements Error
	invalidKeyLength
end 'Poly1305Error'
```

## X25519

X25519 Diffie-Hellman key agreement (RFC 7748). Keys and the shared secret are 32 bytes, little-endian.

| Function | Returns | Throws | Description |
|----------|---------|--------|-------------|
| `X25519.publicKey(privateKey ByteArray)` | `ByteArray` | `X25519Error` | The public key of a 32-byte private key: the clamped key times the base point `u = 9`. |
| `X25519.sharedSecret(privateKey ByteArray, peerPublicKey ByteArray)` | `ByteArray` | `X25519Error` | The secret shared by a private key and a peer's public key. |

### X25519Error

```maxon
enum X25519Error implements Error
	invalidLength
	allZeroSharedSecret
end 'X25519Error'
```

`X25519Error` is `invalidLength` when a key is not exactly 32 bytes, or `allZeroSharedSecret` when the
secret is 32 zero bytes, which a low-order public key forces (TLS 1.3 requires the check). The private key
is clamped, bit 255 of the public key is ignored, a public key at or above 2^255 − 19 is reduced, and a
public key on the curve's twist is accepted. Both functions run in time independent of the private key.
Derive keys from the shared secret with [`hkdfExtract`](#hkdf), never use it directly.

## Ed25519

Ed25519 key derivation, signing and signature verification (RFC 8032).

| Function | Returns | Throws | Description |
|----------|---------|--------|-------------|
| `Ed25519.verify(publicKey ByteArray, message ByteArray, signature ByteArray)` | `bool` | `Ed25519Error` | Whether a 64-byte signature of `message` is valid under a 32-byte public key. |
| `Ed25519.publicKey(privateKey ByteArray)` | `ByteArray` | `Ed25519Error` | The 32-byte public key of a 32-byte private key. |
| `Ed25519.sign(privateKey ByteArray, message ByteArray)` | `ByteArray` | `Ed25519Error` | The 64-byte signature `R ‖ S` of `message` under a 32-byte private key. |

### Ed25519Error

```maxon
enum Ed25519Error implements Error
	invalidLength
end 'Ed25519Error'
```

`Ed25519Error` has one case, `invalidLength`, for a private or public key that is not 32 bytes or a
signature that is not 64; a 64-byte expanded private key is refused. Any other input to `verify` is
answered with a `bool`: the check is the cofactorless `[S]B = R + [k]A`, with `k` the SHA-512 digest of
`R`, the public key and the message reduced mod `L`. A public key that does not decode, and an `S` at or
above `L`, are `false`. Verification handles public data only and runs in variable time.

`publicKey` and `sign` hash the private key with SHA-512 and use its first half, clamped, as the scalar and
its second half as the nonce prefix, so every 32-byte key is valid, an all-zero one included. The signature
is a function of the key and the message alone, and `S` is below `L`. The base-point multiplications and
the reductions modulo `L` take time independent of the key: every step runs, each multiple of the base point
is picked by a masked scan of its whole precomputed table, and a masked select keeps each reduced value.
`verify` accepts every signature `sign` makes under the key `publicKey` returns.

## EcdhP256

Elliptic-curve Diffie-Hellman over NIST P-256 (secp256r1): the ECC CDH primitive of SP 800-56A with
cofactor 1, as the TLS 1.3 `secp256r1` key share uses it.

| Function | Returns | Throws | Description |
|----------|---------|--------|-------------|
| `EcdhP256.publicKey(privateKey ByteArray)` | `ByteArray` | `EcdhError` | The 65-byte uncompressed SEC 1 point `04 ‖ x ‖ y` of `d · G`, for a 32-byte big-endian private key `d`. |
| `EcdhP256.sharedSecret(privateKey ByteArray, peerPublicKey ByteArray)` | `ByteArray` | `EcdhError` | The shared secret: the 32-byte big-endian x-coordinate of `d · Q`, leading zero bytes kept. |

### EcdhError

```maxon
enum EcdhError implements Error
	invalidPrivateKey
	invalidPublicKey
end 'EcdhError'
```

`EcdhError` is `invalidPrivateKey` for a key that is not 32 bytes or whose value is 0 or at least the group
order `n` (it is never reduced), or `invalidPublicKey` for a peer key that is not 65 bytes starting with
`04` (compressed points included), has a coordinate at least `p`, or is not on the curve. The private key is
checked first. The private key is the caller's to choose, uniformly from `[1, n − 1]`.

Both calls run in time independent of the private key. Derive keys from the shared secret with
[`hkdfExtract`](#hkdf); never use it as a key directly.

```maxon
function main() returns ExitCode
	var alice = ByteArray.create(0)
	alice.growFilled(32, value: 1)
	var bob = ByteArray.create(0)
	bob.growFilled(32, value: 2)
	try 'agree'
		let fromAlice = EcdhP256.sharedSecret(alice, peerPublicKey: EcdhP256.publicKey(bob))
		let fromBob = EcdhP256.sharedSecret(bob, peerPublicKey: EcdhP256.publicKey(alice))
		print("{constantTimeEqual(fromAlice, b: fromBob)}\n")
	end 'agree' otherwise (failure) 'refused'
		match failure 'why'
			invalidPrivateKey then print("bad private key\n")
			invalidPublicKey then print("bad public key\n")
		end 'why'
	end 'refused'
	return 0
end 'main'
```

Output: `true`.

## Ecdsa

ECDSA signature verification (FIPS 186-5) for the two pairs TLS 1.3 uses, `ecdsa_secp256r1_sha256` and
`ecdsa_secp384r1_sha384`.

| Function | Returns | Throws | Description |
|----------|---------|--------|-------------|
| `Ecdsa.verify(curve EcdsaCurve, publicKey ByteArray, message ByteArray, signature ByteArray)` | `bool` | `EcdsaError` | Whether `signature`, a DER `ECDSA-Sig-Value`, is valid for `message` under the uncompressed point `publicKey`. The message is hashed with the curve's hash. |

### EcdsaCurve

`EcdsaCurve` is `p256` (P-256 with SHA-256, 65-byte keys) or `p384` (P-384 with SHA-384, 97-byte keys).

```maxon
enum EcdsaCurve
	p256
	p384
end 'EcdsaCurve'
```

### EcdsaError

```maxon
enum EcdsaError implements Error
	invalidPublicKey
	invalidSignatureEncoding
end 'EcdsaError'
```

`EcdsaError` is the first failure of, in order:

1. `invalidPublicKey`: the key is not `04 ‖ x ‖ y` at the curve's size, has a coordinate at least `p`, or
   is not on the curve;
2. `invalidSignatureEncoding`: the signature is not exactly one strict-DER `SEQUENCE` of two `INTEGER`s,
   each minimal and non-negative, with minimal definite lengths. A negative `INTEGER` is an encoding error.

A well-formed signature whose `r` or `s` is 0 or at least `n` returns `false`; neither is reduced. Both
`s` and `n − s` verify. Verification handles only public data.

## EcdsaP256

Deterministic ECDSA signing on P-256 with SHA-256 (RFC 6979), as a TLS 1.3 server with a P-256 certificate
signs `CertificateVerify`.

| Function | Returns | Throws | Description |
|----------|---------|--------|-------------|
| `EcdsaP256.sign(privateKey ByteArray, message ByteArray)` | `ByteArray` | `EcdsaSignError` | The DER signature of `message` under a 32-byte big-endian private key, with the nonce of RFC 6979 section 3.2 over HMAC-SHA-256. |

### EcdsaSignError

```maxon
enum EcdsaSignError implements Error
	invalidPrivateKey
end 'EcdsaSignError'
```

`EcdsaSignError` has one case, `invalidPrivateKey`: a key that is not 32 bytes or whose value is 0 or at
least `n`. The signature is a function of the key and the message alone; `s` is not normalized to the low
half, and each `INTEGER` is minimal. The nonce, its inverse and the private key are handled in constant
time. [`Ecdsa.verify`](#ecdsa) with `EcdsaCurve.p256` accepts every signature it makes.

## EcdsaP384

Deterministic ECDSA signing on P-384 with SHA-384 (RFC 6979), as a TLS server with a P-384 certificate signs
`CertificateVerify` and `ServerKeyExchange` (`ecdsa_secp384r1_sha384`). It is [`EcdsaP256`](#ecdsap256) with
the curve, the hash and the sizes of P-384.

| Function | Returns | Throws | Description |
|----------|---------|--------|-------------|
| `EcdsaP384.sign(privateKey ByteArray, message ByteArray)` | `ByteArray` | `EcdsaSignError` | The DER signature of `message` under a 48-byte big-endian private key, with the nonce of RFC 6979 section 3.2 over HMAC-SHA-384. |

`EcdsaSignError.invalidPrivateKey` is a key that is not 48 bytes, so a P-256 key is refused rather than
zero-extended, or whose value is 0 or at least `n`. The signature is a function of the key and the message
alone, `s` is not normalized to the low half, and each `INTEGER` is minimal, so a signature is 8 to 104
bytes. The nonce, its inverse and the private key are handled in constant time. [`Ecdsa.verify`](#ecdsa)
with `EcdsaCurve.p384` accepts every signature it makes.

## X509

`X509` decodes X.509 certificates (RFC 5280) and validates the chain a TLS peer presents, the way a TLS
client decides whether to trust a server and a TLS server decides whether to trust a client. Everything is strict DER, read with [`DerReader`](#der); signatures
are checked with [`Ecdsa`](#ecdsa), [`Rsa`](#rsa) and [`Ed25519`](#ed25519).

| Function | Returns | Throws | Description |
|----------|---------|--------|-------------|
| `X509.parse(der ByteArray)` | `Certificate` | `X509Error` | The certificate one DER X.509 v1 or v3 certificate encodes. |
| `X509.verify(leaf ByteArray, intermediates ByteArrays, roots ByteArrays, host X509VerifyHost, now UnixSeconds, purpose X509Purpose = X509Purpose.serverAuth)` | `ByteArrays` | `X509VerifyError` | The chain from `leaf` to one of `roots`, leaf first, each certificate exactly as passed in, valid at `now` for `purpose`: the TLS server `host`, or a TLS client. |

`purpose` is an `X509Purpose`, `serverAuth` (a TLS client verifying a server) or `clientAuth` (a TLS server
verifying a client). `host` is an `X509VerifyHost`: `X509VerifyHost.named(name)` carries the DNS name or IP
address literal a client connected to, and `X509VerifyHost.none` is the absence of one. `serverAuth` needs
`named` and `clientAuth` needs `none`; any other pairing throws `invalidArgument` before the leaf is read.

`parse` runs its steps in order and throws the first failure: the outer structure, the version (v1 or
v3), the serial, the signature algorithm (the TBSCertificate's copy must equal the outer one byte for
byte), issuer, validity, subject, the public key, the unique identifiers, the extensions, and the signature.

### X509Error

`X509Error` is what `X509.parse` throws: the first failing step of its decoding.

| `X509Error` case | When |
|------------------|------|
| `invalidEncoding` | Anything that is not strict DER (definite minimal lengths, single-octet tags, minimal INTEGERs, no encoded DEFAULT, a SET OF in order), an OBJECT IDENTIFIER arc above 2^63 - 1, or not the RFC 5280 structure. RSASSA-PSS parameters are read whole first, so an encoded DEFAULT there is `invalidEncoding` even when the parameters are also unsupported. |
| `unsupportedVersion` | A version other than v1 or v3. |
| `unsupportedAlgorithm` | A signature or key algorithm outside the tables below, or RSASSA-PSS parameters other than SHA-2 with MGF1 over the same hash and a salt as long as the digest. |
| `unhandledCriticalExtension` | A critical extension not listed below, or a critical nameConstraints holding a subtree that is neither a dNSName nor an iPAddress. |
| `duplicateExtension` | Two extensions with the same OID. |

### X509SignatureAlgorithm

A certificate's signature algorithm. The supported ones are `ecdsaWithSha256`, `ecdsaWithSha384`,
`sha256WithRsaEncryption`, `sha384WithRsaEncryption`, `sha512WithRsaEncryption` (with NULL or absent
parameters), `rsassaPssSha256`, `rsassaPssSha384`, `rsassaPssSha512` and `ed25519`. `sha1WithRsaEncryption` and
`unknown`, any other algorithm, parse, as in Go, so a certificate is not refused for an algorithm until its signature
is checked, which refuses both (`X509VerifyError.unsupportedAlgorithm`): a trust anchor's own signature is never checked.

```maxon
enum X509SignatureAlgorithm
	ecdsaWithSha256
	ecdsaWithSha384
	sha256WithRsaEncryption
	sha384WithRsaEncryption
	sha512WithRsaEncryption
	rsassaPssSha256
	rsassaPssSha384
	rsassaPssSha512
	ed25519
	sha1WithRsaEncryption
	unknown
end 'X509SignatureAlgorithm'
```

### X509KeyAlgorithm

The algorithm of a certificate's public key: `rsa`, `ecP256` and `ecP384` (an uncompressed point) and `ed25519`. Key
sizes and whether a point is on its curve are not checked by `parse`. `unknown`, any other key (an elliptic curve other than
P-256 and P-384, DSA, an RSASSA-PSS key, ...), parses, so a certificate is not refused for its key until the key is used,
which refuses it (`X509VerifyError.unsupportedAlgorithm`).

```maxon
enum X509KeyAlgorithm
	rsa
	ecP256
	ecP384
	ed25519
	unknown
end 'X509KeyAlgorithm'
```

### Certificate

A `Certificate` answers each field. `raw`, `version`, `serialNumber`, `signatureAlgorithm`, `issuer`, `notBefore`, `notAfter`, `tbsCertificate` and `signature` are fields, read without parentheses; the rest are functions:

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `raw` | `ByteArray` | — | The whole certificate DER, as `X509.parse` was given it. |
| `version` | `CertificateVersion` | — | 1 or 3. |
| `serialNumber` | `ByteArray` | — | The serial's content octets as encoded: two's complement, of any sign and length. |
| `signatureAlgorithm` | `X509SignatureAlgorithm` | — | The algorithm the issuer signed with. |
| `issuer` | `X509Name` | — | The issuer's name. |
| `subject()` | `X509Name` | — | The subject's name. |
| `notBefore` | `UnixSeconds` | — | The start of the validity period, inclusive. |
| `notAfter` | `UnixSeconds` | — | The end of the validity period, inclusive. |
| `publicKey()` | `X509PublicKey` | — | The subject's public key. |
| `basicConstraints()` | `X509BasicConstraints` | `X509FieldError` | The basicConstraints extension. |
| `keyUsage()` | `X509KeyUsages` | `X509FieldError` | The `X509KeyUsage` bits that are set, in bit order. |
| `extendedKeyUsage()` | `StringArray` | `X509FieldError` | The purposes, dotted decimal, in encoded order. |
| `subjectAltName()` | `X509SubjectAltName` | `X509FieldError` | The subjectAltName extension. Other name forms than a dNSName and an iPAddress are skipped. |
| `authorityKeyId()` | `ByteArray` | `X509FieldError` | The keyIdentifier of the authorityKeyIdentifier extension. |
| `subjectKeyId()` | `ByteArray` | `X509FieldError` | The subjectKeyIdentifier extension. |
| `nameConstraints()` | `X509NameConstraints` | `X509FieldError` | The nameConstraints extension. |
| `tbsCertificate` | `ByteArray` | — | The whole TBSCertificate DER, tag and length included: the signed message. |
| `signature` | `ByteArray` | — | The signatureValue BIT STRING's octets. |

An extension-backed member throws `X509FieldError.absent` when the certificate does not carry the
extension.

### X509Name

An issuer or subject name.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `attributes` | field, `X509Attributes` | — | Every attribute, its RDNs flattened in encoded order. |
| `der()` | `ByteArray` | — | The whole Name DER, tag and length included: what names are compared by. |

### X509Attribute

One AttributeTypeAndValue of a name.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `oid` | field, `String` | — | The attribute type, dotted decimal, such as `2.5.4.3`. |
| `value` | field, `String` | — | The decoded text. |
| `shortName()` | `String` | `X509FieldError` | `CN`, `O`, `OU` or `C` for 2.5.4.3, 2.5.4.10, 2.5.4.11 and 2.5.4.6; `absent` for any other type. |

### X509PublicKey

A certificate's SubjectPublicKeyInfo.

| Member | Returns | Description |
|--------|---------|-------------|
| `algorithm` | field, `X509KeyAlgorithm` | The key's algorithm. |
| `der()` | `ByteArray` | The whole SubjectPublicKeyInfo DER, the form `Rsa` takes. |
| `keyBytes()` | `ByteArray` | The subjectPublicKey: an uncompressed point, 32 Ed25519 bytes or an `RSAPublicKey` DER; for an `unknown` algorithm, its whole octets. |

### X509BasicConstraints

A basicConstraints extension.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `isCertificateAuthority` | field, `bool` | — | Whether `cA` is true. |
| `pathLength()` | `X509PathLength` | `X509FieldError` | The pathLenConstraint; `absent` when there is none. |

### X509KeyUsage

A keyUsage bit, in bit order.

```maxon
enum X509KeyUsage
	digitalSignature
	contentCommitment
	keyEncipherment
	dataEncipherment
	keyAgreement
	keyCertSign
	crlSign
	encipherOnly
	decipherOnly
end 'X509KeyUsage'
```

### X509SubjectAltName

A subjectAltName extension's DNS names and IP addresses.

| Member | Returns | Description |
|--------|---------|-------------|
| `dnsNames()` | `StringArray` | The dNSName entries, in encoded order. |
| `ipAddresses()` | `ByteArrays` | The iPAddress entries, 4 or 16 bytes each, in encoded order. |

### X509NameConstraints

A nameConstraints extension's dNSName and iPAddress subtrees.

| Member | Returns | Description |
|--------|---------|-------------|
| `permittedDnsNames()` | `StringArray` | The dNSName bases of permittedSubtrees, as encoded. |
| `excludedDnsNames()` | `StringArray` | The dNSName bases of excludedSubtrees, as encoded. |
| `permittedIpRanges()` | `ByteArrays` | The iPAddress bases of permittedSubtrees: an address then a mask, 8 or 32 bytes. |
| `excludedIpRanges()` | `ByteArrays` | The iPAddress bases of excludedSubtrees: an address then a mask, 8 or 32 bytes. |

### X509FieldError

An optional field the certificate does not carry.

```maxon
enum X509FieldError implements Error
	absent
end 'X509FieldError'
```

### X509Purpose

Whom `X509.verify` checks a chain for: a TLS server, `serverAuth`, or a client, `clientAuth`.

```maxon
enum X509Purpose
	serverAuth
	clientAuth
end 'X509Purpose'
```

### X509VerifyHost

The name `X509.verify` matches: the DNS name or IP address a client connected to, or `none`.

```maxon
union X509VerifyHost
	named(name String)
	none
end 'X509VerifyHost'
```

### Verifying a chain

`verify` first checks the leaf: it parses (otherwise `invalidCertificate`, or `unsupportedAlgorithm` when
that is why), is valid at `now`, its extended key usage allows `purpose`, and, with `serverAuth`, one of its
subjectAltName entries names `host` — the Common Name is never read. A certificate allows a purpose when it
has no extended key usage extension or lists the purpose's identifier (`serverAuth` 1.3.6.1.5.5.7.3.1,
`clientAuth` 1.3.6.1.5.5.7.3.2) or `anyExtendedKeyUsage`. `host` is an IPv4 or IPv6 literal,
matched against `ipAddresses()` byte for byte, or a DNS name, matched case-insensitively against
`dnsNames()`, where `*` as a whole first label stands for exactly one label and must be followed by at least
two. With `clientAuth` no name is matched and the leaf needs no subjectAltName. Then it builds candidate chains depth first, roots before intermediates, each in the order given, at
most 10 certificates long, linking a certificate to an issuer whose subject DER equals its issuer DER and
whose subjectKeyIdentifier does not contradict its authorityKeyIdentifier. Certificates that do not parse
are left out of the pools. Each link is checked in order: the issuer is valid at `now`, is a CA whose
keyUsage (when present) allows certificate signing, has not exceeded its path length, holds the leaf's names
inside its name constraints, allows `purpose`, and its key verifies the child's signature.
The root is checked like any issuer, except that its own signature is not. The first candidate that passes
is returned; when none does, the first candidate's error is thrown. Every candidate issuer the search
considers counts against a budget of 100, as Go's `maxChainSignatureChecks` does, so a pool of same-named
intermediates cannot make the search exponential; each signature is verified at most once per call.

### X509VerifyError

`X509VerifyError` is what `X509.verify` throws when it refuses a chain.

| `X509VerifyError` case | When |
|------------------------|------|
| `invalidCertificate` | The leaf does not parse. |
| `unsupportedAlgorithm` | The leaf's algorithm is not supported, a P-256 key signs with SHA-384 or a P-384 key with SHA-256, or an issuer's RSA modulus is outside 2048 to 4096 bits. |
| `expired`, `notYetValid` | A certificate in the chain is not valid at `now`. |
| `incompatibleKeyUsage` | A certificate's extended key usage lists neither the purpose nor anyExtendedKeyUsage. |
| `hostnameMismatch` | `serverAuth` only: no subjectAltName entry of the leaf names `host`. |
| `unknownAuthority` | No chain links the leaf to a root. |
| `notAuthorizedToSign` | An issuer is not a CA, or its keyUsage lacks keyCertSign. |
| `pathLengthExceeded` | More intermediates sit below an issuer than its pathLenConstraint allows. |
| `nameConstraintViolation` | A dNSName or iPAddress of the leaf, or `host`, falls outside an issuer's name constraints. |
| `badSignature` | A signature does not verify under its issuer's key. |
| `signatureCheckLimitExceeded` | The search considered more than 100 candidate issuers before a chain passed. |
| `invalidArgument` | `host` and `purpose` disagree: `none` with `serverAuth`, or `named` with `clientAuth`. |
| `platformRefused` | A platform's verifier (the system's trust settings) refused the chain for a status this enum does not name, a revocation among them. No path of the library throws it yet. |

### Name constraints

Name constraints apply to every dNSName and iPAddress of the leaf's subjectAltName and, with `serverAuth`, to
`host`, from every CA in the chain, the root included. A DNS name matches a subtree when its last labels equal the subtree's; a subtree with a
leading `.` needs at least one more label, and an empty one matches every name. A wildcard leaf name is
refused when an excluded subtree lies under it. An address matches a range of its own family whose masked
bits it shares. A CA with only dNSName subtrees leaves addresses unconstrained, and the reverse.

`verify` does not check revocation, certificate policies or Certificate Transparency. Pass the wall clock as
`now` in production; `X509.verify` takes the trusted roots as an argument.

### X509 aliases

| Name | Definition |
|------|------------|
| `ByteArrays` | `Array with ByteArray` |
| `CertificateVersion` | `int(1 to 3)` |
| `X509PathLength` | `int(0 to i64.max)` |
| `X509KeyUsages` | `Array with X509KeyUsage` |
| `X509Attributes` | `Array with X509Attribute` |

### A refused chain

```maxon
function main() returns ExitCode
	let chain = try X509.verify(ByteArray.create(0), intermediates: ByteArrays.create(0), roots: ByteArrays.create(0), host: X509VerifyHost.named("example.com"), now: 1767225600) otherwise (e) 'refused'
		print("{e}\n")
		return 0
	end 'refused'
	print("{chain.count()}\n")
	return 1
end 'main'
```

Output: `invalidCertificate`.

## Hasher

`Hasher` is the process's seeded hash, in the shape of Go's `hash/maphash`, for hash tables and in-process
keys, and it is not cryptographic. It folds from a seed that a program that hashes draws from the system before
`main` (where the system gives it no random bytes, the program ends there with exit code 2 and a panic that says
so), and its result is a `HashValue`, so it differs from run to run. `String.hash()`, `Character.hash()`,
`Array.hash()` and an integer's or a float's `hash()` are seeded folds, and so is a type's own `hash()` that folds its fields with a
`Hasher`.

| Member | Returns | Description |
|--------|---------|-------------|
| `Hasher.create()` | `Hasher` | A hasher at the start of the process fold. |
| `combine(value HashDigest)` | — | Fold in one value. |
| `combineBytes(bytes ByteArray)` | — | Fold in the bytes as one step. |
| `finalize()` | `HashValue` | The fold's 32-bit hash. |

Each step's state seeds the next, so the steps are delimited: `"ab"` then `"c"` hashes apart from `"abc"`
and from `"a"` then `"bc"`. Two folds through the same steps reach one hash within a process.

**Do not send a hash outside the program.** Neither a `finalize()` result nor any `hash()` may be sent to anyone
outside it: the result of an empty fold, `Hasher.create().finalize()`, is half of the process's seed, and a hash
of a value the other side knows lets it search for the seed, so a server that echoes a hash gives the secret away,
and with it which keys collide in the program's maps. For a value that leaves the program use a
[`KeyedHasher`](#keyedhasher) with a seed of its own ([`HashSeed.random()`](#hashseed)), which keeps the process's
seed out of it, or [`sha256`](#sha2), which has no seed. A `KeyedHasher` is not cryptographic either, so a value
that someone must not be able to forge is an [`Hmac`](#hmac)'s.

The seed is what keeps keys chosen to collide from crowding one slot of a [`Map`](/docs/stdlib/collections/#map) or [`Set`](/docs/stdlib/collections/#set).
That resistance covers `String`, `Character`, `Array`, integer and float keys
([Primitive Extensions](/docs/stdlib/runtime/#primitive-extensions)) and keys whose `hash()` is built with `Hasher`.

The tier is chosen once, before `main`: `aes` (`AESENC` on x64, `AESE` and `AESMC` on arm64) when the CPU
has AES, else `software`, which is one function on every target.
Each tier is a different hash. `MAXON_HASH_TIER` forces one, and `MAXON_HASH_SEED` pins the process seed and the seeds
[`HashSeed.random()`](#hashseed) draws. Both are a testing switch: a program reads them only when it was built with the
`--hash-env` flag of `build`, `execute` and `interp`, which the test runners imply for every program they build; a program
built without it draws its secret from the system's entropy and takes the best tier its processor runs.

```maxon
function main() returns ExitCode
	var first = Hasher.create()
	first.combineBytes("ab".toByteArray())
	first.combine(7)
	var second = Hasher.create()
	second.combineBytes("ab".toByteArray())
	second.combine(7)
	print("{first.finalize() == second.finalize()}\n")
	return 0
end 'main'
```

Output: `true`.

### KeyedHasher

`KeyedHasher` is the same fold from a [`HashSeed`](#hashseed) the program supplies, with its whole 64-bit
state: its result is a `HashDigest`, `bits(64)`. It is for a digest the program keeps, resumes, or threads
through expressions.

| Member | Returns | Description |
|--------|---------|-------------|
| `KeyedHasher.create(seed HashSeed)` | `KeyedHasher` | A hasher at the start of a fold from `seed`. |
| `KeyedHasher.resume(state HashDigest)` | `KeyedHasher` | Continue from a value `finalize()` returned. |
| `combine(value HashDigest)` | — | Fold in one value. |
| `combineBytes(bytes ByteArray)` | — | Fold in the bytes as one step. |
| `finalize()` | `HashDigest` | The running state, not post-processed, so `resume(finalize())` continues exactly. |
| `KeyedHasher.empty(seed HashSeed)` | `HashDigest` | The state of an empty fold from `seed`. |
| `KeyedHasher.combined(state HashDigest, value HashDigest)` | `HashDigest` | One step, as an expression. |
| `KeyedHasher.combinedBytes(state HashDigest, bytes ByteArray)` | `HashDigest` | The bytes as one step, as an expression. |

A digest depends on its seed, the steps folded and the hash tier, so it differs between seeds, tiers and
hosts. Two folds from one seed through the same steps reach one digest in any process on the same tier.
Keep a digest beside the seed it came from, and use [`sha256`](#sha2) for a digest that is the same
everywhere.

```maxon
function main() returns ExitCode
	let seed = HashSeed.random()
	var hasher = KeyedHasher.create(seed)
	hasher.combineBytes("ab".toByteArray())
	hasher.combine(7)
	let direct = KeyedHasher.combined(KeyedHasher.combinedBytes(KeyedHasher.empty(seed), bytes: "ab".toByteArray()), value: 7)
	print("{hasher.finalize() == direct}\n")
	return 0
end 'main'
```

Output: `true`.

### HashSeed

Every `KeyedHasher` fold starts from a `HashSeed`.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `HashSeed.random()` | `HashSeed` | — | With `MAXON_HASH_SEED` unset or empty, or in a program built without `--hash-env`, 64 bits of fresh entropy from the operating system; when the operating system refuses it, the program ends with exit code 2 and a panic on stderr, `the operating system refused to supply the entropy for a hash seed`. Under a pin, the next seed of the sequence the pin fixes: the n-th draw of a process, whichever thread makes it, is the same seed on every run and on every hash tier, each draw differs from the pinned seed, and two pins draw two different sequences. Every call is a draw that advances the sequence, a call whose result is discarded included. |
| `toBytes()` | `ByteArray` | — | The seed as exactly 8 bytes. |
| `HashSeed.fromBytes(bytes ByteArray)` | `HashSeed` | `HashSeedError` | The seed 8 bytes spell; any other count throws `HashSeedError.wrongByteCount`. |

A seed written with `toBytes` and read back with `fromBytes` is the same seed, so a seed stored beside the
digests it made keys them in a later process on the same tier. The compiler's
build cache keeps its seed this way.

### HashSeedError

`HashSeedError` is what `HashSeed.fromBytes` throws for a count of bytes other than 8.

```maxon
enum HashSeedError implements Error
	wrongByteCount
end 'HashSeedError'
```
