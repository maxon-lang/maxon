---
feature: canra-ed25519
status: stable
keywords: [ed25519, Ed25519, eddsa, rfc8032, canra, SavedSpec, test vectors]
category: crypto
---

# Ed25519 held to the saved spec `canra/ed25519`

## Documentation

`Ed25519` (`stdlib/crypto/curves/Curve25519.maxon`) answers the vectors of the saved spec `canra/ed25519`, and `SpecText`
is that spec's text.

## Tests

<!-- test: canra-ed25519.vectors -->
<!-- vectors: canra/ed25519 -->
<!-- covers: stdlib/crypto/curves -->
```maxon
type Ed25519Answers implements SpecAnswers
	static function create() returns Self
		return Self{}
	end 'create'

	function answer(mutates self, vector SpecVector) returns SpecAnswer throws SpecProblem
		match vector.operation 'called'
			"sign" then return try signed(vector.given)
			"public_key" then return try published(vector.given)
			"verify" then return try verified(vector.given)
			default throws SpecProblem.unanswered(vector.operation.clone())
		end 'called'
	end 'answer'
end 'Ed25519Answers'

function signed(given SpecValue) returns SpecAnswer throws SpecProblem
	let key = try given.bytesAt("private_key")
	let message = try given.bytesAt("message")
	let result = try Ed25519.sign(key, message: message) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(SpecValue.bytes(result))
end 'signed'

function published(given SpecValue) returns SpecAnswer throws SpecProblem
	let key = try given.bytesAt("private_key")
	let result = try Ed25519.publicKey(key) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(SpecValue.bytes(result))
end 'published'

function verified(given SpecValue) returns SpecAnswer throws SpecProblem
	let key = try given.bytesAt("public_key")
	let message = try given.bytesAt("message")
	let signature = try given.bytesAt("signature")
	let result = try Ed25519.verify(key, message: message, signature: signature) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(SpecValue.flag(result))
end 'verified'

function checkEd25519() throws TestFailure
	var spec = try SavedSpec.of(SpecText, name: "canra/ed25519")
	try spec.check(Ed25519Answers.create())
end 'checkEd25519'

function main() returns ExitCode
	try checkEd25519() otherwise return 1
	return 0
end 'main'
```
```exitcode
0
```
