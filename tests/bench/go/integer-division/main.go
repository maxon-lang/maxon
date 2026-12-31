// Integer division: the Go counterpart of tests/bench/integer-division.maxon, in Go's uint32, int32, uint64 and int64.
// Go's add wraps where Maxon's is checked.
package main

import (
	"fmt"
	"os"

	"maxon/tests/bench/go/phase"
)

const (
	elements = 65536
	rounds   = 625
)

type operands struct {
	x         []uint64
	y         []uint64
	signedX   []int64
	positiveY []int64
	negativeY []int64
}

func (data *operands) push(a, b uint64, signed int64) {
	data.x = append(data.x, a)
	data.y = append(data.y, b)
	data.signedX = append(data.signedX, signed)
	data.positiveY = append(data.positiveY, int64(b))
	data.negativeY = append(data.negativeY, -int64(b))
}

func next(seed uint64) uint64 {
	return (seed*1103515245 + 12345) & 2147483647
}

func draw(seed *uint64) uint32 {
	*seed = next(*seed)
	high := (*seed >> 15) & 65535
	*seed = next(*seed)
	return uint32(high<<16 | (*seed>>15)&65535)
}

func narrowDividends() []uint32 {
	out := make([]uint32, 0)
	seed := uint64(1)
	for range elements {
		out = append(out, draw(&seed))
	}
	return out
}

func narrowDivisorData() []uint32 {
	out := make([]uint32, 0)
	seed := uint64(7)
	for range elements {
		seed = next(seed)
		out = append(out, uint32((seed>>15)&65535)+3)
	}
	return out
}

func fillSets(x, y []uint32, small, large, mixed *operands) {
	seed := uint64(3)
	choice := uint64(5)
	for i := range elements {
		a := uint64(x[i])
		b := uint64(y[i])
		smallSigned := int64(a) - 2147483648
		small.push(a, b, smallSigned)
		highA := uint64(draw(&seed) | 65536)
		largeA := highA<<32 | uint64(draw(&seed))
		highB := uint64(draw(&seed)&65535) + 1
		largeB := highB<<32 | uint64(draw(&seed))
		half := int64(largeA >> 1)
		largeSigned := half
		if largeA&1 == 1 {
			largeSigned = -half
		}
		large.push(largeA, largeB, largeSigned)
		choice = next(choice)
		if choice>>30 == 1 {
			mixed.push(largeA, largeB, largeSigned)
		} else {
			mixed.push(a, b, smallSigned)
		}
	}
}

func udiv32(x, y []uint32) uint64 {
	var mix uint64
	for r := range rounds {
		for i := range elements {
			mix ^= uint64(x[i]/y[i]) + uint64(r)
		}
	}
	return mix
}

func umod32(x, y []uint32) uint64 {
	var mix uint64
	for r := range rounds {
		for i := range elements {
			mix ^= uint64(x[i]%y[i]) + uint64(r)
		}
	}
	return mix
}

// Each divisor comes of the quotient before it, so the divisions run one after another.
func udiv32Chain(x []uint32) uint64 {
	q := uint32(1)
	var mix uint64
	for range rounds {
		for i := range elements {
			q = x[i] / ((q & 255) + 1)
			mix ^= uint64(q)
		}
	}
	return mix
}

func sdiv32(x, y []int32) int64 {
	var mix int64
	for r := range rounds {
		for i := range elements {
			mix ^= int64(x[i]/y[i]) ^ int64(r)
		}
	}
	return mix
}

func smod32(x, y []int32) int64 {
	var mix int64
	for r := range rounds {
		for i := range elements {
			mix ^= int64(x[i]%y[i]) ^ int64(r)
		}
	}
	return mix
}

func sdiv32Chain(x []int32) int64 {
	q := int32(1)
	var mix int64
	for range rounds {
		for i := range elements {
			q = x[i] / ((q & 255) + 1)
			mix ^= int64(q)
		}
	}
	return mix
}

func digits32(x []uint32, radix uint32) uint64 {
	var mix uint64
	for r := range rounds / 8 {
		for i := range elements {
			n := x[i]
			for n > 0 {
				mix ^= uint64(n) ^ (uint64(n%radix) + uint64(r))
				n /= radix
			}
		}
	}
	return mix
}

func gcd32(x, y []uint32) uint64 {
	var mix uint64
	for r := range rounds / 16 {
		for i := range elements {
			a := x[i]
			b := y[i]
			for b > 0 {
				a, b = b, a%b
			}
			mix ^= uint64(a) + uint64(r)
		}
	}
	return mix
}

func udiv64(x, y []uint64) uint64 {
	var mix uint64
	for r := range rounds {
		for i := range elements {
			mix ^= x[i]/y[i] ^ uint64(r)
		}
	}
	return mix
}

func umod64(x, y []uint64) uint64 {
	var mix uint64
	for r := range rounds {
		for i := range elements {
			mix ^= x[i]%y[i] ^ uint64(r)
		}
	}
	return mix
}

