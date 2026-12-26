---
feature: pem
status: stable
keywords: [pem, Pem, PemBlock, PemError, rfc7468, certificate, private key, base64, encoding]
category: stdlib
---

# `Pem` — RFC 7468 textual encoding

## Documentation

| Call | Meaning |
|---|---|
| `Pem.decode(text)` | every `-----BEGIN <label>-----` … `-----END <label>-----` block in `text`, in order, as an `Array with PemBlock` |
| `Pem.encode(label, data: data)` | one block in the strict RFC 7468 form: the BEGIN line, base64 lines of exactly 64 characters but the last, the END line, each ending in one LF |
| `block.label` | the text between `-----BEGIN ` and `-----` |
| `block.bytes` | the block's decoded body |

`decode` ignores text outside blocks, accepts LF and CRLF line endings and a last line without a line break,
ignores trailing blanks on a boundary line and whitespace anywhere in a body, and decodes the body with the
strict `Base64.decode`. It throws a `PemError`:

| Error | When |
|---|---|
| `unterminatedBlock` | a BEGIN line has no END line before the next BEGIN line or the end of the text |
| `labelMismatch` | a line inside a block begins `-----END ` but is not the END line of the block's label, exactly |
| `invalidBody` | the body, with its whitespace removed, is not strict base64 |
| `invalidLabel` | `encode` only: the label is not an RFC 7468 label |

`specs/canra-pem.md` holds both calls to the vectors of the saved spec `canra/pem`; the case here holds that one
call undoes the other.

## Tests

<!-- test: pem.decode-of-encode-gives-back-the-block -->
`Pem.decode` of what `Pem.encode` writes is one block with the label and bytes that went in: an empty body, a one-byte body under a hyphenated label, three bytes under the empty label, and a 100-byte body that spans three lines.
```maxon
function digit(symbol Byte) returns Byte
	if symbol >= 0x61 'letter'
		return symbol - 0x57
	end 'letter'
	return try symbol - 0x30 otherwise panic("out of range")
end 'digit'

function fromHex(hex String) returns ByteArray
	var bytes = ByteArray.create(0)
	var high = 0 as Byte
	var isHigh = true
	for symbol in hex.bytes() 'eachSymbol'
		if isHigh 'first'
			high = digit(symbol)
		end 'first' else 'second'
			bytes.push(try high * 16 + digit(symbol) otherwise panic("out of range"))
		end 'second'
		isHigh = not isHigh
	end 'eachSymbol'
	return bytes
end 'fromHex'

function toHex(bytes ByteArray) returns String
	var text = ""
	for byte in bytes 'eachByte'
		text = "{text}{byte:02x}"
	end 'eachByte'
	return text
end 'toHex'

function errorName(failure PemError) returns String
	return match failure 'name'
		unterminatedBlock gives "unterminatedBlock"
		labelMismatch gives "labelMismatch"
		invalidBody gives "invalidBody"
		invalidLabel gives "invalidLabel"
	end 'name'
end 'errorName'

function report(id String, label String, dataHex String)
	if let text = try Pem.encode(label, data: fromHex(dataHex)) 'encoded'
		if let blocks = try Pem.decode(text) 'decoded'
			print("{id} {blocks.count()}\n")
			for block in blocks 'eachBlock'
				print("{id} \"{block.label}\" [{toHex(block.bytes)}]\n")
			end 'eachBlock'
		end 'decoded' else (failure) 'decodeRefused'
			print("{id} decode {errorName(failure)}\n")
		end 'decodeRefused'
	end 'encoded' else (failure) 'encodeRefused'
		print("{id} encode {errorName(failure)}\n")
	end 'encodeRefused'
end 'report'

function main() returns ExitCode
	report("roundtrip-001", label: "PRIVATE KEY", dataHex: "")
	report("roundtrip-002", label: "A-B", dataHex: "ff")
	report("roundtrip-003", label: "", dataHex: "000102")
	report("roundtrip-004", label: "ROUND TRIP", dataHex: "000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f60616263")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
roundtrip-001 1
roundtrip-001 "PRIVATE KEY" []
roundtrip-002 1
roundtrip-002 "A-B" [ff]
roundtrip-003 1
roundtrip-003 "" [000102]
roundtrip-004 1
roundtrip-004 "ROUND TRIP" [000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f60616263]
```
