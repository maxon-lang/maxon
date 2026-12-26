---
feature: canra-tls
status: stable
keywords: [tls, TLS, Tls13KeySchedule, Tls12Prf, Tls13RecordProtection, Tls12RecordProtection, canra, SavedSpec, test vectors]
category: crypto
---

# TLS held to the saved spec `canra/tls`

## Documentation

`stdlib/net/tls` answers the vectors of the saved spec `canra/tls`, and `SpecText` is that spec's text. The case is
compiled in that module, so it calls what the module does not export. Each family of functions has a file of the case,
and `main.maxon` holds what they share.

| Function of the spec | Call | Answer |
|---|---|---|
| `tls13_seal` / `tls13_open` | `Tls13RecordProtection.create(suite, key: k, iv: v, sequenceNumber: n)`, then `seal` / `open` | the record, or the content type and plaintext, or the name of the `TlsRecordError` |
| `tls12_seal` / `tls12_open` | the same of `Tls12RecordProtection` | the same |
| `hkdf_expand_label` to `next_application_traffic_secret` | the function of `Tls13KeySchedule` | the secret, key or `verify_data`, or the name of the `Tls13KeyScheduleError` |
| `tls12_prf` to `tls12_handshake_hash` | the function of `Tls12Prf` | the secret, key block or `verify_data`, or the name of the `Tls12PrfError` |
| `client_handshake` | `TlsClientHandshake.create(config, entropy: e, peer: p, helloSource: h)` over the vector's records | the fields of the spec's `Trace`, or the name of the `TlsHandshakeError`; beside it the records sent, the alert last, only where the vector asks for them |
| `server_handshake` | `TlsServerHandshake.create(config, entropy: e, peer: p)` over the vector's records | the same |
| `decode_handshake` / `encode_handshake` | `TlsHandshakeCodec.decode(message, protocol: p)` / `encode(message)` | every field of the spec's `HandshakeMessage`, or the name of the `TlsCodecError`; the bytes of the message |

An argument is passed as the vector states it. `sequence_number` is read from the number's text, since it can pass what
`SpecInteger` holds. A `head_hex` or `tail_hex` that a `record_sealed` omits is empty, as the spec says.

The spec's `record_sealed` is a record that the library's sealers refuse to make, being past a size limit or without a
content type, so the case seals it with the AEAD itself.

The spec's `fixture` lines are data: a text `$name` of a vector's arguments or expected answer is replaced by the hexadecimal
text of the fixture of that name, its parts joined in increasing order. A text that names no fixture stands for itself.

A handshake runs on a machine whose entropy and clock are the vector's: it is given the vector's records in order, and the
spec's `Trace` of it is compared, the records that it sends included. Where a vector asks for them, the records sent before a
failure, the alert last, are compared beside the error. A
field that a vector's `config` omits has the default that the spec states, written in the case, since the library's order
of cipher suites follows the processor.

The case leaves out, class by class, a cipher suite, a content type, a hash or a sender that the library's enumerations
do not name, and the handshakes whose `config` names a group of ML-KEM or a scheme or a key of ML-DSA, which the library
lacks. A class of ML-KEM or ML-DSA is left out whole, also where a vector's answer does not turn on the algorithm.

## Tests

