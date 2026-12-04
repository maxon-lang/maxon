// Command gobench is the baseline of bench/push: a slice cut to length 0 and filled again by append, element by element, into
// the capacity it keeps, of 4096 bytes and of 4096 ints.
package main

import (
	"fmt"
	"os"
	"strconv"
	"time"
)

const laneElements = 4096

func lane(name string, rounds int, started time.Time, sum int) {
	perRound := time.Since(started).Nanoseconds() / int64(rounds)
	fmt.Printf("result %s %d ns %d ps/element  (sum %d)\n", name, perRound, perRound*1000/laneElements, sum)
}

func main() {
	rounds := 20000
	if len(os.Args) > 1 {
		rounds, _ = strconv.Atoi(os.Args[1])
	}
	bytes := make([]byte, 0, laneElements)
	sum, started := 0, time.Now()
	for r := 0; r < rounds; r++ {
		bytes = bytes[:0]
		for i := range laneElements {
			bytes = append(bytes, byte((i+r)%251))
		}
		sum += int(bytes[r%laneElements])
	}
	lane("push-bytes-4k", rounds, started, sum)
	words := make([]int, 0, laneElements)
	sum, started = 0, time.Now()
	for r := 0; r < rounds; r++ {
		words = words[:0]
		for i := range laneElements {
			words = append(words, i+r)
		}
		sum += words[r%laneElements]
	}
	lane("push-words-4k", rounds, started, sum)
}
