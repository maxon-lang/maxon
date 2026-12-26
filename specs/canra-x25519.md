---
feature: canra-x25519
status: stable
keywords: [x25519, X25519, rfc7748, key agreement, canra, SavedSpec, test vectors]
category: crypto
---

# X25519 held to the saved spec `canra/x25519`

## Documentation

`X25519` (`stdlib/crypto/curves/Curve25519.maxon`) answers the vectors of the saved spec `canra/x25519`, and `SpecText`
is that spec's text.

## Tests

<!-- test: canra-x25519.vectors -->
<!-- vectors: canra/x25519 -->
<!-- covers: stdlib/crypto/curves -->
```maxon
type X25519Answers implements SpecAnswers
	static function create() returns Self
		return Self{}
	end 'create'

	function answer(mutates self, vector SpecVector) returns SpecAnswer throws SpecProblem
		match vector.operation 'called'
			"x25519" then return try shared(vector.given)
			"public_key" then return try published(vector.given)
			default throws SpecProblem.unanswered(vector.operation.clone())
		end 'called'
	end 'answer'
end 'X25519Answers'

function shared(given SpecValue) returns SpecAnswer throws SpecProblem
	let scalar = try given.bytesAt("scalar")
	let coordinate = try given.bytesAt("u_coordinate")
	let result = try X25519.sharedSecret(scalar, peerPublicKey: coordinate) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(SpecValue.bytes(result))
end 'shared'

function published(given SpecValue) returns SpecAnswer throws SpecProblem
	let key = try given.bytesAt("private_key")
	let result = try X25519.publicKey(key) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(SpecValue.bytes(result))
end 'published'

function checkX25519() throws TestFailure
	var spec = try SavedSpec.of(SpecText, name: "canra/x25519")
	try spec.check(X25519Answers.create())
end 'checkX25519'

function main() returns ExitCode
	try checkX25519() otherwise return 1
	return 0
end 'main'
```
```exitcode
0
```
