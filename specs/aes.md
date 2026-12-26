---
feature: aes
status: stable
keywords: [aes, Aes, AesError, AesKeyStreamError, AesCounter, encryptBlock, decryptBlock, xorKeyStream, block cipher, counter mode, fips197, constant-time, crypto]
category: crypto
---

# `Aes` — the AES block cipher

## Documentation

| Call | Meaning |
|---|---|
| `Aes.create(key)` | the AES cipher for a 16-, 24- or 32-byte key: AES-128, AES-192 or AES-256 |
| `aes.encryptBlock(block)` | the FIPS 197 cipher of one 16-byte block |
| `aes.decryptBlock(block)` | the FIPS 197 inverse cipher of one 16-byte block |
| `aes.encryptBlockInto(block, output: o, at: i)` | writes the cipher of one 16-byte block into the 16 bytes of `o` from `i`, leaving the other bytes of `o` as they were; `o` grows, zero-filled, when it ends before `i + 16`; `block` and `o` may be the same array |
| `aes.decryptBlockInto(block, output: o, at: i)` | the inverse cipher of the same shape |
| `aes.xorKeyStream(nonce, counter: c, data: d)` | `d` XORed with the counter-mode keystream: block `j` is the cipher of the 12-byte `nonce` followed by `c + j` as a 32-bit big-endian counter |

`create` throws `AesError.invalidKeyLength` for a key of any other length. `encryptBlock`, `decryptBlock`,
`encryptBlockInto` and `decryptBlockInto` throw `AesError.invalidBlockLength` for a block that is not exactly 16
bytes. `xorKeyStream` is its own
inverse; it throws `AesKeyStreamError.invalidNonceLength` for a nonce that is not exactly 12 bytes, then
`AesKeyStreamError.counterOverflow` when `d` needs a block counter above `2^32 - 1`. `Aes` runs in constant
time: no table lookup and no branch depends on the key, the block or the data.

`specs/canra-aes.md` holds the block cipher and the key stream to the vectors of the saved spec `canra/aes`; the cases here hold the
edges of the key stream, the software cipher, the calls that write into a caller's array and what they allocate.

## Tests

<!-- test: aes.xor-key-stream-edges -->
Key streams checked against Go crypto/aes (block j is the cipher of the nonce and the 32-bit big-endian counter c + j), over data of every tail length after 0, 8, 16 and 56 bytes: a batch whose last blocks are unused with the counter ending at 2^32 - 1, a counter carried across the 16-bit boundary between batches, a 192-bit key ending exactly at the last counter, and a 256-bit key over a second batch.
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

function patterned(count Count) returns ByteArray
	var bytes = ByteArray.create(0)
	for index in 0 upto count 'eachByte'
		bytes.push(((try index * 7 + 3 otherwise panic("out of range")) and 0xFF) as Byte)
	end 'eachByte'
	return bytes
end 'patterned'

function report(id String, keyHex String, counter AesCounter, count Count)
	let aes = try Aes.create(fromHex(keyHex)) otherwise panic("the key is valid")
	let output = try aes.xorKeyStream(fromHex("f0f1f2f3f4f5f6f7f8f9fafb"), counter: counter, data: patterned(count)) otherwise panic("the stream fits the counter")
	print("{id}-{count} [{toHex(output)}]\n")
end 'report'

function main() returns ExitCode
	let k128 = "2b7e151628aed2a6abf7158809cf4f3c"
	let k192 = "8e73b0f7da0e6452c810f32b809079e562f8ead2522c6b7b"
	let k256 = "603deb1015ca71be2b73aef0857d77811f352c073b6108d72d9810a30914dff4"
	for count in [0, 1, 7, 8, 9, 15, 16, 17, 23, 24, 25, 31, 32, 33, 39, 40, 41, 47, 48] 'wrapCounts'
		report("wrap", keyHex: k128, counter: 4294967293, count: count)
	end 'wrapCounts'
	for count in [55, 56, 57, 63, 64, 65, 71, 72, 73, 79, 80, 127, 128, 129, 130, 136] 'carryCounts'
		report("carry", keyHex: k128, counter: 65530, count: count)
	end 'carryCounts'
	for count in [129, 144] 'lastCounts'
		report("last192", keyHex: k192, counter: 4294967287, count: count)
	end 'lastCounts'
	for count in [65, 120] 'batchCounts'
		report("batch256", keyHex: k256, counter: 255, count: count)
	end 'batchCounts'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
