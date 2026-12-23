# Canra specs

Language-agnostic specifications of the stdlib primitives, in the [Canra](https://canra.dev) format: one
`<name>/<name>.spec.md` per primitive, with TOML front matter and JSONL test vectors. The format and its
content rules are Canra's `CONTRIBUTING.md`; every file here is ASCII only and carries no HTML comments.

Each spec is written before the Maxon implementation, from the published vectors of its governing standard.
The `specs/` cases of a module pin vectors of its spec:

- every vector of `aes`, `base64`, `chacha20-poly1305`, `ecdsa`, `ed25519`, `rsa`, `secure-random-bytes`, `sha-2`
  and `x25519`;
- every vector of `hmac` but the refusals of an algorithm name, which `HashAlgorithm` cannot spell, and every vector
  of `pem` but `decode-017`;
- a part of `ecdh`, `tls` and `x509`. `ecdh` specifies P-256, P-384 and P-521, and the library's ECDH is P-256;
  `tls` and `x509` hold vectors that no case pins.

| Spec | Stdlib | Maxon cases |
|---|---|---|
| `sha-2` | `stdlib/crypto/sha2/Sha2.maxon` | `specs/sha2.md` |
| `hmac` | `stdlib/crypto/sha2/Hmac.maxon`, `stdlib/crypto/sha2/Hkdf.maxon` | `specs/hmac.md`, `specs/hkdf.md` |
| `base64` | `stdlib/text/base64/Base64.maxon` | `specs/base64.md` |
| `pem` | `stdlib/crypto/pem/Pem.maxon` | `specs/pem.md` |
| `secure-random-bytes` | `stdlib/crypto/random/Random.maxon` | `specs/random.md` |
| `aes` | `stdlib/crypto/aes/Aes.maxon`, `stdlib/crypto/aes/AesBitsliced.maxon`, `stdlib/crypto/aes/AesGcm.maxon` | `specs/aes.md`, `specs/aes-gcm.md` |
| `chacha20-poly1305` | `stdlib/crypto/chacha/ChaCha20.maxon`, `stdlib/crypto/poly1305/Poly1305.maxon`, `stdlib/crypto/poly1305/ChaCha20Poly1305.maxon` | `specs/chacha20.md`, `specs/poly1305.md`, `specs/chacha20-poly1305.md` |
| `x25519` | `stdlib/crypto/curves/Curve25519.maxon` | `specs/x25519.md` |
| `ed25519` | `stdlib/crypto/curves/Curve25519.maxon` | `specs/ed25519.md` |
| `ecdh` | `stdlib/crypto/curves/NistCurves.maxon` | `specs/ecdh.md` |
| `ecdsa` | `stdlib/crypto/curves/NistCurves.maxon` | `specs/ecdsa.md` |
| `rsa` | `stdlib/crypto/rsa/Rsa.maxon` | `specs/rsa.md` |
| `x509` | `stdlib/crypto/x509/X509.maxon` | `specs/x509.md` |
| `tls` | `stdlib/net/tls/Tls13KeySchedule.maxon`, `stdlib/net/tls/Tls12Prf.maxon`, `stdlib/net/tls/TlsRecordProtection.maxon`, `stdlib/net/tls/TlsHandshakeMessage.maxon`, `stdlib/net/tls/TlsClientHandshake.maxon`, `stdlib/net/tls/TlsServerHandshake.maxon`, `stdlib/net/tls/Tls12ClientFlow.maxon`, `stdlib/net/tls/Tls12ServerFlow.maxon` | `specs/tls13-key-schedule.md`, `specs/tls12-prf.md`, `specs/tls-record.md`, `specs/tls-handshake-codec.md`, `specs/tls-handshake.md`, `specs/tls-handshake-negotiation.md`, `specs/tls-handshake-server.md`, `specs/tls12-handshake.md`, `specs/tls12-handshake-server.md` |
