---
feature: canra-aes
status: stable
keywords: [aes, Aes, AesGcm, ctr, gcm, aead, canra, SavedSpec, test vectors]
category: crypto
---

# AES, AES-CTR and AES-GCM held to the saved spec `canra/aes`

## Documentation

`Aes` (`stdlib/crypto/aes/Aes.maxon`) and `AesGcm` (`stdlib/crypto/aes/AesGcm.maxon`) answer the vectors of the saved spec
`canra/aes`, and `SpecText` is that spec's text.

## Tests

<!-- test: canra-aes.vectors -->
<!-- vectors: canra/aes -->
<!-- covers: stdlib/crypto/aes, stdlib/crypto/aead -->
```maxon
type AesAnswers implements SpecAnswers
	static function create() returns Self
		return Self{}
	end 'create'

	function answer(mutates self, vector SpecVector) returns SpecAnswer throws SpecProblem
		match vector.operation 'called'
			"encrypt_block" then return try encrypted(vector.given)
			"decrypt_block" then return try decrypted(vector.given)
			"ctr_xor_key_stream" then return try streamed(vector.given)
			"gcm_seal" or
			"gcm_open" then return try throughAead(vector)
			default throws SpecProblem.unanswered(vector.operation.clone())
		end 'called'
	end 'answer'
end 'AesAnswers'

function encrypted(given SpecValue) returns SpecAnswer throws SpecProblem
	let key = try given.bytesAt("key")
	let cipher = try Aes.create(key) otherwise (refusal) 'badKey'
		return SpecAnswer.refuses(refusal.name)
	end 'badKey'
	let block = try given.bytesAt("block")
	let result = try cipher.encryptBlock(block) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(SpecValue.bytes(result))
end 'encrypted'

function decrypted(given SpecValue) returns SpecAnswer throws SpecProblem
	let key = try given.bytesAt("key")
	let cipher = try Aes.create(key) otherwise (refusal) 'badKey'
		return SpecAnswer.refuses(refusal.name)
	end 'badKey'
	let block = try given.bytesAt("block")
	let result = try cipher.decryptBlock(block) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(SpecValue.bytes(result))
end 'decrypted'

function streamed(given SpecValue) returns SpecAnswer throws SpecProblem
	let key = try given.bytesAt("key")
	let cipher = try Aes.create(key) otherwise (refusal) 'badKey'
		return SpecAnswer.refuses(refusal.name)
	end 'badKey'
	let nonce = try given.bytesAt("nonce")
	let data = try given.bytesAt("data")
	let stated = try given.integerAt("counter")
	let counter = try stated as AesCounter otherwise throw SpecProblem.argument("counter", problem: "is over 32 bits")
	let result = try cipher.xorKeyStream(nonce, counter: counter, data: data) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(SpecValue.bytes(result))
end 'streamed'

function throughAead(vector SpecVector) returns SpecAnswer throws SpecProblem
	let key = try vector.given.bytesAt("key")
	let cipher = try AesGcm.create(key) otherwise (refusal) 'badKey'
		return SpecAnswer.refuses(refusal.name)
	end 'badKey'
	match vector.operation 'called'
		"gcm_seal" then return try sealed(cipher, given: vector.given)
		"gcm_open" then return try opened(cipher, given: vector.given)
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

function checkAes() throws TestFailure
	var spec = try SavedSpec.of(SpecText, name: "canra/aes")
	spec.leaveOut(SpecSet.argument("counter", value: "4294967296"), reason: "AesCounter holds 32 bits, so the call does not compile")
	try spec.check(AesAnswers.create())
end 'checkAes'

function main() returns ExitCode
	try checkAes() otherwise return 1
	return 0
end 'main'
```
```exitcode
0
```
