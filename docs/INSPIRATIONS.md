# Inspirations and Credits

Maxon takes ideas from many languages, projects and papers. This page names the main ones and says what Maxon took from
each. A credit here is Maxon's thanks, and not an endorsement of Maxon by the project it names.

## The Language

- **[Hylo](https://hylo-lang.org).** Ownership in Maxon owes most to Hylo: mutable value semantics, and the ways a
  parameter is passed ([Ownership and Borrowing](LANGUAGE_REFERENCE.md#ownership-and-borrowing)). The ideas are described in
  [Implementation Strategies for Mutable Value Semantics](https://www.jot.fm/contents/issue_2022_02/article2.html)
  by Racordon, Shabalin, Zheng, Abrahams and Saeta (2022).
- **[Vale](https://vale.dev/vision/vision).** A value that must be ended by calling one of several methods, such as a commit or
  a rollback, comes from Vale, which calls it
  [Higher RAII](https://verdagon.dev/blog/higher-raii-uses-linear-types) ([Destructors](LANGUAGE_REFERENCE.md#destructors)).
  Safe calls of C ([Foreign Libraries](LANGUAGE_REFERENCE.md#foreign-libraries)) take their idea from
  [Fearless FFI](https://verdagon.dev/blog/fearless-ffi) by Evan Ovadia (2022): unsafe C code is kept away from the memory of
  the safe program, and data is copied across and not shared. A separate process is one of the ways that the article proposes,
  and Maxon runs each library in a process of its own.
- **[wasmtime](https://docs.wasmtime.dev/api/wasmtime/struct.Caller.html).** A function that C calls gets the library value as its first
  parameter, and reaches through it the library and the state that the program keeps there
  ([Functions That C Calls](LANGUAGE_REFERENCE.md#functions-that-c-calls)). It is the `Caller` that wasmtime gives a function of the host.
- **[Verona](https://github.com/microsoft/verona).** A service handles its messages as the behaviours of Verona's concurrency
  model, described in
  [When Concurrency Matters: Behaviour-Oriented Concurrency](https://www.microsoft.com/en-us/research/publication/when-concurrency-matters-behaviour-oriented-concurrency)
  by Cheeseman et al. (2023).
- **[Pony](https://tutorial.ponylang.io/runtime-basics/backpressure).** When a service falls behind, the runtime slows the
  services that send to it, as Pony's runtime does with its actors.
- **[Go](https://go.dev).** Green threads run on Go's model, and an `export` is visible to the directory tree around it, as a
  package under Go's `internal/` is.
- **[Swift](https://github.com/swiftlang/swift-foundation/blob/main/Proposals/0007-swift-subprocess.md).** The API that starts
  and manages child processes is modelled on Swift's `Subprocess`.
- **[Zig](https://ziglang.org).** The rules for the bytes that a source file may hold are Zig's, with two more.
- **Null at the C boundary.** That a declaration says where C may give or take null
  ([Null](LANGUAGE_REFERENCE.md#null)) follows the nullability that Swift's ClangImporter carries and Rust's
  `Option<NonNull<T>>`.

## The Runtime and the Standard Library

- **[Go](https://go.dev).** The scheduler, the event queue under input and output, and the heap's page allocator follow Go's
  runtime, and the CPU profile that a program takes of itself follows its `runtime/pprof`. In the library, the DNS client and the arithmetic of the P-256 curve follow Go's packages, and `Map` has the design of
  [Go's maps](https://go.dev/blog/swisstable).
- **[TCMalloc](https://google.github.io/tcmalloc/design.html).** Freed memory moves between threads in batches, as in
  TCMalloc's transfer cache.
- **[Driftsort](https://github.com/Voultapher/driftsort)**, by Orson Peters and Lukas Bergdoll. The stable `Array.sort` is of the
  same family as this sort of Rust's standard library. The order in which it merges is that of powersort, from
  [Nearly-Optimal Mergesorts](https://arxiv.org/abs/1805.04154) by Munro and Wild (2018).
- **[Pattern-defeating Quicksort](https://arxiv.org/abs/2106.05123)**, by Orson Peters (2021), is the algorithm of
  `Array.sortUnstable`.
- **[Two-way string-matching](https://en.wikipedia.org/wiki/Two-way_string-matching_algorithm)**, by Crochemore and Perrin
  (1991), is what a search for a long string goes over to when its first tries fail.
- **[BearSSL](https://www.bearssl.org/constanttime.html)**, by Thomas Pornin. AES in software takes the form of BearSSL's, whose
  time does not depend on the key or the data.
- **[fiat-crypto](https://github.com/mit-plv/fiat-crypto).** The field multiplications of the P-256 curve are fiat-crypto's. Where a
  scalar is secret, points are added with the
  [complete addition formulas for prime order elliptic curves](https://eprint.iacr.org/2015/1060) of Renes, Costello and
  Batina (2015).

## The Compiler and Its Tools

- **[The Go compiler](https://github.com/golang/go/tree/master/src/cmd/compile/internal/ssa/_gen).** The compiler's rewrites and its
  selection of instructions are written in a small rule language after Go's. A division leaves out its test for -1 where the
  ranges of its operands exclude the one pair that faults, as Go's does.
- **[LLVM](https://llvm.org).** On an x64 processor that divides 64 bits slowly, a division of two words that both lie in 32 bits
  divides there, as LLVM does for the processors that it is told to compile for.
- **[Go's linker](https://pkg.go.dev/cmd/link), [lld](https://lld.llvm.org) and Microsoft's `link`.** A
  [static library](LANGUAGE_REFERENCE.md#static-libraries) is linked by Maxon's own linker. As Go's does, it reads COFF, ELF
  and Mach-O objects into one model and takes members of the libraries until nothing changes, the routines that a compiler
  expects among them. It looks each name up from the first library on, as lld does, and leaves out a COMDAT section that
  nothing refers to, as lld and `link` do with `/OPT:REF`. Its table of the addresses that code reads has one word for each
  target, as lld's has.
- **Union representation (niche, image, pair, tagged word).** That a pattern which no value of a payload has stands for the
  case without one follows Rust's [layout of enums](https://doc.rust-lang.org/nightly/nightly-rustc/rustc_abi/index.html).
  So does holding a number that has no such pattern as a scalar pair, two words in two registers and no box
  ([Representation](LANGUAGE_REFERENCE.md#representation)), with Go's
  [register ABI](https://github.com/golang/go/blob/master/src/cmd/compile/abi-internal.md), which passes a struct field by
  field, beside it.
- **SSA form.** The compiler builds it by the method of
  [Cytron, Ferrante, Rosen, Wegman and Zadeck](https://www.cs.utexas.edu/~pingali/CS380C/2007fa/papers/ssa.pdf) (1991), and finds
  dominators with
  [A Simple, Fast Dominance Algorithm](https://www.cs.tufts.edu/comp/150FP/archive/keith-cooper/dom14.pdf) by Cooper, Harvey and
  Kennedy in a small function and with Lengauer and Tarjan's algorithm in a large one. Which values are live follows
  [Computing Liveness Sets for SSA-Form Programs](https://core.ac.uk/download/49995972.pdf) by Brandner et al. (2011).
- **[cgo](https://pkg.go.dev/cmd/cgo) and [bindgen](https://github.com/rust-lang/rust-bindgen).** `maxon safeffi generate`
  ([CLI_REFERENCE](CLI_REFERENCE.md)) writes the declarations of a C library from its header, as bindgen does for Rust. That the
  names of C stay as they are and belong to the one module that wraps the library follows Go's cgo.
- **Generated test programs.** The compiler is tested on random programs whose right answer is known by construction, an idea of
  [Csmith](https://github.com/csmith-project/csmith). Some of the generators turn on a random half of their features in each run, as in
  [Swarm Testing](https://www.cefns.nau.edu/~adg326/issta12.pdf) by Groce et al. (2012).
- **[Miri](https://github.com/rust-lang/miri).** An interpreter that checks the ownership rules as a program runs judges what the
  compiler accepted, as Miri does for Rust.
- **Concurrency tests.** The search for a schedule that breaks the runtime draws many of its schedules by the method of
  [A Randomized Scheduler with Probabilistic Guarantees of Finding Bugs](https://www.microsoft.com/en-us/research/?p=158870)
  by Burckhardt et al. (2010), and data races are found by that of
  [FastTrack](https://cacm.acm.org/research/fasttrack-efficient-and-precise-dynamic-race-detection) by Flanagan and Freund (2009).
- **The simulated system.** Running a program over a made system in one process, from one seed that decides every choice and every fault,
  comes from [FoundationDB's simulation](https://apple.github.io/foundationdb/testing.html) and
  [TigerBeetle's VOPR](https://github.com/tigerbeetle/tigerbeetle/blob/main/docs/internals/vopr.md), which makes only the faults that the
  program must bear. Short transfers as something a test asks for come from Go's
  [`testing/iotest`](https://pkg.go.dev/testing/iotest). Maxon draws the line at the system call, so the runtime under test is the one
  that ships, and each fault is one that Linux may make.
