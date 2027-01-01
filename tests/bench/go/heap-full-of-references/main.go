// A heap full of references: the Go counterpart of tests/bench/heap-full-of-references.maxon. A func value is a pointer to
// its closure, and a clone of one is a copy of that pointer. Go's add wraps where Maxon's is checked.
package main

import (
	"fmt"

	"maxon/tests/bench/go/phase"
)

const (
	nodeCount    = 800000
	closureCount = 160000
	rounds       = 40
)

type step func() uint32

type node struct {
	a, b, c, d, e, f step
	id               uint32
}

//go:noinline
func constant(value uint32) step {
	return func() uint32 { return value }
}

//go:noinline
func combined(shared step) step {
	first, second, third, fourth := shared, shared, shared, shared
	return func() uint32 { return first() + second() + third() + fourth() }
}

func walked(nodes []*node, steps []step) uint64 {
	var total uint64
	for _, n := range nodes {
		total += uint64(n.a()) + uint64(n.f()) + uint64(n.id)
	}
	for _, s := range steps {
		total += uint64(s())
	}
	return total
}

func main() {
	t := phase.Start()
	shared := constant(1)
	var nodes []*node
	for i := uint32(0); i < nodeCount; i++ {
		nodes = append(nodes, &node{a: shared, b: shared, c: shared, d: shared, e: shared, f: shared, id: i})
	}
	var steps []step
	for range closureCount {
		steps = append(steps, combined(shared))
	}
	t.Lap("fill")
	var total uint64
	for range rounds {
		total += walked(nodes, steps)
	}
	t.Lap("walk")
	fmt.Println(total)
	t.Finish()
}
