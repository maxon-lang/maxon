//go:build windows

// vaprobe times the calls of runtime/green.maxon newStack and releaseStack alone, per batch of stacks.
// vaprobe <count> <reserve KiB> <guard KiB, 0 none> <free: fifo|lifo> <hint: 0|1>
package main

import (
	"fmt"
	"os"
	"strconv"
	"syscall"
	"time"
	"unsafe"
)

var k = syscall.NewLazyDLL("kernel32.dll")
var alloc, free = k.NewProc("VirtualAlloc"), k.NewProc("VirtualFree")

func must(r uintptr, e error) uintptr {
	if r == 0 {
		fmt.Println("refused:", e)
		os.Exit(1)
	}
	return r
}

func main() {
	num := func(i int) uintptr {
		v, e := strconv.Atoi(os.Args[i])
		if e != nil {
			panic(e)
		}
		return uintptr(v)
	}
	n, reserve, guard := int(num(1)), num(2)<<10, num(3)<<10
	lifo, hint := os.Args[4] == "lifo", num(5) == 1
	lows := make([]uintptr, n)
	const batches = 8
	step := n / batches
	next := uintptr(0x100000000000) // hint 1: the caller names each address, so the system searches for none
	for b := 0; b < batches; b++ {
		var d [4]time.Duration
		for i := b * step; i < (b+1)*step; i++ {
			at := uintptr(0)
			if hint {
				at = next
				next += reserve
			}
			t0 := time.Now()
			r, _, e := alloc.Call(at, reserve, 0x2000, 4)
			low := must(r, e)
			t1 := time.Now()
			top := low + reserve - 4096
			r, _, e = alloc.Call(top, 4096, 0x1000, 4)
			must(r, e)
			t2 := time.Now()
			if guard > 0 {
				r, _, e = alloc.Call(top-guard, guard, 0x1000, 0x104)
				must(r, e)
			}
			t3 := time.Now()
			*(*byte)(unsafe.Pointer(top + 4000)) = 1
			t4 := time.Now()
			lows[i] = low
			d[0] += t1.Sub(t0)
			d[1] += t2.Sub(t1)
			d[2] += t3.Sub(t2)
			d[3] += t4.Sub(t3)
		}
		s := time.Duration(step)
		fmt.Printf("live %7d: reserve %6d commit %6d guard %6d touch %6d ns/stack\n", (b+1)*step, d[0]/s, d[1]/s, d[2]/s, d[3]/s)
	}
	for b := 0; b < batches; b++ {
		t0 := time.Now()
		for i := b * step; i < (b+1)*step; i++ {
			at := i
			if lifo {
				at = batches*step - 1 - i
			}
			r, _, e := free.Call(lows[at], 0, 0x8000)
			must(r, e)
		}
		fmt.Printf("live %7d: release %6d ns/stack\n", (batches-b)*step, time.Since(t0)/time.Duration(step))
	}
}
