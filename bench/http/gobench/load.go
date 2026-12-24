package main

// The requests/s lanes (bench/README.md, "http"): `gobench serve <port>` is the Go baseline server, net/http answering every
// request with 200, text/plain and "Hello, world!" once it has read the request's body, and `gobench load ...` is the load
// generator that drives any of the servers over the loopback.

import (
	"bufio"
	"bytes"
	"crypto/tls"
	"flag"
	"fmt"
	"io"
	"net"
	"net/http"
	"os"
	"slices"
	"strconv"
	"sync"
	"sync/atomic"
	"time"

	"maxon/bench/crypto/go/tlscert"
	"maxon/bench/procstat"
)

const greeting = "Hello, world!"

// The chunked lane's body: chunkCount chunks of chunkBytes bytes each, 1 KiB in all.
const (
	chunkCount = 4
	chunkBytes = 256
)

// chunkedRequest is a POST of the chunked lane's body in its chunks, each its hex size, CRLF, its bytes and CRLF, then the
// last chunk and the empty trailers (RFC 9112 §7.1).
func chunkedRequest() []byte {
	var b bytes.Buffer
	b.WriteString("POST / HTTP/1.1\r\nHost: 127.0.0.1\r\nTransfer-Encoding: chunked\r\n\r\n")
	for i := range chunkCount {
		fmt.Fprintf(&b, "%x\r\n", chunkBytes)
		b.Write(bytes.Repeat([]byte{byte('a' + i)}, chunkBytes))
		b.WriteString("\r\n")
	}
	b.WriteString("0\r\n\r\n")
	return b.Bytes()
}

// serve is the Go server of the requests/s lanes: net/http's, with a handler that reads the request's body whole, as the
// maxon server does before it calls its handler, and writes the greeting.
func serve(args []string) {
	port := "0"
	if len(args) > 0 {
		port = args[0]
	}
	ln, err := net.Listen("tcp", "127.0.0.1:"+port)
	if err != nil {
		panic(err)
	}
	// "tls" serves HTTPS on the benchmarks' certificate, with X25519 alone (bench/crypto/go/tlscert).
	if len(args) > 1 && args[1] == "tls" {
		identity, _ := tlscert.Pair()
		ln = tls.NewListener(ln, &tls.Config{Certificates: []tls.Certificate{identity}, CurvePreferences: []tls.CurveID{tls.X25519}})
	}
	fmt.Printf("listening %d\n", ln.Addr().(*net.TCPAddr).Port)
	body := []byte(greeting)
	handler := http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if _, err := io.Copy(io.Discard, r.Body); err != nil {
			http.Error(w, err.Error(), http.StatusBadRequest)
			return
		}
		w.Header().Set("Content-Type", "text/plain; charset=utf-8")
		w.Write(body)
	})
	panic((&http.Server{Handler: handler}).Serve(ln))
}

