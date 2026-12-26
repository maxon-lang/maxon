package main

import (
	"bytes"
	"compress/flate"
	"encoding/binary"
	"fmt"
	"os"
	"time"
)

func main() {
	all, _ := os.ReadFile(os.Args[1])
	for i := 0; len(all) > 0; i++ {
		n := binary.LittleEndian.Uint32(all)
		c := all[4 : 4+n]
		all = all[4+n:]
		fmt.Printf("%d", i)
		for _, l := range []int{1, 6, 9} {
			var out bytes.Buffer
			t := time.Now()
			w, _ := flate.NewWriter(&out, l)
			w.Write(c)
			w.Close()
			fmt.Printf(" | L%d %d bytes %d ms", l, out.Len(), time.Since(t).Milliseconds())
		}
		fmt.Println()
	}
}
