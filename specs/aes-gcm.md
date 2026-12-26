---
feature: aes-gcm
status: stable
keywords: [aes-gcm, AesGcm, Aead, AeadError, seal, open, aead, gcm, authenticated encryption, crypto]
category: crypto
---

# `AesGcm` — AES-GCM authenticated encryption

## Documentation

`AesGcm.create(key)` is the AES-GCM `Aead` (NIST SP 800-38D) for a 16-, 24- or 32-byte key, with a 12-byte nonce
and a 16-byte tag. The `Aead` interface is what `AesGcm` and `ChaCha20Poly1305` implement:

| Call | Meaning |
|---|---|
| `aead.seal(nonce, plaintext: p, additionalData: a)` | the ciphertext of `p` followed by the 16-byte tag over it and `a` |
| `aead.open(nonce, sealed: s, additionalData: a)` | the plaintext of `s`, only when its tag verifies against `a` |
| `gcm.sealInto(output, at: i, nonce, plaintext: p, additionalData: a)` | what `seal` answers, written into `output` from `i`: the bytes before `i` stay, `output` ends with the tag, and an `output` that ended before `i` is zero-filled up to it; `AesGcm` only |

Each throws an `AeadError`, and the first check that fails decides it:

1. a key of another length, at `create`: `invalidKeyLength`;
2. a nonce that is not exactly 12 bytes: `invalidNonceLength`;
3. for `seal`, a plaintext longer than `2^36 - 32` bytes: `plaintextTooLong`;
4. for `open`, sealed input shorter than 16 bytes or a tag that does not verify: `authenticationFailed`.

`open` compares the tag in constant time and returns no plaintext when it fails. A changed ciphertext, tag,
additional data, nonce or key are one error. A nonce MUST NOT be reused under one key.

`specs/canra-aes.md` holds `seal` and `open` to the vectors of the saved spec `canra/aes`; the cases here hold the values
that no vector there has, through the `Aead` interface, and `sealInto`. An output longer than 64 bytes is pinned by its
length and SHA-256 digest.

## Tests

<!-- test: aes-gcm.seal -->
Values that no vector of `canra/aes` has, whose output is pinned in full, through the `Aead` interface.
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

enum Operation
	seal
	open
end 'Operation'

function errorName(failure AeadError) returns String
	return match failure 'name'
		invalidKeyLength gives "invalidKeyLength"
		invalidNonceLength gives "invalidNonceLength"
		authenticationFailed gives "authenticationFailed"
		plaintextTooLong gives "plaintextTooLong"
	end 'name'
end 'errorName'

function perform(operation Operation, aead Aead, nonceHex String, inputHex String, additionalDataHex String) returns ByteArray throws AeadError
	let nonce = fromHex(nonceHex)
	let additionalData = fromHex(additionalDataHex)
	match operation 'direction'
		seal then return try aead.seal(nonce, plaintext: fromHex(inputHex), additionalData: additionalData)
		open then return try aead.open(nonce, sealed: fromHex(inputHex), additionalData: additionalData)
	end 'direction'
end 'perform'

function performWithKey(operation Operation, keyHex String, nonceHex String, inputHex String, additionalDataHex String) returns ByteArray throws AeadError
	let aead = try AesGcm.create(fromHex(keyHex))
	return try perform(operation, aead: aead, nonceHex: nonceHex, inputHex: inputHex, additionalDataHex: additionalDataHex)
end 'performWithKey'

function report(id String, operation Operation, keyHex String, nonceHex String, inputHex String, additionalDataHex String)
	if let output = try performWithKey(operation, keyHex: keyHex, nonceHex: nonceHex, inputHex: inputHex, additionalDataHex: additionalDataHex) 'done'
		print("{id} [{toHex(output)}]\n")
	end 'done' else (failure) 'refused'
		print("{id} {errorName(failure)}\n")
	end 'refused'
end 'report'