wrap-0 []
wrap-1 [61]
wrap-7 [618b49cdf23c96]
wrap-8 [618b49cdf23c9650]
wrap-9 [618b49cdf23c965014]
wrap-15 [618b49cdf23c965014053d77795a3f]
wrap-16 [618b49cdf23c965014053d77795a3f84]
wrap-17 [618b49cdf23c965014053d77795a3f845c]
wrap-23 [618b49cdf23c965014053d77795a3f845c274c19a282b1]
wrap-24 [618b49cdf23c965014053d77795a3f845c274c19a282b199]
wrap-25 [618b49cdf23c965014053d77795a3f845c274c19a282b199ec]
wrap-31 [618b49cdf23c965014053d77795a3f845c274c19a282b199ecab92811639f6]
wrap-32 [618b49cdf23c965014053d77795a3f845c274c19a282b199ecab92811639f699]
wrap-33 [618b49cdf23c965014053d77795a3f845c274c19a282b199ecab92811639f699df]
wrap-39 [618b49cdf23c965014053d77795a3f845c274c19a282b199ecab92811639f699df0b917b9fde36]
wrap-40 [618b49cdf23c965014053d77795a3f845c274c19a282b199ecab92811639f699df0b917b9fde36e7]
wrap-41 [618b49cdf23c965014053d77795a3f845c274c19a282b199ecab92811639f699df0b917b9fde36e763]
wrap-47 [618b49cdf23c965014053d77795a3f845c274c19a282b199ecab92811639f699df0b917b9fde36e763884630385fc7]
wrap-48 [618b49cdf23c965014053d77795a3f845c274c19a282b199ecab92811639f699df0b917b9fde36e763884630385fc78e]
carry-55 [10280baea4527e796a3a82438bf17868f51f7dcaf8f96f0d0ba65c8d647a1e15dc9a1cea6e932105d611157beba591e65655ab99326580]
carry-56 [10280baea4527e796a3a82438bf17868f51f7dcaf8f96f0d0ba65c8d647a1e15dc9a1cea6e932105d611157beba591e65655ab99326580ca]
carry-57 [10280baea4527e796a3a82438bf17868f51f7dcaf8f96f0d0ba65c8d647a1e15dc9a1cea6e932105d611157beba591e65655ab99326580caef]
carry-63 [10280baea4527e796a3a82438bf17868f51f7dcaf8f96f0d0ba65c8d647a1e15dc9a1cea6e932105d611157beba591e65655ab99326580caef1738d611d72f]
carry-64 [10280baea4527e796a3a82438bf17868f51f7dcaf8f96f0d0ba65c8d647a1e15dc9a1cea6e932105d611157beba591e65655ab99326580caef1738d611d72f6c]
carry-65 [10280baea4527e796a3a82438bf17868f51f7dcaf8f96f0d0ba65c8d647a1e15dc9a1cea6e932105d611157beba591e65655ab99326580caef1738d611d72f6c2b]
carry-71 [10280baea4527e796a3a82438bf17868f51f7dcaf8f96f0d0ba65c8d647a1e15dc9a1cea6e932105d611157beba591e65655ab99326580caef1738d611d72f6c2bfd19814e160e]
carry-72 [10280baea4527e796a3a82438bf17868f51f7dcaf8f96f0d0ba65c8d647a1e15dc9a1cea6e932105d611157beba591e65655ab99326580caef1738d611d72f6c2bfd19814e160e53]
carry-73 [10280baea4527e796a3a82438bf17868f51f7dcaf8f96f0d0ba65c8d647a1e15dc9a1cea6e932105d611157beba591e65655ab99326580caef1738d611d72f6c2bfd19814e160e533c]
carry-79 [10280baea4527e796a3a82438bf17868f51f7dcaf8f96f0d0ba65c8d647a1e15dc9a1cea6e932105d611157beba591e65655ab99326580caef1738d611d72f6c2bfd19814e160e533c828694ed399d]
carry-80 [10280baea4527e796a3a82438bf17868f51f7dcaf8f96f0d0ba65c8d647a1e15dc9a1cea6e932105d611157beba591e65655ab99326580caef1738d611d72f6c2bfd19814e160e533c828694ed399d90]
carry-127 [10280baea4527e796a3a82438bf17868f51f7dcaf8f96f0d0ba65c8d647a1e15dc9a1cea6e932105d611157beba591e65655ab99326580caef1738d611d72f6c2bfd19814e160e533c828694ed399d900daf6140341a64ed94d872c4d43c405802cae0e26b044583e265009e09cc18a479c32b44aa9bbb6afe6a2ef5a2a625]
carry-128 [10280baea4527e796a3a82438bf17868f51f7dcaf8f96f0d0ba65c8d647a1e15dc9a1cea6e932105d611157beba591e65655ab99326580caef1738d611d72f6c2bfd19814e160e533c828694ed399d900daf6140341a64ed94d872c4d43c405802cae0e26b044583e265009e09cc18a479c32b44aa9bbb6afe6a2ef5a2a625b4]
carry-129 [10280baea4527e796a3a82438bf17868f51f7dcaf8f96f0d0ba65c8d647a1e15dc9a1cea6e932105d611157beba591e65655ab99326580caef1738d611d72f6c2bfd19814e160e533c828694ed399d900daf6140341a64ed94d872c4d43c405802cae0e26b044583e265009e09cc18a479c32b44aa9bbb6afe6a2ef5a2a625b461]
carry-130 [10280baea4527e796a3a82438bf17868f51f7dcaf8f96f0d0ba65c8d647a1e15dc9a1cea6e932105d611157beba591e65655ab99326580caef1738d611d72f6c2bfd19814e160e533c828694ed399d900daf6140341a64ed94d872c4d43c405802cae0e26b044583e265009e09cc18a479c32b44aa9bbb6afe6a2ef5a2a625b461b4]
carry-136 [10280baea4527e796a3a82438bf17868f51f7dcaf8f96f0d0ba65c8d647a1e15dc9a1cea6e932105d611157beba591e65655ab99326580caef1738d611d72f6c2bfd19814e160e533c828694ed399d900daf6140341a64ed94d872c4d43c405802cae0e26b044583e265009e09cc18a479c32b44aa9bbb6afe6a2ef5a2a625b461b41636d6ebdafa]
last192-129 [0e68583d3b6afe777e84fea4986fd0fc7321da6f6290dbc93f955330b66365b80254706145f877306b8560d26a1596591ded385c2190ffc710f78a2e599c6bd0a1ad51cd2da1bb34d6aa96afa50f89b260eee85e0d0e018ed8c44c6c2a5ccfe4d3cbceb3649a1bf366c65a95d2da1100c74ee2370ee19817af3507756f638349bf]
last192-144 [0e68583d3b6afe777e84fea4986fd0fc7321da6f6290dbc93f955330b66365b80254706145f877306b8560d26a1596591ded385c2190ffc710f78a2e599c6bd0a1ad51cd2da1bb34d6aa96afa50f89b260eee85e0d0e018ed8c44c6c2a5ccfe4d3cbceb3649a1bf366c65a95d2da1100c74ee2370ee19817af3507756f638349bf78523f9dd6dfb24e9c1a24b002ab40]
batch256-65 [e012423e47bb46046c37c083b4e9e54100f14b10b623f13f2383cbddc355bb3de6941bd8486943a5a8db7fb6fddc975a5830d29134cc3f85535435de085ff4667b]
batch256-120 [e012423e47bb46046c37c083b4e9e54100f14b10b623f13f2383cbddc355bb3de6941bd8486943a5a8db7fb6fddc975a5830d29134cc3f85535435de085ff4667bf56ac12fb587add9f344bf3a7597c7a9fd4b4baca1a379b39df0d8f044336fe57a01060bb17698d8d1df1ddc6c0e90f8952779be11fd0c]
```

<!-- test: aes.the-bitsliced-software-path-matches-aes -->
<!-- tier: stdlib -->
`Aes` forwards to `AesBitsliced`. Driven directly, the software path answers the FIPS 197 appendix C vectors, undoes
them, produces the counter-mode key stream `Aes.xorKeyStream` produces, and refuses what `Aes` refuses. It stays
tested on a host whose `Aes` will one day take the hardware path.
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

function blockVector(keyHex String, expectedHex String)
	let software = try AesBitsliced.create(fromHex(keyHex)) otherwise panic("the key is valid")
	let plain = fromHex("00112233445566778899aabbccddeeff")
	let sealed = try software.cryptBlock(plain, direction: AesDirection.encrypt) otherwise panic("the block is 16 bytes")
	let opened = try software.cryptBlock(sealed, direction: AesDirection.decrypt) otherwise panic("the block is 16 bytes")
	var into = ByteArray.create(0)
	try software.cryptBlockInto(plain, output: into, at: 2, direction: AesDirection.encrypt) otherwise panic("the block is 16 bytes")
	var intoOpened = fromHex("ff")
	try software.cryptBlockInto(sealed, output: intoOpened, at: 0, direction: AesDirection.decrypt) otherwise panic("the block is 16 bytes")
	print("{toHex(sealed) == expectedHex} {toHex(opened) == toHex(plain)} {toHex(into) == "0000{expectedHex}"} {toHex(intoOpened) == toHex(plain)}\n")
end 'blockVector'

function errorName(failure AesError) returns String
	return match failure 'name'
		invalidKeyLength gives "invalidKeyLength"
		invalidBlockLength gives "invalidBlockLength"
	end 'name'
end 'errorName'

function keyRefusal(key ByteArray) returns String
	let software = try AesBitsliced.create(key) otherwise (failure) 'refused'
		return errorName(failure)
	end 'refused'
	let sealed = try software.cryptBlock(fromHex("00112233445566778899aabbccddeeff"), direction: AesDirection.encrypt) otherwise (failure) 'blockRefused'
		return errorName(failure)
	end 'blockRefused'
	return "created {toHex(sealed)}"
end 'keyRefusal'

function blockRefusal(software AesBitsliced) returns String
	let sealed = try software.cryptBlock(fromHex("00"), direction: AesDirection.encrypt) otherwise (failure) 'refused'
		return errorName(failure)
	end 'refused'
	return toHex(sealed)
end 'blockRefusal'

function main() returns ExitCode
	blockVector("000102030405060708090a0b0c0d0e0f", expectedHex: "69c4e0d86a7b0430d8cdb78070b4c55a")
	blockVector("000102030405060708090a0b0c0d0e0f1011121314151617", expectedHex: "dda97ca4864cdfe06eaf70a0ec0d7191")
	blockVector("000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f", expectedHex: "8ea2b7ca516745bfeafc49904b496089")
	let key = fromHex("2b7e151628aed2a6abf7158809cf4f3c")
	let nonce = fromHex("f0f1f2f3f4f5f6f7f8f9fafb")
	let software = try AesBitsliced.create(key) otherwise panic("the key is valid")
	let aes = try Aes.create(key) otherwise panic("the key is valid")
	var data = ByteArray.create(0)
	for position in 0 upto 133 'eachByte'
		data.push(((position * 7 + 3) and 0xFF) as Byte)
	end 'eachByte'
	let throughSoftware = try software.xorKeyStream(nonce, counter: 0xFFFFFFF0, data: data) otherwise panic("the nonce is 12 bytes")
	let throughAes = try aes.xorKeyStream(nonce, counter: 0xFFFFFFF0, data: data) otherwise panic("the nonce is 12 bytes")
	print("{toHex(throughSoftware) == toHex(throughAes)}\n")
	var pastMaskSoftware = ByteArray.create(0)
	var pastMaskAes = ByteArray.create(0)
	pastMaskSoftware.reserve(data.count())
	pastMaskAes.reserve(data.count())
	let (softwareLow, softwareHigh) = try software.xorKeyStreamPastFirstBlock(nonce, counter: 1, data: data, output: pastMaskSoftware) otherwise panic("the nonce is 12 bytes")
	let (aesLow, aesHigh) = try aes.xorKeyStreamPastFirstBlock(nonce, counter: 1, data: data, output: pastMaskAes) otherwise panic("the nonce is 12 bytes")
	print("{toHex(pastMaskSoftware) == toHex(pastMaskAes)} {softwareLow == aesLow and softwareHigh == aesHigh}\n")
	print("{keyRefusal(fromHex("00"))} {blockRefusal(software)}\n")
	return 0
end 'main'
```
```stdout
true true true true
true true true true
true true true true
true
true true
invalidKeyLength invalidBlockLength
```
```exitcode
0
```

