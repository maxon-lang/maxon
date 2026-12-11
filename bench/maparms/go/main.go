// The Go side of bench/maparms: the rows of strings.maxon and counts.maxon with Go's map[string]int64 and map[int64]int64,
// plus each insert row into a map made at its final size, which tells Go's growth apart from its store, and each string lookup
// row over a map whose keys are copies, as Maxon's are (a borrowed element is cloned into its map, E3900), so a hit compares
// bytes rather than finding the same pointer.
package main

import (
	"fmt"
	"hash/maphash"
	"os"
	"strconv"
	"strings"

	benchcommon "maxon.dev/bench/common"
)

const (
	operations = 1000000
	keyPrefix  = "key"
	scatter    = 2654435761
)

type size struct {
	suffix  string
	entries int
}

var sizes = []size{{"1m", 1000000}, {"62k", 62500}, {"1k", 1000}}

type outcome struct {
	value int64
	held  any
}

func (o outcome) Answer() int64 { return o.value }

func passesOf(entries int) int {
	if operations%entries != 0 {
		fmt.Fprintf(os.Stderr, "maparms: a row of %d operations over %d keys\n", operations, entries)
		os.Exit(1)
	}
	return operations / entries
}

func keyStrings(count int) []string {
	keys := make([]string, count)
	for i := range keys {
		keys[i] = keyPrefix + strconv.Itoa(i)
	}
	return keys
}

func scrambledCounts(count int) []int64 {
	keys := make([]int64, count)
	for i := range keys {
		keys[i] = int64(i) * scatter
	}
	return keys
}

func insertedKeys[K comparable](keys []K, presized bool) map[K]int64 {
	var m map[K]int64
	if presized {
		m = make(map[K]int64, len(keys))
	} else {
		m = make(map[K]int64)
	}
	for i, key := range keys {
		m[key] = int64(i)
	}
	return m
}

func copies(keys []string) []string {
	copied := make([]string, len(keys))
	for i, key := range keys {
		copied[i] = strings.Clone(key)
	}
	return copied
}

func lookUpKeys[K comparable](m map[K]int64, keys []K) outcome {
	sum := int64(0)
	for range passesOf(len(keys)) {
		for _, key := range keys {
			sum += m[key]
		}
	}
	return outcome{value: sum}
}

func insertKeys[K comparable](keys []K, presized bool) outcome {
	value := int64(0)
	var held map[K]int64
	for range passesOf(len(keys)) {
		held = insertedKeys(keys, presized)
		value += int64(len(held)) + held[keys[len(keys)-1]]
	}
	return outcome{value: value, held: held}
}

func hashKeys(seed maphash.Seed, keys []string) outcome {
	previous := uint64(0)
	changed := int64(0)
	for range passesOf(len(keys)) {
		for _, key := range keys {
			hash := maphash.String(seed, key)
			if hash != previous {
				changed++
			}
			previous = hash
		}
	}
	return outcome{value: changed}
}

func main() {
	run := benchcommon.ParseSettings("maparms")
	seed := maphash.MakeSeed()
	stringKeys := make([][]string, len(sizes))
	stringMaps := make([]map[string]int64, len(sizes))
	copiedMaps := make([]map[string]int64, len(sizes))
	countKeys := make([][]int64, len(sizes))
	countMaps := make([]map[int64]int64, len(sizes))
	for i, s := range sizes {
		stringKeys[i] = keyStrings(s.entries)
		stringMaps[i] = insertedKeys(stringKeys[i], false)
		copiedMaps[i] = insertedKeys(copies(stringKeys[i]), false)
		countKeys[i] = scrambledCounts(s.entries)
		countMaps[i] = insertedKeys(countKeys[i], false)
	}
	run.PrintClock()
	measure := func(name string, body func() outcome) {
		run.Measure(name, 0, operations, func(int) benchcommon.Result { return body() })
	}
	for i, s := range sizes {
		measure("string-lookup-"+s.suffix, func() outcome { return lookUpKeys(stringMaps[i], stringKeys[i]) })
	}
	for i, s := range sizes {
		measure("string-lookup-copies-"+s.suffix, func() outcome { return lookUpKeys(copiedMaps[i], stringKeys[i]) })
	}
	for i, s := range sizes {
		measure("string-insert-"+s.suffix, func() outcome { return insertKeys(stringKeys[i], false) })
	}
	for i, s := range sizes {
		measure("string-insert-presized-"+s.suffix, func() outcome { return insertKeys(stringKeys[i], true) })
	}
	for i, s := range sizes {
		measure("string-hash-"+s.suffix, func() outcome { return hashKeys(seed, stringKeys[i]) })
	}
	for i, s := range sizes {
		measure("count-lookup-"+s.suffix, func() outcome { return lookUpKeys(countMaps[i], countKeys[i]) })
	}
	for i, s := range sizes {
		measure("count-insert-"+s.suffix, func() outcome { return insertKeys(countKeys[i], false) })
	}
	for i, s := range sizes {
		measure("count-insert-presized-"+s.suffix, func() outcome { return insertKeys(countKeys[i], true) })
	}
}
