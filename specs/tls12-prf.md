---
feature: tls12-prf
status: stable
keywords: [tls12-prf, Tls12Prf, Tls12CipherSuite, Tls12KeyBlock, Tls12Sender, Tls12PrfError, prf, master secret, extended master secret, key block, rfc5246, rfc7627, tls, crypto]
category: crypto
---

# `Tls12Prf` — the TLS 1.2 PRF and the keys derived with it

## Documentation

`Tls12Prf` is the pseudorandom function of RFC 5246 section 5 with HMAC-SHA-256 or HMAC-SHA-384, and the
derivations built on it for the ECDHE suites with AEAD ciphers. A `Tls12CipherSuite` (the six suites of
RFC 5288 and RFC 7905, with the code points 0xC02B to 0xCCA9 as raw values) selects the PRF hash and the key
and IV sizes.

| Call | Meaning |
|---|---|
| `Tls12Prf.prf(hash, secret: s, label: l, seed: d, length: n)` | `n` bytes of `P_hash(s, l ‖ d)`; `hash` is `sha256` or `sha384` |
| `Tls12Prf.masterSecret(suite, preMasterSecret: p, clientRandom: c, serverRandom: s)` | the 48-byte master secret of RFC 5246 section 8.1 |
| `Tls12Prf.extendedMasterSecret(suite, preMasterSecret: p, sessionHash: h)` | the 48-byte master secret of RFC 7627, bound to the session hash |
| `Tls12Prf.keyBlock(suite, masterSecret: m, clientRandom: c, serverRandom: s)` | a `Tls12KeyBlock`: the client and server write keys and implicit IVs (server random first in the seed) |
| `Tls12Prf.finishedVerifyData(suite, masterSecret: m, sender: x, handshakeHash: h)` | the 12-byte `verify_data` of the `Tls12Sender`'s Finished message |
| `Tls12Prf.handshakeHash(suite, messages: m)` | the PRF hash of the handshake messages, each with its 4-byte header |

A call throws a `Tls12PrfError`, and the first check that fails decides it: `unsupportedAlgorithm` for a `prf`
hash other than SHA-256 and SHA-384, `invalidLabel` for an empty or non-printable-ASCII `prf` label,
`invalidPreMasterSecretLength` for an empty pre-master secret, `invalidRandomLength` for a random that is not 32
bytes, `invalidSessionHashLength` and `invalidHandshakeHashLength` for a hash of another length than the
suite's, and `invalidMasterSecretLength` for a master secret that is not 48 bytes. `handshakeHash` cannot fail.

`specs/canra-tls.md` holds these calls to the canra `tls12-prf` vectors. The case here holds what no vector does: the
compiler refuses a TLS 1.3 suite.

## Tests

<!-- test: tls12-prf.a-tls13-suite-is-refused -->
<!-- tier: stdlib/net/tls -->
A TLS 1.3 suite is not a `Tls12CipherSuite`: the compiler refuses the call, so no call can name a suite the TLS 1.2 PRF does not define.
```maxon
function main() returns ExitCode
	var secret = ByteArray.create(0)
	secret.resize(48)
	let master = try Tls12Prf.extendedMasterSecret(Tls13CipherSuite.aes128GcmSha256, preMasterSecret: secret, sessionHash: secret) otherwise return 1
	print("{master.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/tls12-prf/tls12-prf.a-tls13-suite-is-refused.maxon:5:28: argument type mismatch for 'suite': expected 'Tls12CipherSuite', got 'Tls13CipherSuite'
```
