# The macOS run of three changes to the runtime, and what a reserved register costs

Not for main. The three changes, as they will land, are the commits under this one: a library's code runs on the worker thread's stack; a stop of
a green thread needs 512 bytes of its stack; the debugger and the profiler know a frame by its distance from its stack's end. They pass on x64 Linux
and Windows, and partly on arm64 Linux under qemu. **On macOS they were compiled and never run.**

Three checkouts beside each other, each built with `./tools/gate.sh build`:

| directory | commit | what it is |
|---|---|---|
| `main` | `7b0237d0` | main under the three changes |
| `stack` | this branch, `wip/718-mac-run` | the three changes |
| `x28` | `wip/718-x28` | the same with x28 taken from the register allocator, as stacks that grow will need |

## 1. The tests, about half an hour

```sh
cd stack && ./stack-notes/macos-run.sh tests
```

Every line must begin with `ok`. The script goes on after a failure, names its log (`mac-run-<step>.log`) and ends with exit 1. The steps: cases of
`tests/runtime` on stops, switches, calls that leave the stack, faults, dumps and clocks; the tests of backend, debugger and four driver files; a hello world's
parts; and three builds of the compiler by a compiler that is stopped again and again, which must give the image that a plain build gives.

A failure to look at first: a case that hangs or loses a register under many stops (`a-stop-gives-every-register-back-whole-...`), a fault inside a library with no trace
or a wrong one (`a-fault-in-a-library-s-code-...`), a quit signal's listing (`a-quit-signal-*`). If a case fails, run it on `main` too, where it exists there.

## 2. The timings, on a quiet machine, about 20 minutes

```sh
./stack/stack-notes/macos-run.sh times main stack x28
```

It takes the arms in turn for 7 rounds after one that is thrown away, and prints median, least and most for each. `main` against `stack` says what the three changes cost.
`stack` against `x28` says what the register costs: the compiler for arm64 has 31% more spills without it, and 0.1% less text. A cost of more than 3% in nbody, fannkuch-redux,
spectral-norm or `self` is worth knowing before stacks that grow are built on it. `ROUNDS=3` makes it shorter.

A program that ends with a code other than 0 has it at the end of its line: `fannkuch-redux` ends with its answer, 51 for 11. Any other program that shows one
has failed in the same way in every arm.
