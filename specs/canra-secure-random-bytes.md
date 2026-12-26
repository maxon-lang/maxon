---
feature: canra-secure-random-bytes
status: stable
keywords: [random, Random, bytes, entropy, canra, SavedSpec, test vectors]
category: stdlib
---

# Secure random bytes held to the saved spec `canra/secure-random-bytes`

## Documentation

`Random.bytes` (`stdlib/random/Random.maxon`) answers the vectors of the saved spec `canra/secure-random-bytes`, and `SpecText`
is that spec's text. No vector states a value: each asserts a length, that draws differ, or that every byte value is drawn.

## Tests

<!-- test: canra-secure-random-bytes.vectors -->
<!-- vectors: canra/secure-random-bytes -->
<!-- covers: stdlib/random/Random.maxon -->
```maxon
type RandomBytesAnswers implements SpecAnswers
	static function create() returns Self
		return Self{}
	end 'create'

	function answer(mutates self, vector SpecVector) returns SpecAnswer throws SpecProblem
		match vector.operation 'called'
			"random_bytes" then return try drawn(vector.given)
			default throws SpecProblem.unanswered(vector.operation.clone())
		end 'called'
	end 'answer'
end 'RandomBytesAnswers'

function drawn(given SpecValue) returns SpecAnswer throws SpecProblem
	let stated = try given.integerAt("count")
	let count = try stated as RandomByteCount otherwise throw SpecProblem.argument("count", problem: "is below 0")
	var system = Random.create()
	return SpecAnswer.gives(SpecValue.bytes(system.bytes(count)))
end 'drawn'

function checkRandomBytes() throws TestFailure
	var spec = try SavedSpec.of(SpecText, name: "canra/secure-random-bytes")
	try spec.check(RandomBytesAnswers.create())
end 'checkRandomBytes'

function main() returns ExitCode
	try checkRandomBytes() otherwise return 1
	return 0
end 'main'
```
```exitcode
0
```
