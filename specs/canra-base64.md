---
feature: canra-base64
status: stable
keywords: [base64, Base64, Base64Error, canra, SavedSpec, test vectors, rfc4648]
category: stdlib
---

# `Base64` held to the saved spec `canra/base64`

## Documentation

`Base64.encode` and `Base64.decode` (`stdlib/text/base64/Base64.maxon`) answer the vectors of the saved spec
`canra/base64`, and `SpecText` is that spec's text. The spec covers more than the library offers: each `leaveOut`
line names the vectors the library has no call for, and why.

## Tests

<!-- test: canra-base64.vectors -->
<!-- vectors: canra/base64 -->
<!-- covers: stdlib/text/base64 -->
```maxon
type Base64Answers implements SpecAnswers
	static function create() returns Self
		return Self{}
	end 'create'

	function answer(mutates self, vector SpecVector) returns SpecAnswer throws SpecProblem
		match vector.operation 'called'
			"encode" then return SpecAnswer.gives(SpecValue.text(Base64.encode(try vector.given.bytesAt("data"))))
			"decode" then return decoded(try vector.given.textAt("text"))
			default throws SpecProblem.unanswered(vector.operation.clone())
		end 'called'
	end 'answer'
end 'Base64Answers'

function decoded(text String) returns SpecAnswer
	let bytes = try Base64.decode(text) otherwise (refusal) 'refused'
		match refusal 'error'
			invalidSymbol then return SpecAnswer.refuses("invalidCharacter")
			invalidLength then return SpecAnswer.refuses("invalidLength")
			invalidPadding then return SpecAnswer.refuses("invalidPadding")
		end 'error'
	end 'refused'
	return SpecAnswer.gives(SpecValue.bytes(bytes))
end 'decoded'

function checkBase64() throws TestFailure
	var spec = try SavedSpec.of(SpecText, name: "canra/base64")
	spec.leaveOut(SpecSet.argument("encoding", value: "base64url"), reason: "Base64 has the standard alphabet alone")
	spec.leaveOut(SpecSet.argument("encoding", value: "base32"), reason: "the library has no Base32")
	spec.leaveOut(SpecSet.argument("encoding", value: "base16"), reason: "base16 is Hex")
	spec.leaveOut(SpecSet.argument("mode", value: "lenient"), reason: "Base64.decode is strict")
	spec.leaveOut(SpecSet.argument("pad", value: "false"), reason: "Base64.encode always pads")
	spec.leaveOut(SpecSet.error("NonCanonical"), reason: "Base64Error names non-zero pad bits invalidPadding")
	try spec.check(Base64Answers.create())
end 'checkBase64'

function main() returns ExitCode
	try checkBase64() otherwise return 1
	return 0
end 'main'
```
```exitcode
0
```
