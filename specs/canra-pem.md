---
feature: canra-pem
status: stable
keywords: [pem, Pem, PemBlock, PemError, encode, decode, rfc7468, canra, SavedSpec, test vectors]
category: crypto
---

# PEM text held to the saved spec `canra/pem`

## Documentation

`Pem` (`stdlib/crypto/pem/Pem.maxon`) answers the vectors of the saved spec `canra/pem`, and `SpecText` is that
spec's text. A decoded block is a record of its label and its bytes.

## Tests

<!-- test: canra-pem.vectors -->
<!-- vectors: canra/pem -->
<!-- covers: stdlib/crypto/pem -->
```maxon
type PemAnswers implements SpecAnswers
	static function create() returns Self
		return Self{}
	end 'create'

	function answer(mutates self, vector SpecVector) returns SpecAnswer throws SpecProblem
		match vector.operation 'called'
			"decode" then return decoded(try vector.given.textAt("text"))
			"encode" then return encoded(try vector.given.textAt("label"), data: try vector.given.bytesAt("data"))
			default throws SpecProblem.unanswered(vector.operation.clone())
		end 'called'
	end 'answer'
end 'PemAnswers'

function decoded(text String) returns SpecAnswer
	let blocks = try Pem.decode(text) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'

	var records = SpecValues.create(0)
	for block in blocks 'each'
		var fields = SpecFields.create(0)
		fields.push(SpecField.create("label", value: SpecValue.text(block.label.clone())))
		fields.push(SpecField.create("bytes", value: SpecValue.bytes(block.bytes.clone())))
		records.push(SpecValue.record(fields))
	end 'each'
	return SpecAnswer.gives(SpecValue.list(records))
end 'decoded'

function encoded(label String, data ByteArray) returns SpecAnswer
	let text = try Pem.encode(label, data: data) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(SpecValue.text(text))
end 'encoded'

function checkPem() throws TestFailure
	var spec = try SavedSpec.of(SpecText, name: "canra/pem")
	try spec.check(PemAnswers.create())
end 'checkPem'

function main() returns ExitCode
	try checkPem() otherwise return 1
	return 0
end 'main'
```
```exitcode
0
```
