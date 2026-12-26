---
feature: tls-record
status: stable
keywords: [tls-record, Tls13RecordProtection, Tls12RecordProtection, TlsRecordError, TlsContentType, TlsOpenedRecord, record protection, aead, rfc8446, rfc5246, rfc5288, rfc7905, tls, crypto]
category: crypto
---

# `Tls13RecordProtection` and `Tls12RecordProtection` — TLS record protection

## Documentation

A record protection holds the AEAD key, the IV and the sequence number of one direction of a connection, and
seals or opens one record at a time. `Tls13RecordProtection.create(suite, key: k, iv: v)` takes a `Tls13CipherSuite`
and the 12-byte IV of `Tls13KeySchedule.trafficKeys`; `Tls12RecordProtection.create(suite, key: k, iv: v)` takes a
`Tls12CipherSuite` and the implicit IV of `Tls12Prf.keyBlock` (4 bytes for AES-GCM, 12 for ChaCha20-Poly1305). The
optional `sequenceNumber:` of `create` is the number of the first record, 0 by default; each successful
`seal` or `open` moves to the next number, and a refused one leaves it where it was. A key or IV of the wrong
length for the suite is `TlsRecordError.invalidKeyLength` or `invalidIvLength` at `create`.

| Call | Meaning |
|---|---|
| `tls13.seal(contentType, plaintext: p, paddingLength: n)` | the TLS 1.3 record of `p`: inner plaintext `p ‖ type ‖ n zero bytes`, the record header as additional data, `IV xor sequence number` as the nonce |
| `tls13.open(record)` | a `TlsOpenedRecord`: the `contentType()` and `plaintext()` of the record, with the padding removed |
| `tls12.seal(contentType, plaintext: p)` | the TLS 1.2 record of `p`: AES-GCM with the sequence number as the explicit nonce, or ChaCha20-Poly1305 with `IV xor sequence number` |
| `tls12.open(record)` | a `TlsOpenedRecord`; the explicit nonce of an AES-GCM record is taken as sent |

A `TlsContentType` is `changeCipherSpec` (20), `alert` (21), `handshake` (22) or `applicationData` (23); a
record carries only the last three. Each call throws a `TlsRecordError`, and the first check that fails decides it.
`seal`: `invalidContentType` for `changeCipherSpec`, `recordOverflow` past 2^14 bytes of content (2^14 + 1 with the
type byte and padding in TLS 1.3), `emptyFragment` for an empty handshake or alert. `open`: `decodeError` when
the record is shorter than its header or its length field is wrong, `protocolVersion` (TLS 1.2 only: the version is
not 0x0303), `unexpectedMessage` for another outer content type, an inner plaintext that is all zeros or whose
type is not 21 to 23, `recordOverflow` for a body over 2^14 + 256 bytes (TLS 1.3) or 2^14 + 2048 (TLS 1.2) or an
opened plaintext over its limit, and `badRecordMac` for any failed authentication, including a body too short
for its tag. The TLS 1.3 record version is not checked; it is authenticated as part of the header. A protection
whose last number, 2^64 - 1, has been used throws `sequenceNumberExhausted`.

`specs/canra-tls.md` holds `seal` and `open` to the canra `tls-record` vectors. The cases here hold what no vector does:
the numbering over several calls of one protection, and the compiler's refusal of a TLS 1.3 suite for TLS 1.2.

## Tests

