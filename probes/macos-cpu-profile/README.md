# Two ways of taking CPU samples on macOS, measured

For the design of the CPU profile (#740 and the wiki page `Design-cpu-profile`). Not for main: nothing here is built by the repository.

- `cprobe.c`: a program whose shares are known. `first` does 20% of the work of `first` and `second`, in bursts of 1 and 4 ms or of 100 and 400 ms with sleeps
  between them; `calls` makes short system calls (`getppid`). The handler notes a mark of the part that runs and the pc that it
  interrupted.
- Method `a`: `setitimer(ITIMER_PROF)` at 100 a second, as Go has it.
- Method `b`: a thread of the real-time policy that ticks 100 times a second and sends SIGPROF by `pthread_kill` to the working thread,
  unless that has marked itself asleep.
- `bash prove.sh` proves the instrument in 20 s. `bash run.sh idle` takes about 11 minutes and `bash run.sh load` about 6. They want a
  quiet machine.
- `out/`: the runs on arm64 macOS 27.3 with 8 processors. Each has its `table.txt`; the shares are by the thread's clock, by the mark and
  by the pc.

## What the runs show

| Short bursts, idle | true | a | b |
|---|---|---|---|
| share of `first` | 20% | 1.2 to 1.3% | 20.3 to 22.0% |
| samples in the wait | 0 | 78 to 86% | 0 |
| samples against CPU time | 1 | 0.72 to 0.76 | 0.99 to 1.01 |
| share of the short system calls | 21% (a), 17% (b) | 64 to 68% | 17 to 18% |

- With long bursts both methods are right on an idle machine.
- `a` charges whatever enters the system next: the wait, a short system call, a read of the thread's clock.
- `b` samples a thread that is ready and has no processor: beside 16 busy loops long bursts gave 1.85 times the samples that their CPU
  time is worth, with the shares still right.
- One machine, one version of macOS and one working thread. Why the system delivers the timer's signal so was not traced.
