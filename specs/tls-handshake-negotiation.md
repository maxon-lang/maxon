---
feature: tls-handshake-negotiation
status: stable
keywords: [tls-handshake-negotiation, TlsClientHandshake, tls 1.3, hello retry request, key share, alerts, record layer, key update, rfc8446, rfc8448, tls, crypto]
category: crypto
---

# `TlsClientHandshake` — negotiation, HelloRetryRequest, records and post-handshake messages

## Documentation

The TLS 1.3 client of `specs/tls-handshake.md` negotiates a version and a key share, follows a HelloRetryRequest,
reads ALPN and EncryptedExtensions, and holds the record layer, change_cipher_spec and post-handshake messages to the
canra `tls-handshake-negotiation` contract. That contract's vectors run from the saved spec `canra/tls` in
`canra-tls.vectors` (`specs/canra-tls.md`), which names those it leaves out. The case here replays the two
HelloRetryRequest traces of RFC 8448 through the configuration `TlsClientConfig.defaults` builds, and prints each Trace
as compact JSON. It is library-tier (`<!-- tier: stdlib/net/tls -->`) for the reason `specs/tls-handshake.md` gives.

## Tests

<!-- test: tls-handshake-negotiation.hello-retry-request-replays -->
<!-- tier: stdlib/net/tls -->
The RFC 8448 section 5 HelloRetryRequest trace and the section 7 compatibility-mode trace replay byte for byte through the configuration that `TlsClientConfig.defaults` builds, each built ClientHello replaced by the printed one and the peer not authenticated.
```maxon
function digit(symbol Byte) returns Byte
	if symbol >= 0x61 then return symbol - 0x57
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

function secret(group TlsGroupCode, privateKey ByteArray) returns TlsKeySecret
	return try TlsKeySecret.create(group, privateKey: privateKey) otherwise panic("a canra private key was refused")
end 'secret'

typealias TextArray = Array with String

function joined(items TextArray) returns String
	var text = ""
	for (iter, item) in items.enumerated() 'eachItem'
		if iter > 0 then text = "{text},"
		text = "{text}{item}"
	end 'eachItem'
	return "[{text}]"
end 'joined'

function renderRecords(records ByteArrays) returns String
	var texts = TextArray.create(0)
	for record in records 'eachRecord'
		texts.push("\"{toHex(record)}\"")
	end 'eachRecord'
	return joined(texts)
end 'renderRecords'

function renderVersion(negotiation TlsNegotiation) returns String
	return match negotiation 'negotiation'
		pending gives "null"
		accepted or
		keyed gives "772"
		accepted12 or
		keyed12 gives "771"
	end 'negotiation'
end 'renderVersion'

function renderSuite(negotiation TlsNegotiation) returns String
	return match negotiation 'negotiation'
		pending gives "null"
		accepted(suite) gives "{suite.rawValue}"
		keyed(suite, _) gives "{suite.rawValue}"
		accepted12(suite) gives "{suite.rawValue}"
		keyed12(suite, _) gives "{suite.rawValue}"
	end 'negotiation'
end 'renderSuite'

function renderGroup(negotiation TlsNegotiation) returns String
	return match negotiation 'negotiation'
		pending or
		accepted or
		accepted12 gives "null"
		keyed(_, group) gives "{group}"
		keyed12(_, group) gives "{group}"
	end 'negotiation'
end 'renderGroup'

function renderAlpn(alpn TlsAlpnChoice) returns String
	return match alpn 'alpn'
		absent gives "null"
		negotiated(protocol) gives "\"{toHex(protocol)}\""
	end 'alpn'
end 'renderAlpn'

function renderTrace(trace TlsReplayTrace) returns String
	let state = "connected" if trace.connected else "handshaking"
	return "\{\"state\":\"{state}\",\"version\":{renderVersion(trace.negotiation)},\"cipher_suite\":{renderSuite(trace.negotiation)},\"group\":{renderGroup(trace.negotiation)},\"alpn_protocol_hex\":{renderAlpn(trace.alpn)},\"outbound_records_hex\":{renderRecords(trace.outbound)},\"received_application_data_hex\":\"{toHex(trace.received)}\",\"peer_closed\":{trace.peerClosed},\"peer_authenticated\":{trace.peerAuthenticated}\}"
end 'renderTrace'

function report(id String, config TlsClientConfig, entropy TlsClientEntropy, consumes peer TlsPeerAuthenticator, consumes helloSource TlsClientHelloSource, inbound ByteArrays, writes ByteArrays, closeNotify bool)
	if let trace = try TlsClientReplay.run(config, entropy: entropy, peer: peer, helloSource: helloSource, inbound: inbound, writes: writes, closeNotify: closeNotify) 'replayed'
		print("{id} {renderTrace(trace)}\n")
	end 'replayed' else (failure) 'refused'
		print("{id} {failure}\n")
	end 'refused'
end 'report'

function vector0()
	let config = TlsClientConfig.defaults(X509VerifyHost.none)
	let entropy = TlsClientEntropy.create(fromHex("0000000000000000000000000000000000000000000000000000000000000000"), sessionId: ByteArray.create(0), keySecrets: TlsKeySecretArray from [secret(29, privateKey: fromHex("0ed02f8e8117efc75ca7ac32aa7e34eda64cdc0ddad154a5e85289f959f63204")), secret(23, privateKey: fromHex("ab5473467e19346ceb0a0414e41da21d4d2445bc3025afe97c4e8dc8d513da39"))], pssSalt: ByteArray.create(0))
	let peer = TlsUnauthenticatedPeer.create()
	let helloSource = TlsReplacedClientHello.create(fromHex("010000b00303b0b1c5a5aa37c5919f2ed1d5c6fff7fcb7849716945a2b8cee9258a346677b6f000006130113031302010000810000000b0009000006736572766572ff01000100000a00080006001d00170018003300260024001d0020e8e8e3f3b93a25ed97a14a7dcacb8a272c6288e585c6484d05262fcad062ad1f002b0003020304000d0020001e040305030603020308040805080604010501060102010402050206020202002d00020101001c00024001"), retry: ByteArrays from [fromHex("010001fc0303b0b1c5a5aa37c5919f2ed1d5c6fff7fcb7849716945a2b8cee9258a346677b6f000006130113031302010001cd0000000b0009000006736572766572ff01000100000a00080006001d001700180033004700450017004104a6da7392ec591e17abfd535964b99894d13befb221b3def2ebe3830eac8f0151812677c4d6d2237e85cf01d6910cfb83954e76ba7352830534159897e8065780002b0003020304000d0020001e040305030603020308040805080604010501060102010402050206020202002c0074007271dcd04bb88bc3189119398a00000000eefafc76c146b823b096f8aacad365dd0030953f4edf625636e5f21bb2e23fcc654b1b5b40318d10d137abcbb87574e36e8a1f025f7dfa5d6e50781b5eda4aa15b0c8be778257d16aa3030e9e7841dd9e4c0342267e8ca0caf571fb2b7cff0f934b0002d00020101001c00024001001500af00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000")])
	report("client13-rfc8448-hello-retry-request", config: config, entropy: entropy, peer: peer, helloSource: helloSource, inbound: ByteArrays from [fromHex("16030300b0020000ac0303cf21ad74e59a6111be1d8c021e65b891c2a211167abb8c5e079e09e2c8a8339c001301000084003300020017002c0074007271dcd04bb88bc3189119398a00000000eefafc76c146b823b096f8aacad365dd0030953f4edf625636e5f21bb2e23fcc654b1b5b40318d10d137abcbb87574e36e8a1f025f7dfa5d6e50781b5eda4aa15b0c8be778257d16aa3030e9e7841dd9e4c0342267e8ca0caf571fb2b7cff0f934b0002b00020304"), fromHex("160303007b020000770303bb341d847fd789c47c387172dc0c9bf147fccacb5043d86ca4c598d3ff571b9800130100004f003300450017004104583e054b7a66672ae020ad9d2686fcc85b5ad41a134a0f03ee72b893052bd85b4c8de6776f5b04ac07d83540eab3e3d9c547bc6528c4317d294686093a6cad7d002b00020304"), fromHex("170303029699bee20baf5b7fc727bfab6223928a381e6d0cf9c4da653f9d2a7b23f7de11cce842d5cf75631763450ffb8b0cc1d238e658af7a12adc86243114ab14a1da2fae42621ce483fb6242eabfaad52566b02b31d2eddedefeb80e66a9900d5f973b40c4fdf74719ecf1b68d7f9c3b6ceb903ca13dd1bb8f8187ae33417e1d152522c5822a1a03ad52c838c55953d610222874cce8e1790b229a2aa0b53c8d377ee720182951dc6181dc5d90bd1f0105ed1e84aa5f75957c6661897079e5ea5007449e3197bdc7c9beeedddeafdd844afa5c315ecfe65e576afe909812880620ec7048b42d7f5c78d76f299d6d82534bdd8f512febc0ed3814aca470cd8000d3e1cb9962b052fbb950df683a52c2ba77ed3713b122937a6e5170964e2ab7969dcd980b3db9b458da7603124d6dc005e4d6e04b4d0c4baf3275db827dbba0a6db09672171fc057b3851d7e026841e2978fbd2346bbefdd0376bb1108fe9acc92189f5650aa5e85d8e8c7b67ac510dba003d3d7e16350bb66d45013efd44c9b607c0d318c4c7d1a1f5cbc57e20611804e3787d7b4a4b5f08ed8fd70bdaeade02260b12ab842ef690b4a3ee7911e841b374ecd5ebbbc2a54d047b600336dd7d0c88b4bc10e58ee6cb656de7247fa20d8e91deb84628608cf80615b62e96c1491c7ac3755eb6901405d3474fe1ac79d106a0cee56c2577fc88480f96cb6b8c681b7b68b53c146093908f350888175bdfb0b1e31ad61e30ba0adfe6d223aa03c0783b5001a57587c328a9afcfcfb978d1cd4328f7d9d60530e630befd96c0c816ee20b0100768ae2a6df51fc68f172740a79af11398ee3be1252491fa9c693479e877f94ab7c5f8cad480203e6ab7b87dd71e8a0729113df17f5eee86ce108d1d72007ec1cd13c85a6c149621e77b7d78d805a30f0be030c315e54"), fromHex("1703030013519fc5075cb0884349759ff9ef6f011bb4c6f2")], writes: ByteArrays.create(0), closeNotify: true)
end 'vector0'

function vector1()
	let config = TlsClientConfig.defaults(X509VerifyHost.none)
	let entropy = TlsClientEntropy.create(fromHex("0000000000000000000000000000000000000000000000000000000000000000"), sessionId: ByteArray.create(0), keySecrets: TlsKeySecretArray from [secret(29, privateKey: fromHex("dea00b45695dc781f19d34a62c1afd31ab4369af1e855a3bbb258d8442cde6d7"))], pssSalt: ByteArray.create(0))
	let peer = TlsUnauthenticatedPeer.create()
	let helloSource = TlsReplacedClientHello.create(fromHex("010000dc03034e640a3f2c2738f09c9418bd78edccd7559d0531199276d4d92a0e9ee9d77d0920a80c165581a8e0d06c0018d54d3a06dd32cfd4051eb026fad3fd0ba99269e6ef00061301130313020100008d0000000b0009000006736572766572ff01000100000a00140012001d00170018001901000101010201030104003300260024001d00208e7292cf3056dbb0d25fcbe55c107dc9bbf83dd9708f39203ba341249a7d9b63002b0003020304000d0020001e040305030603020308040805080604010501060102010402050206020202002d00020101001c00024001"), retry: ByteArrays.create(0))
	report("client13-rfc8448-compatibility-mode", config: config, entropy: entropy, peer: peer, helloSource: helloSource, inbound: ByteArrays from [fromHex("160303007a020000760303e5dd5948c435f7a38f0f0130708dc322d9df09abd4838117c183a7bb6d994f2c20a80c165581a8e0d06c0018d54d3a06dd32cfd4051eb026fad3fd0ba99269e6ef130100002e00330024001d00203e30f0f4ba551afd62768341175f5265e4daf0c8841617aa4fafdd2142320c22002b00020304"), fromHex("140303000101"), fromHex("17030302a248de891d9c3624a67a6c6f0601ab7ac20c1f6a9e14d2e6007e999e130367a8af1bcfea9498fbce19df4505eece3a25da523cbe55ea1b3bda4e91995e455d500a4faa6227b7111e1c8547e2d7c179db215303d25827f3cd18f48f6491328cf5c0f814d388150bd9e9264aae491db6995069bea17665d5e0c817284d4ac21880054c3657331e23a9304dc88a15c04ec80bd3852bf7f9d3c6615b15fac83bbca031c6d2310d9f5d7a4b020a4f7c19062b65c05a1d3264b557ec9d8e0f7cee27e36f793039de8dd96edfca9009e0651034bff31d7f349eece01d99fcb5fcab840d7707c72299c3b5d04564e880a33c5e846c762e3d922bb55303d1d87cc0f06573f17dcb9b8ffd35bbd883c1cb3aa24fcc325005f768ce2fb624ca97b6c4d98e17f35bc2c7940a06100c2d448db7180b2d862164435c9c210e9860394e05aab23ff1b0203f662c588da5bc4411477a30b41136c488a0a63fcab5c15ac613226dae827a1d1fe95ece6b30bcee1560a8d408d264555e760f9bfc624c2c87fd0456c9bfb41bcd1a7b212786d2b67fd57804facfa1eef7cf2919d8b998c9789f763b4d9caa093a9ded43175d46a76b4d54f0ce0c5d2259b607e30a9d241263874fa59d6f570dc40d83a2d83bf9e9850d454c57806535a8998ae0357df92f00b9667344c24114ccc9ef539124b204e7e6e748c30a28a3d1d183997243eaccbbd33b0c1115a0327106a1e6a75271d4983086f632ff0eb8b4c63102cbcef5bb72dae1279d5de8eb19096d8cdb07fa8ea989788fac23e66e0488c193f3f3fea8c8838896bf3ae4b6848d42ced4bdf41abe6fc331b44225e7a1f7d3564147d5458e71aa909cb02be958bbc42e3aa5a27cc6eaf4b6fe51ae4495694d8ab6320aab920183fd5b31a359042fbd67391ec5e4d1892a2e5210141a494e9301b24a113c474c7f2a73457847"), fromHex("1703030013b7257b0fecaf69d4f09e3f891e2a25d1e28845")], writes: ByteArrays.create(0), closeNotify: true)
end 'vector1'

function main() returns ExitCode
	vector0()
	vector1()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
client13-rfc8448-hello-retry-request {"state":"connected","version":772,"cipher_suite":4865,"group":23,"alpn_protocol_hex":null,"outbound_records_hex":["16030100b4010000b00303b0b1c5a5aa37c5919f2ed1d5c6fff7fcb7849716945a2b8cee9258a346677b6f000006130113031302010000810000000b0009000006736572766572ff01000100000a00080006001d00170018003300260024001d0020e8e8e3f3b93a25ed97a14a7dcacb8a272c6288e585c6484d05262fcad062ad1f002b0003020304000d0020001e040305030603020308040805080604010501060102010402050206020202002d00020101001c00024001","1603030200010001fc0303b0b1c5a5aa37c5919f2ed1d5c6fff7fcb7849716945a2b8cee9258a346677b6f000006130113031302010001cd0000000b0009000006736572766572ff01000100000a00080006001d001700180033004700450017004104a6da7392ec591e17abfd535964b99894d13befb221b3def2ebe3830eac8f0151812677c4d6d2237e85cf01d6910cfb83954e76ba7352830534159897e8065780002b0003020304000d0020001e040305030603020308040805080604010501060102010402050206020202002c0074007271dcd04bb88bc3189119398a00000000eefafc76c146b823b096f8aacad365dd0030953f4edf625636e5f21bb2e23fcc654b1b5b40318d10d137abcbb87574e36e8a1f025f7dfa5d6e50781b5eda4aa15b0c8be778257d16aa3030e9e7841dd9e4c0342267e8ca0caf571fb2b7cff0f934b0002d00020101001c00024001001500af00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000","1703030035d74f1923c662fd34137c6f502f3dd2b93d951d1b3bc97e42afe23c31abea92fe91b474999e85e3b791ce252fe8c3e9f939a4120cb2","17030300132ea6cdf749196023e2b3a49491695536426047"],"received_application_data_hex":"","peer_closed":true,"peer_authenticated":false}
client13-rfc8448-compatibility-mode {"state":"connected","version":772,"cipher_suite":4865,"group":29,"alpn_protocol_hex":null,"outbound_records_hex":["16030100e0010000dc03034e640a3f2c2738f09c9418bd78edccd7559d0531199276d4d92a0e9ee9d77d0920a80c165581a8e0d06c0018d54d3a06dd32cfd4051eb026fad3fd0ba99269e6ef00061301130313020100008d0000000b0009000006736572766572ff01000100000a00140012001d00170018001901000101010201030104003300260024001d00208e7292cf3056dbb0d25fcbe55c107dc9bbf83dd9708f39203ba341249a7d9b63002b0003020304000d0020001e040305030603020308040805080604010501060102010402050206020202002d00020101001c00024001","140303000101","170303003532d030e273773a8696c799981af6ced07f87482e81565e394e87c867f33df3d65b7506f1a626af91d4821d5f7a1f210ef8dd3c6d16","17030300130f629155382dba23c4e2c5f7f84e6f2ed3083d"],"received_application_data_hex":"","peer_closed":true,"peer_authenticated":false}
```
