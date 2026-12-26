---
feature: canra-der
status: stable
keywords: [der, DerReader, DerError, asn1, x690, canra, SavedSpec, test vectors]
category: crypto
---

# `DerReader` held to the saved spec `canra/der`

## Documentation

`DerReader` (`stdlib/crypto/der/Der.maxon`) answers the vectors of the saved spec `canra/der`, and `SpecText` is that spec's
text. The case is compiled in that module, so it calls what the module does not export.

| Function of the spec | Asked of the library | Its answer |
|---|---|---|
| `read_header` | `DerReader.peekHeader` | the fields of the header, or the name of the `DerError` |
| `decode` | the read of `DerReader` that each tag calls for, down the tree, then `finish` | the tree of the spec's `Node`, or the name of the `DerError` |
| `decode_prefix` | the same without `finish` | the tree and the octets it took |
| `decode_value` | the content as an element of the type, read as `decode` reads one | the same as `decode` |

`DerReader` is asked for one element of a known type at a time. The case picks the read by the tag, so `unexpectedTag` is the
answer to a tag in the wrong form, the spec's `InvalidConstruction`. The decimal text of an integer and the dotted text of an
object identifier are made by the case from the octets that the library checked.

What a schema decides is its reader's in Maxon: the depth of a tree, the order of a SET and the tags that the library has no read
for. The case leaves those vectors out, and the functions that write DER, of which the library has only what its own keys need.

## Tests