function main() returns ExitCode
	report("seal-144", operation: Operation.seal, keyHex: "1215181b1e2124272a2d303336393c3f", nonceHex: "222930373e454c535a61686f", inputHex: "363b40454a4f54595e63686d", additionalDataHex: "4a55606b76818c97a2adb8c3ced9e4effa05101b")
	report("seal-145", operation: Operation.seal, keyHex: "2326292c2f3235383b3e4144474a4d50", nonceHex: "3f464d545b626970777e858c", inputHex: "61666b70757a7f84898e93989da2a7ac", additionalDataHex: "87929da8b3bec9d4dfeaf5000b16212c37424d58")
	report("seal-146", operation: Operation.seal, keyHex: "34373a3d404346494c4f5255585b5e61", nonceHex: "5c636a71787f868d949ba2a9", inputHex: "8c91969ba0a5aaafb4b9bec3c8cdd2d7dce1e6ebf0f5faff04090e13181d22272c31363b40454a4f54595e63686d72", additionalDataHex: "c4cfdae5f0fb06111c27323d48535e69747f8a95")
	report("seal-147", operation: Operation.seal, keyHex: "45484b4e5154575a5d606366696c6f72", nonceHex: "7980878e959ca3aab1b8bfc6", inputHex: "b7bcc1c6cbd0d5dadfe4e9eef3f8fd02070c11161b20252a2f34393e43484d52575c61666b70757a7f84898e93989da2", additionalDataHex: "010c17222d38434e59646f7a85909ba6b1bcc7d2")
	report("seal-148", operation: Operation.seal, keyHex: "dee1e4e7eaedf0f3f6f9fcff0205080b0e1114171a1d202326292c2f3235383b", nonceHex: "7e858c939aa1a8afb6bdc4cb", inputHex: "3a3f44494e53585d62676c71", additionalDataHex: "26313c47525d68737e89949faab5c0cbd6e1ecf7")
	report("seal-149", operation: Operation.seal, keyHex: "eff2f5f8fbfe0104070a0d101316191c1f2225282b2e3134373a3d404346494c", nonceHex: "9ba2a9b0b7bec5ccd3dae1e8", inputHex: "656a6f74797e83888d92979ca1a6abb0", additionalDataHex: "636e79848f9aa5b0bbc6d1dce7f2fd08131e2934")
	report("seal-150", operation: Operation.seal, keyHex: "000306090c0f1215181b1e2124272a2d303336393c3f4245484b4e5154575a5d", nonceHex: "b8bfc6cdd4dbe2e9f0f7fe05", inputHex: "90959a9fa4a9aeb3b8bdc2c7ccd1d6dbe0e5eaeff4f9fe03080d12171c21262b30353a3f44494e53585d62676c7176", additionalDataHex: "a0abb6c1ccd7e2edf8030e19242f3a45505b6671")
	report("seal-151", operation: Operation.seal, keyHex: "1114171a1d202326292c2f3235383b3e4144474a4d505356595c5f6265686b6e", nonceHex: "d5dce3eaf1f8ff060d141b22", inputHex: "bbc0c5cacfd4d9dee3e8edf2f7fc01060b10151a1f24292e33383d42474c51565b60656a6f74797e83888d92979ca1a6", additionalDataHex: "dde8f3fe09141f2a35404b56616c77828d98a3ae")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