// load holds -c connections to -addr, each sending GET / and waiting for its answer before it sends the next (no
// pipelining), runs -warmup and then counts for -d the answers that end in that window, and prints
//
//	result <label> conns=<c> rps=<answers a second> p50=<µs> p99=<µs> errors=<n>
//
// where p50 and p99 are each answer's latency from its request's write to its answer's last byte. With -pid it adds the
// server's CPU over the window: its share of one processor, and its user and system µs an answer (ps's, to 10 ms). With -close each request
// opens its own connection and asks `Connection: close` (for a server that closes after every answer), and its latency
// counts the connect. With -chunked each request is a POST of a 1 KiB body in four chunks of 256 bytes
// (Transfer-Encoding: chunked) on a kept connection.
func load(args []string) {
	flags := flag.NewFlagSet("load", flag.ExitOnError)
	addr := flags.String("addr", "127.0.0.1:8080", "the server's address")
	conns := flags.Int("c", 64, "connections")
	duration := flags.Duration("d", 5*time.Second, "how long to count")
	warmup := flags.Duration("warmup", time.Second, "how long to run before counting")
	closing := flags.Bool("close", false, "one request a connection, with Connection: close")
	chunked := flags.Bool("chunked", false, "POST a 1 KiB body in four chunks on each request")
	label := flags.String("label", "server", "the lane's name in the result line")
	pid := flags.Int("pid", 0, "the server's process, whose CPU over the window is reported")
	secure := flags.Bool("tls", false, "connect over TLS, trusting the benchmarks' certificate, with X25519 alone")
	flags.Parse(args)
	_, roots := tlscert.Pair()
	var suite atomic.Value

	request := []byte("GET / HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n")
	if *closing {
		request = []byte("GET / HTTP/1.1\r\nHost: 127.0.0.1\r\nConnection: close\r\n\r\n")
	}
	if *chunked {
		request = chunkedRequest()
	}
	var from, until atomic.Int64 // the window counted, in ns since start
	from.Store(1 << 62)
	until.Store(1 << 62)
	var stop atomic.Bool
	var reported atomic.Bool
	// report prints a lane's first error, to stderr.
	report := func(err error) {
		if !reported.Swap(true) {
			fmt.Fprintf(os.Stderr, "%s conns=%d: first error: %v\n", *label, *conns, err)
		}
	}
	start := time.Now()
	latencies := make([][]int64, *conns)
	errors := make([]int, *conns)
	var group sync.WaitGroup
	for i := range *conns {
		group.Go(func() {
			mine := make([]int64, 0, 1<<16)
			var c net.Conn
			var reader *bufio.Reader
			for !stop.Load() {
				began := time.Since(start).Nanoseconds()
				if c == nil {
					var err error
					c, err = net.Dial("tcp", *addr)
					if err != nil {
						errors[i]++
						report(err)
						time.Sleep(time.Millisecond)
						continue
					}
					if *closing {
						// Reset at the close, so that the many connections leave no port in TIME_WAIT behind them.
						c.(*net.TCPConn).SetLinger(0)
					}
					if *secure {
						t := tls.Client(c, &tls.Config{ServerName: "localhost", RootCAs: roots, CurvePreferences: []tls.CurveID{tls.X25519}})
						if err := t.Handshake(); err != nil {
							errors[i]++
							report(err)
							c.Close()
							c = nil
							continue
						}
						suite.Store(tls.CipherSuiteName(t.ConnectionState().CipherSuite))
						c = t
					}
					reader = bufio.NewReaderSize(c, 4096)
				}
				keep, err := exchange(c, reader, request)
				if err != nil {
					errors[i]++
					report(err)
					c.Close()
					c = nil
					continue
				}
				ended := time.Since(start).Nanoseconds()
				if began >= from.Load() && ended <= until.Load() {
					mine = append(mine, ended-began)
				}
				if !keep || *closing {
					c.Close()
					c = nil
				}
			}
			if c != nil {
				c.Close()
			}
			latencies[i] = mine
		})
	}
	// measure reads the server's CPU. A lane that cannot read it has no figures, so it ends as a failure.
	measure := func() procstat.Sample {
		s, err := procstat.Measure(*pid)
		if err != nil {
			fmt.Fprintf(os.Stderr, "%s conns=%d: cannot read the server's CPU: %v\n", *label, *conns, err)
			os.Exit(1)
		}
		return s
	}
	time.Sleep(*warmup)
	var before, after procstat.Sample
	if *pid != 0 {
		before = measure()
	}
	at := time.Since(start).Nanoseconds()
	until.Store(at + duration.Nanoseconds())
	from.Store(at)
	time.Sleep(*duration)
	if *pid != 0 {
		after = measure()
	}
	stop.Store(true)
	group.Wait()

	var all []int64
	failed := 0
	for i := range *conns {
		all = append(all, latencies[i]...)
		failed += errors[i]
	}
	slices.Sort(all)
	quantile := func(q float64) float64 {
		if len(all) == 0 {
			return 0
		}
		return float64(all[int(q*float64(len(all)-1))]) / 1000
	}
	cpu := ""
	if *pid != 0 && len(all) > 0 {
		user, sys := after.UserSec-before.UserSec, after.SysSec-before.SysSec
		cpu = fmt.Sprintf(" cpu=%.0f%% us/req=%.2f user/req=%.2f sys/req=%.2f", 100*(user+sys)/duration.Seconds(),
			1e6*(user+sys)/float64(len(all)), 1e6*user/float64(len(all)), 1e6*sys/float64(len(all)))
	}
	if name, ok := suite.Load().(string); ok {
		cpu += " suite=" + name
	}
	fmt.Printf("result %s conns=%d rps=%.0f p50=%.1f p99=%.1f errors=%d%s\n", *label, *conns,
		float64(len(all))/duration.Seconds(), quantile(0.50), quantile(0.99), failed, cpu)
}

// exchange writes one request and reads its answer: the head up to its blank line, then Content-Length bytes of body. It
// says whether the server keeps the connection.
func exchange(c net.Conn, reader *bufio.Reader, request []byte) (bool, error) {
	if _, err := c.Write(request); err != nil {
		return false, err
	}
	length, keep := -1, true
	first := true
	for {
		line, err := reader.ReadSlice('\n')
		if err != nil {
			return false, err
		}
		if first {
			if !bytes.HasPrefix(line, []byte("HTTP/1.1 200")) {
				return false, fmt.Errorf("unexpected status line %q", line)
			}
			first = false
			continue
		}
		if len(line) <= 2 {
			break
		}
		before, after, ok := bytes.Cut(line, []byte{':'})
		if !ok {
			continue
		}
		name, value := before, bytes.TrimSpace(after)
		if bytes.EqualFold(name, []byte("Content-Length")) {
			length, err = strconv.Atoi(string(value))
			if err != nil {
				return false, err
			}
		} else if bytes.EqualFold(name, []byte("Connection")) && bytes.EqualFold(value, []byte("close")) {
			keep = false
		}
	}
	if length < 0 {
		return false, fmt.Errorf("an answer with no Content-Length")
	}
	if _, err := reader.Discard(length); err != nil {
		return false, err
	}
	return keep, nil
}
