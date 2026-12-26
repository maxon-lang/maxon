---
feature: sha2
status: stable
keywords: [sha256, sha384, sha512, sha2, Digest, HashAlgorithm, hash, crypto, digest, incremental]
category: crypto
---

# SHA-2 — SHA-384, SHA-512 and the incremental `Digest`

## Documentation

| Call | Meaning |
|---|---|
| `sha256(data)` | the 32-byte SHA-256 digest of `data` |
| `sha384(data)` | the 48-byte SHA-384 digest of `data` |
| `sha512(data)` | the 64-byte SHA-512 digest of `data` |
| `Digest.create(algorithm)` | a fresh incremental state for a `HashAlgorithm`: `sha256`, `sha384` or `sha512` |
| `digest.update(data)` | appends `data` to the message; an empty `data` changes nothing |
| `digest.finalize()` | the digest of every byte passed to `update`, in order |

The digests follow FIPS 180-4. A `Digest` gives the one-shot digest of the concatenation of its chunks, however
the message was split. Using a `Digest` after `finalize()` is a programming error.

SHA-256 compresses on the CPU's SHA instructions where it has them (SHA-NI on x64, the ARMv8 SHA2 extension on
arm64) and on a portable compression otherwise; the two give the same digests. SHA-384 and SHA-512 compress
on arm64's SHA-512 instructions where the processor has them, and on the portable compression otherwise, with the same digests.

`specs/canra-sha-2.md` holds the digests, of a whole message and of one split into chunks, to the vectors of the
saved spec `canra/sha-2`; the cases here hold a million letters, the panics of a finalized `Digest` and the two
SHA-256 compressions.

## Tests

<!-- test: sha2.a-million-letters -->
<!-- manual: runs 4.3 s: a million letters hashed twice, which is computing and not waiting -->
RFC 6234 TEST3: a million repetitions of `a`, hashed in one call and as a thousand chunks of a thousand.
```maxon
function toHex(bytes ByteArray) returns String
	var text = ""
	for byte in bytes 'eachByte'
		text = "{text}{byte:02x}"
	end 'eachByte'
	return text
end 'toHex'

typealias Repetition = int(0 to 1000000)

function letters(count Repetition) returns ByteArray
	var bytes = ByteArray.create(0)
	for _ in 0 upto count 'eachLetter'
		bytes.push(0x61)
	end 'eachLetter'
	return bytes
end 'letters'

function oneShot(algorithm HashAlgorithm, data ByteArray) returns ByteArray
	return match algorithm 'innerOneShot'
		sha256 gives sha256(data)
		sha384 gives sha384(data)
		sha512 gives sha512(data)
	end 'innerOneShot'
end 'oneShot'

function chunked(algorithm HashAlgorithm, chunk ByteArray) returns ByteArray
	var digest = Digest.create(algorithm)
	for _ in 0 upto 1000 'eachChunk'
		digest.update(chunk)
	end 'eachChunk'
	return digest.finalize()
end 'chunked'

function main() returns ExitCode
	let million = letters(1000000)
	let thousand = letters(1000)
	for algorithm in HashAlgorithm.allCases 'eachAlgorithm'
		print("{algorithm.name} one-shot [{toHex(oneShot(algorithm, data: million))}]\n")
		print("{algorithm.name} chunked [{toHex(chunked(algorithm, chunk: thousand))}]\n")
	end 'eachAlgorithm'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
sha256 one-shot [cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0]
sha256 chunked [cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0]
sha384 one-shot [9d0e1809716474cb086e834e310a4a1ced149e9c00f248527972cec5704c2a5b07b8b3dc38ecc4ebae97ddd87f3d8985]
sha384 chunked [9d0e1809716474cb086e834e310a4a1ced149e9c00f248527972cec5704c2a5b07b8b3dc38ecc4ebae97ddd87f3d8985]
sha512 one-shot [e718483d0ce769644e2e42c7bc15b4638e1f98b13b2044285632a803afa973ebde0ff244877ea60a4cb0432ce577c31beb009c5c2c49aa2e4eadb217ad8cc09b]
sha512 chunked [e718483d0ce769644e2e42c7bc15b4638e1f98b13b2044285632a803afa973ebde0ff244877ea60a4cb0432ce577c31beb009c5c2c49aa2e4eadb217ad8cc09b]
```

<!-- test: sha2.digest-panics-when-finalized-twice -->
A second `finalize()` on one `Digest` is a programming error, so it panics rather than returning a digest.
```maxon
function main() returns ExitCode
	var d = Digest.create(HashAlgorithm.sha256)
	_ = d.finalize()
	_ = d.finalize()
	return 0
end 'main'
```
```exitcode
2
```
```stdout
```
```stderr
panic at Sha2.maxon:454: Digest.finalize was called after finalize
Stack trace:
  in stdlib.crypto.sha2::Digest.requireOpen
  in stdlib.crypto.sha2::Digest.finalize
  in export::main
```

