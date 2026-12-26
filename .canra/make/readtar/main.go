// The Go reader of readers_tar.py: one archive in hex on each line of standard input,
// one JSON object on each line of standard output. A line "record KEY VALUE", both in hex,
// is instead answered with the PAX record that Go writes, in hex, or with "refused".
package main

import (
	"archive/tar"
	"bufio"
	"bytes"
	"encoding/hex"
	"encoding/json"
	"io"
	"os"
	"strconv"
	"strings"
)

type entry struct {
	Type    int    `json:"type"`
	Name    string `json:"name_hex"`
	Link    string `json:"link_hex"`
	Size    int64  `json:"size"`
	Mode    int64  `json:"mode"`
	Uid     int    `json:"uid"`
	Gid     int    `json:"gid"`
	Uname   string `json:"uname_hex"`
	Gname   string `json:"gname_hex"`
	Sec     int64  `json:"sec"`
	Nsec    int    `json:"nsec"`
	Major   int64  `json:"major"`
	Minor   int64  `json:"minor"`
	Content string `json:"content_hex"`
}

type answer struct {
	Entries []entry `json:"entries"`
	Error   string  `json:"error"`
}

func read(archive []byte) (a answer) {
	a.Entries = []entry{}
	r := tar.NewReader(bytes.NewReader(archive))
	for {
		h, err := r.Next()
		if err == io.EOF {
			return
		}
		if err != nil {
			a.Error = err.Error()
			return
		}
		data, err := io.ReadAll(r)
		if err != nil {
			a.Error = "content: " + err.Error()
			return
		}
		x := func(s string) string { return hex.EncodeToString([]byte(s)) }
		a.Entries = append(a.Entries, entry{int(h.Typeflag), x(h.Name), x(h.Linkname), h.Size, h.Mode, h.Uid, h.Gid,
			x(h.Uname), x(h.Gname), h.ModTime.Unix(), h.ModTime.Nanosecond(), h.Devmajor, h.Devminor, hex.EncodeToString(data)})
	}
}

func record(key, value string) string {
	var out bytes.Buffer
	w := tar.NewWriter(&out)
	k, _ := hex.DecodeString(strings.Trim(key, "."))
	v, _ := hex.DecodeString(strings.Trim(value, "."))
	h := &tar.Header{Typeflag: tar.TypeXGlobalHeader, Name: "g", PAXRecords: map[string]string{string(k): string(v)}}
	if err := w.WriteHeader(h); err != nil {
		return "refused"
	}
	size, _ := strconv.ParseInt(strings.Trim(string(out.Bytes()[124:136]), " \x00"), 8, 64)
	return hex.EncodeToString(out.Bytes()[512 : 512+size])
}

func main() {
	in := bufio.NewReader(os.Stdin)
	out := json.NewEncoder(os.Stdout)
	for {
		line, err := in.ReadString('\n')
		if err != nil {
			return
		}
		if part := strings.Fields(line); len(part) == 3 && part[0] == "record" {
			out.Encode(record(part[1], part[2]))
			continue
		}
		archive, err := hex.DecodeString(strings.TrimSpace(line))
		if err != nil {
			panic(err)
		}
		out.Encode(read(archive))
	}
}