seal-144 [bccbc22f5e157aa50126ddfa4f7f692c1e0caec938b7398626c8e22b]
seal-145 [577d0f7c9aba3c3fc758f0b6bc9f8f636e7cee4d7a72640981dc48d945d0222d]
seal-146 [ea70697e9afc2a1cea130a24cea256ebf3e49887c0e5d78f12e651028468f9f58c5dc72bb38d0cc4038d6ab097374d3da30f7ece64679233b8ee2d860578ae]
seal-147 [a0548c50efdb5c2beab4e6cebe033468006ce63f948f40de257c4dffb4e5e0bcf5cdb4a3443e82a650a74ca58945749b2ebdc7f8f49fb8f4fe495bc3744c5c1f]
seal-148 [5c0e83d7d3fce252452841ad7bb46df03f9bf462a908d6459a50e314]
seal-149 [5dc7b3957401786267428ef2d42c985695c299a1c8c548098f49ade67a6ce091]
seal-150 [8db8631f6250271099a56d0c9d20eb30a08a8d621bc48bc00ff48d7501368b56c78dbf102bd4fcc3909a38b0379a07a1b17ef88eddd63699adac97e9b7e20d]
seal-151 [ce757369429c011d2a11e55466851b2e6a5b47f6fa027166454b18b9a44703b1bd67844c56cd0b3d03e3f29bac5e44666c9677b48359aad95162c6b0a20e5c52]
```

<!-- test: aes-gcm.seal-long-outputs -->
Values that no vector of `canra/aes` has, whose output is longer than 64 bytes and is pinned by its length and SHA-256 digest, through the `Aead` interface.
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

enum Operation
	seal
	open
end 'Operation'

function errorName(failure AeadError) returns String
	return match failure 'name'
		invalidKeyLength gives "invalidKeyLength"
		invalidNonceLength gives "invalidNonceLength"
		authenticationFailed gives "authenticationFailed"
		plaintextTooLong gives "plaintextTooLong"
	end 'name'
end 'errorName'

function perform(operation Operation, aead Aead, nonceHex String, inputHex String, additionalDataHex String) returns ByteArray throws AeadError
	let nonce = fromHex(nonceHex)
	let additionalData = fromHex(additionalDataHex)
	match operation 'direction'
		seal then return try aead.seal(nonce, plaintext: fromHex(inputHex), additionalData: additionalData)
		open then return try aead.open(nonce, sealed: fromHex(inputHex), additionalData: additionalData)
	end 'direction'
end 'perform'

function performWithKey(operation Operation, keyHex String, nonceHex String, inputHex String, additionalDataHex String) returns ByteArray throws AeadError
	let aead = try AesGcm.create(fromHex(keyHex))
	return try perform(operation, aead: aead, nonceHex: nonceHex, inputHex: inputHex, additionalDataHex: additionalDataHex)
end 'performWithKey'

function report(id String, operation Operation, keyHex String, nonceHex String, inputHex String, additionalDataHex String)
	if let output = try performWithKey(operation, keyHex: keyHex, nonceHex: nonceHex, inputHex: inputHex, additionalDataHex: additionalDataHex) 'done'
		print("{id} {output.count()} [{toHex(sha256(output))}]\n")
	end 'done' else (failure) 'refused'
		print("{id} {errorName(failure)}\n")
	end 'refused'
end 'report'

function main() returns ExitCode
	report("seal-152", operation: Operation.seal, keyHex: "56595c5f6265686b6e7174777a7d8083", nonceHex: "969da4abb2b9c0c7ced5dce3", inputHex: "e2e7ecf1f6fb00050a0f14191e23282d32373c41464b50555a5f64696e73787d82878c91969ba0a5aaafb4b9bec3c8cdd2", additionalDataHex: "3e49545f6a75808b96a1acb7c2cdd8e3eef9040f")
	report("seal-153", operation: Operation.seal, keyHex: "676a6d707376797c7f8285888b8e9194", nonceHex: "b3bac1c8cfd6dde4ebf2f900", inputHex: "0d12171c21262b30353a3f44494e53585d62676c71767b80858a8f94999ea3a8adb2b7bcc1c6cbd0d5dadfe4e9eef3f8fd02070c11161b20252a2f34393e4348", additionalDataHex: "7b86919ca7b2bdc8d3dee9f4ff0a15202b36414c")
	report("seal-154", operation: Operation.seal, keyHex: "2225282b2e3134373a3d404346494c4f5255585b5e6164676a6d707376797c7f", nonceHex: "f2f900070e151c232a31383f", inputHex: "e6ebf0f5faff04090e13181d22272c31363b40454a4f54595e63686d72777c81868b90959a9fa4a9aeb3b8bdc2c7ccd1d6", additionalDataHex: "1a25303b46515c67727d88939ea9b4bfcad5e0eb")
	report("seal-155", operation: Operation.seal, keyHex: "3336393c3f4245484b4e5154575a5d606366696c6f7275787b7e8184878a8d90", nonceHex: "0f161d242b323940474e555c", inputHex: "11161b20252a2f34393e43484d52575c61666b70757a7f84898e93989da2a7acb1b6bbc0c5cacfd4d9dee3e8edf2f7fc01060b10151a1f24292e33383d42474c", additionalDataHex: "57626d78838e99a4afbac5d0dbe6f1fc07121d28")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
seal-152 65 [ff79c94e4048666c5af845f0dfa586024a24a8c27ef8daf11ae4e1470e62ff64]
seal-153 80 [aa42c966e460d69a5f3aa140e1624342f07e41f72abf18628abc7c6f7e921df9]
seal-154 65 [f76f16ac2eac901476b3f4fcf9918a66e6d68619a6357002014e7b070be9967c]
seal-155 80 [a788e05a73c5462007e4c8800617eda965157e2ca0f0b3dcb4be0c0de173e644]
```

