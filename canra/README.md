# Canra specs

Language-agnostic specifications of the stdlib primitives, in the [Canra](https://canra.dev) format: one
`<name>/<name>.spec.md` per primitive, with TOML front matter and JSONL test vectors. The format and its
content rules are Canra's `CONTRIBUTING.md`; every file here is ASCII only and carries no HTML comments.

Each spec is written before the Maxon implementation, from the published vectors of its governing standard.
The `specs/` cases for that stdlib module pin the same vectors, so the stdlib is a verified implementation
of the spec here.

| Spec | Stdlib | Maxon cases |
|---|---|---|
| `sha-2` | `stdlib/Sha2.maxon` | `specs/sha2.md` |
| `hmac` | `stdlib/Hmac.maxon`, `stdlib/Hkdf.maxon` | `specs/hmac.md`, `specs/hkdf.md` |
| `base64` | `stdlib/Base64.maxon` | `specs/base64.md` |
| `pem` | `stdlib/Pem.maxon` | `specs/pem.md` |
| `secure-random-bytes` | `stdlib/Random.maxon` | `specs/random.md` |
| `aes` | `stdlib/helpers/crypto/Aes.maxon`, `stdlib/helpers/crypto/AesBitsliced.maxon`, `stdlib/AesGcm.maxon` | `specs/aes.md`, `specs/aes-gcm.md` |
| `chacha20-poly1305` | `stdlib/helpers/crypto/ChaCha20.maxon`, `stdlib/helpers/crypto/Poly1305.maxon`, `stdlib/ChaCha20Poly1305.maxon` | `specs/chacha20.md`, `specs/poly1305.md`, `specs/chacha20-poly1305.md` |
| `x25519` | `stdlib/Curve25519.maxon` | `specs/x25519.md` |
| `ed25519` | `stdlib/Curve25519.maxon` | `specs/ed25519.md` |
| `ecdh` | `stdlib/NistCurves.maxon` | `specs/ecdh.md` |
| `ecdsa` | `stdlib/NistCurves.maxon` | `specs/ecdsa.md` |
| `rsa` | `stdlib/Rsa.maxon` | `specs/rsa.md` |
| `x509` | `stdlib/X509.maxon` | `specs/x509.md` |
| `tls` | `stdlib/helpers/tls/Tls13KeySchedule.maxon`, `stdlib/helpers/tls/Tls12Prf.maxon`, `stdlib/helpers/tls/TlsRecordProtection.maxon`, `stdlib/helpers/tls/TlsHandshakeMessage.maxon`, `stdlib/helpers/tls/TlsClientHandshake.maxon`, `stdlib/helpers/tls/TlsServerHandshake.maxon`, `stdlib/helpers/tls/Tls12ClientFlow.maxon`, `stdlib/helpers/tls/Tls12ServerFlow.maxon` | `specs/tls13-key-schedule.md`, `specs/tls12-prf.md`, `specs/tls-record.md`, `specs/tls-handshake-codec.md`, `specs/tls-handshake.md`, `specs/tls-handshake-negotiation.md`, `specs/tls-handshake-server.md`, `specs/tls12-handshake.md`, `specs/tls12-handshake-server.md` |