// Each dividend takes its low bits from the quotient before it, so the divisions run one after another, and both operands
// keep the size of their set.
func udiv64Fed(x, y []uint64) uint64 {
	var q, mix uint64
	for range rounds {
		for i := range elements {
			q = (x[i] ^ (q & 255)) / y[i]
			mix ^= q
		}
	}
	return mix
}

// Each divisor comes of the quotient before it and is at most 256, whatever the dividends are.
func udiv64Chain(x []uint64) uint64 {
	q := uint64(1)
	var mix uint64
	for range rounds {
		for i := range elements {
			q = x[i] / ((q & 255) + 1)
			mix ^= q
		}
	}
	return mix
}

func sdiv64(x, y []int64) int64 {
	var mix int64
	for r := range rounds {
		for i := range elements {
			mix ^= x[i]/y[i] ^ int64(r)
		}
	}
	return mix
}

func smod64(x, y []int64) int64 {
	var mix int64
	for r := range rounds {
		for i := range elements {
			mix ^= x[i]%y[i] ^ int64(r)
		}
	}
	return mix
}

func sdiv64Fed(x, y []int64) int64 {
	var q, mix int64
	for range rounds {
		for i := range elements {
			q = (x[i] ^ (q & 255)) / y[i]
			mix ^= q
		}
	}
	return mix
}

// A number's digits shrink as the loop runs, and so do the operands of Euclid's algorithm, so a set says where these two
// start.
func digits64(x []uint64, radix uint64) uint64 {
	var mix uint64
	for r := range rounds / 8 {
		for i := range elements {
			n := x[i]
			for n > 0 {
				mix ^= n ^ (n%radix + uint64(r))
				n /= radix
			}
		}
	}
	return mix
}

func gcd64(x, y []uint64) uint64 {
	var mix uint64
	for r := range rounds / 16 {
		for i := range elements {
			a := x[i]
			b := y[i]
			for b > 0 {
				a, b = b, a%b
			}
			mix ^= a ^ uint64(r)
		}
	}
	return mix
}

// lap ends the phase of the timer and prints the phase's result.
func lap[T any](t *phase.Timer, name string, mix T) {
	t.Lap(name)
	fmt.Println(name, mix)
}

func wideKernels(t *phase.Timer, set string, data *operands, radix uint64) {
	lap(t, "udiv64-"+set, udiv64(data.x, data.y))
	lap(t, "umod64-"+set, umod64(data.x, data.y))
	lap(t, "udiv64fed-"+set, udiv64Fed(data.x, data.y))
	lap(t, "sdiv64-"+set, sdiv64(data.signedX, data.positiveY))
	lap(t, "smod64-"+set, smod64(data.signedX, data.positiveY))
	lap(t, "sdiv64fed-"+set, sdiv64Fed(data.signedX, data.positiveY))
	lap(t, "sdiv64neg-"+set, sdiv64(data.signedX, data.negativeY))
	lap(t, "smod64neg-"+set, smod64(data.signedX, data.negativeY))
	lap(t, "digits64-"+set, digits64(data.x, radix))
	lap(t, "gcd64-"+set, gcd64(data.x, data.y))
}

func main() {
	t := phase.Start()
	x := narrowDividends()
	y := narrowDivisorData()
	signedX := make([]int32, 0)
	positiveY := make([]int32, 0)
	negativeY := make([]int32, 0)
	for i := range elements {
		signedX = append(signedX, int32(int64(x[i])-2147483648))
		positiveY = append(positiveY, int32(y[i]))
		negativeY = append(negativeY, -int32(y[i]))
	}
	var small, large, mixed operands
	fillSets(x, y, &small, &large, &mixed)
	// The count of the arguments and 9: 10 as benchrun runs it, and no compiler knows it, so the digit loops divide.
	radix := uint32(len(os.Args)) + 9
	lap(t, "fill", elements)
	lap(t, "udiv32", udiv32(x, y))
	lap(t, "umod32", umod32(x, y))
	lap(t, "udiv32chain", udiv32Chain(x))
	lap(t, "sdiv32", sdiv32(signedX, positiveY))
	lap(t, "smod32", smod32(signedX, positiveY))
	lap(t, "sdiv32chain", sdiv32Chain(signedX))
	lap(t, "sdiv32neg", sdiv32(signedX, negativeY))
	lap(t, "smod32neg", smod32(signedX, negativeY))
	lap(t, "digits32", digits32(x, radix))
	lap(t, "gcd32", gcd32(x, y))
	lap(t, "udiv64chain-small", udiv64Chain(small.x))
	wideKernels(t, "small", &small, uint64(radix))
	wideKernels(t, "large", &large, uint64(radix))
	wideKernels(t, "mixed", &mixed, uint64(radix))
	t.Finish()
}
