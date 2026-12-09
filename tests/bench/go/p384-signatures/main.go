// P-384 ECDSA with one key, signatures and then verifications: the Go counterpart of tests/bench/p384-signatures.maxon.
// Go's signatures take a hedged random nonce where Maxon's are RFC 6979's, so each signature differs from Maxon's, and
// only the count of those that verify is the checksum.
package main

import (
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/sha512"
	"fmt"

	"minimaxon/tests/bench/go/phase"
)

const (
	count           = 100
	privateKeyBytes = 48
	messageBytes    = 64
	keyFill         = 7
	messageFill     = 3
)

func filled(n int, value byte) []byte {
	bytes := make([]byte, n)
	for i := range bytes {
		bytes[i] = value
	}
	return bytes
}

func main() {
	t := phase.Start()
	key, err := ecdsa.ParseRawPrivateKey(elliptic.P384(), filled(privateKeyBytes, keyFill))
	if err != nil {
		panic(err)
	}
	message := filled(messageBytes, messageFill)
	var signature []byte
	for i := range count {
		message[0] = byte(i % 256)
		digest := sha512.Sum384(message)
		signature, err = ecdsa.SignASN1(rand.Reader, key, digest[:])
		if err != nil {
			panic(err)
		}
	}
	t.Lap("sign")
	verified := 0
	for range count {
		digest := sha512.Sum384(message)
		if ecdsa.VerifyASN1(&key.PublicKey, digest[:], signature) {
			verified++
		}
	}
	t.Lap("verify")
	fmt.Printf("verified %d\n", verified)
	t.Finish()
}
