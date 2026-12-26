---
feature: testing-saved-spec
status: experimental
keywords: [SavedSpec, SpecAnswers, canra, test vectors, leaveOut, dataOf, rewriteTexts, testing]
category: infrastructure
---

# Checking a program against a spec's text

## Documentation

`SavedSpec.of(text, name:)` (`stdlib/testing/specs/SavedSpec.maxon`) reads the vectors of a spec that the program holds as
a text, and `check` asks a `SpecAnswers` value each one. Neither opens a file, so a program that uses them alone is built
for every target, `wasm32-wasi` included. A check that does not hold fails as an assertion of `Expect` does.

## Tests

<!-- test: testing-saved-spec.a-text-is-checked-on-every-target -->
```maxon
let Capitals = "```test-vectors\n\{\"id\": \"mark\", \"function\": \"mark\", \"input\": \{\"args\": \{\"name\": \"end\", \"text\": \"!\"\}\}, \"expected\": \{\"result\": null\}, \"tags\": []\}\n\{\"id\": \"a\", \"function\": \"capitals\", \"input\": \{\"args\": \{\"data_hex\": \"6162\"\}\}, \"expected\": \{\"result\": \"AB@end\"\}, \"tags\": []\}\n\{\"id\": \"b\", \"function\": \"capitals\", \"input\": \{\"args\": \{\"data_hex\": \"63\"\}\}, \"expected\": \{\"result\": \"c@end\"\}, \"tags\": []\}\n\{\"id\": \"c\", \"function\": \"other\", \"input\": \{\"args\": \{\}\}, \"expected\": \{\"result\": \"\"\}, \"tags\": []\}\n```\n"

type CapitalAnswers implements SpecAnswers
	var mark as String

	static function create(consumes mark String) returns Self
		return Self{mark: mark}
	end 'create'

	function answer(mutates self, vector SpecVector) returns SpecAnswer throws SpecProblem
		match vector.operation 'called'
			"capitals" then return SpecAnswer.gives(SpecValue.text("{String.from(try vector.given.bytesAt("data")).toUpper()}{mark}"))
			default throws SpecProblem.unanswered(vector.operation.clone())
		end 'called'
	end 'answer'
end 'CapitalAnswers'

function checkCapitals(leftOut StringArray) throws TestFailure
	var spec = try SavedSpec.of(Capitals, name: "own/capitals")
	let marks = spec.dataOf("mark")
	let mark = try marks.first() otherwise panic("the spec holds its mark")
	let text = try mark.given.textAt("text") otherwise panic("the mark has its text")
	spec.rewriteTexts(function(written String) gives written.replace("@end", with: "!"))
	spec.leaveOut(SpecSet.vectors(leftOut.clone()), reason: "not offered")
	try spec.check(CapitalAnswers.create(text.clone()))
end 'checkCapitals'

function main() returns ExitCode
	try checkCapitals(["b", "c"]) otherwise return 1
	print("held\n")
	try checkCapitals(["c"]) otherwise return 0
	return 2
end 'main'
```
```stdout
held
```
```stderr
FAIL <fragment>:26: Expect.fail
  message: own/capitals: vectors that fail: 1 of 2 asked
    b: expected "c!", got "C!"
```