<!-- test: aes-gcm.open -->
Sealed inputs that authenticate and that no vector of `canra/aes` has, through the `Aead` interface.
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

enum Operation
	seal
	open
end 'Operation'

function errorName(failure AeadError) returns String
	return match failure 'name'
		invalidKeyLength gives "invalidKeyLength"
		invalidNonceLength gives "invalidNonceLength"
		authenticationFailed gives "authenticationFailed"
		plaintextTooLong gives "plaintextTooLong"
	end 'name'
end 'errorName'

function perform(operation Operation, aead Aead, nonceHex String, inputHex String, additionalDataHex String) returns ByteArray throws AeadError
	let nonce = fromHex(nonceHex)
	let additionalData = fromHex(additionalDataHex)
	match operation 'direction'
		seal then return try aead.seal(nonce, plaintext: fromHex(inputHex), additionalData: additionalData)
		open then return try aead.open(nonce, sealed: fromHex(inputHex), additionalData: additionalData)
	end 'direction'
end 'perform'

function performWithKey(operation Operation, keyHex String, nonceHex String, inputHex String, additionalDataHex String) returns ByteArray throws AeadError
	let aead = try AesGcm.create(fromHex(keyHex))
	return try perform(operation, aead: aead, nonceHex: nonceHex, inputHex: inputHex, additionalDataHex: additionalDataHex)
end 'performWithKey'

function report(id String, operation Operation, keyHex String, nonceHex String, inputHex String, additionalDataHex String)
	if let output = try performWithKey(operation, keyHex: keyHex, nonceHex: nonceHex, inputHex: inputHex, additionalDataHex: additionalDataHex) 'done'
		print("{id} [{toHex(output)}]\n")
	end 'done' else (failure) 'refused'
		print("{id} {errorName(failure)}\n")
	end 'refused'
end 'report'

