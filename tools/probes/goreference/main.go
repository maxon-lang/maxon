// goreference reads each case of a batch with Go's archive/tar, compress/flate or compress/gzip and writes what it read,
// for `probes archives` (tools/probes/goreference.maxon) to compare with what the library read.
//
// goreference <batch> <verdicts>
//
// A case is its length in four bytes, the lowest first, its kind's byte and its bytes. A tar entry is the line
// `e <typeflag> <name> <linkname> <mode> <seconds> <nanoseconds> <size> <length> <crc32>`, with names in hex and the
// length and CRC-32 of the content read; a compressed stream's content is the line `c <length> <crc32>`. Each case ends
// with `end ok`, `end cut`, `end bad <why>`, `end huge` or `end panic <why>`.
package main

import (
	"archive/tar"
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
	"os"
	"strings"
)

const (
	tarKind = iota
	tarGzipKind
	deflateKind
	gzipKind
)

// A sparse entry of a damaged archive can claim far more content than any case here holds.
const mostContent = 64 << 20

var errHuge = errors.New("more content than any case holds")

func contentOf(r io.Reader) (int64, uint32, error) {
	sum := crc32.NewIEEE()
	length, err := io.Copy(sum, io.LimitReader(r, mostContent+1))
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

func main() {
	if len(os.Args) != 3 {
		fmt.Fprintln(os.Stderr, "usage: goreference <batch> <verdicts>")
		os.Exit(2)
	}
	batch, err := os.ReadFile(os.Args[1])
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	file, err := os.Create(os.Args[2])
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	out := bufio.NewWriter(file)
	for len(batch) > 0 {
		length := binary.LittleEndian.Uint32(batch)
		verdict(out, batch[4], batch[5:5+length])
		batch = batch[5+length:]
	}
	if err := errors.Join(out.Flush(), file.Close()); err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}