<!-- test: aes.block-calls-write-into-a-caller-owned-array -->
`encryptBlockInto` and `decryptBlockInto` write the 16 bytes of the cipher of `block` into `output` from `at` and leave
every other byte of `output` as it was: the FIPS 197 appendix C vectors land in the middle of a longer array, undo
through the same call, run in place over the block itself, and grow an array that is too short, zero-filling any gap.
A block of another length is refused and leaves `output` alone.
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

function filler(count Count) returns ByteArray
	var bytes = ByteArray.create(0)
	for _ in 0 upto count 'eachByte'
		bytes.push(0x5A)
	end 'eachByte'
	return bytes
end 'filler'

function vector(keyHex String, expectedHex String)
	let aes = try Aes.create(fromHex(keyHex)) otherwise panic("the key is valid")
	let plain = fromHex("00112233445566778899aabbccddeeff")
	let expected = fromHex(expectedHex)
	var middle = filler(40)
	try aes.encryptBlockInto(plain, output: middle, at: 11) otherwise panic("the block is 16 bytes")
	let framed = "{toHex(filler(11))}{expectedHex}{toHex(filler(13))}"
	var opened = filler(20)
	try aes.decryptBlockInto(expected, output: opened, at: 2) otherwise panic("the block is 16 bytes")
	let restored = "{toHex(filler(2))}00112233445566778899aabbccddeeff{toHex(filler(2))}"
	var inPlace = plain.clone()
	try aes.encryptBlockInto(inPlace.clone(), output: inPlace, at: 0) otherwise panic("the block is 16 bytes")
	try aes.decryptBlockInto(inPlace.clone(), output: inPlace, at: 0) otherwise panic("the block is 16 bytes")
	var grown = filler(3)
	try aes.encryptBlockInto(plain, output: grown, at: 6) otherwise panic("the block is 16 bytes")
	let gap = "{toHex(filler(3))}000000{expectedHex}"
	print("{toHex(middle) == framed} {toHex(opened) == restored} {toHex(inPlace) == toHex(plain)} {toHex(grown) == gap}\n")