<!-- test: sha2.digest-panics-on-update-after-finalize -->
An `update()` after `finalize()` is a programming error, so it panics rather than extending a finished message.
```maxon
function main() returns ExitCode
	var d = Digest.create(HashAlgorithm.sha256)
	_ = d.finalize()
	d.update([0x61])
	return 0
end 'main'
```
```exitcode
2
```
```stdout
```
```stderr
panic at Sha2.maxon:454: Digest.update was called after finalize
Stack trace:
  in stdlib.crypto.sha2::Digest.requireOpen
  in stdlib.crypto.sha2::Digest.update
  in export::main
```

<!-- test: sha2.sha256-compressions-agree-on-the-fips-vectors -->
<!-- tier: stdlib -->
SHA-256 has two compressions: the SHA instructions (SHA-NI on x64, the ARMv8 SHA2 extension on arm64) where
the CPU has them, and the portable one everywhere else. `Digest.create` takes the hardware one when it can,
and `Digest.build(algorithm, software: true)` forces the portable one. Both give the FIPS 180-4 digests — the
empty message, `abc`, the two-block example and a million `a`s fed as a thousand chunks — and agree at every
length around the block and padding boundaries.
```maxon
typealias LengthList = Array with Count

function toHex(bytes ByteArray) returns String
	var text = ""

	for byte in bytes 'eachByte'
		text = "{text}{byte:02x}"
	end 'eachByte'

	return text
end 'toHex'

function letters(count Count) returns ByteArray
	var bytes = ByteArray.create(0)

	for _ in 0 upto count 'eachLetter'
		bytes.push(0x61)
	end 'eachLetter'

	return bytes
end 'letters'

function digestOf(mutates digest Digest, chunk ByteArray, times Count) returns String
	for _ in 0 upto times 'eachChunk'
		digest.update(chunk)
	end 'eachChunk'

	return toHex(digest.finalize())
end 'digestOf'

function report(name String, chunk ByteArray, times Count)
	var hardwareDigest = Digest.create(HashAlgorithm.sha256)
	var softwareDigest = Digest.build(HashAlgorithm.sha256, software: true)
	let hardware = digestOf(hardwareDigest, chunk: chunk, times: times)
	let software = digestOf(softwareDigest, chunk: chunk, times: times)
	print("{name} [{hardware}] agree: {hardware == software}\n")
end 'report'

function main() returns ExitCode
	report("empty", chunk: ByteArray.create(0), times: 1)
	report("abc", chunk: "abc".toByteArray(), times: 1)
	report("two-block", chunk: "abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq".toByteArray(), times: 1)
	report("million", chunk: letters(1000), times: 1000)

	let lengths = LengthList from [1, 55, 56, 63, 64, 65, 119, 120, 127, 128, 129, 1000]
	var disagreements = 0 as Count

	for length in lengths 'eachLength'
		let message = letters(length)
		var hardwareDigest = Digest.create(HashAlgorithm.sha256)
		var softwareDigest = Digest.build(HashAlgorithm.sha256, software: true)
		let hardware = digestOf(hardwareDigest, chunk: message, times: 1)
		let software = digestOf(softwareDigest, chunk: message, times: 1)

		if hardware != software 'differs'
			disagreements = try disagreements + 1 otherwise panic("out of range")
		end 'differs'
	end 'eachLength'

	print("boundary disagreements={disagreements}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
empty [e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855] agree: true
abc [ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad] agree: true
two-block [248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1] agree: true
million [cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0] agree: true
boundary disagreements=0
```

<!-- test: sha2.the-hardware-and-software-compressions-agree -->
<!-- tier: stdlib -->
A SHA-256 `Digest` says whether it compresses on the SHA instructions: `Digest.create` does where the CPU has them, and `Digest.build(algorithm, software: true)` never does.
```maxon
function hardwareExpected() returns bool
	#if arch(x64) or arch(arm64)
		return __Builtins.cpuHasSha()
	#else
		return false
	#endif
end 'hardwareExpected'

function main() returns ExitCode
	print("sha256 hardware as the cpu allows: {Digest.create(HashAlgorithm.sha256).usesHardware() == hardwareExpected()}\n")
	print("forced software: {not Digest.build(HashAlgorithm.sha256, software: true).usesHardware()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
sha256 hardware as the cpu allows: true
forced software: true
```
