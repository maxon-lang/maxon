// Conditional choices: the Go counterpart of tests/bench/conditional-choices.maxon, in Go's uint32, uint64 and float64.
// Go's add wraps where Maxon's is checked.
package main

import (
	"fmt"

	"maxon/tests/bench/go/phase"
)

const (
	elements     = 65536
	rounds       = 3001
	span         = 1048576
	above        = 1073741824
	half         = 524288
	rare         = 10486
	common       = 1038090
	lowThird     = 349525
	highThird    = 699050
	tableEntries = 2048
)

type random struct {
	state uint64
}

func (r *random) next() uint32 {
	r.state = (r.state*1103515245 + 12345) % 2147483648
	return uint32(r.state>>10) % span
}

type pairs struct {
	first  []uint32
	second []uint32
}

func (data *pairs) push(x, y uint32) {
	data.first = append(data.first, x)
	data.second = append(data.second, y)
}

func values() []uint32 {
	rng := random{1}
	a := make([]uint32, 0)
	for range elements {
		a = append(a, rng.next())
	}
	return a
}

func floatsOf(a []uint32) []float64 {
	out := make([]float64, 0)
	for _, x := range a {
		out = append(out, float64(x))
	}
	return out
}

// The first of a pair is below the second half of the time in `uniform`, and 99% of the time in `predicted`.
func fillPairs(uniform, predicted *pairs) {
	rng := random{3}
	for range elements {
		x := rng.next()
		y := rng.next()
		uniform.push(x, y)
		if rng.next()%100 == 0 {
			predicted.push(x|above, y)
		} else {
			predicted.push(x, y|above)
		}
	}
}

func sortedTable() []uint32 {
	table := make([]uint32, 0)
	for i := range tableEntries {
		table = append(table, uint32(i)*2+1)
	}
	return table
}

func randomKeys() []uint32 {
	rng := random{5}
	keys := make([]uint32, 0)
	for range elements {
		keys = append(keys, rng.next()%(tableEntries*2))
	}
	return keys
}

func sortedKeys() []uint32 {
	keys := make([]uint32, 0)
	for i := range elements {
		keys = append(keys, uint32(i)*(tableEntries*2)/elements)
	}
	return keys
}

func minMax(data *pairs) uint64 {
	rng := random{7}
	var mix uint64
	for range rounds {
		salt := rng.next()
		for i := range elements {
			x := data.first[i] ^ salt
			y := data.second[i] ^ salt
			low := y
			if x < y {
				low = x
			}
			high := x
			if x < y {
				high = y
			}
			mix += uint64(low) + uint64(high)*2
		}
	}
	return mix
}

func clamp(a []uint32, low, high uint32) uint64 {
	rng := random{9}
	var mix uint64
	for range rounds {
		salt := rng.next()
		for i := range elements {
			v := a[i] ^ salt
			if v < low {
				v = low
			}
			if v > high {
				v = high
			}
			mix += uint64(v)
		}
	}
	return mix
}

// Moves the values below the pivot to the front, swapping each one there.
func partition(a []uint32, pivot uint32) uint64 {
	rng := random{11}
	work := make([]uint32, elements)
	var mix uint64
	for range rounds {
		salt := rng.next()
		for i := range elements {
			work[i] = a[i] ^ salt
		}
		kept := 0
		for i := range work {
			v := work[i]
			work[i] = work[kept]
			work[kept] = v
			if v < pivot {
				kept++
			}
		}
		mix += uint64(kept) + uint64(work[kept>>1]) + uint64(work[elements-1])
	}
	return mix
}

// Salts below `salts` keep the keys as they are when it is 1, so that sorted keys stay sorted.
func search(table, keys []uint32, salts uint32) uint64 {
	rng := random{13}
	var mix uint64
	for range rounds / 16 {
		salt := rng.next() % salts
		for i := range elements {
			key := keys[i] ^ salt
			low := uint32(0)
			high := uint32(tableEntries)
			for low < high {
				middle := (low + high) >> 1
				if table[middle] < key {
					low = middle + 1
				} else {
					high = middle
				}
			}
			mix += uint64(low)
		}
	}
	return mix
}

