// AES-128-GCM seals and opens at 16 MiB, 1500 bytes and 64 bytes: the Go counterpart of tests/bench/aead-seal-and-open.maxon.
// Each seal makes a new slice, as Maxon's seal gives a new array.
package main

import (
	"crypto/aes"
	"crypto/cipher"
	"fmt"

	"minimaxon/tests/bench/go/phase"
)

const (
	keyBytes    = 16
	nonceBytes  = 12
	keyFill     = 7
	nonceFill   = 9
	messageFill = 42
	largeBytes  = 16777216
	largeCount  = 16
	packetBytes = 1500
	packetCount = 100000
	smallBytes  = 64
	smallCount  = 500000
)

func filled(n int, value byte) []byte {
	bytes := make([]byte, n)
	for i := range bytes {
		bytes[i] = value
	}
	return bytes
}

func sealsAndOpens(t *phase.Timer, gcm cipher.AEAD, size int, count int) int {
	nonce := filled(nonceBytes, nonceFill)
	message := filled(size, messageFill)
	var sealed []byte
	check := 0
	for i := range count {
		message[0] = byte(i % 256)
		sealed = gcm.Seal(nil, nonce, message, nil)
		check += int(sealed[0])
	}
	t.Lap(fmt.Sprintf("seal-%dB", size))
	for range count {
		opened, err := gcm.Open(nil, nonce, sealed, nil)
		if err != nil {
			panic(err)
		}
		check += len(opened)
	}
	t.Lap(fmt.Sprintf("open-%dB", size))
	return check
}

func main() {
	t := phase.Start()
	block, err := aes.NewCipher(filled(keyBytes, keyFill))
	if err != nil {
		panic(err)
	}
	gcm, err := cipher.NewGCM(block)
	if err != nil {
		panic(err)
	}
	large := sealsAndOpens(t, gcm, largeBytes, largeCount)
	packet := sealsAndOpens(t, gcm, packetBytes, packetCount)
	small := sealsAndOpens(t, gcm, smallBytes, smallCount)
	fmt.Printf("check %d %d %d\n", large, packet, small)
	t.Finish()
}
