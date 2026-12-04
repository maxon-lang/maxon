// Package tlscert holds the test certificate and key that bench/crypto/tlsloopback.maxon and tlshandshakes.maxon use: an
// ECDSA P-256 certificate for localhost, so Go's side and minimaxon's present the same identity.
package tlscert

import (
	"crypto/tls"
	"crypto/x509"
)

const certificatePem = `-----BEGIN CERTIFICATE-----
MIIBkzCCATmgAwIBAgIUUX5yjTL3RSZtOlG/Yq7GT8tLxE0wCgYIKoZIzj0EAwIw
FDESMBAGA1UEAwwJbG9jYWxob3N0MB4XDTI2MTEyOTIzNDQwMFoXDTM2MTEyNjIz
NDQwMFowFDESMBAGA1UEAwwJbG9jYWxob3N0MFkwEwYHKoZIzj0CAQYIKoZIzj0D
AQcDQgAE2Qcu+yuZrVuUFtwWqqbnCRS2H8GnZ66X8msbq0y0rvmKxABwKsjFdsvS
Bd6i2Yjt/lX0nxJCbdTwArEZz/A1xKNpMGcwHQYDVR0OBBYEFGKkvqLUj1wk2Ux2
kYqxKJDzEcjBMB8GA1UdIwQYMBaAFGKkvqLUj1wk2Ux2kYqxKJDzEcjBMA8GA1Ud
EwEB/wQFMAMBAf8wFAYDVR0RBA0wC4IJbG9jYWxob3N0MAoGCCqGSM49BAMCA0gA
MEUCIGiwHUVtv/fClWLaZy+CRmfnOjKgvhTj8QDCGIrc83RNAiEAxttY7HZRGnRZ
CVLt9PLC0mWuP874+vTlvYIaG4ZGJDo=
-----END CERTIFICATE-----
`

const keyPem = `-----BEGIN PRIVATE KEY-----
MIGHAgEAMBMGByqGSM49AgEGCCqGSM49AwEHBG0wawIBAQQgH4xmdjJfSf2hrFQA
EdZTnRRgs1RryC+4qNlGvMb/yR2hRANCAATZBy77K5mtW5QW3BaqpucJFLYfwadn
rpfyaxurTLSu+YrEAHAqyMV2y9IF3qLZiO3+VfSfEkJt1PACsRnP8DXE
-----END PRIVATE KEY-----
`

// Pair is the server's identity and a pool that trusts it.
func Pair() (tls.Certificate, *x509.CertPool) {
	identity, err := tls.X509KeyPair([]byte(certificatePem), []byte(keyPem))
	if err != nil {
		panic(err)
	}
	pool := x509.NewCertPool()
	if !pool.AppendCertsFromPEM([]byte(certificatePem)) {
		panic("tlscert: the certificate does not parse")
	}
	return identity, pool
}