// One compare decides two updates.
func twoUses(a []uint32, key uint32) uint64 {
	rng := random{15}
	var first, second uint32
	for range rounds {
		salt := rng.next()
		for i := range elements {
			x := a[i] ^ salt
			less := x < key
			if less {
				first ^= x
			}
			if less {
				second ^= x >> 3
			}
		}
	}
	return uint64(first) + uint64(second)*span
}

// The loop carries the value, which an element changes by an amount that varies.
func update(a []uint32, limit uint32) uint32 {
	rng := random{17}
	sum := uint32(1)
	for range rounds {
		salt := rng.next()
		for i := range elements {
			x := a[i] ^ salt
			if x < limit {
				sum ^= x
			}
		}
	}
	return sum
}

// As `update`, with two operations on the side that changes the value.
func twoOperations(a []uint32, limit uint32) uint32 {
	rng := random{19}
	sum := uint32(1)
	for range rounds {
		salt := rng.next()
		for i := range elements {
			x := a[i] ^ salt
			if x < limit {
				sum = (sum >> 1) ^ x
			}
		}
	}
	return sum
}

// The float kernels' values and sums are whole numbers that a double holds exactly.
func floatMin(a []float64, limit float64) float64 {
	sum := 0.0
	for range rounds {
		for i := range elements {
			x := a[i]
			low := limit
			if x < limit {
				low = x
			}
			sum += low
		}
	}
	return sum
}

func floatClamp(a []float64, low, high float64) float64 {
	sum := 0.0
	for range rounds {
		for i := range elements {
			x := a[i]
			if x < low {
				x = low
			}
			if x > high {
				x = high
			}
			sum += x
		}
	}
	return sum
}

// The last value below the limit, carried round the loop.
func floatCarry(a []float64, limit float64) float64 {
	last := 0.0
	sum := 0.0
	for range rounds {
		for i := range elements {
			x := a[i]
			if x < limit {
				last = x
			}
			sum += last
		}
	}
	return sum
}

// lap ends the phase of the timer and prints the phase's result.
func lap[T any](t *phase.Timer, name string, mix T) {
	t.Lap(name)
	fmt.Println(name, mix)
}

func main() {
	t := phase.Start()
	a := values()
	floats := floatsOf(a)
	var uniform, predicted pairs
	fillPairs(&uniform, &predicted)
	table := sortedTable()
	unsorted := randomKeys()
	sorted := sortedKeys()
	lap(t, "fill", elements)
	lap(t, "minmax-random", minMax(&uniform))
	lap(t, "minmax-predicted", minMax(&predicted))
	lap(t, "clamp-random", clamp(a, lowThird, highThird))
	lap(t, "clamp-predicted", clamp(a, rare, common))
	lap(t, "partition-random", partition(a, half))
	lap(t, "partition-predicted", partition(a, common))
	lap(t, "search-random", search(table, unsorted, tableEntries*2))
	lap(t, "search-predicted", search(table, sorted, 1))
	lap(t, "twouses-random", twoUses(a, half))
	lap(t, "twouses-predicted", twoUses(a, common))
	lap(t, "update-random", update(a, half))
	lap(t, "update-predicted", update(a, rare))
	lap(t, "twoops-random", twoOperations(a, half))
	lap(t, "twoops-predicted", twoOperations(a, rare))
	lap(t, "floatmin-random", phase.Float(floatMin(floats, half)))
	lap(t, "floatmin-predicted", phase.Float(floatMin(floats, rare)))
	lap(t, "floatclamp-random", phase.Float(floatClamp(floats, lowThird, highThird)))
	lap(t, "floatclamp-predicted", phase.Float(floatClamp(floats, rare, common)))
	lap(t, "floatcarry-random", phase.Float(floatCarry(floats, half)))
	lap(t, "floatcarry-predicted", phase.Float(floatCarry(floats, rare)))
	t.Finish()
}
