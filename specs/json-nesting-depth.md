---
feature: json-nesting-depth
status: stable
keywords: [json, parse, depth, nesting, recursion, stack]
category: stdlib
---

# How deep a JSON document nests

## Documentation

`Json.parse` accepts arrays and objects nested 512 deep, counted together, and refuses the next with
`JsonError.nestedTooDeeply`. The parser and a walk of what it read recurse once per level, so the bound is what keeps a
text from outside a program from ending it with a stack overflow, which no program can catch.

The deepest accepted document parses, is walked recursively and is written back, compact and pretty, on the main
thread of every target (`wasm32-wasi`, whose stack is the smallest, included), on a green thread and in a service.

## Tests

<!-- test: json-nesting-depth.the-deepest-document-is-walked-and-written-back -->
```maxon
typealias Level = int(0 to u64.max)

function nested(levels Level) returns String
	var text = "1"
	for level in 0 upto levels 'levels'
		if level mod 2 == 0 'array'
			text = "[{text}]"
		end 'array' else 'object'
			text = "\{\"k\":{text}\}"
		end 'object'
	end 'levels'
	return text
end 'nested'

function depthOf(doc JsonDoc, id JsonNodeId) returns Level
	let inner = match doc.get(id).kind 'kind'
		jsonArray gives try doc.arrayAt(id, index: 0) otherwise panic("an array holds an element")
		jsonObject gives try doc.getChild(id, key: "k") otherwise panic("an object holds `k`")
		jsonNull or
		jsonBool or
		jsonNumber or
		jsonString gives id
	end 'kind'
	if inner == id then return 0
	return try depthOf(doc, id: inner) + 1 otherwise panic("a depth fits a word")
end 'depthOf'

function carried(levels Level) returns String
	let text = nested(levels)
	let doc = try Json.parse(text) otherwise (e) 'refused'
		return "{e}"
	end 'refused'
	let pretty = try Json.stringifyPrettyNode(doc, root: doc.root) otherwise return "the pretty writer refused"
	let written = try Json.stringify(doc) otherwise return "the writer refused"
	let again = try Json.parse(pretty) otherwise return "the pretty text was refused"
	let rewritten = try Json.stringify(again) otherwise return "the writer refused the pretty text's document"
	return "walked {depthOf(doc, id: doc.root)}, written back {written == text}, from pretty {rewritten == text}"
end 'carried'

function main() returns ExitCode
	print("512: {carried(512)}\n")
	print("513: {carried(513)}\n")
	return 0
end 'main'
```
```stdout
512: walked 512, written back true, from pretty true
513: nestedTooDeeply
```
```exitcode
0
```

<!-- test: json-nesting-depth.the-deepest-document-on-a-green-thread -->
<!-- unsupported-targets: wasm32-wasi -->
```maxon
typealias Level = int(0 to u64.max)

function nested(levels Level) returns String
	var text = "1"
	for level in 0 upto levels 'levels'
		if level mod 2 == 0 'array'
			text = "[{text}]"
		end 'array' else 'object'
			text = "\{\"k\":{text}\}"
		end 'object'
	end 'levels'
	return text
end 'nested'

function depthOf(doc JsonDoc, id JsonNodeId) returns Level
	let inner = match doc.get(id).kind 'kind'
		jsonArray gives try doc.arrayAt(id, index: 0) otherwise panic("an array holds an element")
		jsonObject gives try doc.getChild(id, key: "k") otherwise panic("an object holds `k`")
		jsonNull or
		jsonBool or
		jsonNumber or
		jsonString gives id
	end 'kind'
	if inner == id then return 0
	return try depthOf(doc, id: inner) + 1 otherwise panic("a depth fits a word")
end 'depthOf'

function carried(levels Level) returns String
	let text = nested(levels)
	let doc = try Json.parse(text) otherwise (e) 'refused'
		return "{e}"
	end 'refused'
	let pretty = try Json.stringifyPrettyNode(doc, root: doc.root) otherwise return "the pretty writer refused"
	let written = try Json.stringify(doc) otherwise return "the writer refused"
	let again = try Json.parse(pretty) otherwise return "the pretty text was refused"
	let rewritten = try Json.stringify(again) otherwise return "the writer refused the pretty text's document"
	return "walked {depthOf(doc, id: doc.root)}, written back {written == text}, from pretty {rewritten == text}"
end 'carried'

function main() returns ExitCode
	let deepest = async carried(512)
	print("512: {await deepest}\n")
	return 0
end 'main'
```
```stdout
512: walked 512, written back true, from pretty true
```
```exitcode
0
```

<!-- test: json-nesting-depth.the-deepest-document-in-a-service -->
<!-- unsupported-targets: wasm32-wasi -->
```maxon
typealias Level = int(0 to u64.max)

function nested(levels Level) returns String
	var text = "1"
	for level in 0 upto levels 'levels'
		if level mod 2 == 0 'array'
			text = "[{text}]"
		end 'array' else 'object'
			text = "\{\"k\":{text}\}"
		end 'object'
	end 'levels'
	return text
end 'nested'

function depthOf(doc JsonDoc, id JsonNodeId) returns Level
	let inner = match doc.get(id).kind 'kind'
		jsonArray gives try doc.arrayAt(id, index: 0) otherwise panic("an array holds an element")
		jsonObject gives try doc.getChild(id, key: "k") otherwise panic("an object holds `k`")
		jsonNull or
		jsonBool or
		jsonNumber or
		jsonString gives id
	end 'kind'
	if inner == id then return 0
	return try depthOf(doc, id: inner) + 1 otherwise panic("a depth fits a word")
end 'depthOf'

function carried(levels Level) returns String
	let text = nested(levels)
	let doc = try Json.parse(text) otherwise (e) 'refused'
		return "{e}"
	end 'refused'
	let pretty = try Json.stringifyPrettyNode(doc, root: doc.root) otherwise return "the pretty writer refused"
	let written = try Json.stringify(doc) otherwise return "the writer refused"
	let again = try Json.parse(pretty) otherwise return "the pretty text was refused"
	let rewritten = try Json.stringify(again) otherwise return "the writer refused the pretty text's document"
	return "walked {depthOf(doc, id: doc.root)}, written back {written == text}, from pretty {rewritten == text}"
end 'carried'

service Reader has stopPolicy Drain
	static function create() returns Self
		return Self{}
	end 'create'

	export function read(levels Level) returns String
		return carried(levels)
	end 'read'
end 'Reader'

function main() returns ExitCode
	let reader = spawn Reader.create()
	let answer = try await reader.read(512) otherwise "the service is gone"
	print("512: {answer}\n")
	reader.stop()
	return 0
end 'main'
```
```stdout
512: walked 512, written back true, from pretty true
```
```exitcode
0
```
