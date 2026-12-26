---
feature: canra-chacha20-poly1305
status: stable
keywords: [chacha20, poly1305, ChaCha20, Poly1305, ChaCha20Poly1305, aead, canra, SavedSpec, test vectors]
category: crypto
---

# ChaCha20, Poly1305 and their AEAD held to the saved spec `canra/chacha20-poly1305`

## Documentation

`ChaCha20` (`stdlib/crypto/chacha/ChaCha20.maxon`), `Poly1305` and `ChaCha20Poly1305` (`stdlib/crypto/poly1305/`) answer the
vectors of the saved spec `canra/chacha20-poly1305`, and `SpecText` is that spec's text.

### `ChaCha20` — the RFC 8439 stream cipher

| Call | Meaning |
|---|---|
| `ChaCha20.xorKeyStream(key, nonce: n, counter: c, data: d)` | `d` XORed with the ChaCha20 keystream of a 32-byte key and a 12-byte nonce, starting at block `c` |

Encryption and decryption are the same call. `counter` is a `ChaCha20Counter`, `int(0 to u32.max)`. The call
throws a `ChaCha20Error`, and the first check that fails decides it:

1. a key that is not exactly 32 bytes: `invalidKeyLength`;
2. a nonce that is not exactly 12 bytes: `invalidNonceLength`;
3. data that needs a block past `2^32 - 1`: `counterOverflow`. The counter never wraps.

### `Poly1305` — the RFC 8439 one-time authenticator

| Call | Meaning |
|---|---|
| `Poly1305.mac(key, message: m)` | the 16-byte Poly1305 tag of `m` under a 32-byte one-time key |

A key that is not exactly 32 bytes throws `Poly1305Error.invalidKeyLength`. A key MUST authenticate one message
only.

### `ChaCha20Poly1305` — ChaCha20-Poly1305 authenticated encryption

`ChaCha20Poly1305.create(key)` is the RFC 8439 section 2.8 `Aead` for a 32-byte key, with a 12-byte nonce and a
16-byte tag. The `Aead` interface is what `ChaCha20Poly1305` and `AesGcm` implement:

| Call | Meaning |
|---|---|
| `aead.seal(nonce, plaintext: p, additionalData: a)` | the ciphertext of `p` followed by the 16-byte tag over it and `a` |
| `aead.open(nonce, sealed: s, additionalData: a)` | the plaintext of `s`, only when its tag verifies against `a` |

Each throws an `AeadError`, and the first check that fails decides it:

1. a key that is not exactly 32 bytes, at `create`: `invalidKeyLength`;
2. a nonce that is not exactly 12 bytes: `invalidNonceLength`;
3. for `seal`, a plaintext longer than `2^38 - 64` bytes: `plaintextTooLong`;
4. for `open`, sealed input shorter than 16 bytes or a tag that does not verify: `authenticationFailed`.

`open` compares the tag in constant time and returns no plaintext when it fails. A changed ciphertext, tag,
additional data, nonce or key are one error. A nonce MUST NOT be reused under one key.

## Tests

<!-- test: canra-chacha20-poly1305.vectors -->
<!-- vectors: canra/chacha20-poly1305 -->
<!-- covers: stdlib/crypto/chacha, stdlib/crypto/poly1305, stdlib/crypto/aead -->
```maxon
type ChaChaAnswers implements SpecAnswers
	static function create() returns Self
		return Self{}
	end 'create'

	function answer(mutates self, vector SpecVector) returns SpecAnswer throws SpecProblem
		match vector.operation 'called'
			"chacha20_xor_key_stream" then return try streamed(vector.given)
			"poly1305_mac" then return try authenticated(vector.given)
			"seal" or
			"open" then return try throughAead(vector)
			default throws SpecProblem.unanswered(vector.operation.clone())
		end 'called'
	end 'answer'
end 'ChaChaAnswers'

function streamed(given SpecValue) returns SpecAnswer throws SpecProblem
	let key = try given.bytesAt("key")
	let nonce = try given.bytesAt("nonce")
	let data = try given.bytesAt("data")
	let stated = try given.integerAt("counter")
	let counter = try stated as ChaCha20Counter otherwise throw SpecProblem.argument("counter", problem: "is over 32 bits")
	let result = try ChaCha20.xorKeyStream(key, nonce: nonce, counter: counter, data: data) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(SpecValue.bytes(result))
end 'streamed'

function authenticated(given SpecValue) returns SpecAnswer throws SpecProblem
	let key = try given.bytesAt("key")
	let message = try given.bytesAt("message")
	let result = try Poly1305.mac(key, message: message) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(SpecValue.bytes(result))
end 'authenticated'

function throughAead(vector SpecVector) returns SpecAnswer throws SpecProblem
	let key = try vector.given.bytesAt("key")
	let cipher = try ChaCha20Poly1305.create(key) otherwise (refusal) 'badKey'
		return SpecAnswer.refuses(refusal.name)
	end 'badKey'
	match vector.operation 'called'
		"seal" then return try sealed(cipher, given: vector.given)
		"open" then return try opened(cipher, given: vector.given)
		default throws SpecProblem.unanswered(vector.operation.clone())
	end 'called'
end 'throughAead'

function sealed(cipher Aead, given SpecValue) returns SpecAnswer throws SpecProblem
	let nonce = try given.bytesAt("nonce")
	let plaintext = try given.bytesAt("plaintext")
	let additionalData = try given.bytesAt("aad")
	let result = try cipher.seal(nonce, plaintext: plaintext, additionalData: additionalData) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(SpecValue.bytes(result))
end 'sealed'

function opened(cipher Aead, given SpecValue) returns SpecAnswer throws SpecProblem
	let nonce = try given.bytesAt("nonce")
	let sealed = try given.bytesAt("sealed")
	let additionalData = try given.bytesAt("aad")
	let result = try cipher.open(nonce, sealed: sealed, additionalData: additionalData) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(SpecValue.bytes(result))
end 'opened'

function checkChaCha() throws TestFailure
	var spec = try SavedSpec.of(SpecText, name: "canra/chacha20-poly1305")
	spec.leaveOut(SpecSet.argument("counter", value: "4294967296"), reason: "ChaCha20Counter holds 32 bits, so the call does not compile")
	try spec.check(ChaChaAnswers.create())
end 'checkChaCha'

function main() returns ExitCode
	try checkChaCha() otherwise return 1
	return 0
end 'main'
```
```exitcode
0
```
