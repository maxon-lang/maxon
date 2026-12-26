---
feature: canra-json
status: stable
keywords: [json, Json, JsonDoc, JsonError, parse, stringify, canra, SavedSpec, test vectors, rfc8259]
category: stdlib
---

# `Json` held to the saved spec `canra/json`

## Documentation

`Json.parse`, `Json.stringify` and `Json.stringifyPrettyNode` (`stdlib/text/json/Json.maxon`) answer the vectors of the
saved spec `canra/json`, and `SpecText` is that spec's text. The spec covers more than the library offers: each `leaveOut`
line names the vectors the library has no call for, and why. `AwaitingText` is `specs/awaiting/json.jsonl`: numbers whose digits past
the 768th decide which float they are, of which the spec publishes none.

| Function of the spec | Asked of the library | Its answer |
|---|---|---|
| `parse` | `Json.parse` of the text, the bytes or the joined parts | the value, or the spec's name of the `JsonError` with the fields the vector states |
| `serialize` with `indent` 0 | `Json.stringify` | the text, or the spec's name of the `JsonWriteError` |
| `serialize` with `indent` 2 | `Json.stringifyPrettyNode` | the same |

A number is the one a vector expects where both read as the same float, however either is spelled. A Maxon `String` holds
bytes, so the case answers the vectors that state UTF-8 bytes and leaves out those that state UTF-16 code units.

## Tests