end 'vector'

function main() returns ExitCode
	vector("000102030405060708090a0b0c0d0e0f", expectedHex: "69c4e0d86a7b0430d8cdb78070b4c55a")
	vector("000102030405060708090a0b0c0d0e0f1011121314151617", expectedHex: "dda97ca4864cdfe06eaf70a0ec0d7191")
	vector("000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f", expectedHex: "8ea2b7ca516745bfeafc49904b496089")
	let aes = try Aes.create(fromHex("000102030405060708090a0b0c0d0e0f")) otherwise panic("the key is valid")
	var untouched = filler(20)
	var refusals = ""
	try aes.encryptBlockInto(fromHex("00112233"), output: untouched, at: 1) otherwise (failure) 'encryptRefused'
		match failure 'reason'
			invalidKeyLength then refusals = "{refusals}key "
			invalidBlockLength then refusals = "{refusals}block "
		end 'reason'
	end 'encryptRefused'
	try aes.decryptBlockInto(fromHex("00112233"), output: untouched, at: 1) otherwise (failure) 'decryptRefused'
		match failure 'reason'
			invalidKeyLength then refusals = "{refusals}key "
			invalidBlockLength then refusals = "{refusals}block "
		end 'reason'
	end 'decryptRefused'
	print("{refusals}{toHex(untouched) == toHex(filler(20))}\n")
	return 0
