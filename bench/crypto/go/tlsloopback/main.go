// Command tlsloopback is Go's counterpart of bench/crypto/tlsloopback.maxon: 64 MB of application data one way over
// loopback TLS, in 16 KiB writes, a crypto/tls client to a crypto/tls server on 127.0.0.1, with the same certificate and
// X25519. TLS 1.3 takes Go's own suite (crypto/tls cannot be told one for 1.3); TLS 1.2 is held to
// ECDHE-ECDSA-CHACHA20-POLY1305, the suite minimaxon's side settles on, and also run with ECDHE-ECDSA-AES128-GCM.
package main

import (
	"crypto/tls"
	"fmt"
	"io"
	"time"

	"minimaxon/bench/crypto/go/tlscert"
)

const (
	totalBytes = 64 << 20
	chunkBytes = 16 << 10
)

func transfer(label string, version uint16, suites []uint16) {
	identity, pool := tlscert.Pair()
	server := &tls.Config{Certificates: []tls.Certificate{identity}, MinVersion: version, MaxVersion: version, CipherSuites: suites, CurvePreferences: []tls.CurveID{tls.X25519}}
	listener, err := tls.Listen("tcp", "127.0.0.1:0", server)
	if err != nil {
		panic(err)
	}
	defer listener.Close()
	received := make(chan int64)
	go func() {
		conn, err := listener.Accept()
		if err != nil {
			panic(err)
		}
		n, _ := io.CopyBuffer(io.Discard, conn, make([]byte, 65536))
		conn.Close()
		received <- n
	}()
	client := &tls.Config{RootCAs: pool, ServerName: "localhost", MinVersion: version, MaxVersion: version, CipherSuites: suites, CurvePreferences: []tls.CurveID{tls.X25519}}
	conn, err := tls.Dial("tcp", listener.Addr().String(), client)
	if err != nil {
		panic(err)
	}
	suite := conn.ConnectionState().CipherSuite
	chunk := make([]byte, chunkBytes)
	start := time.Now()
	for sent := 0; sent < totalBytes; sent += chunkBytes {
		if _, err := conn.Write(chunk); err != nil {
			panic(err)
		}
	}
	conn.Close()
	n := <-received
	elapsed := time.Since(start).Milliseconds()
	if elapsed == 0 {
		elapsed = 1
	}
	fmt.Printf("%s suite %d (%s) %d MB/s (%d bytes in %d ms)\n", label, suite, tls.CipherSuiteName(suite), (n/1048576)*1000/elapsed, n, elapsed)
}

func main() {
	transfer("tls13", tls.VersionTLS13, nil)
	transfer("tls12", tls.VersionTLS12, []uint16{tls.TLS_ECDHE_ECDSA_WITH_CHACHA20_POLY1305})
	transfer("tls12", tls.VersionTLS12, []uint16{tls.TLS_ECDHE_ECDSA_WITH_AES_128_GCM_SHA256})
}