<!-- test: tls-record.tls13-sequence-numbers -->
A `Tls13RecordProtection` numbers its records from the number given to `create`, 0 by default: each record it seals or opens takes the next number, a refused call keeps the number, and after 2^64 - 1 it refuses to go on.
```maxon
function toHex(bytes ByteArray) returns String
	var text = ""
	for byte in bytes 'eachByte'
		text = "{text}{byte:02x}"
	end 'eachByte'
	return text
end 'toHex'

function opened(label String, mutates protection Tls13RecordProtection, record ByteArray)
	if let result = try protection.open(record) 'innerOpened'
		print("{label} {result.contentType.rawValue} {toHex(result.plaintext())}\n")
	end 'innerOpened' else (failure) 'refused'
		print("{label} {failure}\n")
	end 'refused'
end 'opened'

function sealed(label String, mutates protection Tls13RecordProtection, contentType TlsContentType, message ByteArray)
	if let record = try protection.seal(contentType, plaintext: message) 'innerSealed'
		print("{label} {record.count()}\n")
	end 'innerSealed' else (failure) 'refused'
		print("{label} {failure}\n")
	end 'refused'
end 'sealed'

function main() returns ExitCode
	var key = ByteArray.create(0)
	key.resize(16)
	var iv = ByteArray.create(0)
	iv.resize(12)
	let suite = Tls13CipherSuite.aes128GcmSha256
	let message = "ping".toByteArray()
	var writer = try Tls13RecordProtection.create(suite, key: key, iv: iv) otherwise return 1
	let first = try writer.seal(TlsContentType.applicationData, plaintext: message) otherwise return 1
	let second = try writer.seal(TlsContentType.applicationData, plaintext: message) otherwise return 1
	var atOne = try Tls13RecordProtection.create(suite, key: key, iv: iv, sequenceNumber: 1) otherwise return 1
	let numbered = try atOne.seal(TlsContentType.applicationData, plaintext: message) otherwise return 1
	print("second is number one: {toHex(second) == toHex(numbered)}\n")
	print("first and second differ: {toHex(first) != toHex(second)}\n")
	var refusing = try Tls13RecordProtection.create(suite, key: key, iv: iv) otherwise return 1
	sealed("seal", protection: refusing, contentType: TlsContentType.changeCipherSpec, message: message)
	let afterRefusal = try refusing.seal(TlsContentType.applicationData, plaintext: message) otherwise return 1
	print("a refused seal keeps the number: {toHex(afterRefusal) == toHex(first)}\n")
	var reader = try Tls13RecordProtection.create(suite, key: key, iv: iv) otherwise return 1
	opened("second first", protection: reader, record: second)
	opened("first", protection: reader, record: first)
	opened("second", protection: reader, record: second)
	opened("first again", protection: reader, record: first)
	var last = try Tls13RecordProtection.create(suite, key: key, iv: iv, sequenceNumber: 18446744073709551615) otherwise return 1
	let final = try last.seal(TlsContentType.applicationData, plaintext: message) otherwise return 1
	print("final {final.count()}\n")
	sealed("seal", protection: last, contentType: TlsContentType.applicationData, message: message)
	opened("open", protection: last, record: final)
	var lastReader = try Tls13RecordProtection.create(suite, key: key, iv: iv, sequenceNumber: 18446744073709551615) otherwise return 1
	opened("last", protection: lastReader, record: final)
	opened("beyond", protection: lastReader, record: final)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
second is number one: true
first and second differ: true
seal invalidContentType
a refused seal keeps the number: true
second first badRecordMac
first 23 70696e67
second 23 70696e67
first again badRecordMac
final 26
seal sequenceNumberExhausted
open sequenceNumberExhausted
last 23 70696e67
beyond sequenceNumberExhausted
```

