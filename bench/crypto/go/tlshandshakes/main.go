// Command tlshandshakes is Go's counterpart of bench/crypto/tlshandshakes.maxon: full TLS handshakes over loopback, a new
// TCP connection for each, with the same ECDSA P-256 certificate, X25519, and no session resumption, for TLS 1.3 and 1.2.
// It prints handshakes a second, client and server in one process as minimaxon's side runs them.
package main

import (
	"crypto/tls"
	"fmt"
	"net"
	"time"

	"minimaxon/bench/crypto/go/tlscert"
)

const handshakes = 2000

func run(label string, version uint16) {
	identity, pool := tlscert.Pair()
	server := &tls.Config{Certificates: []tls.Certificate{identity}, MinVersion: version, MaxVersion: version, CurvePreferences: []tls.CurveID{tls.X25519}, SessionTicketsDisabled: true}
	listener, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		panic(err)
	}
	defer listener.Close()
	done := make(chan struct{})
	go func() {
		for range handshakes {
			raw, err := listener.Accept()
			if err != nil {
				panic(err)
			}
			conn := tls.Server(raw, server)
			if err := conn.Handshake(); err != nil {
				panic(err)
			}
			conn.Close()
		}
		close(done)
	}()
	client := &tls.Config{RootCAs: pool, ServerName: "localhost", MinVersion: version, MaxVersion: version, CurvePreferences: []tls.CurveID{tls.X25519}, ClientSessionCache: nil}
	var suite uint16
	start := time.Now()
	for range handshakes {
		conn, err := tls.Dial("tcp", listener.Addr().String(), client)
		if err != nil {
			panic(err)
		}
		suite = conn.ConnectionState().CipherSuite
		conn.Close()
	}
	<-done
	elapsed := time.Since(start)
	fmt.Printf("%s suite %d (%s) %d handshakes/s (%d in %d ms)\n", label, suite, tls.CipherSuiteName(suite), int64(float64(handshakes)/elapsed.Seconds()), handshakes, elapsed.Milliseconds())
}

func main() {
	run("tls13", tls.VersionTLS13)
	run("tls12", tls.VersionTLS12)
}
