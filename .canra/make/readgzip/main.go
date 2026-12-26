// Reads gzip files with compress/gzip and prints what it found, one JSON line per file: the
// arguments are pairs of a limit (-1: none) and a path. Each file is read twice, as one stream
// and member by member for the header fields. With the first argument "flate" it inflates the
// hex strings that follow instead, with "crc" it prints their CRC-32, with "count" it streams
// through the file that follows, and with "write" it writes a file to the path that follows.
package main

import (
	"bufio"
	"bytes"
	"compress/flate"
	"compress/gzip"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"hash/crc32"
	"io"
	"os"
	"strconv"
	"strings"
	"time"
)

type member struct {
	MTime   int64   `json:"mtime"`
	OS      byte    `json:"os"`
	Extra   *string `json:"extra_hex"`
	Name    string  `json:"name_hex"`
	Comment string  `json:"comment_hex"`
	Content string  `json:"content_hex"`
}

type answer struct {
	Error    string   `json:"error"`
	Content  string   `json:"content_hex"`
	Members  []member `json:"members"`
	MemberEr string   `json:"member_error"`
}

// Go gives names and comments as text decoded from Latin-1; this is the way back.
func latin1(s string) string {
	out := []byte{}
	for _, r := range s {
		out = append(out, byte(r))
	}
	return hex.EncodeToString(out)
}

// At most limit+1 bytes of r, so that a longer content shows.
func take(r io.Reader, limit int) (string, error) {
	if limit >= 0 {
		r = io.LimitReader(r, int64(limit)+1)
	}
	out, err := io.ReadAll(r)
	return hex.EncodeToString(out), err
}

func stream(data []byte, limit int) (string, string) {
	z, err := gzip.NewReader(bytes.NewReader(data))
	if err != nil {
		return "", err.Error()
	}
	content, err := take(z, limit)
	if err != nil {
		return content, err.Error()
	}
	return content, ""
}

func members(data []byte, limit int) ([]member, string) {
	out := []member{}
	src := bytes.NewReader(data)
	z, err := gzip.NewReader(src)
	total := 0
	for {
		if err != nil {
			if err == io.EOF && len(out) > 0 {
				return out, ""
			}
			return out, err.Error()
		}
		z.Multistream(false)
		left := -1
		if limit >= 0 {
			left = limit - total
		}
		content, err2 := take(z, left)
		m := member{OS: z.OS, Name: latin1(z.Name), Comment: latin1(z.Comment), Content: content}
		if !z.ModTime.IsZero() {
			m.MTime = z.ModTime.Unix()
		}
		if z.Extra != nil {
			s := hex.EncodeToString(z.Extra)
			m.Extra = &s
		}
		out = append(out, m)
		total += len(content) / 2
		if err2 != nil {
			return out, err2.Error()
		}
		if limit >= 0 && total > limit {
			return out, ""
		}
		err = z.Reset(src)
	}
}

func main() {
	switch os.Args[1] {
	case "flate":
		for _, s := range os.Args[2:] {
			in, _ := hex.DecodeString(s)
			src := bytes.NewReader(in)
			out, err := io.ReadAll(flate.NewReader(src))
			fmt.Printf("%x %v %d\n", out, strings.ReplaceAll(fmt.Sprint(err), " ", "_"), src.Len())
		}
		return
	case "crc":
		for _, s := range os.Args[2:] {
			in, _ := hex.DecodeString(s)
			fmt.Println(crc32.ChecksumIEEE(in))
		}
		return
	case "count":
		f, err := os.Open(os.Args[2])
		if err != nil {
			panic(err)
		}
		z, err := gzip.NewReader(bufio.NewReader(f))
		if err != nil {
			panic(err)
		}
		buf := make([]byte, 1<<20)
		zeros := make([]byte, 1<<20)
		total, clean := int64(0), true
		for {
			n, err := z.Read(buf)
			total += int64(n)
			clean = clean && bytes.Equal(buf[:n], zeros[:n])
			if err == io.EOF {
				break
			}
			if err != nil {
				panic(err)
			}
		}
		fmt.Println(total, clean)
		return
	case "write":
		out, err := os.Create(os.Args[2])
		if err != nil {
			panic(err)
		}
		for _, text := range []string{"hello hello hello\n", ""} {
			w := gzip.NewWriter(out)
			w.Name, w.Comment, w.Extra = "caf\u00e9", "by Go", []byte("Go\x02\x00ok")
			w.ModTime, w.OS = time.Unix(1614834368, 0), 3
			w.Write([]byte(text))
			if err := w.Close(); err != nil {
				panic(err)
			}
		}
		return
	}
	enc := json.NewEncoder(os.Stdout)
	for i := 1; i+1 < len(os.Args); i += 2 {
		limit, err := strconv.Atoi(os.Args[i])
		if err != nil {
			panic(err)
		}
		data, err := os.ReadFile(os.Args[i+1])
		if err != nil {
			panic(err)
		}
		a := answer{}
		a.Content, a.Error = stream(data, limit)
		a.Members, a.MemberEr = members(data, limit)
		enc.Encode(a)
	}
}