function main() returns ExitCode
	report("open-054", operation: Operation.open, keyHex: "787b7e8184878a8d909396999c9fa2a5", nonceHex: "d0d7dee5ecf3fa01080f161d", inputHex: "7b86dc76b4636877c54490a24b3556a600bb5ca4586a54a979ca23cd", additionalDataHex: "b8c3ced9e4effa05101b26313c47525d68737e89")
	report("open-055", operation: Operation.open, keyHex: "898c8f9295989b9ea1a4a7aaadb0b3b6", nonceHex: "edf4fb020910171e252c333a", inputHex: "b52e470489525f70212bcb10ae0851ec30776a3aa57833419300285438493078", additionalDataHex: "f5000b16212c37424d58636e79848f9aa5b0bbc6")
	report("open-056", operation: Operation.open, keyHex: "9a9da0a3a6a9acafb2b5b8bbbec1c4c7", nonceHex: "0a11181f262d343b42495057", inputHex: "20ef9cefbb7b3b233dfb9d8e261fc437d5dbabd9eca5c1c3b613ffc4ec420cccf2f361723e9f537fc15070841aabe3b905d3459122d33cbf0c3bf56573e312", additionalDataHex: "323d48535e69747f8a95a0abb6c1ccd7e2edf803")
	report("open-057", operation: Operation.open, keyHex: "abaeb1b4b7babdc0c3c6c9cccfd2d5d8", nonceHex: "272e353c434a51585f666d74", inputHex: "9c7f29ea57845968b16b15dcc3ce3f664b6d9be17288d82fc894933147ee18a30d606493529cfeaf70d1416961c90b79926a0a95f37139f6bdbc51cb5d7be86f", additionalDataHex: "6f7a85909ba6b1bcc7d2dde8f3fe09141f2a3540")
	report("open-058", operation: Operation.open, keyHex: "bcbfc2c5c8cbced1d4d7dadde0e3e6e9", nonceHex: "444b525960676e757c838a91", inputHex: "dafd7a16ef02e142a67549ec2e6cadf96c38b6a5a07d35691797514cd35bae1e639aa5af2e29ba59326b4f7a5d8be0ea9e22ddbed1359be909fecfbf8bcc744a88", additionalDataHex: "acb7c2cdd8e3eef9040f1a25303b46515c67727d")
	report("open-059", operation: Operation.open, keyHex: "cdd0d3d6d9dcdfe2e5e8ebeef1f4f7fa", nonceHex: "61686f767d848b9299a0a7ae", inputHex: "ad30f5f7de9a08847d9666e93db625b2ac06b699e4b104a7c81d2c6414ffc92dee4daf03e5f5d6834304270e91ebcbc1a8487059c8c86c60c313c2407e64ff831f9daf10560c2c281a44a84a998c76d6", additionalDataHex: "e9f4ff0a15202b36414c57626d78838e99a4afba")
	report("open-060", operation: Operation.open, keyHex: "44474a4d505356595c5f6265686b6e7174777a7d808386898c8f9295989b9ea1", nonceHex: "2c333a41484f565d646b7279", inputHex: "1261f978c8c9bd113048b46388316a3f6c19752032a315167ba99aa2", additionalDataHex: "949faab5c0cbd6e1ecf7020d18232e39444f5a65")
	report("open-061", operation: Operation.open, keyHex: "55585b5e6164676a6d707376797c7f8285888b8e9194979a9da0a3a6a9acafb2", nonceHex: "4950575e656c737a81888f96", inputHex: "9cfd70686fff30a93e00bb14af678af219b65ee033b7006ffb9d9d45a98441aa", additionalDataHex: "d1dce7f2fd08131e29343f4a55606b76818c97a2")
	report("open-062", operation: Operation.open, keyHex: "66696c6f7275787b7e8184878a8d909396999c9fa2a5a8abaeb1b4b7babdc0c3", nonceHex: "666d747b828990979ea5acb3", inputHex: "d525865f40ad2c6bfde705d740cefc081da273ea2c825e661a73da43af59eb4811e09b6f9d8937163029e580d6b03b80f416c22faa537bcd820879336a40de", additionalDataHex: "0e19242f3a45505b66717c87929da8b3bec9d4df")
	report("open-063", operation: Operation.open, keyHex: "777a7d808386898c8f9295989b9ea1a4a7aaadb0b3b6b9bcbfc2c5c8cbced1d4", nonceHex: "838a91989fa6adb4bbc2c9d0", inputHex: "3d7104d2bb93d6c849167b2f60c9ea1466a69c936127471b1e6c2b035598c3ba12b0a6e0601ca767ee6016045cde1ef995aa2feeae7ae2205a49e8e6f547ea9b", additionalDataHex: "4b56616c77828d98a3aeb9c4cfdae5f0fb06111c")
	report("open-064", operation: Operation.open, keyHex: "888b8e9194979a9da0a3a6a9acafb2b5b8bbbec1c4c7cacdd0d3d6d9dcdfe2e5", nonceHex: "a0a7aeb5bcc3cad1d8dfe6ed", inputHex: "2ce8b46ebd750c9e9972360a61b7a961ec233312b058bbe371090da44c2253c2ce348a57096f56bada583070563911fc8c8d3a8760555522c4f162f2391e6f44aa", additionalDataHex: "88939ea9b4bfcad5e0ebf6010c17222d38434e59")
	report("open-065", operation: Operation.open, keyHex: "999c9fa2a5a8abaeb1b4b7babdc0c3c6c9cccfd2d5d8dbdee1e4e7eaedf0f3f6", nonceHex: "bdc4cbd2d9e0e7eef5fc030a", inputHex: "68fe60fa6f2fe4fa5f3774ac7166474d07c63aff078f2497c1e1b1b2822efbff2f972cd192edd3b725914c022cb7f913114f114245686884199ee5d7ab27188752d28a35e614056fb4c2fbfb7ba0eb56", additionalDataHex: "c5d0dbe6f1fc07121d28333e49545f6a75808b96")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
