package main

import (
	"bufio"
	"bytes"
	"compress/flate"
	"compress/gzip"
	"encoding/binary"
	"fmt"
	"io"
	"math/rand"
	"os"
)

func decode(kind byte, data []byte) ([]byte, error) {
	r := bufio.NewReader(bytes.NewReader(data))
	if kind == 0 {
		return io.ReadAll(flate.NewReader(r))
	}
	z, err := gzip.NewReader(r)
	if err != nil {
		return nil, err
	}
	return io.ReadAll(z)
}

// goref compare <in> <out of maxon> | goref make <in> <seed> <n>
func main() {
	if os.Args[1] == "make" {
		var seed, n int64
		fmt.Sscan(os.Args[3], &seed)
		fmt.Sscan(os.Args[4], &n)
		rng := rand.New(rand.NewSource(seed))
		var all bytes.Buffer
		for i := int64(0); i < n; i++ {
			var b bytes.Buffer
			size := rng.Intn(120000)
			c := make([]byte, size)
			alphabet := 1 + rng.Intn(256)
			for j := range c {
				if j > 100 && rng.Intn(3) > 0 {
					c[j] = c[j-1-rng.Intn(min(j-1, 1+rng.Intn(40000)))]
				} else {
					c[j] = byte(rng.Intn(alphabet))
				}
				if j > 40000 && rng.Intn(500) == 0 {
					d := 1 + rng.Intn(32768)
					for k := j; k < len(c) && k < j+300; k++ {
						c[k] = c[k-d]
					}
				}
			}
			level := rng.Intn(12) - 2
			kind := byte(rng.Intn(2))
			var w interface {
				io.WriteCloser
				Flush() error
			}
			if kind == 0 {
				w, _ = flate.NewWriter(&b, level)
			} else {
				g, _ := gzip.NewWriterLevel(&b, level)
				g.Name = "name"
				g.Extra = []byte("xx")
				w = g
			}
			for k := 0; k < len(c); {
				m := min(len(c)-k, 1+rng.Intn(50000))
				w.Write(c[k : k+m])
				k += m
				if rng.Intn(3) == 0 {
					w.Flush()
				}
			}
			w.Close()
			all.WriteByte(kind)
			binary.Write(&all, binary.LittleEndian, uint32(b.Len()))
			all.Write(b.Bytes())
		}
		os.WriteFile(os.Args[2], all.Bytes(), 0644)
		return
	}
	in, _ := os.ReadFile(os.Args[2])
	out, _ := os.ReadFile(os.Args[3])
	stats := map[string]int{}
	shown := 0
	for i := 0; len(in) > 0; i++ {
		kind := in[0]
		n := binary.LittleEndian.Uint32(in[1:])
		data := in[5 : 5+n]
		in = in[5+n:]
		st := out[0]
		m := binary.LittleEndian.Uint32(out[1:])
		got := out[5 : 5+m]
		out = out[5+m:]
		want, err := decode(kind, data)
		ws := byte(2)
		if err == nil {
			ws = 0
		} else if err == io.ErrUnexpectedEOF || err == io.EOF {
			ws = 1
		}
		ms := st
		if ms > 2 {
			ms = 2
		}
		same := ms == ws && bytes.Equal(got, want)
		stats[fmt.Sprintf("kind %d maxon %d go %d same %v", kind, st, ws, same)]++
		if ms != ws && shown < 14 {
			shown++
			fmt.Printf("DIFF %d kind %d maxon %d %d go %v %d hex %x\n", i, kind, st, m, err, len(want), data[:min(len(data), 40)])
		}
	}
	for k, v := range stats {
		fmt.Println(k, v)
	}
}
