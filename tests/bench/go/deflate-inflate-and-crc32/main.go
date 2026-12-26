// CRC-32, raw DEFLATE at three levels and inflate: the Go counterpart of tests/bench/deflate-inflate-and-crc32.maxon,
// whose inputs and compressed stream to inflate it makes byte for byte.
package main

import (
	"bytes"
	"compress/flate"
	"fmt"
	"hash/crc32"
	"io"
	"os"

	"maxon/tests/bench/go/phase"
)

const (
	inputBytes    = 4194304
	crcPasses     = 32
	inflatePasses = 4

	digitSeed   = 1
	wordSeed    = 2
	textSeed    = 3
	archiveSeed = 4
)

// draws is a MINSTD generator.
type draws struct{ state uint64 }

func (d *draws) below(bound int) int {
	d.state = d.state * 48271 % 2147483647
	return int(d.state % uint64(bound))
}

// ranked draws a rank below 2^buckets - 1, each about as often as its reciprocal.
func (d *draws) ranked(buckets int) int {
	first := 1 << d.below(buckets)
	return first - 1 + d.below(first)
}

const (
	wordBuckets   = 13
	words         = 1<<wordBuckets - 1
	followers     = 4
	shortWords    = 48
	mediumWords   = 1024
	followPercent = 45
	commaPercent  = 8
	recallOdds    = 12
	recallReach   = 32000
)

var (
	onsets = []string{"t", "t", "t", "n", "n", "s", "s", "r", "r", "h", "h", "l", "d", "c", "m", "f", "p", "g", "w", "y", "b", "v", "k", "th", "st", "ch", "pr", ""}
	vowels = []string{"e", "e", "e", "e", "a", "a", "a", "o", "o", "o", "i", "i", "i", "u", "ea", "ou", "io"}
	codas  = []string{"", "", "", "", "", "n", "n", "s", "s", "r", "r", "t", "t", "d", "l", "ng", "m", "ck"}
)

type vocabulary struct {
	words   []string
	follows []int
}

func makeVocabulary() *vocabulary {
	d := &draws{wordSeed}
	v := &vocabulary{}
	for rank := range words {
		syllables := 1
		if rank >= mediumWords {
			syllables = 2 + d.below(3)
		} else if rank >= shortWords {
			syllables = 1 + d.below(2)
		}
		word := ""
		for range syllables {
			word += onsets[d.below(len(onsets))]
			word += vowels[d.below(len(vowels))]
			word += codas[d.below(len(codas))]
		}
		v.words = append(v.words, word)
	}
	for range words * followers {
		v.follows = append(v.follows, d.ranked(wordBuckets))
	}
	return v
}

func digits() []byte {
	d := &draws{digitSeed}
	out := []byte{}
	for range inputBytes {
		out = append(out, '0'+byte(d.below(10)))
	}
	return out
}

func capitalised(word string) string {
	return string(word[0]-'a'+'A') + word[1:]
}

// english writes sentences of words drawn by rank, a word often one of the few that follow the word before, and now and
// then a passage of what was written shortly before.
func english(v *vocabulary) []byte {
	d := &draws{textSeed}
	out := []byte{}
	for len(out) < inputBytes {
		if len(out) > recallReach && d.below(recallOdds) == 0 {
			from := len(out) - 64 - d.below(recallReach-64)
			for i := range 16 + d.below(48) {
				out = append(out, out[from+i])
			}
		}
		length := 4 + d.below(18)
		previous := d.ranked(wordBuckets)
		out = append(out, capitalised(v.words[previous])...)
		for at := 1; at < length; at++ {
			if at > 1 && d.below(100) < commaPercent {
				out = append(out, ',')
			}
			out = append(out, ' ')
			if d.below(100) < followPercent {
				previous = v.follows[previous*followers+d.below(followers)]
			} else {
				previous = d.ranked(wordBuckets)
			}
			out = append(out, v.words[previous]...)
		}
		if d.below(10) == 0 {
			out = append(out, '?')
		} else {
			out = append(out, '.')
		}
		if d.below(6) == 0 {
			out = append(out, '\n', '\n')
		} else {
			out = append(out, ' ')
		}
	}
	return out[:inputBytes]
}