open-054 [383d42474c51565b60656a6f]
open-055 [63686d72777c81868b90959a9fa4a9ae]
open-056 [8e93989da2a7acb1b6bbc0c5cacfd4d9dee3e8edf2f7fc01060b10151a1f24292e33383d42474c51565b60656a6f74]
open-057 [b9bec3c8cdd2d7dce1e6ebf0f5faff04090e13181d22272c31363b40454a4f54595e63686d72777c81868b90959a9fa4]
open-058 [e4e9eef3f8fd02070c11161b20252a2f34393e43484d52575c61666b70757a7f84898e93989da2a7acb1b6bbc0c5cacfd4]
open-059 [0f14191e23282d32373c41464b50555a5f64696e73787d82878c91969ba0a5aaafb4b9bec3c8cdd2d7dce1e6ebf0f5faff04090e13181d22272c31363b40454a]
open-060 [3c41464b50555a5f64696e73]
open-061 [676c71767b80858a8f94999ea3a8adb2]
open-062 [92979ca1a6abb0b5babfc4c9ced3d8dde2e7ecf1f6fb00050a0f14191e23282d32373c41464b50555a5f64696e7378]
open-063 [bdc2c7ccd1d6dbe0e5eaeff4f9fe03080d12171c21262b30353a3f44494e53585d62676c71767b80858a8f94999ea3a8]
open-064 [e8edf2f7fc01060b10151a1f24292e33383d42474c51565b60656a6f74797e83888d92979ca1a6abb0b5babfc4c9ced3d8]
open-065 [13181d22272c31363b40454a4f54595e63686d72777c81868b90959a9fa4a9aeb3b8bdc2c7ccd1d6dbe0e5eaeff4f9fe03080d12171c21262b30353a3f44494e]
```

<!-- test: aes-gcm.seal-into-writes-at-an-offset -->
`sealInto` writes what `seal` answers into an array the caller owns, from an offset, and makes the array end there: the bytes
before the offset stay, the bytes after the sealed message are dropped, and an array that ends before the offset is
zero-filled up to it. For plaintexts of 0 to 1024 bytes, the written bytes equal `seal`'s and `open` takes them back; a
nonce of another length throws `invalidNonceLength` and leaves the array alone.
```maxon
function bytesFor(seed Count, count Count) returns ByteArray
	var bytes = ByteArray.create(0)
	for index in 0 upto count 'eachByte'
		let mixed = try ((index + seed * 977 + 1) * 2654435761 + 12345) mod 4294967296 otherwise panic("out of range")
		bytes.push(((mixed shr 11) and 0xFF) as Byte)
	end 'eachByte'
	return bytes
end 'bytesFor'

function part(bytes ByteArray, start Count, endIndex Count) returns ByteArray
	return try bytes.slice(start, endIndex: endIndex).toArray() otherwise panic("the slice lies inside the array")
end 'part'

function zeros(count Count) returns ByteArray
	var bytes = ByteArray.create(0)
	bytes.resize(count)
	return bytes
end 'zeros'

function wrongWrites(aead AesGcm, nonce ByteArray, additional ByteArray, plain ByteArray) returns Count
	var wrong = 0 as Count
	let expected = try aead.seal(nonce, plaintext: plain, additionalData: additional) otherwise panic("sealed")
	let prefix = bytesFor(9, count: 7)
	var fresh = ByteArray.create(0)
	try aead.sealInto(fresh, at: 0, nonce: nonce, plaintext: plain, additionalData: additional) otherwise panic("sealed")
	if not fresh.equals(expected) 'freshDiffers'
		wrong = wrong + 1
	end 'freshDiffers'
	var longer = bytesFor(9, count: 7 + plain.count() + 100)
	try aead.sealInto(longer, at: 7, nonce: nonce, plaintext: plain, additionalData: additional) otherwise panic("sealed")
	if longer.count() != 7 + expected.count() or not part(longer, start: 0, endIndex: 7).equals(prefix) or not part(longer, start: 7, endIndex: longer.count()).equals(expected) 'longerDiffers'
		wrong = wrong + 1
	end 'longerDiffers'
	var shorter = part(prefix, start: 0, endIndex: 3)
	try aead.sealInto(shorter, at: 7, nonce: nonce, plaintext: plain, additionalData: additional) otherwise panic("sealed")
	if shorter.count() != 7 + expected.count() or not part(shorter, start: 0, endIndex: 3).equals(part(prefix, start: 0, endIndex: 3)) or not part(shorter, start: 3, endIndex: 7).equals(zeros(4)) or not part(shorter, start: 7, endIndex: shorter.count()).equals(expected) 'shorterDiffers'
		wrong = wrong + 1
	end 'shorterDiffers'
	let opened = try aead.open(nonce, sealed: part(longer, start: 7, endIndex: longer.count()), additionalData: additional) otherwise panic("opened")
	if not opened.equals(plain) 'openDiffers'
		wrong = wrong + 1
	end 'openDiffers'
	return wrong
