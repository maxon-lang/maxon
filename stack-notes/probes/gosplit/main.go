package main

import ("fmt";"os";"runtime";"strconv";"sync";"time")

func main() {
	n, _ := strconv.Atoi(os.Args[1]); y, _ := strconv.Atoi(os.Args[2])
	a := make([]int64, n); b := make([]int64, n)
	var wg sync.WaitGroup; wg.Add(n)
	base := time.Now(); now := func() int64 { return int64(time.Since(base)) }
	for i := 0; i < n; i++ { go func(i int) { defer wg.Done(); a[i] = now(); for k := 0; k < y; k++ { runtime.Gosched() }; b[i] = now() }(i) }
	t1 := now(); wg.Wait(); t2 := now()
	la, fb, lb := int64(0), int64(1<<62), int64(0)
	for i := range a { la = max(la, a[i]); fb = min(fb, b[i]); lb = max(lb, b[i]) }
	fmt.Println("go", t1, "startpark", la-t1, "between", fb-la, "resumeend", lb-fb, "tail", t2-lb, "total", t2)
}
