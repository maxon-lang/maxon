// goreference reads each case of a batch with Go's archive/tar, archive/zip, compress/flate or compress/gzip and writes
// what it read, for `probes archives` (tools/probes/goreference.maxon) to compare with what the library read, and writes
// zip archives with archive/zip from orders, for the library to read.
//
// goreference <batch> <verdicts>
// goreference --write <orders> <archives>
//
// A case is its length in four bytes, the lowest first, its kind's byte and its bytes. A tar entry is the line
// `e <typeflag> <name> <linkname> <mode> <seconds> <nanoseconds> <size> <length> <crc32>`, with names in hex and the
// length and CRC-32 of the content read; a zip entry the line
// `z <name> <version made by> <mode> <l or -> <seconds> <nanoseconds> <stamped> <size> <length> <crc32> <target>`, where
// `stamped` says that an extended timestamp field states the time; a compressed stream's content is the line
// `c <length> <crc32>`. Each case ends with `end ok`, `end cut`, `end bad <why>`, `end huge` or `end panic <why>`.
//
// An order and an archive are each their length in four bytes and their bytes. An order is lines of words, the texts in
// hex: `p <prefix> <counted>`, `m <comment>`, then for each entry
// `e <name> <file, dir or symlink> <method> <raw> <perm or -1> <stamped> <seconds> <date> <time> <comment> <content>`, and
// `n <empty files behind them>`.
package main

import (
	"archive/tar"
	"archive/zip"
	"bufio"
	"bytes"
	"compress/flate"
	"compress/gzip"
	"encoding/binary"
	"encoding/hex"
	"errors"
	"fmt"
	"hash/crc32"
	"io"
	"io/fs"
	"os"
	"strconv"
	"strings"
	"time"
)

const (
	tarKind = iota
	tarGzipKind
	deflateKind
	gzipKind
	zipKind
)

// A sparse entry of a damaged archive can claim far more content than any case here holds.
const mostContent = 64 << 20

// An archive of many entries reads each through contentOf: a buffer of each one's own makes garbage faster than it is collected.
// io.CopyBuffer uses it because neither a LimitedReader nor the hash offers to copy by itself.
var copyBuffer = make([]byte, 32<<10)

var errHuge = errors.New("more content than any case holds")

func contentOf(r io.Reader) (int64, uint32, error) {
	sum := crc32.NewIEEE()
	length, err := io.CopyBuffer(sum, io.LimitReader(r, mostContent+1), copyBuffer)
	if err == nil && length > mostContent {
		err = errHuge
	}
	return length, sum.Sum32(), err
}

func readTar(out *bufio.Writer, source io.Reader) error {
	archive := tar.NewReader(source)
	for {
		header, err := archive.Next()
		if err == io.EOF {
			return nil
		}
		if err != nil {
			return err
		}
		length, sum, err := contentOf(archive)
		fmt.Fprintf(out, "e %d %s %s %d %d %d %d %d %d\n", header.Typeflag, hex.EncodeToString([]byte(header.Name)),
			hex.EncodeToString([]byte(header.Linkname)), header.Mode&0o7777, header.ModTime.Unix(), header.ModTime.Nanosecond(),
			header.Size, length, sum)
		if err != nil {
			return err
		}
	}
}

// stamped is whether an extended timestamp field of the entry states its modification time.
func stamped(extra []byte) bool {
	for len(extra) >= 4 {
		id := binary.LittleEndian.Uint16(extra)
		size := int(binary.LittleEndian.Uint16(extra[2:]))
		extra = extra[4:]
		if size > len(extra) {
			return false
		}
		if id == 0x5455 && size >= 5 && extra[0]&1 != 0 {
			return true
		}
		extra = extra[size:]
	}
	return false
}

func readZip(out *bufio.Writer, data []byte) error {
	archive, err := zip.NewReader(bytes.NewReader(data), int64(len(data)))
	if err != nil {
		return err
	}
	for _, file := range archive.File {
		var length int64
		var sum uint32
		var target []byte
		kind := "-"
		content, err := file.Open()
		if err == nil {
			if file.Mode()&fs.ModeSymlink != 0 {
				kind = "l"
				target, err = io.ReadAll(io.LimitReader(content, mostContent))
				length, sum = int64(len(target)), crc32.ChecksumIEEE(target)
			} else {
				length, sum, err = contentOf(content)
			}
			content.Close()
		}
		stamp := 0
		if stamped(file.Extra) {
			stamp = 1
		}
		fmt.Fprintf(out, "z %s %d %d %s %d %d %d %d %d %d %s\n", hex.EncodeToString([]byte(file.Name)), file.CreatorVersion,
			file.Mode().Perm(), kind, file.Modified.Unix(), file.Modified.Nanosecond(), stamp, file.UncompressedSize64,
			length, sum, hex.EncodeToString(target))
		if err != nil {
			return err
		}
	}
	return nil
}

func read(out *bufio.Writer, kind byte, data []byte) error {
	source := bytes.NewReader(data)
	switch kind {
	case tarKind:
		return readTar(out, source)
	case tarGzipKind:
		unzipped, err := gzip.NewReader(source)
		if err != nil {
			return err
		}
		if err := readTar(out, unzipped); err != nil {
			return err
		}
		// The library reads the file to its end behind the archive's, so that a wrong checksum is found.
		_, _, err = contentOf(unzipped)
		return err
	case deflateKind, gzipKind:
		var stream io.Reader = flate.NewReader(source)
		if kind == gzipKind {
			unzipped, err := gzip.NewReader(source)
			if err != nil {
				fmt.Fprintf(out, "c 0 0\n")
				return err
			}
			stream = unzipped
		}
		length, sum, err := contentOf(stream)
		fmt.Fprintf(out, "c %d %d\n", length, sum)
		return err
	case zipKind:
		return readZip(out, data)
	}
	return fmt.Errorf("no kind %d", kind)
}

