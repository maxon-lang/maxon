---
feature: canra-url
status: stable
keywords: [url, URL, URLError, parse, resolve, rfc3986, canra, SavedSpec, test vectors]
category: network
---

# `URL` held to the saved spec `canra/url`

## Documentation

`URL.parse` and `URL.resolve` (`stdlib/net/url/URL.maxon`) answer the vectors of the saved spec `canra/url`, and `SpecText`
is that spec's text. `AwaitingText` is `specs/awaiting/url.jsonl`: vectors of bugs that every published vector passed.

| Function of the spec | Asked of the library | Its answer |
|---|---|---|
| `parse` | `URL.parse(input)` | the seven parts, `null` for one that the URL lacks, or the name of the `URLError` |
| `resolve` | `URL.resolve(base, reference: r)` | the same |

A `URL` is made only from a text, so the case leaves out `to_string`, whose vectors give parts, and spells the parts that a
`resolve` vector gives as its base.

The case disputes one vector: where the merged path starts with `//` and the URL has no authority, `URL.resolve` keeps `/.` before
it, since the text of the URL would otherwise read as one with an authority (RFC 3986 section 4.2).

## Tests

<!-- test: canra-url.vectors -->
<!-- vectors: canra/url awaiting -->
<!-- covers: stdlib/net/url, stdlib/net/urlsyntax -->
```maxon
type UrlAnswers implements SpecAnswers
	static function create() returns Self
		return Self{}
	end 'create'

	function answer(mutates self, vector SpecVector) returns SpecAnswer throws SpecProblem
		match vector.operation 'called'
			"parse" then return parsed(try vector.given.textAt("input"))
			"resolve" then return try resolved(try vector.given.at("base"), reference: try vector.given.textAt("reference"))
			default throws SpecProblem.unanswered(vector.operation.clone())
		end 'called'
	end 'answer'
end 'UrlAnswers'

function parsed(input String) returns SpecAnswer
	let url = try URL.parse(input) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(recordOf(url))
end 'parsed'

function resolved(base SpecValue, reference String) returns SpecAnswer throws SpecProblem
	let text = try spelled(base)
	let from = try URL.parse(text) otherwise panic("a vector's base is a URL")
	let url = try URL.resolve(from, reference: reference) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(recordOf(url))
end 'resolved'

// The text of a URL that a vector gives in parts: only a text makes a URL.
function spelled(url SpecValue) returns String throws SpecProblem
	let scheme = try url.textAt("scheme")
	let schemePart = "" if scheme.isEmpty() else "{scheme}:"
	let userinfo = partText(url, name: "userinfo", before: "", after: "@")
	let authority = partText(url, name: "host", before: "//{userinfo}", after: portText(url))
	let query = partText(url, name: "query", before: "?", after: "")
	return "{schemePart}{authority}{try url.textAt("path")}{query}{partText(url, name: "fragment", before: "#", after: "")}"
end 'spelled'

// A part between its delimiters, and no text for one that is null.
function partText(url SpecValue, name String, before String, after String) returns String
	let text = try url.textAt(name) otherwise return ""
	return "{before}{text}{after}"
end 'partText'

function portText(url SpecValue) returns String
	let port = try url.integerAt("port") otherwise return ""
	return ":{port}"
end 'portText'

function recordOf(url URL) returns SpecValue
	var userinfo = SpecValue.absent
	if let held = try url.userinfo() 'userinfo'
		userinfo = SpecValue.text(held)
	end 'userinfo'
	var host = SpecValue.absent
	if let held = try url.authorityHost() 'host'
		host = SpecValue.text(held)
	end 'host'
	var port = SpecValue.absent
	if let held = try url.port() 'port'
		port = SpecValue.number("{held}")
	end 'port'
	var query = SpecValue.absent
	if let held = try url.query() 'query'
		query = SpecValue.text(held)
	end 'query'
	var fragment = SpecValue.absent
	if let held = try url.fragment() 'fragment'
		fragment = SpecValue.text(held)
	end 'fragment'
	return SpecValue.record([
		SpecField.create("scheme", value: SpecValue.text(url.scheme.clone())),
		SpecField.create("userinfo", value: userinfo),
		SpecField.create("host", value: host),
		SpecField.create("port", value: port),
		SpecField.create("path", value: SpecValue.text(url.path.clone())),
		SpecField.create("query", value: query),
		SpecField.create("fragment", value: fragment)
	])
end 'recordOf'

function checkUrl() throws TestFailure
	var spec = try SavedSpec.of(SpecText, name: "canra/url")
	try spec.awaitingText(AwaitingText, path: "specs/awaiting/url.jsonl")
	spec.leaveOut(SpecSet.operation("to_string"), reason: "a URL is made from a text, not from parts")
	spec.leaveOut(SpecSet.vectors(["resolve-074"]), reason: "URL.parse puts a scheme in lower case, so no base has one in capitals")
	spec.dispute(["resolve-067"], reason: "a path that starts with // needs /. before it where the URL has no authority")
	try spec.check(UrlAnswers.create())
end 'checkUrl'

function main() returns ExitCode
	try checkUrl() otherwise return 1
	return 0
end 'main'
```
```exitcode
0
```