end 'main'
```
```stdout
true true true true
true true true true
true true true true
block block true
```
```exitcode
0
```

<!-- test: aes.block-calls-grow-an-output-by-exactly-the-bytes-it-lacks -->
<!-- tier: stdlib -->
A block written at index 5 needs the output to reach 21 bytes. An output of 20 bytes is one short and grows to 21; one of 21 holds the block exactly and stays 21; one of 22 holds it with a byte to spare and stays 22. `Aes` (the hardware cipher where the host has one) and `AesBitsliced` answer alike, in both directions.
```maxon
function filler(count Count) returns ByteArray
	var bytes = ByteArray.create(0)
	for _ in 0 upto count 'eachByte'
		bytes.push(0x5A)
	end 'eachByte'
	return bytes
end 'filler'

function lengthThroughAes(aes Aes, size Count, opening bool) returns Count
	var output = filler(size)
	if opening 'open'
		try aes.decryptBlockInto(filler(16), output: output, at: 5) otherwise panic("the block is 16 bytes")
	end 'open' else 'seal'
		try aes.encryptBlockInto(filler(16), output: output, at: 5) otherwise panic("the block is 16 bytes")
	end 'seal'
	return output.count()
end 'lengthThroughAes'

function lengthThroughBitsliced(cipher AesBitsliced, size Count, direction AesDirection) returns Count
	var output = filler(size)
	try cipher.cryptBlockInto(filler(16), output: output, at: 5, direction: direction) otherwise panic("the block is 16 bytes")
	return output.count()