<!-- test: tls-record.tls12-sequence-numbers -->
<!-- tier: stdlib/net/tls -->
A `Tls12RecordProtection` numbers its records from the number given to `create`, 0 by default: each record it seals or opens takes the next number, a refused call keeps the number, and after 2^64 - 1 it refuses to go on.
```maxon
function toHex(bytes ByteArray) returns String
	var text = ""
	for byte in bytes 'eachByte'
		text = "{text}{byte:02x}"
	end 'eachByte'
	return text
end 'toHex'

function opened(label String, mutates protection Tls12RecordProtection, record ByteArray)
	if let result = try protection.open(record) 'innerOpened'
		print("{label} {result.contentType.rawValue} {toHex(result.plaintext())}\n")
	end 'innerOpened' else (failure) 'refused'
		print("{label} {failure}\n")
	end 'refused'
end 'opened'

function sealed(label String, mutates protection Tls12RecordProtection, contentType TlsContentType, message ByteArray)
	if let record = try protection.seal(contentType, plaintext: message) 'innerSealed'
		print("{label} {record.count()}\n")
	end 'innerSealed' else (failure) 'refused'
		print("{label} {failure}\n")
	end 'refused'
end 'sealed'

function main() returns ExitCode
	var key = ByteArray.create(0)
	key.resize(16)
	var iv = ByteArray.create(0)
	iv.resize(4)
	let suite = Tls12CipherSuite.ecdheRsaAes128GcmSha256
	let message = "ping".toByteArray()
	var writer = try Tls12RecordProtection.create(suite, key: key, iv: iv) otherwise return 1
	let first = try writer.seal(TlsContentType.applicationData, plaintext: message) otherwise return 1
	let second = try writer.seal(TlsContentType.applicationData, plaintext: message) otherwise return 1
	var atOne = try Tls12RecordProtection.create(suite, key: key, iv: iv, sequenceNumber: 1) otherwise return 1
	let numbered = try atOne.seal(TlsContentType.applicationData, plaintext: message) otherwise return 1
	print("second is number one: {toHex(second) == toHex(numbered)}\n")
	print("first and second differ: {toHex(first) != toHex(second)}\n")
	var refusing = try Tls12RecordProtection.create(suite, key: key, iv: iv) otherwise return 1
	sealed("seal", protection: refusing, contentType: TlsContentType.changeCipherSpec, message: message)
	let afterRefusal = try refusing.seal(TlsContentType.applicationData, plaintext: message) otherwise return 1
	print("a refused seal keeps the number: {toHex(afterRefusal) == toHex(first)}\n")
	var reader = try Tls12RecordProtection.create(suite, key: key, iv: iv) otherwise return 1
	opened("second first", protection: reader, record: second)
	opened("first", protection: reader, record: first)
	opened("second", protection: reader, record: second)
	opened("first again", protection: reader, record: first)
	var last = try Tls12RecordProtection.create(suite, key: key, iv: iv, sequenceNumber: 18446744073709551615) otherwise return 1
	let final = try last.seal(TlsContentType.applicationData, plaintext: message) otherwise return 1
	print("final {final.count()}\n")
	sealed("seal", protection: last, contentType: TlsContentType.applicationData, message: message)
	opened("open", protection: last, record: final)
	var lastReader = try Tls12RecordProtection.create(suite, key: key, iv: iv, sequenceNumber: 18446744073709551615) otherwise return 1
	opened("last", protection: lastReader, record: final)
	opened("beyond", protection: lastReader, record: final)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
second is number one: true
first and second differ: true
seal invalidContentType
a refused seal keeps the number: true
second first badRecordMac
first 23 70696e67
second 23 70696e67
first again badRecordMac
final 33
seal sequenceNumberExhausted
open sequenceNumberExhausted
last 23 70696e67
beyond sequenceNumberExhausted
```

<!-- test: tls-record.a-tls13-suite-is-refused-by-tls12 -->
<!-- tier: stdlib/net/tls -->
A TLS 1.3 suite is not a `Tls12CipherSuite`: the compiler refuses a `Tls12RecordProtection` created with one.
```maxon
function main() returns ExitCode
	var key = ByteArray.create(0)
	key.resize(16)
	var iv = ByteArray.create(0)
	iv.resize(4)
	var protection = try Tls12RecordProtection.create(Tls13CipherSuite.aes128GcmSha256, key: key, iv: iv) otherwise return 1
	let record = try protection.seal(TlsContentType.handshake, plaintext: key) otherwise return 1
	print("{record.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/tls-record/tls-record.a-tls13-suite-is-refused-by-tls12.maxon:7:45: argument type mismatch for 'suite': expected 'Tls12CipherSuite', got 'Tls13CipherSuite'
```
