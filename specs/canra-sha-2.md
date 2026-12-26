---
feature: canra-sha-2
status: stable
keywords: [sha256, sha384, sha512, sha2, Digest, HashAlgorithm, canra, SavedSpec, test vectors]
category: crypto
---

# SHA-2 held to the saved spec `canra/sha-2`

## Documentation

`sha256`, `sha384`, `sha512` and `Digest` (`stdlib/crypto/sha2/Sha2.maxon`) answer the vectors of the saved spec
`canra/sha-2`, and `SpecText` is that spec's text. The `_chunked` functions of the spec give a message in pieces,
which a `Digest` takes one `update` at a time.

## Tests

<!-- test: canra-sha-2.vectors -->
<!-- vectors: canra/sha-2 -->
<!-- covers: stdlib/crypto/sha2/Sha2.maxon -->
```maxon
type Sha2Answers implements SpecAnswers
	static function create() returns Self
		return Self{}
	end 'create'

	function answer(mutates self, vector SpecVector) returns SpecAnswer throws SpecProblem
		match vector.operation 'called'
			"sha256" then return SpecAnswer.gives(SpecValue.bytes(sha256(try vector.given.bytesAt("data"))))
			"sha384" then return SpecAnswer.gives(SpecValue.bytes(sha384(try vector.given.bytesAt("data"))))
			"sha512" then return SpecAnswer.gives(SpecValue.bytes(sha512(try vector.given.bytesAt("data"))))
			"sha256_chunked" then return try chunked(vector.given, algorithm: HashAlgorithm.sha256)
			"sha384_chunked" then return try chunked(vector.given, algorithm: HashAlgorithm.sha384)
			"sha512_chunked" then return try chunked(vector.given, algorithm: HashAlgorithm.sha512)
			default throws SpecProblem.unanswered(vector.operation.clone())
		end 'called'
	end 'answer'
end 'Sha2Answers'

function chunked(given SpecValue, algorithm HashAlgorithm) returns SpecAnswer throws SpecProblem
	var digest = Digest.create(algorithm)
	for chunk in try given.itemsAt("chunks_hex") 'each'
		match chunk 'kind'
			text(spelled) then digest.update(try chunkBytes(spelled))
			default throws SpecProblem.argument("chunks_hex", problem: "holds no text")
		end 'kind'
	end 'each'
	return SpecAnswer.gives(SpecValue.bytes(digest.finalize()))
end 'chunked'

function chunkBytes(spelled String) returns ByteArray throws SpecProblem
	return try Hex.decode(spelled) otherwise throw SpecProblem.argument("chunks_hex", problem: "is no hexadecimal text")
end 'chunkBytes'

function checkSha2() throws TestFailure
	var spec = try SavedSpec.of(SpecText, name: "canra/sha-2")
	try spec.check(Sha2Answers.create())
end 'checkSha2'

function main() returns ExitCode
	try checkSha2() otherwise return 1
	return 0
end 'main'
```
```exitcode
0
```
