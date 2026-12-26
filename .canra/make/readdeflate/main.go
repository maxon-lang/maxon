// Inflates with compress/flate, for readers_deflate.py. Each input line is a stream in hex and the
// output limit, "-" for none; each output line is one JSON object. With the argument "write" each
// input line is a content in hex, and the output line holds its streams at several levels.
package main

import (
	"bufio"
	"bytes"
	"compress/flate"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"os"
	"strconv"
	"strings"
)

type answer struct {
	Error   string `json:"error"`
	Content string `json:"content_hex"`
	Used    int    `json:"used"`
}

// inflate has the limit of a caller that takes one byte more than allowed: compress/flate has none.
func inflate(data []byte, limit string) (a answer) {
	source := bytes.NewReader(data)
	var reader io.Reader = flate.NewReader(source)
	bound, err := strconv.Atoi(limit)
	if err == nil {
		reader = io.LimitReader(reader, int64(bound)+1)
	}
	out, readErr := io.ReadAll(reader)
	var corrupt flate.CorruptInputError
	switch {
	case limit != "-" && len(out) > bound:
		a.Error = "ContentTooLong"
	case errors.Is(readErr, io.ErrUnexpectedEOF):
		a.Error = "Truncated"
	case errors.As(readErr, &corrupt):
		a.Error = "corrupt"
	case readErr != nil:
		a.Error = readErr.Error()
	default:
		a.Content = hex.EncodeToString(out)
		a.Used = len(data) - source.Len()
	}
	return
}

func write(content []byte) string {
	var streams []string
	for _, level := range []int{flate.HuffmanOnly, flate.NoCompression, flate.BestSpeed, flate.DefaultCompression, flate.BestCompression} {
		var out bytes.Buffer
		w, err := flate.NewWriter(&out, level)
		if err != nil {
			panic(err)
		}
		if _, err := w.Write(content); err != nil {
			panic(err)
		}
		if err := w.Close(); err != nil {
			panic(err)
		}
		streams = append(streams, hex.EncodeToString(out.Bytes()))
	}
	return strings.Join(streams, " ")
}

func main() {
	writing := len(os.Args) > 1 && os.Args[1] == "write"
	in := bufio.NewReader(os.Stdin)
	enc := json.NewEncoder(os.Stdout)
	for {
		line, err := in.ReadString('\n')
		if err == io.EOF {
			return
		}
		if err != nil {
			panic(err)
		}
		fields := strings.Split(strings.TrimSuffix(line, "\n"), " ")
		data, err := hex.DecodeString(fields[0])
		if err != nil {
			panic(err)
		}
		if writing {
			fmt.Println(write(data))
		} else if err := enc.Encode(inflate(data, fields[1])); err != nil {
			panic(err)
		}
	}
}