end 'lengthThroughBitsliced'

function main() returns ExitCode
	let key = filler(16)
	let aes = try Aes.create(key) otherwise panic("the key is valid")
	let software = try AesBitsliced.create(key) otherwise panic("the key is valid")
	for size in 20 to 22 'eachSize'
		print("{size} {lengthThroughAes(aes, size: size, opening: false)} {lengthThroughAes(aes, size: size, opening: true)} {lengthThroughBitsliced(software, size: size, direction: AesDirection.encrypt)} {lengthThroughBitsliced(software, size: size, direction: AesDirection.decrypt)}\n")
	end 'eachSize'
	return 0
end 'main'
```
```stdout
20 21 21 21 21
21 21 21 21 21
22 22 22 22 22
```
```exitcode
0
```

<!-- test: aes.a-discarded-block-or-key-stream-result-is-refused-on-every-target -->
`Aes.encryptBlock`, `Aes.decryptBlock` and `Aes.xorKeyStream` write only the array they create, so they are pure on every
target, the hardware ones included: discarding a result is E3064 whether the host has AES instructions or not.
```maxon
function main() returns ExitCode
	var key = ByteArray.create(0)
	key.resize(16)
	var nonce = ByteArray.create(0)
	nonce.resize(12)
	let aes = try Aes.create(key) otherwise panic("the key is valid")
	_ = try aes.encryptBlock(key) otherwise panic("the block is 16 bytes")
	_ = try aes.decryptBlock(key) otherwise panic("the block is 16 bytes")
	_ = try aes.xorKeyStream(nonce, counter: 1, data: key) otherwise panic("the nonce is 12 bytes")
	return 0
end 'main'
```
```maxoncstderr
error E3064: <fragment>:8:2: result of pure function 'Aes.encryptBlock' must be used
error E3064: <fragment>:9:2: result of pure function 'Aes.decryptBlock' must be used
error E3064: <fragment>:10:2: result of pure function 'Aes.xorKeyStream' must be used
```

<!-- test: aes.a-call-that-writes-a-caller-buffer-stays-impure-on-every-target -->
`Aes.encryptBlockInto` writes the array its caller hands it, so a function that passes its own `output` parameter on is
impure on every target: discarding that function's result with `_ =` is not E3064, whether the host has AES instructions
or not.
```maxon
function encryptedCount(aes Aes, block ByteArray, mutates output ByteArray) returns Count
	try aes.encryptBlockInto(block, output: output, at: 0) otherwise panic("the block is 16 bytes")
	return output.count()
end 'encryptedCount'

function main() returns ExitCode
	var key = ByteArray.create(0)
	key.resize(16)
	var block = ByteArray.create(0)
	block.resize(16)
	var output = ByteArray.create(0)
	let aes = try Aes.create(key) otherwise panic("the key is valid")
	_ = encryptedCount(aes, block: block, output: output)
	print("{try output.get(0) otherwise 0}\n")
	return 0
end 'main'
```
```stdout
102
```
```exitcode
0
```

<!-- test: aes.hardware-key-setup-allocates-the-schedule-and-the-cipher-and-no-backing-box -->
<!-- unsupported-targets: wasm32-wasi -->
On a host with AES instructions the key schedule of a 128-bit key is a fixed array of 352 bytes, held in `AesBacking`, a
union of one record per implementation, which is a word and no box. So `Aes.create` allocates the schedule, whose 352
bytes are past the 232 a box holds its buffer in and so are a box and a buffer, and the `Aes` record: three allocations
after the 16-byte key. **A fourth is a box for `AesBacking`.**
```maxon
function main() returns ExitCode
	let key = ByteArray.create(16)
	let allocsBefore = HeapStats.threadAllocations()
	let aes = try Aes.create(key) otherwise panic("the key is valid")
	let allocs = try HeapStats.threadAllocations() - allocsBefore otherwise panic("a counter falls")
	let out = try aes.encryptBlock(ByteArray.create(16)) otherwise panic("the block is valid")
	if out.count() != 16 'cipher'
		return 1
	end 'cipher'
	if allocs != 3 'allocs'
		return 2
	end 'allocs'
	return 0
end 'main'
```
```exitcode
0
```