const (
	templateBuckets = 8
	templates       = 1<<templateBuckets - 1
	idiomBuckets    = 8
	idioms          = 1<<idiomBuckets - 1
	idiomPercent    = 20
	sourceEvery     = 4
	poolWords       = 40
)

type operand int

const (
	noOperand operand = iota
	registerOperand
	nearOperand
	farOperand
	branchOperand
	immediateOperand
	operandKinds
)

var opcodes = []byte{0x89, 0x8b, 0x8d, 0x01, 0x03, 0x29, 0x2b, 0x39, 0x3b, 0x85, 0x31, 0x21, 0x09, 0x83, 0x81, 0xc7, 0xe8, 0xe9, 0xeb, 0x74, 0x75, 0x7c, 0x7f, 0x0f, 0x50, 0x53, 0x58, 0x5b, 0xb8, 0x63, 0x69, 0xf7}

type instruction struct {
	prefix  int
	opcode  byte
	operand operand
}

type machine struct {
	d         *draws
	templates []instruction
	idioms    [][]byte
	vocab     *vocabulary
	pool      []int
}

func makeMachine(v *vocabulary) *machine {
	m := &machine{d: &draws{archiveSeed}, vocab: v}
	for range templates {
		t := instruction{prefix: m.d.below(4)}
		t.opcode = opcodes[m.d.below(len(opcodes))]
		t.operand = operand(m.d.below(int(operandKinds)))
		m.templates = append(m.templates, t)
	}
	for range idioms {
		var idiom []byte
		for range 2 + m.d.below(6) {
			idiom = m.instruction(idiom)
		}
		m.idioms = append(m.idioms, idiom)
	}
	return m
}

func appendLittle(out []byte, value int, width int) []byte {
	for range width {
		out = append(out, byte(value))
		value >>= 8
	}
	return out
}

func (m *machine) registers(mode int) byte {
	to := m.d.ranked(3)
	return byte(mode<<6 | to<<3 | m.d.ranked(3))
}

func (m *machine) instruction(out []byte) []byte {
	t := m.templates[m.d.ranked(templateBuckets)]
	switch t.prefix {
	case 0:
		out = append(out, 0x48)
	case 1:
		out = append(out, 0x4c)
	}
	out = append(out, t.opcode)
	switch t.operand {
	case noOperand:
	case registerOperand:
		out = append(out, m.registers(3))
	case nearOperand:
		out = append(out, m.registers(1))
		out = append(out, byte(8*m.d.ranked(5)))
	case farOperand:
		out = append(out, m.registers(2))
		out = appendLittle(out, m.d.below(65536), 4)
	case branchOperand:
		out = appendLittle(out, m.d.below(1048576)-524288, 4)
	case immediateOperand:
		out = appendLittle(out, m.d.ranked(12), 4)
	}
	return out
}

func (m *machine) word() string {
	return m.vocab.words[m.pool[m.d.below(len(m.pool))]]
}

func (m *machine) name() string {
	first := m.word()
	return first + capitalised(m.word())
}

// phrase is words of the pool, a space after each.
func (m *machine) phrase(count int) string {
	out := ""
	for range count {
		out += m.word() + " "
	}
	return out
}

func (m *machine) function(out []byte) []byte {
	frame := byte(16 * (1 + m.d.below(8)))
	out = append(out, 0x55, 0x48, 0x89, 0xe5, 0x48, 0x83, 0xec, frame)
	for range 6 + m.d.below(60) {
		if m.d.below(100) < idiomPercent {
			out = append(out, m.idioms[m.d.ranked(idiomBuckets)]...)
		} else {
			out = m.instruction(out)
		}
	}
	out = append(out, 0x48, 0x83, 0xc4, frame, 0x5d, 0xc3)
	for len(out)%16 != 0 {
		out = append(out, 0xcc)
	}
	return out
}

