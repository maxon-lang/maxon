package main

import (
	"bytes"
	"compress/flate"
	"fmt"
	"io"
	"os"
	"time"
)

func main() {
	if os.Args[1] == "inflate" {
		for _, name := range os.Args[2:] {
			packed, err := os.ReadFile(name)
			if err != nil {
				panic(err)
			}
			out, err := io.ReadAll(flate.NewReader(bytes.NewReader(packed)))
			if err != nil {
				panic(err)
			}
			os.Stdout.Write(out)
		}
		return
	}
	levels := []int{1, 6, 9}
	if os.Args[1] == "fast" {
		levels = []int{1, 6}
	}
	for _, name := range os.Args[2:] {
		data, err := os.ReadFile(name)
		if err != nil {
			panic(err)
		}
		for _, level := range levels {
			best := time.Duration(1 << 62)
			size := 0
			var out bytes.Buffer
			for i := 0; i < 3; i++ {
				out.Reset()
				start := time.Now()
				w, _ := flate.NewWriter(&out, level)
				w.Write(data)
				w.Close()
				if d := time.Since(start); d < best {
					best = d
				}
				size = out.Len()
			}
			fmt.Printf("go %s level %d: size %d time %.2f ms %.1f MB/s\n", name, level, size, float64(best)/1e6, float64(len(data))/best.Seconds()/1e6)
		}
	}
}