end 'wrongWrites'

function main() returns ExitCode
	let key = bytesFor(1, count: 16)
	let aead = try AesGcm.create(key) otherwise panic("the key is valid")
	let nonce = bytesFor(2, count: 12)
	let additional = bytesFor(3, count: 13)
	var wrong = 0 as Count
	for dataBytes in 0 to 1024 'eachLength'
		wrong = try wrong + wrongWrites(aead, nonce: nonce, additional: additional, plain: bytesFor(dataBytes + 5, count: dataBytes)) otherwise panic("out of range")
	end 'eachLength'
	var untouched = bytesFor(9, count: 20)
	var refused = false
	try aead.sealInto(untouched, at: 4, nonce: bytesFor(2, count: 11), plaintext: bytesFor(5, count: 8), additionalData: additional) otherwise (failure) 'nonceRefused'
		match failure 'reason'
			invalidNonceLength then refused = true
			invalidKeyLength or
			plaintextTooLong or
			authenticationFailed then refused = false
		end 'reason'
	end 'nonceRefused'
	print("{wrong} {refused} {untouched.equals(bytesFor(9, count: 20))}\n")
	return 0
end 'main'
```
```stdout
0 true true
```
```exitcode
0
```

<!-- test: aes-gcm.seal-into-the-plaintext-array-itself -->
`sealInto` reads its plaintext, nonce and additional data as they were when the call began even when `output` is one of
those arrays: the array ends up holding that input's first `at` bytes followed by what `seal` answers for the whole
inputs, for plaintexts of 0 to 300 bytes at offsets 0, 5 and 40, and `open` takes the sealed bytes back.
```maxon
function bytesFor(seed Count, count Count) returns ByteArray
	var bytes = ByteArray.create(0)
	for index in 0 upto count 'eachByte'
		let mixed = try ((index + seed * 977 + 1) * 2654435761 + 12345) mod 4294967296 otherwise panic("out of range")
		bytes.push(((mixed shr 11) and 0xFF) as Byte)
	end 'eachByte'
	return bytes
end 'bytesFor'

function part(bytes ByteArray, start Count, endIndex Count) returns ByteArray
	return try bytes.slice(start, endIndex: endIndex).toArray() otherwise panic("the slice lies inside the array")
end 'part'

enum Aliased
	plaintext
	nonce
	additionalData
end 'Aliased'

function sealOverPlaintext(aead AesGcm, nonce ByteArray, additional ByteArray, plain ByteArray, at Count) returns ByteArray
	var shared = plain.clone()
	try aead.sealInto(shared, at: at, nonce: nonce, plaintext: shared.clone(), additionalData: additional) otherwise panic("sealed")
	return shared
end 'sealOverPlaintext'

function sealOverNonce(aead AesGcm, nonce ByteArray, additional ByteArray, plain ByteArray, at Count) returns ByteArray
	var shared = nonce.clone()
	try aead.sealInto(shared, at: at, nonce: shared.clone(), plaintext: plain, additionalData: additional) otherwise panic("sealed")
	return shared
end 'sealOverNonce'

function sealOverAdditionalData(aead AesGcm, nonce ByteArray, additional ByteArray, plain ByteArray, at Count) returns ByteArray
	var shared = additional.clone()
	try aead.sealInto(shared, at: at, nonce: nonce, plaintext: plain, additionalData: shared.clone()) otherwise panic("sealed")
	return shared