// executable writes a header, code, strings, a table of addresses and the symbols' names, padded to a page.
func (m *machine) executable(out []byte) []byte {
	out = append(out, 0x7f, 'E', 'L', 'F', 2, 1, 1)
	out = append(out, make([]byte, 57)...)
	functions := 40 + m.d.below(120)
	for range functions {
		out = m.function(out)
	}
	for range functions {
		out = append(out, m.phrase(1+m.d.below(7))...)
		out = append(out, "{}\n\x00"...)
	}
	address := 0x400000
	for range functions {
		address += 16 * (1 + m.d.below(40))
		out = appendLittle(out, address, 8)
	}
	for range functions {
		module := m.word()
		owner := m.word()
		out = fmt.Appendf(out, "%s.%s.%s\x00", module, owner, m.name())
	}
	for len(out)%4096 != 0 {
		out = append(out, 0)
	}
	return out
}

func (m *machine) source(out []byte) []byte {
	for range 10 + m.d.below(30) {
		about := m.phrase(3 + m.d.below(10))
		called := m.name()
		parameter := m.word()
		taken := capitalised(m.word())
		returned := capitalised(m.word())
		out = fmt.Appendf(out, "/// The %sof a value.\nexport function %s(%s %s) returns %s\n", about, called, parameter, taken, returned)
		for range 2 + m.d.below(12) {
			out = m.statement(out)
		}
		out = fmt.Appendf(out, "end '%s'\n\n", called)
	}
	return out
}

func (m *machine) statement(out []byte) []byte {
	switch m.d.below(4) {
	case 0:
		bound := m.word()
		called := m.name()
		return fmt.Appendf(out, "\tlet %s = %s(%s)\n", bound, called, m.word())
	case 1:
		label := m.word()
		tested := m.word()
		limit := m.d.below(1000)
		return fmt.Appendf(out, "\tif %s > %d '%s'\n\t\treturn %s\n\tend '%s'\n", tested, limit, label, m.word(), label)
	case 2:
		field := m.word()
		kept := m.word()
		added := m.word()
		return fmt.Appendf(out, "\tself.%s = try self.%s + %s otherwise panic(\"%s\")\n", field, kept, added, m.word())
	default:
		return fmt.Appendf(out, "\t// %s\n", m.phrase(4+m.d.below(14)))
	}
}

// archive is what a release holds: executables and source files, one after another, each with names of its own.
func archive(v *vocabulary) []byte {
	m := makeMachine(v)
	out := []byte{}
	for file := 0; len(out) < inputBytes; file++ {
		m.pool = m.pool[:0]
		for range poolWords {
			m.pool = append(m.pool, m.d.ranked(wordBuckets))
		}
		if file%sourceEvery == sourceEvery-1 {
			out = m.source(out)
		} else {
			out = m.executable(out)
		}
	}
	return out[:inputBytes]
}

// The compressor of the stream that both programs inflate: repeats found by a short chain of positions with the same
// three bytes, written in blocks with Huffman codes of their own.
const (
	hashSlots      = 32768
	window         = 32768
	chainSteps     = 16
	shortestRepeat = 4
	longestRepeat  = 258
	blockTokens    = 65536
	endOfBlock     = 256
	literalSymbols = 286
	distSymbols    = 30
	longestCode    = 15
	lengthOrders   = 19
	flatCodeBits   = 4
)

var (
	lengthBases = []int{3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258}
	lengthExtra = []int{0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0}
	distBases   = []int{1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577}
	distExtra   = []int{0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13}
)

type bitWriter struct {
	out   []byte
	held  int
	count int
}

func (w *bitWriter) put(value int, bits int) {
	w.held |= value << w.count
	w.count += bits
	for w.count >= 8 {
		w.out = append(w.out, byte(w.held))
		w.held >>= 8
		w.count -= 8
	}
}

func reversed(code int, bits int) int {
	out := 0
	for range bits {
		out = out<<1 | code&1
		code >>= 1
	}
	return out
}