<!-- test: canra-der.vectors -->
<!-- vectors: canra/der -->
<!-- covers: stdlib/crypto/der -->
<!-- tier: stdlib/crypto/der -->
```maxon
typealias DecimalDigit = int(0 to 9)

// Least significant first.
typealias DecimalDigits = Array with DecimalDigit

typealias DigitCarry = int(0 to 65535)

let DecimalBase = 10

let OctetBase = 256

let ArcBase = 128

// The first subidentifier holds the first two arcs: 40 times the first and the second.
let TensPerRoot = 4

let LastRoot = 2

type DerAnswers implements SpecAnswers
	static function create() returns Self
		return Self{}
	end 'create'

	function answer(mutates self, vector SpecVector) returns SpecAnswer throws SpecProblem
		match vector.operation 'called'
			"read_header" then return headerAnswer(try vector.given.bytesAt("der"))
			"decode" then return try treeAnswerOf(vector.given)
			"decode_prefix" then return try prefixAnswerOf(vector.given)
			"decode_value" then return try valueAnswer(try vector.given.textAt("type"), content: try vector.given.bytesAt("content"))
			default throws SpecProblem.unanswered(vector.operation.clone())
		end 'called'
	end 'answer'
end 'DerAnswers'

function refusalOf(error DerError) returns SpecAnswer
	return SpecAnswer.refuses("InvalidConstruction" if error == DerError.unexpectedTag else error.name)
end 'refusalOf'

function headerAnswer(der ByteArray) returns SpecAnswer
	let header = try DerReader.create(der).peekHeader() otherwise (error) 'refused'
		return refusalOf(error)
	end 'refused'
	return SpecAnswer.gives(SpecValue.record([
		SpecField.create("class", value: SpecValue.text(classText(header.tagClass).toLower())),
		SpecField.create("constructed", value: SpecValue.flag(header.isConstructed())),
		SpecField.create("number", value: SpecValue.number("{header.tagNumber}")),
		SpecField.create("length", value: SpecValue.number("{header.length}")),
		SpecField.create("header_length", value: SpecValue.number("{header.contentStart}"))
	]))
end 'headerAnswer'

function classText(tagClass DerTagClass) returns String
	return match tagClass 'which'
		universal gives "UNIVERSAL"
		application gives "APPLICATION"
		contextSpecific gives "CONTEXT"
		private gives "PRIVATE"
	end 'which'
end 'classText'

function treeAnswerOf(given SpecValue) returns SpecAnswer throws SpecProblem
	try checkOptions(given)
	return treeAnswer(try given.bytesAt("der"))
end 'treeAnswerOf'

function prefixAnswerOf(given SpecValue) returns SpecAnswer throws SpecProblem
	try checkOptions(given)
	return prefixAnswer(try given.bytesAt("der"))
end 'prefixAnswerOf'

// A reader takes the members of a SET in the order they come, which is what `set_of` false asks.
function checkOptions(given SpecValue) throws SpecProblem
	let options = try given.at("options") otherwise return
	let ordered = try options.flagAt("set_of")
	if ordered then throw SpecProblem.argument("set_of", problem: "asks for an order that DerReader does not check")
end 'checkOptions'

function treeAnswer(der ByteArray) returns SpecAnswer
	let node = try wholeTree(der) otherwise (error) 'refused'
		return refusalOf(error)
	end 'refused'
	return SpecAnswer.gives(node)
end 'treeAnswer'

function wholeTree(der ByteArray) returns SpecValue throws DerError
	var reader = DerReader.create(der)
	let node = try nodeFrom(reader)
	try reader.finish()
	return node
end 'wholeTree'

function prefixAnswer(der ByteArray) returns SpecAnswer
	var reader = DerReader.create(der)
	let node = try nodeFrom(reader) otherwise (error) 'refused'
		return refusalOf(error)
	end 'refused'
	return SpecAnswer.gives(SpecValue.record([
		SpecField.create("node", value: node),
		SpecField.create("consumed", value: SpecValue.number("{reader.position}"))
	]))
end 'prefixAnswer'

function valueAnswer(kind String, content ByteArray) returns SpecAnswer throws SpecProblem
	let tag = match kind 'tag'
		"BOOLEAN" gives 1
		"INTEGER" gives 2
		"BIT_STRING" gives 3
		"OCTET_STRING" gives 4
		"NULL" gives 5
		"OBJECT_IDENTIFIER" gives 6
		"UTF8String" gives 12
		"PrintableString" gives 19
		"TeletexString" gives 20
		"IA5String" gives 22
		"UTCTime" gives 23
		"GeneralizedTime" gives 24
		"UniversalString" gives 28
		"BMPString" gives 30
		default throws SpecProblem.unanswered(kind.clone())
	end 'tag'
	return treeAnswer(derElement(tag as Byte, contents: content))
end 'valueAnswer'

function nodeFrom(mutates reader DerReader) returns SpecValue throws DerError
	let header = try reader.peekHeader()
	if header.tagClass != DerTagClass.universal then return try genericNode(reader, header: header)
	match header.tagNumber 'tag'
		1 then return nodeOf("BOOLEAN", fields: [SpecField.create("value", value: SpecValue.flag(try reader.readBoolean()))])
		2 then return integerNode(try reader.readSignedInteger())
		3 then return bitStringNode(try reader.readBitString())
		4 then return nodeOf("OCTET_STRING", fields: [hexField(try reader.readOctetString())])
		5 then return try nullNode(reader)
		6 then return nodeOf("OBJECT_IDENTIFIER", fields: [textField(dottedText(try reader.readObjectIdentifier()))])
		12 then return nodeOf("UTF8String", fields: [textField(try reader.readString())])
		16 then return nodeOf("SEQUENCE", fields: [try childrenField(try reader.enterSequence())])
		17 then return nodeOf("SET", fields: [try childrenField(try reader.enterSet())])
		19 then return nodeOf("PrintableString", fields: [textField(try reader.readString())])
		20 then return nodeOf("TeletexString", fields: [textField(try reader.readString())])
		22 then return nodeOf("IA5String", fields: [textField(try reader.readString())])
		23 then return try utcTimeNode(reader, header: header)
		24 then return try generalizedTimeNode(reader, header: header)
		28 then return nodeOf("UniversalString", fields: [textField(try reader.readString())])
		30 then return nodeOf("BMPString", fields: [textField(try reader.readString())])
		default then return try genericNode(reader, header: header)
	end 'tag'
end 'nodeFrom'

function nodeOf(kind String, fields SpecFields) returns SpecValue
	var all = SpecFields from [SpecField.create("type", value: SpecValue.text(kind.clone()))]
	for field in fields 'each'
		all.push(field.clone())
	end 'each'
	return SpecValue.record(all)
end 'nodeOf'

function textField(text String) returns SpecField
	return SpecField.create("value", value: SpecValue.text(text.clone()))
end 'textField'

function hexField(octets ByteArray) returns SpecField
	return SpecField.create("hex", value: SpecValue.text(Hex.encode(octets)))
end 'hexField'

function childrenField(content DerReader) returns SpecField throws DerError
	var reader = content.clone()
	var children = SpecValues.create(0)
	while not reader.isAtEnd() 'eachChild'
		children.push(try nodeFrom(reader))
	end 'eachChild'
	return SpecField.create("children", value: SpecValue.list(children))
end 'childrenField'

function genericNode(mutates reader DerReader, header DerHeader) returns SpecValue throws DerError
	let content = try childrenField(reader.enter(header)) if header.isConstructed() else hexField(reader.take(header))
	return nodeOf(classText(header.tagClass), fields: [
		SpecField.create("number", value: SpecValue.number("{header.tagNumber}")),
		SpecField.create("constructed", value: SpecValue.flag(header.isConstructed())),
		content
	])
end 'genericNode'

function nullNode(mutates reader DerReader) returns SpecValue throws DerError
	try reader.readNull()
	return nodeOf("NULL", fields: SpecFields.create(0))
end 'nullNode'

function bitStringNode(bits DerBitString) returns SpecValue
	return nodeOf("BIT_STRING", fields: [
		SpecField.create("unused_bits", value: SpecValue.number("{bits.unusedBits}")),
		hexField(bits.bytes())
	])
end 'bitStringNode'

function utcTimeNode(mutates reader DerReader, header DerHeader) returns SpecValue throws DerError
	let text = contentText(reader, header: header)
	return timeNode("UTCTime", text: text, unix: try reader.readUtcTime())
end 'utcTimeNode'

function generalizedTimeNode(mutates reader DerReader, header DerHeader) returns SpecValue throws DerError
	let text = contentText(reader, header: header)
	return timeNode("GeneralizedTime", text: text, unix: try reader.readGeneralizedTime())
end 'generalizedTimeNode'

function contentText(reader DerReader, header DerHeader) returns String
	var ahead = reader.clone()
	return String.from(ahead.take(header))
end 'contentText'

function timeNode(kind String, text String, unix UnixSeconds) returns SpecValue
	return nodeOf(kind, fields: [textField(text), SpecField.create("unix", value: SpecValue.number("{unix}"))])
end 'timeNode'

function integerNode(content ByteArray) returns SpecValue
	return nodeOf("INTEGER", fields: [textField(integerText(content)), hexField(content)])
end 'integerNode'

// The decimal text of big-endian two's complement: that of a negative number is one more than its octets inverted.
function integerText(content ByteArray) returns String
	let first = try content.get(0) otherwise panic("the library gives an INTEGER of one octet or more")
	let isNegative = first >= derSignBit
	var digits = DecimalDigits.create(0)
	for octet in content 'eachOctet'
		scaleAndAdd(digits, base: OctetBase, added: (octet xor derAllOnesOctet if isNegative else octet) as DigitCarry)
	end 'eachOctet'
	if isNegative then scaleAndAdd(digits, base: 1, added: 1)
	return "-{decimalText(digits)}" if isNegative else decimalText(digits)
end 'integerText'

function scaleAndAdd(mutates digits DecimalDigits, base DigitCarry, added DigitCarry)
	var carry = added
	for i in 0 upto digits.count() 'eachDigit'
		let scaled = (digits.get(i) as DigitCarry) * base + carry
		digits.set(i, value: (scaled mod DecimalBase) as DecimalDigit)
		carry = scaled / DecimalBase
	end 'eachDigit'
	while carry > 0 'grows'
		digits.push((carry mod DecimalBase) as DecimalDigit)
		carry = carry / DecimalBase
	end 'grows'
end 'scaleAndAdd'

function decimalText(digits DecimalDigits) returns String
	var text = ""
	for digit in digits 'eachDigit'
		text = "{digit}{text}"
	end 'eachDigit'
	return "0" if text.isEmpty() else text
end 'decimalText'

// The dotted text of an object identifier's octets, whose arcs may be of any size.
function dottedText(content ByteArray) returns String
	var text = ""
	var digits = DecimalDigits.create(0)
	for octet in content 'eachOctet'
		scaleAndAdd(digits, base: ArcBase, added: (octet and derSevenBitMask) as DigitCarry)
		if (octet and derContinuationBit) != 0 then continue 'eachOctet'
		text = firstArcs(digits) if text.isEmpty() else "{text}.{decimalText(digits)}"
		digits = DecimalDigits.create(0)
	end 'eachOctet'
	return text
end 'dottedText'

function firstArcs(digits DecimalDigits) returns String
	let tens = try digits.get(1) otherwise 0
	let root = LastRoot if digits.count() > 2 else (tens / TensPerRoot)
	var second = digits.clone()
	takeTens(second, tens: (root * TensPerRoot) as DigitCarry)
	return "{root}.{decimalText(second)}"
end 'firstArcs'

function takeTens(mutates digits DecimalDigits, tens DigitCarry)
	var taken = tens
	for i in 1 upto digits.count() 'eachDigit'
		let digit = digits.get(i) as DigitCarry
		if digit >= taken 'enough'
			digits.set(i, value: (digit - taken) as DecimalDigit)
			break 'eachDigit'
		end 'enough'
		digits.set(i, value: try (digit + DecimalBase - taken) as DecimalDigit otherwise panic("a digit"))
		taken = 1
	end 'eachDigit'
	while not digits.isEmpty() and digits.get(digits.count() - 1) == 0 'leadingZeros'
		_ = digits.pop()
	end 'leadingZeros'
end 'takeTens'

function checkDer() throws TestFailure
	var spec = try SavedSpec.of(SpecText, name: "canra/der")
	for name in ["encode", "encode_header"] 'writers'
		spec.leaveOut(SpecSet.operation(name.clone()), reason: "the library writes only what its own keys need")
	end 'writers'
	spec.leaveOut(SpecSet.argument("check_length", value: "false"), reason: "peekHeader always holds a length to its input")
	spec.leaveOut(SpecSet.argument("options.fractional_seconds", value: "true"), reason: "the library reads the times of RFC 5280, which have no fraction")
	for kind in ["ENUMERATED", "NumericString", "VisibleString"] 'kinds'
		spec.leaveOut(SpecSet.argument("type", value: kind.clone()), reason: "DerReader has no read for the type")
	end 'kinds'
	let untyped = ["decode-011", "decode-025", "decode-026", "decode-086", "decode-122", "decode-123", "decode-124", "decode-err-064", "decode-err-071", "decode-err-072", "decode-err-110", "decode-err-111", "decode-err-112", "decode-err-113", "decode-err-114", "decode-err-130", "decode-err-131", "decode-err-135", "decode-err-239"]
	spec.leaveOut(SpecSet.vectors(untyped), reason: "DerReader has no read for ENUMERATED, NumericString and VisibleString")
	let otherForms = ["decode-err-017", "decode-err-018", "decode-err-019", "decode-err-020", "decode-err-021", "decode-err-022", "decode-err-023", "decode-err-024", "decode-err-025", "decode-err-026", "decode-err-027", "decode-err-028", "decode-err-029", "decode-err-030", "decode-err-031", "decode-err-032", "decode-err-033", "decode-prefix-err-022", "decode-prefix-err-023"]
	spec.leaveOut(SpecSet.vectors(otherForms), reason: "the form of a tag that no read takes is its caller's to refuse")
	for depth in ["1", "2", "3"] 'depths'
		spec.leaveOut(SpecSet.argument("options.max_depth", value: depth.clone()), reason: "a reader's caller enters each level itself")
	end 'depths'
	spec.leaveOut(SpecSet.error("NestingTooDeep"), reason: "a reader's caller enters each level itself")
	spec.leaveOut(SpecSet.error("UnorderedSet"), reason: "a schema's reader decides whether a SET is a SET OF")
	spec.leaveOut(SpecSet.error("LengthOverflow"), reason: "DerReader calls a length of more than 8 octets truncated")
	spec.leaveOut(SpecSet.error("ReservedTag"), reason: "a tag that no read takes is its caller's to refuse")
	spec.leaveOut(SpecSet.error("UnsupportedType"), reason: "a read is a function, not a type's name")
	try spec.check(DerAnswers.create())
end 'checkDer'

function main() returns ExitCode
	try checkDer() otherwise return 1
	return 0
end 'main'
```
```exitcode
0
```