func verdict(out *bufio.Writer, kind byte, data []byte) {
	defer func() {
		if why := recover(); why != nil {
			fmt.Fprintf(out, "end panic %s\n", oneLine(fmt.Sprint(why)))
		}
	}()
	err := read(out, kind, data)
	switch {
	case err == nil:
		fmt.Fprintf(out, "end ok\n")
	case errors.Is(err, errHuge):
		fmt.Fprintf(out, "end huge\n")
	case errors.Is(err, io.ErrUnexpectedEOF) || errors.Is(err, io.EOF):
		fmt.Fprintf(out, "end cut\n")
	default:
		fmt.Fprintf(out, "end bad %s\n", oneLine(err.Error()))
	}
}

func oneLine(text string) string {
	return strings.ReplaceAll(text, "\n", " ")
}

// words are the words of an order's line, read one after another.
type words struct {
	left []string
}

func (w *words) next() string {
	word := w.left[0]
	w.left = w.left[1:]
	return word
}

func (w *words) number() int64 {
	number, err := strconv.ParseInt(w.next(), 10, 64)
	must(err)
	return number
}

func (w *words) text() []byte {
	text, err := hex.DecodeString(w.next())
	must(err)
	return text
}

func must(err error) {
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}

// writeEntry writes the entry of an order's line.
func writeEntry(archive *zip.Writer, line *words) {
	name := string(line.text())
	kind := line.next()
	header := &zip.FileHeader{Name: name, Method: uint16(line.number())}
	raw := line.next() == "1"
	perm := line.number()
	if perm >= 0 {
		mode := fs.FileMode(perm)
		switch kind {
		case "dir":
			mode |= fs.ModeDir
		case "symlink":
			mode |= fs.ModeSymlink
		}
		header.SetMode(mode)
	}
	stamp := line.next() == "1"
	seconds := line.number()
	date, clock := uint16(line.number()), uint16(line.number())
	if stamp {
		header.Modified = time.Unix(seconds, 0).UTC()
	} else {
		header.ModifiedDate, header.ModifiedTime = date, clock
	}
	header.Comment = string(line.text())
	content := line.text()
	if kind == "dir" {
		content = nil
	}
	if !raw {
		writer, err := archive.CreateHeader(header)
		must(err)
		if len(content) > 0 {
			_, err = writer.Write(content)
			must(err)
		}
		return
	}
	data := content
	if header.Method == zip.Deflate {
		var packed bytes.Buffer
		deflater, err := flate.NewWriter(&packed, flate.DefaultCompression)
		must(err)
		_, err = deflater.Write(content)
		must(err)
		must(deflater.Close())
		data = packed.Bytes()
	}
	header.CRC32 = crc32.ChecksumIEEE(content)
	header.UncompressedSize64 = uint64(len(content))
	header.CompressedSize64 = uint64(len(data))
	writer, err := archive.CreateRaw(header)
	must(err)
	_, err = writer.Write(data)
	must(err)
}

// writeZip is the archive of an order.
func writeZip(order string) []byte {
	var out bytes.Buffer
	var prefix []byte
	counted := false
	archive := zip.NewWriter(&out)
	for _, text := range strings.Split(strings.TrimSuffix(order, "\n"), "\n") {
		line := &words{strings.Split(text, " ")}
		switch line.next() {
		case "p":
			prefix = line.text()
			counted = line.next() == "1"
			if counted {
				out.Write(prefix)
				archive.SetOffset(int64(len(prefix)))
			}
		case "m":
			must(archive.SetComment(string(line.text())))
		case "e":
			writeEntry(archive, line)
		case "n":
			for i, many := int64(0), line.number(); i < many; i++ {
				_, err := archive.CreateHeader(&zip.FileHeader{Name: fmt.Sprintf("e/%d", i), Method: zip.Store, ModifiedDate: 0x21})
				must(err)
			}
		default:
			must(fmt.Errorf("an order with the line %q", text))
		}
	}
	must(archive.Close())
	if counted {
		return out.Bytes()
	}
	return append(prefix, out.Bytes()...)
}

// lengthed calls take with each part of `parts`, which are each a length in four bytes, `extra` bytes and that many more.
func lengthed(parts []byte, extra int, take func([]byte)) {
	for len(parts) > 0 {
		end := 4 + extra + int(binary.LittleEndian.Uint32(parts))
		take(parts[4:end])
		parts = parts[end:]
	}
}

func main() {
	writes := len(os.Args) > 1 && os.Args[1] == "--write"
	files := os.Args[1:]
	if writes {
		files = os.Args[2:]
	}
	if len(files) != 2 {
		fmt.Fprintln(os.Stderr, "usage: goreference [--write] <given> <made>")
		os.Exit(2)
	}
	given, err := os.ReadFile(files[0])
	must(err)
	file, err := os.Create(files[1])
	must(err)
	out := bufio.NewWriter(file)
	if writes {
		lengthed(given, 0, func(order []byte) {
			archive := writeZip(string(order))
			must(binary.Write(out, binary.LittleEndian, uint32(len(archive))))
			_, err := out.Write(archive)
			must(err)
		})
	} else {
		lengthed(given, 1, func(one []byte) {
			verdict(out, one[0], one[1:])
		})
	}
	must(errors.Join(out.Flush(), file.Close()))
}