// codeLengths are the depths of the symbols in a Huffman tree of their counts, the counts halved until none is too deep.
func codeLengths(counts []int) []int {
	weights := append([]int{}, counts...)
	used := 0
	for _, weight := range weights {
		if weight > 0 {
			used++
		}
	}
	if used < 2 {
		weights[0]++
		weights[1]++
	}
	for {
		var node, parent []int
		var open []int
		for symbol, weight := range weights {
			node = append(node, weight)
			parent = append(parent, -1)
			if weight > 0 {
				open = append(open, symbol)
			}
		}
		for len(open) > 1 {
			sum := 0
			made := len(node)
			for range 2 {
				least := 0
				for at := 1; at < len(open); at++ {
					if node[open[at]] < node[open[least]] {
						least = at
					}
				}
				sum += node[open[least]]
				parent[open[least]] = made
				open[least] = open[len(open)-1]
				open = open[:len(open)-1]
			}
			node = append(node, sum)
			parent = append(parent, -1)
			open = append(open, made)
		}
		lengths := make([]int, len(weights))
		deepest := 0
		for symbol, weight := range weights {
			if weight == 0 {
				continue
			}
			for at := symbol; parent[at] >= 0; at = parent[at] {
				lengths[symbol]++
			}
			deepest = max(deepest, lengths[symbol])
		}
		if deepest <= longestCode {
			return lengths
		}
		for symbol := range weights {
			weights[symbol] = (weights[symbol] + 1) / 2
		}
	}
}

// canonical are the codes of RFC 1951 for the lengths, their bits reversed as the stream takes them.
func canonical(lengths []int) []int {
	codes := make([]int, len(lengths))
	code := 0
	for bits := 1; bits <= longestCode; bits++ {
		for symbol, length := range lengths {
			if length == bits {
				codes[symbol] = reversed(code, bits)
				code++
			}
		}
		code <<= 1
	}
	return codes
}

func placeOf(bases []int, value int) int {
	at := len(bases) - 1
	for bases[at] > value {
		at--
	}
	return at
}

// huffman is the code of one alphabet: each symbol's length and its bits.
type huffman struct{ lengths, codes []int }

func huffmanOf(counts []int) huffman {
	lengths := codeLengths(counts)
	return huffman{lengths, canonical(lengths)}
}

func (h huffman) put(symbol int, w *bitWriter) {
	w.put(h.codes[symbol], h.lengths[symbol])
}

// putBased writes the code of the base that value falls in, the bases' symbols counted from first, and what value is
// above it.
func (h huffman) putBased(value int, first int, bases []int, extra []int, w *bitWriter) {
	at := placeOf(bases, value)
	h.put(first+at, w)
	w.put(value-bases[at], extra[at])
}

// A token is a literal byte, or a repeat: its length above 16 bits and its distance below.
func writeBlock(w *bitWriter, tokens []int, last int) {
	literals := make([]int, literalSymbols)
	distances := make([]int, distSymbols)
	literals[endOfBlock] = 1
	for _, token := range tokens {
		if token < 65536 {
			literals[token]++
		} else {
			literals[endOfBlock+1+placeOf(lengthBases, token>>16)]++
			distances[placeOf(distBases, token&65535)]++
		}
	}
	literal := huffmanOf(literals)
	distant := huffmanOf(distances)
	w.put(last, 1)
	w.put(2, 2)
	w.put(literalSymbols-257, 5)
	w.put(distSymbols-1, 5)
	w.put(lengthOrders-4, 4)
	// The code of code lengths gives every length 4 bits and uses no repeat: its first three in writing order are the repeats.
	for at := range lengthOrders {
		if at < 3 {
			w.put(0, 3)
		} else {
			w.put(flatCodeBits, 3)
		}
	}
	for _, length := range append(append([]int{}, literal.lengths...), distant.lengths...) {
		w.put(reversed(length, flatCodeBits), flatCodeBits)
	}
	for _, token := range tokens {
		if token < 65536 {
			literal.put(token, w)
			continue
		}
		literal.putBased(token>>16, endOfBlock+1, lengthBases, lengthExtra, w)
		distant.putBased(token&65535, 0, distBases, distExtra, w)
	}
	literal.put(endOfBlock, w)
}

