---
feature: canra-ecdh
status: stable
keywords: [ecdh, EcdhP256, EcdhError, p256, key agreement, canra, SavedSpec, test vectors]
category: crypto
---

# ECDH held to the saved spec `canra/ecdh`

## Documentation

`EcdhP256` (`stdlib/crypto/curves/NistCurves.maxon`) answers the vectors of the saved spec `canra/ecdh` on P-256, and
`SpecText` is that spec's text.

## Tests

<!-- test: canra-ecdh.vectors -->
<!-- vectors: canra/ecdh -->
<!-- covers: stdlib/crypto/curves -->
```maxon
type EcdhAnswers implements SpecAnswers
	static function create() returns Self
		return Self{}
	end 'create'

	function answer(mutates self, vector SpecVector) returns SpecAnswer throws SpecProblem
		match vector.operation 'called'
			"public_key" then return try published(vector.given)
			"shared_secret" then return try shared(vector.given)
			default throws SpecProblem.unanswered(vector.operation.clone())
		end 'called'
	end 'answer'
end 'EcdhAnswers'

function requireP256(given SpecValue) throws SpecProblem
	if (try given.textAt("curve")) != "P-256" then throw SpecProblem.argument("curve", problem: "is not P-256, the one curve of EcdhP256")
end 'requireP256'

function published(given SpecValue) returns SpecAnswer throws SpecProblem
	try requireP256(given)
	let key = try given.bytesAt("private_key")
	let result = try EcdhP256.publicKey(key) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(SpecValue.bytes(result))
end 'published'

function shared(given SpecValue) returns SpecAnswer throws SpecProblem
	try requireP256(given)
	let key = try given.bytesAt("private_key")
	let peer = try given.bytesAt("peer_public_key")
	let result = try EcdhP256.sharedSecret(key, peerPublicKey: peer) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(SpecValue.bytes(result))
end 'shared'

function checkEcdh() throws TestFailure
	var spec = try SavedSpec.of(SpecText, name: "canra/ecdh")
	spec.leaveOut(SpecSet.argument("curve", value: "P-384"), reason: "the library has no ECDH on P-384")
	spec.leaveOut(SpecSet.argument("curve", value: "P-521"), reason: "the library has no ECDH on P-521")
	spec.leaveOut(SpecSet.error("UnsupportedCurve"), reason: "EcdhP256 takes no name of a curve, so the call does not compile")
	try spec.check(EcdhAnswers.create())
end 'checkEcdh'

function main() returns ExitCode
	try checkEcdh() otherwise return 1
	return 0
end 'main'
```
```exitcode
0
```