end 'sealOverAdditionalData'

function sealedAliased(aead AesGcm, nonce ByteArray, additional ByteArray, plain ByteArray, at Count, aliased Aliased) returns ByteArray
	return match aliased 'which'
		plaintext gives sealOverPlaintext(aead, nonce: nonce, additional: additional, plain: plain, at: at)
		nonce gives sealOverNonce(aead, nonce: nonce, additional: additional, plain: plain, at: at)
		additionalData gives sealOverAdditionalData(aead, nonce: nonce, additional: additional, plain: plain, at: at)
	end 'which'
end 'sealedAliased'

function prefixOf(aliased Aliased, nonce ByteArray, additional ByteArray, plain ByteArray, at Count) returns ByteArray
	let source = match aliased 'source'
		plaintext gives plain.clone()
		nonce gives nonce.clone()
		additionalData gives additional.clone()
	end 'source'
	let kept = at if at < source.count() else source.count()
	return part(source, start: 0, endIndex: kept)
end 'prefixOf'

function aliasedWrong(aead AesGcm, nonce ByteArray, additional ByteArray, plain ByteArray, at Count, aliased Aliased) returns bool
	let expected = try aead.seal(nonce, plaintext: plain, additionalData: additional) otherwise panic("sealed")
	let prefix = prefixOf(aliased, nonce: nonce, additional: additional, plain: plain, at: at)
	let shared = sealedAliased(aead, nonce: nonce, additional: additional, plain: plain, at: at, aliased: aliased)
	if shared.count() != (try at + expected.count() otherwise panic("out of range")) 'wrongLength'
		return true
	end 'wrongLength'
	if not part(shared, start: 0, endIndex: prefix.count()).equals(prefix) 'prefixChanged'
		return true
	end 'prefixChanged'
	let sealed = part(shared, start: at, endIndex: shared.count())
	if not sealed.equals(expected) 'sealedDiffers'
		return true
	end 'sealedDiffers'
	let opened = try aead.open(nonce, sealed: sealed, additionalData: additional) otherwise panic("opened")
	return not opened.equals(plain)
end 'aliasedWrong'

function main() returns ExitCode
	let aead = try AesGcm.create(bytesFor(1, count: 16)) otherwise panic("the key is valid")
	let nonce = bytesFor(2, count: 12)
	let additional = bytesFor(3, count: 13)
	var wrong = 0 as Count
	for dataBytes in 0 to 300 'eachLength'
		for at in [0, 5, 40] 'eachOffset'
			for aliased in Aliased.allCases 'eachAlias'
				if aliasedWrong(aead, nonce: nonce, additional: additional, plain: bytesFor(dataBytes + 5, count: dataBytes), at: at, aliased: aliased) 'aliasedDiffers'
					wrong = try wrong + 1 otherwise panic("out of range")
				end 'aliasedDiffers'
			end 'eachAlias'
		end 'eachOffset'
	end 'eachLength'
	print("{wrong}\n")
	return 0
end 'main'
```
```stdout
0
```
```exitcode
0
```

<!-- test: aes-gcm.a-discarded-seal-or-open-result-is-refused-on-every-target -->
`AesGcm.seal` and `AesGcm.open` write only the array they create, so they are pure on every target, the hardware ones
included: discarding a result is E3064 whether the host has AES instructions or not.
```maxon
function main() returns ExitCode
	var key = ByteArray.create(0)
	key.resize(16)
	var nonce = ByteArray.create(0)
	nonce.resize(12)
	let aead = try AesGcm.create(key) otherwise panic("the key is valid")
	let sealed = try aead.seal(nonce, plaintext: key, additionalData: key) otherwise panic("the inputs are valid")
	_ = try aead.seal(nonce, plaintext: key, additionalData: key) otherwise panic("the inputs are valid")
	_ = try aead.open(nonce, sealed: sealed, additionalData: key) otherwise panic("the tag is genuine")
	return 0
end 'main'
```
```maxoncstderr
error E3064: <fragment>:9:2: result of pure function 'AesGcm.seal' must be used
error E3064: <fragment>:10:2: result of pure function 'AesGcm.open' must be used
```