func squeeze(data []byte) []byte {
	head := make([]int, hashSlots)
	before := make([]int, window)
	w := &bitWriter{}
	var tokens []int
	// head and before hold positions counted from 1, 0 being none.
	note := func(at int) {
		if at+3 > len(data) {
			return
		}
		slot := (int(data[at])<<10 ^ int(data[at+1])<<5 ^ int(data[at+2])) % hashSlots
		before[at%window] = head[slot]
		head[slot] = at + 1
	}
	at := 0
	for at < len(data) {
		length, distance := 0, 0
		note(at)
		if at+3 <= len(data) {
			next := before[at%window]
			limit := min(longestRepeat, len(data)-at)
			for step := 0; step < chainSteps && next > 0 && at-(next-1) < window; step++ {
				from := next - 1
				same := 0
				for same < limit && data[from+same] == data[at+same] {
					same++
				}
				if same > length {
					length, distance = same, at-from
				}
				next = before[from%window]
			}
		}
		if length >= shortestRepeat {
			tokens = append(tokens, length<<16|distance)
			for i := 1; i < length; i++ {
				note(at + i)
			}
			at += length
		} else {
			tokens = append(tokens, int(data[at]))
			at++
		}
		if len(tokens) == blockTokens && at < len(data) {
			writeBlock(w, tokens, 0)
			tokens = tokens[:0]
		}
	}
	writeBlock(w, tokens, 1)
	w.put(0, 7)
	return w.out
}

type input struct {
	name    string
	content []byte
	stream  []byte
	packed  [][]byte
	crc     uint32
}

var levels = []struct {
	name  string
	level int
}{{"quick", flate.BestSpeed}, {"normal", 6}, {"smallest", flate.BestCompression}}

func check(err error) {
	if err != nil {
		panic(err)
	}
}

func deflated(content []byte, level int) []byte {
	var out bytes.Buffer
	w, err := flate.NewWriter(&out, level)
	check(err)
	_, err = w.Write(content)
	check(err)
	check(w.Close())
	return out.Bytes()
}

func inflated(stream []byte) []byte {
	content, err := io.ReadAll(flate.NewReader(bytes.NewReader(stream)))
	check(err)
	return content
}

func measure(t *phase.Timer, in *input) {
	for range crcPasses {
		in.crc = crc32.Update(in.crc, crc32.IEEETable, in.content)
	}
	t.Lap("crc32 " + in.name)
	for _, l := range levels {
		in.packed = append(in.packed, deflated(in.content, l.level))
		t.Lap("deflate-" + l.name + " " + in.name)
	}
	for range inflatePasses {
		if len(inflated(in.stream)) != len(in.content) {
			panic("the inflated content has another length")
		}
	}
	t.Lap("inflate " + in.name)
}

func main() {
	v := makeVocabulary()
	inputs := []*input{
		{name: "digits", content: digits()},
		{name: "text", content: english(v)},
		{name: "archive", content: archive(v)},
	}
	for _, in := range inputs {
		in.stream = squeeze(in.content)
	}
	t := phase.Start()
	for _, in := range inputs {
		measure(t, in)
	}
	t.Finish()

	// The round trips are checked after the time of the work: what is printed here must not differ between the languages,
	// and the compressed sizes, which do, go to standard error.
	for _, in := range inputs {
		for _, packed := range append(in.packed, in.stream) {
			if !bytes.Equal(inflated(packed), in.content) {
				panic("a round trip of " + in.name + " gave other content")
			}
		}
		fmt.Printf("%s: crc32 %08x, %d passes %08x, stream of %d bytes crc32 %08x\n",
			in.name, crc32.ChecksumIEEE(in.content), crcPasses, in.crc, len(in.stream), crc32.ChecksumIEEE(in.stream))
		fmt.Fprintf(os.Stderr, "go %s compressed: quick %d normal %d smallest %d of %d\n",
			in.name, len(in.packed[0]), len(in.packed[1]), len(in.packed[2]), len(in.content))
	}
}
