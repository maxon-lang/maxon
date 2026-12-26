---
feature: canra-rsa
status: stable
keywords: [rsa, Rsa, RsaError, pkcs1v15, pss, HashAlgorithm, canra, SavedSpec, test vectors]
category: crypto
---

# RSA signatures held to the saved spec `canra/rsa`

## Documentation

`Rsa` (`stdlib/crypto/rsa/Rsa.maxon`) answers the vectors of the saved spec `canra/rsa`, and `SpecText` is that spec's text.

### `Rsa` — RSA signatures (RFC 8017)

| Call | Meaning |
|---|---|
| `Rsa.verifyPkcs1v15(publicKey, hash: h, message: m, signature: s)` | whether `s` is the RSASSA-PKCS1-v1_5 signature of `m` under the DER SubjectPublicKeyInfo `publicKey` |
| `Rsa.verifyPss(publicKey, hash: h, message: m, signature: s)` | whether `s` is the RSASSA-PSS signature of `m`, with MGF1 over `h` and a salt as long as the digest |
| `Rsa.signPkcs1v15(privateKey, hash: h, message: m)` | the RSASSA-PKCS1-v1_5 signature of `m` under the DER PKCS #8 `privateKey`, exactly as long as the modulus |
| `Rsa.signPss(privateKey, hash: h, message: m, salt: salt)` | the RSASSA-PSS signature of `m` under the DER PKCS #8 `privateKey`, exactly as long as the modulus |

A public key is an `rsaEncryption` SubjectPublicKeyInfo with NULL parameters, a modulus of 2048 to 4096 bits
that is odd, and an odd exponent `e` with `3 <= e < n`. A private key is a PKCS #8 `PrivateKeyInfo` holding a
two-prime `RSAPrivateKey` with the same modulus and exponent rules, whose values agree: `p * q == n`,
`e * d == 1` modulo `p - 1` and `q - 1`, `dP` and `dQ` are `d` reduced modulo `p - 1` and `q - 1`, and
`qInv * q == 1` modulo `p`. Both are strict DER, read with `DerReader`.

The checks run in order, and the first that fails decides the `RsaError`:

1. the key: `invalidPublicKey` or `invalidPrivateKey`;
2. the signature length for verification, `invalidSignatureLength` unless it is exactly the modulus length;
   the salt length for PSS signing, `invalidSaltLength` unless it is exactly the digest length.
   `signPkcs1v15` has no second check.

Every other malformed signature verifies as `false`, never an error.

## Tests

<!-- test: canra-rsa.vectors -->
<!-- vectors: canra/rsa parts=4 -->
<!-- covers: stdlib/crypto/rsa -->
```maxon
type RsaAnswers implements SpecAnswers
	static function create() returns Self
		return Self{}
	end 'create'

	function answer(mutates self, vector SpecVector) returns SpecAnswer throws SpecProblem
		match vector.operation 'called'
			"sign_pkcs1v15" then return try signedPkcs1v15(vector.given)
			"sign_pss" then return try signedPss(vector.given)
			"verify_pkcs1v15" then return try verifiedPkcs1v15(vector.given)
			"verify_pss" then return try verifiedPss(vector.given)
			default throws SpecProblem.unanswered(vector.operation.clone())
		end 'called'
	end 'answer'
end 'RsaAnswers'

function hashOf(given SpecValue, name String) returns HashAlgorithm throws SpecProblem
	match try given.textAt(name) 'hash'
		"sha256" then return HashAlgorithm.sha256
		"sha384" then return HashAlgorithm.sha384
		"sha512" then return HashAlgorithm.sha512
		default throws SpecProblem.argument(name.clone(), problem: "names no hash of HashAlgorithm")
	end 'hash'
end 'hashOf'

function signedPkcs1v15(given SpecValue) returns SpecAnswer throws SpecProblem
	let hash = try hashOf(given, name: "hash")
	let key = try given.bytesAt("private_key_der")
	let message = try given.bytesAt("message")
	let result = try Rsa.signPkcs1v15(key, hash: hash, message: message) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(SpecValue.bytes(result))
end 'signedPkcs1v15'

function signedPss(given SpecValue) returns SpecAnswer throws SpecProblem
	let hash = try hashOf(given, name: "hash")
	let key = try given.bytesAt("private_key_der")
	let message = try given.bytesAt("message")
	let salt = try given.bytesAt("salt")
	let result = try Rsa.signPss(key, hash: hash, message: message, salt: salt) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(SpecValue.bytes(result))
end 'signedPss'

function verifiedPkcs1v15(given SpecValue) returns SpecAnswer throws SpecProblem
	let hash = try hashOf(given, name: "hash")
	let key = try given.bytesAt("public_key_der")
	let message = try given.bytesAt("message")
	let signature = try given.bytesAt("signature")
	let result = try Rsa.verifyPkcs1v15(key, hash: hash, message: message, signature: signature) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(SpecValue.flag(result))
end 'verifiedPkcs1v15'

function verifiedPss(given SpecValue) returns SpecAnswer throws SpecProblem
	let hash = try hashOf(given, name: "hash")
	let key = try given.bytesAt("public_key_der")
	let message = try given.bytesAt("message")
	let signature = try given.bytesAt("signature")
	let result = try Rsa.verifyPss(key, hash: hash, message: message, signature: signature) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(SpecValue.flag(result))
end 'verifiedPss'

function checkRsa() throws TestFailure
	var spec = try SavedSpec.of(SpecText, name: "canra/rsa")
	spec.leaveOut(SpecSet.argument("hash", value: "sha1"), reason: "HashAlgorithm has no SHA-1, so the call does not compile")
	spec.leaveOut(SpecSet.error("UnsupportedHash"), reason: "HashAlgorithm holds no other hash, so the call does not compile")
	try spec.check(RsaAnswers.create())
end 'checkRsa'

function main() returns ExitCode
	try checkRsa() otherwise return 1
	return 0
end 'main'
```
```exitcode
0
```
