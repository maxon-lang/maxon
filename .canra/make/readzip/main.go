// Reads zip archives with archive/zip and prints what it found, one JSON line per file.
// With the first argument "flate" it inflates the hex strings that follow instead, with "crc"
// it prints their CRC-32, and with "write" it writes an archive to the path that follows.
package main

import (
	"archive/zip"
	"bytes"
	"compress/flate"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"hash/crc32"
	"io"
	"os"
	"strings"
	"time"
)

type entry struct {
	Name    string `json:"name_hex"`
	Flags   uint16 `json:"flags"`
	Method  uint16 `json:"method"`
	CRC     uint32 `json:"crc32"`
	Date    uint16 `json:"dos_date"`
	Time    uint16 `json:"dos_time"`
	MadeBy  uint16 `json:"made_by"`
	Attr    uint32 `json:"external_attributes"`
	Extra   string `json:"extra_hex"`
	Comment string `json:"comment_hex"`
	Unix    int64  `json:"unix"`
	Civil   string `json:"civil"`
	Mode    string `json:"mode"`
	Content string `json:"content_hex"`
	Error   string `json:"error,omitempty"`
}

type answer struct {
	Error   string  `json:"error,omitempty"`
	Comment string  `json:"comment_hex"`
	Entries []entry `json:"entries"`
}

func read(data []byte) (a answer) {
	a.Entries = []entry{}
	r, err := zip.NewReader(bytes.NewReader(data), int64(len(data)))
	if err != nil {
		a.Error = err.Error()
		return
	}
	a.Comment = hex.EncodeToString([]byte(r.Comment))
	for _, f := range r.File {
		e := entry{Name: hex.EncodeToString([]byte(f.Name)), Flags: f.Flags, Method: f.Method, CRC: f.CRC32,
			Date: f.ModifiedDate, Time: f.ModifiedTime, MadeBy: f.CreatorVersion, Attr: f.ExternalAttrs,
			Extra: hex.EncodeToString(f.Extra), Comment: hex.EncodeToString([]byte(f.Comment)),
			Unix: f.Modified.Unix(), Civil: f.ModTime().UTC().Format(time.DateTime), Mode: f.Mode().Type().String()}
		body, err := f.Open()
		if err == nil {
			var got []byte
			got, err = io.ReadAll(body)
			e.Content = hex.EncodeToString(got)
		}
		if err != nil {
			e.Error = err.Error()
			if a.Error == "" {
				a.Error = err.Error()
			}
		}
		a.Entries = append(a.Entries, e)
	}
	return
}

func main() {
	if os.Args[1] == "flate" {
		for _, s := range os.Args[2:] {
			in, _ := hex.DecodeString(s)
			src := bytes.NewReader(in)
			out, err := io.ReadAll(flate.NewReader(src))
			fmt.Printf("%x %v %d\n", out, strings.ReplaceAll(fmt.Sprint(err), " ", "_"), src.Len())
		}
		return
	}
	if os.Args[1] == "crc" {
		for _, s := range os.Args[2:] {
			in, _ := hex.DecodeString(s)
			fmt.Println(crc32.ChecksumIEEE(in))
		}
		return
	}
	if os.Args[1] == "write" {
		out, err := os.Create(os.Args[2])
		if err != nil {
			panic(err)
		}
		w := zip.NewWriter(out)
		w.Create("d/")
		for _, method := range []uint16{zip.Store, zip.Deflate} {
			h := &zip.FileHeader{Name: fmt.Sprintf("d/\u00e9%d", method), Method: method, Modified: time.Unix(1614834368, 0)}
			f, err := w.CreateHeader(h)
			if err != nil {
				panic(err)
			}
			f.Write([]byte("hello hello hello\n"))
		}
		w.SetComment("by Go")
		if err := w.Close(); err != nil {
			panic(err)
		}
		return
	}
	enc := json.NewEncoder(os.Stdout)
	for _, path := range os.Args[1:] {
		data, err := os.ReadFile(path)
		if err != nil {
			panic(err)
		}
		enc.Encode(read(data))
	}
}
