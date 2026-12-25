package main

import (
	"fmt"

	"maxon.dev/bench/concurrency/internal/argv"
)

const defaultThreadCount = 100000

// Each goroutine does what a Doubler of spawn-many.maxon does: it owns a value and an inbox, takes the one request there, answers it on the
// channel that the request carries, and ends once its inbox is closed. Both channels hold what is sent on them, as a mailbox and a promise do.
func main() {
	threadCount := argv.Size(1, defaultThreadCount)
	replies := make([]chan int, threadCount)

	for i := 0; i < threadCount; i++ {
		inbox := make(chan chan int, 1)
		go func(index int) {
			for reply := range inbox {
				reply <- index * 2
			}
		}(i)
		replies[i] = make(chan int, 1)
		inbox <- replies[i]
		close(inbox)
	}

	sum := 0
	for _, reply := range replies {
		sum += <-reply
	}

	fmt.Println("spawn-many", sum)
}