<!-- test: canra-json.vectors -->
<!-- vectors: canra/json awaiting -->
<!-- covers: stdlib/text/json/Json.maxon -->
```maxon
type JsonAnswers implements SpecAnswers
	static function create() returns Self
		return Self{}
	end 'create'

	function answer(mutates self, vector SpecVector) returns SpecAnswer throws SpecProblem
		match vector.operation 'called'
			"parse" then return try parsed(try inputText(vector.given), expected: vector.expected)
			"serialize" then return try serialized(vector.given)
			default throws SpecProblem.unanswered(vector.operation.clone())
		end 'called'
	end 'answer'
end 'JsonAnswers'

function inputText(given SpecValue) returns String throws SpecProblem
	if given.has("input_parts") then return try joinedParts(try given.itemsAt("input_parts"))
	let text = try given.textAt("input") otherwise return String.from(try given.bytesAt("input"))
	return text
end 'inputText'

// The text of a list of `[text, count]` pairs: each text as often as its count says, joined.
function joinedParts(parts SpecValues) returns String throws SpecProblem
	var joined = ByteArray.create(0)
	for part in parts 'parts'
		let named = SpecValue.record([
			SpecField.create("text", value: itemAt(part, index: 0)),
			SpecField.create("count", value: itemAt(part, index: 1))
		])
		let bytes = (try named.textAt("text")).toByteArray()
		for _ in 0 upto try named.integerAt("count") 'copies'
			joined.append(bytes.clone())
		end 'copies'
	end 'parts'
	return String.from(joined)
end 'joinedParts'

function parsed(text String, expected SpecValue) returns SpecAnswer throws SpecProblem
	let doc = try Json.parse(text) otherwise (refusal) 'refused'
		return refused(refusal, expected: expected)
	end 'refused'
	if expected.has("assertion") then return try judged(doc, assertion: try expected.textAt("assertion"))
	return SpecAnswer.gives(valueOf(doc, id: doc.root, expected: try expected.at("result") otherwise SpecValue.absent))
end 'parsed'

// The spec's name of the error, with those of its fields that the vector states.
function refused(refusal JsonError, expected SpecValue) returns SpecAnswer
	let at = refusal.position()
	let name = match refusal 'why'
		unexpectedChar or
		unexpectedEof or
		invalidEscape or
		invalidNumber or
		trailingContent gives "SyntaxError"
		invalidSurrogate gives "InvalidSurrogate"
		invalidUtf8 gives "InvalidUtf8"
		numberOverflow gives "NumberOverflow"
		nestedTooDeeply gives "DepthLimitExceeded"
	end 'why'
	var held = [
		SpecField.create("offset", value: SpecValue.number("{at.offset}")),
		SpecField.create("line", value: SpecValue.number("{at.line}")),
		SpecField.create("column", value: SpecValue.number("{at.column}"))
	]
	match refusal 'more'
		numberOverflow(number, _) then held.push(SpecField.create("raw", value: SpecValue.text(number.clone())))
		nestedTooDeeply(limit, _) then held.push(SpecField.create("limit", value: SpecValue.number("{limit}")))
		unexpectedChar or
		unexpectedEof or
		invalidEscape or
		invalidNumber or
		trailingContent or
		invalidSurrogate or
		invalidUtf8 then break
	end 'more'
	var stated = SpecFields.create(0)
	for field in held 'each'
		if expected.has(field.name) then stated.push(field.clone())
	end 'each'
	return SpecAnswer.refusesBeside(name, fields: stated)
end 'refused'

// Whether the document has what each clause of the assertion states: `len(result) == n` or `depth(result) == n`.
function judged(doc JsonDoc, assertion String) returns SpecAnswer throws SpecProblem
	var holds = true
	for clause in assertion.split(" and ") 'clauses'
		if clause == "len(result) == {lengthOf(doc)}" or clause == "depth(result) == {depthOf(doc, id: doc.root)}" then continue 'clauses'
		if not (clause.startsWith("len(result) == ") or clause.startsWith("depth(result) == ")) then throw SpecProblem.argument("assertion", problem: "has the unknown clause {clause}")
		holds = false
	end 'clauses'
	return SpecAnswer.judged(holds)
end 'judged'

function lengthOf(doc JsonDoc) returns Count
	let node = doc.get(doc.root)
	return match node.kind 'kind'
		jsonString gives node.stringValue.byteLength()
		jsonArray or
		jsonObject gives node.children.count()
		jsonNull or
		jsonBool or
		jsonNumber panic("canra-json: a value with no length")
	end 'kind'
end 'lengthOf'

function depthOf(doc JsonDoc, id JsonNodeId) returns Count
	let node = doc.get(id)
	if node.kind != JsonKind.jsonArray and node.kind != JsonKind.jsonObject then return 0
	var deepest = 0 as Count
	for child in node.children 'each'
		let depth = depthOf(doc, id: child)
		if depth > deepest then deepest = depth
	end 'each'
	return try deepest + 1 otherwise panic("canra-json: a depth fits a word")
end 'depthOf'

// The value at `id`, each number spelled as `expected` spells it where both read as the same float.
function valueOf(doc JsonDoc, id JsonNodeId, expected SpecValue) returns SpecValue
	let node = doc.get(id)
	match node.kind 'kind'
		jsonNull then return SpecValue.absent
		jsonBool then return SpecValue.flag(node.boolValue)
		jsonNumber then return SpecValue.number(spelledNumber(node.numberValue, expected: expected))
		jsonString then return SpecValue.text(node.stringValue.clone())
		jsonArray then return listOf(doc, node: node, expected: expected)
		jsonObject then return recordOf(doc, node: node, expected: expected)
	end 'kind'
end 'valueOf'

function listOf(doc JsonDoc, node JsonNode, expected SpecValue) returns SpecValue
	var items = SpecValues.create(0)
	for (i, child) in node.children.enumerated() 'each'
		items.push(valueOf(doc, id: child, expected: itemAt(expected, index: i)))
	end 'each'
	return SpecValue.list(items)
end 'listOf'

function recordOf(doc JsonDoc, node JsonNode, expected SpecValue) returns SpecValue
	var fields = SpecFields.create(0)
	for (i, key) in node.keys.enumerated() 'each'
		let child = try node.children.get(i) otherwise panic("canra-json: a key has a value")
		let stated = try expected.at(key) otherwise SpecValue.absent
		fields.push(SpecField.create(key.clone(), value: valueOf(doc, id: child, expected: stated)))
	end 'each'
	return SpecValue.record(fields)
end 'recordOf'

function itemAt(value SpecValue, index ElementIndex) returns SpecValue
	match value 'value'
		list(items) then return try items.get(index).clone() otherwise SpecValue.absent
		absent or
		flag or
		number or
		text or
		bytes or
		record then return SpecValue.absent
	end 'value'
end 'itemAt'

function spelledNumber(value JsonFloat, expected SpecValue) returns String
	match expected 'expected'
		number(text) then return text.clone() if readsAs(text, value: value) else "{value}"
		absent or
		flag or
		text or
		bytes or
		list or
		record then return "{value}"
	end 'expected'
end 'spelledNumber'

function readsAs(text String, value JsonFloat) returns bool
	let wanted = try float.fromString(text) otherwise return false
	return wanted == value
end 'readsAs'

function serialized(given SpecValue) returns SpecAnswer throws SpecProblem
	var doc = JsonDoc.create()
	let root = try nodeOf(try given.at("value"), doc: doc)
	doc.root = root
	match try given.integerAt("indent") 'indent'
		0 then return compactText(doc)
		2 then return prettyText(doc)
		default throws SpecProblem.argument("indent", problem: "is a width that Json does not write")
	end 'indent'
end 'serialized'

function compactText(doc JsonDoc) returns SpecAnswer
	let text = try Json.stringify(doc) otherwise (refusal) 'refused'
		return unwritten(refusal)
	end 'refused'
	return SpecAnswer.gives(SpecValue.text(text))
end 'compactText'

function prettyText(doc JsonDoc) returns SpecAnswer
	let text = try Json.stringifyPrettyNode(doc, root: doc.root) otherwise (refusal) 'refused'
		return unwritten(refusal)
	end 'refused'
	return SpecAnswer.gives(SpecValue.text(text))
end 'prettyText'

// The spec's name of the error, with the limit where it has one.
function unwritten(refusal JsonWriteError) returns SpecAnswer
	match refusal 'why'
		notFinite or
		invalidUtf8 then return SpecAnswer.refuses("SerializeError")
		nestedTooDeeply(limit, _) then return SpecAnswer.refusesBeside("DepthLimitExceeded", fields: [SpecField.create("limit", value: SpecValue.number("{limit}"))])
	end 'why'
end 'unwritten'

function nodeOf(value SpecValue, mutates doc JsonDoc) returns JsonNodeId throws SpecProblem
	match value 'value'
		absent then return doc.add(JsonNode.nullNode())
		flag(held) then return doc.add(JsonNode.boolNode(held))
		number(text) then return doc.add(JsonNode.numberNode(try float.fromString(text) otherwise throw SpecProblem.argument("value", problem: "holds {text}, which is no float")))
		text(held) then return doc.add(JsonNode.stringNode(held.clone()))
		bytes(_) throws SpecProblem.argument("value", problem: "holds bytes")
		list(items) then return try arrayNode(items, doc: doc)
		record(fields) then return try recordNode(value, fields: fields, doc: doc)
	end 'value'
end 'nodeOf'

function arrayNode(items SpecValues, mutates doc JsonDoc) returns JsonNodeId throws SpecProblem
	var children = JsonNodeIdArray.create(0)
	for item in items 'each'
		children.push(try nodeOf(item, doc: doc))
	end 'each'
	return doc.add(JsonNode.arrayNode(children))
end 'arrayNode'

// The node of an object, or of the value that JSON cannot write and an object of one `$` member stands for.
function recordNode(value SpecValue, fields SpecFields, mutates doc JsonDoc) returns JsonNodeId throws SpecProblem
	var keys = StringArray.create(0)
	var children = JsonNodeIdArray.create(0)
	for field in fields 'each'
		match field.name 'name'
			"$nonfinite" then return doc.add(JsonNode.numberNode(try nonFinite(try value.textAt("$nonfinite"))))
			"$nested" then return nestedNode(try value.integerAt("$nested"), doc: doc)
			"$utf8_hex" then return doc.add(JsonNode.stringNode(String.from(try value.bytesAt("$utf8"))))
			"$utf16_hex" throws SpecProblem.argument("value", problem: "holds UTF-16 code units")
			"$object" then return try pairsNode(try value.itemsAt("$object"), doc: doc)
			default then break
		end 'name'
		keys.push(field.name.clone())
		children.push(try nodeOf(field.value, doc: doc))
	end 'each'
	return doc.add(JsonNode.objectNode(keys, children: children))
end 'recordNode'

// The node of an object given as a list of `[key, value]`, each key the bytes of a `$utf8_hex`.
function pairsNode(pairs SpecValues, mutates doc JsonDoc) returns JsonNodeId throws SpecProblem
	var keys = StringArray.create(0)
	var children = JsonNodeIdArray.create(0)
	for pair in pairs 'each'
		keys.push(String.from(try itemAt(pair, index: 0).bytesAt("$utf8")))
		children.push(try nodeOf(itemAt(pair, index: 1), doc: doc))
	end 'each'
	return doc.add(JsonNode.objectNode(keys, children: children))
end 'pairsNode'

function nonFinite(name String) returns JsonFloat throws SpecProblem
	let infinity = 1.0e308 * 10.0
	match name 'name'
		"NaN" then return infinity - infinity
		"Infinity" then return infinity
		"-Infinity" then return 0.0 - infinity
		default throws SpecProblem.argument("$nonfinite", problem: "is {name}")
	end 'name'
end 'nonFinite'

function nestedNode(levels SpecInteger, mutates doc JsonDoc) returns JsonNodeId
	var id = doc.add(JsonNode.arrayNode(JsonNodeIdArray.create(0)))
	for _ in 1 upto levels 'levels'
		id = doc.add(JsonNode.arrayNode([id]))
	end 'levels'
	return id
end 'nestedNode'

function checkJson() throws TestFailure
	var spec = try SavedSpec.of(SpecText, name: "canra/json")
	try spec.awaitingText(AwaitingText, path: "specs/awaiting/json.jsonl")
	for width in ["-2", "-1", "1", "4"] 'widths'
		spec.leaveOut(SpecSet.argument("indent", value: width.clone()), reason: "Json writes compact text or two spaces per level")
	end 'widths'
	spec.leaveOut(SpecSet.vectors(["ser-host-013", "ser-host-014", "ser-host-015", "ser-host-016", "ser-host-017"]), reason: "a String holds bytes, not UTF-16 code units")
	try spec.check(JsonAnswers.create())
end 'checkJson'

function main() returns ExitCode
	try checkJson() otherwise return 1
	return 0
end 'main'
```
```exitcode
0
```
