---
feature: canra-ecdsa
status: stable
keywords: [ecdsa, Ecdsa, EcdsaP256, EcdsaP384, p256, p384, rfc6979, canra, SavedSpec, test vectors]
category: crypto
---

# ECDSA held to the saved spec `canra/ecdsa`

## Documentation

`Ecdsa`, `EcdsaP256` and `EcdsaP384` (`stdlib/crypto/curves/NistCurves.maxon`) answer the vectors of the saved spec
`canra/ecdsa`, and `SpecText` is that spec's text.

## Tests

<!-- test: canra-ecdsa.vectors -->
<!-- vectors: canra/ecdsa -->
<!-- covers: stdlib/crypto/curves -->
```maxon
type EcdsaAnswers implements SpecAnswers
	static function create() returns Self
		return Self{}
	end 'create'

	function answer(mutates self, vector SpecVector) returns SpecAnswer throws SpecProblem
		match vector.operation 'called'
			"sign" then return try signed(vector.given)
			"verify" then return try verified(vector.given)
			default throws SpecProblem.unanswered(vector.operation.clone())
		end 'called'
	end 'answer'
end 'EcdsaAnswers'

function curveOf(given SpecValue) returns EcdsaCurve throws SpecProblem
	match try given.textAt("curve") 'curve'
		"p256" then return EcdsaCurve.p256
		"p384" then return EcdsaCurve.p384
		default throws SpecProblem.argument("curve", problem: "names no curve of EcdsaCurve")
	end 'curve'
end 'curveOf'

function signatureOf(curve EcdsaCurve, key ByteArray, message ByteArray) returns ByteArray throws EcdsaSignError
	match curve 'curve'
		p256 then return try EcdsaP256.sign(key, message: message)
		p384 then return try EcdsaP384.sign(key, message: message)
	end 'curve'
end 'signatureOf'

function signed(given SpecValue) returns SpecAnswer throws SpecProblem
	let curve = try curveOf(given)
	let key = try given.bytesAt("private_key")
	let message = try given.bytesAt("message")
	let result = try signatureOf(curve, key: key, message: message) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(SpecValue.bytes(result))
end 'signed'

function verified(given SpecValue) returns SpecAnswer throws SpecProblem
	let curve = try curveOf(given)
	let key = try given.bytesAt("public_key")
	let message = try given.bytesAt("message")
	let signature = try given.bytesAt("signature_der")
	let result = try Ecdsa.verify(curve, publicKey: key, message: message, signature: signature) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(SpecValue.flag(result))
end 'verified'

function checkEcdsa() throws TestFailure
	var spec = try SavedSpec.of(SpecText, name: "canra/ecdsa")
	spec.leaveOut(SpecSet.error("UnsupportedCurve"), reason: "EcdsaCurve holds no other curve, so the call does not compile")
	try spec.check(EcdsaAnswers.create())
end 'checkEcdsa'

function main() returns ExitCode
	try checkEcdsa() otherwise return 1
	return 0
end 'main'
```
```exitcode
0
```
