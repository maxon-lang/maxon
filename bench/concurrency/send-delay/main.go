package main

import (
	"fmt"
	"os"
	"sync"
	"time"

	"maxon.dev/bench/concurrency/internal/argv"
)

const (
	defaultTasks        = 64
	defaultPerTask      = 5000
	defaultHandlerNanos = 1000
	// The places a Maxon service has before it slows its senders.
	sinkChannelCapacity = 64
	// A bucket is a microsecond of delay, and the last holds every longer one.
	bucketCount = 200000
	perMille    = 1000
	median      = 500
	tail        = 990
)

type sink struct {
	delays  []int
	handled int
}

func (s *sink) consume(messages <-chan time.Time, handler time.Duration, done chan<- struct{}) {
	for sentAt := range messages {
		started := time.Now()
		bucket := int(started.Sub(sentAt) / time.Microsecond)
		if bucket >= bucketCount {
			bucket = bucketCount - 1
		}
		s.delays[bucket]++
		for time.Since(started) < handler {
		}
		s.handled++
	}
	close(done)
}

// delayAt is the delay in microseconds that so many of a thousand messages did not pass.
func (s *sink) delayAt(share int) int {
	wanted := s.handled * share / perMille
	seen := 0
	for micros, held := range s.delays {
		seen += held
		if seen >= wanted {
			return micros
		}
	}
	return bucketCount
}

func main() {
	tasks := argv.Size(1, defaultTasks)
	perTask := argv.Size(2, defaultPerTask)
	handler := time.Duration(argv.Size(3, defaultHandlerNanos))

	messages := make(chan time.Time, sinkChannelCapacity)
	done := make(chan struct{})
	received := &sink{delays: make([]int, bucketCount)}
	go received.consume(messages, handler, done)

	var wg sync.WaitGroup
	wg.Add(tasks)
	for t := 0; t < tasks; t++ {
		go func() {
			defer wg.Done()
			for m := 0; m < perTask; m++ {
				messages <- time.Now()
			}
		}()
	}
	wg.Wait()
	close(messages)
	<-done

	fmt.Fprintf(os.Stderr, "delay from send to handler: p50 %d us, p99 %d us\n", received.delayAt(median), received.delayAt(tail))
	fmt.Println("send-delay", received.handled)
}
