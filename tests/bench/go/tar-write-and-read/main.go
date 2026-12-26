// A tar archive written and read back in memory: the Go counterpart of tests/bench/tar-write-and-read.maxon, which makes
// the same contents and whose archive is this one's byte for byte.
package main

import (
	"archive/tar"
	"bytes"
	"fmt"
	"hash/crc32"
	"io"
	"time"

	"maxon/tests/bench/go/phase"
)

const (
	smallFiles       = 20000
	smallMost        = 2048
	smallDirectories = 100
	smallPasses      = 4

	largeFiles  = 4
	largeBytes  = 16777216
	largePasses = 3

	poolBytes      = 33554432
	poolSeed       = 1
	sizeSeed       = 2
	chunkBytes     = 65536
	modifiedSecond = 1000000000
)

// draws is a MINSTD generator.
type draws struct{ state uint64 }

func (d *draws) below(bound int) int {
	d.state = d.state * 48271 % 2147483647
	return int(d.state % uint64(bound))
}

type files struct {
	names  []string
	starts []int
	sizes  []int
}

func (f *files) add(name string, start, size int) {
	f.names = append(f.names, name)
	f.starts = append(f.starts, start)
	f.sizes = append(f.sizes, size)
}

func small() *files {
	d := &draws{sizeSeed}
	f := &files{}
	for i := range smallFiles {
		size := d.below(smallMost)
		f.add(fmt.Sprintf("src/module-%d/file-%d.maxon", i%smallDirectories, i), d.below(poolBytes-smallMost), size)
	}
	return f
}

func large() *files {
	d := &draws{sizeSeed}
	f := &files{}
	for i := range largeFiles {
		f.add(fmt.Sprintf("data/image-%d.bin", i), d.below(poolBytes-largeBytes), largeBytes)
	}
	return f
}

func pool() []byte {
	d := &draws{poolSeed}
	out := []byte{}
	for range poolBytes {
		out = append(out, byte(d.below(256)))
	}
	return out
}

func check(err error) {
	if err != nil {
		panic(err)
	}
}

func written(f *files, content []byte) []byte {
	out := &bytes.Buffer{}
	writer := tar.NewWriter(out)
	modified := time.Unix(modifiedSecond, 0)
	for i, name := range f.names {
		size, start := f.sizes[i], f.starts[i]
		check(writer.WriteHeader(&tar.Header{Typeflag: tar.TypeReg, Name: name, Size: int64(size), Mode: 0o644, ModTime: modified, Format: tar.FormatUSTAR}))
		_, err := writer.Write(content[start : start+size])
		check(err)
	}
	check(writer.Close())
	return out.Bytes()
}

// tally is what reading an archive came to: its files, the bytes of their names and contents, and the first and last
// byte of each content added up.
type tally struct {
	files, names, bytes, ends int
}

func read(archive []byte, t *tally, chunk []byte) {
	reader := tar.NewReader(bytes.NewReader(archive))
	for {
		header, err := reader.Next()
		if err == io.EOF {
			return
		}
		check(err)
		t.files++
		t.names += len(header.Name)
		first := true
		last := 0
		for {
			n, err := reader.Read(chunk)
			if n > 0 {
				if first {
					t.ends += int(chunk[0])
					first = false
				}
				last = int(chunk[n-1])
				t.bytes += n
			}
			if err == io.EOF {
				break
			}
			check(err)
		}
		t.ends += last
	}
}

// measured is one kind of archive, written and read passes times, each a phase.
type measured struct {
	name    string
	files   *files
	passes  int
	archive []byte
	tally   tally
}

func (m *measured) measure(timer *phase.Timer, content []byte) {
	for range m.passes {
		m.archive = written(m.files, content)
	}
	timer.Lap("write-" + m.name)
	chunk := make([]byte, chunkBytes)
	for range m.passes {
		read(m.archive, &m.tally, chunk)
	}
	timer.Lap("read-" + m.name)
}

func (m *measured) report() {
	fmt.Printf("%s: archive of %d bytes crc32 %08x, %d readings of %d files, names %d, content %d, ends %d\n",
		m.name, len(m.archive), crc32.ChecksumIEEE(m.archive), m.passes, m.tally.files, m.tally.names, m.tally.bytes, m.tally.ends)
}

func main() {
	content := pool()
	all := []*measured{
		{name: "small", files: small(), passes: smallPasses},
		{name: "large", files: large(), passes: largePasses},
	}
	timer := phase.Start()
	for _, m := range all {
		m.measure(timer, content)
	}
	timer.Finish()
	for _, m := range all {
		m.report()
	}
}
