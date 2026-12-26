---
feature: base64
status: stable
keywords: [base64, Base64, Base64Error, encode, decode, rfc4648, encoding]
category: stdlib
---

# `Base64` — RFC 4648 base64, standard alphabet, strict

## Documentation

| Call | Meaning |
|---|---|
| `Base64.encode(data)` | the padded base64 text of `data`, `A-Z a-z 0-9 + /` with `=` padding and no line breaks |
| `Base64.decode(text)` | the bytes `text` encodes; throws a `Base64Error` for any text `encode` cannot produce |

`decode` accepts exactly the strings `encode` produces. Its checks run in this order, and the first that fails
decides the error:

1. a character that is neither in the alphabet nor `=`, whitespace included: `invalidSymbol`;
2. a length that is not a multiple of 4, unpadded text included: `invalidLength`;
3. `=` anywhere but as one or two final characters: `invalidPadding`;
4. non-zero pad bits in the last symbol before the padding: `invalidPadding`.

`specs/canra-base64.md` holds both calls to the vectors of the saved spec `canra/base64`; the cases here hold
what no vector that runs there holds.

## Tests

<!-- test: base64.decode -->
`AA==` decodes to one zero byte.
```maxon
function toHex(bytes ByteArray) returns String
	var text = ""
	for byte in bytes 'eachByte'
		text = "{text}{byte:02x}"
	end 'eachByte'
	return text
end 'toHex'

function errorName(failure Base64Error) returns String
	return match failure 'name'
		invalidSymbol gives "invalidSymbol"
		invalidLength gives "invalidLength"
		invalidPadding gives "invalidPadding"
	end 'name'
end 'errorName'

function report(id String, text String)
	if let bytes = try Base64.decode(text) 'decoded'
		print("{id} [{toHex(bytes)}]\n")
	end 'decoded' else (failure) 'refused'
		print("{id} {errorName(failure)}\n")
	end 'refused'
end 'report'

function main() returns ExitCode
	report("decode-012", text: "AA==")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
decode-012 [00]
```

<!-- test: base64.decode-refuses-what-encode-cannot-produce -->
Whitespace, `!`, a non-ASCII symbol and non-zero pad bits, each with the one error the check order gives it.
```maxon
function toHex(bytes ByteArray) returns String
	var text = ""
	for byte in bytes 'eachByte'
		text = "{text}{byte:02x}"
	end 'eachByte'
	return text
end 'toHex'

function errorName(failure Base64Error) returns String
	return match failure 'name'
		invalidSymbol gives "invalidSymbol"
		invalidLength gives "invalidLength"
		invalidPadding gives "invalidPadding"
	end 'name'
end 'errorName'

function report(id String, text String)
	if let bytes = try Base64.decode(text) 'decoded'
		print("{id} [{toHex(bytes)}]\n")
	end 'decoded' else (failure) 'refused'
		print("{id} {errorName(failure)}\n")
	end 'refused'
end 'report'

function main() returns ExitCode
	report("decode-err-005", text: "Zm9v Zg==")
	report("decode-err-006", text: "Zm9v\nZg==")
	report("decode-err-007", text: "Zm9v\r\n")
	report("decode-err-010", text: "Zm9v!g==")
	report("decode-err-011", text: "Zm9v\u00E9g==")
	report("decode-err-017", text: "Zh==")
	report("decode-err-018", text: "Zm9=")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
decode-err-005 invalidSymbol
decode-err-006 invalidSymbol
decode-err-007 invalidSymbol
decode-err-010 invalidSymbol
decode-err-011 invalidSymbol
decode-err-017 invalidPadding
decode-err-018 invalidPadding
```
