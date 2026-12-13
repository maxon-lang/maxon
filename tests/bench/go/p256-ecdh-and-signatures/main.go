// P-256 with one key, ECDH shared secrets, signatures and then verifications: the Go counterpart of
// tests/bench/p256-ecdh-and-signatures.maxon. Go's signatures take a hedged random nonce where Maxon's are RFC 6979's, so
// each signature differs from Maxon's, and the checksum is the count of those that verify and the sum of the first byte
// of each shared secret.
package main

import (
	"crypto/ecdh"
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/sha256"
	"fmt"

	"minimaxon/tests/bench/go/phase"
)

const (
	count           = 1000
	privateKeyBytes = 32
	messageBytes    = 64
	keyFill         = 7
	peerFill        = 9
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
	key, err := ecdh.P256().NewPrivateKey(filled(privateKeyBytes, keyFill))
	if err != nil {
		panic(err)
	}
	peerKey, err := ecdh.P256().NewPrivateKey(filled(privateKeyBytes, peerFill))
	if err != nil {
		panic(err)
	}
	peer := peerKey.PublicKey()
	sum := 0
	for range count {
		shared, err := key.ECDH(peer)
		if err != nil {
			panic(err)
		}
		sum += int(shared[0])
	}
	t.Lap("ecdh")
	signingKey, err := ecdsa.ParseRawPrivateKey(elliptic.P256(), filled(privateKeyBytes, keyFill))
	if err != nil {
		panic(err)
	}
	message := filled(messageBytes, messageFill)
	var signature []byte
	for i := range count {
		message[0] = byte(i % 256)
		digest := sha256.Sum256(message)
		signature, err = ecdsa.SignASN1(rand.Reader, signingKey, digest[:])
		if err != nil {
			panic(err)
		}
	}
	t.Lap("sign")
	verified := 0
	for range count {
		digest := sha256.Sum256(message)
		if ecdsa.VerifyASN1(&signingKey.PublicKey, digest[:], signature) {
			verified++
		}
	}
	t.Lap("verify")
	fmt.Printf("verified %d sum %d\n", verified, sum)
	t.Finish()
}
