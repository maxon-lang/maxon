---
feature: canra-hmac
status: stable
keywords: [hmac, hkdf, hkdfExtract, hkdfExpand, constantTimeEqual, HashAlgorithm, canra, SavedSpec, test vectors]
category: crypto
---

# HMAC and HKDF held to the saved spec `canra/hmac`

## Documentation

`hmac` and `constantTimeEqual` (`stdlib/crypto/sha2/Hmac.maxon`), and `hkdf`, `hkdfExtract` and `hkdfExpand`
(`stdlib/crypto/sha2/Hkdf.maxon`), answer the vectors of the saved spec `canra/hmac`, and `SpecText` is that spec's text.
The vectors of `constant_time_equal` hold its answer and say nothing of its time.

### HMAC and constant-time comparison

| Call | Meaning |
|---|---|
| `hmac(algorithm, key: key, message: message)` | the full-length HMAC (RFC 2104, FIPS 198-1) of `message` under `key`, over the `HashAlgorithm`'s hash: 32, 48 or 64 bytes |
| `constantTimeEqual(a, b: b)` | `true` when `a` and `b` have the same length and the same bytes, in time that depends only on their lengths |

A key longer than the hash's block size (64 bytes for SHA-256, 128 for SHA-384 and SHA-512) is hashed first; a
shorter one, the empty key included, is zero-padded to the block size. A received tag is checked with
`constantTimeEqual`, never with an ordinary comparison, which stops at the first difference.

### HKDF — extract-and-expand key derivation

| Call | Meaning |
|---|---|
| `hkdfExtract(algorithm, salt: salt, inputKeyMaterial: ikm)` | the pseudorandom key `HMAC(salt, ikm)` (RFC 5869 section 2.2); an empty salt is the hash's length in zero bytes |
| `hkdfExpand(algorithm, pseudoRandomKey: prk, info: info, length: n)` | `n` bytes of output keying material (RFC 5869 section 2.3) |
| `hkdf(algorithm, salt: salt, inputKeyMaterial: ikm, info: info, length: n)` | `hkdfExpand` of `hkdfExtract`, in one call |

`length` is an `HkdfOutputLength`. A length above 255 times the hash's length (8160 for SHA-256, 12240 for
SHA-384, 16320 for SHA-512) throws `HkdfError.outputTooLong`; `hkdf` checks it before deriving anything. A
length of 0 gives empty bytes.

## Tests

<!-- test: canra-hmac.vectors -->
<!-- vectors: canra/hmac -->
<!-- covers: stdlib/crypto/sha2/Hmac.maxon, stdlib/crypto/sha2/Hkdf.maxon -->
```maxon
type HmacAnswers implements SpecAnswers
	static function create() returns Self
		return Self{}
	end 'create'

	function answer(mutates self, vector SpecVector) returns SpecAnswer throws SpecProblem
		match vector.operation 'called'
			"hmac" then return try tagged(vector.given)
			"constant_time_equal" then return try compared(vector.given)
			"hkdf_extract" then return try extracted(vector.given)
			"hkdf_expand" then return try expanded(vector.given)
			"hkdf" then return try derived(vector.given)
			default throws SpecProblem.unanswered(vector.operation.clone())
		end 'called'
	end 'answer'
end 'HmacAnswers'

function hashOf(given SpecValue, name String) returns HashAlgorithm throws SpecProblem
	match try given.textAt(name) 'hash'
		"sha256" then return HashAlgorithm.sha256
		"sha384" then return HashAlgorithm.sha384
		"sha512" then return HashAlgorithm.sha512
		default throws SpecProblem.argument(name.clone(), problem: "names no hash of HashAlgorithm")
	end 'hash'
end 'hashOf'

function tagged(given SpecValue) returns SpecAnswer throws SpecProblem
	let algorithm = try hashOf(given, name: "algorithm")
	let key = try given.bytesAt("key")
	let message = try given.bytesAt("message")
	return SpecAnswer.gives(SpecValue.bytes(hmac(algorithm, key: key, message: message)))
end 'tagged'

function compared(given SpecValue) returns SpecAnswer throws SpecProblem
	let a = try given.bytesAt("a")
	let b = try given.bytesAt("b")
	return SpecAnswer.gives(SpecValue.flag(constantTimeEqual(a, b: b)))
end 'compared'

function extracted(given SpecValue) returns SpecAnswer throws SpecProblem
	let algorithm = try hashOf(given, name: "algorithm")
	let salt = try given.bytesAt("salt")
	let keyMaterial = try given.bytesAt("ikm")
	return SpecAnswer.gives(SpecValue.bytes(hkdfExtract(algorithm, salt: salt, inputKeyMaterial: keyMaterial)))
end 'extracted'

function expanded(given SpecValue) returns SpecAnswer throws SpecProblem
	let algorithm = try hashOf(given, name: "algorithm")
	let key = try given.bytesAt("prk")
	let info = try given.bytesAt("info")
	let stated = try given.integerAt("length")
	let length = try stated as HkdfOutputLength otherwise throw SpecProblem.argument("length", problem: "is outside HkdfOutputLength")
	let result = try hkdfExpand(algorithm, pseudoRandomKey: key, info: info, length: length) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(SpecValue.bytes(result))
end 'expanded'

function derived(given SpecValue) returns SpecAnswer throws SpecProblem
	let algorithm = try hashOf(given, name: "algorithm")
	let salt = try given.bytesAt("salt")
	let keyMaterial = try given.bytesAt("ikm")
	let info = try given.bytesAt("info")
	let stated = try given.integerAt("length")
	let length = try stated as HkdfOutputLength otherwise throw SpecProblem.argument("length", problem: "is outside HkdfOutputLength")
	let result = try hkdf(algorithm, salt: salt, inputKeyMaterial: keyMaterial, info: info, length: length) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(SpecValue.bytes(result))
end 'derived'

function checkHmac() throws TestFailure
	var spec = try SavedSpec.of(SpecText, name: "canra/hmac")
	spec.leaveOut(SpecSet.error("UnsupportedAlgorithm"), reason: "HashAlgorithm holds no other hash, so the call does not compile")
	try spec.check(HmacAnswers.create())
end 'checkHmac'

function main() returns ExitCode
	try checkHmac() otherwise return 1
	return 0
end 'main'
```
```exitcode
0
```
