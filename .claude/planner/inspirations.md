# What inspired each part of Maxon

The planner reads this before it designs a fix. Each row names the language or system a part of Maxon
was taken from, and where the repository says so. Before ruling, find how that source solved the same
problem — its design documents, its source, the papers behind it — and say in the ruling what was
learned, what is adopted and why Maxon departs where it does.

Rows marked *candidate* have no stated inspiration in the repository; they name the prior art most worth
reading. Cite them as references, never as decisions already made.

## Stated inspirations

| Part of Maxon | Source | What was taken | Where the repository says so |
|---|---|---|---|
| Memory model, regions | Project Verona (Reggio regions, OOPSLA'23) | static region types; `isolated` / `immutable`; types carry no capability; closures as objects with fields | wiki `Design-verona-regions`; #30 |
| Services, `acquire` | Verona behaviour-oriented concurrency | a service is a cown, a message a behaviour; `acquire` is Verona's `when` | `Design-verona-regions`; `docs/internals/cown-runtime.md` |
| The cown queue | MCS lock | the behaviour chain | `docs/internals/cown-runtime.md` |
| Capabilities (first design, withdrawn) | Pony | kept: automatic recovery of fresh regions, right-hand-side-first evaluation, ownership transfer | `Design-verona-regions` |
| Scheduler, green threads | Go runtime (GMP) | ported function by function (`runqget`, `findRunnable`, `sysmon`, `wakep`, `checkdead`); `MAXON_MAX_PROCS` is `GOMAXPROCS` | `runtime/sched.maxon`; `specs/sched-runqueue.md` |
| Green-thread stacks | Go | 8 KiB seed, `morestack`, `shrinkstack`, `stackPreempt`, `gopark`, `nosplit` | #148; `runtime/green.maxon`; `specs/stack-guard-pages.md` |
| `awaitAny`, sends, deadlock check | Go | `awaitAny` is `selectgo`; a send with no timeout is a blocking send; `checkdead` | `specs/await-any.md`; `specs/services.md` |
| Cancellation | Go | cooperative cancellation; a `SharedValue` read stands in for an atomic or `context` | `Design-verona-regions` |
| Network poller | Go netpoll | `netpollinit`, `netpollBreak`, `netpoll` | `runtime/eventqueue.maxon` |
| Allocator | Go mheap / mcentral | 68 size classes, 8 KiB chunks, `lfstack`, per-processor span caches | `specs/slab-allocator.md`; `docs/internals/memory-allocator.md` |
| Hashing | Go `hash/maphash` | `Hasher` in maphash's shape; per-process seeds; `==` on a Map or Set refused | `stdlib/core/Hasher.maxon`; #78; wiki `Design-hashing` |
| Array growth | Go `nextslicecap` | double below 256 elements, then ease toward 1.25× | `docs/optimization-log.md` |
| Sorting | Rust driftsort (Peters and Bergdoll, 2024) | the same family | `stdlib/collections/array/driftsort.maxon` |
| Packages, name scope | Go, Rust | a directory is a namespace as Go's package block; a package is a marked subtree as a crate; no overloading, as in Go | `Design-verona-regions`; wiki `Design-packages`; `specs/top-level-name-scope.md` |
| Shifts, integers | Go | the left operand's type decides the fill; a negative count panics | `specs/bitwise-operators.md` |
| Float printing | Python, JavaScript, Rust, Go, Swift, Java | shortest round-trip; `%g` from C and Python | `specs/sin.md`; `maxon-bin/ast/floats.maxon` |
| Literal protocols, ordering | Swift | the `ExpressibleBy…Literal` pattern; `isTotallyOrdered` | `specs/primitive-comparable.md` |
| Stdlib shapes | Swift (`Subprocess`, `CharacterSet`); Go (`log/slog`, `net.Error.Timeout`, `bufio`, `strconv`) | API shapes | `stdlib/system/subprocess/Subprocess.maxon`; `stdlib/text/characterset/CharacterSet.maxon`; `specs/logger.md` |
| Generics | Go | per-instantiation bodies (#106); `Map` measured against Go (#82) | #106; #82 |
| Inlining budget | Go's inline cost model | studied for #114; the depth cap was kept, and one cost budget is on the Backlog (#120) | #114; #120 |
| Build tooling | Go | `--define` as `-ldflags -X`; `lint` apart from `build`, as `go vet` from `go build` | `docs/RELEASING.md`; `docs/optimization-log.md` |
| Deterministic output, the environment gate | Go `reproduciblebuilds_test`, `reflectdata`, `-trimpath` | fixed inputs compiled under varied environments and compared byte for byte, with more axes than Go has; lists sorted by name before they are written; a file identified by its path inside its tier, not its disk path | `plans/determinism.md` |
| Process trees | Windows job objects; Linux child subreaper (tini, containerd-shim); Go `os.Process` (pidfd, WNOWAIT pin); macOS process groups and `proc_pidinfo` parent unique ids | a run's tree is what the job holds on Windows; on Linux a reaper per run sets `PR_SET_CHILD_SUBREAPER`, reaps every adopted orphan at once and relays its one child's exit to the program (tini, containerd-shim); a process is identified by its pidfd and start time, and the run's child is pinned with `waitid` `WEXITED\|WNOWAIT` while it is signalled, so its id cannot be reused (Go's `pidfdWait` and `blockUntilWaitable`); on macOS, which has no subreaper, job or usable coalition, a tree is decided in one place: a process is in it when it is a live member of a held process group (one whose leader is our unreaped child, or which holds our anchor process), its parent is in the tree and alive, or its parent unique id names a process the end knows | `docs/DIFFERENCES.md`; `runtime/linux_reaper.maxon`; `runtime/macos_anchor.maxon`; #629; #658 |
| Profiler | Go `sigprof` / `setThreadCPUProfiler`; Delve's stopped-thread walk | each thread's CPU clock is polled at the rate and charged as Go charges it (owed = floor((cpu − charged) / period); a thread is held and walked only when it owes a sample, its first reading the baseline and its ledger started a random part of a period below it, as Go's timer first expires at a random point of its period); the sampler is out of process, starts the program through the debugger's `ProgramChild`, and walks a held thread through a memory over the target, with the debugger's one walk, so there is no `SIGPROF` | `stdlib/system/sampler/Sampler.maxon`; `maxon-bin/debugger/profile_*.maxon`; maxon-lang/maxon#417 |
| A thread in system code | Go `m.libcallsp` | the import-call record is the runtime contract: its sp is the owner flag (set first, cleared last) and its pc the validity flag (set last, cleared first); a thread is `system` when its pc is outside the image | maxon-lang/maxon#417 |
| Signals, faults, exceptions | Go | `sigtable`'s flags per signal (notify, kill, throw, panic, default, setstack, unblock, ign) and its words, `initsig` making `sighandler` the action of each signal that throws or panics, `sighandler`'s panic and throw paths (`fatal error: <words>` and the listing, exit 2), `sigtrampgo`'s contextless thread, `isAsyncSafePoint`'s `asyncPreemptStack`, `preemptM`'s exception test (#79249), and `signal_windows.go`'s `isgoexception`, `preventErrorDialogs` and `lastcontinuehandler` | the `signal` rows of `maxon-bin/backend/abi.tsv`, generated into `maxon-bin/target`'s `signalTable` and `runtime/layout_gen.maxon`; `maxon-bin/backend/entry*.maxon` (the fault handlers and their installation), `maxon-bin/target/faults.maxon` (the Windows codes); `runtime/green.maxon`'s `stopFinding`, `runtime/monitor.maxon`'s `preemptThread`; `docs/DIFFERENCES.md` |
| Duplication scanner (`dupescan`) | MOSS (winnowing; departed from); `dupl` (syntax units; sibling unit sequences by total size; departed from: its groups are equivalence classes); NiCad (partial abstraction: values normalised, called names and labels kept); Basit & Jarzabek's Clone Miner (structural clones; departed from: a repeating run counts one period); CCFinder and CCFinderX, and Baxter's CloneDR (clone classes by hashing normalised sequences); Benson's Tandem Repeats Finder and Kolpakov-Kucherov runs (a repeating stretch counts one period); Bron–Kerbosch with Tomita pivot and Eppstein–Löffler–Strash; Helly's theorem on intervals | one fingerprint per statement, of its first 12 alike tokens within its block, in place of winnowing; repeated tokens measured from the fragment alone (RNR), taken as a measurement and not as a filter; a place is whole statements of one callable, a run of consecutive whole callables, or a whole callable of a family; a repeating stretch of statements or of callables, by shape or by alignment, counts one period; groups are the maximal cliques of verified copies, not equivalence classes; a group's place in a member is the first stretch its copies toward all the others share (Helly on intervals, each shrunk by the size); families are clone classes of small whole callables, hashed by alike keys and confirmed token for token, while every other verdict stays per pair | `docs/COMPILER.md` ("Packages"); `maxon-bin/dupescan/`; #491 |
| Debugger front ends | Delve; gdb/MI; LLDB | the terminal, the batch and the tool front ends are clients of one debugger service (Delve); every answer ends with a prompt line and the program's output arrives as records in the same stream (gdb/MI, as `ready` and `output`); a breakpoint keeps one condition per owner (Delve's breaklets) | #407, #411 |
| Debug adapter | Delve `service/dap`; the old compiler's `Debug/Dap` | the adapter is one more front end on the debugger service, answers a motion at once and reports the stop as an event, resets variable handles on each resume, and builds what it launches into a temporary binary (Delve's `debug`/`exec`/`test` modes) | #411 |
| MCP server | the MCP specification; gopls `mcp`; the Go MCP SDK | the protocol and its transports; tools as a table over the compiler's own commands | #407 |
| Context parameters (proposed) | Dagger | compile-time wiring as the comparison point | wiki `Design-context-parameters`; #33 |
| Box slots (scalar replacement) | LLVM SROA; LLVM StackColoring; HotSpot C2 reduce-allocation-merges; Boissinot et al. 2009 (value-based interference) with Sreedhar's phi-congruence classes | adopted: StackColoring's merge of allocations whose lifetimes are disjoint, then mem2reg (SROA) of the merged slots; phi-congruence classes over block arguments with value-based SSA interference. Rejected: C2's per-predecessor code at an allocation merge | `docs/COMPILER.md`, "Boxes made slots"; #603 |
| Sanitizer (`--sanitize`, #424) | Go `-race`/`-asan` (ssagen `instrument` per compiled function; inline bodies from export data, never instrumented); LLVM ASan/TSan run late | each emitted module's final code is instrumented on a copy taken after its inline source, so no optimizer, its own or a caller's, sees a check; exit code 66 as Go's `-race` | wiki `Design-sanitizer`; `docs/COMPILER.md`, "The sanitizer"; #424 |
| The sanitizer's page map | Go's heap arena index (`mheap_.arenas`, 64 MiB `heapArenaBytes`) | three levels over the 48-bit address space: an index of 64 MiB granules, a directory per granule with one word per 8 KiB page, a page record per page with one word per 8-byte granule, each word the address of the box's record; reserved once and touched only where a heap lies, a level made on first use and published by compare-exchange, lookups without a lock | `runtime/sanitize.maxon`; wiki `Design-sanitizer`, section 9; #424 |
| The sanitizer's stack depot | LLVM's sanitizer `StackDepot` (ASan); Go's `stkbucket` (`runtime/mprof.go`) | each allocation and free stack interned once, so a box record holds one word per stack: a chained hash table of the stack's return addresses, read without a lock and written under one, hashed as `stkbucket` hashes | `runtime/sanitize.maxon`; wiki `Design-sanitizer`, section 9; #424 |
| The table of run-time variables | Go's `internal/godebugs` table and its `godebugs_test` `TestAll` (which holds `doc/godebug.md` to the table) | one table of every variable a compiled program reads, with its words, that the runtime, the compiler, the interpreter and the driver read in generated form; the documentation's table is checked against it, never generated: a missing or extra row fails the site's sync | `maxon-bin/backend/abi.tsv` (the `variable` rows); `website/scripts/sync-docs.mjs`; `docs/CLI_REFERENCE.md`; #708 |
| The gate's parts in CI | Go's `cmd/dist test` (tests split into sharded groups run in parallel, each part a job of its own) | the steps of the gate are split into parts, `gate check --part=<parts>`, each part a CI job with one cap, the parts a column (`gate-parts`) of the table of targets, and a part past a share of its cap named on the run | `.github/workflows/ci.yml`; `tools/gate/suites/cilanes.maxon`; `tools/gate/README.md` |

The website's slogans ("the safety of Rust, the concurrency of Go, the ease of C#, Swift's errors") are
marketing, not design evidence; where they disagree with a design page, the design page wins.

## Candidates: parts with no stated inspiration

| Part of Maxon | Prior art worth reading |
|---|---|
| Inliner and optimizer | Go's inliner and its cost budget; LLVM's inline cost model; the Swift SIL optimizer |
| Register allocator (SSA, chordal colouring) | Hack's SSA-based allocation (Hack, Grund and Goos); Go's SSA `regalloc`; LLVM's greedy allocator |
| Interfaces and witness tables | Swift's protocol witness tables and specialization; Go's itabs |
| Pattern matching, `union` | Rust and Swift exhaustiveness checking (Maranget, "Warnings for pattern matching") |
| Build cache, query spine | rust-analyzer and Salsa; Go's build cache; Bazel's action cache |
| Language server | gopls; rust-analyzer |
| Debug info, debugger | Go's DWARF generation and Delve; LLDB |
| Ranged integers | Ada's range types; Pascal subranges |
| Lowering primitives (`branch`, `compareWith`, `binConst`) | Go's `cmd/compile/internal/ssagen`: `condBranch` takes a condition and its two targets, and a constant operand comes from `constInt*` |
| Intrinsic lowering (the builtin rows' `entry=` and `lower=`) | Go's `cmd/compile/internal/ssagen/intrinsics.go` (a table of intrinsics by package and name, each with its builder); the old Maxon compiler's `RawIntrinsics` table |
| Interpreter bounds failures (`outsideAccess`, `checkedIndex`) | Go's `runtime/error.go` `boundsError`: one error value records the index, the length and which access failed, and one function words every bounds failure |
| Strings, `Character` | Swift's grapheme-cluster `Character`; Go's byte strings with UTF-8 |
| Testing | Go's `testing` package (`t.TempDir`, subtests); Rust's test harness |
| Test discovery and reports | Go's `loadTestFuncs` and `go test -json`; Rust's libtest |
| Project files | Zig's `build.zig` and `build.zig.zon` |
| Landing gate | Go's `cmd/dist test` (per-work output buffers written in registration order, `runPending` as a barrier, `maxbg`); Bors; git ref update compare-and-swap (the landing's fast-forward push to main); the old compiler's CI split into jobs and spec shards |
| Which project a path is in, and a path's tier (#421's `build-*` slice) | Go's GOROOT package identity (a directory under GOROOT is the standard package itself) and `go run` refusing a non-main package by name; Go's action IDs (every input of an action hashed); Salsa's query dependencies; the old compiler's refusal of a runtime-tier file by name |
| Scratch entry names and their sweep (#421's `scratch-name-*` slice) | the old compiler's `Run/ScratchName.maxon` and `Run/OwnedLeftovers.maxon` (fixed-width owner field, a parse that judges only its own family, tails); Go cmd/go's `go-build*` work directory (removed at exit, never swept) and its 5-day cache trim |
| Gate scratch copies and their caching (#730) | Go cmd/go's `testGOCACHE` (fresh work directories, one shared build cache); the old compiler's `scripts/lib/scratch-dir.sh` (a fixed directory that the next run clears) |
| Running a child process | Go's `os/exec` (a nil `Stdin` is the null device; one handle when `Stdout` is `Stderr`); Swift's `Subprocess` |
| Maps (open addressing) | Go's Swiss-table `map` (Go 1.24); Abseil's Swiss tables; Rust's hashbrown |
| Lint rules, effect facts (`maxon lint`, E3064, E3065) | Go's `golang.org/x/tools/go/analysis` (a per-package fact computed once and read by the packages that import it, here a module's effect facts joined over the call graph); `go vet`'s `unusedresult` (a hand list of functions whose result must be used, which Maxon derives from the program instead); staticcheck's `U1000` (unused code, which E3092 and E3219 take) |
| Publishing a build's output | Go cmd/go `moveOrCopyFile`/`copyFile` (Windows `dst~`); the old compiler's `publishStagedImage` |
| Sanitizer (`--sanitize`, #424) | Go `-race`/`-asan`/`-msan` (`ssagen` instrumentation, `runtime/proc.go` `randomizeScheduler`, `objabi.PkgSpecial.NoInstrument`, `GORACE`, exit code 66); Clang ASan, TSan, UBSan, LSan; Swift's dynamic exclusivity enforcement; FastTrack (Flanagan & Freund 2009); the old compiler's `--rc-sanitize` in `stdlib/Internals.maxon`; Rust's Miri (departed from) |
| Heap profile (`--heap-profile`, `maxon heap`) | Go `runtime/mprof.go` (`MemProfileRate`, `nextSample`, `mProf_Malloc`/`mProf_Free`, `profstackdepth`); `runtime/pprof/protomem.go` (`scaleHeapSample`) |
| Layout and formatter (`maxon fmt`, #714) | gofmt (`gofmt -l`, its idempotence tests); the old compiler's `Formatter.maxon`; Python's implicit line joining inside brackets |
| Checked state contents (#721) | Go's export data (`noder/linker.go`, `exportBody`) |
| Building from source, the bootstrap (`maxon run build`, #713) | Go's `make.bash`/`make.bat` and `cmd/dist` (held to the API its minimum bootstrap toolchain compiles; most commands' output collected and shown when each ends); `cmd/go/internal/toolchain` (a pinned toolchain fetched from public storage and checksum-verified) |

## Where the sources are

Go's source can be staged at `vendor/go` (`.gitignore`); it is the reference for
every runtime row. For anything else, read the project's own design documents and source online, and cite
what was read.