<!-- test: canra-tls.vectors -->
<!-- vectors: canra/tls parts=2 -->
<!-- covers: stdlib/net/tls, stdlib/net/tlserror -->
<!-- tier: stdlib/net/tls -->
```maxon
// --- file: main.maxon
type TlsAnswers implements SpecAnswers
	static function create() returns Self
		return Self{}
	end 'create'

	function answer(mutates self, vector SpecVector) returns SpecAnswer throws SpecProblem
		match vector.operation 'called'
			"tls13_seal" then return try recordSeal13(vector.given)
			"tls13_open" then return try recordOpen13(vector.given)
			"tls12_seal" then return try recordSeal12(vector.given)
			"tls12_open" then return try recordOpen12(vector.given)
			"hkdf_expand_label" then return try derivedExpandLabel(vector.given)
			"derive_secret" then return try derivedSecret(vector.given)
			"transcript_hash" then return try derivedTranscriptHash(vector.given)
			"message_hash" then return try derivedMessageHash(vector.given)
			"key_schedule" then return try derivedKeySchedule(vector.given)
			"traffic_keys" then return try derivedTrafficKeys(vector.given)
			"tls13_finished_verify_data" then return try derivedFinished13(vector.given)
			"next_application_traffic_secret" then return try derivedNextSecret(vector.given)
			"tls12_prf" then return try derivedPrf(vector.given)
			"tls12_master_secret" then return try derivedMasterSecret(vector.given)
			"tls12_extended_master_secret" then return try derivedExtendedMasterSecret(vector.given)
			"tls12_key_block" then return try derivedKeyBlock(vector.given)
			"tls12_finished_verify_data" then return try derivedFinished12(vector.given)
			"tls12_handshake_hash" then return try derivedHandshakeHash(vector.given)
			"decode_handshake" then return try codecDecoded(vector.given)
			"encode_handshake" then return try codecEncoded(vector)
			"client_handshake" then return try clientHandshake(vector.given)
			"server_handshake" then return try serverHandshake(vector.given)
			default throws SpecProblem.unanswered(vector.operation.clone())
		end 'called'
	end 'answer'
end 'TlsAnswers'

function suite13(given SpecValue) returns Tls13CipherSuite throws SpecProblem
	match try given.textAt("cipher_suite") 'suite'
		"TLS_AES_128_GCM_SHA256" then return Tls13CipherSuite.aes128GcmSha256
		"TLS_AES_256_GCM_SHA384" then return Tls13CipherSuite.aes256GcmSha384
		"TLS_CHACHA20_POLY1305_SHA256" then return Tls13CipherSuite.chaCha20Poly1305Sha256
		default throws SpecProblem.argument("cipher_suite", problem: "names no suite of Tls13CipherSuite")
	end 'suite'
end 'suite13'

function suite12(given SpecValue) returns Tls12CipherSuite throws SpecProblem
	match try given.textAt("cipher_suite") 'suite'
		"TLS_ECDHE_ECDSA_WITH_AES_128_GCM_SHA256" then return Tls12CipherSuite.ecdheEcdsaAes128GcmSha256
		"TLS_ECDHE_RSA_WITH_AES_128_GCM_SHA256" then return Tls12CipherSuite.ecdheRsaAes128GcmSha256
		"TLS_ECDHE_ECDSA_WITH_AES_256_GCM_SHA384" then return Tls12CipherSuite.ecdheEcdsaAes256GcmSha384
		"TLS_ECDHE_RSA_WITH_AES_256_GCM_SHA384" then return Tls12CipherSuite.ecdheRsaAes256GcmSha384
		"TLS_ECDHE_ECDSA_WITH_CHACHA20_POLY1305_SHA256" then return Tls12CipherSuite.ecdheEcdsaChaCha20Poly1305Sha256
		"TLS_ECDHE_RSA_WITH_CHACHA20_POLY1305_SHA256" then return Tls12CipherSuite.ecdheRsaChaCha20Poly1305Sha256
		default throws SpecProblem.argument("cipher_suite", problem: "names no suite of Tls12CipherSuite")
	end 'suite'
end 'suite12'

// The items of a list argument, each the hexadecimal text of bytes.
function byteListAt(given SpecValue, name String) returns ByteArrays throws SpecProblem
	var values = ByteArrays.create(0)
	for item in try given.itemsAt(name) 'eachItem'
		match item 'kind'
			text(digits) then values.push(try Hex.decode(digits) otherwise throw SpecProblem.argument(name.clone(), problem: "holds an item that is no hexadecimal text"))
			default throws SpecProblem.argument(name.clone(), problem: "holds an item that is no text")
		end 'kind'
	end 'eachItem'
	return values
end 'byteListAt'

function byteListValue(values ByteArrays) returns SpecValue
	var items = SpecValues.create(0)
	for value in values 'eachValue'
		items.push(SpecValue.bytes(value.clone()))
	end 'eachValue'
	return SpecValue.list(items)
end 'byteListValue'

// A code point, or another number of a message or a configuration, from a vector's JSON to the library's type of it.
extension int
	static function wireCode(value SpecInteger, name String) returns Self throws SpecProblem
		return try value as Self otherwise throw SpecProblem.argument(name.clone(), problem: "is past the range of the library's type")
	end 'wireCode'

	static function wireCodesAt(record SpecValue, name String) returns Array with Self throws SpecProblem
		var codes as Array with Self
		codes = Array.create(0)
		for item in try record.itemsAt(name) 'eachItem'
			match item 'kind'
				number(digits) then codes.push(try Self.wireCode(try SpecInteger.fromString(digits) otherwise throw SpecProblem.argument(name.clone(), problem: "holds an item that is no whole number"), name: name))
				default throws SpecProblem.argument(name.clone(), problem: "holds an item that is no number")
			end 'kind'
		end 'eachItem'
		return codes
	end 'wireCodesAt'
end 'int'

function bytesField(name String, value ByteArray) returns SpecField
	return SpecField.create(name.clone(), value: SpecValue.bytes(value.clone()))
end 'bytesField'

function checkTls() throws TestFailure
	var spec = try SavedSpec.of(SpecText, name: "canra/tls")
	let fixtures = try fixtureTexts(spec.dataOf("fixture")) otherwise panic("a fixture line has a name, a part and its text")
	spec.rewriteTexts(function(text String) gives fixtureResolved(text, fixtures: fixtures))
	spec.leaveOut(SpecSet.argument("content_type", value: "0"), reason: "TlsContentType has no case for 0, so the call does not compile")
	spec.leaveOut(SpecSet.argument("hash", value: "sha1"), reason: "HashAlgorithm has no SHA-1, so the call does not compile")
	spec.leaveOut(SpecSet.argument("sender", value: "Client"), reason: "Tls12Sender is client or server, so the call does not compile")
	spec.leaveOut(SpecSet.error("UnsupportedCipherSuite"), reason: "a suite is a case of its version's enumeration, so the call does not compile")
	spec.leaveOut(SpecSet.argument("config.groups", value: "512"), reason: "the library has no ML-KEM: MLKEM512 (512)")
	spec.leaveOut(SpecSet.argument("config.groups", value: "513"), reason: "the library has no ML-KEM: MLKEM768 (513)")
	spec.leaveOut(SpecSet.argument("config.groups", value: "514"), reason: "the library has no ML-KEM: MLKEM1024 (514)")
	spec.leaveOut(SpecSet.argument("config.groups", value: "4587"), reason: "the library has no ML-KEM: SecP256r1MLKEM768 (4587)")
	spec.leaveOut(SpecSet.argument("config.groups", value: "4588"), reason: "the library has no ML-KEM: X25519MLKEM768 (4588)")
	spec.leaveOut(SpecSet.argument("config.groups", value: "4589"), reason: "the library has no ML-KEM: SecP384r1MLKEM1024 (4589)")
	spec.leaveOut(SpecSet.argument("config.private_key.algorithm", value: "ml-dsa-87"), reason: "the library has no ML-DSA key: ml-dsa-87")
	spec.leaveOut(SpecSet.argument("config.signature_algorithms", value: "2308"), reason: "the library has no ML-DSA: mldsa44 (2308)")
	spec.leaveOut(SpecSet.argument("config.signature_algorithms", value: "2309"), reason: "the library has no ML-DSA: mldsa65 (2309)")
	spec.leaveOut(SpecSet.argument("config.signature_algorithms", value: "2310"), reason: "the library has no ML-DSA: mldsa87 (2310)")
	try spec.check(TlsAnswers.create())
end 'checkTls'

function main() returns ExitCode
	try checkTls() otherwise return 1
	return 0
end 'main'

// --- file: derivation.maxon
function derivedExpandLabel(given SpecValue) returns SpecAnswer throws SpecProblem
	let suite = try suite13(given)
	let secret = try given.bytesAt("secret")
	let label = try given.textAt("label")
	let context = try given.bytesAt("context")
	let stated = try given.integerAt("length")
	let length = try stated as HkdfOutputLength otherwise throw SpecProblem.argument("length", problem: "is past what HkdfOutputLength holds")
	let expanded = try Tls13KeySchedule.expandLabel(suite, secret: secret, label: label, context: context, length: length) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(SpecValue.bytes(expanded))
end 'derivedExpandLabel'

function derivedSecret(given SpecValue) returns SpecAnswer throws SpecProblem
	let suite = try suite13(given)
	let secret = try given.bytesAt("secret")
	let label = try given.textAt("label")
	let transcriptHash = try given.bytesAt("transcript_hash")
	let derived = try Tls13KeySchedule.deriveSecret(suite, secret: secret, label: label, transcriptHash: transcriptHash) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(SpecValue.bytes(derived))
end 'derivedSecret'

function derivedTranscriptHash(given SpecValue) returns SpecAnswer throws SpecProblem
	let suite = try suite13(given)
	let messages = try byteListAt(given, name: "messages_hex")
	return SpecAnswer.gives(SpecValue.bytes(Tls13KeySchedule.transcriptHash(suite, messages: messages)))
end 'derivedTranscriptHash'

function derivedMessageHash(given SpecValue) returns SpecAnswer throws SpecProblem
	let suite = try suite13(given)
	let clientHello = try given.bytesAt("client_hello")
	return SpecAnswer.gives(SpecValue.bytes(Tls13KeySchedule.messageHash(suite, clientHello: clientHello)))
end 'derivedMessageHash'

function derivedKeySchedule(given SpecValue) returns SpecAnswer throws SpecProblem
	let suite = try suite13(given)
	let sharedSecret = try given.bytesAt("shared_secret")
	let helloHash = try given.bytesAt("hello_hash")
	let serverFinishedHash = try given.bytesAt("server_finished_hash")
	let secrets = try Tls13KeySchedule.keySchedule(suite, sharedSecret: sharedSecret, helloHash: helloHash, serverFinishedHash: serverFinishedHash) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	var fields = SpecFields.create(0)
	fields.push(bytesField("early_secret", value: secrets.earlySecret))
	fields.push(bytesField("handshake_secret", value: secrets.handshakeSecret))
	fields.push(bytesField("client_handshake_traffic_secret", value: secrets.clientHandshakeTrafficSecret))
	fields.push(bytesField("server_handshake_traffic_secret", value: secrets.serverHandshakeTrafficSecret))
	fields.push(bytesField("master_secret", value: secrets.masterSecret))
	fields.push(bytesField("client_application_traffic_secret_0", value: secrets.clientApplicationTrafficSecret0))
	fields.push(bytesField("server_application_traffic_secret_0", value: secrets.serverApplicationTrafficSecret0))
	fields.push(bytesField("exporter_master_secret", value: secrets.exporterMasterSecret))
	return SpecAnswer.gives(SpecValue.record(fields))
end 'derivedKeySchedule'

function derivedTrafficKeys(given SpecValue) returns SpecAnswer throws SpecProblem
	let suite = try suite13(given)
	let trafficSecret = try given.bytesAt("traffic_secret")
	let keys = try Tls13KeySchedule.trafficKeys(suite, trafficSecret: trafficSecret) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(SpecValue.record([bytesField("key", value: keys.key), bytesField("iv", value: keys.iv)]))
end 'derivedTrafficKeys'

function derivedFinished13(given SpecValue) returns SpecAnswer throws SpecProblem
	let suite = try suite13(given)
	let baseKey = try given.bytesAt("base_key")
	let transcriptHash = try given.bytesAt("transcript_hash")
	let verifyData = try Tls13KeySchedule.finishedVerifyData(suite, baseKey: baseKey, transcriptHash: transcriptHash) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(SpecValue.bytes(verifyData))
end 'derivedFinished13'

function derivedNextSecret(given SpecValue) returns SpecAnswer throws SpecProblem
	let suite = try suite13(given)
	let secret = try given.bytesAt("secret")
	let next = try Tls13KeySchedule.nextApplicationTrafficSecret(suite, secret: secret) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(SpecValue.bytes(next))
end 'derivedNextSecret'

function derivedPrf(given SpecValue) returns SpecAnswer throws SpecProblem
	let hash = try derivedHash(given)
	let secret = try given.bytesAt("secret")
	let label = try given.textAt("label")
	let seed = try given.bytesAt("seed")
	let stated = try given.integerAt("length")
	let length = try stated as Tls12PrfLength otherwise throw SpecProblem.argument("length", problem: "is past what Tls12PrfLength holds")
	let output = try Tls12Prf.prf(hash, secret: secret, label: label, seed: seed, length: length) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(SpecValue.bytes(output))
end 'derivedPrf'

function derivedHash(given SpecValue) returns HashAlgorithm throws SpecProblem
	match try given.textAt("hash") 'hash'
		"sha256" then return HashAlgorithm.sha256
		"sha384" then return HashAlgorithm.sha384
		"sha512" then return HashAlgorithm.sha512
		default throws SpecProblem.argument("hash", problem: "names no case of HashAlgorithm")
	end 'hash'
end 'derivedHash'

function derivedMasterSecret(given SpecValue) returns SpecAnswer throws SpecProblem
	let suite = try suite12(given)
	let preMasterSecret = try given.bytesAt("pre_master_secret")
	let clientRandom = try given.bytesAt("client_random")
	let serverRandom = try given.bytesAt("server_random")
	let secret = try Tls12Prf.masterSecret(suite, preMasterSecret: preMasterSecret, clientRandom: clientRandom, serverRandom: serverRandom) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(SpecValue.bytes(secret))
end 'derivedMasterSecret'

function derivedExtendedMasterSecret(given SpecValue) returns SpecAnswer throws SpecProblem
	let suite = try suite12(given)
	let preMasterSecret = try given.bytesAt("pre_master_secret")
	let sessionHash = try given.bytesAt("session_hash")
	let secret = try Tls12Prf.extendedMasterSecret(suite, preMasterSecret: preMasterSecret, sessionHash: sessionHash) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(SpecValue.bytes(secret))
end 'derivedExtendedMasterSecret'

function derivedKeyBlock(given SpecValue) returns SpecAnswer throws SpecProblem
	let suite = try suite12(given)
	let masterSecret = try given.bytesAt("master_secret")
	let clientRandom = try given.bytesAt("client_random")
	let serverRandom = try given.bytesAt("server_random")
	let block = try Tls12Prf.keyBlock(suite, masterSecret: masterSecret, clientRandom: clientRandom, serverRandom: serverRandom) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	var fields = SpecFields.create(0)
	fields.push(bytesField("client_write_key", value: block.clientWriteKey))
	fields.push(bytesField("server_write_key", value: block.serverWriteKey))
	fields.push(bytesField("client_write_iv", value: block.clientWriteIv))
	fields.push(bytesField("server_write_iv", value: block.serverWriteIv))
	return SpecAnswer.gives(SpecValue.record(fields))
end 'derivedKeyBlock'

function derivedFinished12(given SpecValue) returns SpecAnswer throws SpecProblem
	let suite = try suite12(given)
	let masterSecret = try given.bytesAt("master_secret")
	let sender = try derivedSender(given)
	let handshakeHash = try given.bytesAt("handshake_hash")
	let verifyData = try Tls12Prf.finishedVerifyData(suite, masterSecret: masterSecret, sender: sender, handshakeHash: handshakeHash) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(SpecValue.bytes(verifyData))
end 'derivedFinished12'

function derivedSender(given SpecValue) returns Tls12Sender throws SpecProblem
	match try given.textAt("sender") 'sender'
		"client" then return Tls12Sender.client
		"server" then return Tls12Sender.server
		default throws SpecProblem.argument("sender", problem: "names no case of Tls12Sender")
	end 'sender'
end 'derivedSender'

function derivedHandshakeHash(given SpecValue) returns SpecAnswer throws SpecProblem
	let suite = try suite12(given)
	let messages = try byteListAt(given, name: "messages_hex")
	return SpecAnswer.gives(SpecValue.bytes(Tls12Prf.handshakeHash(suite, messages: messages)))
end 'derivedHandshakeHash'

// --- file: record.maxon
// What the name of a ChaCha20-Poly1305 suite of either version holds, and no other suite's.
let recordChaChaName = "CHACHA20_POLY1305"

function recordSeal13(given SpecValue) returns SpecAnswer throws SpecProblem
	let suite = try suite13(given)
	let direction = try RecordDirection.of(given)
	let contentType = try recordContentType(given)
	let plaintext = try recordPlaintext(given)
	let paddingLength = try given.integerAt("padding_length")
	let padding = try paddingLength as TlsPaddingLength otherwise throw SpecProblem.argument("padding_length", problem: "is past what TlsPaddingLength holds")
	var protection = try Tls13RecordProtection.create(suite, key: direction.key, iv: direction.iv, sequenceNumber: direction.sequenceNumber) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	let record = try protection.seal(contentType, plaintext: plaintext, paddingLength: padding) otherwise (refusal) 'unsealed'
		return SpecAnswer.refuses(refusal.name)
	end 'unsealed'
	return SpecAnswer.gives(SpecValue.bytes(record))
end 'recordSeal13'

function recordSeal12(given SpecValue) returns SpecAnswer throws SpecProblem
	let suite = try suite12(given)
	let direction = try RecordDirection.of(given)
	let contentType = try recordContentType(given)
	let plaintext = try recordPlaintext(given)
	var protection = try Tls12RecordProtection.create(suite, key: direction.key, iv: direction.iv, sequenceNumber: direction.sequenceNumber) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	let record = try protection.seal(contentType, plaintext: plaintext) otherwise (refusal) 'unsealed'
		return SpecAnswer.refuses(refusal.name)
	end 'unsealed'
	return SpecAnswer.gives(SpecValue.bytes(record))
end 'recordSeal12'

function recordOpen13(given SpecValue) returns SpecAnswer throws SpecProblem
	let suite = try suite13(given)
	let direction = try RecordDirection.of(given)
	let record = try recordToOpen13(given, direction: direction)
	var protection = try Tls13RecordProtection.create(suite, key: direction.key, iv: direction.iv, sequenceNumber: direction.sequenceNumber) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return recordOpened(protection, record: record)
end 'recordOpen13'

function recordOpen12(given SpecValue) returns SpecAnswer throws SpecProblem
	let suite = try suite12(given)
	let direction = try RecordDirection.of(given)
	let record = try recordToOpen12(given, direction: direction)
	var protection = try Tls12RecordProtection.create(suite, key: direction.key, iv: direction.iv, sequenceNumber: direction.sequenceNumber) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return recordOpened(protection, record: record)
end 'recordOpen12'

function recordOpened(mutates protection R, record ByteArray) uses R returns SpecAnswer where R implements TlsRecordOpener
	let opened = try protection.open(record) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	let contentType = SpecField.create("content_type", value: SpecValue.number("{opened.contentType.rawValue}"))
	let fields = SpecFields from [contentType, bytesField("plaintext", value: opened.plaintext())]
	return SpecAnswer.gives(SpecValue.record(fields))
end 'recordOpened'

// The key, IV and sequence number of one direction of a connection, as a vector states them.
type RecordDirection
	let key as ByteArray
	let iv as ByteArray
	let sequenceNumber as TlsSequenceNumber

	static function of(given SpecValue) returns Self throws SpecProblem
		let key = try given.bytesAt("key")
		let iv = try given.bytesAt("iv")
		var digits = ""
		match try given.at("sequence_number") 'kind'
			number(written) then digits = written.clone()
			default throws SpecProblem.argument("sequence_number", problem: "is no number")
		end 'kind'
		let sequenceNumber = try TlsSequenceNumber.fromString(digits) otherwise throw SpecProblem.argument("sequence_number", problem: "is no sequence number")
		return Self{key: key, iv: iv, sequenceNumber: sequenceNumber}
	end 'of'
end 'RecordDirection'

function recordContentType(given SpecValue) returns TlsContentType throws SpecProblem
	let code = try given.integerAt("content_type")
	return try TlsContentType.fromRawValue(code) otherwise throw SpecProblem.argument("content_type", problem: "names no case of TlsContentType")
end 'recordContentType'

function recordPlaintext(given SpecValue) returns ByteArray throws SpecProblem
	if given.has("plaintext_fill") then return try recordFill(try given.at("plaintext_fill"))
	return try given.bytesAt("plaintext")
end 'recordPlaintext'

// `count` copies of the byte, as a `{byte_hex, count}` object says.
function recordFill(fill SpecValue) returns ByteArray throws SpecProblem
	let byte = try fill.bytesAt("byte")
	let count = try fill.integerAt("count")
	var bytes = ByteArray.create(0)
	for _ in 0 upto count 'eachCopy'
		bytes.append(byte.clone())
	end 'eachCopy'
	return bytes
end 'recordFill'

function recordToOpen13(given SpecValue, direction RecordDirection) returns ByteArray throws SpecProblem
	if not given.has("record_sealed") then return try recordStated(given)
	let sealed = try given.at("record_sealed")
	let content = try recordSealedContent(sealed)
	let header = recordHeader(TlsContentType.applicationData.rawValue as Byte, bodyBytes: content.count() + tlsTagBytes)
	var record = header.clone()
	record.append(try recordAeadSeal(try given.textAt("cipher_suite"), key: direction.key, nonce: recordXorNonce(direction), plaintext: content, additionalData: header))
	return record
end 'recordToOpen13'

function recordToOpen12(given SpecValue, direction RecordDirection) returns ByteArray throws SpecProblem
	if not given.has("record_sealed") then return try recordStated(given)
	let sealed = try given.at("record_sealed")
	let content = try recordSealedContent(sealed)
	let code = try sealed.integerAt("content_type")
	let contentType = try code as Byte otherwise throw SpecProblem.argument("record_sealed", problem: "has a content_type that is no byte")
	var additionalData = recordSequenceBytes(direction.sequenceNumber)
	additionalData.append(recordHeader(contentType, bodyBytes: content.count()))
	var body = ByteArray.create(0)
	var nonce = direction.iv.clone()
	let suiteName = try given.textAt("cipher_suite")
	if suiteName.contains(recordChaChaName) 'chaCha'
		nonce = recordXorNonce(direction)
	end 'chaCha' else 'aesGcm'
		let explicit = recordSequenceBytes(direction.sequenceNumber)
		nonce.append(explicit.clone())
		body.append(explicit)
	end 'aesGcm'
	body.append(try recordAeadSeal(suiteName, key: direction.key, nonce: nonce, plaintext: content, additionalData: additionalData))
	var record = recordHeader(contentType, bodyBytes: body.count())
	record.append(body)
	return record
end 'recordToOpen12'

// The record that a vector states: whole, or a header followed by filled bytes.
function recordStated(given SpecValue) returns ByteArray throws SpecProblem
	if not given.has("record_raw") then return try given.bytesAt("record")
	let raw = try given.at("record_raw")
	var record = try raw.bytesAt("header")
	record.append(try recordFill(try raw.at("body_fill")))
	return record
end 'recordStated'

// `head_hex || fill || tail_hex`, each end empty where the object omits it.
function recordSealedContent(sealed SpecValue) returns ByteArray throws SpecProblem
	var content = try recordEnd(sealed, name: "head")
	content.append(try recordFill(try sealed.at("fill")))
	content.append(try recordEnd(sealed, name: "tail"))
	return content
end 'recordSealedContent'

function recordEnd(sealed SpecValue, name String) returns ByteArray throws SpecProblem
	if not sealed.has(name) then return ByteArray.create(0)
	return try sealed.bytesAt(name)
end 'recordEnd'

// A record's header, or the end of TLS 1.2's additional data: the type, the version 3.3 and the length.
function recordHeader(contentType Byte, bodyBytes Count) returns ByteArray
	var header = ByteArray.create(0)
	header.push(contentType)
	header.appendWord16((tlsRecordVersion as Word16).byteSwapped())
	header.appendWord16((try bodyBytes as Word16 otherwise panic("recordHeader: a record's length fits two bytes")).byteSwapped())
	return header
end 'recordHeader'

function recordSequenceBytes(sequenceNumber TlsSequenceNumber) returns ByteArray
	var bytes = ByteArray.create(0)
	bytes.appendWord64((sequenceNumber as Word64).byteSwapped())
	return bytes
end 'recordSequenceBytes'

// The IV with the sequence number, in the last 8 of its 12 bytes, exclusive-ored in.
function recordXorNonce(direction RecordDirection) returns ByteArray
	var mask = ByteArray.create(tlsFullIvBytes - tlsSequenceBytes)
	mask.append(recordSequenceBytes(direction.sequenceNumber))
	var nonce = ByteArray.create(0)
	for (place, byte) in direction.iv.enumerated() 'eachByte'
		nonce.push(byte xor (try mask.get(place) otherwise panic("recordXorNonce: an IV of 12 bytes")))
	end 'eachByte'
	return nonce
end 'recordXorNonce'

// The AEAD that the suite's name says, over a plaintext of any length.
function recordAeadSeal(suiteName String, key ByteArray, nonce ByteArray, plaintext ByteArray, additionalData ByteArray) returns ByteArray throws SpecProblem
	if suiteName.contains(recordChaChaName) 'chaCha'
		let chaCha = try ChaCha20Poly1305.create(key) otherwise throw recordUnsealable()
		return try chaCha.seal(nonce, plaintext: plaintext, additionalData: additionalData) otherwise throw recordUnsealable()
	end 'chaCha'
	let aesGcm = try AesGcm.create(key) otherwise throw recordUnsealable()
	return try aesGcm.seal(nonce, plaintext: plaintext, additionalData: additionalData) otherwise throw recordUnsealable()
end 'recordAeadSeal'

function recordUnsealable() returns SpecProblem
	return SpecProblem.argument("record_sealed", problem: "cannot be sealed with the vector's key and IV")
end 'recordUnsealable'

// --- file: codec.maxon
function codecDecoded(given SpecValue) returns SpecAnswer throws SpecProblem
	let protocol = try codecProtocol(given)
	let message = try given.bytesAt("message")
	let decoded = try TlsHandshakeCodec.decode(message, protocol: protocol) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(codecMessageRecord(decoded))
end 'codecDecoded'

function codecProtocol(given SpecValue) returns TlsProtocol throws SpecProblem
	match try given.textAt("protocol") 'protocol'
		"tls13" then return TlsProtocol.tls13
		"tls12" then return TlsProtocol.tls12
		default throws SpecProblem.argument("protocol", problem: "names no case of TlsProtocol")
	end 'protocol'
end 'codecProtocol'

// The encoding in the shape that the vector states it: alone, or under `result`.
function codecEncoded(vector SpecVector) returns SpecAnswer throws SpecProblem
	let message = try codecMessage(try vector.given.at("message"))
	let encoded = try TlsHandshakeCodec.encode(message) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	if vector.expected.has("result_hex") then return SpecAnswer.gives(SpecValue.bytes(encoded))
	return SpecAnswer.gives(SpecValue.record([bytesField("result", value: encoded)]))
end 'codecEncoded'

extension int
	static function codecCodeAt(record SpecValue, name String) returns Self throws SpecProblem
		return try Self.wireCode(try record.integerAt(name), name: name)
	end 'codecCodeAt'

	static function codecList(codes Array with Self) returns SpecValue
		var items = SpecValues.create(0)
		for code in codes 'eachCode'
			items.push(SpecValue.number("{code}"))
		end 'eachCode'
		return SpecValue.list(items)
	end 'codecList'
end 'int'

function codecNumberField(name String, value TlsWireValue) returns SpecField
	return SpecField.create(name.clone(), value: SpecValue.number("{value}"))
end 'codecNumberField'

// The spec's HandshakeMessage object of a decoded message.
function codecMessageRecord(message TlsHandshakeMessage) returns SpecValue
	var fields = SpecFields.create(0)
	let kind = message.handshakeType()
	fields.push(codecNumberField("msg_type", value: try kind.rawValue as TlsWireValue otherwise panic("a handshake type is a byte")))
	match message 'form'
		helloRequest or
		serverHelloDone then return SpecValue.record(fields)
		clientHello(hello) then codecClientHelloFields(fields, hello: hello)
		serverHello(hello) then codecServerHelloFields(fields, hello: hello)
		helloRetryRequest(hello) then codecServerHelloFields(fields, hello: hello)
		newSessionTicket(ticket) then codecTicketFields(fields, ticket: ticket)
		encryptedExtensions(extensions) then fields.push(SpecField.create("extensions", value: codecExtensionList(extensions)))
		tls13Certificate(requestContext, entries) then codecTls13CertificateFields(fields, requestContext: requestContext, entries: entries)
		tls12Certificate(certificates) then fields.push(SpecField.create("certificate_list", value: codecCertificateList(certificates)))
		tls13CertificateRequest(requestContext, extensions) then codecTls13RequestFields(fields, requestContext: requestContext, extensions: extensions)
		tls12CertificateRequest(request) then codecTls12RequestFields(fields, request: request)
		certificateVerify(scheme, signature) then codecSignatureFields(fields, scheme: scheme, signature: signature)
		finished(verifyData) then fields.push(bytesField("verify_data", value: verifyData))
		keyUpdate(request) then fields.push(codecNumberField("request_update", value: try request.rawValue as TlsWireValue otherwise panic("a request_update is a byte")))
		serverKeyExchange(exchange) then codecServerKeyExchangeFields(fields, exchange: exchange)
		clientKeyExchange(publicKey) then fields.push(bytesField("public", value: publicKey))
	end 'form'
	return SpecValue.record(fields)
end 'codecMessageRecord'

function codecClientHelloFields(mutates fields SpecFields, hello TlsClientHello)
	fields.push(codecNumberField("legacy_version", value: hello.legacyVersion))
	fields.push(bytesField("random", value: hello.random()))
	fields.push(bytesField("legacy_session_id", value: hello.legacySessionId()))
	fields.push(SpecField.create("cipher_suites", value: TlsCipherSuiteCode.codecList(hello.cipherSuites())))
	fields.push(bytesField("legacy_compression_methods", value: hello.compressionMethods))
	fields.push(SpecField.create("extensions", value: codecExtensionBlock(hello.extensions())))
end 'codecClientHelloFields'

function codecServerHelloFields(mutates fields SpecFields, hello TlsServerHello)
	fields.push(codecNumberField("legacy_version", value: hello.legacyVersion))
	fields.push(bytesField("random", value: hello.random()))
	fields.push(bytesField("legacy_session_id_echo", value: hello.legacySessionIdEcho()))
	fields.push(codecNumberField("cipher_suite", value: hello.cipherSuite))
	fields.push(codecNumberField("legacy_compression_method", value: hello.compressionMethod))
	fields.push(SpecField.create("extensions", value: codecExtensionBlock(hello.extensions())))
end 'codecServerHelloFields'

function codecTicketFields(mutates fields SpecFields, ticket TlsNewSessionTicket)
	fields.push(codecNumberField("ticket_lifetime", value: ticket.lifetime))
	fields.push(codecNumberField("ticket_age_add", value: ticket.ageAdd))
	fields.push(bytesField("ticket_nonce", value: ticket.nonce))
	fields.push(bytesField("ticket", value: ticket.ticket))
	fields.push(SpecField.create("extensions", value: codecExtensionList(ticket.extensions)))
end 'codecTicketFields'

function codecTls13CertificateFields(mutates fields SpecFields, requestContext ByteArray, entries TlsCertificateEntryArray)
	var list = SpecValues.create(0)
	for entry in entries 'eachEntry'
		var held = SpecFields.create(0)
		held.push(bytesField("cert_data", value: entry.certificate()))
		held.push(SpecField.create("extensions", value: codecExtensionList(entry.extensions)))
		list.push(SpecValue.record(held))
	end 'eachEntry'
	fields.push(bytesField("certificate_request_context", value: requestContext))
	fields.push(SpecField.create("certificate_list", value: SpecValue.list(list)))
end 'codecTls13CertificateFields'

function codecCertificateList(certificates ByteArrays) returns SpecValue
	var list = SpecValues.create(0)
	for certificate in certificates 'eachCertificate'
		list.push(SpecValue.record([bytesField("cert_data", value: certificate)]))
	end 'eachCertificate'
	return SpecValue.list(list)
end 'codecCertificateList'

function codecTls13RequestFields(mutates fields SpecFields, requestContext ByteArray, extensions TlsExtensionArray)
	fields.push(bytesField("certificate_request_context", value: requestContext))
	fields.push(SpecField.create("extensions", value: codecExtensionList(extensions)))
end 'codecTls13RequestFields'

function codecTls12RequestFields(mutates fields SpecFields, request Tls12CertificateRequest)
	fields.push(bytesField("certificate_types", value: request.certificateTypes))
	fields.push(SpecField.create("supported_signature_algorithms", value: TlsSignatureSchemeCode.codecList(request.signatureSchemes())))
	fields.push(SpecField.create("certificate_authorities", value: byteListValue(request.authorities as ByteArrays)))
end 'codecTls12RequestFields'

function codecSignatureFields(mutates fields SpecFields, scheme TlsSignatureSchemeCode, signature ByteArray)
	fields.push(codecNumberField("algorithm", value: scheme))
	fields.push(bytesField("signature", value: signature))
end 'codecSignatureFields'

// The library reads no curve type but the named one, and keeps none.
function codecServerKeyExchangeFields(mutates fields SpecFields, exchange Tls12ServerKeyExchange)
	fields.push(codecNumberField("curve_type", value: tlsNamedCurveType))
	fields.push(codecNumberField("named_group", value: exchange.namedGroup))
	fields.push(bytesField("public", value: exchange.publicKey()))
	codecSignatureFields(fields, scheme: exchange.signatureScheme, signature: exchange.signature)
end 'codecServerKeyExchangeFields'

function codecExtensionBlock(block TlsExtensionBlock) returns SpecValue
	return match block 'block'
		absent gives SpecValue.absent
		listed(extensions) gives codecExtensionList(extensions)
	end 'block'
end 'codecExtensionBlock'

function codecExtensionList(extensions TlsExtensionArray) returns SpecValue
	var list = SpecValues.create(0)
	for item in extensions 'eachExtension'
		list.push(codecExtensionRecord(item))
	end 'eachExtension'
	return SpecValue.list(list)
end 'codecExtensionList'

function codecExtensionRecord(item TlsExtension) returns SpecValue
	var fields = SpecFields.create(0)
	fields.push(codecNumberField("type", value: item.extensionType()))
	match item 'form'
		serverName(hostName) then fields.push(SpecField.create("host_name", value: SpecValue.text(hostName.clone())))
		serverNameAcknowledgement or
		extendedMasterSecret then return SpecValue.record(fields)
		supportedGroups(groups) then fields.push(SpecField.create("named_group_list", value: TlsGroupCode.codecList(groups)))
		ecPointFormats(formats) then fields.push(bytesField("ec_point_format_list", value: formats))
		signatureAlgorithms(schemes) then fields.push(SpecField.create("supported_signature_algorithms", value: TlsSignatureSchemeCode.codecList(schemes)))
		applicationProtocols(protocols) then fields.push(SpecField.create("protocol_name_list", value: byteListValue(protocols as ByteArrays)))
		supportedVersions(versions) then fields.push(SpecField.create("versions", value: TlsVersionCode.codecList(versions)))
		selectedVersion(version) then fields.push(codecNumberField("selected_version", value: version))
		cookie(cookie) then fields.push(bytesField("cookie", value: cookie))
		clientKeyShares(shares) then fields.push(SpecField.create("client_shares", value: codecShareList(shares)))
		serverKeyShare(share) then fields.push(SpecField.create("server_share", value: codecShareRecord(share)))
		selectedGroup(group) then fields.push(codecNumberField("selected_group", value: group))
		renegotiationInfo(connection) then fields.push(bytesField("renegotiated_connection", value: connection))
		opaque(_, data) then fields.push(bytesField("extension_data", value: data))
	end 'form'
	return SpecValue.record(fields)
end 'codecExtensionRecord'

function codecShareList(shares TlsKeyShareArray) returns SpecValue
	var list = SpecValues.create(0)
	for share in shares 'eachShare'
		list.push(codecShareRecord(share))
	end 'eachShare'
	return SpecValue.list(list)
end 'codecShareList'

function codecShareRecord(share TlsKeyShare) returns SpecValue
	var fields = SpecFields.create(0)
	fields.push(codecNumberField("group", value: share.group))
	fields.push(bytesField("key_exchange", value: share.keyExchange()))
	return SpecValue.record(fields)
end 'codecShareRecord'

// The message of a HandshakeMessage object, in the form that the spec's encode_handshake chooses by its fields.
function codecMessage(message SpecValue) returns TlsHandshakeMessage throws SpecProblem
	let code = try message.integerAt("msg_type")
	let kind = try TlsHandshakeType.fromRawValue(code) otherwise throw SpecProblem.argument("msg_type", problem: "names no case of TlsHandshakeType")
	return match kind 'kind'
		helloRequest gives TlsHandshakeMessage.helloRequest
		clientHello gives try codecClientHello(message)
		serverHello gives try codecServerHello(message)
		newSessionTicket gives try codecTicket(message)
		encryptedExtensions gives TlsHandshakeMessage.encryptedExtensions(try codecExtensionsOf(message))
		certificate gives try codecCertificate(message)
		serverKeyExchange gives try codecServerKeyExchange(message)
		certificateRequest gives try codecCertificateRequest(message)
		serverHelloDone gives TlsHandshakeMessage.serverHelloDone
		certificateVerify gives try codecCertificateVerify(message)
		clientKeyExchange gives TlsHandshakeMessage.clientKeyExchange(try message.bytesAt("public"))
		finished gives TlsHandshakeMessage.finished(try message.bytesAt("verify_data"))
		keyUpdate gives try codecKeyUpdate(message)
	end 'kind'
end 'codecMessage'

function codecClientHello(message SpecValue) returns TlsHandshakeMessage throws SpecProblem
	let legacyVersion = try TlsVersionCode.codecCodeAt(message, name: "legacy_version")
	let random = try message.bytesAt("random")
	let sessionId = try message.bytesAt("legacy_session_id")
	let suites = try TlsCipherSuiteCode.wireCodesAt(message, name: "cipher_suites")
	let compressionMethods = try message.bytesAt("legacy_compression_methods")
	let extensions = try codecBlockOf(message)
	return TlsHandshakeMessage.clientHello(TlsClientHello.create(legacyVersion, random: random, legacySessionId: sessionId, cipherSuites: suites, compressionMethods: compressionMethods, extensions: extensions))
end 'codecClientHello'

// A HelloRetryRequest is the ServerHello of one random.
function codecServerHello(message SpecValue) returns TlsHandshakeMessage throws SpecProblem
	let legacyVersion = try TlsVersionCode.codecCodeAt(message, name: "legacy_version")
	let random = try message.bytesAt("random")
	let sessionIdEcho = try message.bytesAt("legacy_session_id_echo")
	let cipherSuite = try TlsCipherSuiteCode.codecCodeAt(message, name: "cipher_suite")
	let compressionMethod = try TlsCompressionMethod.codecCodeAt(message, name: "legacy_compression_method")
	let extensions = try codecBlockOf(message)
	let hello = TlsServerHello.create(legacyVersion, random: random, legacySessionIdEcho: sessionIdEcho, cipherSuite: cipherSuite, compressionMethod: compressionMethod, extensions: extensions)
	return TlsHandshakeMessage.helloRetryRequest(hello) if random == tlsHelloRetryRequestRandom else TlsHandshakeMessage.serverHello(hello)
end 'codecServerHello'

function codecTicket(message SpecValue) returns TlsHandshakeMessage throws SpecProblem
	let lifetime = try TlsTicketLifetime.codecCodeAt(message, name: "ticket_lifetime")
	let ageAdd = try TlsTicketAgeAdd.codecCodeAt(message, name: "ticket_age_add")
	let nonce = try message.bytesAt("ticket_nonce")
	let ticket = try message.bytesAt("ticket")
	let extensions = try codecExtensionsOf(message)
	return TlsHandshakeMessage.newSessionTicket(TlsNewSessionTicket.create(lifetime, ageAdd: ageAdd, nonce: nonce, ticket: ticket, extensions: extensions))
end 'codecTicket'

// The TLS 1.3 form where the object has a request context.
function codecCertificate(message SpecValue) returns TlsHandshakeMessage throws SpecProblem
	let list = try message.itemsAt("certificate_list")
	if not message.has("certificate_request_context") 'tls12'
		var certificates = ByteArrays.create(0)
		for entry in list 'eachCertificate'
			certificates.push(try entry.bytesAt("cert_data"))
		end 'eachCertificate'
		return TlsHandshakeMessage.tls12Certificate(certificates)
	end 'tls12'
	let requestContext = try message.bytesAt("certificate_request_context")
	var entries = TlsCertificateEntryArray.create(0)
	for entry in list 'eachEntry'
		let certificate = try entry.bytesAt("cert_data")
		entries.push(TlsCertificateEntry.create(certificate, extensions: try codecEntryExtensions(entry)))
	end 'eachEntry'
	return TlsHandshakeMessage.tls13Certificate(requestContext, entries: entries)
end 'codecCertificate'

// An entry whose `extensions` is absent or null has an empty block.
function codecEntryExtensions(entry SpecValue) returns TlsExtensionArray throws SpecProblem
	if not entry.has("extensions") then return TlsExtensionArray.create(0)
	return match try codecBlockOf(entry) 'block'
		absent gives TlsExtensionArray.create(0)
		listed(extensions) gives extensions.clone()
	end 'block'
end 'codecEntryExtensions'

function codecCertificateRequest(message SpecValue) returns TlsHandshakeMessage throws SpecProblem
	if message.has("certificate_request_context") 'tls13'
		let requestContext = try message.bytesAt("certificate_request_context")
		return TlsHandshakeMessage.tls13CertificateRequest(requestContext, extensions: try codecExtensionsOf(message))
	end 'tls13'
	let certificateTypes = try message.bytesAt("certificate_types")
	let schemes = try TlsSignatureSchemeCode.wireCodesAt(message, name: "supported_signature_algorithms")
	let authorities = try byteListAt(message, name: "certificate_authorities_hex")
	return TlsHandshakeMessage.tls12CertificateRequest(Tls12CertificateRequest.create(certificateTypes, signatureSchemes: schemes, authorities: authorities as TlsAuthorityNameArray))
end 'codecCertificateRequest'

function codecCertificateVerify(message SpecValue) returns TlsHandshakeMessage throws SpecProblem
	let scheme = try TlsSignatureSchemeCode.codecCodeAt(message, name: "algorithm")
	return TlsHandshakeMessage.certificateVerify(scheme, signature: try message.bytesAt("signature"))
end 'codecCertificateVerify'

function codecServerKeyExchange(message SpecValue) returns TlsHandshakeMessage throws SpecProblem
	if (try message.integerAt("curve_type")) != tlsNamedCurveType then throw SpecProblem.argument("curve_type", problem: "is not the named curve, which alone the library writes")
	let namedGroup = try TlsGroupCode.codecCodeAt(message, name: "named_group")
	let publicKey = try message.bytesAt("public")
	let scheme = try TlsSignatureSchemeCode.codecCodeAt(message, name: "algorithm")
	let signature = try message.bytesAt("signature")
	return TlsHandshakeMessage.serverKeyExchange(Tls12ServerKeyExchange.create(namedGroup, publicKey: publicKey, signatureScheme: scheme, signature: signature))
end 'codecServerKeyExchange'

function codecKeyUpdate(message SpecValue) returns TlsHandshakeMessage throws SpecProblem
	let value = try message.integerAt("request_update")
	let request = try TlsKeyUpdateRequest.fromRawValue(value) otherwise throw SpecProblem.argument("request_update", problem: "names no case of TlsKeyUpdateRequest")
	return TlsHandshakeMessage.keyUpdate(request)
end 'codecKeyUpdate'

function codecBlockOf(message SpecValue) returns TlsExtensionBlock throws SpecProblem
	match try message.at("extensions") 'extensions'
		absent then return TlsExtensionBlock.absent
		list then return TlsExtensionBlock.listed(try codecExtensionsOf(message))
		default throws SpecProblem.argument("extensions", problem: "is neither a list nor null")
	end 'extensions'
end 'codecBlockOf'

function codecExtensionsOf(message SpecValue) returns TlsExtensionArray throws SpecProblem
	var extensions = TlsExtensionArray.create(0)
	for item in try message.itemsAt("extensions") 'eachExtension'
		extensions.push(try codecExtension(item))
	end 'eachExtension'
	return extensions
end 'codecExtensionsOf'

// The library writes the type of the form, so an object whose `type` is another's cannot be said.
function codecExtension(item SpecValue) returns TlsExtension throws SpecProblem
	let extensionType = try TlsExtensionType.codecCodeAt(item, name: "type")
	let written = try codecExtensionForm(item, extensionType: extensionType)
	if written.extensionType() != extensionType then throw SpecProblem.argument("type", problem: "is not the type of the form that the extension's fields choose")
	return written
end 'codecExtension'

// The first of these fields that the object has chooses the form, and an object with none has empty data.
function codecExtensionForm(item SpecValue, extensionType TlsExtensionType) returns TlsExtension throws SpecProblem
	if item.has("extension_data") then return TlsExtension.opaque(extensionType, data: try item.bytesAt("extension_data"))
	if item.has("host_name") then return TlsExtension.serverName(try item.textAt("host_name"))
	if item.has("named_group_list") then return TlsExtension.supportedGroups(try TlsGroupCode.wireCodesAt(item, name: "named_group_list"))
	if item.has("ec_point_format_list") then return TlsExtension.ecPointFormats(try item.bytesAt("ec_point_format_list"))
	if item.has("supported_signature_algorithms") then return TlsExtension.signatureAlgorithms(try TlsSignatureSchemeCode.wireCodesAt(item, name: "supported_signature_algorithms"))
	if item.has("protocol_name_list") 'protocols'
		let protocols = try byteListAt(item, name: "protocol_name_list_hex")
		return TlsExtension.applicationProtocols(protocols as TlsProtocolNameArray)
	end 'protocols'
	if item.has("versions") then return TlsExtension.supportedVersions(try TlsVersionCode.wireCodesAt(item, name: "versions"))
	if item.has("selected_version") then return TlsExtension.selectedVersion(try TlsVersionCode.codecCodeAt(item, name: "selected_version"))
	if item.has("cookie") then return TlsExtension.cookie(try item.bytesAt("cookie"))
	if item.has("client_shares") then return TlsExtension.clientKeyShares(try codecSharesOf(item))
	if item.has("server_share") then return TlsExtension.serverKeyShare(try codecShare(try item.at("server_share")))
	if item.has("selected_group") then return TlsExtension.selectedGroup(try TlsGroupCode.codecCodeAt(item, name: "selected_group"))
	if item.has("renegotiated_connection") then return TlsExtension.renegotiationInfo(try item.bytesAt("renegotiated_connection"))
	if extensionType == TlsExtensionKind.serverName then return TlsExtension.serverNameAcknowledgement
	if extensionType == TlsExtensionKind.extendedMasterSecret then return TlsExtension.extendedMasterSecret
	return TlsExtension.opaque(extensionType, data: ByteArray.create(0))
end 'codecExtensionForm'

function codecSharesOf(item SpecValue) returns TlsKeyShareArray throws SpecProblem
	var shares = TlsKeyShareArray.create(0)
	for share in try item.itemsAt("client_shares") 'eachShare'
		shares.push(try codecShare(share))
	end 'eachShare'
	return shares
end 'codecSharesOf'

function codecShare(share SpecValue) returns TlsKeyShare throws SpecProblem
	let group = try TlsGroupCode.codecCodeAt(share, name: "group")
	return TlsKeyShare.create(group, keyExchange: try share.bytesAt("key_exchange"))
end 'codecShare'

// --- file: handshake.maxon
// What the client's and the server's handshakes read of a vector's configuration, how one is run over the vector's
// records, and its Trace.

function shakeProtocols(config SpecValue, name String) returns TlsProtocolArray throws SpecProblem
	var protocols = TlsProtocolArray.create(0)
	for version in try TlsVersionCode.wireCodesAt(config, name: name) 'eachVersion'
		if version == tlsTls13VersionCode 'tls13'
			protocols.push(TlsProtocol.tls13)
		end 'tls13' else if version == tlsLegacyVersion 'tls12'
			protocols.push(TlsProtocol.tls12)
		end 'tls12' else 'unnamed'
			throw SpecProblem.argument(name.clone(), problem: "holds a version that TlsProtocol does not name")
		end 'unnamed'
	end 'eachVersion'
	return protocols
end 'shakeProtocols'

// The items of a list of bytes that a configuration may omit, none where it does.
function shakeOptionalList(config SpecValue, name String) returns ByteArrays throws SpecProblem
	if not config.has(name) then return ByteArrays.create(0)
	return try byteListAt(config, name: name)
end 'shakeOptionalList'

function shakeProtocolNames(config SpecValue) returns TlsProtocolNameArray throws SpecProblem
	var names = TlsProtocolNameArray.create(0)
	for name in try shakeOptionalList(config, name: "alpn_protocols_hex") 'eachName'
		names.push(name.clone())
	end 'eachName'
	return names
end 'shakeProtocolNames'

// The ephemeral keys of `key_share_private_hex`, a map from a group's code to its private key.
function shakeKeySecrets(config SpecValue) returns TlsKeySecretArray throws SpecProblem
	var secrets = TlsKeySecretArray.create(0)
	match try config.at("key_share_private_hex") 'map'
		record(fields) then try shakeAddKeySecrets(secrets, fields: fields)
		default throws SpecProblem.argument("key_share_private_hex", problem: "is no map")
	end 'map'
	return secrets
end 'shakeKeySecrets'

function shakeAddKeySecrets(mutates secrets TlsKeySecretArray, fields SpecFields) throws SpecProblem
	for field in fields 'eachGroup'
		let group = try TlsGroupCode.fromString(field.name) otherwise throw SpecProblem.argument("key_share_private_hex", problem: "has a key that is no group's code")
		var privateKey = ByteArray.create(0)
		match field.value 'kind'
			text(digits) then privateKey = try Hex.decode(digits) otherwise throw SpecProblem.argument("key_share_private_hex", problem: "holds a value that is no hexadecimal text")
			default throws SpecProblem.argument("key_share_private_hex", problem: "holds a value that is no text")
		end 'kind'
		secrets.push(try TlsKeySecret.create(group, privateKey: privateKey) otherwise throw SpecProblem.argument("key_share_private_hex", problem: "holds a key that TlsKeySecret refuses"))
	end 'eachGroup'
end 'shakeAddKeySecrets'

function shakePrivateKey(config SpecValue) returns TlsPrivateKey throws SpecProblem
	let key = try config.at("private_key")
	match try key.textAt("algorithm") 'algorithm'
		"ec-p256" then return TlsPrivateKey.ecP256(try key.bytesAt("scalar"))
		"ec-p384" then return TlsPrivateKey.ecP384(try key.bytesAt("scalar"))
		"ed25519" then return TlsPrivateKey.ed25519(try key.bytesAt("seed"))
		"rsa" then return try shakeRsaKey(try key.bytesAt("pkcs8_der"))
		default throws SpecProblem.argument("private_key", problem: "names no case of TlsPrivateKey")
	end 'algorithm'
end 'shakePrivateKey'

function shakeRsaKey(pkcs8 ByteArray) returns TlsPrivateKey throws SpecProblem
	return try tlsRsaKey(pkcs8) otherwise throw SpecProblem.argument("private_key", problem: "holds an RSA key that the library refuses")
end 'shakeRsaKey'

// Verification of the other side's chain against the roots of the field, at `now_unix`.
function shakeX509Peer(config SpecValue, roots String, purpose X509Purpose) returns TlsX509Peer throws SpecProblem
	let anchors = try shakeOptionalList(config, name: roots)
	let now = try config.integerAt("now_unix")
	return TlsX509Peer.create(anchors, now: now as UnixSeconds, purpose: purpose)
end 'shakeX509Peer'

// Runs a handshake over the vector's records as the configuration says, which writes its data once connected and then
// close_notify.
function shakeReplay(mutates endpoint Endpoint, config SpecValue, given SpecValue) uses Endpoint returns SpecAnswer throws SpecProblem where Endpoint implements TlsEndpoint
	let inbound = try byteListAt(given, name: "inbound_records_hex")
	let writes = try byteListAt(config, name: "send_application_data_hex")
	let closeNotify = try config.flagAt("send_close_notify")
	var reporting = false
	if config.has("report_failure_records") then reporting = try config.flagAt("report_failure_records")
	if reporting then return shakeReporting(endpoint, inbound: inbound, writes: writes, closeNotify: closeNotify)
	let trace = try TlsReplay.run(endpoint, inbound: inbound, writes: writes, closeNotify: closeNotify) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(shakeTrace(trace))
end 'shakeReplay'

// A failing run that answers with the records it sent, the alert last, which `TlsReplay.run` does not give.
function shakeReporting(mutates endpoint Endpoint, inbound ByteArrays, writes ByteArrays, closeNotify bool) uses Endpoint returns SpecAnswer where Endpoint implements TlsEndpoint
	var outbound = ByteArrays.create(0)
	try TlsReplay.runInto(endpoint, inbound: inbound, writes: writes, closeNotify: closeNotify, outbound: outbound) otherwise (refusal) 'refused'
		outbound.append(endpoint.session().takeRecords())
		let sent = SpecField.create("outbound_records", value: byteListValue(outbound))
		return SpecAnswer.refusesBeside(refusal.name, fields: SpecFields from [sent])
	end 'refused'
	return SpecAnswer.gives(shakeTrace(TlsReplayTrace.of(endpoint.session(), outbound: outbound)))
end 'shakeReporting'

// The spec's Trace.
function shakeTrace(trace TlsReplayTrace) returns SpecValue
	let (version, suite, group) = shakeNegotiated(trace.negotiation)
	let alpn = match trace.alpn 'alpn'
		negotiated(protocol) gives SpecValue.bytes(protocol.clone())
		absent gives SpecValue.absent
	end 'alpn'
	var fields = SpecFields.create(0)
	fields.push(SpecField.create("state", value: SpecValue.text("connected" if trace.connected else "handshaking")))
	fields.push(SpecField.create("version", value: version))
	fields.push(SpecField.create("cipher_suite", value: suite))
	fields.push(SpecField.create("group", value: group))
	fields.push(SpecField.create("alpn_protocol", value: alpn))
	fields.push(SpecField.create("outbound_records", value: byteListValue(trace.outbound)))
	fields.push(bytesField("received_application_data", value: trace.received))
	fields.push(SpecField.create("peer_closed", value: SpecValue.flag(trace.peerClosed)))
	fields.push(SpecField.create("peer_authenticated", value: SpecValue.flag(trace.peerAuthenticated)))
	return SpecValue.record(fields)
end 'shakeTrace'

// The version, cipher suite and group of a Trace, each null until the handshake has settled it.
function shakeNegotiated(negotiation TlsNegotiation) returns (SpecValue, SpecValue, SpecValue)
	return match negotiation 'negotiation'
		pending gives (SpecValue.absent, SpecValue.absent, SpecValue.absent)
		accepted(suite) gives (SpecValue.number("{tlsTls13VersionCode}"), SpecValue.number("{suite.rawValue}"), SpecValue.absent)
		keyed(suite, group) gives (SpecValue.number("{tlsTls13VersionCode}"), SpecValue.number("{suite.rawValue}"), SpecValue.number("{group}"))
		accepted12(suite) gives (SpecValue.number("{tlsLegacyVersion}"), SpecValue.number("{suite.rawValue}"), SpecValue.absent)
		keyed12(suite, group) gives (SpecValue.number("{tlsLegacyVersion}"), SpecValue.number("{suite.rawValue}"), SpecValue.number("{group}"))
	end 'negotiation'
end 'shakeNegotiated'

// --- file: client.maxon
// What a ClientConfig omits is the spec's default of a production client.
let clientDefaultProtocols = TlsProtocolArray from [TlsProtocol.tls13, TlsProtocol.tls12]

let clientDefaultCipherSuites = TlsCipherSuiteCodeArray from [0x1303, 0x1301, 0x1302, 0xCCA9, 0xCCA8, 0xC02B, 0xC02F, 0xC02C, 0xC030]

let clientDefaultGroups = TlsGroupCodeArray from [0x001D, 0x0017]

let clientDefaultKeyShareGroups = TlsGroupCodeArray from [0x001D]

let clientDefaultSignatureAlgorithms = TlsSignatureSchemeCodeArray from [0x0403, 0x0804, 0x0807, 0x0503, 0x0805, 0x0806, 0x0401, 0x0501, 0x0601]

// The spec's default random, session id and salt are fresh ones. A vector that omits them sends the ClientHello that it
// states, so what stands for them reaches nothing; the built ClientHello that is discarded needs a random of this size.
let clientUnsentRandomBytes = 32

function clientHandshake(given SpecValue) returns SpecAnswer throws SpecProblem
	let config = try given.at("config")
	let settings = try clientConfig(config)
	let entropy = try clientEntropy(config)
	let peer = try clientPeer(config)
	let hellos = try clientHelloSource(config)
	var client = try TlsClientHandshake.create(settings, entropy: entropy, peer: peer, helloSource: hellos) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return try shakeReplay(client, config: config, given: given)
end 'clientHandshake'

function clientConfig(config SpecValue) returns TlsClientConfig throws SpecProblem
	var protocols = clientDefaultProtocols.clone()
	if config.has("versions") then protocols = try shakeProtocols(config, name: "versions")
	var suites = clientDefaultCipherSuites.clone()
	if config.has("cipher_suites") then suites = try TlsCipherSuiteCode.wireCodesAt(config, name: "cipher_suites")
	var groups = clientDefaultGroups.clone()
	if config.has("groups") then groups = try TlsGroupCode.wireCodesAt(config, name: "groups")
	var shareGroups = clientDefaultKeyShareGroups.clone()
	if config.has("key_share_groups") then shareGroups = try TlsGroupCode.wireCodesAt(config, name: "key_share_groups")
	var schemes = clientDefaultSignatureAlgorithms.clone()
	if config.has("signature_algorithms") then schemes = try TlsSignatureSchemeCode.wireCodesAt(config, name: "signature_algorithms")
	return TlsClientConfig.create(try clientPeerName(config), protocols: protocols, cipherSuites: suites, groups: groups, keyShareGroups: shareGroups, signatureAlgorithms: schemes, applicationProtocols: try shakeProtocolNames(config), identity: try clientIdentity(config))
end 'clientConfig'

function clientPeerName(config SpecValue) returns X509VerifyHost throws SpecProblem
	if not config.has("server_name") then return X509VerifyHost.none
	match try config.at("server_name") 'host'
		text(name) then return X509VerifyHost.named(name.clone())
		absent then return X509VerifyHost.none
		default throws SpecProblem.argument("server_name", problem: "is neither text nor null")
	end 'host'
end 'clientPeerName'

function clientIdentity(config SpecValue) returns TlsClientIdentity throws SpecProblem
	let chain = try shakeOptionalList(config, name: "certificate_chain_der_hex")
	if chain.isEmpty() then return TlsClientIdentity.anonymous
	return TlsClientIdentity.certified(chain, key: try shakePrivateKey(config))
end 'clientIdentity'

function clientEntropy(config SpecValue) returns TlsClientEntropy throws SpecProblem
	var unsentRandom = ByteArray.create(0)
	unsentRandom.resize(clientUnsentRandomBytes)
	let random = try clientBytes(config, name: "random", omitted: unsentRandom)
	let sessionId = try clientBytes(config, name: "session_id", omitted: ByteArray.create(0))
	let pssSalt = try clientBytes(config, name: "pss_salt", omitted: ByteArray.create(0))
	return TlsClientEntropy.create(random, sessionId: sessionId, keySecrets: try shakeKeySecrets(config), pssSalt: pssSalt)
end 'clientEntropy'

function clientBytes(config SpecValue, name String, omitted ByteArray) returns ByteArray throws SpecProblem
	if not config.has(name) then return omitted.clone()
	return try config.bytesAt(name)
end 'clientBytes'

function clientPeer(config SpecValue) returns TlsPeerAuthenticator throws SpecProblem
	match try config.textAt("peer_authentication") 'authentication'
		"x509" then return try shakeX509Peer(config, roots: "roots_der_hex", purpose: X509Purpose.serverAuth)
		"none" then return TlsUnauthenticatedPeer.create()
		default throws SpecProblem.argument("peer_authentication", problem: "is neither x509 nor none")
	end 'authentication'
end 'clientPeer'

// The ClientHello the client builds, or the first and, after a HelloRetryRequest, second one that the vector states.
function clientHelloSource(config SpecValue) returns TlsClientHelloSource throws SpecProblem
	if not config.has("client_hello_override_hex") then return TlsBuiltClientHello.create()
	let hellos = try byteListAt(config, name: "client_hello_override_hex")
	let first = try hellos.first() otherwise throw SpecProblem.argument("client_hello_override_hex", problem: "holds no ClientHello")
	var retry = ByteArrays.create(0)
	for place in 1 upto hellos.count() 'eachRetry'
		retry.push(hellos.get(place).clone())
	end 'eachRetry'
	return TlsReplacedClientHello.create(first, retry: retry)
end 'clientHelloSource'

// --- file: server.maxon
// What a ServerConfig may omit of its lists: the spec's default of the client's signature schemes, and no roots and no
// certificate authorities.
let serverDefaultClientSignatureAlgorithms = TlsSignatureSchemeCodeArray from [0x0403, 0x0503, 0x0807, 0x0804, 0x0805, 0x0806, 0x0401, 0x0501, 0x0601]

function serverHandshake(given SpecValue) returns SpecAnswer throws SpecProblem
	let config = try given.at("config")
	let settings = try serverConfig(config)
	let entropy = try serverEntropy(config)
	let peer = try shakeX509Peer(config, roots: "client_roots_der_hex", purpose: X509Purpose.clientAuth)
	var server = try TlsServerHandshake.create(settings, entropy: entropy, peer: peer) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return try shakeReplay(server, config: config, given: given)
end 'serverHandshake'

function serverConfig(config SpecValue) returns TlsServerConfig throws SpecProblem
	let protocols = try shakeProtocols(config, name: "versions")
	let suites = try TlsCipherSuiteCode.wireCodesAt(config, name: "cipher_suites")
	let groups = try TlsGroupCode.wireCodesAt(config, name: "groups")
	let schemes = try TlsSignatureSchemeCode.wireCodesAt(config, name: "signature_algorithms")
	var clientSchemes = serverDefaultClientSignatureAlgorithms.clone()
	if config.has("client_signature_algorithms") then clientSchemes = try TlsSignatureSchemeCode.wireCodesAt(config, name: "client_signature_algorithms")
	let chain = try byteListAt(config, name: "certificate_chain_der_hex")
	let authorities = try shakeOptionalList(config, name: "client_certificate_authorities_hex")
	return TlsServerConfig.create(protocols, cipherSuites: suites, groups: groups, signatureAlgorithms: schemes, applicationProtocols: try shakeProtocolNames(config), chain: chain, key: try shakePrivateKey(config), clientAuthentication: try serverAuthentication(config), clientSignatureAlgorithms: clientSchemes, clientAuthorities: authorities)
end 'serverConfig'

function serverAuthentication(config SpecValue) returns TlsClientAuthentication throws SpecProblem
	match try config.textAt("client_authentication") 'authentication'
		"none" then return TlsClientAuthentication.none
		"request" then return TlsClientAuthentication.request
		"require" then return TlsClientAuthentication.require
		default throws SpecProblem.argument("client_authentication", problem: "names no case of TlsClientAuthentication")
	end 'authentication'
end 'serverAuthentication'

function serverEntropy(config SpecValue) returns TlsServerEntropy throws SpecProblem
	let random = try config.bytesAt("random")
	let pssSalt = try config.bytesAt("pss_salt")
	return TlsServerEntropy.create(random, keySecrets: try shakeKeySecrets(config), pssSalt: pssSalt)
end 'serverEntropy'

// --- file: fixtures.maxon
typealias FixtureTexts = Map with (String, String)

// One part of a fixture, as a line of the spec states it.
type FixturePart
	let name as String
	let part as SpecInteger
	let digits as String

	static function of(line SpecVector) returns Self throws SpecProblem
		let name = try line.given.textAt("name")
		let part = try line.given.integerAt("part")
		let digits = try line.expected.textAt("result_hex")
		return Self{name: name, part: part, digits: digits}
	end 'of'
end 'FixturePart'

typealias FixtureParts = Array with FixturePart

// Each fixture of the spec by its name: its parts, joined in increasing order.
function fixtureTexts(lines SpecVectors) returns FixtureTexts throws SpecProblem
	var parts = FixtureParts.create(0)
	for line in lines 'eachLine'
		parts.push(try FixturePart.of(line))
	end 'eachLine'
	parts.sortBy(function(left FixturePart, right FixturePart) gives left.part.compare(right.part))
	var fixtures = FixtureTexts.create()
	for part in parts 'eachPart'
		let before = try fixtures.get(part.name) otherwise ""
		fixtures.upsert(part.name.clone(), value: "{before}{part.digits}")
	end 'eachPart'
	return fixtures
end 'fixtureTexts'

// The fixture that a text `$name` is replaced by. A text that names none stands for itself.
function fixtureResolved(text String, fixtures FixtureTexts) returns String
	if not text.startsWith("$") then return text.clone()
	let held = try fixtures.get(text.sliceBytes(1, endPos: text.byteLength()).clone()) otherwise return text.clone()
	return held.clone()
end 'fixtureResolved'
```
```exitcode
0
```
