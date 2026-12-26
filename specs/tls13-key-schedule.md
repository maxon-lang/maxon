---
feature: tls13-key-schedule
status: stable
keywords: [tls13-key-schedule, Tls13KeySchedule, Tls13CipherSuite, Tls13Secrets, Tls13TrafficKeys, Tls13KeyScheduleError, key schedule, hkdf, rfc8446, rfc8448, tls, crypto]
category: crypto
---

# `Tls13KeySchedule` — the TLS 1.3 key schedule

## Documentation

`Tls13KeySchedule` is the key schedule of RFC 8446 section 7 for a full (EC)DHE handshake without a
pre-shared key. A `Tls13CipherSuite` (`aes128GcmSha256`, `aes256GcmSha384` or `chaCha20Poly1305Sha256`, with the
code points 0x1301 to 0x1303 as raw values) selects the hash and the AEAD key size, so no function takes a
suite name that could be wrong.

| Call | Meaning |
|---|---|
| `Tls13KeySchedule.expandLabel(suite, secret: s, label: l, context: c, length: n)` | `HKDF-Expand-Label`: `n` bytes, the label without its `"tls13 "` prefix |
| `Tls13KeySchedule.deriveSecret(suite, secret: s, label: l, transcriptHash: h)` | `Derive-Secret` given the transcript hash, as many bytes as the hash |
| `Tls13KeySchedule.transcriptHash(suite, messages: m)` | the hash of the handshake messages, each with its 4-byte header |
| `Tls13KeySchedule.messageHash(suite, clientHello: m)` | the synthetic `message_hash` message that replaces the first ClientHello after a HelloRetryRequest |
| `Tls13KeySchedule.keySchedule(suite, sharedSecret: z, helloHash: h1, serverFinishedHash: h2)` | a `Tls13Secrets`: the early, handshake and master secrets, the four traffic secrets and the exporter master secret |
| `Tls13KeySchedule.trafficKeys(suite, trafficSecret: s)` | a `Tls13TrafficKeys`: the AEAD `key()` and the 12-byte `iv()` |
| `Tls13KeySchedule.finishedVerifyData(suite, baseKey: k, transcriptHash: h)` | the `verify_data` of a Finished message |
| `Tls13KeySchedule.nextApplicationTrafficSecret(suite, secret: s)` | the KeyUpdate step `application_traffic_secret_N+1` |

Every secret and hash is as long as the suite's hash (32 or 48 bytes). A call throws a
`Tls13KeyScheduleError`, and the first check that fails decides it: a secret of the wrong length is
`invalidSecretLength`, a label that is empty, longer than 249 bytes or not printable ASCII is `invalidLabel`, a
context over 255 bytes is `contextTooLong`, a length over 255 times the hash's is `outputTooLong`, a transcript
hash of the wrong length is `invalidTranscriptHashLength`, and an empty (EC)DHE shared secret is
`invalidSharedSecretLength`. `transcriptHash` and `messageHash` cannot fail.

`specs/canra-tls.md` holds these calls to the canra `tls13-key-schedule` vectors. The case here holds what no vector
does: the compiler refuses a TLS 1.2 suite.

## Tests

<!-- test: tls13-key-schedule.a-tls12-suite-is-refused -->
<!-- tier: stdlib/net/tls -->
A TLS 1.2 suite is not a `Tls13CipherSuite`: the compiler refuses it, so no call can name a suite the TLS 1.3 key schedule does not define.
```maxon
function main() returns ExitCode
	var secret = ByteArray.create(0)
	secret.resize(32)
	let keys = try Tls13KeySchedule.trafficKeys(Tls12CipherSuite.ecdheRsaAes128GcmSha256, trafficSecret: secret) otherwise return 1
	print("{keys.key.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/tls13-key-schedule/tls13-key-schedule.a-tls12-suite-is-refused.maxon:5:34: argument type mismatch for 'suite': expected 'Tls13CipherSuite', got 'Tls12CipherSuite'
```
