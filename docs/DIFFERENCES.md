# Where it differs from Maxon

- **`test` runs the processes of its files at once.** maxon runs them one after another (`TestExecutor`: "the run is serial"); here
  each file's process (each test's, with `--isolate` or in a file with a line `// runs: isolated`) runs in a `parallel` loop on the processors the runtime has
  (`Scheduler.processorCount`), and a service takes their results in and prints each file's report once every file before it has
  been printed, as maxon's ordered report, so the output is the same at any width. A process that crashed is run again within its
  file's turn. A file of tests with a line `// runs: alone`, the corpus's spelling, runs after the others, one process at a time, for
  a test that needs the machine to itself, and so does a file of tests that is run by hand (`<name>.manual.maxtest`) but has no line
  `// runs: isolated`. A process begins no test once half of its deadline has gone, and the tests it did not begin run in another; one that hits its deadline keeps the results of the tests that had ended and runs the others again, which a line on standard error says (CLI_REFERENCE.md, `maxon test`). There is no
  `--workers`, as maxon has none; `--bail` is judged as each file (each test, with `--isolate`) is about to start, and the
  timeout stays per process. The compiler's own tests take 11 s where one process for all of them took 16. A run's scratch
  directories are maxon's, named by the runner's pid space and process id (`<temporary area>/maxon-test-<space>-<pid>`, `<build directory>/scratch-<space>-<pid>`),
  so that a later run removes those of a run that has ended, and since processes run at once each launch has a numbered directory
  of its own in each, which the variables name and which alone its leftovers are read from and removed with.
- **A failed test is the last that its process runs.** maxon's dispatcher goes on to the next test of its selection in the
  same process. Here it ends the process and the runner runs the tests after it in a new one, so that what a failed test left
  in its process (a pinned thread, a file lock, a listening socket, an environment variable, a running service) reaches none
  of them. The report and the exit code are one run's all the same; the executable that `--list --build` writes, run
  directly, stops at its first failed test.
- **A process that dies after its tests fails the last of them.** maxon attributes a crash to a test that began and never
  ended, so a panic of a service that a test left running passes where every test had ended. Here the executable of tests
  writes a record as its last act at an end that `main`'s return or `Process.exit` gave, and a process that ends without it
  died: its last test is CRASHED, or keeps its own failure, with the text of the end. The exit code decides nothing, since a
  test may set any.
- **A test that timed out keeps what it wrote.** maxon reports the deadline alone; here the report has the test's output and the
  error that had failed it before it hung.
- **The library's `aesHardwareAvailable` is public.** `test` names the hash tier a failure ran under, `aes` where the processor
  has AES, and the runner, a Maxon program, asks the library (`stdlib/crypto/aes`), where maxon's compiler reaches its helper
  internally.
- **`test` names the files of tests run by hand that it left out.** A `*.manual.maxtest` file is this compiler's (see "Manual tests" in COMPILER.md),
  and the line ` N manual files, left out: ...` under the summary is this compiler's own.
- **`test` puts its entry beside the tested directory and writes the protocol inline** (see "Conditional compilation and
  tests" in SUBSET.md).
- **The default processor count is the processors available to the process.** When `MAXON_MAX_PROCS` sets none, the runtime counts
  as Go's default GOMAXPROCS does (`availableProcessors`): the bits of the process's affinity mask (`GetProcessAffinityMask` on
  Windows, where a job object's own affinity is in the mask; `sched_getaffinity` on Linux), and on Linux no more than the CPU quota of
  its control group, `ceil(quota / period)` and at least 2 (`cgroup.maxon`: cgroup v2's `cpu.max`, or v1's `cpu.cfs_quota_us` over
  `cpu.cfs_period_us`), which is read only for a mask of more than one processor. Two points differ from Go: a row of
  `/proc/self/mountinfo` for a file system other than a control group's is passed over whatever its root is, since the kernel gives
  a bind-mounted namespace the root `net:[...]` and Go's `parseCPUMount` refuses the whole list for it, and the affinity mask is
  read into 4096 bytes, the most a frame area holds, where Go's `getCPUCount` reads 8192. maxon counts the machine's active processors on
  Windows (`GetActiveProcessorCount(ALL_PROCESSOR_GROUPS)`), so a process under an affinity mask ran more workers than it had
  processors there. `Scheduler.machineCpuCount()` is unchanged: the machine's.
- **A fault beside the stack pointer is a stack overflow only at the end of a known stack.** maxon's POSIX fault handler
  calls any `SIGSEGV` or `SIGBUS` within `StackFaultReachBytes` of the faulting stack pointer an overflow, so pages that a
  program gave back just above the top of the main thread's stack faulted as `panic: stack overflow` (CI, x64-linux). Here the
  stack pointer must also be within that reach of the guard of the thread's own stack (`target.stackFaultReach`), and the
  thread must be on that stack: a fault on a green thread's stack is never a stack overflow, wherever the system placed it.
  A green thread's stack has no guard: the check of the function that would outrun
  it ends the program. Windows is as maxon: the system raises `STATUS_STACK_OVERFLOW` by the bounds of a thread's own
  stack.
- **Every signal and exception a fault can raise ends through the fatal door, from one signal table** (`signal` rows of
  `maxon-bin/backend/abi.tsv`: each signal's number on Linux and macOS and Go's `sigtable` flags). As Go's `initsig` does, the
  entry makes the fault handler the action of every signal that throws or panics, from the start. A panic signal (`SIGSEGV`,
  `SIGBUS`, `SIGFPE`) writes `panic: <words> at rip=0x… diag_base=0x…`; a throw signal (`SIGILL`, `SIGTRAP`, `SIGABRT`, `SIGSYS`,
  `SIGQUIT` where no scheduler runs, `SIGSTKFLT` on Linux, `SIGEMT` on macOS) writes `fatal error: <words> at rip=0x… diag_base=0x…`
  (`illegal instruction`, `trace trap`, `abort`, `bad system call`, …), where Go writes `SIGILL: illegal instruction`
  and `PC=…`; both then write a stack trace and exit with 2, as Go's `fatalthrow` does. The signal stack, 32 KiB
  on each thread, has a guard page below it, which Go's gsignal stack has not: a handler that overruns it faults on
  the guard, and a signal stack that cannot be made ends the program with a line. Windows judges an exception as Go's
  `isgoexception` does: the codes of Go's set (access violation, in-page error, the divide, overflow and floating-point
  exceptions, a breakpoint and an illegal instruction) are converted only where the faulting instruction is in
  `[rt.codeStart, rt.codeEnd)`, the program's own code, so a structured exception handler of a library's (`IsBadReadPtr`'s) still
  runs; a stack overflow is converted wherever it is, with the stack that `SetThreadStackGuarantee` keeps for the handler. An
  exception that no handler takes reaches `rt.lastFault`, added as Go's `lastcontinuehandler` is, and ends as
  `fatal error: exception 0x<code> at rip=0x… diag_base=0x…` with exit 2; the entry has the system show no dialog, as Go's
  `preventErrorDialogs` does. A green thread is stopped for a preemption only with room above its guard for
  `rt.asyncPreempt`'s frame (`asyncPreemptStackBytes`, Go's `asyncPreemptStack`), and a Windows thread is sent
  to that stub only where it is not in the kernel handling an exception or a system call (Go's `preemptM`).
- **`Table with (K, T)`, `TableKey`, `KeyRange with K` and `SideTable with (K, V)` are this compiler's** (see "Tables" in SUBSET.md), where the old compiler has no table: a grow-only
  array indexed by keys of a type of its own, whose accesses at a key the table gave have no test and no `try`, and a run of its
  keys, named after maxon's `OpenRange` (from `start` up to `endExclusive`). The record that holds a table owns it, and the keys it
  stores are proven at each store and known at each read, so a call that may store a key in a part of an owner is refused.
- **A define names a constant of the program's own modules only.** `--define=NAME=VALUE` (and a described build's `defines`)
  binds only the top-level constants of the modules under the source root: a define that names a constant of the standard
  library is `E3149`, as an unknown name is, where maxon matches every top-level constant of the compile, the library's included,
  whether the program reaches it or not. A library module's unit thus never depends on a define, and a program that needs a
  value at build time declares the constant itself.
- **A project file's build names one source root.** A build that a `.maxproj` target describes compiles one directory or file:
  a `sources` of more than one path is refused (`error: app.maxproj named 2 sources, and a build compiles one source root.`),
  where maxon compiles the paths together, rooted at their common directory. The fix is to name the one directory that holds
  them all, which is the project's root, as a build of paths names it. A `build` of paths takes one path for the same reason:
  a second is refused (`error: unexpected extra argument: <path>`, naming that fix, and exit 1), where maxon compiles every path
  given as one program. Several programs can share that root. `Build.build("src", program: "dev")` selects
  the entry point in `src/dev`, an immediate child marked with `.maxonignore`. Its modules can use the shared
  modules. Declarations inside `dev` are visible only within its subtree.
- **The build cache is this compiler's own.** A `build` keeps each module's code unit (see "Build cache" in COMPILER.md) in the directory `compilers`
  of maxon's cache root, from maxon's list (`MAXON_RUN_CACHE_ROOT`, the home directory's `.maxon/cache`, `LOCALAPPDATA` on
  Windows, then the directory of temporary files), where maxon keeps its run, build and library caches. The root is the first whose
  variable is set, where maxon takes the first it can make: a root that cannot be made is no cache, rather than one further down the
  list, so a read of the cache, which makes nothing, looks in the root a write uses. `maxon cache` and its `trim` and `clear` take
  that one root and no other, where maxon reports and sweeps every root of its list and marks the one a run can use: one line
  counts every directory of the root, a clear empties that root alone, and each is refused where a file keeps the root from being
  made. Where it cannot be made, each command whose
  programs take the cache (`build`, `check`, `fix`, `lsp`, `qualify`, `rename`, `run` and `test`) prints one line on
  standard error as it starts, `warning: the build cache is off: cannot make <directory> (from <variable>): <reason>`, and
  compiles without it, as `execute`, whose program takes the cache too and which says nothing of its build, does silently. A host with no root compiles without it, as
  maxon's library cache does, rather than refusing the build. `MAXON_RUN_CACHE_ROOT=off`, which names no root, turns
  the cache off, where maxon would take `off` for a relative directory.
- **Lazy parameters.** maxon has none and evaluates every argument before the call; here `lazy message String` makes the
  argument run only where the callee reads it (see "Lazy parameters" in SUBSET.md), which logging is built on: a disabled call costs a
  compare and a branch. In an `async` call the coroutine runs the argument: what it reads that holds memory is lent until the
  await, and a number is copied at the start.
- **The defaults that one default makes in place have a limit of 1000.** A default that lends what it makes is made again
  wherever another default leaves it out, so a chain of them doubles the build at each link, and past the limit it is `E3909`,
  a code of this compiler's own (see "Default Values" in LANGUAGE_REFERENCE.md).
- **Modules do not depend on each other in a cycle.** Module A depends on B when it names one of B's declarations, and a
  cycle of such dependencies is `E2012` (see "Modules" in COMPILER.md), as Go refuses an import cycle, where maxon resolves the names of
  modules that name each other. A program moves what the modules share to a third module that both name. The order in which
  modules settle and the build cache's keys (see "Build cache" in COMPILER.md) rest on the graph having no cycle.
- **Each type member has its own name.** A field, case, instance method, static function, static let or nested
  typealias excludes a second member of the same name, of any kind. This includes a case and an instance method,
  both of which can be called through the type. The body and an extension follow this rule across modules.
  Independent extensions in different modules remain scoped to the modules that see them.
- **A name is bound once in a scope.** A second `let` or `var` of a name in the scope that already binds it is `E3006`; a
  new value takes a new name, or an assignment to a `var`, as Go's `:=` refuses a name its scope declares. maxon allows the
  second `let`, which shadows the first, and refuses it only while the first holds a linear value (`E3223`).
- **A generic service can be spawned with an interface as its type argument.** A value held at an interface type
  occupies one word pointing to a box that holds the value and its witness table (see "Services" in SUBSET.md).
  The original maxon compiler reserves two words for the pair and refuses the inferred argument with `E2015`.
- **A message's reply may be a float.** A service's reply cell holds a value of any type the message returns, a float
  among them (see "Services" in SUBSET.md), where maxon's reply cell carries one integer word and refuses a float reply (`E3140`), at
  the message or at the instantiation of a generic service that would reply with one.
- **A message may throw a union that carries payloads across its reply.** A reply cell holds whatever error the message
  throws, a union whose cases carry payloads among them, where maxon's reply cell carries one error word, an ordinal, and
  refuses a message that throws such a union (`E3140`).
- **An await in a message is judged by the call graph.** A message may await a promise it did not start itself where the
  coroutine the promise runs, which the call graph finds through the calls that made it, waits on no other party (`E3221`
  otherwise, see "Services" in SUBSET.md), where maxon refuses any await of a promise whose coroutine the message cannot see (`E3221`).
  An `awaitAny` is judged the same way, by the origins of its promises, where maxon refuses every `awaitAny` in a message.
- **A wait never drops a frame, so a linear value may be live across one.** An `await`, a send that waits for its reply
  or a call that waits returns to the frame that waits, or the process ends, so the owner of a linear value still ends it on
  every path after the wait, where maxon refuses a linear value live across a wait, which may never end (`E3223`).
- **A function typealias that names itself is a cycle.** A typealias is another name for the type it is written as, so a
  function typealias that names itself, directly (`typealias Loop = function(Loop) returns Tally`) or through other
  typealiases, has no finite spelling and is `E2012`, as any typealias cycle is, where maxon reads it as a finite type.
- **The log library is this compiler's own** (see "The log library" in SUBSET.md), where the old compiler's `Log` sits on a program-wide default: there
  is no static `Log.`, no `default LogSink`, no `setDefault` and no `Log.default()`, and a program makes a `LogRoot`, a
  `Logger.console()` or a `Logger.file(path)` and passes `Logger`s. Only `LogLevel`, `LogLevels`, the level names, the quoting
  rules and the line formats are maxon's. Beside that:
  - each logger keeps its own copy of its floor, so a level change reaches a logger by a new logger or a `LogLevelListener`
    message, not at once on every thread, since nothing is shared (there is no `SharedValue`);
  - the arguments are lazy: a refused call evaluates none of them, where maxon evaluates them all before its check;
  - no handler is a service: each record is written before the call returns, under the sink's lock in the runtime, so on a
    panic no record is queued to write out, as maxon's are (a program's own writer has a service of the library's, which
    writes a task's record while the task waits); maxon's `LogHandler`, `TextLogHandler`, `JsonLogHandler` and
    `LogHandlerOptions` are `LogFormat` (`text`, `json` or `custom` with a `LogFormatter`), `LogOptions` and `LogWriter`;
  - a root has any number of named sinks, each with its own levels, where maxon's logger has one sink;
  - `withGroup` nests attributes only, and level groups are the root's (`root.logger(group:)`), where maxon's `withGroup`
    scopes levels too;
  - `LogAttr` is a union with a `count` case beside maxon's, a custom formatter is lent a `LogRecord` of the record's parts,
    and there is no `LogField`, `LogValue` or frozen record;
  - `Logger.console()` writes to standard output by default, where maxon's default sink writes to standard error;
  - a root's console sinks outlive its `end`, since the streams are the process's.
- A Windows console is written and read as UTF-8 whatever its code page, through one writer and one reader of every handle
  (the runtime's `writeSlot` and `readSlot`). A write converts its UTF-8 into UTF-16 for `WriteConsoleW` a sequence at a time:
  each byte that starts no well-formed sequence is U+FFFD, where maxon's runtime wrote such a write's bytes as they were, and a
  sequence that a write leaves unfinished is finished by the next write, where maxon's converted each write alone; one that
  never is shows as U+FFFD for each of its bytes. A console read is `ReadConsoleW` converted to UTF-8, as Go's is, where maxon's
  `ReadFile` gave the bytes of the console's input code page, and a line that starts with Ctrl-Z ends the input.

  Logging has no program-wide default, and the log library is this compiler's own: a program that names the old compiler's log types does not
  convert (`tools/convert/droppedlibrary.maxon`); one that names only `LogLevel` converts.
- **`__line__` and `__file__` are only a parameter's whole default.** Anywhere else, inside a larger default such as
  `__line__ + 1` and in a module-level `let` included, they are `E2060`, where maxon says "unsupported" or `E2004`.
- **A caller-location default of the wrong type is refused at the declaration.** `at String = __line__` is `E3005` where
  the function is declared, where maxon refuses it at the first call.
- **An array's `slice` is a view.** maxon has no view of an array, and its `slice` copies the run; here
  `slice(start, endIndex:)` lends the run where it stands as an `ArrayView with T` (see "Primitives" in SUBSET.md), a lent value that
  owns nothing, and an array goes to a `let` parameter of the view's type as a view of all of it; `toArray()` is the copy.
  A program that keeps or changes a slice as maxon's copy (binds it to a `var` it changes, stores it, returns it past its
  array, gives it where an `Array` is taken, or changes the array while it is bound) is
  refused, and `fix` writes `.toArray()` there, where the slice is bound when a local holds it, so that local holds the one
  copy (and `clone()` of a view, which copies the view, becomes `toArray()`); a slice that is only read stays a view.
- **Library functions that read a run of bytes take a view.** Where maxon's take an `Array with Byte`, a library function
  that only reads the bytes takes a `let ArrayView with Byte`, so a slice passed to it stays a view and is not copied; an
  array argument is lent as a view of all of it, so every caller compiles as before. So do `sha2.constantTimeEqual`; the
  hashes (`sha256`, `sha384`, `sha512`, `sha1`, a `Digest`'s `update`); HMAC (`hmac`, an `HmacKey`'s `mac`); RSA's MGF1
  seed, PSS mask and salt; Curve25519's clamping; the AEADs' tag check and split of sealed bytes; and the record layer's
  seal (`Tls13RecordProtection` and `Tls12RecordProtection`, whose writer seals each fragment from its slice), whose open
  reads the explicit nonce in the record and opens one copy of the body in place. They reach a built-in that takes an
  array's buffer and an offset (the hashes' blocks) through the view's raw `source()` and `start()`, which only the library
  may call (`E3185`), or straight to a built-in whose read parameter takes a view (a span entry: the AES-GCM and ChaCha20
  routines, `String.from`). The requirements of `aead.Aead` take views too: the nonce, the additional data and the text
  that `seal`, `open`, `sealInPlace` and `openInPlace` only read are `let ArrayView with Byte`, so `AesGcm` and
  `ChaCha20Poly1305`, and a program's own conformer, write views there, and a caller passing arrays is unchanged. A
  parameter the function keeps or returns stays an array.
- **`Awaitable` is a built-in interface maxon lacks.** A bound that only a promise meets (see "Generics" in SUBSET.md), so a library
  collection of promises can offer `awaitAny` (`Slots with T`, `stdlib/collections/slots`); maxon has `awaitAny` only on an
  array of promises. Both `Array.awaitAny` and `Slots.awaitAny` take `mutates self` so only one coroutine at a time
  can register as the waiter of each promise. `FallibleAwaitable` is the stronger bound for promises whose work
  can throw. Both collections offer `awaitAnySuccess` under that bound, preserving failed outcomes and throwing
  `PromiseError.noSuccess` if the collection is empty or every held promise failed.
  Both also offer `awaitAll` to take results in index order and `awaitAllSettled` to take each success or
  failure of fallible work. Each empties the collection, skipping vacant slots.
- **`String` implements `Stringable`.** maxon's `String` is `Hashable`, `Equatable`, `Iterable` and `Cloneable` only; here
  the library also declares it `Stringable` (`stdlib/core/String.maxon`), so a function bounded by `Stringable` accepts
  text.
- **A lend ends at its last use.** A `let` or a `var` bound to a borrowed result holds what it is lent from until it is
  read for the last time on every path, as Hylo's projections do, where maxon shares the value (a copy on write): the
  lender may change after that, and a change before a later read is `E3186` at the change, naming the line of the read
  (see "Ownership" in SUBSET.md). A `for` over a collection, a match binding, a closure and a value that holds a borrow still hold
  for their scope.
- **An if may be one line.** `if count == 0 then return` is the block if with that one statement (see "The subset" in SUBSET.md), with
  no label, `end` or `else`; maxon has no such form, and its `then` belongs to match arms alone. The statement is a simple
  one, never a declaration or a block, and a single-line if is no arm's action (`E2049`, as a block if is).
- **The standard library's modules sit in group directories.** maxon's `stdlib/` is flat, with its modules named by the
  directory a file is in; here `stdlib/` holds `core`, `_helpers`, `math`, `services` and `testing` and six group directories (`compress`,
  `crypto`, `net`, `text`, `collections`, `system`, see "Modules" in COMPILER.md) that hold the other modules, and neither the root nor a group
  directory holds a file (`E3928`). A group is a namespace for naming and never a parent for visibility: an `export` of a
  library module reaches the whole library. A library module is named by the last name of its path or by its whole path
  (`chacha`, `crypto.chacha`), and a last name that two modules have is `E3970` where it is written. maxon has no group
  directories, no such names and no such error, and its `String.maxon`, which a spec lists as `../stdlib`, is listed here as
  `../stdlib/text/string` (the conversion of `specs/`).
- **A member a type lacks is refused in maxon's codes and words, and its roster is what this compiler serves.** A method
  called on a `String`, `StringIndex`, `Array`, `__ManagedMemory` or `__ManagedMemoryCursor`, or on a number or a `bool`,
  that the type lacks is `E2015` (maxon's parser refuses it), and on a value of any type that is declared, a library's
  included, `E4006`. The `E2015` for a type that the compiler provides members on names the members that a call on the
  type is served here, in the words of maxon's: the type's own methods, built in or the library's, and what the extensions
  that the calling module sees add, that the module can name, a view of the type (an `Array`'s `managed`) where the module
  is of a library tier, and `clone`, which every receiver is served, in the order of their names; maxon's list is
  `hash/equals/compare` for a `String` and `managed/get/set/first/count/push/resize/append/appendMemory` for an `Array`.
  The type is named as the code of the calling module writes it, so the library's `Array` is `stdlib.Array` where the module declares an `Array` of its own. The list is true by construction, so no member that it names is refused and none that is served is left out. A member
  that maxon serves and this compiler does not is refused with what to write instead (a row of `unprovided` members in
  `maxon-bin/ast/builtins_functions.tsv`: `setByte`, `fill`, `shiftLeft` and `shiftRight`, `toCString` and
  `makeCharFromBytes` of a buffer, and a `String`'s `append`), and is never in the list. A static that such a type, or a number or a `bool`
  written by its keyword, lacks is `E2073`, as is a member read after an interface or an alias of an instance of one, and an
  instance requirement called through a type parameter; a static that a declared type lacks, and one that a typealias of a
  number lacks, stays `E3004`. A member read or stored through a declared type's name that the type has no static of is
  `E2073`, where maxon refuses the store as the type name's `Undefined variable` (`E2004`). A static called on a value of its type, an `Array`'s as a declared type's, is `E3036` saying that a static has no receiver
  (`'P.make' is a static function, which has no receiver: call it on the type, not on a value`), where maxon counts the value as
  an argument (`'P.make' expects 0 argument(s) but 1 were provided`). `E2015` and `E4006` end the check of the body
  they are in, as their codes' `halts` says, so a body has one such refusal.
- **The argument count of a call (`E3036`) is what the author writes between the brackets.** maxon counts the receiver of a
  method as an argument (`'Counter.increment' expects 1 argument(s) but 2 were provided` for a method that takes none, given one)
  and every parameter as one the call must give. Here a receiver is no argument, a callee with defaulted parameters expects a
  range (`'Integer.fromString' expects 1 to 2 argument(s) but 0 were provided`), and a static of a primitive family is named as
  the call writes it, not as `Self.fromString`.
- **A type may contain itself wherever a value of it can exist.** A union with a case that holds none of itself,
  `var children as Array with Folder` in `Folder`, or an interface value whose
  conformer holds the type, is accepted, where maxon refuses each as a reference cycle (`E4014`) for the order in which
  it destroys a value's parts: here a value has one owner and its drop routine frees the whole of it (see "Ownership" in
  SUBSET.md). Only a type no value of which can exist, since making one needs another first, is `E4014`,
  and a generic one that holds itself over a larger type argument each time is `E3184`.
  A generic type that holds an instance of itself directly (`next as Node with T` in `type Node uses T`) has no value,
  `E4014`, where maxon's cycle check does not walk the fields of a generic instance and accepts it.
- **A service has one owner, which its scope ends, and its handles own nothing.** maxon counts a service's handles, ends it
  when the last is dropped, lets `main` return while services run on, and refuses a state that could reach its own handle (`E4014`, by a search of the whole program
  through closures and generic instances). Here `spawn` gives a `T.owner` (see "Services" in SUBSET.md), a linear value as an open file
  is: never copied (`clone()` is `E3918`, naming `o.handle`), never crossing to another thread, never captured by a closure
  or boxed in an interface value, and never dropped: the scope that holds it ends it by `o.stop()`, or moves it on, else
  `E3919` (a failure that ends a test aside), whose fix writes
  the end; a state that holds owners stops them in its `finish`. A spawn written where a handle is expected is `E3919` too,
  fixed by binding the owner, and so is a bare `spawn W.f()` statement. The one-shot is a discard of the owner,
  `_ = spawn W.f()`: its service is stopped as its factory ends, and a task waits for that end; a discard of a value that
  holds an owner is `E3919`. `o.handle` gives handles, a word each, that keep nothing alive: a send through one to an ended
  service fails `serviceStopped`, and `requestStop()`, which asks for the end and waits for nothing, is on every handle. As
  in Go, the process exits as soon as `main` returns, and `stop()` waits until the service has ended, so what a service was
  sent is done with, as its declaration says, before `main` returns; maxon
  drains its services' queues after `main` (its `__gt_drain_at_exit`). A state may hold its own handle anywhere: a handle
  has a value whatever it names, so a cycle through a handle is no `E4014`, and a service's handle does not own
  it. Services that send to one another until
  nothing is left have no order in which they can be ended. The converter declares
  a `T.handle` that a spawn of `T` is bound to `T.owner`. It writes maxon's `shutdown()` as `requestStop()`, and as the
  owner's `stop()` where it is the last statement to name the owner in the block that binds it. `fix` writes the `stop()`
  an owner still lacks and `.handle` for a clone of one, and binds a spawn written where a handle is expected.
- **A service says what a stop does with the messages still queued**, which maxon has no form for: `service Log has stopPolicy Drain` runs
  them, `service Cache has stopPolicy Discard` drops them and a policy of the program's own answers for each, whoever asks
  for the end. Every service names one (`E3908`);
  what waits at a maxon service's end is run, so the converter writes `has stopPolicy Drain`. The owner's `stop()` waits
  for the end, except in a service's code, where it returns at once and that
  service's own end waits for the child's. A message with a parameter that cannot be dropped, of a service whose stop policy may drop it, has a second
  body, `end 'write' unrun 'dropped'`, which runs in its place where a stop drops it (see "How a service ends" and "The
  unrun body" in SUBSET.md).
- **A service may not declare a method that a built-in one hides.** `stop` is the end of the owner, so a method of that
  name is `E3973` at its declaration and is renamed. So is a message named as another built-in method of every handle,
  `requestStop`, `stopped`, `notifyStopped`, `post`, `mostQueued` or `isStopRequested`; a method that is no message may have those names.
- **A service's state is the service's alone.** maxon spawns any `type`, and its state is an ordinary value, which code
  makes, copies and passes with no service. Here a static function of a `service` that returns it is its factory, a spawn
  alone calls one, and only its body writes a record literal of the type (`E3972`): what it returns is the state of the service
  its spawn starts, so a factory that throws nothing names that service's handle as `self.handle`. The state is never copied,
  never crosses to another green thread, is owned by no closure and held by no other state (see "A service's state" in
  SUBSET.md), as an actor's fields in Pony are never a value of their own, since `self.handle`, which maxon does not have,
  names the service whose code runs. What a program uses without a service, or two services share, is a `type`.
- **A type is written from a string literal with no interpolation.** `Type from "text"` takes a literal whose text the
  source states, which the type's `init` answers for, stopping the program where the text is not valid
  (`HttpFieldName from "X-Made-By"`); one with an
  interpolated part (`FilePath from "log-{n}.txt"`) is `E3971` at the literal, where maxon builds the text at run time and
  passes it to `init`. Text made at run time goes through the type's checked constructor (`FilePath.from`,
  `HttpFieldName.of`).
- **A parallel loop, `parallel`, which maxon does not have.** `parallel i in a upto b`, `parallel x in xs`
  and `parallel (i, x) in xs.enumerated()` over an `Array` run their body once for each index or element with
  the iterations split among the processors (see "The parallel loop" in SUBSET.md). It is a statement, not a library function taking
  a closure, so the body is an ordinary block that may throw; `parallel` is a reserved word, and the conversion warns
  of a Maxon name `parallel`. The loop throws the error of one iteration and drops those of the others, so an error that
  leaves the body to a handler that names it or to the function's caller must be one that can be dropped (`E3919`).
- **A service is declared with `service`, which maxon does not have.** `service Name ... end 'Name'` has the body of a `type`,
  and its export and public instance methods are its messages by declaration, where maxon makes any type a service only where a
  `spawn` of it appears (see "Services" in SUBSET.md). Its rules (`E3216`, `E4014`, `E3956`, `E3217`, `E3140`, `E3221`, the policies) are
  checked once, at its declaration, in its own module, where maxon checks them at a spawn, so a service that no module spawns
  is refused too. `service` is a reserved word, so the library's module that holds the backlog policies is `services` and
  the conversion warns of a Maxon name `service`, and writes `service` for the `type` of each type that a converted program
  spawns, by its name (the files of one run are all read for the spawns, and the code of a spec test is one program), a generic
  type excepted, which it leaves a `type`.
  `spawn` starts a `service` alone, where maxon's starts any type, so a `spawn` of a `type` is `E3134`.
- **An interface may say `requires service`, which maxon does not have.** The methods that meet its requirements are held to
  a message's rules, so a message may call one through a value of the interface (see "Services" in SUBSET.md); the types that implement it
  are no services. Where maxon refuses every method that meets a requirement for waiting (`E3210`), this compiler does so for
  those of such an interface alone.
- **A mailbox has no capacity.** A program writes `spawn T.create()` where maxon writes `spawn(capacity: n) T.create()`,
  sends with no `sendTimeout:`, and matches the cases of `SendError`, `serviceStopped` and `cancelled`, where maxon matches
  `mailboxFull`: a send never fails because a mailbox is full, and fails once the service has stopped, or where a
  task's cancelled coroutine would park at it. The runtime slows
  a sender of a service that is behind instead (see "Services" in SUBSET.md), so no program chooses a number. `MailboxCapacity` and
  `E3192` (a message parameter named `sendTimeout`) do not exist; the converter drops a spawn's capacity and a send's
  `sendTimeout:`, and writes a `mailboxFull` arm as a `cancelled` arm.
- **There is no per-allocation trace.** maxon's `--debugstream` build writes an event for each allocation, free and count
  step of a box (the memory manager's family, which `maxon monitor --filter=mm` prints and a spec test's `MmTrace` block
  pins). This compiler writes the log family of the debug stream (see "The debug stream" in SUBSET.md), and a build given
  `--async-trace` the scheduler's (below); what a box's life shows here is
  `--count-allocations`, whose leak check fails a program that ends with a box still live (see "Counting allocations" in COMPILER.md), and
  the process's and the thread's totals of allocations and frees (`__Builtins.processAllocTotal()` and the like).
- **`maxon monitor` waits for a doorbell.** It parks until a producer rings the debug stream's ring or the program ends, with
  no look on a clock, so the ring's header has the doorbell's words and schema 3, and a program and a monitor of the other
  schema refuse each other (see "The doorbell" in docs/internals/debug-stream.md).
- **`--async-trace` names the scheduler's events as Go's runtime/trace does.** maxon's build traced each spawn, await, yield
  and resume of a green thread. This one traces each change of a green thread's state and each processor a thread takes or
  gives back: `GoCreate`, `GoStart`, `GoSched`, `GoPreempt`, `GoSleep`, `GoBlock`, `GoBlockSend`, `GoBlockRecv`,
  `GoBlockSelect`, `GoBlockSync`, `GoBlockNet`, `GoSysBlock`, `GoUnblock`, `GoEnd`, `ProcStart` and `ProcStop`, each a line
  `<event> g=<id> p=<id>` (`<event> p=<id>` for a processor's) on standard error and, under `maxon monitor --filter=sched`, an
  entry of the scheduler's family (`runtime/schedtrace.maxon`). A green thread whose blocking call ends while the processor that the
  monitor took from it is in another's call takes it back, and the processor's `ProcStop` and `ProcStart` say so, where Go traces a
  `ProcSteal` and a `ProcStart`. The spec tests marked `AsyncTrace` pin those lines, run natively, and the ones that dial or sleep hold
  the schedule, a directive maxon's have not (`<!-- schedule: held -->`, docs/SPECS.md), so that each has one trace.
- **A message kind may name a backlog policy**, `has backlogPolicy T` on its header, which maxon has no form
  for: what becomes of its work while the service is behind (see "Backlog policies" in SUBSET.md). A send of a kind with a reply and
  a policy other than `Keep` fails with `SendBusyError` (`serviceStopped`, `cancelled`, `busy`), where maxon's send of any kind fails
  with the message's `sendError`; every other send fails with `SendError` as before. A policy with state is a field of
  the service, `has backlogPolicy self.field`. Every service has a message union, `Api.Message`, that the compiler declares (but one
  with a member `Message` of its own and no message that names a policy), which a policy reads its messages as (see "The
  message union" in SUBSET.md). The policies are the library's
  (`stdlib/services`), and maxon's spec tests name none.
- **A stop may drop the queued messages**, which maxon has no form for: those that a service's stop policy drops, every one under `Discard`, are not
  handled, so the awaits of their replies fail with `serviceStopped`, a case the compiler adds to the error of every await
  of the replies of a service whose policy may drop one; a shed message's await fails with `busy` so. maxon's `shutdown()` is the owner's `stop()` here, and a
  handle's `requestStop()`; a message asks for its own service's end with `self.handle.requestStop()`. A task awaits a
  service's end with `h.stopped()`, and anything, a message among it, asks without waiting whether a service
  was asked to stop with `h.isStopRequested()`, neither of which maxon has a form for (see "Stops" in SUBSET.md). maxon's spec
  tests name none of them.
- **A function may be compiled for a processor with AVX2, BMI1 and BMI2, and calling it where that is not known is a compile error** (see "CPU levels" in COMPILER.md), where maxon has no VEX
  prefix, no BMI2, no `xgetbv`, no 256-bit register and no per-function processor level: its runtime routines are hand-assembled for the tier they serve and its
  feature probe reads leaf 1 and leaf 7 of cpuid with no `xgetbv` ("only SSE state is used"). This compiler's runtime has the marker `__Raw.avx2Level()`, the probe `__Builtins.cpuHasAvx2()`,
  the `__Raw` intrinsics `xgetbv`, `frameBuffer` and `frameBufferWiped` (a fixed-size area of the function's own frame, wiped on every way out where asked, for key material:
  maxon's runtime zeroes its scratch with a call of its own and has no way to hold such an area in a frame) and `vectorCompareBytesEqual`, `vectorMatchMask` and
  `vectorMatchStride` (the search of bytes on 128-bit vectors, whose mask has a stride that depends on the target); none is reachable from a program, and a function at level avx2 reached
  where the processor lacks the instructions is the fault (`#UD`) that the call rule keeps out of every program that compiles.
- **`Array` and `__ManagedMemory` have `swapRemove(at)`,** the owner's addition to both, which maxon has on neither: a remove in
  constant time that moves the last element into the gap, so the order of the rest changes. It throws as `remove` does, and
  an `Array`'s has a proven twin as `remove`'s (see "Proven accesses" in COMPILER.md). An element leaves an array only by such a removing door.
- **SHA-1 compresses on the processor's SHA instructions where it has them** (`__Builtins.cpuHasSha1` and `sha1Blocks`, runtime/sha1.maxon: x64's SHA extensions and arm64's SHA1 instructions, as Go's crypto/sha1 does), where maxon has none for SHA-1. The digests are the same; `tests/runtime/vector-sha1.maxon` holds the routine to them and `tests/library/sha-1-gives-fixed-digests-at-the-block-boundary-lengths-on-every-path.maxon` the library's paths.
- **SHA-384 and SHA-512 compress on arm64's SHA-512 instructions where the processor has them** (`__Builtins.cpuHasSha512` and `sha512Blocks`, runtime/sha512.maxon, as Go does on arm64), where maxon has a hardware compression for SHA-256 alone. The digests are the same.
- **Poly1305 computes in limbs of 64 bits.** The library's `Poly1305.mac` is written for this compiler, not converted (`stdlib/crypto/poly1305`, graduated, see "Modules" in COMPILER.md): three limbs of 64 bits, a 128-bit product by `__Builtins.mulHigh` and sums with their carries by `__Builtins.addWithCarry` and `addCarryOut` (chains of `adc`), which the old compiler does not have, where the old compiler's five limbs of 26 bits hold 16 words at once in the loop, more than x64's registers (`E5001`, which never spills). The tags are the same; only the time differs.
- **A certificate whose algorithm cannot be verified is read by an explicit opt-in.** By default `X509.parse` refuses a certificate signed by an algorithm this library does not verify by, SHA-1 with RSA among them, or with such a public key (`X509Error.unsupportedAlgorithm`), as maxon's does and the spec `canra/x509` says, and `X509.verify` discards such a root or intermediate; Go reads them all. `acceptUnsupported: true`, an argument of both that maxon's lack, reads the certificate: `X509SignatureAlgorithm` tells `sha1WithRsaEncryption` (1.2.840.113549.1.1.5, and OIW's 1.3.14.3.2.29) or `unknown`, for any other algorithm, and `X509KeyAlgorithm` tells `unknown`, for any key other than RSA (with NULL parameters), Ed25519 (with none) and ECDSA on P-256 or P-384. An algorithm it knows with parameters it does not take (RSASSA-PSS over SHA-1, an RSA key without NULL) is `unknown` too. An anchor's own signature is never checked, so with the opt-in a chain may end in a root that signs itself with SHA-1. Nothing verifies by such an algorithm either way: checking such a signature, or a signature by such a key, refuses with `X509VerifyError.unsupportedAlgorithm`, as Go's `CheckSignature` refuses SHA-1. TLS takes the roots that the system trusts with the opt-in, since a third of the roots of macOS's `/etc/ssl/cert.pem` and some of Ubuntu's sign themselves with SHA-1, reads the certificates a peer sends without it (such an intermediate is discarded, such a leaf refused), and leaves the roots a program gives to the program (`setTrustedRoots`, `requestClientCertificates` and `requireClientCertificates` take `acceptUnsupported`). Where the platform verifies the system's trust (macOS, Windows), its verdict stands on the links it checked, so a chain to a trusted root with a key this library cannot verify by, on P-521 say, is taken there where each certificate below the root has an algorithm of the library's; Linux refuses it, since there the library itself would have to check a signature by that key. A chain with an intermediate of an unlisted algorithm, as such a root often signs, is refused on every system: an intermediate the peer sent is discarded before the platform is asked (`unknownAuthority`), and one the platform found itself is `unsupportedAlgorithm`.
- **`X509VerifyError` has a case of this compiler's, `platformRefused`,** for a platform's verifier (the system's trust settings) refusing a chain for a status the enum does not name, a revocation among them, as Go's untyped default case does: macOS's verifier gives it, and Windows', as Go's, maps what it does not name to `unknownAuthority`. TLS maps it to `bad_certificate` (`tlsVerifyFailure`).
- **System trust is verified through the platform, as current Go does: there is no pool of system roots to read.** maxon's
  `TrustStore.systemRoots()` and the `SystemRoots` a default peer reads are left out: on macOS and Windows a chain under
  the system's trust is judged by the platform's verifier (`SecTrustEvaluateWithError`, crypt32's chain engine and SSL
  policy), and on Linux by this library's own verifier over the roots on disk, kept once for the process (Go's lazy
  `CertPool`).
- **An AEAD seals and opens a range of a buffer in place, an addition to maxon's API.** `Aead` requires, and `AesGcm` and `ChaCha20Poly1305` have, `sealInPlace(buffer, from:, until:, nonce:, additionalData:)`, which encrypts the bytes from `from` to `until` where they are and writes the tag into the 16 bytes after them, which must lie in the buffer, and `openInPlace` of the same shape, which decrypts the range where it lies in one pass with the tag's hash (as Go's assembly does) and leaves the plaintext where the ciphertext was. A tag that does not match zeroes the decrypted bytes before `authenticationFailed` is thrown, so no unauthenticated plaintext is given back; an error found before any byte is written leaves the buffer exactly as given. One rule holds for every offset form: the range, and a seal's 16 bytes of tag after it, lying in the buffer is the caller's obligation, not an error the cipher reports: `Aead`'s requirements state it in `requires` clauses (`from <= until`, and `until <= buffer.count() - aeadTagBytes` for a seal or `until <= buffer.count()` for an open), as `ChaCha20.xorKeyStreamInPlace` states its own, and every call proves them at compile time; the cipher's own refusals are thrown, `plaintextTooLong` past its length limit and `authenticationFailed` for a range shorter than a tag, and `AeadError` stays maxon's. The TLS record path opens a record where it lies in the connection's bytes with it (`TlsEndpoint.receiveIn`, `Tls13RecordProtection.openIn`).
- **A discard takes a value something made.** `_ = e` is maxon's `E3067` when nothing in `e` does anything: no call, written
  or not, send, await, async call, spawn or panic, no jump or failure that leaves the statement, and no read of a `lazy`
  parameter, outside the body of a closure, which making the closure does not run. So `_ = x`, `_ = p.x`, `_ = 7`,
  `_ = Color.red`, `_ = x + 1`, `_ = (x)`, `_ = x as T`, `_ = try x as T otherwise 0`, `_ = "{n}"` of a number,
  `_ = Self{x: 1}`, `_ = Result.ok(x)` (a case of a union is made, not called), a `match` or an `if` expression whose branches do
  nothing, and `_ = function() gives f()` are refused, whatever the type, copyable or not; `_ = f()`, `_ = p.moved().x`,
  `_ = try f() otherwise 0`, `_ = try x as T otherwise panic("...")`, `_ = try x as T otherwise return`, `_ = try n / d`
  (which passes its failure on), `_ = m` of a lazy parameter (which runs the caller's argument), `_ = "{p}"` and `_ = p == q`
  where a type's own `toString` or `equals` runs, `_ = Self{}` whose default calls a function, `_ = await p`,
  `_ = try h.send(m) otherwise ...`, `_ = Result.ok(f())` and `_ = x.clone()` are not. Inside what catches or passes on a
  failure, a `try` block or a test, a value that holds arithmetic or a conversion is not refused, since it may fail there. A
  discard of a value that exists does
  nothing, and for an owned value it misleads: it reads as a drop, but a discard of a place drops nothing, so `_ = c` of a
  service's handle keeps the service until the handle's scope ends. maxon admits a bare binding name, `_ = p`, so that
  its unused-name rule (`E3012`) can be satisfied; this compiler refuses it too, since it does not check `E3012`. The old compiler also
  decides by the operations the statement emits rather than by what the checker resolved, and words the error
  "expected a function call"; this message names the ways to end a value: pass it to a function that consumes it, let
  its scope end, close a linear one, and for a plain one delete the line, which `fix` does (an arm's `then _ = 0`
  becomes `then break`, which leaves the `match`, maxon's spelling for an arm that does nothing). The converter drops
  maxon's `_ = name` and `let _ = value` of a value that exists (names, dots, literals and casts), and an arm's becomes
  `then break`; where a test's expected error is at the line the discard becomes `let ignored1 = value`, which reads the
  value as maxon's does, and so does a `let _ = value` that is the one statement of its block.
  maxon's parser accepts `let _ = f()` of a call, which its grammar refuses, and that
  spelling escapes `E3064`; here no such spelling exists, so a spec case converted from one reads its result where it is
  made.
- **Two overlapping conditional conformances are refused.** maxon accepts two conditional conformances of one type to one
  interface whose conditions overlap when only one of them declares the member; here the second is `E3941`, as a second
  unconditional one is, since which one holds would otherwise depend on which declares what (see "Extensions" in SUBSET.md).
- **A generic type is named with its arguments.** Inside `type Outer uses T`, maxon reads a generic type written bare, as
  `var inner as Box`, by its parameters' names (`Box uses T` is `Box with T`), and keeps a base whose parameters the scope
  does not declare as a bare base that binds nothing, refusing at a call on it that hands its parameters a value typed at
  `Outer`'s or that needs a layout descriptor (`E3162`). Here a generic type written without its type arguments is `E2056`
  where it is written: name the instance with a typealias that gives each parameter a type argument. A record literal written with the type's own bare name inside the type's own code (`Bag{items: xs}` in `type Bag uses T`) is the instance over its own parameters, as `Self{...}` is; outside that code it is `E2056`.
- **A type argument that nothing gives.** maxon refuses as `E3162` a static that needs a layout descriptor the bare base
  cannot hand it, and as `E2015` one that needs the tables. Here both are `E3162`, and so is code that needs which type
  the argument is, in putting a value of it into an interface value or recovering one: a static, a method or a free
  function alike, reported at the use that chose the argument. Code that needs none of these runs with the argument open.
- **A Character is held in two words.** maxon's `Character` is a record that owns a heap copy of its bytes, so each one
  taken from a String or written as a literal allocates. Here it is two words, laid out as a String is: a cluster of at most
  15 bytes, which is nearly every one, is held in the words themselves and owns nothing, as a String of so few bytes is, and a
  longer one is a String of its bytes (see "Text" in SUBSET.md). What a program sees is maxon's: the same equality, order, copies and drops.
- **No command lowers its own priority.** Maxon's `spec-test` puts itself at background priority
  (`Process.enterBackgroundPriority()`) once its worker branch is past, so its workers and test binaries inherit it.
  this compiler's commands run at the priority they were started with, `spec-test` included, and so do the compilers and
  executables they start, and its gate does the same.
- **`MAXON_HASH_SEED` and `MAXON_HASH_TIER` are a testing switch.** maxon's runtime reads both in every program; here a
  program reads them only when it was built with `--hash-env`, a flag of `build`, `execute` and `interp` that usage does not
  list, and which the runners imply for every program they build or interpret (`corpus`, `spec-test`, `test`,
  `maxon-dev fuzz` and `tools/benchrun/`). A program built without it reads neither: it draws its secret from the system's entropy (under
  `interp`, from the run's own random numbers) and takes the best tier its processor runs. The runtime's
  `hashEnvironmentHonoured` (`runtime/hash.maxon`) guards both reads; its body is `return true`, and the link puts
  `hashEnvironmentIgnored`, `return false`, in its place where the build was not given the flag (`ir.hashEnvironmentSwaps`,
  `maxon-bin/ir/linkswaps.maxon`). With the flag, a malformed seed and a tier that is none are refused natively and under the
  interpreter with maxon's line on stderr and exit code 1, the same text in both, before `main` runs, as maxon's bring-up
  refuses them: the hash state is written before `main` in a program whose live code reads it (`hashAtStart`, which
  `runMainGreen` and the single-thread start call, and which the link keeps only where the live code reaches `g.hashState`,
  `ir.linkOptions`), so a program that never hashes reads neither variable, as maxon's that holds no hash runtime, and one
  that hashes ends there when the system gives it no random bytes for its secret. The compiler's own builds are given the
  flag (the gate's and CI's cross builds), and its tables hash by the library's seeded fold (`maxon-bin/table`), so the compiler
  reads the variables as the programs the runners build do.
- **`Scheduler.processorCount()` is a `WorkerCount`, a count from 1,** where maxon's is a plain count: the owner's ruling, so that
  `has workers Scheduler.processorCount()` needs no conversion and a parallel loop's cap of 0 is a value its type refuses. It
  implements `Count`, so every place of a count takes it as before. The `has workers` clause itself is this compiler's, as the
  parallel loop is.
- **A let bound to a constant laid out in the data is lent it.** maxon's read of a constant copies it wherever it is
  taken; here `let x = CONST`, for a top-level or `static let` whose value is a box laid out in the executable's data, lends
  the datum, as a read of an element lends it (below): the binding owns nothing, and a use that would own it is `E3900`, where
  `fix` writes `.clone()` (see "Constants in the data section" in COMPILER.md). A `var` bound to it, a `consumes` argument and a box of an
  interface still take a copy, and a constant built where it is read gives a let its own value.
- **A constant lays out at most 16777216 bytes (2^24).** A top-level or `static let`, a case's raw value or a field's
  default that would lay out more in the executable's data is `E3227`, this compiler's own code: a constant is there whole
  and never changes, so a bigger one is a table that a function can build.
- **A process sets its scheduling priority to one of four levels and reads it back** (`Process.setPriority`, `Process.priority`),
  the owner's addition, in place of the old compiler's `Process.enterBackgroundPriority`, which lowers it to one level and which this compiler
  does not have: `Process.setPriority(ProcessPriority.background)` is its spelling. The levels mean the same on every host, a
  level the host refuses is a typed error and never a substitute, and on Linux every thread of the process is set, where
  maxon's sets the calling thread's alone.
- **A read of an element lends it.** `get`, `first` and `last` of an array, a fixed array, a slot array and a buffer, a
  `Map`'s `get`, where maxon's copies the value out, and a cursor's `peek`, lend the element where it is, which the collection still owns, as maxon's `get` reads a noncopyable
  element in place, where maxon's copy any other element out. The lend of an array's, a fixed array's, a slot array's and a
  `Map`'s element has the caller's access to the collection: on a `var` or a `mutates` collection a field written through
  it (`try boxes.get(i).n = v`), a `mutates` argument (`bump(try boxes.get(i))`, a byte of a byte array written back
  where it lies) and a mutating method's receiver (`try boxes.get(i).items.push(v)`) change the element in place, where
  maxon's change the copy it read; through a `let` it is only read (`E2013`), as is what a `try` with a value fallback
  gives. Two such lends of one collection to one call overlap (`E3186`), whatever their indexes, and the collection is
  not changed while one lives (`E3186`). A copy is written, `.clone()`, and a value that owns nothing
  (an integer, a `Byte`, a bool, a payload-free enum, a float) is read as a value, as a scalar is everywhere. So an element
  of any type can be read, a promise included, and none is moved out by a read: maxon's read of a promise out of an array
  moves it out at run time, which is not done here, and an element leaves an array by `pop`, `remove(at)` or `drain()`. A
  method of a collection that hands out copies of elements (the `filter` of a borrowed iterable, `Iterable`'s) takes the
  element type Copyable, so an element that is not Copyable is refused there by the bound (`E3017`): a promise, which
  maxon refuses at the door (`E3141`), and a noncopyable record or a value that holds one. An array's own `filter`
  consumes the array instead and moves each element it keeps into the result, dropping the rest, so it takes any element
  (`Droppable` alone), where maxon's `filter` copies the elements it keeps and leaves the array whole; a program that uses
  the array after writes `.clone()` first. A door that only moves an element in or out, drops it or
  reads it in place (`push`, `append`, `pop`, `remove`, a `Map`'s `upsert` and `remove`, a `Cell`'s `fill`, `held` and
  `take`) takes any element, bounded `Droppable` alone where it drops one.
- **A call that stores its argument moves it in.** `Array.append(other)` consumes `other` and moves its elements in, where
  maxon's `append` copies each element of `other` and leaves it whole; `growFilled` and `refill` consume their `value`,
  where maxon's copy it. A program that uses the argument after the call writes a copy, `.clone()`, which the use after a move (in a later iteration of
  a loop too) names as its fix, and `fix` adds where no program can tell the copy from a share (see "A value has one owner").
- **Frozen and fresh data are different types.** A frozen value has the type `frozen with T` (see "Immutable values" in SUBSET.md), so a
  match, a ternary, an assignment or a result that joins frozen and fresh data is a type error (`E3005`; a ternary's `E2028`, a
  `try`'s `otherwise` value's `E3059`), where maxon gives
  the joined value the read-only side and refuses a write through it (`E3197`).
- **An operand read before a write in the same statement is a value.** Operands are evaluated left to right, and an
  operand that reads a place, `s.byteLength()` or `s.clone()`, is a value of its own before a later operand's `mutates`
  access to the place begins, as a field that the `mutates` argument does not reach is a place of its own; maxon refuses
  both (`E3186`), since its hold of the root cannot protect a value that the by-reference cell overwrites. An operand that
  still borrows the place when it is written, a `let` argument or the receiver of the enclosing call, is refused here too
  (see "Exclusivity" in SUBSET.md).
- **A String is built by interpolation.** There is no `StringBuilder` and no `String.append`: an interpolation assigned
  back to the String it starts with, `s = "{s}{x}"`, appends in place, and an interpolation is one allocation with each
  part written into place (see "Text" in SUBSET.md). `fix` (which `gate specs --record` and `gate stdlib` run) writes a statement `place.append(x)`
  of maxon's String, on its own line or as a match arm's action, as that interpolation, and the converter writes a builder that only gathers text (made by
  `StringBuilder.create()`, then statements `b.append(x)` and one `b.build()`, its last use) as that String.
- **Source text follows Zig's rules and two more** (see "Source text" in SUBSET.md). As in maxon, a name is ASCII and a non-ASCII
  character outside comments and string literals is `E1010`. The rest differ: maxon accepts malformed UTF-8 in a comment
  (in a literal it is `E1004` there too), and control characters, NEL, LS, PS and the bidirectional controls in comments
  and literals, and reads a lone carriage return as a line end. In
  code the old compiler reports each of those as `E1010`, where this compiler gives the rule's own code (`E1004`, `E1900` to `E1902`).
  Both accept a byte order mark at the start of a file. The conversion writes such a character of a literal as an escape
  and of a comment as its code point.
- **A container of the program takes no literal.** No literal marker (`Builtin*Literal`) is declared, so a program's record that
  implements one, maxon's way of declaring a container of its own over the raw buffer that takes the array's surface, is
  `E3015`. A program may declare its own `Array`, which is another type than the library's; a literal is always the library's
  array, and the spec tests of maxon's fused record, a `type Array` whose only field is the raw buffer, are removed.
- `Map` is the library's own (`stdlib/collections/map/Map.maxon`), not converted from maxon's: it is laid out on the design of Go's map (`internal/runtime/maps`),
  groups of eight slots with a control word each, keys beside their values, tables of at most 1024 slots found by a
  directory over the hash's top bits, where maxon's probes linearly over columns of keys, values, states and hashes. Its
  API and its errors are maxon's; its capacities (`getCapacity()` is 8 for a map of one entry, where maxon's is 16), the
  order its entries are walked in, which maxon leaves unspecified, and its unmarked fields are not. The built-in map is gone: a map literal makes it by calling its static
  `init` with an array of the keys and one of the values, which it consumes, moving each pair in by `upsert` in the order written, the type found by its name in the library's `map` module (`ast.libraryMapName`, `ast.libraryMapModule`)
  where maxon's compiler looks for the type that implements `BuiltinDictionaryLiteral`, which the conversion leaves out of
  the header with the other literal markers (`Builtin*Literal`). maxon's `Map` has no `replace`, `isEmpty` or
  `dropEmpty`, which the built-in had, and a `SlotKey` is no key, since it is not `Hashable`. A payload-free enum is a key,
  as maxon makes it: the declare stage gives it `Hashable` and `Equatable`, with a `hash()` that is its ordinal and an
  `equals(other)` that compares the ordinals, unless it declares the method itself, in its body or in an extension of its
  own module, which is then held to the requirement as maxon's is (`E3130`, at the method's name), since a key hashes through
  it (`check/enums.maxon`); an extension of another module that declares one is `E3006`, as the conformance and its members
  are the enum's module's, where maxon accepts the method in any file. An enum of a module
  of the library other than its root, which the root depends on, is given neither.
- **A `Map` or `Set` insert consumes what it stores.** maxon's `insert` and `upsert` take `key immutable Key` and keep it by a
  retain; here a value has one owner and a `String` no count, so a borrowed key that the table keeps would have to be
  copied, out of sight of the program. `Map.insert`, `Map.upsert` and `Set.insert` take the key, the value and the element
  `consumes`: a value built for the call moves in with no copy, and a caller that goes on using its key writes
  `key.clone()`. A key that is an element of a collection is `E3901`, and one that is used after the call `E3102`, and
  the `.clone()` is the fix of both, which `fix` writes where no program can tell the copy from a share (see "A value has
  one owner"): for `E3102` at the argument the local moved into, when a `consumes` parameter took it and its type can be
  copied. A frozen value given for a key or value of the type it holds is `E3197`, as at any
  `consumes` parameter, and `fix` writes `thaw(...)` around it when that type can be copied: maxon's map keeps the
  frozen value, and here it keeps an owned copy, which is what the library made before.
- **A `String` is two words in place**, its bytes' address and a word of its length, an ASCII bit, an owned bit and a
  view bit, where maxon's is the address of a counted box, and one of 1 to 15 bytes holds them in the two words (see "The IR" in COMPILER.md). A literal is its bytes in the executable's read-only data, copied
  by no operation; an owned String's bytes are a heap buffer of their own, freed by the String that owns them; a view's are
  another String's, so it frees none, and its copy copies them. A field, an element, a capture and an interface value hold
  the two words, and a call passes them in two registers.
- **Whether a String's clusters are each one byte is asked, not kept.** maxon's String carries `singleByteGraphemesFlag`
  (every byte below 0x80 and none a carriage return), established when the String is made, which the library's
  `hasSingleByteGraphemes()` reads and `isAscii()` reads before it walks. Here the String's ASCII bit (see "The ASCII bit" in COMPILER.md)
  says the same where it is set, but a clear bit only means nothing is known, so both members (`rt.str.singleByteGraphemes`,
  `rt.str.isAscii`) answer at once where the bit is set and scan the bytes where it is not: one read where maxon reads
  its field, and a walk of the String for one whose bit is clear (any String with a byte above 0x7F or a carriage return, and one whose
  bytes nothing examined) where maxon pays nothing. `hasSingleByteGraphemes()` is the library tiers' alone (`E3185`), as maxon's is
  unexported to user code.
- **A slice of a String is a view, and keeping one takes a copy.** `sliceBytes`, `slice`, `sliceLength`, `trim`,
  `trimStart` and `trimEnd` lend a view of the bytes of the String they are called on, made with no allocation and no copy,
  where maxon's give a String of their own (see "Ownership" in SUBSET.md and "Text" in SUBSET.md). A view is read, compared, interpolated, sliced
  again, passed to a `let` parameter and bound to a `let` or a `var`, which holds the String it views until its last use and,
  for a `var`, may be given another view of it; storing it in a
  field or an element, returning it or passing it `consumes` (a service's message among them) is `E3901`
  (`E3900` from a `let` that holds one, or where the String is itself borrowed), and changing or moving the String while a `let` views it is `E3186`. Each names the copy, `.clone()`, which `fix`
  writes at the place the message names, so converted maxon code keeps its meaning with one copy where maxon made one.
- **A `cstring` costs a copy in each row that takes one.** `cstring` and `String.cstr()` are the library tiers' (`E3185` elsewhere), as in
  maxon; `cstr()` is not mutating, as there. A `cstring` is the two words of the String it was made of, a type of its own whose
  drop and copy own nothing (the String must outlive it), so `cstr()` costs nothing, but a String has no spare byte for a
  terminator where it is a view, a literal or holds its bytes in its words, so each runtime row that takes one makes the
  zero-terminated copy itself (`cStringOf`) and frees it before it returns, where maxon grows the String's own buffer by a
  byte. The words carry the length, so a row of bytes takes it as it is. `String.fromCString(cs)` is a new String of the
  bytes before the first zero byte, as maxon's. This is a cost, not a language difference.
- **`==` and `!=` of two `cstring` values compare their text**, the bytes before each one's first zero byte, where maxon
  compares the two addresses: a cstring is text, so two of equal text made of different Strings are equal, as the Strings
  are. A `cstring` has no order: `<`, `<=`, `>` and `>=` of two are `E3005`.
- `String` implements `Hashable`, `Equatable` and `Cloneable` through the library's extension (`stdlib/core/String.maxon`), which the conversion wrote from
  the header of maxon's `String.maxon`, with the methods that the built-in `String` lacks (`hash()`) from maxon's source, and which is edited by hand since `String.maxon` graduated; the
  built-in `equals` meets `Equatable` and is called in place through a bound, and `Cloneable`'s `clone()` is the copy every
  `Copyable` value has here, which no type declares (a generic type's `Cloneable`, which holds only where its type
  arguments are `Copyable`, is left out). It is `Comparable` by `stdlib/core/String.maxon`, this compiler's own, since
  maxon's compiler makes it so with no declaration in its library.
- `name immutable T` on a parameter, or a result's `immutable T`, where `T` is a type parameter alone, is a plain `T`: a
  parameter is read-only already, and a generic body cannot give a frozen value of a `T` it holds. Of any other type it is
  `frozen with T`.

- On Linux and macOS `/` is a path's one separator and `\` is a byte of a name, where maxon's `FilePath.from` turns a
  backslash into a slash: `FilePath.from`, the literal, every `FilePath` method, `File` and `Directory` keep it, and a file
  URL's `%5C` decodes to it. `FilePath.isSeparator`, `rootLengthOf` and `joinedSpelling` are the library's one decision of
  the host's path syntax, which the compiler asks too, and the runtime's `isPathSeparator` its own below the library. `FilePath.from` refuses nothing on
  Linux and macOS but a URL that is not a file URL. A run of a program found on `PATH` looks for it as Go's `exec.LookPath`
  does (an empty entry is `.`, and a file found only through the working directory is refused), in the
  run's own `PATH`; the run passes the child the run's environment.
- `Process.setExitCode(code)` sets the code the process ends with when `main` returns, in place of `main`'s; the last
  code set before `main` returns wins, so a message of a service that `main` waits for may set it. Maxon has none.
- **There is no `acquire`, and no cown: a service is the unit of shared state.** maxon's `acquire a, b 'm' ... end 'm'`
  takes the states of several services on the caller at once and runs a block over them, through its runtime's acquire of
  several cowns (which its `CownTorture` drives). This compiler does not have it, and will not: states that share an invariant
  are one service, whose message changes them together (a `Bank` that owns its accounts, with `transfer` a message), and
  an answer comes back as a message or a `Reply`. A program names no cown and writes no behaviour of its own: the runtime
  runs each message as a behaviour on its one service (see "Frozen values and the engine under services in the IR" in COMPILER.md).
- **There is no program-wide registry (`default`).** maxon's top-level `default Key = <expression>`, with `Key.current()`
  and `Key.register(x)`, declares a global service or value that any thread looks up. This compiler has no globals of that kind:
  a program creates its services and passes their handles, explicitly, to whatever needs them. The library's one exception is the system's roots on disk: one block for the process, kept by the
  runtime in a word of the scheduler's record (`schedSystemRootsOffset`), set once by the one green thread that loads
  them, while the others that need them wait (Go's `once.Do(initSystemRoots)`), and never changed or freed while the process runs; no program
  names it, and it holds bytes, the roots' DER, their index and the load's status, not a value of the program, so the
  leak check of `--count-allocations` does not count it (it is the runtime's kept memory, as the scheduler's tables are).
- **`Scheduler.counters().timerScanSteps` is always 0.** maxon's cancel of a deadline walks its one timer heap for the
  entry, and the count is the entries that walk inspected. Here the timers are Go's heaps, one a processor, and a cancel
  leaves its entry dead where the entry's own index says (`timerCancel`, `greenTimerClear` in `runtime/timers.maxon`), so
  no cancel inspects an entry it does not name.
- **The scheduler's preemption and wake points.** A spawn checks no ask: the runtime's code is never stopped, and a green
  thread asked to stop while it spawns stops as the spawn returns to the program; and a timer's ready wakes a
  processor whose spinner, as Go's does, wakes another, so an idle sleep at more than one processor wakes machines that maxon's
  leaves asleep.
- **`async` starts any call that is one without it.** maxon refuses a method of a value, a closure or a function value, a built-in of
  the raw surface and a function that returns a float (`E2015`); here a coroutine makes each of these calls (see "Coroutines: async
  and await" in SUBSET.md), and what the call is made on is lent or moved in as an argument is. The await of a built-in access that
  the range analysis proves needs no `try`, as the access without `async` needs none.
- **`async` may start a function that never waits.** maxon refuses it (`E3073`: `async` is for work that waits); here a green
  thread is preempted anyway, so the coroutine of such a function simply runs.
- **There is no `parallelBoundary` and no `currentStackBytes`.** maxon's `Scheduler.parallelBoundary()`
  (`__Builtins.parallelBoundary` in the library) marks a function that only computes as one that `async` may start, and
  `Scheduler.currentStackBytes()` (`__Builtins.gtStackBytes`) reads the size of a green thread's growing stack. This compiler
  has neither: `async` may start any function, and CPU work is spread over the processors by a
  parallel loop or a service; and nothing reads the size of a green thread's stack.
- **An async call lends its coroutine what it passes, instead of sharing it** (see "Coroutines: async and await" in SUBSET.md): a place
  at a `let` parameter, an element, a promise or what a method lends among them, is the coroutine's to read until the promise is awaited, so the caller may read it but not change
  it, move it or pass it `mutates` meanwhile (`E3943`, this compiler's), where the old compiler lets the caller write a `var` its
  coroutine reads, kept alive by reference counts. A place at a `mutates` parameter lends the variable it is rooted at, which nothing uses
  until the await (`E3102`): an element or a field of `self` too, where maxon takes a local variable alone (`E2015`), and maxon hands a
  promise to no parameter that only reads it (`E3141`). An `await` or a `.cancel()` written over a conditional or a match is
  the conditional or the match of the awaits or cancels, so each branch is awaited where it starts, where maxon refuses a promise
  that reaches its await through a join (`E3141`). A temporary that an argument lies in or borrows moves into the coroutine with
  it. A statement that awaits or cancels the coroutine it starts is held to none of this, only to the rules of the call without
  `async`. A tied
  promise is any whose call lent a place, not only mutable data, or whose result is a borrowed place or whose result or error holds a borrow, and it may not be assigned to a variable declared before
  it. The await of a function that returns a managed place or a view `borrowed` gives that place, held to what the call was lent as the
  call's result is, where maxon's await takes a counted reference; its promise is tied whatever the call was given, and its variable
  takes no other promise (`E3212`). A result that holds a borrow (a view, a record or tuple that holds one, an iterator) is
  held, from its await, to what the call was lent, as the call's result is, with the same rules for its promise. An async call passes nothing that is not `Droppable` to be owned by the coroutine (`E2015`: a `consumes` parameter, or a temporary or a managed default at a `let` one where the statement does not await the call at once; `await async conn.close()` may end one), which maxon passes. A promise whose result or error is not `Droppable` is not cancelled (`E3017`), dropped or overwritten
  as a part of what holds it, or discarded as a reply (`E3919`, `E3017` at a bound), where maxon's cancel and its drop lose the value: `p.requestCancel()` ends
  such a promise's work early and leaves its value to the `await`. `p.wait(deadline)` gives the caller a way to wait for
  completion while keeping the promise. Expiry ends only the wait. `p.cancel()` waits for a coroutine that has started, as maxon's does for a tied
  promise, where maxon's returns at once for any other and lets the coroutine run on behind it: what the coroutine prints
  after its cancel comes before what the caller prints after it. So does the drop of a promise in a container, which
  cancels it as `p.cancel()` does, where maxon's returns at once; an array's or a record's drop cancels all of its
  promises before it waits for one, so a coroutine there that has not started never starts, but in a container of
  containers a coroutine that has not started may start while the drop waits for one before it that has. A cancel
  reaches the coroutines the cancelled one waits on in an `await`, `p.wait` or `awaitAny`, parked there or entered after the
  cancel, and on down the chain, as a Go context cancels the contexts derived from it, where maxon's leaves them to run to
  their natural end; one of them that has not started still runs its function, as a goroutine started under a cancelled
  context does. A cancel of a coroutine that waits in a run of a child process ends the wait and leaves the child running
  (`ioFailed`; docs/SUBSET.md, "The OS"), where maxon's wait lasts to the child's exit. A value
  that holds a promise is not put in an interface value (`E3919`), where maxon walks its conformers at the doors that
  share it.
- **A value bound to its green thread reaches no other, a coroutine's and a closure's included.** A type the library marks as
  bound to the green thread that made it (a `threadBound` row of `maxon-bin/ast/builtins_types.tsv`: `__ManagedPin`, so a `MachinePin`, and on Linux the
  table of held threads, `__ManagedHeldThreads`, so a `DebugPort` there) is refused (`E3217`), where it or a value that
  holds it would be an argument of an `async` call, at a `let` parameter or a `consumes` one, or a temporary that moves into the
  coroutine with an argument made from it, or what the call is made on, a read of a lazy argument, or a capture of a closure, which a
  coroutine or a parallel loop's iterations may call (`ast.threadBound`; the closure's type says nothing of what it captured). So is a
  cursor or a view over one, and generic code is held to it at each instance (`ir.requireStartCrossings`, `ir.requireCapturesStay`).
  maxon compiles these and ends in its run-time fatal error, when the coroutine lifts the pin or closes the table from a green
  thread that did not take it. Every other OS handle (pages, a trace, a `DebugPort` on macOS and Windows) passes an
  async call and a closure as maxon's does, and is refused only where maxon's walk refuses it, at a send. A row names the systems
  where it binds: a `DebugPort` holds its table of held threads everywhere, and the table holds the pin of the green thread
  that opened it on Linux alone, so a program that lends one to a coroutine compiles for macOS and Windows and is refused for
  Linux, with words that name the Linux table.
- **A promise leaves an array only by a door that removes it.** maxon moves a promise out of an array slot at run time
  (an await of `ps.get(i)`, or of the variable of a `for` over the array), leaving the slot empty, and aborts with 118 at a
  second take of one slot; this compiler has no run-time take: a promise leaves an array by `pop`, `remove`, `swapRemove` or
  `drain`, or is kept in a `Slots` and taken with `take`, and the move out of an element is refused (`E3901`) with that
  advice. The converter writes a loop that awaits every element as a walk of the array's drain where nothing else can
  tell.

- `Clock.nowNanos()` is a built-in and the rest of `Clock` the library's (`stdlib/system/clock`), so `Clock.nowMs()` and the others need no more than naming. Natively a reading is the
  performance counter (`QueryPerformanceCounter`) in nanoseconds; the interpreter's clock moves by 1000 ns at each reading and by 1000 ns every 1000 steps of the run, so a run is deterministic and time passes with its work.

- `Scheduler` has `processorCount()` and `machineCpuCount()`, which maxon's give as `SchedulerProcessorCount`, here a `Count`,
  `yield()`, the pins `pinToMachine()`, `unpinFromMachine()` and `pinDepth()`, and `currentMachine()`, the thread running
  the green thread numbered from 1 in the order the threads started, a number that no later thread is given; the library tiers have maxon's floors
  `__Builtins.sleep` and `cpuCount`. `counters()` is maxon's `SchedulerCounters`, fourteen `SchedulerEventCount`s each read
  on its own: `steals`, `retakes`, `maxActiveWorkers` (every thread started to run green threads, those that have ended too), `recycledThreads`,
  `timerStarts`, `syscalls` (the blocking brackets entered, including each call of a socket's or a pipe's transfer and of an accept, which never wait and are bracketed as Go brackets `syscall.Read`; a clock's read is never counted), `slices`, `preempts` (the monitor's asks honoured), `parkWakes` (the
  returns of a thread's park on its note or of its wait in the event queue's, not the monitor's sleeps), `netpollBlocks` (the
  parks on an event entry), `idleProcessors`, `threadRecordsCarved`, `timerScanSteps` and `globalPushes`; the interpreter's scheduler
  answers one active worker and no idle processor, and halts a read of any other count (`// native-only: scheduler`). maxon's `parallelBoundary` and `currentStackBytes` are dropped (above).
  `quiesce()` is maxon's: the calling green thread waits until nothing else can run and answers how many green threads and
  behaviours are left live (`GreenThreadCount` there, a `Count` here), and one green thread waits at a time: a second ends the
  program with maxon's runtime abort 123 (`schedulerQuiesceWaiterTaken`, exit 2). The thread that is counted idle when no
  thread runs and nothing is pending (`checkDead`, below) claims the waiter under the scheduler's lock (`claimQuiescer`,
  `runtime/quiesce.maxon`), and puts it on the global queue with the count; a wait is never cut short, so a thread inside a
  blocking call, which runs, holds the answer back until it returns; a wait for a file's lock that the program itself
  holds is a park and no such call. A
  cancel or drop of the waiting coroutine readies it with the count as it stands (`cancelQuiesce`), and one cancelled before it
  waits does not wait. The interpreter answers it when no thread can run and no timer is set, and ends a second waiter the
  same way. The library tiers have maxon's floors `__Builtins.gtQuiesce` (`quiesce()`), `gtIsComplete` (a promise's
  `isComplete()` over its `inner` handle), this compiler's own `coroutineCancelled` (whether the running coroutine was cancelled, which
  `runChildFedAfterLine` asks between its reads), `awaitAny` (an array of promises' `awaitAny()`, refused with `E3005` and maxon's words
  for an operand that is no promise array), `schedMaxActiveWorkers` (`counters().maxActiveWorkers`), `schedIdleProcessorCount`
  (`counters().idleProcessors`), `schedGtRecordsCarved` (`counters().threadRecordsCarved`) and `schedProcessorCount`
  (`processorCount()`, a `WorkerCount` as that is, where maxon's is a `Count`), each refusing an argument (`E3036`).
  The scheduler's deadlock is maxon's: when main has not returned and nothing can run again of itself (a wait that nothing can end; an `awaitAny` of an array with no promise
  panics instead, `awaitAny of an array that holds no promise to wait for`), the thread that is counted idle last lets the scheduler's lock go and ends
  the program through the fatal door with Go's text in Maxon's words, `fatal error: all green threads are asleep - deadlock!`,
  a blank line, the wait-for chain (one line for each green thread that waits, what it waits for named by the function it starts in
  and by the behaviour of a reply: `main awaits waitForTheService`; `runtime/waitchain.maxon`), the stack of each green thread and
  exit code 2, as Go's `checkdead` does (`checkDead`, `runtime/deadlock.maxon`; the quiesce waiter is answered before it). It counts threads,
  as maxon and Go do, not processors: the threads that run green threads (`schedMachinesOffset`) less those that have ended (`schedEndedThreadsOffset`, Go's `nmfreed`), those on the list of
  idle threads (`schedIdleThreadCountOffset`, Go's `nmidle`) and those counted as waiting for what only another thread can give
  them (`schedLockedThreadCountOffset`, Go's `nmidlelocked`), all four changed only under the scheduler's lock, and the
  decision is made in the hold that counts a thread idle or ended (`stopThread`, `incidleLocked`, `endThread`). A thread in a blocking call, the one
  that waits in the event queue, one that a waker has taken off the list, one that has taken events and not queued them, and the
  monitor's hold of a processor it retakes, are running or bracketed as running (`incidleLocked`, `decidleLocked`, as Go brackets
  `retake` and its poll), so no thread has a flag of its own. A wait for a file's lock that the program itself holds is none
  of these but a park of its green thread (`runtime/filelocks.maxon`), so a program whose every green thread waits for such
  a lock is a deadlock, where Go's `cmd/go` waits for it in `flock` on Linux and macOS, and hangs. When none runs, a timer or an event waiter that is still pending
  keeps the program alive, as in maxon; with none the program is a deadlock. A thread that waits for its pinned green thread is
  counted idle once its processor is handed off (`stopPinned`, `startPinned`), as Go's idle locked threads are. The
  last event waiter to go while a thread waits in the event queue and no timer is armed breaks its wait (`breakIdlePoller`,
  maxon's `__sched_break_idle_poller`); a wait for a timer ends at the time of the earliest one that its thread read, and, where that
  timer was cleared since (a deadline that was met) and nothing else is pending, as the last other thread stops (`endStaleWait`), where
  Go reports the deadlock only once that time has passed. The
  interpreter ends the same way, with the same line and code, where no thread can run and no timer is set.
  At most 10,000 threads run green threads at once, Go's `maxmcount` (`schedMostThreadsOffset`): the thread that would pass it is refused
  as its number is reserved (`reserveThread`), and the program ends with `fatal error: thread exhaustion` and exit code 2. On
  Linux and macOS a thread's start that the system refuses with `EAGAIN` is asked again, up to 20 times over about 0.2 s, as Go's
  `newosproc` asks (`retryOnEAGAIN`). A thread that is needed by a thread with a green thread pinned to it is started by a
  template thread, which the process's first pin makes (Go's `templateThread`), so it inherits nothing of the pinned thread.
  A green thread that finishes pinned ends its thread, as Go's `mexit` does (`endThread`), so that no other green thread meets what the
  program did to that thread, its priority, its user or its signal mask; what the system ties to the thread, such as the trace of a
  process it traces, ends with it. `main`'s own thread runs no other green thread then, and waits parked until the process ends. The
  next thread that is made takes the context that an ended one left, under a number of its own. In maxon the thread runs on.
  `MachinePin` is maxon's (`stdlib/system/machinepin`, not converted) over the library's `__ManagedPin`
  (`stdlib/system/machinepin/managedPin.maxon`, a type of the raw surface that only the library tiers name, as `__ManagedFile` is):
  `acquire()` takes one pin as `Scheduler.pinToMachine()` does,
  `held()` says whether there was a machine to pin to, `release()` lifts it, and `surrender()` gives the pin up without lifting it
  and gives its token, as maxon's does for a table of seized threads, which lifts the pin by that token when it closes
  (`__Builtins.unpinFromMachineOf`, of the library tiers): it is an `export` method, visible in the tree of its module's parent as
  maxon's unmarked one is in its directory's subtree. A pin is an OS handle, which belongs to the
  green thread that took it, so a value that reaches one does not cross to another thread: a message parameter, a factory
  parameter, a reply, and a value held in a record, a union, an array or at an interface type are `E3217` (a `freeze` of one is
  `E3171`), as maxon's walk refuses what reaches a handle of its compiler-owned set; it is bound to its green thread too, so an
  `async` argument and a closure's capture of one are `E3217` (`ast.threadBound`, see "Where it differs from Maxon"). The rule
  of the sends is `ast.unsendable`'s alone, which
  reads the `osHandle` column of the `library` rows of `maxon-bin/ast/builtins_types.tsv` (set for `__ManagedPin`, and for the
  debugger's `__ManagedPages`, `__ManagedHandle` and `__ManagedHeldThreads`, the macOS debugger's `__ManagedExceptionClaim` and the Windows debugger's `__ManagedDebugWatch`, so a
  `ProcessTrace`, a `DebugPort` or a `MachTask` stays with its green thread too, and for `__ManagedFile` and `__ManagedDirectory`, so a `FileSource`, a `FileWriter` and a value that
  holds one is refused at a send as maxon's walk refuses them, where a socket moves and a `FileLock`'s `__ManagedFileLock`, which
  the old compiler has no counterpart of, is this compiler's own and is not marked). Its token is the green thread that took the pin
  (the library tiers' `__Builtins.pinToMachine()`, `rt.pinToken`, which `Scheduler.pinToMachine()`'s `rt.pin` is the boolean
  form of; `0` off a green thread, `1` in a program without the scheduler, the interpreter's thread number from 1), and its
  release (`__Builtins.unpinFromMachineOf`, `rt.unpinToken`) is a fatal error with maxon's three messages when the code is on no
  green thread, when the running green thread is not the one that took the pin, and when that thread holds no pin any longer
  (an `unpinFromMachine()` lifted it). Differences: a `MachinePin` has the destructors `release(destructs self)` and
  `surrender(destructs self)`, so it has no copy and no drop, as a file does, and where maxon's drop unpins and its `release()`
  finds a released pin released, here a pin that is left is `E3919` (but by a failure that ends a test), a second release or a surrender after a release is a use of
  a moved value, `clone()` is `E3918`, and `held()` is read before the
  release. A file or a directory is not bound to its green thread (it has
  no `threadBound` row): as in maxon, it passes an `async` call and a closure, and is refused where it would cross to a service
  (a message's parameter, a factory's parameter, a reply, and a value that holds one of them) or be frozen.

- Conditional compilation and tests (see "Conditional compilation and tests" in SUBSET.md): a branch of `#if` is indented a tab deeper than its
  directives and each branch holds whole declarations, members or statements (Maxon lets the layout be what it likes and a branch
  be any run of tokens); `os(...)` and `arch(...)` hold for the target that the program is built for, `debugstream(true)` holds only in a build given `--debugstream`, and `bootstrap(true)`, a condition Maxon does not have, only
  in a build by a seed, given `--bootstrap`. A `test` of a module's `.maxtest` file runs under `maxon test`, which takes maxon's
  `maxon test [target] [<directory> | <file.maxtest>]` (`maxon-bin/driver/unittests.maxon`) with its runner's options, outcome states
  and process per file (see "Tests" in COMPILER.md and the `test` command; the differences are the entries on `test` above). A test of a program is checked and
  left out of the program, and a `.maxtest` file is read only by a compile of tests or where a project names its files itself (a
  spec test).
  There is no top-level `default` (`default Key = value`, which Maxon reads with `Key.current()` and `Key.register(value)`): it
  needs a global that the program initialises before `main` and replaces, and the read-only values of Maxon's regions.
- **The report of the breaking changes since a project's last build** (CLI_REFERENCE.md, "Breaking changes since the last
  build") is maxon's, with its compiler-version record, but `build` and `test` write it on standard error, where maxon's wrote
  it on standard output (`test --json` on standard error), and the record is at `<cache>/projects/v1/<key>.mxpv` where maxon's
  was at `<cache>/project/v1/<key>.mxpv`, so a record maxon wrote is not read. `maxon breaking-changes [<path>] [--since=X.Y.Z]
  [--json]` is a command maxon did not have: it prints the same report on standard output (its first line `Breaking changes since
  maxon X.Y.Z:` under `--since`), or as a JSON document, and writes nothing. The MCP server's `breaking_changes` runs it with `--json` and answers its document as `report`, where maxon's tool
  answered `recordedVersion`, `compilerVersion` and `changes` at the top of the answer; its `path` may be left out (the working
  directory), and the project is the one a build of the path takes (the outermost `.maxproj` file above it), where maxon's tool
  took the nearest.
- **maxon's `@heap` is not taken.** maxon writes `@heap` before a `let` or a `var` to put the binding's record on the heap;
  every record is a box here and where a value lies is the compiler's choice, so no attribute stands on a binding and the
  line is a syntax error. The converter drops the word from converted code and keeps the binding.
- Default parameter values (see "Default parameter values, static fields, default throws and fallthrough"): a default that
  trails off is the parser's generic `E2010`, and a default on a closure parameter has no syntax. A discard parameter `_`,
  defaulted or not, is maxon's: it binds nothing (a read of `_` is `E2004`), takes its argument by its place or by the label
  `_:`, which names the first `_` (`ParamFlag.discard`), where a built-in's `_` takes it by its place alone.
- **`E2025` of `return ... and fallthrough` is reported at the arm's statement.** maxon reports it at the `and`; here it is the
  column of the `return` that the `and` follows (`1 then return 10 and fallthrough` is refused at `return`), since the arm is the
  statement and `and fallthrough` its ending (see "Default parameter values, static fields, default throws and fallthrough" in SUBSET.md).
- Values that hold a borrow (see "Borrowing values" in SUBSET.md) are this compiler's: the old compiler's cursor retains its buffer by a reference
  count, so a cursor, an iterator and a record that holds one go anywhere, where here they borrow what they were made from and
  stay in its scope. An iterator that escapes, returned past the collection it walks, stored in a field of a value that may
  outlive it, captured, boxed, or given to a type parameter, is refused (`E3927`), and a collection is held while an iterator
  of it lives (`E3186`) where maxon re-reads the live length.
- An interface may bound its associated types with `where` (see "Generics" in SUBSET.md), which maxon's grammar has no place for: maxon
  checks an extension of an interface again for each conformer, so it never needs `Iterable`'s `Iter` to be known as an
  `Iterator`, which an extension checked once does. `stdlib/core/Interfaces.maxon`, which has graduated, writes the `where`
  that `Iterable` needs, and has none of the members of its extension that a form of this compiler's own replaces (the old compiler's
  `withIterator()` and its typealias, for which a for walks `enumerated()`).
- maxon's `Array.maxon` was converted to an extension of the built-in `Array` (`cursor`, `createIterator`, the `ArrayIter`
  typealias, and the `Iterable` conformance with its type arguments; `appendMemory`), the iterator type, and the extensions
  that the converter renamed to the built-in table's `T`, with the field `managed` written `self.managed`, the members the
  built-in declares left out, its conditional `implements` kept, and maxon's `__Builtins.elementsHashAsStorage()` and
  `__Builtins.hashArrayStorage(self)`, the second's digest made a `HashValue` by `hashValueOfDigest`: that is `stdlib/core/Array.maxon` and
  `stdlib/collections/array/Array.maxon` now, which are not converted any more, since the file graduated, as the extension
  of the built-in `String` that maxon's `String.maxon` gave (`stdlib/core/String.maxon`), with `GraphemeIndex`
  (`stdlib/text/string/String.maxon`), is not. A scalar typealias of a generic type or of an extension of one is one type
  that every instance has, which its values tell apart by the brand of the typealias of the instance they came through (see
  "Brands of the typealiases of a generic type" in SUBSET.md), where maxon makes a type of each instance: a value that came
  through no typealias of an instance (`3 as Wrapper.Idx`) fits every instance here.
- An iterator lends its element: `stdlib/core/Interfaces.maxon` writes `returns borrowed` on the requirements of maxon's
  library interfaces that hand one out (`Iterator.current()`), so a loop over an iterator, and the code of an extension of
  `Iterable` that walks one, borrow each element where maxon shares it by a reference count. Moving it on is `E3900`, whose
  fix is the copy, `.clone()`, with the `where ... implements Copyable` the method then needs: a choice, since a type
  argument may change in place, which `maxon fix --choices` makes (see "A value has one owner"). A method that
  gives a value meets a requirement that lends only where the requirement's receiver is `let` and the value is a scalar
  that is not a float (`E3016` otherwise).
- maxon's `Cloneable`, `clone() returns Self`, is met by the `clone()` every Copyable type has (see "Generics" in SUBSET.md): the
  interface extends `Copyable`, so a type that implements it and cannot be copied is `E3918` where maxon would refuse its
  generated `clone()`, and no type declares a `clone()` of its own: `stdlib/core/PrimitiveExtensions.maxon` has none of
  maxon's `clone()` whose body is `return self`, which is that built-in clone. maxon's `Array` is `Cloneable` whatever its
  element; here it is where its element is (`stdlib/core/Array.maxon`), since an array of an element that cannot be
  copied cannot be.
- An `extends` clause may bind the associated types of the interface it names, `interface IntWalker extends Walker with
  Ints` (see "Generics" in SUBSET.md), which maxon's parser does not read: there an interface that extends one with associated types
  can only redeclare them by name or leave them to a conformance to the parent beside it. Here that implicit binding is
  refused: a bare `extends Walker`, or `implements Walker` beside a conformance to the child, is `E2056`, and the child
  declares the parameter and passes it on, `interface Sub uses Item extends Walker with Item`. maxon bound each
  associated-type name once, by name, so a second binding of one interface was caught by `E3016` at the method that named it,
  and passed where no requirement did; here an interface's `extends`, a type's conformances that a module sees and a type
  parameter's bounds reach each interface at one binding, and two reaches that can differ are `E3995` at the declaration. maxon refused
  a type that two modules gave two bindings of one interface anywhere in the program; here a module that declares neither conformance
  may see both, since each carries its own module's methods, and the program chooses the binding where it names one (a bound, an
  argument, where a call's result goes, `t as Base with X`): where it names none, no order of modules decides, and the call or the
  value is `E3179` or `E3941`.
- `returns borrowed T` (see "Ownership" in SUBSET.md) is this compiler's: the old compiler has no function that gives a place instead of a value,
  so a lookup through a function there gives a copy. It is Hylo's `subscript` with only a `let` accessor, written as a
  function and restricted so that it needs no coroutine: the place is returned, never yielded, so no code of the callee
  runs after the caller's use of it. A projection borrows, for as long as the caller uses it, those of its arguments
  that the callee may return a place of, which the compiler proves from the callee's body, where Hylo's borrows them
  all; it borrows them all where no body decides. Its `return` of the contents of a frozen value is this compiler's too. Its
  `mutates` form is a method with a `mutates self` receiver whose every `return` lies in `self`, which lends a place the
  caller may change (Hylo's `inout` accessor), so no place it returns is reached through a `let` field (`E3926`). A method
  with a `let` receiver that returns such a place lends it only to be read, and so does a `mutates self` method that returns
  a place in another parameter, whose receiver the call changes and the result does not borrow, where Hylo's `inout`
  accessor yields a place of `self` alone.
- `extension`: its target is `int` or a type's name and takes no `with` (a syntax error: an extension of a generic type extends every
  instance of it, and the conversion warns of one that writes type arguments). There is no `typealias` in the extension of an enum or a union, and none of `Set` or other library types
  the compiler does not have. A typealias of an extension of an interface names the interface's associated types as its
  methods do: `typealias ElementArray = Array with Element` in `extension Iterable` is an array of each conformer's
  `Element` where a method that names it is instantiated. It is the extension's for every conformer: a conformer that declares
  a typealias of that name in its own body keeps its own there, and the extension's methods still read the extension's,
  where maxon's copy of the extension for that conformer reads the conformer's. So two conditional extensions of one interface
  cannot declare one name (`E3061`), even where each is withheld from the conformers the other reaches, where maxon gives each
  conformer the extensions that reach it. An extension of an interface is Hylo's: its body is checked once, generic over the
  conformer, where maxon parses it again for each conformer with the conformer's names in scope, so there it may use what
  one conformer has (a field, a method the interface does not require, an operator or a value of another type for an
  associated type) and its errors name the conformer (`type 'Square1' has no field named 'spare'`, here `'Self'`). Its
  methods are dispatched statically: where maxon's copy for a conformer calls the conformer's own method of a name, a call
  inside the extension, through a bound or on an interface value here runs the extension's. They reach every conformer, an
  enum, a union or an integer type too, where maxon expands them onto `type` conformers alone and refuses one on a
  primitive (`E2015`). A conditional extension's message says `where Item implements Sizer` for maxon's `where Item is
  Sizer`. Extensions and the conformances they
  declare are scoped, where maxon sees every extension from every directory of the program: an extension at home, whose
  module declares the type or the interface it extends, or an interface it says the type implements, is seen in every
  module that reaches its module, and any other only from its own module and the modules that name it. Hylo scopes them by
  its `import` lines; a module here has none, so an extension at home needs no mention. A bound is met by the conformance seen from
  the module that instantiates the generic and passes it on with the instance, two extensions seen at one call that add
  one method name, or one typealias name, are `E3942`, and two conformances of one type to one interface seen at one place are `E3941`. A module
  that declares neither the type nor the interface gives its conformance to no other module (Hylo's orphan rule). A method
  that an extension declares under the name of a method in the body of a type of another module is `E3006` at the
  extension's method, reported when the modules are verified. A typealias of an extension is a member of the type for the
  modules that see it, where maxon has one member of each name for the whole program: two extensions of different modules that
  add one name are `E3942` at the use that sees both and not `E3061`, and `Type.name` of a generic type, where it names a
  typealias that is not scalar and would need the type's arguments, is `E2015`. A typealias of an instance names every typealias of
  its generic type at that instance (`IntWrapper.Items`), where maxon names only the ranged ones so. A function
  typealias of a non-generic type or extension is a type of its own, as a top-level one is; in the body of a generic type it is not.
  A typealias that an extension of a generic type declares over its type parameter is not a name at file scope, so naming it
  there is `E3011` (an unknown type), where maxon reaches the alias and refuses it at the door (`E3005`).
- `extension int`: every member, a method, a conformance's witness or a static function, is generic over `Self`, a type
  parameter bounded by the integers alone, and a call binds it to the type of its receiver: `port.itself()` is a `Port`,
  and `big.equals(u64.max)` takes a value of the type of `big`, where maxon's one body reads every integer as a signed
  64-bit word and its `Self` is the one family type. A value of an alias that goes past i64.max is read as unsigned by the
  body's comparisons and interpolations and by the library's `hash`, `equals`, `compare` and `toString`. The body is checked
  once, against the family alone, so what depends on the instance's range is refused: arithmetic, a bitwise operator, a
  shift or a negation on `self` or another `Self` is `E2004` (`Cannot operate on Self and int`), with the conversion that
  fixes it in the message (`try self as FullRangeInt otherwise ...`, or `self as Word64` for its bits). A comparison with another
  `Self` or an integer constant, a `match` on it, a bound of a counted range, a string interpolation, a conversion with `as` and
  passing it on are accepted, where maxon's body does arithmetic on `self`.
- `for` loops (see "Primitives" in SUBSET.md): a `Map`'s entries are lent, not copied, as a tuple of two borrows (see "Tuples" in SUBSET.md), and the
  map is held while the body runs, so a body that changes it is `E3186` where maxon re-reads it; so is a `List` or a
  `String` that the body changes, where maxon's loop over a list ends when it finds no next node. A loop over a `String`
  gives each grapheme cluster as a `String`, a view of the walked String's bytes, where maxon's gives a `Character`. `E.allCases`
  and `E.allCaseNames` are a new array each time they are read, since an array has one owner. Not supported, and left as it is by the converter: a loop over `graphemes()` or `characters()`; a loop over `split(delimiter)` walks the array of its pieces. maxon's `for (iter, x) in xs.withIterator()`, whose iterator the
  body asks for `iter.index()`, is `for (i, x) in xs.enumerated()` here, as in Hylo and Swift: the loop binds the index
  itself and there is no iterator object, so an array is walked with its indexes at the cost of the plain loop, and any
  other collection with the count of its passes, which is what a range's `index()` gives in maxon. The
  converter rewrites the one form into the other, `iter.index()` into the name, also where the sequence is written in
  parentheses or as `try xs.withIterator() otherwise panic(...)` (whose panic, in maxon, traps on an empty collection); a loop
  whose body uses the iterator for anything else, or that binds the pair whole or keeps the iterator outside a loop, is left as it is. `for x in xs.drain()` is this compiler's own: a walk that moves each element of an array out and
  leaves the array at count 0 with its buffer, which maxon writes as a loop of `pop()` or `remove(0)` and a `clear()`.
- Match arms name the case of an enum or a union by its bare name; a qualified `Color.red` is `E3075`, once for the match as
  maxon does (maxon's `Type.case` arms of a handler over the combined error of several errors are not supported, see
  "Errors of the program"). A bare `int` or `float` is the full range of its kind only on the right of a `typealias`
  (`typealias Pair = (int, int)`, `typealias Op = function(int) returns int`); anywhere else it is `E3005`, and as the
  target of a cast it has the cast's own wording. `int.fromString` and the other static functions of `int` are library, as
  `float.fromString` is (below).
- Interface values (see "Interface values" in SUBSET.md): maxon's interface value refers to the value it was made from, which the
  program shares; here the box owns the value, which moves into it (a borrowed one takes `.clone()` or `consumes`), and a
  `let` parameter is lent the caller's value for the call. It is one word, the box of the value and its table, where
  maxon's is two (the value and the table), so none of maxon's refusals that the second word makes are here: an interface
  type in a function type, a closure's parameter, a tuple element, a requirement's parameter or result, a container's
  element and the result of a function that throws are all allowed. A parameter of an interface type is a value of it
  whatever the argument, where maxon monomorphizes the function for a concrete argument. `clone()` of one needs the
  interface to extend `Copyable`, which an interface may do and a type may not, and so does `clone()` of a record or an
  array that holds one (`E3918`), where maxon clones the value the interface holds. maxon has no way to get the value back;
  here `try x as Square` takes it out of the box and fails with `CastError.otherType`, an error of this compiler's own, where
  the box holds another type. A `mutates` parameter of an interface type takes only an interface value. An interface value
  crosses between threads (frozen, sent in a message or a reply, read by a
  `parallel`) as the value in its box does, which is judged where it is put there (`ast.unsendable`, `E3919` for a
  promise, `E3217` for an OS handle (a `MachinePin`), `E3927` for a borrow, and in generic code at each instance), where maxon walks the conformers the program
  converts to the interface at the doors that share it and refuses one that holds a function value (`E3171`, `E3217`,
  `E3963` are not raised for an interface value that holds a function value). A function
  value in the box crosses into a service, which a message can call only through the interface's methods (`E3221`, unless the
  interface requires service).
- A bound names its associated types: `where T implements Taker with E` (a type parameter of the declaration's own, or a
  type the declaration knows, `Taker with ExitCode`), and a bare `where T implements Taker` is `E2056`. A generic body is
  checked once, so a call through the bound takes and gives values of `E`, never of a concrete type: where maxon's body over
  a bare bound passes an `ExitCode` to `self.item.take(c)` and checks each instance with the conformer's binding, a program
  here declares `type Box uses T, E where T implements Taker with E` and gives `run` a parameter of `E`, or binds
  `Taker with ExitCode` where it means that conformer. The owner's decision Q2 (a bare bound whose projections `T.Element` are
  opaque in the body, checked once) is not built: no program it would accept differently is among maxon's spec tests, which
  pass concrete values there.
- Associated types held at an interface (see "Interface values" in SUBSET.md): maxon holds an associated type at an interface for the
  whole program wherever a use site writes it so (`Bag with Cursor`), and refuses every conformer of the interface whose
  binding there does not implement that interface (`E3126`), or that binds the interface itself (`E3120`), and the holding
  itself where a requirement takes the associated type as a parameter (`E2015`). Here a widening is a conversion of one
  value, checked where the value is put in the interface value, by the conformance that module sees: `E3126` and `E2015`
  are raised there, a conformer that is never widened is not refused, and a binding that is the interface itself needs
  no widening, since an interface value is one word, so `E3120` is not raised for it. A bare interface may be held at (`Bag with Cursor` where `Cursor` has associated types of
  its own), and maxon's `E2015` for a holding whose conformers its share walk would follow through ever deeper instances
  is not raised, since no share walk is made. A call through a
  value of a bare interface of a requirement whose signature names one of its associated types, a `for`'s among them, or of a method that an extension of the interface adds (its instance is made at the associated types, so it names them whatever its signature says), is `E3120`: the value's
  type must say the binding (`Bag with (Integer, Cursor)`). maxon types such a dispatch by the binding every conformer of
  the program agrees on, refused only where they disagree (`E3119`) or the binding is not a plain word; an agreed binding
  is a search over the conformers, whose answer would change when a module is added, so here the receiver says it, and
  no such fold is made, per module or for the program. For the
  same reason a value of a bare interface does not fill a place that binds the interface's associated types (`Taker with
  Integer`, or `Taker with T` in a generic body, `E3005`): it does not say what its conformer binds, where maxon accepts it at
  a concrete binding and refuses it, with `E3127`, at one a generic body leaves to its instance.
- Grapheme clusters follow UAX #29 from the Unicode 16.0.0 tables (without GB9c), where maxon's own rules join only the
  marks in a few ranges; a string of other Extend, SpacingMark or Prepend code points counts fewer clusters here. The views
  of a string (`bytes()`, `codepoints()`, `utf16()`) and their iterators hold a copy of the string rather than viewing it.
- A code point of a `String` or a `Character` is decoded as Go's `utf8.DecodeRune` decodes it: a byte that starts no
  well-formed sequence is U+FFFD and one byte long, where maxon decodes an overlong form, a surrogate or a lead before a
  byte that is no continuation as a sequence.
- `resize` of an array whose element may have no zero value (a type parameter, a String, a record maxon does not pack) is `E3106` in
  every tier, the library's too, where maxon's library grows its slot tables and its arrays of empty slots so: a plain
  `Array` has no empty slot below its count, and a library slot table is a `__SlotArray`.
- An `Array` has none of maxon's slot operations, `clearSlot`, `fillSlot`, `takeSlot` and `lendSlot`, in any tier: they
  are a `__SlotArray`'s, which has no `.managed`, so no array or buffer is made of empty slots, and a slot array is walked
  by its own cursor, `__SlotArrayCursor`.
- `FixedArray` (see "Primitives" in SUBSET.md): it is a built-in array's box, not a library record over a raw
  buffer, so it has no `managed` field, no `init(managed)`, no member called through the type's name (`FixedArray.set(v, ...)`)
  and no `__ManagedMemory` refusals. `set` and `refill` take `mutates self`, as an array's writes do, where maxon writes
  through a `let`: a borrowed element would otherwise be dropped under its borrower. A `try` around a get or a set that the
  range analysis proves is `E3944`, as any `try` that covers nothing that can fail is (maxon's `E3055` and `E3083` are two of those). A
  generic body is checked once, so `create()` or `create(n)` of a fixed array of a type parameter is `E3106` whatever the
  instances are, and an enum's first case is no zero value, as for `Array.create(n)`. An extension of an interface makes a
  fixed array of the interface's type parameter with `create(value: v)`, where the parameter is `Copyable` and may not
  borrow (see "Borrowing values" in SUBSET.md). The count of a type is an integer literal, so `with K Int` and `with 3.5 Int` are the parser's generic `E2010` rather than `E2069`. Two typealiases of one fixed array are one type, as every typealias of an instance is. A fixed array holds an element of any type
  that has a zero value, and its `create()` refuses one that has none (`E3106`, a `Promise` among them), where maxon refuses at
  the alias an element that is neither scalar nor managed (`E2015`).
- `sizeof` and `countof` of a concrete type are integer constants, as a literal is, where maxon types them `Count`, so they
  fold and fit any integer type that holds them. A character literal in arithmetic is the same: a bare constant of its code
  point, fitted per use, where maxon types it `Codepoint`, so `show('a' + 1)` and `show(sizeof(int))` over a `show(v Score)`
  fit, and `base + countof(Vec3)` over a `Small` `base` is the span it computes, where the old compiler refuses each as two aliases. `sizeof` gives the bytes that a value takes by its declaration (LANGUAGE_REFERENCE.md,
  "`sizeof` and `countof`"), the same on every target: it agrees with maxon for a `bool`, `int`, `float`, `ExitCode` and a
  record whose fields take 8 bytes each. It differs for a narrower range, a `bits(n)` narrower than 64 or an enum, each of
  which maxon counts at 8, and for the records and tuples that hold one; and where maxon's value is its inline layout: a
  `String` is 8 here and 56 bytes there, an array 8 and not maxon's 48-byte record, and an inline packed record (all `let`
  fields fitting 64 bits) the sum of its padded fields rather than one word. An 8-byte integer beside empty cases takes
  8 bytes when the range leaves a pattern for every empty case and 16 otherwise. `sizeof(byte)` has no meaning, since there is no
  `byte` type.
- Tuples (see "Tuples" in SUBSET.md): a tuple is owned by one variable like a `type`'s record and not shared by reference counting, so
  assigning it moves it and `.clone()` copies it. A tuple whose every element is a value with nothing to drop (an integer, a
  float, a `bool`, an enum) is held in place, of any length, and allocates nothing: a function returns one of up to four
  integers, `bool`s or enums in registers, and a longer one or one with a float through an area in its caller's frame,
  where maxon returns a pair of such words in two registers and boxes a longer tuple.
  A tuple with any other element (a String, a record, a box) is a heap record. Destructuring a managed element out of a borrowed tuple, which Maxon shares, is `E3900` and takes
  `.clone()`, and so does naming it in a `for (a, b) in xs` over a collection of them. A tuple of bare numbers has the ranges of
  its numbers (`(int(1 to 1), int(2 to 2))`, for the messages that name it), not `(int, int)`, and two tuple literals of
  different numbers are two types. The spelling `t._0` of an element that some of Maxon's specs use is written `t.0` by
  the converter, in code and in the interpolated parts of a string (`"{t._0}"`). A cast between tuple types converts each element exactly as `element as T` would, as maxon's does, with the same
  refusals and diagnostics. A cast takes its operand, as `let` does, and no cast copies: a cast that converts an element converts the operand it took,
  and one whose every element only rebrands gives the operand's value, moved. So the source cannot be used after a cast that
  converts an element (`E3102`) and a borrowed tuple cannot be cast (`E3900`); the fix is to cast a copy, `t.clone() as T`.
  A cast that can fail runs every fit and recovery on the whole operand first, and a failure leaves an owned local that is the
  whole operand with its value. One that may narrow an element fails with `overflow` as the element's cast would, so it
  takes a `try` where maxon's traps at run time. A cast between `T` and `frozen with T`, at any depth, is `E3005` with the
  `freeze` or `thaw` fix. A position after a `.` (`x.0`) is the grammar's, whatever the value is, where maxon's parser reads it
  only after a tuple: of a value that is no tuple, a type parameter, a record or a number among them (`1.5.3`), and of a place past a
  tuple's last element, it is the checker's `E3997`, not the parser's `E2010`. Not supported: a tuple of a type parameter read by field in a
  generic body, and a one-element target list `(x) = e`.
- **The debugger** is maxon's batch mode and its prompt (see "Debug info" in COMPILER.md) on x64 Windows, x64 and arm64 Linux and arm64 macOS; macOS's host
  drives the program through its Mach task, where maxon went through debugserver, and Linux's through `ptrace` over the library's `ProcessTrace`. Its events, its breakpoints and the profiler name a function by its display name (see "Debug info" in COMPILER.md): its symbol (`export::named`), and for a test its module and its declaration (`export::test 'zero is zero'`), and a `stop` carries
  no `thread`: `threads` lists the green threads, by the ids the runtime gives them. Stepping finds a call by what the instruction did to
  the stack (it pushed the address after itself), where maxon decodes it with its x64 classifier, whose conversion needs
  maxon's own code shapes.
- **The debugger drives a Windows program through the library's `DebugPort`**, as maxon's does, and a `DebugPort` moves a
  read or a write of any length, a window of its scratch region at a time, where maxon's refuses one past 512 bytes. It holds
  a thread it suspends by the thread's id, never by the value of the handle that named it, and `resumeAll` lets every one go.
- **The debug info sidecar**, which `build`, `run`, `execute` and `test` write unless `--no-debug-info` (see "Debug info" in COMPILER.md),
  is maxon's format, version 16. A `--coverage` build fills its coverage points, where a point that no code carries is
  eliminated only while code of its function is live: a function that no code is left of reads as never run, where maxon's
  read it as eliminated. The globals are this runtime's words
  (`g.mainContext`, `g.tlsSlot`, `g.tlsOffset`, `g.processStart`, `g.pinDepth`, `g.exitCode`, `g.exitSet`, those the target
  defines and the link keeps), where maxon's had words this runtime has not (the green threads' list, the hold epoch, the
  saved frame). A constant word is four bytes of the constant data, a word two of them, where maxon's held one field's value. A
  row is where the span of the code changes (every
  statement's start, and the code of inlined bodies), a line entry where its line differs from the row's before it or it
  starts its function; the layout table adds `ImageTextBytes`, the length of the code the build id hashes, beside maxon's
  `ImageTextRva`; and the header names the compiler as `maxon`. The types are this compiler's layout: a String is two words in
  place, so a String local has two records, the second with the flag `secondWord` (2, this compiler's) for its word (the length and its bits), and
  the kind `string` is not indirect; an enum's and a union's cases are at their case index, not a raw tag; every integer is
  8 bytes. A register is numbered as the target's register file numbers it (the general registers, then the vector ones),
  and a type is named as the checker spells it. A local carries the inline site whose body declares it, as maxon's do,
  and its records say where it is held, not its lexical scope. Each 40-byte local record carries a piece-offset column
  (`MxdbgLocalPieceOffset`, `MxdbgWholeLocal` for a whole local), so a local whose box or frame area became per-field slots
  carries one word-level piece record per 64-bit word at its byte offset. A local is a constant where its type is
  a constant type, and a constant or a constant address
  where the register that gives its value is made from constants alone: a constant past the record's figure is in two constant
  words (the flag `constantWords`, 8, this compiler's), and a value that is an address (of a long String literal, of a constant's
  box or array, or a tagged word over one) is a `constantAddress` (this compiler's), whose contents the sidecar holds, where
  maxon writes a folded aggregate for a struct or union of constants that fit 32 bits and has the rest optimized out. The address of a
  lent place that nothing holds is `remade` (this compiler's) from the words that it was made of, where those are held.
- A compiled program frees each value where its owner dies, as the IR says (see "Drops" in COMPILER.md and "Native freeing" in COMPILER.md), with one
  free and no reference counting; Maxon counts references. A panic, a fault and a fatal error write after their line
  `stack trace, build <id>` and the calls of each thread as offsets in the code, and then, where the program's `.mxdbg` sidecar
  is beside it, a block for each thread that names them with their files, lines and columns, where maxon writes `Stack trace:`
  and a name a line (CLI_REFERENCE.md, "Stack traces"). The spec runner holds each trace to the program's build ID and code
  size, holds the names of the first thread to maxon's `Stack trace:` block, their places left out, and compares the rest of
  standard error. A frozen value, a service's record and a
  function value that captures something are the values with a count of owners, always stepped by one locked add, whatever the
  program. Messages run
  as green threads on Go's scheduler, as maxon's do (`runtime/sched.maxon`, `green.maxon`, `monitor.maxon`; see "The
  scheduler"), with `MAXON_MAX_PROCS`. Preemption is asynchronous only, where maxon's prologues test a guard word that
  stops a green thread too (a function's check at its entry is for its stack alone):
  a green thread asked to stop while it runs the runtime's code stops as that call returns, its return into the program changed
  to the entry stub's `rt.returnPreempt` (COMPILER.md, "A stop at a return"). The monitor asks again a thread that did not take
  its ask. The calls that enter the system and that a program may make again and again without parking (a socket's or a pipe's
  read or write that never waits, an accept, a look at whether a process has ended) are bracketed calls. A clock's read is not
  bracketed, and ends in a check of the ask.
  maxon's build-time check of the functions that carry no such guard, `E5004` (one that reaches itself, or a chain of
  them wider than the guard margin below the last guarded frame), does not exist here: the link leaves a function's check
  out only where it proves that what runs without one fits under the limit of the stack, and keeps one in every recursion.
  The interpreter schedules behaviours too, and fails a program that leaks a value. A native program that is not built with `--count-allocations` cannot
  tell that it leaked, and a program that panics or traps does not free what it holds.
- **A green thread's stack against Go's.** The same: one contiguous block, whose smallest size is 2 KiB and 8 KiB on Windows (16 KiB, unlike
  Go, where Windows saves the tile registers of AMX at an exception, which take more than Go's room), with no guard page;
  a check at a function's entry, left out where the calls below it fit in the room under the limit; a copy to
  a stack of twice the size, or more times that, when a function finds too little room, made on the thread's own stack;
  a start on a larger stack, up to 64 KiB, where the green threads before needed one;
  a shrink while less than a quarter is used; a library's code on the thread's own stack. Not the same: there are no
  stack maps. An object whose address leaves its function lies in a second stack beside the first, a chain of blocks that
  never move (COMPILER.md, "The area of a stack"), where Go keeps it in the frame where its escape analysis can, and finds
  each pointer to it by maps as it copies; so a copy changes only the chain of frame records and the runtime's own words.
  The size to start on comes from a count that each processor keeps of the green threads that needed it, where Go takes the average of
  the stacks that a collection scans. A stack shrinks as its green thread parks, where Go shrinks it at a collection, and the most it grows to is 256 MiB,
  with as much for the second stack, where Go's default is 1,000,000,000 bytes. maxon's old compiler grows to 1 GiB.
- Errors (see "Errors of the program" in SUBSET.md): a `try` block's handler names
  one error, not the combined error of several (refused with `E3991`), with one exception, as maxon's: the handler of a
  `try` expression over one awaited send of a message whose reply throws an enum, `try await h.divide(10, by: 0) otherwise (e)`,
  binds the merged error, an enum of the reply's cases and then `SendError`'s `serviceStopped` and `cancelled`, which a
  `match` takes by the cases' names; a reply enum that has a `serviceStopped`, a `cancelled` or a `busy` of its own is not merged, since maxon refuses
  the bare name of two cases (`E3085`), so it fails with two error types (`E3991`). A send through an interface handle merges as
  one through the type's own handle does, and so does a send of a kind with a policy, whose `SendBusyError` adds `busy` after
  `cancelled`; the cases the compiler adds to the await (`busy` of a policy that sheds, `serviceStopped` of a
  service whose stop policy may drop a message) are the send's cases of those names. A try block's handler may be maxon's terminal
  `end 'work' otherwise panic("...")` or `otherwise throws E.x`, each with or without `(e)`, the one statement of its handler,
  which need not match on the error; there is no block handler `otherwise (e) 'label'` on a `try` expression
  inside brackets and no `default throws` in a match. Maxon's `E3168` (a `throws` that nothing throws) is not raised, so a sharper range analysis never breaks a program, but a `try` that covers nothing that can fail is `E3944` (see "Checked arithmetic" in SUBSET.md). A `try` covers every
  operation of its expression, not one call, and a condition that rules a failure out is a proof the compiler checks
  (see "Checked arithmetic" in SUBSET.md). Maxon's `E3161` (a handler of a union error must match it exactly once) is not raised: the
  handler owns the error as a local and a `try` block's handler still has to `match` it (`E3084`). A `throw` moves its
  value as a `return` does, where maxon shares it, so `throw holder.fault` takes the field out of `holder`.
- **An explicit `try … otherwise` covers every throwing call of its expression, of one error type.** As a `try` covers its whole expression
  (see "Errors of the program" in SUBSET.md), `try outer(inner(x)) otherwise 0` inside a `try` block takes the failure of `inner` as well
  as that of `outer`, where maxon's explicit `try` covers only its own call and sends a throwing call in that call's
  arguments to the handler of the enclosing `try` block. When `inner` and `outer` throw different errors, or the expression
  also holds a cast or an operation that fails with another error type, it is refused with `E3991`, which maxon never
  raises, since its `try` covers one call.
  What stands after a `try` is therefore any expression in which something can fail, in a statement and a conditional try
  as in a `let`, and need not be a call; only a statement written without `try` must be one.
- **An assignment drops what a union variable holds by its type.** `var m = Lease.free` then `m = Lease.held(r)`, where
  a case of `Lease` carries a value that cannot be dropped (a linear value), is `E3919`, whichever case `m` holds: the old
  value is judged by the type of the variable, where maxon tracks which case it holds and lets a case with no such payload
  be overwritten.
- **A parameter's convention is part of a function type.** `fn(consumes Promise with T)` does not stand where
  `fn(Promise with T)` is expected, nor the other way: the caller of a function value passes its argument by the
  convention the type states.
- Bit patterns (see "Bit patterns" in SUBSET.md): every `bits(n)` wraps at its width, where maxon's wraps only a `bits(64)` and gives `bits(8)`
  and the other widths the checked arithmetic of their range (a trap where the result leaves it), and `int(5)` is a
  syntax error (`E2010`) where `bits(5)` is `E3148`.
- **Words of bytes** (see "Words of bytes" in SUBSET.md). maxon has no read of a word of a String, and none of a ByteArray but `readOrderedWord`
  of its library, which names its 64-bit pattern `OrderedWord` and reads by an order it is given; this compiler has `readWord64(at)`,
  `readWord32(at)` and `readWord16(at)` on a String and on a ByteArray, defined little-endian on every target, `byteSwapped()` on
  `Word64`, `Word32` and `Word16`, which are built in (`OrderedWord` is the same type as `Word64`), `writeWord64(at, value:)`,
  `writeWord32`, `writeWord16`, `appendWord64(w)`, `appendWord32` and `appendWord16` on a ByteArray (and `appendString(text)`,
  which adds a String's bytes with no array made of them), where maxon writes words by
  `appendOrderedWord` and has no word write over a ByteArray's bytes, and follows a String's
  `byteLength()` as an array's `count()`, so that a `requires` clause may state it and the range analysis proves a read
  of a word of a String from a loop's condition. A `try` that the analysis now makes needless is `E3944` as it is for an
  array, which changed a few lines of `maxon-bin/` and of the library that had written one. A cast to the alias a value
  already has is not refused as unneeded (`E3010`), as for every other alias.
- **`min` and `max` of two integers are an integer** of the operands' alias, or of the exact range of the result (see
  "Floats"), where maxon promotes both to floats and gives a float, so that the integers need no `trunc` and no cast back. A
  float on either side is maxon's float function.
- **A range without negative values implements one that has them** (see "Integers" in SUBSET.md, "Subtypes"): maxon refuses
  `typealias Volume = int(0 to 100) implements Level` of an `int(-1000 to 1000)` with `E3178`, and here only the ranges and the
  primitive decide.
- **An operation takes its type from where its result goes, and has no alias of its own.** maxon types `+`, `-`, `*`, `/`, `mod`
  and unary `-` by their operands' alias, so `v + w` of two `VarId` values that goes into a `BlockId` field is `E3005` at the
  operation. Here the operation is of the type that its place expects, with the result checked there, and the operands need not fit
  it (`x = x + 1` of a `Score` fails above its maximum); where no place expects a type (the initialiser of a `let`, an operand of
  another operator, a comparison) the result is an anonymous range, the exact interval of the operation, which goes into an alias
  that holds all of it and is `E3005` at the place where it does not (see "Integers" in SUBSET.md). A `var` and a constant bound
  to arithmetic keep the nearest alias that their operands share, where maxon's keep the first operand's.
- **`float32(low to high)` is a float of binary32**, four bytes, calculated in single precision, where maxon has the
  double alone. It mixes with a `float` through `as` alone, its range keeps the float32 values between the numbers written,
  it is a primitive of its own for extensions, text and hashing, and `FullRangeFloat32`, `Math.float32BitsOf` and
  `Math.float32FromBits` come with it. `float32` is no reserved word (see "Single precision" in SUBSET.md).
- **An integer beside a float converts to the float.** maxon refuses one in `+ - * /` or a comparison (`E3005`, `cannot compare int
  with float`); here the integer is its double, and an integer constant where a float is expected is its double too. Two different
  float aliases are still `E3005`, and a float never becomes an integer implicitly (`E3009`; see "Floats" in SUBSET.md).
- **`byteAt(index)` of a `String` is public, and `byteAtOrPanic(index)` is `byteAt(index)`.** maxon's corpus leaves both
  unexported, so a call from a program is `E3008` (`function 'String.byteAt' is not exported`); here `byteAt` is an operation of
  every program, with `byteLength()` and `sliceBytes(start, endPos: end)`, and `byteAtOrPanic` is `byteAt` under the name that
  maxon's library calls it by (see "Text" in SUBSET.md).
- **`String.padStart(width, fill:)` and `String.padEnd(width, fill:)`** add grapheme clusters before or after the
  text. Both default to spaces and panic on an empty fill.
- **Text and number basics the library adds** (all public, each with a test in `tests/run/`): `splitOn(chars)` of a String
  (`stdlib/text/characterset`), the pieces between runs of the clusters a `CharacterSet` holds, white space and newlines
  when it is left out, none empty; `repeated(count)` and `countOccurrences(needle)` of a String (`stdlib/text/string`), the
  String written count times and the count of a needle's occurrences that do not overlap; `joined(separator)` of an array
  whose elements are `Stringable` and `findFirst(element)` of one whose elements are `Equatable` (`stdlib/collections/array`),
  the latter throwing `ArraySearchError.notFound` as a String's `findFirst` throws `StringError.notFound`;
  `Directory.temporary()` (`stdlib/system/directory`), the directory of temporary files as Go's `os.TempDir` names it, through
  the library-tier row `__Builtins.directorySystemTemporaryPath()` (`rt.os.temporaryPath`): on Windows what `GetTempPathW` gives (TMP,
  TEMP, USERPROFILE, then the Windows directory), without the separator at its end unless it is a drive's root, throwing
  `TemporaryDirectoryError.unnamed` where the system names none; elsewhere TMPDIR, or `/tmp` where it is unset or empty; the
  interpreter reads the run's own environment the same way (`tests/library/the-system-s-temporary-directory-is-what-its-variables-name.maxon`); and the UTF-8 decoder
  of `stdlib/text/json/utf8.maxon` made public and strict, the one decoder the library and its users read with:
  `utf8SequenceWidth(s, pos:)` is the width of the well-formed sequence (RFC 3629) at a byte position, or 0 where none starts
  there, and `utf8ByteLengthAt` and `utf8DecodeAt` step by it and decode it, a byte that starts no well-formed sequence
  one byte long and U+FFFD, as Go's `utf8.DecodeRune` has it and as `codepoints()` reads it. maxon has none of these
  (its `utf8DecodeAt` decoded an overlong form, a surrogate or a lead before a byte that is no continuation as a sequence).
  What the library already had serves the rest: a lower-case String is `toLower()`, which maps the ASCII letters only, as
  maxon's does; a prefix from a byte position is `sliceBytes(at, endPos: byteLength()).startsWith(prefix)`, a view with no
  copy; and a path's directory and last name are `FilePath`'s `parent()` and `filename()`.
- **`Random` is a value that throws nothing.** maxon's `draw`, `below` and `bytes` are static functions that throw `RandomError`; here they are
  methods of the source `Random.create()` gives, and a system that refuses random bytes ends the program with a panic. They come from the
  interface `RandomSource`, which the old compiler lacks, as it does `SeededRandom` and `RandomStreams`, this compiler's own: a sequence that a
  seed decides, the same on every target, and generators by index (`stdlib/random/`, outside `crypto`).
- **SHA-1 and file metadata the library adds**: `sha1(data)` and `Digest.createSha1()` (`stdlib/crypto/sha2/Sha1.maxon`),
  marked as for working with what names things by it (git's object names, old protocols) and never for security, on the SHA-2
  module's one block machinery (`BlockHash`: one Digest, one padding, one one-shot path; the processor's SHA instructions
  where it has them, software rounds otherwise); and `File.mode`, `File.linkMode`, `File.setTimes` and `Link` (see "The OS" in SUBSET.md), which maxon does not have.
- **`Reading with T`, `CpuTime` and `ProcessUse` are this compiler's, additions beyond the old compiler, which does not say what a child used.**
  `Reading` (`stdlib/core/Reading.maxon`) is a union over a figure the host may not give, `value(figure T)`, `unsupported`,
  `denied` and `ended`, with the cause kept and no cause standing for a 0; it is general (a later
  `FileCreatedTime` could be a `Reading with Timestamp`), and it is named `core.Reading` by the other modules of the library.
  `CpuTime` (`create`, `user`, `system` in `DurationNanos`, `total()`, which saturates at the largest duration) and `ProcessUse`
  (`cpu`, a `Reading with CpuTime`, and `peakResident` and `peakCommit`, each a `Reading with ByteCount`, `ByteCount` being a count
  of bytes) are in `stdlib/system/process` (`ProcessUse.maxon`). The figures are each a `Reading` because a host may give the memory
  and not the times, and the most committed memory (Windows' `PeakPagefileUsage`) is given only on Windows: Linux and macOS keep no
  such figure of a child that has ended, so it is `unsupported` there. `MxCollectedOutput.usage` and `StreamingSubprocess.usage()` give what the reap of the child measured (`wait4`, whose
  `ru_maxrss` is in KiB on Linux and in bytes on macOS; Linux's resident figures are approximate where the kernel counts pages per processor and gathers them lazily (measured: that `ru_maxrss` read 49.9 MiB for a child that held 50.2 MiB in 1 of 600 runs, and the resident memory of `Process.list`, which reads the `rss` of `/proc/<pid>/stat`, read 0 for the listing's own live process in 1 of 300 runs, where the details of a process read the sum that `VmRSS` of `/proc/<pid>/status` gives and never read 0 in 800 runs); `GetProcessTimes` and `PeakWorkingSetSize` on Windows), converted to
  bytes and nanoseconds: for a streaming child it is known once `wait` or `pollExit` has taken its status, and every
  figure is `unsupported` before that, after `release()`, and where the system gave none. The interpreter gives the user time of a child (its
  run less the time it waited) and no other figure.
- **`Process.list()` and `Process.entry(pid)` are this compiler's, additions beyond the old compiler, which cannot list the processes of the host.**
  They give `ProcessEntry` values (id and parent as fields, the parent a `ProcessParent` with cases `parentless` and `child(of Pid)`; the name, as a view that `.clone()` keeps, and `Reading`s of the start, the processor time and the resident memory as functions of the entry) and
  throw the library's `ProcessError`: `list()` throws `failed` where the host cannot list, or not the whole of it for want of a descriptor or memory (or gave what the runtime's row does not), and
  `entry(pid)` throws that, and `notFound` where no listed process has the id; see "The
  OS". The interpreter halts on the row (`hostProcesses`), so a program that lists
  is `// native-only: hostProcesses`. On Linux the resident memory of a listing's entry is the kernel's approximate figure (the `rss` of
  `/proc/<pid>/stat`), which can read low, even 0, for a small process, and it is still `known` when it does (measured: 0 for the
  listing's own live process in 1 of 300 runs); the resident memory in the details of a process is exact, the sum that `VmRSS` of
  `/proc/<pid>/status` gives (never 0 for a live process in 800 runs), so a caller who needs the true figure opens the process
  (`ProcessEntry.open()`, then `details()`).
- **`Process.open(pid)`, `ProcessEntry.open()`, `ProcessHandle` and `ProcessIdentity` are this compiler's, additions beyond the old compiler, which has no handle of another
  process** (`stdlib/system/process/ProcessHandle.maxon`, over `__Builtins.processOpen`, `processDetails` and `processClose`, below).
  `Process.open(pid)` opens the process that has the id and gives a `ProcessHandle`, `entry.open()` opens the process of a listed
  entry and holds it to the start the listing gave (`check` of the row), so that an id that another process has taken since the
  listing is `notFound` (an entry whose host gave no start is opened by its id alone); it is a method of the entry, as `name()` and
  `startTime()` are, which keeps the entry's listing and offset private and needs no second overload of `open`. Both throw
  `ProcessError`: `notFound` (row answer -1), `notPermitted` (-2) and `failed` (-3, or a word that is none of them). A
  `ProcessHandle` is linear (`is noncopyable` with a destructor, as an open file is): it has no copy and no drop, `close()` ends it
  and consumes it, so a handle that is read after its close is `E3102` and one left open is `E3919`, and a function that reads one
  takes it as a borrowed parameter and leaves the closing to the function that opened it, since a `try` that leaves the scope while
  the handle is live is itself `E3919`. `details()` is a fresh read each call and gives a `ProcessDetails` value that is never
  refreshed: `startTime`, `cpu` (`CpuTime`), `resident`, `peakResident`, `virtualSize`, `peakCommit` (each a `Reading with ByteCount`),
  `owner` (a `Reading with ProcessOwner`: `uid(id)` on Linux and macOS, `sid(text)` on Windows, the text of the SID of the user of the
  process token) and `path` (a `Reading with FilePath`), each the figure where the row gave it and otherwise `ended` where the process
  has ended, else `denied` where the host keeps it from this user, else `unsupported` (never 0): the Windows counters have no
  `virtualSize`, macOS gives the peak resident memory of this program's own process alone and no peak commit, and `peakCommit` is Windows's peak pagefile usage and Linux's `VmPeak`, the
  closest the kernel keeps. The start is converted as a listing's is, so on Linux two reads of one process may differ by the few
  milliseconds that the boot time (the clock less the uptime) varies by. `hasEnded()` is the row's ended word: true once the process
  has, whether or not its parent has waited for it, and for an id that another process has taken since the open (every read is
  compared with the identity the open kept: on Windows an open handle keeps the id from being recycled, so that cannot happen there;
  on Linux a pidfd names the process exactly for its signal and its wait but does not keep its id from being taken once the process
  is reaped, and the start time that every read compares, as macOS's reads compare the unique id, makes a taken id read as ended); on
  Windows an ended process whose object the host still holds opens, and reads as ended. Both read the record with one ask
  of 1 KiB and, where the row says it needs more, one more of the size it said; a record larger yet is `failed`. The interpreter runs
  the machine's one process, which is the program's own: `Process.open(Process.id())` opens it, with the start of the calendar's first
  second, and its identity and `close()` run; the open of any other id halts at its row, and so does `details()` (`hostProcesses`), so a program
  that opens another process is `// native-only: hostProcesses`. Ending a process and signalling it are `kill()`,
  `signal(Signal)` and `killTree()` (below).
- **`ProcessHandle.waitExit(deadline)` is this compiler's, an addition beyond the old compiler, which cannot wait for a process that is not its own
  child** (`stdlib/system/process/ProcessHandle.maxon`, over `__Builtins.processWait` and `processExitStatus`, below). It parks the
  calling green thread until the process has ended or the deadline has passed and gives a `ProcessWait`: `ended(status)`, where `status`
  is a `Reading with TerminationStatus` (how the process ended, on Windows, which gives it for any process with
  `GetExitCodeProcess`, and `unsupported` on Linux and macOS for every process, this program's own children included: a child's
  status belongs to the wait that reaps it, and how a spawned child ended is its `StreamingSubprocess.waitExit`'s) or
  `stillRunning` where the deadline passed first. The deadline is the built-in `WaitDeadline` (`none` or
  `within(ms)`), and it ends nothing: where `StreamingSubprocess.wait`'s deadline kills the child, this one only gives up the wait.
  `within(0)` waits 1 ms, since the row's 0 means no deadline. A process that has ended answers `ended` at once, on a handle opened
  after its end too, while nothing has reaped it (on Linux and macOS while its parent has not waited for it, on Windows while a
  process still holds a handle of it): a reaped process is `notFound` at the open, and a child of this program is reaped, on every
  host, by the wait that takes its status. Any number of green
  threads may wait for one process, each on a handle of its own (a handle is linear, so a coroutine opens the process again, through
  `entry.open()` where its start must be checked, since `Process.open(pid)` opens whatever process has the id then; the runtime's
  records are one for each open, and the one truth that a process has ended is shared by those that name the same process), and each
  wait holds one entry of the host's event queue while it waits (a duplicate of the pidfd on Linux, a kqueue on macOS, a wait
  completion packet on Windows). The row's answers map as follows: 0 `ended`, 1 `stillRunning`, 4 `ProcessError.unsupported` (a
  process that still runs on a Linux whose kernel has no `pidfd_open`, a Windows without wait completion packets, or, on any host,
  an event queue that refuses the wait its entry, as a process out of descriptors meets; the library never polls instead), 3
  (the coroutine was cancelled) `ProcessError.failed`, as the library's other parked waits report a
  cancelled transfer (`StreamingSubprocess.wait` answers `ioFailed` with a reason that names the cancel, a socket's read its receive failure), and 2 (the word was
  closed during the wait) and a word that names no open process are a panic naming the broken invariant, since a handle's `close`
  consumes it and no wait can be parked on a handle that is being closed: the answer is unreachable through the library. No thread is
  blocked, so a program that waits only for a process is not quiet and meets no deadlock. The interpreter halts on the rows (`hostProcesses`), so a
  program that waits for a process is `// native-only: hostProcesses`.
  A `StreamingSubprocess` holds its child as an open process (`process.OpenProcess`, the word that a `ProcessHandle` is made of,
  opened as the child starts, while nothing has reaped it, so its id is the child's own, and closed by the wait or the poll that takes
  the child's status, which lets go of the child on every host as Go's `Process.Wait` does, or else by `release()`). Once that wait
  returns the run holds no handle of the child and has left no status of it untaken: on Linux and macOS the child is reaped, so its id
  opens no process; on Windows every handle the run held to it is closed: the run's own, the wait packet tied to its exit, and the open
  process's, whose close marks it ended so that a wait parked on it answers from the mark and asks the system nothing; the process
  goes when the last handle any process holds to it closes, so `Process.open` of its id may still open the ended child, never another
  process, since an id is not reused while a handle to it is open; an `openProcess()` taken before the wait keeps the id. `details()`,
  `hasEnded()` and `waitExit(deadline)` read and wait through it, with `WaitDeadline` as the deadline, and `waitExit` gives how the
  child ended on every host (as `wait` reports it), after the process
  has ended, from the child's own `wait()`, which takes its status. Once that status is taken `details()` and `openProcess()` throw
  `ProcessError.notFound`, `hasEnded()` is true and `waitExit` gives the recorded status; once the child is released all three throw
  `notFound`, and a second `release()` is as safe as it was. A child that cannot be opened ends the spawn (`spawnFailed`) through `release()` after `endTree()`.
  `wait`, `pollExit`, `endTree`, `usage` and `release` are as they were. The child holds the open process as a
  word, as it holds its runtime handle (`handle`, the word of the runtime's table for the child, its pipes and its process), both ended
  by the one `release()`, and not as a linear `ProcessHandle`: a linear field would make the type undroppable, which every function
  that takes a child `mutates` and releases it would refuse (`E3919`), so no caller changes. `ProcessError` gains `unsupported`, which a `match` over it names.
- **`ProcessHandle.notifyExit(message)` is this compiler's, an addition beyond the old compiler, the `Timer.notifyAfter` of a process's end**
  (`stdlib/system/process/ProcessHandle.maxon`, over `__Builtins.processNotify` and `processNotifyCancel`, below). It takes a
  `services.PostedMessage` (`h.post(T.Message.kind(...))`) which the runtime posts to its service once, when the process has ended (at
  once where it had, on every host), with no coroutine of the program waiting, and gives an `ExitWatch`, a linear value (`E3919`
  where it is left) that `cancel()` ends and frees, as a `Timer`'s `cancel()` does: a service's state that holds one implements `Ends`
  and its `finish` cancels it. Any number of watches may be armed on one process, each with its own message and each
  holding one entry of the host's event queue, as a wait does. **`cancel()` answers a
  `bool`, where a `Timer`'s `cancel()` answers nothing: `true` where the message was dropped (never handled), whether the process had
  ended or not (a message that is posted and queued and has not started is taken back, as a `Timer`'s cancel takes back a fire that
  is queued, and one that the close of the process's handle or the end of the service dropped is dropped), `false` where it had
  started (handled, or dropped by the state of its service).** A cancel before the end never posts, whatever the process does after.
  The close of the `ProcessHandle` drops the watches armed on it (the process runs on), and the end of the service takes an arm back
  as it takes a timer's. **A watch costs one parked green thread of the runtime, which a `Timer`'s or a socket's arm does not**
  (and its stack, for as long as the process runs, bounded by the processes a program watches): a posted record has no way to be asked
  again, the host's event queue may hold an event of an earlier owner of the entry that the watch waits on, and so the host must be
  asked before every park and after every wake, which only a green thread does. The thread ends with the watch whichever way it
  ends (`cancel()`, the close of the handle, the end of the service), leaving no green thread or heap. A watch is an event waiter: the
  program is no deadlock while it waits for nothing but a watch of a process that runs, and, as with a `Timer`, an armed
  watch does not keep the program alive once `main` returns (in an executable that counts its allocations the parked thread of a
  watch that was not cancelled is a reported leak). The row's answers map as follows: a watch above 0 `ExitWatch`, -2 (the host has no
  way to be told of the end of a process that runs, or its event queue refused the watch its entry)
  `ProcessError.unsupported`, with the message dropped, and -1 (the word names no open
  process) a panic naming the broken invariant, since a handle that is open cannot give it and the watch is armed while the call holds
  the handle: unreachable through the library. `StreamingSubprocess.notifyExit(message)` does the same over the open process it holds
  for its child, as `waitExit` does, and throws `ProcessError.notFound` (the message dropped) once the child is released, whose
  `release()` drops a watch that is armed. The interpreter halts on the rows (`hostProcesses`), so a program that arms a watch is `// native-only: hostProcesses`.
- **`ProcessHandle.kill()`, `signal(Signal)` and `killTree()` are this compiler's, additions beyond the old compiler, which has no handle of a
  process that is not its child, so that they end or signal any process the user may open, whoever started it: a departure from
  maxon** (`stdlib/system/process/ProcessHandle.maxon` and `Signal.maxon`, over `__Builtins.processSignal` and `processEndTree`,
  above). `Signal` is one enum (`interrupt hangup terminate quit kill stop resume user1 user2 windowChange`), the host's number
  of each being `number()`, a `Reading with SignalNumber` that `#if os()` picks as `Process.setPriority`'s levels are: Linux
  2 1 15 3 9 19 18 10 12 28, macOS 2 1 15 3 9 17 19 30 31 28, and on Windows `value(9)` for `kill` and `unsupported` for the rest;
  `Signal.fromNumber(raw)` is the inverse (`unsupported` for a number none of these has), and names the number that a
  `TerminationStatus.signalled` carries. `kill()` is `signal(Signal.kill)`: `TerminateProcess` with the exit code 1 on
  Windows, SIGKILL on Linux and macOS. `signal` throws `notFound` for a process that has ended (whether or not it has been waited
  for) or whose id another process took, which **is a real answer here and no broken invariant** as `waitExit`'s closed word is:
  an open handle can still name a process that has ended, so the row's -1 is `notFound`, not a panic; `notPermitted` for the
  row's -2 (on Linux and macOS another user's process opens, `launchd` and init among them, and the refusal comes at the signal),
  `failed` for -3 (the host's error is the last
  failure's, which `ProcessError` does not carry) and `unsupported` for
  -4, which a signal that `Signal.number()` calls `unsupported` never reaches the row for (Windows gives the kill alone). The
  signal is a request that `waitExit` confirms. **`killTree()` answers a `TreeEnd`** (the union that `StreamingSubprocess.endTree`
  gives, now declared beside `OsErrorCode` in the process module that both modules can name): `ended` for the row's 0,
  `left(survived)` for -3 (a process was seen to run on), `left(refused(osError))` for -4 (the system refused a signal of the end)
  and `left(unconfirmed(reason))` for -5 (none was seen to run on and nothing says that the tree has ended: the time for the end
  passed before it was done, or the processes could not all be listed), and throws `notPermitted` for -2 (the host refused the end
  of the root, nothing ended, as `kill` and `signal` throw it) and `notFound` for -1 (a handle that no longer names a tree).
  `StreamingSubprocess.endTree` answers `unconfirmed` for more (its kill refused and no wait saw the child end, the child released,
  or a Linux run whose reaper had ended). **Linux and macOS: success means that every process FOUND was
  ended, not that no descendant remains.** On Linux the shape that escapes: root, then a middle process that has exited, then a
  grandchild that was re-parented to init: it is ended only if it is in a process group that the root leads, and otherwise it is
  left running and the answer is still `ended`. Under a root that is the child of a run of a Maxon program that grandchild is
  re-parented to the run's reaper instead, and is of the tree where it is of the root's session. Session leaders (`setsid`, a
  detached start) are exempt there, the reaper of a run made inside the tree excepted. On macOS the tree is
  the root and the live members of the process group it leads, while it holds that group, so every descendant in another group
  is left. On both the group's kill ends every member of the group, a process placed in it that does not descend from the root
  included, and a tree whose root has ended can no longer be found: `notFound`. **Windows**: the orphans of an ended root are still found (an
  open handle keeps the root's id from being recycled, and the creation times link them), and the answer is `ended`; a detached
  descendant, which leads a job of its own, is left, as POSIX leaves it; and what stays unlinked is a process whose parent had ended
  before the end began, other than the root, whose id the end does not hold (a parent links a child by its id only while the end
  holds that id or its list names the parent's own creation time there). The tree of a run's child (`StreamingSubprocess.endTree`, a
  deadline) is the run's outer job instead, which nothing of it leaves. Windows signals only `kill`
  (every other `Signal` is `unsupported`), and every end of a process there has the exit code 1. `StreamingSubprocess.kill()`
  and `signal(Signal)` are the same over the open process the child holds (`notFound` once it is released), and its `endTree`
  stays on `subprocessEndTree`, whose cores are the ones `processEndTree` shares. `TreeEnd` and `OsErrorCode` moved from the
  subprocess module to the process module for this, which program text does not see (the names are bare). The interpreter halts on
  the rows, except for a signal to the machine's own process, so a program that signals or ends the tree of another process is
  `// native-only: hostProcesses`: a signal that an `InterruptWatch` takes is delivered to the watch, and any other has the system's default
  action, which ends the run as a signal ends a process (the exit code 128 plus the number) or is dropped where the system ignores
  it, and halts where the runtime keeps the signal's action for itself (`quit`, reason `signal`); on Windows the kill ends the run with the exit code 1
  and any other number is `unsupported`. `Signal` runs
  (`tests/library/a-signal-has-the-number-its-host-gives-it-and-the-number-names-it-back.maxon`,
  `a-process-handle-kills-and-signals-a-process-through-the-library.maxon`,
  `a-process-handle-ends-the-tree-of-a-process-through-the-library.maxon`).
- **`InterruptWatch` is this compiler's, an addition beyond the old compiler, which handles no SIGINT, SIGTERM or SIGHUP: Go's `os/signal` over the
  interrupts rows** (`stdlib/system/process/InterruptWatch.maxon` and `InterruptAlarm.maxon`, over `__Builtins.interruptWatch`,
  `interruptNext`, `interruptTake`, `interruptRearm` and `interruptCancel`, below). `InterruptWatch.watch(signals)` takes each signal of
  the set from the system, from then until `cancel()`, as a pending signal of the watch instead of its default action, so Ctrl-C no
  longer ends the program and the program reads it. A set is refused, nothing watched, with `InterruptError.notSubscribable(signal)`
  for `kill` or `stop`, which no program may take, and `unsupported(signal)` for a signal the host never gives a program (on Windows
  every signal but `interrupt` and `terminate`), naming the first refused in the set's order; a set of no signals panics, a
  programming error, where Go's `Notify` would
  watch every signal. On Windows `interrupt` is Ctrl-C and Ctrl-Break, and `terminate` is what Go's `Notify` calls SIGTERM: the close
  of the console always, and a logoff or a shutdown where the system delivers one to the program, which it does to a service and not
  to an interactive console program (nor to one whose process loaded user32 or gdi32). A signal that comes again before it is
  taken is still one pending signal (Go's queue coalesces each signal), and
  every watch of a signal gets its own copy. No signal is lost: each is taken, or given by the watch's `cancel()`, or meets the action
  that the last cancel gave back. `next(deadline)` parks until a signal is pending and gives the lowest as a `Reading with
  Signal`: `ended` where the deadline passed first and also where the coroutine was cancelled, a `Reading` having no cause that tells
  the two apart. `take()` takes every pending signal, the lowest number first, without waiting. The watch is linear, as a `Timer` is:
  `cancel()` ends it and gives the signals that came and were never taken, where Go's `Stop` leaves them in the program's channel; and a
  service's state that holds one implements `Ends`, whose `finish` cancels it. `notify(signals, message)`
  watches as `watch` does and arms the watch with a posted message, which the runtime posts once when a signal comes, and
  `rearm(message)` arms it again (posting at once where a signal is pending); a refused `notify` drops its message. The rows' `-1`, a
  host that refused an action, is a panic naming the host's refusal, since the library refuses every signal the host would refuse
  first. Every watch of the program shares one green thread of the runtime, the hub; a watch costs no thread of its own, and the
  handler takes no lock and allocates nothing. The hub is an event waiter, so **a watch hides a deadlock**: a program whose only wait
  is a signal is no deadlock, and one that waits for what never comes while it holds a watch waits until a signal;
  `Scheduler.quiesce()` does not return while a watch lives, whether a signal comes or not, and returns once the watch is
  cancelled. The last cancel of a signal gives it the action its first watch found
  (the default, or the ignore of a `nohup` start), but for a signal whose default ignores it (`resume`, `windowChange`) on Linux and
  macOS, whose handler stays and drops what comes. On Windows the console's control handler stays installed once a watch made it; after
  a close of its console the program has until the system ends it: Windows documents this as its hung-application time-out
  (`SPI_GETHUNGAPPTIMEOUT`, 5000 ms by default, which the system may configure differently). The library neither enforces nor
  measures it. A test holds two outcomes of a close of the console, with a pseudo console (ConPTY) closed under the program
  (`tests/runtime/a-closed-console-ends-an-unwatched-program-and-gives-a-watched-one-its-terminate.maxon`): a program that watched
  nothing ends with `STATUS_CONTROL_C_EXIT` (`0xC000013A`), and one that watched `terminate` and had short work left gets
  `terminate` and exits 0. The third outcome was measured by hand on Windows alone: a program that watched `terminate` and had long
  work left was ended by the system at 5011 ms, the default time-out. **The second-Ctrl-C idiom**: on the first `interrupt` the program cancels its watch, the last of `interrupt`, and
  begins its graceful stop, and a second Ctrl-C ends it at once through the default action, where the program started with SIGINT
  at its default; one that came before the cancel is in what `cancel()` gives (`if not w.cancel().isEmpty() then return 130`). On Linux and macOS a program that started with SIGINT ignored (as a non-interactive shell starts a background job)
  gets the ignore back at the cancel, as in Go, and a second Ctrl-C is dropped.

  **To wait for a signal or other work, the way is the notify form through a service, and the library's is `InterruptAlarm`.**
  `async w.next()` is no promise of an `awaitAny` array: a coroutine that borrows the watch gives a
  tied promise that cannot be stored (`E3212`), and a linear watch is not moved into a coroutine (`E2015`). `InterruptAlarm` is a
  public service of the library that owns a watch armed with its own message (`signalled`, an `export` kind that only the library
  posts) and re-arms it as each signal comes. `start(signals)` watches and starts it in one call, giving its owner; `create(watch)`
  gives the alarm's state over a watch the program made, which `spawn InterruptAlarm.create(watch)` starts, as `start` does; a
  signal that came between the watch and the alarm is posted at once, never lost. Its `public` messages are sent through its handle
  as any service's are: `whenSignalled()` is answered at once with the lowest pending signal, taken, or
  else with the next signal to come, which answers every request then waiting (a signal is a request to stop, which each part of a
  program that waits for it is to see), and `take()` takes the pending signals without waiting. Its end, the owner's `stop()`,
  cancels the watch in its `finish`, so the signal's default is back; a request still waiting is answered with the lowest signal that came
  before the cancel, and fails with `serviceStopped` where none came, and the signals that no request takes go with the alarm. A
  reply of `whenSignalled()` is a `Promise with (Signal, ReplyStopped)`; an `awaitAny` array holds promises of one type (`E3098`), so
  work of another type is joined through a coroutine that awaits the reply and gives the work's type. It costs a service, one posted
  message per signal and one held reply per request, and no green thread while it waits; the coroutine costs one more. A whole
  program:

  ```maxon
  // A program that does its work but stops early at Ctrl-C. `InterruptAlarm` answers `whenSignalled()` when Ctrl-C comes, and
  // `interrupted` turns the answer into the program's exit code, so that main waits for both in one `awaitAny`.
  typealias Outcomes = Array with Promise with ExitCode

  // The exit code of a program that Ctrl-C stopped, as a shell gives it: 128 and the number of SIGINT.
  let InterruptedCode = 130 as ExitCode

  // work is the program's own work, which ends of itself: here, a pause of three tenths of a second.
  function work() returns ExitCode
  	sleep(300)
  	return 0
  end 'work'

  // interrupted is InterruptedCode once a signal of the alarm comes, or 0 where the alarm ends first.
  function interrupted(consumes alarm InterruptAlarm.handle) returns ExitCode
  	let signalled = try alarm.whenSignalled() otherwise return 0
  	_ = try await signalled otherwise return 0
  	return InterruptedCode
  end 'interrupted'

  function main() returns ExitCode
  	let alarm = try InterruptAlarm.start([Signal.interrupt]) otherwise panic("interrupt is watched on every host")
  	var outcomes = Outcomes.create(0)
  	outcomes.push(async work())
  	outcomes.push(async interrupted(alarm.handle))
  	let first = outcomes.awaitAny() as Count
  	let code = await (try outcomes.remove(first) otherwise panic("awaitAny gives an index of the array"))
  	// The end of the alarm cancels its watch, so that a second Ctrl-C ends the program, and fails the request it holds.
  	alarm.stop()
  	let other = try outcomes.remove(0) otherwise panic("one promise is left")
  	if first != 0 'signalFirst'
  		// The work lost: it is cancelled where it waits. A graceful stop would await it instead.
  		other.cancel()
  		return code
  	end 'signalFirst'
  	// interrupted lost: its request failed at the alarm's end, so it gives 0 at once.
  	_ = await other
  	return code
  end 'main'
  ```

  When the work finishes first, the alarm's end fails the request that `interrupted` waits on, which then gives 0 at once; when Ctrl-C
  comes first, the work is cancelled where it waits (or awaited, for a graceful stop). The program is a test
  (`tests/library/an-interrupt-alarm-lets-main-wait-for-a-signal-or-its-work.maxon`, which runs it along both paths, its main named
  `sampleMain` there), and `tools/gate/suites/differences.maxtest` holds this block to it. A simple command-line tool with one piece of work
  may instead keep the watch and call `next` with a deadline in a loop, looking at `promise.isComplete()` between the calls; a program
  whose only wait is the signal calls `next`. The interpreter runs the watches of signals that the program sends itself:
  the hub gives the signals that were sent to every watch of them at a turn of the scheduler (the seed draws the turn), or before
  the scheduler finds nothing to run, so a program that waits for a signal that nothing in it sends is a deadlock, and a program whose
  signal comes from outside it (a console) waits in that deadlock; a signal a child sends its parent opens the parent's process and
  halts at the row (`hostProcesses`). The watch runs (`tests/library/an-interrupt-watch-takes-the-signals-it-watches-through-the-library.maxon`,
  `an-interrupt-watch-refuses-the-signals-it-cannot-watch.maxon`,
  `an-interrupt-watch-posts-a-message-and-is-armed-again-through-the-library.maxon`,
  `a-second-interrupt-ends-a-program-that-cancelled-its-watch.maxon`,
  `an-interrupt-alarm-answers-every-request-when-a-signal-comes.maxon`; on Windows, where those send POSIX signals and are
  unsupported, `a-console-break-reaches-an-interrupt-watch-and-alarm-through-the-library.maxon` sends Ctrl-Break to a grandchild
  that holds the library, in a console of its own).
- **`__Builtins.processOpen`, `processDetails` and `processClose` are this compiler's, additions beyond the old compiler, which has no handle of another
  process (the floor of the library's `ProcessHandle`, above).** `processOpen(pid, start, check)` opens the process of an id
  and gives a word of the handle table (the one of the subprocess rows), or `-1` (no such process, or, where `check` is not 0, none
  of that id that started at the raw start time given, which is how an id that was used again since a listing is refused), `-2` (the
  user may not open it) or `-3` (the open failed). What it holds is the process's identity: on Windows a process handle
  (`PROCESS_QUERY_LIMITED_INFORMATION | SYNCHRONIZE`), which pins the process object, with its creation time; on Linux a pidfd
  where the kernel has `pidfd_open` (Go's `os.Process` does the same; `ENOSYS`, `EPERM`, `EACCES` and `EINVAL` mean none, and the
  start time of `/proc/<pid>/stat`, read before and after the open, is the identity alone); on macOS the unique id of
  `PROC_PIDUNIQIDENTIFIERINFO` (flavor 17 of `proc_pidinfo`, which libproc's private header declares and the public SDK does
  not), read before and after the start time of `PROC_PIDTBSDINFO`, which no other process of the boot has. The system gives the
  unique id to every user for every process (`launchd`, another user's, a setuid child), and refuses `PROC_PIDTBSDINFO` (`EPERM`) for a
  process whose effective user is not this user's: such a process opens by its unique id, with its start from the sysctl
  `kern.proc.pid` (its `p_starttime`, the start that `kern.proc.all` lists, which the system gives to every user for every process,
  one call at the open and none at the listing; about 8 us more per open of such a process on an M3, none for this user's own), so
  its details give the start and say the owner is `denied`, a `check` compares the start with the listing's as for any process, and
  its wait, its watch and its signal act by the unique id (a signal the user may not send is refused at the signal, `-2`, as on
  Linux). So a `StreamingSubprocess` of a setuid program (`/usr/bin/top`) opens its child, which it could not while the open asked for
  `PROC_PIDTBSDINFO`. A start that neither read gives is `-1` where the process's unique id is gone by the second read (it ended
  meanwhile) and `-3` where it is still there. The open gives `-2` only where the system refuses the unique id itself.
  `processDetails(handle, buffer, capacity)` is a fresh read each call: one record in the buffer (the `processDetails` rows of
  `maxon-bin/backend/abi.tsv`) of which figures are known, which the system refused to this user and whether the process has ended, and
  the start, the CPU times, the resident memory, the most resident memory, the virtual size, the most committed memory, the owner
  (a number on Linux and macOS, the SID's text on Windows) and the executable's path; a figure the host does not give is absent,
  never 0, and the ended and denied words say why. Each read compares the process with what the open kept, so an id that another
  process has taken reads as ended. A record that does not fit the capacity is not written, and the bytes it needs are given.
  `processClose` ends the word. Where each figure comes from: Windows `GetProcessTimes`, `K32GetProcessMemoryInfo` (working set, peak
  working set, peak pagefile usage), `QueryFullProcessImageNameW` and the process token's `TokenUser` (found in `kernelbase.dll` by
  name, as `NtQuerySystemInformation` is); Linux `/proc/<pid>/stat`, `/proc/<pid>/status` (`Uid`, `VmPeak`, `VmSize`, `VmHWM`) and the
  `exe` link; macOS `PROC_PIDTBSDINFO`, `PROC_PIDTASKINFO` and `PROC_PIDPATHINFO`. The most committed memory is Windows' peak pagefile
  usage; on Linux it is `VmPeak`, the peak of the address space, which is the closest the kernel keeps (it has no commit accounting
  for a process); the runtime reads no such figure on macOS (`proc_pid_rusage`, which
  keeps peaks, is not called), so it is unsupported there, as
  the most resident memory is. A figure absent for a process of another user is `denied` where the system says it refused it: on
  macOS a process whose `PROC_PIDTBSDINFO` is refused (above) has its owner, its CPU times and its memory `denied`, and its start
  (`kern.proc.pid`) and its path, which `PROC_PIDPATHINFO` gives to every user, read. The
  interpreter reads the machine's own process alone: any other process halts (`hostProcesses`), so a program that reads the details of a process is
  `// native-only: hostProcesses`.
- **`__Builtins.processWait` and `processExitStatus` are this compiler's, additions beyond the old compiler, which cannot wait for a process that is
  not its own child (the floor of the library's `ProcessHandle.waitExit`).** `processWait(handle, ms)` parks the calling green thread on
  the event queue until the open process has ended, with no thread blocked and, but where the host has no more to tell of the end
  (below), no poll or timer (`eventExitNew`; "The event queue"),
  and answers `0` (it has ended, which a process that had already ended answers at once, without parking, and which stays true), `1`
  (`ms` milliseconds, 0 for none, passed first: a deadline gives up the wait and ends nothing), `2` (the word was closed meanwhile),
  `3` (the coroutine was cancelled), `4` (the process still runs and the host has no way to be told of its end: a Linux whose kernel
  has no `pidfd_open`, a Windows without wait completion packets, or a refusal of the event queue; it polls nothing instead) or `-1`
  for a word that names no open process. The answers come in that order: a word that names none is `-1`; a process that has ended is
  `0` on every host, also where the wait could not be parked, since the question of whether it has ended is the details' own and
  stays supported there (Windows: the process handle's signal; Linux without a pidfd: the `/proc/<pid>/stat` of the details, whose
  file is gone, or names another start time, or is in the state of an ended process); only a process that still runs on such a host
  is `4`. On
  Linux it is a kernel before 5.3, which has no `pidfd_open` (`ENOSYS`), or a seccomp filter or a container that refuses it
  (`EPERM`, `EACCES`, `EINVAL`; the open keeps no pidfd then), which the tests of the runtime put on themselves; on Windows, where no test
  runs that path (nothing in the runtime switches it on, and the host that would take it cannot be had here), it is a system whose ntdll does not export
  `NtCreateWaitCompletionPacket`, `NtAssociateWaitCompletionPacket` and `NtCancelWaitCompletionPacket`, which the runtime looks up by
  name. Those are in the ntdll of Windows 8 (6.2) and later, by Geoff Chappell's tables of its exports, so no Windows that is still
  supported lacks them (the floor of a program that runs a child is Windows 10, whose job list a start needs); the one host known to is Wine in its builds that do not implement them (the runtime's `initWaitTimer` already
  meets that case, and a Proton issue reports the missing export), where a wait for a running process answers `4` and an ended one `0`.
  Any number of green threads may wait on one open process, or on several words that open one process, each with its
  own deadline: a wait has an event entry of its own. `processClose` ends the waits that are parked on its word, each of which
  answers `2`, and returns once they have. A wake of the event queue says only that the process may have ended, so the wait asks the host
  before each park, as it does first of all:
  Windows by the process handle's signal (`WaitForSingleObject` of 0), Linux by a `ppoll` of 0 on the pidfd (`POLLIN` once the
  process has ended, a zombie included), macOS by the unique id of the open and the zombie state of `PROC_PIDTBSDINFO`; macOS also
  needs the pid's filter to bind to the process that was opened, which the question after the filter is added decides. On macOS a
  process has ended once it is a zombie or its unique id is gone, and not when its exit begins: `proc_exit` sets
  `PROC_FLAG_INEXIT`, from when on a kqueue refuses a new exit filter (`ESRCH`), then closes the files and with them gives up the
  locks, then posts `NOTE_EXIT`, and leaves the zombie last, so that only the zombie, and the event right before it, say that the
  process holds nothing any more. That order was measured on a Mac. The event and the refusal are a wake to look again: an entry
  whose filter is refused is given with its event kept, and a wait that has looked and found the exit begun and not done, whose one
  event may be used up, parks for a slice (`parkBound`), 1 ms doubling to 100 ms, as Go's `wait4` waits on after the kqueue has told
  it of an exit. So an exit that is stuck, such as one whose terminal holds output that nothing reads, is waited for. A wait
  for a process that a tracer holds parks for slices too, from 10 ms on Linux and 1 ms on macOS, since neither the pidfd nor the kqueue
  tells of an end before the tracer has collected it. On Linux a process has ended for these questions once every thread of it is a zombie or, where this program traces it, stands at its stop on
  the way out that no trace has read, or whose reader has closed its trace since (`traceUnresumed`): a stop that an open trace has read is
  the tracer's to resume, and no end until it has. `Process.endDescendantsForExit` leaves no tracer behind to do so, so from its start on
  no such stop is an end, and it has the tracing thread let each go, read or not, before it answers. The first wait to see an end marks
  the record (and the other open records of the same process, those opened after too) and wakes the waits that are parked on it, and every reader of a marked record, the details and so
  `hasEnded` as the waits, answers ended. A `StreamingSubprocess`'s `pollExit` reads the reaping wait of the
  subprocess rows, which can take a child from the moment it is a zombie; only a child that a tracer holds can have ended for a wait
  and still be `running` for them, until its tracer has collected it. The details of a process whose exit is under way on macOS say so
  by a bit of their own (`processDetailExiting`, from `PROC_PIDT_SHORTBSDINFO`), since it has no figures left to read: `details`
  answers `ended` for each of them while `hasEnded` is false. The wait is an
  event wait, so a program that waits only for a process is not quiet and meets no deadlock. `processExitStatus(handle)` is the exit
  code of an ended process where the host gives it for any process, which is Windows' `GetExitCodeProcess` alone; on Linux and macOS it is
  `-1` for every open process, this program's own children included, since the system gives a child's status to the wait that reaps
  it and no more (a run's child's code is the subprocess rows'); `-1` is also the answer for a process that runs and for a word that
  names no open process. The interpreter halts on the rows.
- **`__Builtins.processNotify`, `processNotifyEnded` and `processNotifyCancel` are this compiler's, additions beyond the old compiler (the floor of the library's
  `ProcessHandle.notifyExit` and its `ExitWatch`'s `cancel`, as `timerNew` and `timerCancel` are a `Timer`'s).** `processNotify(handle,
  record)` arms the open process that the word names with the record of a posted message (`services.PostedMessage`), which the runtime
  queues on its service once, when the process has ended (at once where it had), as a timer's fire or a socket's readiness is queued,
  and gives the word of a watch that `processNotifyCancel(watch)` ends and frees; or `-1` where the word names no open process (or was
  closed as the notify was armed), with the record left to the caller, and `-2` where the host has no way to be told of the end of a
  process that runs (the answer `4` of `processWait`, with its order: a process that has ended is posted at once on every host), with
  the record dropped (queued cancelled, so its thunk drops what it holds). `processNotifyEnded(record)` posts a record at once and
  gives its watch: a `StreamingSubprocess` closes the word of its child once a wait has taken the child's status, and a notify of the
  child after that, which `-1` answers, is posted by it, the child having ended. Any number of notifies may be armed on a process, each with its own exit's entry of the
  host, the one mechanism of `processWait` (`hostWatch`, `hostEnded`, the one truth of `processMarkEnded`): nothing is added to the
  event queue or the scheduler. **A notify has a green thread of the runtime**, parked on that entry through the same
  `waitOnEntry` that a wait uses (`notifyMain`, the helper that `startHelper` makes for a run's reads), where a timer or a socket has
  none, and that is why: a posted record armed in an entry's state word has no way to be asked again, and a wake says only that the process
  may have ended (macOS reports an exit that is not done), which the event queue lets a wait
  settle by asking the host and a record could not. The helper asks the host before every park and after every wake, so a wake never
  posts the end of a process that runs, on any host. The helper
  counts among the live green threads and its parked wait among the event waiters, which an armed timer's count does as well: a
  program that only waits for a notify is not quiet and meets no deadlock (the deadlock is for a main that nothing can ever let return, and
  a process that runs can end), and, as with a timer, the process still exits when `main` returns, an armed notify cutting nothing
  short (in an executable that counts its allocations the parked helper is a live green thread, which is reported as a leak, so a
  program ends its notifies with the cancel). The cost is one parked green thread (and its stack) for each armed notify, bounded by
  the processes a program watches, which a timer or a socket arm does not have. The watch is held by the
  library, the helper and the record (which gives its hold back as it starts), and its state is settled once, under its lock: **posted**
  where the helper saw the end first, **dropped** where a cancel, the close of the word of a process that runs or the end of the
  service came first, and a
  dropped arm's record is queued cancelled by the helper, never handled. A cancel before the end never posts, whatever the process does
  after it (it answers `1`). **The cancel is a timer's as the caller sees it**: it drops a message that has not been handled, one that
  is posted and queued and not yet started included (the record is marked cancelled, and its start drops it, as `timerCancel` drops a
  fire in flight), and answers `1`; only a message that has started (`notifyRecordStarts`, under the watch's lock, which orders it
  against the cancel) answers `0`, handled or dropped by the state of its service, and it is never taken back. `processNotifyCancel`
  awaits the helper, which gives its green thread's record back, so a record is queued before the cancel returns. **`processClose` of the word drops the notifies armed on a process that runs** (the helper's entry is among the waits that
  the close ends, and the close waits for the helper's hold of the record, as it does for a wait's) and the process runs on; the watch
  stays until the library's `cancel`, which answers `1`. A close after the process has ended posts them, as the end would have. The end of the service takes an arm back as it takes a timer's and a socket's
  (`disarmArmed`), the record dropped. The interpreter halts on the rows.
- **`__Builtins.processSignal` and `processEndTree` are this compiler's, additions beyond the old compiler** (`rt.os.processSignalOpen` and
  `rt.os.processEndTree`, `runtime/Process.maxon`; the floor of the library's `ProcessHandle.signal`, `kill` and `killTree`,
  above): maxon has no handle of a process that is not its child and no row that signals or ends one, so these end or signal any
  process the user may open, whoever started it, **a departure from maxon**. `processSignal(handle, number)` gives the host's signal
  number to the process of an open word and to that process alone: `0` for a delivery (a request: the process ends in its own time,
  which `processWait` confirms), `-1` for a word that names no open process, for a process seen to have ended and for one whose id another
  process has taken, `-2` where the host refuses the user the signal (on macOS
  `processOpen` already gives `-2` for another user's process, so a user
  meets the refusal there at the open), `-3` where it failed (its error is the last failure's) and `-4`
  for a number that the host has no signal for (Windows gives the kill, 9, which ends the process with the exit code 1 as
  `TerminateProcess(…, 1)` does, and no other). On Linux and macOS every signal the runtime sends goes through `signalProcess`,
  which takes one process, or `signalGroup`, which takes one group: both refuse 0, any word that is no id, and for a group that
  of process 1, before the system is asked, since `kill` takes such a word for the caller's own group or for every process. Linux
  sends it with `pidfd_send_signal` on the pidfd of the open (`linuxSysPidfdSendSignal`,
  kernel 5.1, an `abi.tsv` const and no import), which names the process exactly, so that no process that took its id is signalled; a
  Linux with no pidfd, or whose system refuses `pidfd_send_signal` (a seccomp filter; one probe of signal 0 to the process's own pidfd,
  made at the first need, says so), signals by id once `/proc/<pid>/stat` gives the start time the open kept, a window of microseconds
  (the reuse of an id needs the kernel's counter to wrap in it), as Go's fallback does. A signal that fails is never sent again by
  id: a refusal of one signal is the answer. **macOS has no pidfd and signals by id**: the call asks whether the
  process has ended (its unique id, which no other process of the boot has, is the one the open kept, and it is no zombie) and then
  `kill`s, so that the window left is the microseconds between the two, in which another process would have to take the id by the
  counter of 99999 ids wrapping: documented and not closed. Windows opens the process again at each signal (`OpenProcess` with the
  access to end it, the open having asked for the least), compares its creation time with the open's, tells a process that has
  already ended, which answers ACCESS_DENIED to it, from a refusal by its handle's signal, and then calls `TerminateProcess` with the
  exit code 1. A child of this process and one that is not are the same row. A
  signal number that the library hands over is the host's own (`Signal.number()`); `0` and a number the host has none for never reach
  the row. `processEndTree(handle)` ends the process and the tree below it as the host knows it, whoever started it, and answers `0`
  once none is left running, `-1` for a word that names no open process, for a root that has ended on Linux and macOS and for a root
  whose id another process has taken, `-2` where the end of the root was refused (nothing was ended), and where the end was not
  complete `-3` where a process of the tree was seen to run on after the end's bound, five seconds after its first kills
  (`killedDeadline`), `-4` where the system refused a signal of the end and `-5` where none was seen to run on and nothing says that
  the tree has ended (the bound passed before the end was done, or the processes could not all be listed), the last failure saying why. **The tree is the host's, and every act on it is
  tied to the identity of the process it is on, never to an id alone.** On Linux it is the process, stopped first, by its own
  identity, so that it forks no more, and what descends from it by parent, walked down from the root through the children of each
  member (`/proc/<pid>/task/<tid>/children`, so that no process outside the tree is read; where a kernel has no such file, one
  listing of every process a round, indexed by parent), round after round and each stopped as found until a round finds
  none, then killed newest first, the root last with the process group it leads
  where it leads one (a kill of every member of the group, a process
  placed in it that does not descend from the root included; the group of process 1 has no signal, so a root that is it is signalled
  alone), and waited for, then walked again after the kills until a round finds
  none, for what a fork that raced a stop made; there is no cap on the rounds, and an end that has not finished by the bound fails; a
  descendant that leads a session of its own (`setsid`, a detached start) is exempt and so is what is below it, but a run's
  reaper, which leads one while its run is of the tree; and a process whose parent had ended before the end began is init's and no
  part of it, but where the root is the child of a run (`isRunChild`, by the id that the reaper writes into its own arguments):
  the run's reaper adopted it, and the end passes through that reaper (`endRooted`) and takes its other children of the root's
  session. A process the listing names is a member only once it is
  opened (the pidfd and start time: `memberOpen`), is the child of a member that is alive (its parent by `/proc/<pid>/stat`, and
  started no earlier than the parent) and that parent has not ended since; it is then stopped, killed and waited for by that
  identity, so that an id taken meanwhile is never signalled. On macOS it is the process, stopped first, by its own identity, and
  the live members of the process group it leads while it holds that group (its id its own, alive or a zombie), by the one rule
  of a tree's membership that a run's end and the end of the descendants use (`adoptRound`, below): each member is opened by its
  unique id (`memberOpen`), stopped, killed newest first, the root last with its group, and waited for by that identity, and the
  end is not over while the group lists a live member other than its holder: a child that a stopped member was forking is in
  neither the listing nor the group's kill while the kernel creates it, and the end looks again, within the bound, until the
  group lists none. A descendant in another group (one that leads a group or a session of its own) is outside the tree there.
  **A root that has ended has no tree on Linux and macOS**: its children are init's, an id that names a process now may be any
  process, and nothing below it is touched, so the answer is `-1` (as a signal to it answers), whether or not the id has been taken
  (before, the end walked the children of whatever process held the id). **This is a host difference**: on Windows the orphans of
  an ended root are still found, through the record's pinned handle and the creation times, and
  answer `0`; on Linux and macOS a tree whose root has ended can no longer be found (`-1`). **What the POSIX end covers when a live
  root's middle process has exited** (root, then a middle process that exited, then its child re-parented to init or launchd): the
  members of a process group that the root leads are ended with its group kill, and a process that is in no such group is not linked
  (its parent is 1) and is left, because the host keeps no record of a process's tree beyond its parents and this end has no
  reaper to hold it (a cgroup is out of scope), but on Linux under the child of a run, as above. The tree of a run's child, as a
  deadline ends it, is not this one: a run on Linux has a reaper, the
  subreaper that every process of the run's tree descends from whatever became of its parents (the run's tree, below). The
  windows that remain are the host's: a kill by id where
  Linux has no pidfd and on macOS (microseconds after the identity was read, the counter of ids having to wrap in them), and the
  group's kill of the root's own id. On Windows it is the sweep (`sweepEnd`; the tree of a run's child is its outer job instead,
  below): every process that descends from the root by the parent id and the creation times is opened, then ended, newest first,
  but one that leads a tree of its own (a detached start, which is in the job `Local\maxon-tree-<pid>` named for its id) and what
  is below it, as Linux and macOS leave a session leader; and an orphan of a root that has ended is found there too (`0`), an open handle keeping
  the id from being recycled (Microsoft's documented condition for trusting an id), and the creation times are compared besides, so
  a reused id is never swept (a record made stale, `-1` from `hostRootStands`); a member links a child by its id only while its
  handle pins that id or the listing in hand holds it at the member's creation time, so the child of a later holder of the id of
  a member whose open was refused is never swept. A refused
  member is skipped after the others are ended, and answers `-3` if it runs on. `__Builtins.debugProcessRetarget(handle, id)` (one of the debug rows, as `debugProcessSignal` is, and halted by the interpreter alike) is the
  door of the test of the end of a tree whose root's id was taken (`tests/library/process-rows-leave-the-tree-of-a-reused-id-alone.maxon`):
  it re-aims a record at another id and keeps the identity its open pinned, which no test can otherwise reach, the counter of ids having
  to wrap; no library function calls it. The interpreter halts on the rows.
  **The end of this process's own descendants (`Process.endDescendants`, the gate at exit) holds the same rule.** On Linux and macOS
  its root is a record of this process's own identity, a listed process is a descendant only once it is opened, and it is stopped,
  killed and waited for by that record (`memberAdopted`). On Linux it is the child of a member the list holds (this process's record
  for its children, which are the orphans the subreaper adopted too), found by `walkRound`, the walk the end of a tree makes. On
  macOS it is a live member of a process group this process holds (one that a child it started and has not reaped leads, a run's
  anchor among them, which holds its group's id as a zombie while a member lives, so a member whose anchor another process ended is
  still found), found by `adoptRound`, the one rule of membership that the end of a run's tree uses
  too, over a listing of every process, and nothing else is: a process that leaves its group (a detach) is found while this process
  is its parent, and not once its parent has ended, and the child of another Maxon program's run, in the group of that run's
  anchor, is never found: the anchor ends it when that program ends (`roleAwaited` below). An
  anchor is ended with its group and never answered. **An end at the program's exit names none of the trees of the program's own
  attached runs**, which end with the program whoever ends them: on Linux what is below a live reaper of its own, on macOS the
  members of the group of an anchor of its own (`foundOfOwnRun`), on Windows a member of the outer job of a run of its own, live, or
  finished or released with its tree still running (`ownRunMember`), or of the job of a foreign library's worker (`ownWorkerMember`).
  **The worker of a foreign library that the program has open is a process of the program's own, and an end neither names, ends nor
  waits for it**, by a list that the tracking keeps (`workerListed`); what C started in the worker is found through it, ended and
  named. Go has no counterpart, since it calls C in the program's own process. An end waits, after its kills, for the anchor of each of its members'
  runs to exit (`roleAwaited`: a macOS run's anchor whose parent is a member, which is never reported), at most
  until its deadline, so that the trees of the runs a member made have ended when the end returns, as on Linux it waits for a run's
  reaper whose program has ended (`adoptChild`). One that still runs at the deadline is killed with the tree it was to end
  (`awaitedEnded`), and the end is not complete. It waits in the same way for a member whose exit is under way when it meets it
  (`roleExiting`), which it does not report. On every host the end waits for a member only once it finds no other that has no kill
  yet (`endWalked`, `endRounds` on Windows), so that one that the system keeps from ending keeps no other alive but the tree of a run
  of its own whose reaper (on macOS its anchor) the end awaits: that one ends its tree only once its program has ended, so behind a
  program that is held in its exit the tree lives until the deadline, when `awaitedEnded` kills it. Only a member
  that had its kill and was not seen to end is a
  survivor. A live descendant that the host refuses to open is not left unreported: the listing is incomplete
  and the gate's fatal says so: that is a process whose identity cannot be read, never a setuid child (`/usr/bin/top`, `sudo`), whose
  proc_bsdinfo macOS refuses to the user but whose unique id and parent's (flavor 17) read, so it is opened by those (`hostMemberOpen`)
  and ended; on Linux `pidfd_open` and `/proc/<pid>/stat` are open to the user whatever the process is, so no child is out of reach.
  A run child whose shell exits at once, leaving a process behind in its group (`sleep 151 & echo $!`), is reached
  on macOS through the run's group, which the run's anchor holds, a zombie too. The orphans a
  Linux subreaper waits for (`reapAdoptedOrphans`) are waited for by id, which is
  safe: an ended child that only that wait takes holds its id until it is taken. The windows that remain are those of the tree end:
  a signal by id where Linux has no pidfd and on macOS (microseconds after the identity was read). Windows already acts by handle:
  each process of the job is opened before any question, is asked whether it is in the job and has not exited, and is ended by that
  handle, so an id that another process took is a process outside the job and is left. `__Builtins.debugDescendantAdopt(id)`
  (a debug row like the retarget, halted by the interpreter) is the door of the test of it
  (`tests/library/the-end-of-the-descendants-takes-no-process-that-took-a-listed-id.maxon`): it runs that adoption for an id as a listing
  that named it a child of this process would, and answers `1` where the end takes the process and `0` where it does not.
- **`__Builtins.interruptWatch`, `interruptNext`, `interruptTake`, `interruptRearm`, `interruptCancel` and `processConsoleBreak` are
  this compiler's, additions beyond the old compiler, which handles no SIGINT, SIGTERM or SIGHUP and has no console control handler: Go's
  `os/signal`, the runtime's rows under the library's `InterruptWatch` (above).** `interruptWatch(mask, record)` watches
  the signals of a set (bit n for the host's signal n, 1 to 31; on Windows Go's numbers, 2 for Ctrl-C and Ctrl-Break and 15 for what
  Go's `Notify` calls SIGTERM: the close of the console always, and a logoff or a shutdown where the system delivers one to the
  program, which it does to a service and not to an interactive console program, nor to one whose process loaded user32 or gdi32)
  and arms the watch with the record of a posted message, or 0 for none, and gives the
  word of the watch, or `-1` where the host refused an action, nothing armed and the record dropped; a signal of the runtime's own
  (SIGPIPE, SIGCHLD, SIGURG, SIGPROF, and each signal that Go's `sigtable` gives no notify: SIGILL, SIGTRAP, SIGBUS, SIGFPE, SIGKILL,
  SIGSEGV, SIGSTKFLT, SIGSTOP, SIGSYS and SIGEMT, by the `signal` rows of the ABI table; or any but 2 and 15 on Windows) panics. A signal that comes
  while watched is one pending signal of each watch of it, however often it comes (Go's queue, which coalesces each signal); a
  second watch of a signal gets its own copy. `interruptNext(watch, ms)` parks until a signal of the watch is pending, takes the
  lowest and gives its number, or `0` where the milliseconds (0 for none) passed first, `-1` where the coroutine was cancelled;
  `interruptTake(watch)` takes every pending signal and gives their set, those that the hub has not given yet and, on Linux, those that
  still wait for one of the process's threads among them; `interruptRearm(watch, record)` arms the watch with a fresh
  record, posted at once where a signal is pending (a record it was armed with, or posted and not started, is dropped);
  `__Builtins.interruptIgnored(signal)` says
  whether the action of the host's signal is to ignore it, Go's `signal.Ignored` (false on Windows, which has no such action, and
  under the interpreter), `__Builtins.interruptShared(signal)` says whether the signal of a terminal's key that has come to this
  process came to the child of its last run too, asked once for each that came (on Linux where the child was there by then, but for a
  hangup of the terminal whose session the process leads, which comes to the leader alone; on macOS, where a run's child is in a group
  of its own, where the anchor that relays a signal to this process noted it first: `runtime/macos_terminal.maxon`; always on Windows), and
  `__Builtins.dieOfSignal(signal)` ends the process by the signal, Go's `dieFromSignal`, whatever
  watches or ignores it (Windows panics). The three are the compiler's alone, by which `execute` and `run` leave their signals to
  their program (CLI_REFERENCE.md, "A program that a command runs"): no library call gives any of them to a program. Go's `go run`
  waits for its program too, but exits 1 after an interrupt and passes no other signal on. `interruptCancel(watch)` ends the watch and gives the set of its signals that came and were never taken: it is off the hub's list before it returns, so nothing is given to
  it or posted after (Go's `Stop`), and a message armed, or posted and not started, is dropped. A signal whose handler still runs as its
  last watch is cancelled is not lost either, where Go's `Stop` waits for such a handler (`signalWaitUntilIdle`): the handler stores the
  signal, finds that no watch has it, takes it back and sends it to the process again, to the action that is back (on Windows it answers
  the event as one that no watch has). **Nothing is installed until the
  first watch of a signal**: a program that watches nothing keeps the system's default and dies by the signal, as it did; the first
  watch makes `rt.interruptHandler` (a stub of the back end, `maxon-bin/backend/interrupt.maxon`) the signal's action with the preemption
  signal's flags and keeps the action it found, which the last cancel gives back, and lets the signal through to its thread (and to
  every thread that starts while it is watched), as Go's `Notify` unblocks a blocked signal. The one exception is a signal found with
  its default action where that default ignores it (SIGWINCH, SIGCONT, and on macOS SIGIO and SIGINFO): its handler stays after the
  last cancel and drops what comes, since giving such a signal its default back while it comes can kill a process of many threads on
  macOS, and Go keeps its handler for such signals; an exec gives a caught signal its default, so a child sees no difference for
  these (the signals that a child may keep ignored are below). A signal whose default ends the process gets its action back, so a program that
  cancels its watch is ended by the next Ctrl-C again. The
  handler runs on whatever thread the system chose, one that is not the runtime's among them, so it reaches the hub through
  `rt.mainContext`, whose word of the handler's address the entry writes (`contextInterruptHandlerOffset`, the main context's word of
  `contextStartCodeOffset`, which only a thread the runtime starts reads, so that the runtime needs no word past the context a seed
  emits), and through its scheduler's record, whose word of the hub the first watch writes (`schedInterruptsOffset`): it stores 1 in the hub's word of the signal and wakes the hub once (a write to the eventfd of its user
  entry on Linux; a byte to a pipe on macOS, with `errno` kept around the write; on Windows a packet posted to the port, keyed by the
  hub's entry, and for a close, a logoff or a shutdown a park for good after it, as Go's handler does, so the program has until the
  system ends it). The hub, its entry and its wake are made once and kept for the life of the process (no box the leak check counts),
  as Go keeps its signal queue, so that a handler that runs late never writes to an fd or a key that is another's; its green thread
  runs from the first watch to the last cancel, parked as an event waiter, so a program whose only wait is a signal is no deadlock,
  one that watches nothing more is held to the deadlock again, and, as with a timer, a watch keeps nothing alive past
  `main`'s return. On Windows the console's control handler is installed by the first watch and kept, and it answers only the events
  whose number a watch has, leaving the others to the system's default; a child started in a process group of its own has Ctrl-C
  disabled by the system, and a watch does not enable it again (the system's rule: `CREATE_NEW_PROCESS_GROUP` disables Ctrl-C for
  the group; a watch only adds a handler and leaves that setting alone, as Go does), so only Ctrl-Break reaches it. A POSIX child of a
  run starts with the default action of every signal but SIGHUP, SIGINT, SIGTERM, SIGTSTP, SIGTTIN and SIGTTOU (the Linux child gives
  the others their default before its `execve`, so the handler never runs in the child on the parent's memory; macOS's spawn has
  `POSIX_SPAWN_SETSIGDEF`). These six keep an ignore that the parent has while nothing watches them, and a watched one, which is
  caught, reaches the child as its default, even where the program was started with it ignored. **It differs from Go** in SIGTERM
  alone, whose ignore Go's runtime replaces with its handler as it starts, so that a child of a Go program has the default: a
  Maxon program started with SIGTERM ignored goes on ignoring it (below), and so does what it starts. SIGQUIT is given its default,
  as in Go, since the runtime of every Maxon program and of every Go program takes it. `processConsoleBreak(handle)` sends Ctrl-Break to the process group
  whose id is the open process's id, where the process was started in a group of its own (`CREATE_NEW_PROCESS_GROUP`) on this
  console, and to every process in it that shares this console (`GenerateConsoleCtrlEvent`); the system gives `0` where it took the
  event and `1` where it did not (for example a process that leads no group or has no console of this program's), and the runtime
  checks neither condition. Linux and macOS never call it. **SIGQUIT dumps the runtime's state**, as Go's runtime does on Linux
  and macOS: `makeScheduler` starts the monitor and then makes the emitted `rt.dumpHandler` SIGQUIT's action (with the preemption
  signal's flags, the signal let through to the main thread; the actions of the preemption signal and of a watched signal hold SIGQUIT off
  until their handlers end), which reaches the scheduler through `rt.mainContext` and calls the
  runtime's `dumpSignalled` (its address in `schedDumpCodeOffset`, which `initDump` stores first) with the signal's context and
  the scheduler, as Go's `sighandler` writes the dump itself: the first SIGQUIT claims the scheduler's word of the dump
  (`schedDumpOffset`, Go's `freezing`), which then names its writer (a bit beside the writing thread's context); one on another
  thread waits for the end, and one that finds the fatal door's claim in the word, or that comes to the dump's own writer,
  returns, so that the ending goes on; a failure of the dump's own writer writes its line and exits with 2; it freezes the world
  as Go's `freezetheworld` does (every thread that reaches the scheduler, the end of a blocking call or the monitor's round stops
  there for good, and each running green
  thread is asked to stop by the preemption signal, five rounds a millisecond apart while one runs, then once more, one in the
  runtime's code stopping as that call returns), writes the dump to standard
  error (`runtime/dump.maxon`, the format in the CLI reference's exit codes and stack traces) and ends the process with 2, Go's `exit(2)`. On a
  thread that the runtime did not make the handler first maps a stack for the dump, since that thread's signal stack may be too small for it,
  and a program that gets none ends with `fatal error: SIGQUIT: cannot map dump stack` and 2. The handler
  takes no lock, allocates nothing and calls only what a signal's handler may (a write, the clock, `nanosleep`, a signal to a
  thread, the exit), so the dump comes whatever the processors and the monitor are doing. The dump is the scheduler's words, read
  without the lock: its counts, main's green thread (which `runMainGreen` writes in `schedMainGreenOffset`), every made processor,
  every thread on the list of all threads, every event entry in use, found on the list of the pages of entries that
  `entryBlockMake` keeps in the scheduler's record, with the gate and tail of the service an armed record posts to and, for an
  entry that waits for a process to end, what a look that waits for nothing finds of the process (`dumpWatched`: on Windows the
  handle its wait packet is tied to and the exit time `GetProcessTimes` gives; on Linux a zero-timeout `ppoll` of its pidfd or its
  reaper's relay; on macOS `proc_pidinfo` of the process's pid, its state and its unique id; the entry of a wait for a
  Linux run's tree is of a kind of its own, and says whether the relay holds a word of the reaper), and the calls of
  every green thread that has not finished, each that waits with how long since it parked (`greenParkedAtOffset`, Go's
  `g.waitsince`, which Go's traceback prints as minutes; here nanoseconds, from the scheduler's clock that the monitor writes each
  round and a park copies, as Go's mark copies `work.tstart`), as Go's `tracebackothers`, walked along the frame pointers from its switch record, or
  from the signal's context for the one the signal stopped. **It differs from Go** in that it writes each call as an offset in
  the code, with no name, and a green thread that did not stop is written as running on another thread, with why and no stack, where
  Go's crash signals each thread for its own. The entry
  writes the handler's address in a word of the main thread's context that is the link of the idle threads once the scheduler runs
  (`contextDumpHandlerOffset`), which `makeScheduler` takes and clears. A watch of SIGQUIT keeps the action it found, the dump,
  and its last cancel gives it back; a program that never runs the scheduler has the fault handler as SIGQUIT's action from the
  start, as Go's `initsig` makes
  `sighandler` the action of a signal that throws, and writes `fatal error: quit at rip=0x… diag_base=0x…`, a stack trace and exits
  with 2. **It differs from Go** in that a signal that Go's `sigtable` gives notify and no throw or panic, and other than SIGHUP
  and SIGINT, that the program was started with ignored stays ignored while nothing watches it, where Go's runtime would install
  its handler and die by it (Go keeps an ignored SIGHUP or SIGINT alone); a signal that throws or panics, SIGQUIT among them,
  has the fault handler as its action whatever the program inherited. **On Windows the dump is asked by a named event**, where Go
  has none: `makeScheduler` makes the manual-reset event `Local\maxon-dump-<pid>` (`makeDumpEvent`, before it starts the monitor;
  an event of that name that is there already, an earlier process's of the same id, is reset), the monitor's every sleep waits on it
  beside its timer or its note (`WaitForMultipleObjects`, the event first), and a wait that ends on it claims the dump for the
  monitor in `schedDumpOffset` (an ask that finds the fatal door's claim there is let go of), after which the monitor freezes the
  world, writes the dump and exits with 2 by the same routine as the handler. Ctrl-C and Ctrl-Break stay the interrupt they were,
  and `CTRL_BREAK_EVENT` asks for no dump. `childAsked` is the runtime's one way of asking a run's child: SIGQUIT to the process alone
  (never its group), by its pidfd on Linux and by its id on macOS (`askDump(pid)`), and `OpenEventW`, `SetEvent` and `CloseHandle` on
  Windows (`askDump(pid)` there), where a process with no such event runs no Maxon scheduler and is not asked. On Windows the time-out that the system gives a handler holds only for the
  close of the console. The interpreter halts on the rows.
- **`__Builtins.subprocessDumpGrace(handle, ms)` gives a child a dump grace**, an addition beyond maxon: the deadline of a wait for
  it (`subprocessWaitCollect`, `subprocessWaitExit`) and `subprocessEndTree` first ask it for its dump (`askedForDump`, the one place
  both come through: a child that has exited is not asked, nor another process that has its id by then, since a Linux run signals through
  the child's pidfd and the other systems' under the lock that the reap of the child takes) and wait up to `ms` for it to
  exit, parked on the child's exit, and only then end its tree; the run stays one that the deadline ended. The streams of
  the run read until the deadline and the grace (`streamDeadline`), so the dump the child writes is collected. 0 is no grace, and a
  word that names no live child is skipped. The interpreter keeps the grace, and ends the run at the collect of a child it cuts under one.
- **`__Builtins.subprocessLauncherRoute(handle, program, argv, argc)` gives a child a launcher route**, an addition beyond maxon: the
  file `program` to execute and the `argc` NUL-ended tokens of the `argv` blob, its words, for a child whose own process is only the transport to where its
  program runs (`wsl.exe`). The dump that a deadline or `subprocessEndTree` asks for (`askedForDump`) and the end of the child's tree
  (`routeEnded`) first run the route as a run of its own with the verb `dump` or `end` as one more argument, which reaches the program
  and its tree where the child's id and job reach nothing of them. The `dump` run is bounded by the dump grace, which starts once it has
  exited; the `end` run is bounded by twice the tree's end bound; a route whose program exits other than 0 is a dump not asked, and an
  end that was not complete: `TreeLeft.refused` for the exit code 6, and `unconfirmed` for any other, for a route that could not start
  and for one ended at its bound. A word that names no live child is skipped, and the interpreter halts on the row of a child that has not been collected.
- **`__Builtins.subprocessDirectRoute(handle)` takes a child's launcher route away**, an addition beyond maxon: no later dump or end of
  the tree runs the route, and the end at the child's exit is the one the run's start asked for, in place of the wait for a
  transport's tree. A word that names no live child is skipped.
- **`__Builtins.subprocessResultUsage` and `subprocessChildUsage` give the most memory a child had committed** (figure 4, bit 2 of
  figure 0) where the system keeps it of a process that has ended: Windows' peak pagefile usage. Linux and macOS do not (a reaped
  Linux child has no address space to read `VmPeak` from, `wait4` gives no such figure, and macOS's footprint peak is read from a live
  process), so the figure is absent there.
- Raw values (see "Raw values" in SUBSET.md): integer, float, string and character raw values of an enum, and an integer, float, string or character tag on a
  union case, each a literal or a constant that holds one.
  An enum whose cases write raw values interpolates its raw value, as maxon's does, and one that writes none its name.
  A record or function raw value is a constant, as maxon's is, where a call of a literal factory is the literal filled by its
  arguments (maxon reads `Meta.create(1)` so too, never running `create`); here the factory is declared and its body must be
  one `return` of a record literal over its parameters and constants, which a constant of the module may call too, and a call
  of a function that is no such factory is `E2045` or `E3220`, where a raw value's `create` of an array is too (a module-level
  or `static let` may call it, as maxon's may: see "Constants in the data section" in COMPILER.md).
  Maxon refuses a raw value its constant evaluator cannot hold with `E2015` (a `String` or an array in the record, a field
  left out or given twice, a factory with more arguments than fields), `E3095` for a bare function name that two modules
  declare, and `E3155` for a reserved one; here the ordinary rules say what is wrong (`E3005`, `E3086`, `E3006`, `E3036`,
  `E2004`) and a `String` field is fine. A constant, and so a raw value, is built where it is read rather than held once in
  the executable's data, which no program can tell apart since building it runs no code. `.rawValue` of such an enum or union
  is the whole record, which the reader owns, where maxon refuses it without a field
  after it (`E2015`); and the record that the enum or union exports is not held to be at least as visible as it (`E3167`).
- **A result may be less visible than its function**, as a function of Go may return a type that is not exported: `export
  function make() returns Secret` is fine where `Secret` has no modifier, and the caller outside `Secret`'s module holds
  the value without naming the type (see "Modules" in COMPILER.md). Maxon refuses it (`E3167`), as it does a parameter, a field, a payload,
  a `throws` clause, a `where` or `implements` clause and a typealias's target, which this compiler still refuses.
- An empty format specifier (`{x:}`) is no specifier, so a `FormattedStringable` is not given it.
- A `get`, a `set` or a `remove` of an array at an index that the range analysis proves inside the count, and a `first`, a
  `last` or a `pop` of an array it proves is not empty, needs no `try` and runs with no check, where maxon's throws and needs one; a `try` around such an access alone is `E3944`, as is any `try` that covers nothing that can fail, whose
  `fix` (and so the conversion of maxon's code, `gate specs --record` and `gate stdlib`) removes the `try` with its handler: maxon's
  `E3055` (a `try` on a call that does not throw) and `E3083` (a `try` block with nothing that throws) are two cases of it, and an
  operation the range analysis proves cannot fail, which maxon traps and so never covers, is another. `E3057` for an access that is not
  proven says what the access needs and how to give it, not maxon's text (see "Proven accesses" in COMPILER.md).
- A `return` converts an integer to the function's declared integer type with no cast where the range analysis proves that
  it fits, and the value that may not fit is `E3057` (see "Integers" in SUBSET.md). Maxon converts every `return` implicitly and checks
  it at run time, trapping where the value does not fit, so a function that returns an `ExitCode` can return any
  integer there; here the conversion costs nothing and is never a trap, and a value that is not proved needs `try ... as T`.
- A `b"..."` literal is a fresh `ByteArray` each time it is evaluated, copied from its bytes in the executable's data, and the
  program may write it: there is no `immutable` image data, so `E3207`, `E3196` and `E3209` do not exist, and a module-level
  `let` of one is built again at each use, as a literal array is. `\{` and `\}` in one are the unknown escape of a string (`E2001`), and a raw newline in one ends it unterminated, as in a string, where maxon keeps the newline as a byte: write `\n`.
- Function values (see "Function values" in SUBSET.md): a closure that captures a borrow (a parameter, `self`, a match binding)
  holds the borrow, so it may not escape (`E3925`), where Maxon's closure retains a counted reference to the borrowed
  record and may escape with it; a closure that escapes here owns everything it captures. So a borrowed parameter of a
  function type may not be stored, returned or cloned (declare it `consumes`), and a closure writes what it captured
  only when its function type `mutates captures`: what it owns, which it changes in place and keeps between calls, and a
  mutable variable it borrows (a `var`, a `mutates` parameter, `mutates self`), whose address it holds, where Maxon copies
  a scalar and writes through any captured record. Maxon infers whether a closure mutates its captures and refuses one
  that does at a plain function type (`E3210`); here a closure mutates its captures when it is written where a `mutates
  captures` type is expected, and a write in any other is `E3210`. Maxon's closures are shared whatever their type; here
  a value of a `mutates captures` type moves, is never copied (`E3918`), and is called only through a place the caller
  may change (`E2013`), so a borrowing parameter of such a type is declared `mutates`.
- An inferred closure result widens bare numbers to the unnamed type of their family, including inside tuples,
  arrays and maps (see "Function values" in SUBSET.md). To keep a numeric alias, give the closure a result type
  or write it where a function type is expected. A `return` inside the closure's expression is held to that result (`E3005`,
  or `E3057` for a number that may not fit), where maxon takes a value of any type there.
- Floats (see "Floats" in SUBSET.md) have no interval analysis: an operation over a float that is not a constant gives `FullRangeFloat`,
  where maxon carries the interval of its operands, so a value maxon proves fits a narrower float alias needs `try ... as`
  here. A float `as` and a `return` to a narrower float alias that may not fit fail with `ArithmeticError.overflow` (a NaN
  too), as an integer's do, where maxon traps. Float division by 0 is IEEE's (an infinity or NaN), where maxon's throws
  `divisionByZero` and refuses a constant zero divisor (`E3103`). The float functions take a float or an integer constant,
  not a value of an integer alias, which is cast first; `trunc`, `min` and `max` take integers as well.
  A float's text is the fewest significant digits that read back as it, where maxon's gives some powers of two, 2^-24
  among them, one digit more.
  `fromString(text)` is the old compiler's, written in the library (this compiler's own files, since the old compiler's are the compiler-owned
  `Builtins.maxon`'s `__int_fromString`, `__float_fromString` and `__bool_fromString`), with the text they accept and
  `ParseError` (`invalidFormat`, and `outOfRange`, see the last item of this section): `int.fromString` is one optional `-` and
  ASCII digits (`stdlib/text/parsable/IntText.maxon`), with no `+`, no `_`, no prefix and no space; `float.fromString` is a float
  literal's text or a whole number, with an optional `-` (`stdlib/text/parsable/FloatText.maxon`): a digit first on each side of the point,
  `_` after a digit of either side, and an exponent with an optional sign and no `_`, so `0.5` and not `.5`, `5.` or `1.0e`, which maxon's
  reader takes. The digits are one big integer that a power of ten scales or divides, so the value is an exact ratio
  rounded once to the nearest double, ties to even, as the compiler reads a literal (`maxon-bin/ast/floats.maxon`), where maxon
  keeps 768 significant digits and a sticky bit, which rounds the same; `bool.fromString` is `true` or `false`
  (`stdlib/text/parsable/BoolText.maxon`); and `Character.fromString`, which maxon has not, is a text of exactly one grapheme cluster
  (`stdlib/text/parsable/CharacterText.maxon`). Text that is not one of these, or has anything after it, is `ParseError.invalidFormat`.
  The integer's and the float's are static functions of `extension int` and `extension float`, generic over `Self` (see
  "Extensions"), so each is read through a typealias as a value of it: `Port.fromString("80")` is a `Port`, and a number
  that is well-formed and outside the range of the alias, or of an integer past `u64.max`, or of a float past `f64.max`,
  is `ParseError.outOfRange`. Each is built on a reader of a prefix of the text from a byte position that returns the
  value and where it stopped (`intTextRead`, `floatTextRead`, not public, in the `parsable` module), which the whole
  text must reach the end of, and which reads the bytes of the String where they are, so a decimal and a `bool` allocate
  nothing. `bool` and `Character` implement the library's `Parsable` (`stdlib/text/parsable/Parsable.maxon`), whose `fromString` throws
  `ParseError`, where maxon's throws `Error`: a `throws` of an interface is `E3113` here, so a type of the program
  implements `Parsable` by throwing `ParseError`; an integer and a float do not implement it, since an interface's
  `returns Self` is matched against the one type the conformance names and theirs is generic over `Self`; and a
  static requirement cannot be called through a type parameter (`E3116`), so `Parsable` only bounds a parameter.
  `float.bitsFromText(text)` and `float.textFromBits(bits)` are maxon's library statics, which its library spells
  `__float_bitsFromText` and `__float_textFromBits`, also in `FloatText.maxon`: the first reads the text as `fromString`
  does and returns the 64 bits of the double as a `FullRangeInt` whose sign is the double's, throwing
  `ParseError.invalidFormat` for text not of that form and `ParseError.outOfRange` past `f64.max`; the second writes the shortest text that reads
  back as the double, in the notation of maxon's diagnostics, taken from the digits a float's interpolation writes: no
  point a whole number does not need (`100`), a negative zero's sign (`-0`), an exponent when the first digit would stand
  more than seventeen places before the point or more than four after it (`1E+17`, `1E-05`), and an infinity
  or a NaN as its bits in hexadecimal (`0x7ff0000000000000`).
  A float alias bounded by `f32.min to f32.max` is a double like any other: single precision is `float32` (below).
  `trunc` throws overflow for NaN, infinity or a whole part outside
  `FullRangeInt`. A constant that overflows is a compile error.
- A type takes no capability word in a nested position: the converter leaves out maxon's `immutable` (or `isolated`)
  before a type argument (`Array with immutable Key`), a tuple's element (`(immutable Key, Value)`), a field's or a
  variable's type, the target of a cast or a typealias and a function type's parts, since an element here has the one
  owner its container gives it, so nothing else changes a key that a map holds. A receiver's `immutable self` is not a
  type, and the converter still marks it unsupported; a region bound of a `where` is no type either, and converts as
  the next item says. A function's own parameter
  and result are not nested, and the item on services below maps their words. Written by hand, `mutable`, `immutable` or `isolated`
  before a type is `E2010` at the word (they are names where no type follows), and `let` is no name of a union case's payload: it
  is refused where it stands, while a function's parameter may be named by it, as by any keyword.
- A region bound is spelled as an interface bound is, `where T implements sendable` or `where T implements isolated`
  (#447), and the converter writes maxon's `where T is sendable` so. The word is the bound whatever the program declares:
  an interface named `sendable` or `isolated` bounds nothing there, and its requirements are not callable on `T`
  (`E2015`). Only a generic type's own `where` may write one; a function's, a method's or an extension's `where` that
  does is `E3215` at the word. Every `Base with Args` the program writes is judged once against its base's region
  bounds, by the one predicate that judges its interface bounds: `sendable` takes a value (a scalar, `String`,
  `Character`, `cstring`, an enum, a record packed in a word), a service handle, or `frozen with` data whose graph can be
  shared and is not `noncopyable`; `isolated` takes a value, a service handle or a `noncopyable` type; a type parameter
  meets either only where its own type's `where` declares the word. An argument that does not is `E3215` where the
  instance is written: at a typealias's name, at the base name of an instance written inside another's arguments, at a
  literal's head, or at a bare generic name the enclosing type binds, and also where the argument is a typealias that a
  body, an extension or an interface extension's conformer gives (`Pool with Digits.Items`). One written over an
  interface's associated type is judged for each conformer, and at each call of an added method that writes it, names a
  typealias that does or calls a method that does.
- An interface value that owns a frozen value has no capability of its own (see "Immutable values" in SUBSET.md): its type is the
  interface's, whatever it holds, so a frozen value goes in one only where every requirement of the interface reads its
  receiver, and one that writes it is `E3197` at the box, naming the requirement, where maxon's interface value keeps the
  read-only capability of what it holds and refuses the write at the call that makes it (`E3207`). A frozen `String` is
  not held by one (`E2015`).
- Services (see "Services" in SUBSET.md) cross by ownership, not by capability word: a message's, a reply's and a factory's values
  move in, or are a `frozen with T` that both sides share, and nothing borrowed crosses. The converter turns maxon's
  parameter `x isolated T` into `consumes x T` and `x immutable T` into `x frozen with T`, and `returns isolated T` and
  `returns immutable T` into `returns T` and `returns frozen with T`; a `let` parameter of a message is given its own
  value, which the behaviour drops once the handler returns. What crosses is one rule (`ast.unsendable`), which
  `freeze` and `parallel` follow too, so `E3200`, `E3207` and `E3214` do not exist and a value that cannot cross is `E3217`
  at the spawn and for a reply's value, or `E3140` for an error a message throws. What `freeze` is given follows the same rule (`E3171`, maxon's code
  for a value that cannot be shared), since a frozen value is read by every thread that holds it. A message that calls through a function value or an interface is `E3221` (but for a function value
  passed to a call where it is written, a closure or a named function, which is judged there: "Services"), where
  maxon's inference counts such a call as no wait: the check cannot see what it runs, so it cannot show that the holder
  never waits on another party, unless the interface says
  `requires service`; and so a method that waits may meet a requirement, where maxon refuses it (`E3210`, a requirement
  never waits), unless the requirement's interface says
  `requires service`. A
  factory that throws runs on the spawner's green thread, where maxon's runs on the service's while the spawner waits.
  A send's error is, for a kind that takes a value that cannot be dropped, at every instance of a generic service or at some, maxon's `<Service>.<message>.sendError`, a union whose
  case `serviceStopped` carries the arguments (see "Services" in SUBSET.md, "A linear kind"), and for every other kind the built-in `SendError`
  (`serviceStopped`), which gives the arguments no way back: they are dropped; where maxon names `<Service>.<message>.sendError` for every kind, here it names the error of a
  kind that gives its arguments back alone, and the name of any other is `E3011` ("Services", "A linear kind"). A message that takes a value that cannot be dropped must take it `consumes`, names no policy
  but `Keep`, is not posted and, where the stop policy may drop a message, has an unrun body, each judged of a generic service at the instance
  where its declaration cannot tell, where maxon, which drops a value of any type,
  has none of these rules. A `Reply with T` is built in, the cell its sender awaits, where maxon's library declares a record that holds
  it, and the state of a service whose state can hold a Reply is dropped once a stop's queued messages have run, where any
  other's is dropped with the record's last hold (see "Deferred replies" in SUBSET.md). maxon has no hook that ends a service's state: a state
  that cannot be dropped implements this compiler's `Ends`, whose `finish` the service calls as it ends (`E3956`; see "Stops" in SUBSET.md),
  named so since `end` is a keyword. A service is held to an interface's requirements where its handle becomes an interface
  handle, every requirement a message whose send and await fail with no more than the requirement declares, where maxon looks,
  at each send through the interface handle, for the program's services behind it and refuses one that declares the
  requirement another way ("Interface handles").
  A method of a service with type parameters of its own is no message, as maxon's is not (`ServiceCompanions.maxon`): it
  is a plain method that the service's own code calls, and a send of it through a handle is refused as a send of what the
  service does not declare as a message. `@abandon` is not provided (#437).
- `stdlib/system/stream/Stream.maxon` and `stdlib/system/console/Console.maxon` (`Console.stdin()`, a `StreamReader` over a `StdinSource`) are this compiler's own,
  written from maxon's (with `helpers/stream/streamBytes.maxon`) until they convert: maxon's name the network's, TLS's, files'
  and child processes' sources, and spell a constant (`64 * 1024 * 1024 as LineCap`), unchecked arithmetic and a receiver that
  satisfies `mutable self` as maxon's rules allow and these do not. So each reader is declared beside its source
  (`ChildOutputReader` in `system/subprocess`, `FileStreamReader` in `system/file`, `TcpStreamReader` in `net/net`,
  `TlsStreamReader` in `net/tls`; the last two are the library's alone), and a `ByteSource`'s `readSome` takes `mutates self`.
  This compiler's own, beyond maxon's: `StreamReader` is a `ByteSource` itself, `ByteSink` and `ByteStore` (which
  `FileSink` and `FileSource` implement) with `BytesSource` and `BytesSink` in memory, and `StreamError.compressed`, whose
  `CompressionError` is a module of its own, `compresserror` (`stdlib/compress/compresserror`), below the stream module.
- `Console.stdoutWantsColor()` asks maxon's three questions on Linux too (standard output a character device by `fstat`'s
  `S_IFCHR`, `NO_COLOR` unset, `TERM` not `dumb`), where maxon's runtime answers false there: its Linux lanes have the
  terminal test but not yet the environment, which a libc-less image reaches only through what its entry stub captured
  (maxon's `TerminalRuntime.maxon`), a gap rather than a decision, which this runtime has not, keeping the
  environment itself: one store under a lock, which starts as the entries the process was handed (of a name handed
  twice, the first alone), and from which every read takes a copy.
- No region capabilities (`isolated` and `immutable` of a local, a payload or a receiver, the `modify` block and the
  `merge` expression). The memory model of [regions.md](regions.md) is implemented: owned
  values, the primitives and frozen values (see "Ownership" in SUBSET.md, "Primitives" and "Immutable values" in SUBSET.md), with an
  interpreter and a native backend that both run all of it. `freeze` is a function here, and a
  frozen value is a type, `frozen with T`, where Maxon recovers immutability from facts about a value's history.
  The grammar has none of them, so each is a syntax error. A `modify x 'l'` block, which opens an `isolated` local, parameter or field for
  its statements and holds them to the rules of that window, has nothing to open here: its statements are ordinary code, written in
  its place with neither the `modify` line nor the `end` of it. `merge x`, which hands an isolated value over to the region
  that a statement opens, is `x`: the move is what it did.
  Maxon's codes for the rules of its regions (`E3196`,
  `E3198` to `E3203`, `E3204` (a variable reassigned while a window holds what it names), `E3205` to `E3209`, `E3211`, `E3214`,
  `E3226` (a tuple cast that changes the capability of an element)) are not raised.
- **A value has one owner** (see "Ownership" in SUBSET.md): binding a place (`let b = a`), storing it, returning it and passing it
  to `consumes` or into an interface value move it, and using the old name afterwards is `E3102`, where maxon's names
  share one record by a reference count and each sees the other's writes; `.clone()` gives a copy that changes alone. A
  tool applies without asking only the change that keeps the program's meaning, and a copy (`.clone()`, `thaw(...)`,
  `.toArray()`) keeps it only where no program can tell it from a share: of a type that cannot change in place (a scalar, a
  `String`, a `Character`, a view, a frozen value, and a record, union or tuple whose every field or payload is a
  `let` of such a type), or of a source that can never be seen to differ (a constant laid out in the data, a part of a frozen
  value, a part of a temporary that its statement drops). Every other copy is a choice: `maxon fix` leaves the diagnostic
  standing, and its message names both changes, a copy with `.clone()` where the two values may change apart, or one value
  kept, passed `mutates` to what changes it or taken `consumes` and handed back; `fix --choices` makes the copy. A
  plain `match` borrows its subject, so an arm that moves a payload out (into a destructor or a `consumes` parameter)
  needs `match consumes`, which `fix` writes, taking a `let` parameter that is the subject `consumes` too, where maxon's
  arm takes the payload. An `await` or a `cancel` of a promise held in a field of an owned local moves the promise out
  of the field, as `take(h.s)` moves a `String` out of a `let h`, so no place is written and a `let` field is no
  refusal (maxon's `E2013`, which empties the slot). A function that holds its receiver borrowed (a message, a `mutates
  self` method of a record) cannot move a field that has a destructor out of it (`E3900`: `try client.close()` on the socket
  a service's state holds), where maxon's function ends it; only a function given the receiver whole (`consumes self`, a
  service's `finish`) ends it.
- **A function value that borrows does not stand for a type parameter.** maxon's closures hold counted references
  to what they capture, so a generic function may keep any function value; here a closure borrows what it reads
  (see "What a closure captures" in SUBSET.md), and generic code, checked once, may store, clone or return what it is given at a type
  parameter, so a function value that holds a borrow passed where a type parameter stands is `E3925`, with the fix of
  capturing an owned clone. Passing it to a parameter of a function type (`map`, `filter`, `sortBy`) is fine.
- **A closure's purity and capabilities are not checked beyond its writes.** maxon refuses a write to an immutable
  value (`E3207`), a closure that does what its function type does not allow (`E3210` beyond a write to a capture), and
  a closure stored into what it captures (`E3183`). Here a closure owns what it captures or borrows it without escaping, so the cycle `E3183` guards against
  cannot be made and a write to what it borrows is `E3210`'s write rule or a `let`'s (`E2013`); the other rules are not
  checked.
- **A closure does not capture a promise.** A closure's body may run any number of times and a promise is awaited
  once, so a closure that captures one is `E3141` (see "Coroutines: async and await" in SUBSET.md), where maxon moves the promise into the closure and refuses
  a later use of it in the function (`E3102`).
- **A `mutates` parameter may be replaced, whatever its type.** `r = other` on a `mutates r Record`, and on a `mutates
  slot T` of a generic body, writes the caller's place, as an assignment through any `mutates` parameter does, where maxon
  refuses a record parameter (and so a type parameter, which may be a record) as never replaced through a parameter
  (`E2013`).
- **`try x as T` is the checked cast of any value**, a local or a parenthesised name included, where maxon applies
  `try` to a call alone (`E2015`, "`try` must be applied to a call"). A cast that can fail fails into the `try` around it, as any operation of the expression the `try` covers
  does, where maxon's cast panics (`try a.get(n as ElementIndex) otherwise 99` gives 99 for a negative n, where maxon
  aborts).
- **A `for` marks the loop that changes its elements: `for mutates x in xs`.** maxon's loop variable is a `let` that follows its
  source for writes, writable over a writable array, so a mutates method on it changes the element in the array; here a plain
  `for x in xs` lends each element read-only, its fields included (a change of the variable, a mutates method on it or a
  store into a field of it at any depth, `x.f = v` or `x.f.g = v`, is `E2013`, whose fix writes `mutates` after `for`
  where the array is a place the function may write), and `for mutates x in xs` lends it to change: a mutates method on it, an
  assignment to it and a change of its fields all reach the element where it stands, with no copy, as a parallel loop's
  iteration does. The array, or the receiver of its `enumerated()`, must be a place the function may write, a `var`, a
  `mutates` parameter or a field of a mutable `self`, or what a call lends to be changed (a lending method on such a
  place, or a read of an element of an array of arrays; `E2013` otherwise, as for a `mutates` argument); the marker on a
  range, a view, a String, a cursor, a table's keys, a drain or a temporary is `E3990`. The loop holds the array, or what
  the call lends from, while the body runs, so a body that changes it is `E3186`, naming the loop's hold. The old compiler infers the writability; this compiler writes it,
  as it writes `mutates self`, and the conversion's `fix` adds the marker where a converted loop's body changes its element.
- **A match arm marks the payload it changes: `port(mutates p)`.** maxon's patterns take no marker. Here `mutates` before
  a binding lends the payload to change, a scalar too: `p = v` writes into the subject, a place the function may change
  (`E2013`), which the arm does not use, read or written (`E3186`). `match consumes` refuses the marker.
- **A `let` is a read-only place**: a `let` local, a `let` field, a `let` parameter and a match binding with no `mutates`
  are not changed through, by a store into a field of it, a `mutates` method or a `mutates` argument (`E2013`), where
  maxon's `let` only forbids rebinding the name and the record it names is written through it. A `let` field, and every
  place inside it, stays read-only in what a method lends (see "Returning a Borrowed Place" in LANGUAGE_REFERENCE.md).
  `fix` declares a `let` local `var` where that is enough.
- **A temporary is not changed** by a `mutates self` method or a `mutates` argument (`E2013`), as in Swift and Hylo,
  where maxon changes the temporary and drops it: `X509Reader.over(b).sequenceElements()`. `fix` (kind `bind`) binds it to a
  `var` on the line before its statement (`var x509Reader = X509Reader.over(b)`, then `x509Reader.sequenceElements()`),
  where the line computes it whenever it runs, or where it is a factory's value from places (a static function that makes
  its own type and throws nothing) under a condition (`a and X509Reader.over(b).readBoolean()`).
- **No two names reach one place in a call** (see "Ownership" in SUBSET.md): a place passed `mutates` or `consumes` overlaps
  no other argument, and a place that a call, an operand or an assignment holds while the rest of it is evaluated is
  not changed meanwhile (`E3186`), where maxon's call shares the place by its reference count. `s.append(s)` is one such call, whose fix is `s.append(s.clone())`.
  So is a method's `self` that a call holds by its value while a later argument changes it, where the change may put another
  value in its place, an `Array` or a `Table` whose first growth gives it a new buffer among them: `self.show(self.added(x))`
  is written `let n = self.added(x)`, then `self.show(n)`.
- Array and map literals (see "Primitives" in SUBSET.md) are the maxon literals without a literal spread over several
  lines or constant image data: a `let` literal is a fresh `Array` or library `Map` like any other value, not an immutable image shared by its
  uses, and a use that fits its bare numbers to another type builds a new one of that type (see "Primitives" in SUBSET.md, a `let` of bare
  numbers). Only the name of such a `let` is fitted, not a part of it (`xs.managed` keeps the `let`'s type), and a literal
  nested in it is built as it is written, so it is not fitted to an inner array that stores its elements in fewer bytes
  than a word nor to an inner map: those uses are `E3005` where maxon fits them.
- A literal that no place types takes the type that all its elements give at once (a map's keys and values each), where maxon
  takes the first element's and holds each later one to it: `[1.5, price]` is an `Array with Price` in either order, `[5, level]`
  of an `enum` and `["a", 1]` are `E3005` naming both types, and a map whose values have no one type is that `E3005` too,
  where maxon's is `E2015` (see "Primitives" in SUBSET.md).
- The branches of a conditional, the arms of a `match` and a `try`'s value beside its `otherwise` value join all at once, as
  the elements of a literal do, where maxon joins them one pair at a time: tuples, maps and instances join part by part
  (`(1, 2) if c else (500, 2)`), a class beside an interface it implements gives the interface, a value with no type of its
  own (`Reading.denied`) takes the other's, and a conditional of float constants has the range that they span (see "One type for
  the values that meet" in SUBSET.md).
- `Array` and `List` have the names, the signatures and the errors of maxon's stdlib, but they are built-in
  types rather than stdlib code, and keep these differences: `SlotKey` and the list's slot key API (`prepend`
  and `append` return a `SlotKey`, `first` and `last` return one, `remove(h)`, `next`, `prev`, `moveToFront`) stand where
  the old compiler has pointers and indexes; `filled` and `dropEmpty` are this compiler's own; the loop holds the array or the list it walks, so a body that pushes to it or reassigns it is
  refused (`E3186`) where maxon re-reads the live count; `sort`, `sortUnstable`, `sortBy`, `sortUnstableBy`, `cursor`, `createIterator`, `map`, `filter`, `hash()` and the static `from(source)`, which collects what an `Iterable` of the element gives, are the library's extensions of `Array` (`stdlib/collections/array/Array.maxon` and the six sort files in `stdlib/collections/array`, driftsort for `sort` and `sortBy` and pdqsort for the unstable ones, so a sort compares in the order maxon's does; a sort needs `T` `Copyable` and `Droppable`, since it copies the elements it moves with `.clone()` of what `get` lends, where maxon's `get` copies; `withIterator` is not there), `swap(i, j: j)` (maxon's, `smallSort.maxon`: a panic past the end, over the buffer's `swap`, which exchanges two elements where they are, a managed one moved and never copied or dropped) and `appendMemory(buffer)` (over the buffer's `append`) are library members written over `self.managed`, and `create(n, zeroed: false)` is an empty array with room for `n`, legal for every element (`zeroed: true` is `create(n)`; the flag is a literal), `Array` implements `Iterable` there, `Hashable` and `Equatable` where its element is both, as maxon's library declares (see "Extensions" in SUBSET.md, conditional conformance), so such an array is a `Map` key and a `Set` element, and `Cloneable` where its element is: its `hash()` is maxon's, which folds the hash of each element, or for an array of integers of any width or of a payload-free enum that declares neither `hash` nor `equals` (`ast.storageHashes`) the fold of the bytes of its storage, as maxon's `elementsHashAsStorage` chooses: each element's bytes as the array holds them, least significant first: an array held one to a byte (`ByteArray` among them) as the hash that `Hasher.combineBytes` gives its bytes, and an array of `int(i64.min to i64.max)` as the `ByteArray` of its elements' eight bytes. One of an integer type that no alias names, as a bare literal's, folds the words of its values, as maxon's `int`, however few bytes hold them; its `equals`, and `==` and `!=`, are the built-in comparison in place of an array of integers, enums or Strings, and of any other element the library's `equalsByElements` (`stdlib/core/Array.maxon`, which an array's `equals` runs, `ast.runsBuiltin`, and no code reaches by its own name), element by element through the element's `equals` as maxon's `Array.equals`; an array whose element is not both, an array of bools among them, has no `equals` (`E4006`), as in maxon; `contains` and `containsSequence` compare bools, integers, enums and Strings in place, and any other element through its `equals` by the library's `containsByElements` and `containsSequenceByElements` (the same file, run the same way), where the element is `Equatable`, as maxon's are, and otherwise do not exist (`E4006`), `reserve(n)` gives the buffer room for `n` elements exactly where it has less, so that pushing up to them moves nothing, though a capacity is no part of an array's value here (`capacity()` answers how many elements fit before the array grows, and two equal arrays may differ in it), and `clear`, `truncate`, `resize`, `slice`, `first` and `last` are maxon's. An array never has an empty slot below its count, so a read of one (`get`, a `for`, `first`, `last`, a buffer's `get` and a buffer cursor's reads) has no test for an empty slot: the operations that empty and fill a slot are a `__SlotArray`'s (see "Primitives" in SUBSET.md), which has no buffer view to make an array of; `create(n)`, `resize` and a buffer's `setLength` grow only an element that has a zero value (`E3106`, in every tier, a type parameter included, as maxon refuses it), and over a scalar a grown slot is the element 0; `insert`, `remove`, `pop`, `truncate`, `clear`, `swap`, `set` and `exchange` keep every slot below the count filled; no expression moves an element out of an array (`E3901`), so neither a consume, a match nor a destructuring empties one; and a walk of `drain()` borrows the array while it moves elements out, and leaves it at count 0 however it ends. The one exception is an array of promises, whose element an `await` takes out and leaves empty, as maxon's does, so its reads keep the test. The interpreter and a build with `--sanitize` hold programs to it: a read with no test that finds an empty slot is a violation, `read of an empty slot`, which the corpus, `fuzz --proofs`, `spec-test --sanitize` and `corpus --sanitize` report; the indexes and counts they take are `ElementIndex`; `create(n)` and `resize` refuse an enum element
  some case of which writes a raw value or carries a payload, since a slot holds a case's ordinal and its zero is the first case, which is maxon's case of raw value 0 only where no case writes one, and take no `zeroed:`; and `String` has the byte operations `byteLength`, `byteAt`, `sliceBytes`, `toByteArray`, the static `String.from(bytes)`, and maxon's text methods (see "Text" in SUBSET.md).
  A lookup that can miss throws.
- `ByteArray` is a built-in typealias (`maxon-bin/ast/builtins_types.tsv`), and the this compiler `Bytes` buffer is
  gone for it. It is a brand of the library as maxon's is, and a built-in's `ByteArray` parameters and results wear it as
  maxon's library declares them (`String.from`, `toByteArray`, `File.readBinary`, the crypto and byte-order built-ins),
  so a value of a program's `typealias Bytes = Array with Byte` reaches them as `bytes as ByteArray`. So is the library's
  `StringArray`, which `CommandLine.args()` gives and the `arguments` of
  `Subprocess.run` and `runInDirectory` take (`ByteArrays` and `FullRangeIntArray` are built in too, but
  no built-in names them), so a program's own `typealias StringArray = Array with String` is another type there; in the
  two sides of a mismatch each part that is spelled as its counterpart is named with its module, as maxon names them, however the
  rest of the sides read (`expected 'stdlib.StringArray', got 'StringArray'`, the root's bare; `'(app.Xs, Item)'` against `'(pkg.Xs, Item)'`;
  `'__ManagedMemory with stdlib.Byte'` against `'__ManagedMemory (the view of Bytes)'`), and no cast
  is offered. An array holds each number, `bool` and enum in the 1, 2, 4 or 8 bytes of its type
  (LANGUAGE_REFERENCE.md, "Storage"); maxon packs a `bool` and a range within 0 to 15 into bits, and gives a range with a
  negative bound 8 bytes. `String.from(bytes)` copies the bytes where maxon's shares the
  array's buffer, and a `String` here is its bytes, so neither direction scans them.
  A character's `bytes()` is a `ByteView` of the built-in bytes, as a byte string is the built-in `ByteArray`, where maxon
  types it as an array of the reading file's own `Byte` and refuses it (`E3117`) where that `Byte` cannot hold every byte.
- The OS functions (see "The OS" in SUBSET.md) have maxon's names, signatures and errors, but are a subset, built in rather than
  stdlib code: `FilePath`'s built-in `from` does not resolve a `file://` URL (one is taken as a path);
  `Directory.exists`, `removeTree` and `removeContents` are maxon's (`stdlib/system/directory` extends the built-in with the last two), and
  `Directory.list` lists in the order the system gives; `Process` has `environmentVariable`, `executablePath`, `id`, `setExitCode` and `exit` built in, and the library's environment functions (see "The OS" in SUBSET.md); `Subprocess.run`
  takes no `workingDirectory:` (`runInDirectory` takes a directory) and requires a finite `deadline:`, and each gives the library's `MxCollectedOutput`;
  `SubprocessError` is an enum without maxon's payloads (the name, the reason, the output).
- The runtime's source (see "The runtime" in COMPILER.md) is written on a `__Raw` of this compiler's own: the old compiler's `loadByte`, `loadWord`,
  `storeByte` and `storeWord` with the 2- and 4-byte widths beside them, unchecked arithmetic, the addresses of the
  stub's globals and a call of any DLL function by name, where maxon has a row for each OS operation, a scratch area and
  atomics. A runtime file may hold a `String` (maxon refuses a managed value there, `E3153`, because its reference counts
  would call the runtime) and may declare `export` names (maxon's `E3154`), since the runtime is a module of its own whose
  names are always qualified; names need no `__` prefix for the same reason. A runtime body cannot ask to be spliced at
  every call site: maxon's `__Raw.splicedAtEverySite()` directive, and the `E3158` that refuses a body that may not be
  spliced, a cycle of such bodies or one holding an op the splice cannot copy, do not exist here.
- Generics are checked once against their bounds, never per instantiation; maxon checks a generic function per inferred
  type. A write that only an instance reaches is not seen in the body: a comparison method that calls a requirement whose
  declaration writes nothing is no write by reference (`E3187`) here, where maxon follows the conformer's own write in each
  instance. A type implements an interface by saying so, and an integer, a float, `String` and `bool` implement what an extension declares (the
  library's `PrimitiveExtensions.maxon`) and nothing else.
- A generic interface's associated types are bound as type arguments are: one bare, several in parentheses (`implements
  Duo with (Score, Weight)`), where maxon also takes a bare list as long as the interface's arity and ignores a surplus
  in it; a parenthesized list against an interface with one associated type is that many arguments (`E2056`), not a
  tuple, which is written in its own parentheses (`with ((A, B))`). An interface that declares no `uses` takes no `with`:
  it is `E2055` wherever it is written, an `implements`, an `extends`, a bound, a type or a typealias, parenthesized or
  not (`implements Plain with Score`), where maxon ignores a bare argument of an `implements` clause beyond the interface's
  own associated types. No argument is dropped: an interface that extends a generic one declares the parameter and
  passes it on, `BidirectionalIterator uses Element extends Iterator with Element`, and `implements BidirectionalIterator
  with X` implies `Iterator with X`. Any other count of arguments, a parenthesized list longer than
  the names of an interface with two or more included, is `E2056`, and a bare generic interface after `implements` or
  `extends` is one (`'Walker' declares 1 type parameter(s) and is given 0: write 'Walker with Item'`). A bare `int` or `float` as a binding names no range, so it is `E2061` or `E2062` as any type
  argument is, where maxon takes it as the full range of its kind: write `FullRangeInt` or `FullRangeFloat`. A bound binds every
  associated type (`where S implements Cursor with E`): maxon also takes a bare bound and types a call through it for
  each instance, but a generic body here is checked once, so its calls need the types. The converter parenthesizes the
  lists of an interface that any file of the converted program declares, and for a library file the lists of the
  interfaces that file declares.
- A name that nothing declares is the unknown name it is without a `with` after it, whatever follows it: `E3011` in a type
  written anywhere, `E3015` in an `implements`, and `E2073` through a module that declares no such name. Maxon reports a
  `with` after an undeclared base as `E2055`, which here is only a `with` after a name that is declared and takes none.
- Generics are written as in Maxon (`uses`, `with`, `where`), with four differences: an instance is written wherever a
  type is (`returns Reading with (Box with T)`), not only through a typealias; a bound is `where T implements Shape`,
  the word a type declares conformance with, rather than `where T is Shape`; a union can be generic; and a call whose
  arguments leave a type argument open takes it from where its result goes (`return Reading.denied`).
- **A type declares a destructor to opt out of dropping, and Droppable is a structural bound.** A type or a union opts
  out of copying with `is noncopyable`, and declares a destructor to opt out of dropping, where
  Maxon has `unique` (so `is`, which only this header uses here, `noncopyable` and `destructs` are reserved). `unique` is replaced by this: every owned
  value is already moved and never aliased here, so what is left of it is a value that cannot be copied or forgotten.
  `Copyable` and `Droppable` are structural bounds, not interfaces a declaration implements (see "Generics" in SUBSET.md: Copyable and
  Droppable, and "Ownership" in SUBSET.md: Destructors). So a value with a destructor is not `Droppable`, and is not put in an
  interface value, which drops what it holds (`E3919`, see "Interface values" in SUBSET.md), where maxon boxes it and refuses its freeze
  or drops it with what holds it. `exchange(place, value: v)` takes the label `value`.
- **A generic body copies or drops a value of its type parameter only under a bound.** maxon copies and drops a `T`
  without one; here a body that copies one needs `where T implements Copyable` and one that lets one die
  `where T implements Droppable` (`E3900`, `E3918`, `E3919`; see "Generics" in SUBSET.md: Ownership over `T`), which `maxon fix`
  writes.
- **A `throws` names an enum or a union, so the library's `Parsable` has `fromString` throw `ParseError`.** maxon's
  `throws` may name the interface `Error`, and its `Parsable.fromString` throws `Error`; here a `throws` of an interface is
  `E3113` (see "Errors of the program" in SUBSET.md), so a requirement that throws `Error` cannot be written, and a type of the program
  implements the library's `Parsable` by throwing its `ParseError` (see the item on floats in this section).
- **A tied promise is bound by the declaration of a local.** A promise whose call lent anything, or whose result is a borrowed place or whose result or error holds a borrow, is tied to what it borrows
  and bound by the declaration of a local that ends inside the scope of everything it borrows (see "Coroutines: async and
  await"), so assigning one to a variable declared before it is `E3212`, beside the overwrite of an unawaited one that
  maxon refuses alone.
- `Type from value` (see "Primitives" in SUBSET.md) is written from a literal only: an array literal for an `Array`, a `List`, or a type that implements `InitableFromArrayLiteral`, a string
  literal for a type with `init`. Not supported: `from` an array value for a `FixedArray`, a `List` or a `Set` (the
  elements are written as a literal), a map literal under an
  alias, and `Type from 'c'`. The expression after `from` is a postfix expression,
  where Maxon takes a literal whole: `Alias from [1, 2].count()` is `E3005`, since a call on the literal is not an array
  literal, and the conversion is parenthesized to call on it: `(Alias from [1, 2]).count()`. `from` is still a name where a
  name is required or an operand is (`function from()`, a parameter read as `from`, `String.from(bytes)`), as in Maxon, and
  starts `Type from value` only after an expression. So is `to` (`move(cursor, to: next)`), which closes a range only after a
  bound, a pattern value or the start of a `for`'s range.
- A declaration outside the library tier may not take a name that starts with `__` (`E2051`), as in maxon, and the
  parser refuses it where it reads the name (each name a declaration takes is marked `{declares}` in the grammar). maxon
  reserves `maxon_force_segfault` for a free function too, because its runtime's fault probe has that name; this compiler's
  runtime has no fault probe, so the name is free.
- A generic type named without its type arguments where a type is written (`returns Inner` for `type Inner uses U`) is
  `E2056`, where maxon reads it as the bare base and refuses only a call on it that needs an instance (`E3162`). A generic
  function that its call does not fix is `E3179`.
- **A folded constant that does not fit is refused at compile time.** A value the check knows, a constant folded from
  bare numbers among them (`let d = 2` then `return d - 3` where a `Count` is returned, or `show(0 - 1)` over a `Count`
  parameter), that the type of its use does not hold is `E3005`, "Value -1 is outside the range of 'Count'", where maxon
  folds it and panics at run time with its range check.
  A negative index written or folded as a constant (`a.get(-1)`) is the same `E3005` against `ElementIndex`, where maxon
  converts it and its bounds guard panics.
- **A type parameter that only bare literals fix is the range they span** (see "Generics" in SUBSET.md, "Calls infer"): `pick(2, b: 1)`
  gives `T` = `int(1 to 2)` and `Box.create(5, extra: -1)` a `Box with int(5 to 5)`, where maxon gives the full-range
  integer, and float literals give `FullRangeFloat`; an argument of a range that names no alias joins the span the same
  way. A literal inside another spans the same way, each part by itself: `later(("a", 1), b: ("b", 300))` gives
  `(String, int(1 to 300))`, where maxon's type parameter takes no tuple. Arguments of a declared type fix the parameter first
  (a function type or a float that no alias names gives way to the alias that the place of the result names, unless the
  result is the parameter itself, which its place converts) and where the result goes fixes it next, as Go fixes one by its typed arguments before its untyped constants, so the literal is
  then fitted to that type at compile time (`show(Picker.pop(a, fallback: 100))` over a `show(s Small)` refuses 100 as a
  `Small`, `E3005`, where maxon's full-range value reaches `show` and fails its range check at run time), and a literal
  above `i64.max` fits the parameter (`id(0xFFFFFFFFFFFFFFFF)`, where maxon refuses the literal, `E2011`).
- **A `for` over a `let` Set or List of bare numbers binds the range they span** (see "Primitives" in SUBSET.md, "`Type from
  value`"): over `let s = Set from [1, 2]`, `total + x` adds a `Count` and an `int(1 to 2)`, which takes a `try` for the
  sum's overflow (`E3057`), where maxon's element is the full-range integer and its sum is checked at run time. Over a `var`,
  or a literal with a negative number, the element is the full-range integer, which has no word in common with a `Count`
  (see "A full-range integer and a `Count` have no common word").
- **A full-range integer and a `Count` have no common word.** An operator's operands are computed in a 64-bit word that
  holds both their ranges, and none holds both `int(i64.min to i64.max)`, which may be negative, and a `Count`, which goes
  past `i64.max`: their sum is `E3005`, and a cast of one to a range that is not negative, or to the other's, writes it, where
  maxon computes it past 64 bits and checks the result at run time.
- **`from`'s operand is an expression.** `T from [1, 2].m()` writes `T` from what `[1, 2].m()` gives, as any operand of an
  operator runs to its end, where maxon's `from` ends at its bracketed literal, its string or its character and calls `m` on
  what it made; a method on the result is written `(T from [1, 2]).m()`, which the conversion writes.
- **A range that names no alias is a type.** A `let` of a number whose range only the analysis gives
  (`let m = try 1 shl k otherwise panic(...)`) has that range, as any unnamed range does, where maxon refuses a `let` of a
  number whose range it cannot know (`E2004`) and asks for a cast.
  So an arithmetic result keeps the range it computes, and an alias applies where the program names it: `i64.max + 1` given
  to a parameter of `int(0 to u64.max)` fits, and `[s + 1, s + 2]` of a `Small` `s` is an array of the results' range, where
  maxon folds the first in a signed word and gives the second `Small`, and range-checks both to a panic. A `var`, a
  file-scope constant and a closure with no `returns` are the exception: they keep the nearest alias their operands share,
  where that alias holds the computed range.
- **The reserved words are exactly the keywords the grammar uses**, so a word Maxon reserves for a feature this compiler
  lacks is an ordinary name, and a word that could be read by context, such as `mutates` or `consumes`, is
  reserved where Maxon reserves it, except `from` and `to`, which Maxon's programs use as names and which name a value
  wherever a name does.
- A `while` loop may state an invariant, `while i < n requires n <= xs.count() 'walk'`, which the range analysis proves
  where the loop is entered, at the end of its body and at each `continue`, and then knows inside the loop and after it
  (see "Checked arithmetic" in SUBSET.md); one it cannot prove, or that compares something it does not follow, is `E3945`, a code of
  this compiler's own. Maxon has no loop invariants, so `requires` is a reserved word here and not in Maxon: the conversion
  warns of a Maxon name `requires`, as of any name this compiler reserves.
- A function may state preconditions as `requires` clauses at the end of its header, and an interface's requirement at
  the end of its signature, which every call proves at compile time and the body knows (see "Checked arithmetic" in
  SUBSET.md); a method that meets a requirement has exactly the requirement's preconditions. Maxon has no such clause.
  Its codes, `E3975` to `E3978`, are this compiler's own.
- **A program calls a C library** through a `foreign type`, on x64-windows, x64-linux, arm64-linux and arm64-macos, which runs it
  in a worker process (LANGUAGE_REFERENCE.md, "Foreign Libraries"). Maxon has no way to call C. `foreign` is a word only before `type`,
  `function` and `pointer`, and `pointer` only after `foreign`, so a Maxon name `foreign` or `pointer` stays a name.
  A record that crosses to C has `layoutInC`, C's layout of it, which is the compiler's name on such a type (`E3006`).
- **What a declaration has is a clause of it**, `has stopPolicy T` on a service, `has backlogPolicy T` on a message and
  `has workers n` on a parallel loop, after `where` and before any `requires` clause, `has library c` on a foreign
  type and `has symbol "name"` on a foreign function. Maxon has none of the five.
  `has`, `stopPolicy`, `backlogPolicy`, `workers`, `library` and `symbol` are words only there, so a Maxon name of one of
  them stays a name.
- A clause, `has` or `requires`, stands on its declaration's line or on a line of its own below it, and the two read as
  one line (see "Layout" in SUBSET.md). Where clauses stand below, the compiler requires a blank line after the last, one
  of the few layout rules it checks. `maxon fmt` chooses between the two places by width, at most 120 columns on one line
  with a tab counted as four, and breaks no other line by width.
- A parameter convention is a verb written before the parameter's name, with the function as its subject:
  `push(consumes item T)`, `swap(mutates a T, mutates b T)`, and `mutates self` or
  `consumes self` for a receiver, and `destructs self` for a destructor.
- Modules are Go's, not Maxon's. Another module's names are always qualified by its path (`net.http.parse()`, and
  `export.X` for the project root's), where Maxon also finds a bare name in the root or as the one exported declaration
  anywhere (`E3095`, `E3063` for two, which this compiler does not have). `export` reaches the tree rooted at the declaring
  module's parent, as Go's `internal/`, and `public` everyone. An unmarked declaration is its own module's alone, as Go's
  unexported names are, where maxon's reached the declaring directory's subdirectories too. Import cycles are refused. The standard library follows
  the same rules within `stdlib/` (see "Modules" in COMPILER.md): a library file names another library module's declaration by its path
  from the library's root (`core.Ordering`), where maxon's stdlib names any declaration of the library bare, and the
  library is laid out by what a programmer uses, as maxon's is not: each module of `stdlib/` is one thing (`array`, `string`,
  `map`, `json`, `filepath`, ...), the `core` holds the interfaces, the conformances that the built-in types need to meet them
  and the hashing, and `_helpers` is the library's own, which no program names; the library's root holds no file. A program
  names the public declarations of every library module bare, as in maxon, and nothing else of the library. What a file of
  `stdlib/_helpers/` declares `public` is `export` here, which reaches the whole library and no program, where maxon's
  programs see the helpers' names bare (`readOrderedWord`, `TableCapacity`). The built-ins are public, so a public
  declaration of the library may name `Count` or `ByteArray` (E3167 holds only for a type less visible than public).
  A type's nested declaration is in scope through the whole body, before the line that declares it too, where maxon
  walks a body in order, so a field written before its type's nested `Idx` names that `Idx` and not a file-scope one.
  A module's name before a type of that module names the module where a local of that name is in scope (see "Modules" in COMPILER.md),
  in the head of a spawn too, so `spawn sub.Calc.create()` beside a local `sub` starts the module's service, where maxon
  reads the local there and refuses the spawn of a value (`E3134`).
- It checks only the rules that the generated code depends on. The style rules are left out: an unused
  name (`E3012`) or typealias (`E3062`), a `var` that is never reassigned (`E3077`), a label naming the innermost block (`E2048`),
  an unneeded cast (`E3010`, so a cast to the type a value has is accepted), self-assignment (`E3067`, whose other half, a discard of a value that already exists, is checked, see "A discard takes a value something made"), a literal (an integer or a string) matched twice, where the first arm wins, or a one-value range pattern
  (`E2027`), all bindings discarded (`E3081`), a `contains` before a `get` of the same key (`E3087`) and a comparison of an
  enum's accessor (`E3097`). A case or a Bool that a `match` names twice is refused, `E3006` (`case 'red' is matched twice`).
  In addition to maxon's lint rules (`E3064`, `E3065`, `E3092`, `E3219`), `lint` checks
  `E3923` (`bytes.append(text.toByteArray())` is `bytes.appendString(text)`) and
  `E3229`, code that can never run after a call or a block that always leaves (maxon's `E3071` is for keywords alone). `build`,
  `check` and `fix` leave them out, and `lint`, the spec runner and the language server check them (their tier in
  `maxon-bin/diag/codes.tsv`). They also warn when a union in an array or a map value could take half the bytes
  (`W3001`) or avoid a box (`W3002`). A `// lint: accept W3001` or `// lint: accept W3002` comment accepts one
  warning at the declaration. `E3230` reports an invalid or unused acceptance. `fix` removes a well-formed unused one.
  A local `let` or `var` that nothing reads is `E3219` here, with a message of its own, where maxon
  reports it as the style rule `E3012`. Its repair is maxon's, chosen as a discard of the value is judged: `lint --fix` deletes the
  statement where the value runs no function (a method that an operator, an interpolation or a `from` calls counts) and takes over
  no value whose drop releases more than memory, or is a call free of effects, and else binds the value to `_` (`_ = e`) where dropping
  it at once releases nothing, leaving the choice to the author where it does. maxon's library marked its whole surface `public`, so its exports
  were never audited; here a library `export` is a name another directory of the library writes, and `maxon lint stdlib` reports
  E3092 on one that only its own directory, or a program of `tests/library`, names: such a test is staged in its module (`// tier:
  stdlib/<module>`, docs/COMPILER.md "The lint tier"). The lint of the library reads every module's files of tests, as Go's
  `unused` reads `_test.go` files, and the spec cases and the programs of `tests/library` staged in its modules, whose uses count, so a seam that only they call is
  no E3219.
- A diagnostic with a maxon code has maxon's code and position, except where the language differs; its text is
  this compiler's own, and the spec runner holds a `maxoncstderr` block to the compiler's whole text (docs/SPECS.md), so a
  spec's block carries this compiler's words, not the old compiler's. The text keeps
  this compiler's own words where it names a keyword or a form that the old compiler spells otherwise (`mutates` for `mutable`, so a
  `let` passed to a `mutates` parameter and an assignment to a parameter say `mutates`; `default panic(...)` of an enum
  match, which has no `throws` form; `create(n)` of an element with no zero, which has no `zeroed:`; an overlapping
  argument as one name reached through two, `E3186`). A syntax error is the grammar's (see "A syntax error is the
  grammar's"). A type is named structurally, so a generic instance written through a typealias is named
  `Array with Byte` where maxon names it `Bytes` (but for two brands of one instance, which a message names by their
  typealiases), and an index is a `Count` where maxon's is an `ElementIndex`.
- **A syntax error is the grammar's: `Expected X but got Y`, under this compiler's own code.** The old compiler's parser is written by
  hand: it picks among `E2001`, `E2004`, `E2007`, `E2008`, `E2010`, `E2015`, `E2042` and `E2043` for a source it cannot read,
  and it reads some forms that a later pass then refuses with a code of its own (an `otherwise` with no `try`, `E3058`; a
  statement after a `return` on its line, `E3071`; an enum's case range in a `match`, `E3146`; an inline range on a
  parameter or a result, `E3005`; a `returns mutable` clause, `E3209`; a body laid out at the indent of its header, a lexical
  refusal such as a brace escape in a byte string). Here the parser is generated from the grammar (`maxon-bin/syntax/Maxon.g4`)
  and indentation is part of it ("Layout"), so a source it cannot read is refused where the grammar stops, with the generic
  message `Expected X but got Y` and the generic code (`E2010`, or the lexer's `E2001` for a character it cannot take),
  and none of those forms reaches a later pass: a bracket that never closes in the file ends its line, so the parser refuses
  that line's end and reads the declarations after it, where maxon reads on across the break and refuses the token after
  it, and the layout ends a block at its dedent, so a block whose
  `end` is missing is refused at the line that dedents, where maxon reads the lines after it into the block and refuses
  what it finds there. A spec test that expects maxon's `E2010` and gets it at another place, where
  this compiler's grammar stops, has its `maxoncstderr` block written by `fix` (`grammarMint`) as this compiler's parser words and places that error.
- **A block written across lines inside brackets is laid out by indentation.** maxon reads a `match` expression, or a block handler
  (`otherwise 'label'` and `otherwise (e) 'label'`), whose arms or statements stand on lines of their own inside a call's parentheses,
  an array literal's brackets, a record literal's braces, a parenthesised expression, an index or the condition of a `while` or an `if`
  (`return f(match a 'a'`, the arms, `end 'a', 2)`), and ends the block at its `end` whatever the lines are indented to. Here the break
  after the label that ends the header opens the block, the block's lines are indented as the lines of any block are (a line one tab
  deeper than the code line the statement starts on, and a line more than one tab deeper is `E2001`), and its `end` stands at the
  indentation of that code line, where the brackets go on. A block written with its arms at the indentation of its header's line, or
  its `end` deeper, is refused as any such block is, with the parser's generic `Expected X but got Y` (`E2010`). A `match` or an
  `otherwise` is a header only where it is no member's name after a `.` and no argument's name before a `:`, and the first break at the
  depth of a `match` opens its block where a label ends the line there. A handler's label is the one straight after `otherwise` or
  `otherwise (e)`: a character literal that ends a line in any other place, after a value handler (`otherwise 7, b: 'a'`) or in an element
  (`[try f() otherwise 'z',` and `'b'` on the next line), is a value, and the break after it joins the next line.
- **A message that takes a value that cannot be dropped through a binding, behind an `I.handle`.** A requirement that names an associated type or `Self` in a parameter has no error of its own for its send, which would differ for each binding, so a service whose message takes a value that cannot be dropped through such a binding, a generic service at an instance with a destructor among them, does not become an `I.handle` (`E3177`): it is sent through the service's own handle, whose send gives the arguments back in the message's error (`check.givesBackAsRequired`).
- **`lsp-server`.** The language server is `maxon lsp`; there is no `lsp-server` command (#405).
- **`dap-server`.** The Debug Adapter Protocol server is `maxon dap`; there is no `dap-server` command (#411).
- **`mcp-server`.** The MCP server is `maxon mcp`; there is no `mcp-server` command (#407). It has no `--dev` and no `repoRoot`:
  each call's `path` chooses the compiler that answers it (a path inside a checkout of the compiler runs that checkout's compiler,
  any other path the server's own), so one server serves a checkout whose compiler is rebuilt. Every tool but `lookup_error_code`
  and the `debug_*` tools is a child `maxon <command>`, `check`, `dump_ir` and the four spec tools (`spec_search`, `spec_add`,
  `spec_outdated`, `spec_update`) included, so a panic or a deadline answers an error and the server keeps serving, and a
  deadline or `notifications/cancelled` ends the child's whole process tree; a spec tool's child keeps its deadline itself and
  answers what it finished. `lookup_error_code` is answered by the server's own code. Calls run at once. It serves protocol revision
  2026-07-28, and 2025-11-25 too over standard input and output, the skills `writing-maxon` and `canra-specs` as MCP's skills
  extension has them, and each tool with a title, annotations and an output schema. Over `--http` (loopback Streamable HTTP on
  `127.0.0.1` at `/mcp`) it serves 2026-07-28 alone, with no session, calls run concurrently rather than one at a time, and `POST`
  requires `Content-Type: application/json` (`415`). The tools are `build`, `execute`, `test`, `fmt`, `check`, `dump_ir`, `references`, `incoming_calls`, `outgoing_calls`, `implementations`, `workspace_symbols`, `lookup_error_code`,
  `version` (maxon's `info`), `breaking_changes`, the four spec tools, and fourteen `debug_*` tools that drive the debugger of `maxon debug --batch`. A debug session, which `debug_start` answers a `session` handle
  for and every other debug tool takes, is a child
  process `maxon debug --batch --commands=-`, kept between calls and ended by a deadline, a cancel, 30 minutes with no call of it,
  `debug_stop` or the end of the server, where maxon ran its debugger inside the server; a server holds up to 8, one command of a
  session is in flight at a time, and a second is refused at once rather than queued, `debug_stop` ending the one in flight;
  the tools are served on every target, and answer the debugger's refusal where it does not run. `debug_start` takes `env` and `maxProcs`. Not served:
  `rebuild` (#419), and `run_spec_test`, whose results `maxon-dev spec-test --save-results=<file>` writes.
- **scriptlib and `check-scriptlib`.** The scriptlib is the `scriptlib/` directory beside the compiler's library, and a program that is one
  source file on disk sees its packages (see "Modules" in COMPILER.md); a directory program, a project and a spec case see none, and a
  `.maxon` file directly in `scriptlib/` is never loaded. maxon's `check-scriptlib` command is `check scriptlib`, a path word of
  `check` like `check stdlib` and `check runtime`, and its `--codegen` carries every package function through code generation. A top-level directory named
  `scriptlib` in a project is refused (`E3182`).
- **A library type a program declares again is not respelled `__<Name>`.** Where a script declares `type Clock`, maxon moved the library's
  `Clock` to `__Clock` on contest, for every library and scriptlib file, and so refused a scriptlib package that declared `function __Clock()`
  (`E2051`), one that called `__Clock.nowMs()` (`E3004`), and one with a member spelled `Clock` (`E3112`, since the rename reached identifier tokens
  that follow a `.` or precede a `:`). This compiler renames nothing: a program's declaration and the library's are different scopes (the library's stays
  reachable as `stdlib.Clock`), so a scriptlib package that names `Clock` still means the library's, and a member spelled `Clock` is a member.
  A `__` name is refused outside the library tiers whether or not any program declares a type of the name that follows it: a declaration is `E2051` and
  a call `E3004`, as for any program. maxon's two scriptlib cases of the refusals "even when the script makes the compiler mint it" and its `E3112`
  case have no counterpart, so they are not carried; the package member spelled like a shadowed library type is carried as a case that runs
  (`execute-scriptlib-a-package-member-named-like-a-shadowed-type-is-a-member`).
- **`coverage`.** `build --coverage` and `maxon coverage run|report` are here (see "Coverage" in COMPILER.md), with these
  differences from maxon's. Code that is never called reads `#####` (never run), where maxon's report read it as having no code
  (`-----`): a report that called untested code "no code" would hide what coverage is for, and Go's and LLVM's report such code as
  uncovered. `-----` is left for a statement or an arm whose code the optimizer removed while other code of its function is
  live. `--timeout=<ms>` is in milliseconds and its default 120000, where maxon's was in seconds and its default 600; `0` and
  text are refused as `maxon test --timeout=` refuses them. A counter's symbol is of its owner, a function of its module
  (`cov.<module>.<owner>`), where maxon numbered every point of the program, so that an edit of one module renumbered the counters
  of every other; the `.mxcov` file and the sidecar's records are maxon's formats, with the modules' counters in output order ("Output order" in COMPILER.md). The
  counts are written at every end of the program by its own exit door (main's return, `Process.exit`, a leak check: completed;
  a panic, a fatal error, a runtime abort and a fault's exit: aborted, reported `PARTIAL`), and not at the end by a signal.
  `--coverage` is a flag of `build` alone, and is refused with `--no-debug-info` and `debug_info: false`.
- **`profile run`.** `maxon profile run [--timeout=<ms>] [--env=NAME=VALUE]... [--cwd=<dir>] [--json | --folded] [--rate=<hz>] [--captures=<n>] [--min-percent=<share>] <exe> [--] [args...]` has the program take its own samples (`MAXON_CPU_PROFILE`), as Go's programs do, where maxon's sampled it from outside; it names a frame by the program's `.mxdbg` sidecar as a backtrace names it (`export::main`, qualified). Each thread is sampled once per period of its own CPU time, and the samples that were due and not taken are the row `[lost samples]`. The report states the CPU time the system billed the program. The differences from maxon's: `--timeout=` counts milliseconds (maxon's counted seconds), `--env=` is maxon's `--target-env=` (as `maxon debug`'s `--env=` is its `--target-env=`, so that `debug`, `profile run`, `heap run`, the debug adapter's `env` and the MCP server's `env` spell it one way), `--cwd=` is new, `--rate=` is a whole number of samples a second of CPU time from 1 to 1000 and any other is refused, and the program's output goes to standard error so that standard output is the report alone. `--captures=` is new: it ends the program once the profile has that many samples, and the report is not `PARTIAL`. A deadline, and a kill from outside, give a `PARTIAL` report and exit code 1. `maxon profile report --data=<file> <exe>` is new: it reports from the profile that a program took of itself. `build --emit-map` writes the map of an executable's code for an external profiler (#417).
- **maxon's diagnostic and measurement options of `build`.** `--timings`, `--metrics=<file>`, `--trace=<file>`, `--emit-ir`, `--emit-ir-function=<symbol>` (one symbol each and repeatable, where maxon took a comma-separated list, since the symbol of a generic instance holds a comma), `--reverse-modules`, `--reverse-settle`, `--count-allocations`, `--poison-freed`, `--async-trace` and `--log=` exist, and so does `MAXON_SOURCE_ORDER=reversed`, which reverses each module's files and top-level declarations as the parse reads them, not its text before the parse, so it refuses no line where maxon refused a top-level line it could not place; `--log=` is a flag of `build` alone (`run --log=` is refused, where maxon took it on every command), and its one category is `build`, since a category exists only while something writes to it and the build's own line is the one writer (`maxon-bin/driver/log.maxon`, `maxon-bin/driver/buildrecord.maxon`); `--census-by-tag` and `--allocations-by-tag` are one heap profile, `build --heap-profile` read by `maxon heap run|report` (its views `peak` and `allocated`; CLI_REFERENCE.md), whose tag is the stack that allocated a box, never a compile phase or a type; `HeapStats.allocationsTagged`, `HeapStats.bytesTagged` and `HeapBucketIndex`, which read the old tags, have no counterpart (#418).
- **`wasm32-wasi` is written by the compiler alone, and what it lacks is refused by entry.** maxon built the core module and then ran the external `wasm-tools` (`component embed` and `component new`) to make the component, so a build needed that tool and a missing one was its own error (`E6005`). Here `wasm_emit.maxon`, `wasm_link.maxon` and `wasm_component.maxon` (with `wasm_binary.maxon`) write the core module and the whole component, with no tool at build time and none in the release; the envelope around the module is the bytes the tool writes for the same imports, but for its custom sections (`backend/wasm.maxtest` holds its structure). `corpus` and `spec-test` use [Wasmtime](CLI_REFERENCE.md#targets) to run a component. A construct or a call of the program's own code that lowers to a runtime entry the target has no function for (files, directories, standard input, process identity, `Subprocess`, sockets, threads, `async`, `spawn`, services, and the `__Builtins` calls of the processor's own AES, SHA and ChaCha20 routines, which WebAssembly has no instructions for: the library's `Aes`, `AesGcm`, `Digest` and `ChaCha20` take their software code there) is refused with `E3104` that names this compiler's entry by its symbol (the `symbol` column of `maxon-bin/ir/runtime_entries.tsv`), where maxon named the entry of its own runtime (`__proc_pid`, `__con_read_stdin`), and a `Subprocess` is refused by the same code as the rest, where maxon had a code of its own for it (`E3074`). `--coverage`, `--heap-profile`, `--debugstream`, `--emit-map` and `--fast-preemption` are refused on the command line for the target (a component has no sidecar, no segment to share, no symbol map and no preemption), as `--debugstream` was. **A `wasm32-wasi` panic prints no frame trace.** maxon's wasm panic printed the frames each function recorded on entry (`StdToWasm.appendPanicRuntime`) and, for a function with an inline site, the site's chain; here a panic on every target prints `panic at <file>:<line>: <message>` and exits with 2, and a trap that is no panic ends as wasmtime reports it, with the component's path in the report replaced by `<module>` by the runner. The target is held to a passed list of its own (`specs/passed.wasm32-wasi.txt`, the rows of the cases it runs), not to `specs/passed.txt`.
- **`spec-test`'s pool, batching and re-mint flags have no counterpart.** maxon's `spec-test` took `--worker-persistent` and `--run-dir=<dir>`, unlisted, as the private protocol between it and the pool of worker processes it kept. This `spec-test` compiles and runs every test from its own process (see "Tests" in COMPILER.md) and keeps no such pool, so there is nothing for them to name, and neither is a flag here. Nor is `--workers=<n>`: `MAXON_MAX_PROCS` sets the width of the run and `--executables=N` bounds how many executables stand at once. `--batch=on|off` is not a flag, since each test is compiled alone. `--update-required` is not a flag: a `TargetIr` pin is skipped by name, an error pin is re-minted with `--update-errors`, and a trace is written by hand. `--result-json=<file>` is not a flag: `--save-results=` and `--replay-results=` keep and replay a run, and `--list --json` prints the tests.
- **`fmt` takes a path.** maxon's `fmt` with no path formatted the working directory in place. `maxon fmt` with no path prints its usage and exits 1, because a command that rewrites files in place names what it rewrites (`maxon fmt .`), as `fix` does.
- **`lint` takes one path or target word, and no `--target` or `--output`.** maxon's `lint` also took `--target`, `--output` and several paths. `--target` is not taken, since `lint` gives one verdict that holds across every target that `fix` checks. `--output` is not taken, since `lint` makes no code (`maxon lint`, then `maxon build --output=`). Several paths are refused, since a lint reads one source root. The cases of the options this `lint` lacks are listed under "maxon's corpora of its driver's commands, and `ir-specs/`" below.
- **`debug --classify` is not taken.** maxon's `maxon debug --classify=[arm64:]<hex>` classified instruction bytes: a door onto the classifier that read no program. The classifier is tested where it lives, in `maxon-bin/debugger/isa.maxon`'s own tests.
- **How a build places its output.** A build stages its set of files in an entry of its own process in `.staging-<hex>/` and renames each into place, moving aside a file the rename cannot replace, as maxon's does (see "How a build places its output" in CLI_REFERENCE.md), but takes no tree lock (`.maxon-tree.lock`, exit code 2 when held): every `build` of one output holds that output's lock, `.staging-<hex>/lock`, which stays with the staging directory, and a later build removes only the entries of processes that have ended. A compiler building into its own slot moves its running image aside as any held output, never to `maxon.previous`; the seed is the recovery. A compile that fails leaves the earlier output in place, where maxon's moved it out. The output's read-only mark refuses no build. `E6002` keeps maxon's name, `binaryOutputNotReplaceable`, and names the step the system refused. The MCP server's `build` tool takes `rebuild`, and there is no rebuild tool. Nor does a `test`, `corpus` or `fuzz` run take a lock against a build of the compiler: it copies the compiler once into its scratch directory, and its children run that copy, as Go's tests run `testgo` (#419).
- **A declaration's members are not counted in 16 bits.** maxon numbers the members of a declaration in 16 bits and refuses a 65,536th field, enum case, union payload, interface requirement or tuple item, and an interface that inherits past 65,535 slots. Here a member is numbered by a `Count`, so a declaration has no limit on its members below the compiler's own representation, and a member named by its name is found through one roster of its declaration's names (`ast.MemberRoster`), so the compile grows with a declaration's width as it does with its count. maxon's `build` cases of those refusals, its case of a function split past 65,536 times by the register allocator, and its ladders of declaration size and member lookup are carried as the opposite: the `build-a-*-compiles-and-runs` manual command tests of `tests/servers/cli` build a struct of 65,536 fields, a tuple of 65,536 items, a union case of 65,536 payloads, an enum of 65,536 cases, an enum case backed by 80,000 entries, an interface of 65,536 requirements, an interface inheriting past 65,535 slots and a function of 95,200 values 80 live at once, and read the last member, and the ladders are the width knobs of `gate scale` (`wideStruct`, `wideEnum`, `wideUnionCase`, `wideInterface` and `wideTuple`; see "Tests" in COMPILER.md). The register allocator's split count, which maxon's case read from its log, is not carried: this compiler's spiller has none.
- **maxon's corpora of its driver's commands, and `ir-specs/`.** The gate carries the project-manifest, `run`, and `test` cases that apply as `tests/modules` cases (see "Modules" in COMPILER.md), and the cases of maxon's spec-test harness corpora `gates/`, `fedRuns/` and `refusals/` as the `spec-test-*` cases of `tests/servers/cli` and the `the-library-fed-child-run-*` programs of `tests/run`, and the `execute`, `define` and `targets` corpora as the `execute-*`, `define-*`, `targets-table-*` and `build-with-an-unknown-target-is-refused-listing-the-targets` command tests of `tests/servers/cli`, and the command-line, help and reference, `init` and `run` cases of the `cli` corpus as the `command-line-*`, `help-*`, `init-*`, `run-*`, `qualify-*`, `mcp-*`, `execute-wordless-*` and `cli-reference-*` command tests of `tests/servers/cli`, and the `lint` cases as its `lint-*` and `lint-fix-*` tests, and the `cache` and `upgrade` cases of the `cli` corpus as its `cache-*` and `upgrade-*` command tests, and the `execute` cases of the cache root as `execute-over-a-cache-root-that-cannot-be-made-runs-the-program-and-makes-no-root`, and the cases of the `testCommand` corpus and the `test-*` cases of the `cli` corpus as its `test-*` command tests, and the hash-pin cases of `spec-test-*` as its `spec-test-*` ones, and the determinism cases of the `parallelCompile` corpus and of the `cli` corpus (#421) as its `build-at-one-worker-and-at-every-worker-*`, `build-under-one-processor-lays-its-tasks-on-one-lane`, `build-twice-at-one-worker-makes-the-same-allocations`, `build-under-three-hash-seeds-and-each-tier-*`, `build-under-three-hash-seeds-and-at-one-worker-writes-the-same-cache-entries`, `build-by-one-compiler-installed-in-two-directories-*`, `build-of-one-program-from-two-working-directories-and-two-spellings-*`, `build-reports-its-diagnostics-in-source-order-under-either-source-order` and `execute-of-a-program-built-without-hash-env-draws-a-new-hash-seed-each-run` command tests (see "Pipeline" in COMPILER.md), and its other `build-*` cases (#421) as the `build-*` command tests of `tests/servers/cli` (`wasm-build-without-tools-is-an-error-not-a-panic` as `build-for-wasm32-wasi-needs-no-tool-beside-the-compiler`: the compiler writes the whole component and runs no tool, so a compiler installed beside its library with no `vendor/` builds one, where maxon refused a build that found no `wasm-tools`), an output spelled as the host spells paths and a build record that holds the words of the library that decided its reach (see "Build cache" in COMPILER.md), and the `library-cache-*` cases of the `cli` corpus of a damaged entry, of an entry written under another schema and of an entry per target (#421) as the `driver/cache.maxtest` cases `a build over a cache whose entries, checked states and summaries changed on disk writes the cold executable and replaces each of them`, `a file of each kind of the build cache written under another format is a miss that the next build replaces` and `two builds that differ only in their target keep an entry each of every module and the runtime, and one names index`, the `driver/libindex.maxtest` case `a names index whose word changed on disk is scanned again, gives the words of the library and is written whole` and the `build-over-a-cache-whose-files-changed-on-disk-compiles-what-it-cannot-trust-and-writes-the-cold-executable` command test (see "Build cache" in COMPILER.md), and the `library-cache-*` cases of the `cli` corpus in which one program ran on a cache another program filled (#421) as the `build-of-programs-that-declare-the-librarys-names-on-one-cache-writes-what-each-writes-cold` command test, which builds a program that declares the library's names and one that reaches those modules on one cache in either order, each held to what it writes on the other order's cache and to one compile of its program (a build that its errors refuse keeps the runtime's entry and no module's, a program that declares the library's names takes the entries of the library's modules another program kept, where maxon swept the library cold for it, a `clone` in an extension of an interface is refused with `E3006`, and `int`'s `Stringable` is the core library's conformance, so an extension that declares it again is `E3941`), its case of the sweep of a link as `build-whose-trim-is-due-deletes-a-stale-link-of-another-layout-and-not-what-it-names` (no compile sweeps a layout for being another's: the trim a build does once a day deletes what is unused for five days, wherever it lies), its cases of a second build as `gate cache` and the `driver/cache.maxtest` case `a build after a touch of one module lowers that module alone, whatever the build before it compiled anew`, of an abandoned seed file as `cache-trim-deletes-the-stale-files-of-the-cache-root-and-counts-them` and of two cold compiles under one seed pin as `build-under-three-hash-seeds-and-at-one-worker-writes-the-same-cache-entries`, and the `execute` case of an edit of a Unicode table as `build-after-an-edit-of-a-library-or-runtime-file-it-read-compiles` (the tables are runtime source), and the `scratch-name-*` cases of the `cli` corpus (#421) as the `stdlib/system/pidspace/PidSpace.maxtest` cases `two systems that name one namespace are two pid spaces` and `a name of this space is judged only where its owner is spelled as the space spells an id` (its round trip held by that file's earlier cases, and the cache half of its stale stranger by `cache-trim-deletes-the-stale-files-of-the-cache-root-and-counts-them`; see "Build cache" in COMPILER.md) and the `debugger/stream.maxtest` cases `the segment of the largest serial is published under a name of 31 bytes that carries the pid space and this process id` and, on Linux and macOS, `a segment that an ended process of this id left is withdrawn and published again` (see "The monitor" in internals/debug-stream.md), and the `build-*` cases of the `cli` corpus that refused a runtime file by name and read a library named through a link once (#421) as the `build-of-a-path-in-the-library-runtime-or-scriptlib-is-refused-naming-the-tier` command test, beside `check-of-a-path-in-a-tier-checks-the-tier` and `build-of-a-program-whose-root-holds-the-compilers-library-is-refused-naming-the-tier` (see "Which project a path is in" in CLI_REFERENCE.md), and all 26 cases of the `examples` corpus (including `homepage-hero` through `examples/homepage-hero.maxon`) as the `execute-example-*`, `execute-benchmark-*` and `execute-document-program-*` command tests of `tests/servers/cli`, along with the middle-end and runtime IR properties of all 46 `ir-specs/` files in `tests/ir/` and `tests/runtime/`. The remaining corpora live beside the surfaces they test: `fmt` in `maxon-bin/syntax/layout.maxtest`, `maxon-bin/syntax/format.maxtest`, and the `fmt-*` tests of `tests/servers/cli/`; `docs` in `maxon-bin/driver/stdlibreference.maxtest` and the gate's `docs/*.md` sample checks; `consoleWrite` in `tests/run/` and `specs/`; `emittedRuntime` in `maxon-bin/driver/emittedruntime.maxtest` (scheduler/profiler stripping and `loadAcquire`/`storeRelease` lowering of `shmReadWord`, `shmWriteWord`, `dsReserve`, `dsCommit`, `runqSteal`, and the five published scheduler words `schedMainEndedOffset`, `schedLastTakeOffset`, `schedTakeUntilOffset`, `schedEventWaitersOffset`, and `procTimerNextOffset` across the `ast.knownTargets()` that have a scheduler, which is every one but wasm32-wasi, whose runtime is held to start none), `maxon-bin/backend/arm64.maxtest` (`Ldar`/`Stlr` lowering and encoding), `maxon-bin/driver/poison.maxtest`, `maxon-bin/driver/asynctrace.maxtest`, `tests/runtime/an-exception-whose-dispatch-passes-the-low-end-of-a-green-thread-s-stack-ends-the-process-with-its-own-text.maxon`, `tests/run/the-library-fed-child-run-whose-child-leaves-a-process-holding-its-pipes-ends-at-its-end.maxon`, and `execute-a-pinned-green-thread-runs-while-another-sits-in-a-blocking-syscall` of `tests/servers/cli/`; `debug` in the `debug-*` tests of `tests/servers/cli/` (including `debug-detach-lets-the-program-finish-and-refuses-live-commands`, which also checks attachable-copy removal on detach, and `debug-refuses-a-foreign-target-and-a-foreign-sidecar`, and `debug-refuses-a-wasm32-wasi-component-as-an-executable-with-no-debug-info` for `debug-refuses-wasm`: a wasm build writes no sidecar, so a component is refused as any executable with none, where maxon's refusal named `wasm32-wasi`), `monitor-streams-log-and-sched-events-and-does-not-wait-for-a-process-holding-output` of `tests/servers/cli/`, and `maxon-bin/debugger/*.maxtest`; `buildManifest` in `maxon-bin/projectfile/resolution.maxtest` (roster, delegation, runner exits, malformed description fields, and `topLevelDepth` so a type's exported method is not offered as a target), `tests/modules/`, and `build-of-a-project-file-honours-debug-info-second-stage-and-compiler-env` of `tests/servers/cli/`; `test-fixtures` inline through `tests/servers/harness/` (`TreeCase` / `CommandCase`) under `tests/servers/cli/` rather than separate fixture directories; `warmRebuild` in `gate cache`, `maxon-bin/driver/cache.maxtest`, `--verify-cache`, and `--verify-reads`; `ladders` in `gate scale` (`tools/gate/scale/`) and the manual `build-a-*-compiles-and-runs` tests of `tests/servers/cli/`; `lsp` in `tests/servers/lsp/` and `maxon-bin/lsp/*.maxtest`; `mcp` in `tests/servers/mcp/` (with per-case dispositions in `tests/servers/mcp/NOTES.md`); `dap` in `tests/servers/dap/` and `maxon-bin/driver/dap.maxtest`; `profile` in `tests/servers/profile/` and `profile-usage-names-every-option` of `tests/servers/cli/`; `coverage` in `tests/coverage/` and `maxon-bin/driver/coverage.maxtest`; `support` in `tests/support/` and `tests/servers/harness/`; the remaining `cli` cases in `maxon-bin/driver/errorpathdrops.maxtest` (all eight `error-path-drops-grow-linearly-with-*` shapes over every `ast.knownTargets()`), `maxon-bin/syntax/lexer.maxtest` (raw UTF-8 surrogates and malformed sequences in character and string literals), and `help-of-build-lists-its-trace-and-debug-stream-options` (including `--async-trace`), `build-compiles-and-runs-a-program-whose-only-faults-are-lint-findings` (`build` and `execute`), `build-a-record-layout-guard-fails-when-the-record-grows`, and `execute-an-error-logged-before-a-refused-os-allocation-is-written` of `tests/servers/cli/`; and the VS Code unit and integration suites in `vscode-extension/`. Not carried: the cases of `ir-specs/` whose claims are visible only in machine code, register allocation, loop-anchored `E5001` diagnostics, or linked `.rdata`/`.data` sections (or wait for called-once / non-leaf throwing-helper (`tests/ir/a-throwing-leaf-called-with-try-otherwise-is-inlined.maxon` pins throwing leaf inlining) / multi-call-wrapper inlining, inline `push` / cursor fast-path expansion, variable-count rotate recognition, 16- and 32-bit array packing, local constant array promotion, unlimited-size co-allocated fixed arrays, inlined escaping slab creation, runtime scheduler/lock/copy-width optimizations, `// expect-ir:` on `tests/library/`, or unpinned socket/subprocess runtime tests), and the harness cases over `TargetIr`, `RequiredFunctions`, `RequiredData` and `RequiredRdata` pins, which this compiler's spec runner does not read (see "Pinning emitted code" in SPECS.md), among them the `spec-test` case that names the run pins of a case whose IR pin differs; the `lint` cases of `--output` (a lint writes no executable), of `--target` (a lint gives the verdict of every target `fix` checks the program for, so no host and no option picks one) and of the breaking-changes record (a lint writes no build cache); the `lint --fix` cases of the style rules (see "It checks only the rules that the generated code depends on"); the `spec-test` harness case over `--async-trace` id renumbering (`spec-test`'s `checkStderr` performs no `#N` green-thread ID renumbering, `AsyncTrace` specs pin exact `g=N` IDs under `procs: 1` and `preempt: off`, and `--async-trace` is pinned by `maxon-bin/driver/asynctrace.maxtest` and `monitor-streams-log-and-sched-events-and-does-not-wait-for-a-process-holding-output` of `tests/servers/cli/`); the `emittedRuntime` slab-census, relist-race, static `Security.framework`, and old cown/runner layout cases (this runtime's custom per-thread size-class and page heap in `runtime/heap.maxon` and `runtime/pages.maxon` has no spans, no raw-row mcache, and no by-tag slab census — `build --heap-profile` tags by allocation stack; every macOS image links `libSystem` alone and opens `Security.framework` and `CoreFoundation.framework` dynamically via `dlopen`/`dlsym` when verifying a TLS chain; and runtime functions are uniformly non-preemptible via `ast.preemptibleFunction`, pinned by `tests/runtime/stack-switch.maxon`); the `debug` `debugserver`-stub cases (macOS debugging uses Mach directly); the `buildManifest` `.maxon-tree.lock` cases (builds lock `.staging-<hex>/lock` per output instead); the `cli` `wasm-*` cases of the size of the module that a build reports (`build` reports `Compiled -> <path>` alone, at every target, and no size of code), of the frame record that a wasm function pushes for a panic's trace (a `wasm32-wasi` panic prints no trace and a function's frame in the module holds its slots alone, which `wasm a loop is a dispatcher on the block to go to, and its slots are a frame of the shadow stack` and `wasm the body of a function of one block is its instructions, with the result after its two words` of `maxon-bin/backend/wasm.maxtest` pin by the bytes of a function with a frame and of one without) and of the stores of a fixed array whose value the engine computes once (a register of the module is a local, so no wasm target); `plans/unused-methods.md` (`maxon lint` audits top-level declarations) and `scripts/lsp_smoke.py` (`tests/servers/lsp/` drives `maxon lsp` end to end); the `cache` cases of several roots (the cache has one root), of a library cache, a debug session's builds, a staged MCP snippet and a lock's claim file (the cache holds none of them: the MCP server stages in its own scratch directory, and a build's lock is its output's, with no claim file); the `execute` cases of a cache root that falls through to the next or of none that can be made (`execute` takes no build cache, so it neither falls through nor refuses); the `execute` cases of an output slot cache and the `define` case of `verify-recheck` (`execute` builds an executable of its own in the temporary area and deletes it, so it has no slot cache, and no in-process re-check reports a define twice); the `parallelCompile` cases of the worker pools (the backend's, the front end's and the Std fan-out's, the front end's copies and its adoption of one worker), of a stored library hash seed, of stalled service tails and the lock heartbeat, of a lint's independence, of the contests across kinds and of the stdlib link, and the three reversed-source-order layout cases (this compiler runs one task graph, keeps no library cache and no stored seed, writes no image or cache from a lint, and reverses declarations rather than text); and the two `execute` cases of the `__<Name>` respelling (see "A library type a program declares again is not respelled"); the `build-*` cases of a header (`build` prints none), of a wasm target (there is none), of a survey of the functions whose address is taken (none is made) and of the lock of an ended holder (the system releases a lock with its process); and of the `scratch-name-*` cases, their fixture, the target-triple half of the host's identity (`Target.name()` is the one spelling), the stem half of the round trip, the temporary-folder half of the stale stranger (an entry no predicate of this pid space can judge may be another space's live entry, so age never removes it), `mints-distinct-names` (there is one entry per prefix and process, and a tail is its maker's own) and `older-parsers-cannot-claim-it` (no released compiler judges a name this one makes); of the `library-cache-*` cases, the one of an entry holding a number out of its range (a compile loads the contents of a file of the cache only once their digest holds, so such contents were written by a faulty compiler, which a compile that loads them stops on) and the half of a stored hash seed (the digests of the cache are not seeded, so there is none); and the seven `build-naming-*` cases of the `cli` corpus that named a library, runtime or other file beside a program (a build takes one source root, and a path in a tier is refused under every spelling).
- **maxon-bin's own developer commands have no counterpart.** The commands maxon-bin has for working on the compiler are not
  carried; the ground each covers is covered here by the gate or by another command, or needs no cover. `check-stdlib`:
  `check stdlib --codegen --verify-ir --target=<target>` carries every library function through code generation, and the gate runs it
  with `--tests` for each of the four native targets (`stdlib compiles for <target>`, which a landing runs too when it changes the library), so
  the library's files of tests go through it too (see "Tests" in COMPILER.md). `check-scriptlib`:
  `check scriptlib`, a path word of `check` as `check stdlib` and `check runtime` are, with `--codegen` as `check-stdlib`'s (see "scriptlib and
  `check-scriptlib`"). `stage-library-tier`: `spec-test` stages a test's library or
  runtime section in a copy of that tier of its own, and a `tier: stdlib` test in the library tier (see "Tests" in COMPILER.md).
  `verify-warm-rebuild`: the gate's build-cache step (`gate cache`) holds a cached build to an uncached one, `--verify-cache`
  holds each module to its cache entry, `--verify-reads` (in `check maxon-bin`) the reads of each stage, and `compiler reproduces
  itself` holds C2 and C3 to the same bytes; its checks of maxon-bin's parse store and in-process memos have nothing here to
  test. `verify-recheck`: it tests the in-process re-check of maxon's language server; here a `check` is a fresh
  process with the build cache as its only memory, and the language server's own re-check (the store of
  `maxon lsp`, see "The language server" in COMPILER.md) is held to `maxon check` by the cases of `tests/servers/lsp`. maxon's lint of
  its own compiler is here the gate's step `lint <tree>` of each first-party tree it compiles (`tools/gate/suites/trees.maxon`; "Tests" in COMPILER.md). `scale-test`: `gate scale` is its counterpart, a command
  of the gate and not of the compiler, with no MCP tool: it builds a ladder of generated programs and holds the growth of the
  allocations made to linear (see "Tests" in COMPILER.md), and `gate selftime` times the build of `maxon-bin/`.
- **`#elseif` adds an arm to an `#if`.** maxon has `#if`, `#else` and `#endif` alone; here `#elseif condition` stands between
  an `#if` and its `#else` or `#endif`, and the arm compiled is the first whose condition holds ("Conditional compilation and
  tests" in SUBSET.md).
- **A directive stands at the indent of the code around it, and every branch parses.** maxon writes a directive at the
  first column whatever the depth of the code it stands among, and reads nothing of a branch the target leaves out; here a
  directive starts its line and a branch is indented ("Conditional compilation and tests"), and `fmt` lays out
  every branch and a branch that does not parse (a call it leaves open) is refused by `fmt`, and by the conversion, which
  lays a program out through it. The conversion writes maxon's directives at the indent of the code they stand among.
- **A single-quoted string ends at its line.** maxon reads a `'...'` literal across a line break and keeps the newline in
  its text; here a string of either quote that its line ends is `E1002` (see "Source text" in SUBSET.md), and a newline in a string is
  written `\n`.
- **The use of an interface that a syntax error abandoned is a consequence of that error.** An interface whose declaration
  its parse abandoned is a declaration an error refused, so a use of it, a `where` clause's among them, is not reported
  again (see "Pipeline" in COMPILER.md), where maxon adds an `E2015` at the use for a constraint interface that does not resolve.
- **A duplicate is recovered from, so the errors that follow it are reported too.** A failed declaration is marked, not
  fatal (see "Pipeline" in COMPILER.md): a declaration whose name another took first is refused with it (`E3006`, at maxon's place) and
  the check goes on past it, so the program's other errors are reported beside it, where maxon stops at the duplicate.
- Where maxon's place for a diagnostic is not the offending token (past the end of the line, the start of the line, or another
  operand, for one form only), this compiler reports it at the token: an input that ends after `function` (`E2010`), a tuple
  assignment whose element count differs (`E3005`), a function value put into an element of a tuple (`E3005`), and a name that
  another file of the module calls and does not declare (`E2004`).
- An array's `.managed` is the array itself seen as a `__ManagedMemory`, owned as the array is: binding it or passing it to a
  `consumes` parameter moves the array, and a borrowed array lends its buffer only to a borrow. Maxon's is a second counted
  reference to the array's buffer, which a program may keep. Each door of the raw surface that a body goes through is `E3185`,
  where maxon reports the first of a body only. In a method of an extension of `Array`, or in a closure in one, the bare name
  `managed` reads the same view as `self.managed` does, and a promise's `inner` in a method of an extension of `Promise` the same as
  `self.inner`: one rule decides which members of the receiver's type a read names, whichever way it is written, and a
  declaration of the module with that name outranks the view. A module outside the library tiers meets `E3185` at either.
- **Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided**,
  because its safety rests on run-time reference counts and shared buffers that this compiler's ownership model replaced.
  `__ManagedMemory with T` is the array's primitive here, as in maxon, where `Array with T` and `__ManagedMemory with T` are one
  instance: the array is its buffer, uniquely owned, and `xs.managed` is the array seen as one. The public members of the
  library over it are maxon's own code written over `self.managed`, which the converter keeps as maxon wrote it, and a new
  capability of arrays enters as a row of the buffer, checked (a bounds failure throws `__ManagedMemoryError`, through the one
  bounds check the array's reads make) and typed, before it is any member of `Array`. A
  `__ManagedMemory with T` has `length`, `capacity`, `get`, `set`, `swap`, `append`, `remove`, `clear`, `slice`, `grow`,
  `setLength`, `elementSize` and `createCursor`, each the array operation that does the same, taking the argument after the first bare or labelled as maxon's roster does
  (`set(i, v)`, `set(i, value: v)`; a built-in's `name?` parameter in the table), with these differences: `set` is bounded by the length where
  maxon's is by the capacity, `slice` is a copy where maxon's is a zero-copy view of its parent, `grow` is `reserve`, which
  changes nothing a program sees, `create(n)` gives a capacity of exactly n, as Go's `make` does, where maxon raises one
  below 4 to 4, `setLength` is `resize`, and `elementSize()` is the stride of the buffer: the 1, 2, 4 or 8 bytes of a number's, a `bool`'s
  or an enum's type, 16 for a `String`, the padded bytes of a record held in place, and a word for an element held by its
  address. It differs from `sizeof` for a `String`, for an element held by its address and for `ExitCode`, and is never
  maxon's negative bit width, since no element is bit-packed. Not provided, because no model-sound operation does the same
  (each is a row of the table of the members not provided, which refuses a call of it as `E2015`, or `E2073` for a static, naming
  what to write instead):
  `setByte` (it writes a buffer under another type than its element's), `fill` (maxon's window write under `refill` and
  `growFilled`, which are built in here and take one length), `byteAt` of a buffer whose element is not a byte
  (it reads one under another type; of a managed element, whose bytes are an address, it is maxon's `E3110`, as maxon refuses
  it too), a `__ManagedMemory` of no element type, `fromCString`, `toCString` and `makeCharFromBytes` (a `String` has `cstr()` and `String.fromCString` instead, and a `Character` is no buffer),
  `shiftLeft` and `shiftRight`, `__ManagedList` and its nodes (a node carries its list by a reference count, where a `SlotKey`
  is an index into a list that the caller names), and the four contracts of a counted
  buffer: `.managed` is a second counted reference that a program may keep, a slice is a view of its parent, a write to a
  shared buffer detaches it, and `Array.init(buffer)` adopts a buffer that other names still hold. A use of one of these is an error that
  names `__Managed...` something that is not provided (a `__ManagedMemory.create` that neither its call nor where its result
  goes types, `E3162`, is maxon's buffer of no element type); a program that uses a mapped operation as a tool runs. The handle types of the raw surface that the library
  needs (`__ManagedFile`, `__ManagedFileLock`, `__ManagedSocket`, `__ManagedDirectory`, `__ManagedPages`, `__ManagedHandle`,
  `__ManagedPin` and the rest of the `library` rows of `maxon-bin/ast/builtins_types.tsv`, some the old compiler's and some this compiler's own) are declared by the library for
  its own tiers alone, each with the calls the library makes (`__ManagedDirectory` the one `resolve`, which `FilePath.resolvedPhysically`
  makes; `__ManagedFile` has `readAppending` and `readAppendingAt` where maxon's has `read(managed, size)`), and a program that names one
  is refused (`E3185`), with the type that replaces it.
- **A shift past the width overflows.** `shl` of a value whose result is past the range of its type fails with `overflow`,
  as `+` does (see "Checked arithmetic" in SUBSET.md), so `7 shl n` with an `n` of 65 is a failure a `try` handles, where
  maxon's gives 0. Between two integer constants the exact result must fit between `i64.min` and `u64.max`
  (`E3005`). A `bits(n)` pattern drops the high bits. A shift is also done in its left operand's type: `b shl 10` of a
  `Byte` 200 is past `Byte` and fails, where maxon's computes it in the 64-bit word and checks only the value's
  destination. A wider destination does not make one operation wider, so a program that means the wider shift widens the
  operand (`(b as Count) shl 10`).
- **Arithmetic that can fail needs a proof or a `try`** (see "Checked arithmetic" in SUBSET.md). An operation whose range analysis
  cannot prove it in range (an overflow, a division by zero, an access out of bounds, a cast that loses the value) is a compile
  error until a condition rules the failure out or a `try` handles it, where maxon traps at run time; so a program that maxon
  runs to its trap is refused here, and this compiler asks for the proof before what maxon reports at another place.
- **An interface whose requirement names `Self`, or is static, is a bound only** (see "Interface values" in SUBSET.md, "Which
  interfaces"): it constrains a type parameter and is never the type of a value (`E3905`), where maxon holds such a value
  and checks the requirement at the call.
- **A destructor ends its receiver when it returns.** A method whose receiver is `destructs self` (maxon's `consuming self`
  with a `destruct self` statement) ends `self` where its body ends (see "Ownership" in SUBSET.md: Destructors), and there is no
  `destruct self` statement that ends it sooner; the conversion drops maxon's statement.
- **Signed arithmetic does not wrap.** `+`, `-`, `*`, `/` and unary `-` whose result is past the range of its type fail with
  `overflow` at the full word too, so `try a + b otherwise` of `int(i64.min to i64.max)` values handles `i64.max + 1`, where
  maxon's wraps it to `i64.min` as the instruction does. So is a cast between a signed and an unsigned integer type: `as`
  checks the value and fails with `overflow` outside the target (`u64.max as Integer`), where maxon's reinterprets the bits.
  An overflow is such a failure
  wherever it happens, so `try (i64.min / -1) otherwise 77` gives 77, where maxon's overflow is no throw and panics past the
  `try`.
- **An interpolation of a built-in type is written by the compiler, not by a `toString`.** `int`, `float`, `bool` and `String` implement
  `Stringable` in the library (`stdlib/core/PrimitiveExtensions.maxon`, `String.maxon`), so a type parameter bounded by it may be given one, and `bool`
  is `Equatable`; `Character` has no `toString`, and so is not `Stringable`.
  The interpolation `"{x}"`, with its format specifiers, is the one way to make the String of a value, and the compiler writes each
  built-in type itself, from the value's own type (an unsigned 64-bit value as its unsigned digits), measured and put in the one
  buffer of the interpolation with no String of its own, so the library's `toString` of those types is what a written call and an
  interface value run. An enum and a union are written by the compiler too, whatever `toString` they declare. A type parameter's
  value calls the `toString` that its bound gives at each of these types too, but for the library's own, whose text the compiler
  writes with the specifier; an interface value calls the one in its table.
  The converter writes maxon's `x.toString()` as `"{x}"`. A type of the program that has a `toString()` giving a String is interpolated
  by calling it, and may still be called. `FilePath` has no `toString` and is not `Stringable`, where maxon's is: its text is
  its field `path`, read as `"{p.path}"`.
- **HeapStats reads only what the heap counts.** this compiler's heap is Go's page heap with per-thread size classes
  (`runtime/heap.maxon`, `runtime/pages.maxon`), so maxon's slab, census and raw-allocation figures have no counterpart:
  `HeapStats` (module `heap`) gives the allocations made, freed and live and their bytes, for the calling green thread and the
  process: each heap counts what is allocated on it with a plain add, a green thread's figures are what its heaps counted while
  it ran (kept at each switch, as its CPU clock is), and the process's are the heaps' sum; and `scavenge()`, a release
  of every free page of the page heap. The runtime's own records, which the program never allocated, are left out of the counts as maxon's
  behaviour slab is (its scaffolding): a behaviour's record (the record of a message), a posted record, a timer's record, a
  socket's, a watch of a service's end, awaitAny's selector, a service's pending words, a system call's scratch that a switch of
  threads may free elsewhere (Linux's clock timespec) and the records of a thread's start (macOS's pthread attributes). Each is
  allocated and freed through the heap's uncounted doors (`allocUncounted`, `allocUncountedUnzeroed`, `freeUncounted`), since such a record is freed by
  whichever thread lets it go last, and a count of it would land in the process total inside another thread's window by
  chance; only the leak check of `--count-allocations`, which counts live slots, holds it. A buffer that grows counts one
  allocation of its new size and one free of the box it leaves, whether the heap grows its run in place or moves it, so the
  counts are a function of the program's requests and never of where the heap placed them. `slab()`, `census(mode)`
  and the raw allocations are left out, with `HeapCensusMode`, `HeapBucketIndex`, `SlabUsage` and `SlabCensus` (`stdlib/system/heap/HeapStats.maxon`
  has graduated without them: it declares what this compiler's heap counts).
  The counts are the native heap's, which the optimizer's inlining and placement and the runtime's representation (an array's
  growth, a short string held in its two words, the size of a box) decide, so the interpreter answers none of them: a reading of
  any `HeapStats` figure halts an interpreted run with the reason `heapCounts` (exit 6), and a program of the corpus that reads
  one says `// native-only: heapCounts`. Run such a program as an executable (`maxon execute`).
- **A frame area allocates nothing.** An array that a function makes only to read and write, and lends no further than calls
  that leave it where it is, lives in the function's frame (see "The IR" in COMPILER.md, "Arrays made frame areas"), where maxon allocates its box once and frees
  it once; a program that counts that allocation through `HeapStats` reads 0 here, and the interpreter halts the reading with
  `heapCounts`, since whether an array is a frame area is the optimizer's decision. What a program computes is the same, and
  allocation counts are not part of what a program may rely on across compilers.

- `Directory.list`,
  `create`, `delete` and `currentPath` are built in over the runtime, not over `__ManagedDirectory`. `currentPath` throws
  `PathResolveError`, as Go's `os.Getwd` returns an error, where maxon's panics. `Directory.list` takes
  `endingIn:`, which maxon's lacks: the runtime leaves out an entry of another name before it makes the entry's string, so the
  search for a governing project file allocates the same whatever else the directories it climbs hold. `Json` was converted
  (`stdlib/text/json/Json.maxon`), with maxon's UTF-8 and UTF-16 helpers (`stdlib/text/json/utf8.maxon`, `stdlib/text/json/utf16.maxon`, in the same
  module, which read the surrogate constants of maxon's `Character.maxon`, declared by `stdlib/text/character`), and has graduated.
- An operand is never `if`, `let`, `var`, `throw`, `return`, `break` or `continue`, which Maxon reads there as the
  name of a parameter or a function (`return 1 + if(5)`): each starts a statement here, so it keeps that meaning at the
  start of every operand, and a free function named by one cannot be called. A bare read of `while`, `for`, `match` or
  `end`, which Maxon refuses with `E2015`, is the parser's syntax error here.
- **A short String hashes as its two words.** A String of 1 to 15 bytes, which holds them in its two words (see "The IR" in COMPILER.md), and
  so a Character, is hashed as one finish of maxon's fold over the two words (`hashShortFold` in `runtime/hashfold.maxon`,
  which the interpreter runs too, so a Map's order is the same in both), with no access to memory and no rebuilding of the
  words that maxon's fold loads; a longer String hashes as maxon's does. A short String's hash under the software tier is therefore not maxon's fold of
  its bytes, nor `Hasher.combineBytes` of a byte array of the same bytes; under the AES tier it is both (`aesHashShort`).
  A program sees it: on the software tier `"a".hash()` is not the `Hasher.combineBytes` fold of its bytes, where maxon's is;
  on the AES tier, and for a String of 16 bytes or more on either tier, it is.
- **An integer's and a float's `hash()` are seeded.** maxon's `int.hash()` and `float.hash()` are unseeded; here each
  is the fold of the value's 64 bits from the process's seed (`stdlib/core/PrimitiveExtensions.maxon`), so it differs
  between processes, as a `String`'s does.
- **A word folds in software on every tier.** maxon's AES tier hashes a word as a span of its 8 bytes; here a word (an `int`, a `float`, a `KeyedHasher`'s step) is folded by the library's software fold under either tier, which needs no memory and is faster than AES rounds for one word, so `Hasher.combine` of a word is the same on every tier. A span, and a String of any length, fold by the AES tier as maxon's do (a short String's block gathered from its two words, `aesHashShort`), so `String.hash` is maxon's under the AES tier, and differs from it only under the software tier (above).
- **The thread CPU clock leaves out the scheduler's work.** `Clock.threadCpuTicks()` is the green thread's clock, as maxon's
  is: it stands still while the green thread is switched out. It also stands still while the scheduler does its own work on
  the green thread's stack, which Go runs on the system stack: starting or waking a thread for a processor
  (`startThreadFor`, Go's startm, which a ready or a sleep may do) and taking a processor back after a blocking call whose
  processor the monitor took (`exitBlocking`'s slow path, Go's exitsyscall). maxon counts both, so a bracket across a sleep
  could count a clone of a thread, which under WSL on a loaded machine took up to 8 ms of the thread's CPU.
- **Static members follow Swift's rule.** An extension of a type, an enum, a union, a built-in generic type, `String`, `bool`,
  the integers, the floats or a built-in record may add a `static function` and a `static let`, and the body of an enum or a
  union may declare them, where maxon refuses a static function on an enum or a union and any binding in an extension
  (`E2015`). A static let in an extension of an interface is `E2015`: there would have to be one for each type that
  implements it. The old compiler has no `static var`, nor has this compiler (`E2010` where the `var` stands, as the old compiler's parser refuses it): one is state that every thread reaches, which Swift 6
  refuses too unless an actor isolates it.
- **A static let of a generic type whose value names its parameters is one for each instance.** this compiler compiles every
  generic per instance, so such a static let (`static let width = sizeof(T)`) is built for each instance it is read through,
  `CountBox.width` for `typealias CountBox = Box with Count`, and its bare read through `Box` is `E2056`; maxon keeps one
  static let for a generic type. One whose value names no parameter is one value, read through the type itself, as maxon's
  is.
- **A record of words is not a heap allocation where a function holds it.** A record whose every field is a word of nothing
  to drop or such a record, and which has no destructor, is held in place (see "The IR" in COMPILER.md): a literal, a
  `.clone()`, a local, a parameter, a result, an element of an array and a field of a record allocate nothing (an array
  keeps the words in its buffer, a record among its own), where maxon allocates every record that is not inline. A
  program that counts its allocations sees fewer: two back-to-back `HeapStats.thread()` readings, whose `HeapActivity` is
  such a record, count the same.
- **`Process.exit(code)` ends the process at once**, as Rust's `process::exit` and Go's `os.Exit` do: nothing is dropped,
  no other green thread or service finishes, and an executable that counts its boxes reports no leak; what was written to
  standard output and error is out, since every write reaches them unbuffered. On Linux the end, as main's return, waits until a
  process that is being started has executed its program, for a second at most. A statement that calls it ends its path as a
  `panic` does: code after it in its block is `E3071`, and a function that ends with it needs no return. The ordinary way to end
  a program is still to return from `main`, which ends the process at once, cutting off whatever else runs. maxon's
  library has none.
- **A function that never comes back is inferred from its whole body.** maxon infers it only of a body whose last
  statement is a `panic`, and a call of one ends its block only when written with a bare name. Here every path may end in
  a `panic`, a call of a built-in whose row says `diverges`, as `Process.exit` (which maxon's library has none of), or a call of another such function, of the module or of
  another, a call in any form ends its block, and such a call can be an `otherwise`'s value, where maxon has no spelling
  for a fallback that ends the process (see "Calls that never come back" in SUBSET.md).
- **A length lies below a buffer's real limit.** A count or a length that a built-in door gives (`count()`, `byteLength()`,
  a view's `count()`) is proven below 2^62, the count no buffer reaches, though its type stays maxon's `Count`
  (`int(0 to u64.max)`), so arithmetic on it that cannot pass that limit needs no `try` where maxon's needs one. The types
  are maxon's; only what the range analysis proves differs (see "Words of bytes" in SUBSET.md).
- **There is no identity operator.** maxon's `a is b` and `a is not b` are not in the grammar, so after an operand `is`
  is a syntax error (`E2010`). A value has one owner here, so whether two names stand for one object says nothing a
  program can use; compare the values instead (`==`, or the fields of a record).
- **A panic inside the library reports this library's file, line and message.** A panic raised by a function of the
  library names this library's file and line (`panic at Sha2.maxon:560: ...`), whose lines are not maxon's, since the
  library is converted, graduated and edited here, and its own message where its type is named otherwise (`Cell 'totals'
  is empty` for maxon's `Slot`); a bound that the compiler checks itself, a String's slice, panics with the runtime's
  message (`panic: string slice out of bounds`) where maxon's library names its precondition. The spec runner leaves the
  line number out of a panic line that names a file other than one of the test's own program (`withoutLibraryPanicLines`
  in `maxon-bin/dev/spec.maxon`), so a test whose report differs from maxon's only in that line passes.
- **maxon's `Slot` is `Cell`.** The library type that holds one value or none (`fill`, `replace`, `held`, `take`) is
  `Cell with T` (`stdlib/collections/cell`, converted from maxon's `Slot.maxon` and graduated), which holds its value in
  an array of none or one, as maxon's does, so the count is whether it is full and a value 0 is a value: `fill` and
  `replace` move a value in, `held()` lends it in place and `take` moves it out (panicking on an empty cell), so it holds
  a value of any type, as maxon's holds a unique one; the converter writes
  maxon's `Slot` as `Cell` where a program (a spec test's) names it, and keeps a program's own type of that name.
- **`ParseError` has the case `outOfRange`.** maxon's has `invalidFormat` alone, and answers it for a number past the range
  of an integer or of `f64.max` as well. Here a text that is a well-formed number the type cannot hold (a `Port`'s
  `"70000"`, an `int`'s `"9223372036854775808"`, a float's `"1e309"`) is `outOfRange`, and `invalidFormat` is a text that
  is not written as the type's values are, so a program tells the two apart.
- `try p.get(k).n = v` is this compiler's: a try before an assignment's target covers the call that lends the place and passes
  its failure on, where maxon has no place a call lends to be changed.
- maxon's `Process.isAlive(pid)` is not in the library: another process can take an id once its process has ended, so no answer
  about a bare id is exact. Whether a process has ended is asked of its handle, whose `hasEnded()` and `waitExit` answer it: the
  spawn's (`runDetached()` and `StreamingSubprocess.openProcess()` give the child's handle) or, for a process known only as text,
  the one that a `ProcessIdentity` opens. An identity is an id and the host's raw start key, text `<pid>@<start>`, read only from
  what holds the process (`ProcessHandle.identity()`, `ProcessEntry.identity()`); its `open()` is `notFound` exactly for an ended
  process, and its `hasEnded()` and `waitExit` ask for it.
- `Process.currentEnvironmentEntries()` and the rest of the environment functions are maxon's, and the interpreter runs them over
  the run's own table of variables, which starts with `PATH=/usr/bin` and `PWD=/work` on Linux and macOS and with
  `Path=C:\Windows\system32;C:\Windows` and `TMP=C:\Temp` on Windows, never with the host's own variables: a program that
  looks a program up by its bare name finds a directory of that `PATH` that the machine's image does not hold, and the
  run halts as `foreignProgram`, naming the program in it. A program that sets or reads its priority runs under the
  interpreter, which keeps one raw level for the machine's process (nice 0 on Linux and macOS, the normal class on Windows)
  and rules as an unprivileged process is ruled: a level is clamped to the host's range (Linux -20 to 19, macOS -20 to 20) and
  one below the process's own is refused as `notPermitted`, and on Windows each class `SetPriorityClass` takes is taken, realtime as
  the high class, and any other value is `refused`. `Process.namespace` names the machine's one pid space
  `maxon-interpreted`. A program that asks `Process.endDescendants` is `// native-only: hostProcesses` and halts there, since it
  would end the interpreter's descendants.
- `Process.hostname()` is this compiler's, an addition beyond the old compiler, which has no function for the machine's name: it gives the
  name as Go's `os.Hostname` finds it, and throws `HostnameError.unavailable` where the host gives none (see "The OS" in SUBSET.md). The
  interpreter gives `maxon-interpreted` on every host.
- `SlotMap with T` and `SlotKey with T` are this compiler's (`stdlib/collections/slotmap`), where the old compiler has no slot map: this compiler's
  replacement for pointers, a SlotMap of nodes that name each other by generational key.
- **`__ManagedList` and `__ManagedListNode` are not provided, for good.** maxon builds its `List` on them, a node that
  carries its list by a reference count; this compiler expresses a non-owning reference as the key of a SlotMap instead, so a
  linked structure is a SlotMap of nodes that name each other by key, and `List` is a library type of its own over an array.
- **`List with T` is a ring buffer over an array** (`stdlib/collections/list`, see "Primitives" in SUBSET.md), where maxon's is a doubly linked
  list over `__ManagedList`: it keeps maxon's API, but `get(i)` is O(1) where maxon walks to the node, and `insert(at, value:)`
  and `remove(at)` in the middle are O(n), moving the elements on the nearer side of the index, where maxon's walk to the
  node is O(n) and the link O(1). `get`, `first` and `last` lend the element (a copy is `.clone()`) where maxon's copy it
  out; `clear()` and `insert` need elements that can be dropped, and `dropEmpty()` ends an empty list of values with
  destructors.
- **The subprocess rows are maxon's `__Builtins.subprocess*`.** The rows
  (`runtime/spawn.maxon`, "Primitives": `__Builtins`) serve a spawn whose environment is this process's or a block of
  `NAME=VALUE` entries (`envInherit` 0, all of the child's environment, a block that is not one refused as Win32's 87), whose file
  to execute is an operand of its own beside the blob of the child's words, whose first is its `argv[0]`: the library passes the file
  its search found and the name as written, as Go's `Cmd.Path` and `Args[0]`, where maxon passes one command (a Windows batch file's
  command line begins with the file, since `cmd.exe` looks its first word up again, the working directory first; Go's does not), whose standard
  input is none (the null device), inherited, bytes or a file, whose output and error are discarded, inherited, collected (a byte
  past the limit ends the run with `outputTooLong`, and zero permits no byte) or a file (made or emptied), and whose flags are the hidden window (Windows only) and the new
  process group, and on Windows the traced child: the child is created with `DEBUG_ONLY_THIS_PROCESS`, so that the thread that
  started it is its debugger and receives its debug events (`DebugPort`, which waits for them on the machine that the thread's
  `MachinePin` holds, so that a program pins before its first wait and keeps to its machine from the spawn to the pin), as maxon's one
  translation of the flag word does for both spawn rows. On macOS the traced child's task is created suspended at its entry
  (`POSIX_SPAWN_START_SUSPENDED`) until its debugger takes it by the child's id (`MachTask.attach`) and resumes it. On Linux the traced child is started through the run's reaper as every attached child is, and the OS thread that starts it traces it, since `ptrace` answers only the thread that traces: the reaper's clone of the child sends the run its id before its `execve` and waits, the starting thread seizes it (`PTRACE_SEIZE` with `PTRACE_O_TRACEEXEC` and `PTRACE_O_EXITKILL`) and lets it go on, and the child stops at its `execve`, a stop the tracer's first wait reports. maxon's child asked for tracing itself (`PTRACE_TRACEME`), which makes the child's parent its tracer, and here the reaper is that parent. A traced start whose caller holds no pin of its machine is refused (`spawnFailed`, naming the pin), since its thread could move before its first request of `ptrace`, and one whose seize the kernel refuses fails as a step of its own (`spawnFailed`, naming `PTRACE_SEIZE` and, for a refusal of permission, Yama's `ptrace_scope` as `notAttachable()` words it), never as a failure of the program. The reports of every traced thread of the program come through one green thread that waits in the kernel for all of them (`runtime/linux_trace.maxon`), and each is kept until the tracer's `wait` reads it. A call that asks for the exit of a child that this process traces (`wait`, a poll, a run) takes what the kernel has into the same place, on any thread, so that it takes nothing the tracer's `wait` is owed, and is woken by the reports while it is parked; on the tracing thread it also lets a child whose threads all stand on their way out end, which only that thread can do, but for a stop that the trace has reported. **The runtime decides the console of every Windows child it creates** (`createChild`, the debugger's debuggee
  included): the child shares this program's console, unless the flag hidden window asks for one of its own, and a child of a
  program that has no console (`GetConsoleCP` gives 0, read at each start: a service, a GUI program, an agent's tool) always gets
  one of its own; such a console is made with `CREATE_NO_WINDOW` and has no window to show, and the console programs the child starts
  share it. Maxon, as Go, Rust and .NET do, gives a child of a program with no console none, so the system opens a window for it
  and for each console program it starts. An input that is held open (kind 4)
  is a pipe that the run keeps open and never writes, and closes once the child has exited. A spawn with the flag detach
  (`subprocessDetach` is the same entry, as it is in maxon's lowering) starts a child that nothing waits for, its streams none,
  discarded, inherited or files (a piped one is refused), and answers its process id, -1 for a spawn that failed and -2 where the
  job this program runs in does not allow the breakaway (`SubprocessError.detachRefused`, with Win32's 5 recorded): on Windows
  the child is created suspended with `CREATE_NO_WINDOW` (a console of its own that has no window to show, where maxon's
  `DETACHED_PROCESS` leaves it none, so that each console program it starts opens a window) and `CREATE_BREAKAWAY_FROM_JOB`, inside a job
  that ends it until it runs (`PROC_THREAD_ATTRIBUTE_JOB_LIST`), so a program killed
  during the start leaves no suspended child (a packaged program that the system refuses to create in a job joins that job once it is
  created, and is left suspended by a program killed before that), put in a job of its own named
  `Local\maxon-tree-<pid>` (it allows breakaway and ends nothing; the child holds a handle of it, which keeps the name while it
  lives) and resumed, inside the outer job of each run whose tree this program is of (below), and no job of its own run watches
  it, on Linux it calls `setsid`
  and on macOS the spawn has `POSIX_SPAWN_SETSID`, and a POSIX child that has ended is waited for by the event queue as it takes the child's exit (the
  child's pidfd on Linux, its `EVFILT_PROC` on macOS), where no green thread waits on it, which would keep the program from ending while it runs. On a Linux that gives no `pidfd_open` a detached start works all the same: the runtime's monitor looks at the child about once a second and waits for it once it has ended, at most about two seconds after its end. A wait for a child's exit parks on the event queue until it is told that the child has ended: on Linux by the run's reaper, on macOS by its `EVFILT_PROC`, and on Windows by a wait completion packet that ties the child's process handle to the completion port. The job object that holds a Windows child's tree is never asked for the exit, since Windows does not promise to deliver a job's messages; a Windows whose ntdll lacks the packets (`NtCreateWaitCompletionPacket`, `NtAssociateWaitCompletionPacket` and `NtCancelWaitCompletionPacket`, which Windows 8 has; builds of Wine that do not implement them) stops a program that starts a child it waits for, with a message that says so. A Windows child is created suspended inside the program's job, which the program put itself in as it started and whose one handle it holds, so that the job ends its members as the program ends; it joins the jobs of its run, which nest inside that job, and only then runs, so no instant passes in which it runs outside them (Go's `syscall/exec_windows.go` creates a child running and its `os/exec` makes no job; `PROC_THREAD_ATTRIBUTE_JOB_LIST`, which would create the child inside the run's jobs, is refused by `CreateProcessW` for some packaged (MSIX) programs, the Store's `pwsh` among them). Windows 10 and later is the floor of a program that runs a child. This program holds the only handle of the run's outer job, which ends its members as the handle closes: a program that ends while a start is in progress, however it ends, leaves no child (`tests/runtime/a-start-that-the-process-s-end-overtakes-leaves-no-child.maxon`), and neither does one that is killed hard while its child runs (`tests/library/a-program-killed-hard-ends-the-tree-of-its-attached-run.maxon`). A POSIX child starts with the default action of every signal but SIGHUP and SIGINT, whatever this process inherited (the Linux child resets them before its `execve`, the macOS spawn has `POSIX_SPAWN_SETSIGDEF`), as Go's `os/exec` children do, so neither an ignore of SIGPIPE or SIGXFSZ that the program was started with nor the runtime's own is handed down (`tests/run/a-child-gets-the-default-action-of-a-signal-that-the-runtime-ignores.maxon`). A deadline ends the child and the tree it started and keeps the
  output it had written (the result's kind is `timedOut`, or `treeNotEnded` when the end was not complete, five seconds after the
  kill), and `subprocessEndTree` does the same for a child whether or not a wait is parked on it, which sees the child's exit
  that the end makes (0, -3 where a process of the tree was seen to run on after the bound, -4 where the system refused a signal of the end, -1 for
  a word that names no live child, for a tree that nothing can say has ended (`endLeft`: the bound passed before the end was done,
  its processes could not all be listed, or a Linux run's reaper had ended), and for an attached
  child whose wait has given its result, so after a collected wait it is -1); it and the deadline make one end of the tree, and
  the second answers what the first left. A deadline that passes after the child's exit ends the tree in the same way, and where part
  of the tree still runs after the bound the run answers `treeNotEnded` (cause a deadline) too, with the streams a process still
  held and every byte read, not the child's status nor `outputHeld`: one verdict of a settled run (`runVerdict`) decides what a
  collect, a streaming wait and `runChildFedAfterLine` answer, and it puts a survivor of the tree before a held pipe, since the
  survivor may be what holds it. `subprocessEndRunTree`, this compiler's, an addition beyond the old compiler, is the same end made as
  the end of the child's run: a collect of the child after it answers as a deadline's would (`timedOut`, or
  `treeNotEnded` where part of the tree still ran after the end), and every wait of a streaming child after it answers -6, or -7
  where part of the tree still ran, which the library reports as `timeout` and `treeNotEnded` with the time the wait took where a
  deadline's carry its bound, whenever a deadline comes after it: a collect, a wait, `runChildFedAfterLine` and
  `subprocessEndAtDeadline` let an end that is asked for or under way be made, and then leave the run to it (`deadlineJudged`); one that finds the tree ended already, by the caller's `subprocessEndTree` or a deadline, leaves the
  run's answer to that end, and where an end left part of the tree running, whichever is asked for next makes it again and answers
  what that one came to. The library's `RunEnd` service is what makes it (`docs/STDLIB_REFERENCE.md`). **The tree on Windows is what the run's outer job
  holds**: the child is created, through the job list of its start, in a job that lets nothing leave it, which ends its members when this program's one
  handle of it closes, and in a job inside that one that allows breakaway (the two jobs that the tracking of descendants puts a program in, `Process.endDescendants`), and Windows climbs a
  breakaway (`CREATE_BREAKAWAY_FROM_JOB`: a detached start, msys's fork) only up to the first job that forbids it, so a process
  of the tree that breaks away leaves the inner job and stays in the outer one, and the outer job's members are every process that
  the child started and theirs, whether or not its parent still runs (msys's `sh -c 'sleep 60 & wait'`, whose fork leaves a stub
  that has ended when the sleeper is ended, included). The outer job reports each process that joins it to a completion port of
  the run's own (`JOBOBJECT_ASSOCIATE_COMPLETION_PORT`, made before the child joins), and the run holds each member by a handle from
  that report on: a process whose exit is under way leaves the job's list (`JobObjectBasicProcessIdList`) and its count of active
  processes before its handle says that it has ended, so a member that starts and begins its exit before any look at the job is in
  no list, and only a handle opened from the report says when it has ended. Windows does not promise to deliver a job's messages, so
  the job's list is read too, and the report of a member's exit opens it as its first report does. Each member is opened by its id
  and asked whether it is in the job and has not ended, so that an id that another process took is left. The end ends the job
  (`TerminateJobObject`) once it holds the members, then ends every one, and looks again and ends what is new until a look finds no
  member to end, before it waits for each on its handle, at most five seconds from its first kills (`endRounds`). It
  looks again until a look that began with no process of the job running has waited for every member, or until one that began after
  those five seconds, which is the last whatever it finds; a run's wait for the tree of
  its transport (`LauncherRoute`) waits the same way and ends none. `treeNotEnded` is what a member still running after that bound
  makes it, a member that refuses its open and is still listed then (as `Process.endDescendants`, which does not end its own job,
  counts it too), a list that the system would not give, or a job that still counted a process as the last look began, five seconds after the first kills.
  A debuggee has not ended for any of these ends before its debugger has answered its events, and an end before the program's exit leaves
  that to the debugger. `Process.endDescendantsForExit` leaves no debugger behind, so it sends each program that this process started as
  its debuggee and has not detached a second kill, with the exit code `DBG_TERMINATE_PROCESS`: with it the system takes the program off
  its debug object, whichever thread asks, and the program keeps the exit code 1 of the first. A program that another debugger holds is
  sent no such kill (`treeDebuggeesFreed`).
  **The tree of a run on Windows and Linux is every process the child starts, and every process they start, at any depth,
  whatever became of their parents, and a detach made by a process inside the tree belongs to it; on macOS it is the process
  groups the run holds; and on every host a program's own `runDetached` belongs to none of its runs** (it leaves every run of the
  program that starts it, and outlives that program). **Every attached run's tree ends when the program that started it
  ends, however it ends (a hard kill included), on every host, and no caller asks for it**: a run that has finished or been
  released keeps its tree until the program ends or the tree is empty, a process that must outlive its starter is started with
  `runDetached`, and a detach made by a member of a run stays in the run's tree on Windows and Linux (on macOS it leaves the groups
  the run holds). Windows holds the tree by
  the job, which ends its members when the program's one handle of it closes, and which a finished or released run whose tree still
  runs leaves to a set that the program owns, swept by the job's count of active processes (`liveTreesSwept`): a detached start that a process of a run's tree makes leads a job of its own, named `Local\maxon-tree-<pid>` for its id
  and held open by the process, which keeps it out of every walk of a tree by parent (`killTree`), and it stays in the run's outer
  job and ends with the run's tree, its deadline and `endTree`, as `Process.endDescendants` ends a detached descendant. **On Linux
  a run has a reaper**: the program's image started again from the clone child that the launch makes (an `execve` of
  `/proc/self/exe`), which sets `PR_SET_CHILD_SUBREAPER`, starts the child as the launch did, born in the program's process group as Go's `os/exec`
  leaves a child, then leaves that group for a session of its own (`setsid`, every signal kept blocked in it)
  before it reports the start, writes the child's id into a reserved argument of its own,
  and watches the program's pidfd, so that when the program ends, however it ends, it ends the tree as an end does and then exits.
  Where the system gives the program no pidfd of itself (a Linux before 5.3, or a sandbox that refuses `pidfd_open`) the reaper watches one end of
  a socket pair whose other end the program alone holds, closed on exec, so the kernel closes it as the program ends: macOS's anchor watches a
  pipe in the same way. The program makes that pair once, at the first such start. The end of the pair that the run and its reaper talk over does not
  say it, since a release closes that too, after which the tree lives until the program ends. Every process the child
  starts is a descendant of the reaper whatever became of its parents, and an end walks down from the reaper (the children of each
  member, `/proc/<pid>/task/<tid>/children`, as `Process.endDescendants` walks), opens each member by its pidfd and start time, and
  stops, kills and waits for it through that identity; no signal goes by a group id, so a grandchild that leads a group or a session
  of its own and whose parent has exited, a detach made inside the tree, a nested run's child and a process whose parent ended
  before the end began are all ended. The reaper is never an end's victim (`Process.endDescendants` ends what is below the reaper
  of each run of the program and leaves the reaper); the reaper of another program's run that an end reaches is ended with the
  tree, and no end answers a reaper, since whether one is still there when an end looks depends on when it saw its program end
  (it exits then). An end that finds a listed process gone by its open, or no longer the child of a member, lists again, since what
  that process started has gone to the nearest subreaper above it. The reaper reaps every child that is not the run's at once and pins the
  run's child with `waitid` and `WNOWAIT`, so that its id cannot be taken while it is signalled; it relays the child's id and exec
  errno first, then its status and rusage, over one `SOCK_SEQPACKET` pair. The wait that takes the child's status (that of
  `Subprocess.run` and the other collecting runs, `StreamingSubprocess.wait`, a poll that sees the end) asks the reaper to reap the
  child, as Go's `Process.Wait` reaps it, by a record of its own on the pair; the reaper reaps it and answers with a record that says
  whether it has a child left and the wait status that the reap read, and stays the subreaper of the run's tree, so that an end of the
  tree after the wait still reaches every process of it. The status of that answer is the run's, as Go's is that of its `wait4` and
  not of the `waitid` with `WNOWAIT` before it (`blockUntilWaitable`): a kernel before 5.17 says of an unreaped child whose first
  thread had left alone that thread's own exit code, whatever ended the child. The status relayed first stands only where no answer
  comes, and for a foreign library's worker, which is reaped as it is closed and whose first thread is the one that serves, unless
  C has executed another program there: the call asks for that one's reap.
  A wait for the tree to end by itself (a launcher route's transport, and the wait after an end of the tree)
  asks the reaper on the same pair to say once no process of the tree runs, and parks until it does or the bound passes; macOS has
  no such word of a process group and looks again every millisecond. A run whose status was read is let go by a shutdown of its end of the pair for writing; the reaper answers
  again whether it has a child left and exits at once where it has none, which the program waits for, so when the call that lets go
  of a waited run returns, if the run left no descendant running, no process of it remains. No wait for an answer of the reaper is
  longer than five seconds: a run whose reaper is stopped once it has reported the child's status gives the status reported and is let
  go, and
  the reaper reaps the child and exits when it goes on, the child's id naming the ended child until then. A run released before (`release()` of a
  child that still runs) closes its end, and the reaper reaps the child when it ends; a close that leaves the status unread on the
  program's side reads as a reset of the pair, which is the release too. The
  run's child is a child of the reaper, not of the program: `getppid`, `/proc` and `ps` name the reaper (`maxon-reaper`, set by
  `PR_SET_NAME`), and a run costs one process more. The program is no
  subreaper for its runs, and its own waits are unchanged. The reaper exits once the run is released and has no child left, so a
  program that makes many runs keeps no process for a run whose tree is gone. A reaper ended from outside before it relayed the
  child's status makes the run's answer `statusLost`, deterministically (the order of the relay's records decides), and an end of
  such a run reaches only what descends from the child. A process of the tree whose own parent had ended was the reaper's by then and is
  the next subreaper's (or init's) now, which such an end neither ends nor names, so the end never says that the tree has ended:
  `endTree` leaves `unconfirmed` with a reason that names the reaper, as does the `treeNotEnded` of a deadline and a `RunEnd`, and the end at the
  child's exit is not complete, unless an end that the living reaper was there for had found nothing left. The run learns of
  the reaper's end as the relay hangs up, while the child runs on, and wakes the waits for the loss (`subprocessAwaitLoss`). Where the system gives no pidfd nothing tells of the child's end from then on, and a wait looks for it
  every 10 ms to 100 ms, by the child's `/proc/<pid>/stat` and start time. A deadline that finds no status asks the child's own pidfd, or that stat: a child that had
  exited by then is the run's exit, whose status the run waits for, five seconds at most, and a reaper that relays none by then (one
  stopped from outside) makes the answer `statusLost` too
  (`tests/runtime/a-run-whose-deadline-comes-before-its-child-s-exit-is-relayed-answers-the-exit.maxon`). One ended after it relayed the status leaves the run's answer as it was,
  and the child, where no wait had reaped it, is reaped by the next subreaper (or init). The reaper is the same executable, whose
  image holds the reaper's life only where the program starts a child. The argument its start passes first is reserved (the control byte 0x01, then `maxon-reaper`; a
  program started with it that starts no child, or without both of the reaper's descriptors open, exits with 127 and a message that
  names it), as is, on Linux and macOS, every first argument that begins with the control byte 0x01 then `maxon-` (a program
  started with one that it does not serve exits with 127 in the same way, and one that begins with the control byte and anything
  else reaches `main`), the launch needs `/proc` mounted, and a start whose reaper cannot be started fails
  as `spawnFailed` with a reason that names `/proc/self/exe` and the error number, never as a program not found. **On macOS the tree
  is the process groups the run holds, and nothing else**: the run's anchor, started before the child, leads a process group that the child joins (so that at no moment does the child run with no anchor to end its group, and an anchor that cannot start fails the start before the child exists), and the tree is the live
  members of the groups the end holds, the one rule of membership that the end of this process's descendants and the end of an
  open process's tree (`processEndTree`) use too (`adoptRound`). Each member is opened by its unique id and ended through it. An end
  kills, lists the held groups again and repeats until each lists no live member other than its holders, within five seconds of its first kills, and
  then answers that the tree was not ended: a child that a stopped member was forking is in neither a listing nor the group's kill
  while the kernel creates it, and the held group keeps its id until the child is listed, which the end's next look then reaches.
  **A child that a run starts is in its starter's terminal job, and only a detached child leaves it.** On Linux it is in the
  starter's process group, Go's default, so it reads the terminal whenever the starter may, and the signals of the terminal's keys
  reach both. On macOS, where the run's group is the tree, the group is lent the terminal for a child whose standard input is the
  starter's terminal, with the run's anchor as the broker (`runtime/macos_terminal.maxon`): it puts the run's group in front before
  the child starts where the starter's group is in front, passes the signals of the terminal on to the starter's group, gives the
  terminal back as the child ends, as a key stops the job or once the starter has ended, and resumes the run as the shell resumes
  the job. In the start pipe's place such an anchor has a socket, which the program keeps until the child has ended. A starter that
  ends by its own code has the terminal back through that socket before it ends (`lendsEnded`); after a SIGKILL the anchor gives it
  back in no order with the shell's wait, and before it ends the run's group. Go's
  `SysProcAttr.Foreground` is the model of the lend; Go takes nothing back, passes no key on and resumes nothing. A child with any
  other standard input is lent nothing there.
  **A process that leaves its group is outside the tree**, as macOS has no subreaper and every name the kernel keeps for a process
  past its parent's end (its group, its session, its parent unique id) is one the process can leave by its own act: one that leads
  a group or a session of its own (`setsid`, `setpgid`, a detach made inside the tree, the child of a nested Maxon run, which leads
  a group of its own) is left running by every end and reported by none, but the child that this program started itself, which an
  end of its run and an end of the descendants reach whatever group it is in while this program is its parent. **A group's id is used only while it is held**, Go's rule that `os.Process.Signal` sends nothing after
  `Wait` extended from a process to its group: a run's group is signalled (`kill(-g)`) or listed (`kern.proc.pgrp`) only while its
  anchor lives, so no signal reaches a process that took the id. An anchor (`runtime/macos_anchor.maxon`) is the program's image
  started again with the reserved first argument (the control byte 0x01, then `maxon-anchor`; a program given it that starts no child,
  or that leads no group of its own or has no start pipe, exits with 127 and a message that names it): it runs before the
  scheduler, leads
  the run's group, which the child joins, reads a pipe from the program and writes to the null device, and when the pipe ends (the
  program has ended, however it ended) ends its group by the loop of a run's end and exits; it also exits once the start pipe has
  ended (the program closes it once the child's spawn has returned, or, for a broker of the terminal, once the child has ended) and
  its group has no live member but itself. It ignores every signal but those of its own faults, so that a `kill 0` of the child
  leaves it to end the tree. It is ended with its group, and is answered by no end, as a Linux reaper is not. A run's end watches the child's end through the dump grace without reaping it, then
  stops, kills and waits for every member, and reaps the child last (`runTreeEnded`). Where a kill comes as a stop
  takes, macOS can suspend the process with the kill pending, so an end sends each kill again until the process's exit has begun
  (`killConfirmed`). A start whose child ran but whose exit the
  kqueue refused to watch ends the child's tree by that one end and reaps it (`endAndReap`), then fails: `spawnFailed` where the end
  finished, and where it did not the runtime's -3, which the library throws as `treeNotEnded` with the cause
  `TreeEndCause.start`, since processes the child started may still run. A stop that meets a process inside its exec
  is lost, and the process runs on in its new image until its kill, so the name an end reports for it can be the image it was
  leaving. A POSIX child that a signal ended is `signalled` (the code is the
  signal's number) in a result, whose record keeps the raw wait status, while `Subprocess.run` goes on giving 128 plus the signal;
  a child whose tree was killed and that the kill ended reports the kill's code (1). `Subprocess.run`'s deadline ends the tree too.
  `subprocessReleaseHandle` closes the handles of a child that no wait took and leaves it running until the program ends, which ends the tree of every attached run (maxon's child runs on); on Linux and macOS the event
  queue waits for it once it ends, so that it is no zombie.
  A handle and a result are `generation * 2^32 + slot`, a `SlotKey`'s word, where maxon's handle is `generation * 64 + slot`, and the
  last failure is a word of each green thread, as errno and `GetLastError`'s code are of each thread, where maxon's is one word for
  the process: a failure that another green thread records meanwhile never replaces the one a caller reads after its call. A spawn
  copies the input's bytes into the child's record, where maxon borrows the caller's until the wait ends: a cstring of a short
  `String` is two words that hold its bytes, which are gone once the row has returned. `subprocessResolveOnPath` takes a name and the child's directory and answers a byte of its kind (none, found, or found only
  through the working directory) before the file's path, where maxon's takes the name alone and answers the path. It searches
  as Go's `exec.LookPath` does (on Windows the working directory, unless `NoDefaultCurrentDirectoryInExePath` is set, then
  `PATH`, each name with the extensions of `PATHEXT`; on Linux and macOS `PATH`, an empty entry being `.`), where maxon's looks
  where `CreateProcessW` looks and walks `PATH` as `execvp` does, and no start runs a file found only through the working
  directory (`SubprocessError.foundRelativeToWorkingDirectory`). `subprocessSpawnStreaming` starts a child whose input is a pipe that
  `subprocessWriteStdinAll` and `subprocessWriteStdinBytes` write (parking while it is full: 0, 1 for a child that no longer reads it,
  2 while a payload is queued, 3 for an input that is closed, by `subprocessCloseStdin` or at the child's exit, 4 for a cancel of the writer's coroutine, 0x100000000 plus the system's error for a write that it refused) and whose output and error are pipes that `subprocessReadAvailable`
  reads when the caller chooses: at most the count asked of what was read and not given yet, parking only while there is none
  and the run has not ended (the child's exit alone ends no read, as Go's copying goroutines wait for the pipe's end), empty at the end of the stream, for a count of 0 or less and for a handle that names nothing (`subprocessReadHeld`, an
  addition beyond maxon, gives all that was read and all the pipe holds at the call, and waits for none, ending meanwhile the park of a read of that stream,
  which parks again once it has looked; `subprocessAwaitReadable`, an addition beyond maxon, parks until a stream holds bytes that no
  read has given, or has ended, and gives none of them; `subprocessAwaitLoss`, an addition beyond maxon, parks until the child's status
  is lost, which only a Linux run's is, whether or not the child runs on: true then, and at once for one lost before, and false once the
  coroutine is cancelled or the child released, or for a handle that names nothing), which `subprocessStdoutState`
  and `subprocessStderrState` tell apart (`__SubprocessStreamState`: `open`, `atEof` and `readFailed` as the reads latched them,
  `noSuchChild`, and `held` for a pipe that a process other than the exited child held when `subprocessEndAtDeadline` ended the
  run after the exit: the runtime settles both pipes there, taking what they hold, and drops what a holder writes after, an
  addition beyond maxon; it is Go's `ErrWaitDelay`). Its flags also carry the stream bits of `SpawnFlag` (`inputNone`, `inputInherit`, `outputInherit`,
  `errorsOntoOutput`, `errorsInherit`: this compiler's, an addition beyond the old compiler), each choosing a stream that is no pipe, which
  then reads as at its end; a stream's two bits together are refused. `subprocessWaitExit` parks until the child has exited (-2 or -3 for a deadline that ended the tree, as the
  collect's, and -8 where a cancel of the coroutine ended the wait alone), `subprocessPollExit` asks without waiting (each gives the word of the child's end: its exit code, or `0x100000000` plus the number of the signal that ended it), `subprocessCloseStdin` closes the input, and
  `subprocessQueueStdin` copies one payload (a second answers 2), `subprocessPushStdin` writes what the pipe takes in one write that
  never waits (EAGAIN is blocked on Linux and macOS; Windows keeps one overlapped write in flight) and gives how many bytes are not
  written, closing the input once all are, and `subprocessAwaitStdinWritable` waits for the input entry's write readiness where a
  push was blocked; nothing is written before a push, and no green thread holds the payload. A child is the same record for both spawns, so
  `subprocessEndTree`, `subprocessGetPid` and `subprocessReleaseHandle` serve either. A pipe that the system refuses is told, as
  Go's `Cmd.Wait` reports the error of a copy: `subprocessPipeError` (an addition beyond maxon) gives the error that refused a
  streaming child's pipe, and a collected run whose child exited 0 while a write of its input or a read of an output was refused
  answers a status kind past maxon's with that error as its code; a reader that has gone (`EPIPE`, `ERROR_BROKEN_PIPE`,
  `ERROR_NO_DATA`) is no failure. The interpreter halts at each streaming row and runs the others over nested runs of the machine's own program.
  maxon's `Subprocess.maxon` is converted over them (`stdlib/system/subprocess`, next bullet).
  `subprocessResultUsage` (a collected run's result) and `subprocessChildUsage` (a streaming child) are this compiler's, an addition
  beyond maxon: what the reap of the child measured of it, one figure by number (0 which of the others the system gave, 1 the peak
  memory in bytes, 2 the user and 3 the system CPU time in nanoseconds, 4 the most memory it had committed in bytes, Windows only), 0 where it is not known. Every reap of a child that has a wait
  takes them in one place of each system (`wait4`, whose `struct rusage` gives `ru_maxrss` in KiB on Linux and in bytes on macOS and
  the times as `struct timeval`s; on Windows `GetProcessTimes`, in ticks of 100 ns, and `K32GetProcessMemoryInfo`'s
  `PeakWorkingSetSize`, asked of the child's handle before it is closed), converted to bytes and nanoseconds before they are kept in
  the wait; a child that nothing waits for (a detached one) has none known. The layouts are rows of `maxon-bin/backend/abi.tsv`.
- **A Windows argument is quoted as maxon's runtime decides it, but its backslashes are written as the C runtime reads them back.**
  An argument is in quotes when it is empty or has a space, a tab or a quote (it was in quotes for a space or a tab alone, a bare
  quote written as `\"`), and a quote is written `\"`; the backslashes before a quote and before the closing quote are doubled,
  where maxon's runtime writes them as they are: its bytes for the argument `C:\my dir\` are `"C:\my dir\"`, whose last quote the C
  runtime reads as a literal one, a broken argument that takes the rest of the line, where these write `"C:\my dir\\"`. This is
  the quoting of `Subprocess.run` and of the debug port's launch too (`tests/runtime/arguments-round-trip-through-a-child.maxon`).
- **maxon's Subprocess is the library's `MxSubprocess`, beside the built-in `Subprocess`.** `stdlib/system/subprocess` is maxon's
  `Subprocess.maxon` converted over the subprocess rows and graduated since (`stdlib/files.txt`), with `helpers/file/osErrorCodes.maxon`, and gives
  `MxSubprocess` (`run`, `runConfiguration`), `Configuration` (`create`, `run`) with `Executable`, `WorkingDirectory`,
  `Environment` (`inherit`, `inheritUpdating`, `custom`), `InputSource`, `OutputDestination`,
  `PlatformOptions`, `MxCollectedOutput` with its `TerminationStatus` (`exited` or `signalled`, the signal's number), `Pid` and the
  `MxSubprocessError` union that carries the output and the codes, as maxon's does. `Executable` is the library's alone, and the
  built-in `Subprocess.run` and `runInDirectory` and `Debuggee.launch` take it. The types of maxon's `Subprocess.maxon` that the compiler
  also builds in (`Subprocess`, `SubprocessError`), and `CollectedOutput`, are written with the prefix `Mx` where the
  library declares them (and where the spec conversion names them: `libraryBesideBuiltins` of the converter), so that a program and the compiler's own source go on using
  the built-ins until they are retired; the built-ins take no `Configuration` or `workingDirectory:` of maxon's, and
  throw an enum. `WaitDeadline` is the built-in's alone, as maxon declares it (`none` or `within(timeoutMs)`, with a
  `WaitDeadlineMs` of at least 1 in place of maxon's `Count`). Every run that collects a child's output requires a finite
  `deadline` of that type (`MxSubprocess.run`, `Configuration.create`, the built-in `Subprocess.run` and `runInDirectory`,
  `runChildFedAfterLine`), where maxon's default is `none`, an addition beyond maxon; a child meant to live long is a
  `StreamingSubprocess` or a `runDetached`, which take none. A spec test whose program runs a child (it names `Subprocess`, `Configuration` or another type only the library
  has) names the library's types (`MxSubprocess`, `MxCollectedOutput`, and so on).
  `__Builtins.runProcess` is maxon's: a whole command line, which Windows hands to `CreateProcessW` as it stands, with no shell (a line
  that names no program is the start that fails, `spawnFailed`, and `cmd /c exit 3` runs the shell by naming it; Windows reads the
  line's program itself, so a program path over 260 characters fails there, and a longer program is run with `Subprocess.run`), and the other systems
  to `/bin/sh -c`, with this process's standard streams, whose wait parks the green thread and whose error is the built-in `RunProcessError`.
  The interpreter takes the line the same way, with the Windows line split into its words by the C runtime's rules and run through the
  built-in `Subprocess`, which quotes the words again, so that a line whose words need no quoting reaches the child as written.
  A POSIX line is `/bin/sh -c`, whose shell the machine does not hold, so the interpreter halts at the row.
  maxon's bare-name process builtins (`spawnReadLine` and the seven `subp*`, which each take a command line) are not
  provided: a streaming child is `StreamingSubprocess`. It also gives `runDetached` (`SubprocessError.detachRefused` when the job refuses the breakaway),
  `InputSource.hold`, and the streaming child: `StreamingSubprocess` (`spawn`, `spawnWithCwd`, `spawnWithEnvironment`,
  `writeStdin`, `writeStdinLine`, `takeStdout` and `takeStderr` as a `ChildOutputReader`, `closeStdin`, `wait`, `endTree`,
  `processId`, `pollExit`, `streamHasEnded`, `outputHasEnded`, `usage`, `details`, `hasEnded`, `waitExit`, `notifyExit`, `kill`, `signal`, `release`), `ChildOutput`, `ExitPoll`
  and `StdioStream`, over the rows and the hand-written `stream` module (`stdlib/system/subprocess/childOutputReader.maxon`
  declares `ChildOutputReader` here, since maxon's Stream.maxon declares it over `ChildOutput` and the stream module is below
  this one). `MxCollectedOutput.usage` and `StreamingSubprocess.usage()` are this compiler's, an addition beyond the old compiler (see "Where it
  differs from Maxon"): the `ProcessUse` of the child, over `subprocessResultUsage` and `subprocessChildUsage` (`childUsage.maxon`).
  `Process.currentEnvironmentEntries` and its helpers (`stdlib/system/process`) build the environment block of `inheritUpdating`.
  On Windows `StreamingSubprocess.spawnTraceable` with `traced` set starts a child that the calling thread debugs, its pipes and its
  tree's job as any streaming child's (`modules` of a held one answers `moduleListUnavailable` at its deadline until the program detaches it); on
  macOS it starts a child held suspended at its entry for a debugger to take (`MachTask`); on Linux it starts a child that stops at its `execve` under the calling thread's trace (`ProcessTrace`). Its trailing parameters `standardInput`
  (`StreamingInput`: `pipe`, `none`, `inherit`), `standardOutput` (`StreamingOutput`: `pipe`, `inherit`), `standardError`
  (`StreamingErrorOutput`: `pipe`, `ontoOutput`, `inherit`) and `platformOptions` (`PlatformOptions`, as `Configuration` takes it) are this compiler's, an addition beyond the old compiler: a stream that is not a pipe
  cannot be taken (`takeStdout`, `takeStderr` throw `ioFailed` naming where it goes), reads as at its end, and `ChildPump` leaves it
  unread. A status that is lost (`statusLost`, `reapedElsewhere`) is
  given only for a Linux run whose reaper was ended from outside before it relayed the child's status (the status went to the next
  subreaper), or did not relay it within five seconds of a deadline that came after the exit, where maxon gives them only where its own debugger or test harness reaps a child, which nothing of its library or
  spec tests does (they name them only in arms of a match); the program waits for no other child's status. `subprocessKill` and
  `subprocessSendSignal` stay absent as built-ins, as in maxon, whose compiler does not provide them and whose library and spec tests
  call neither, and the bare `subp*` names stay unprovided; what ends or signals a process of any id is the rows `processSignal` and
  `processEndTree` below (`ProcessHandle.signal`, `kill` and `killTree`, which the library gives, a departure from maxon, which has
  no handle of a process that is not its child: "Where it differs from Maxon"). On Windows and Linux a tree end reaches every process
  the child started and theirs, as maxon's walks the session, so one that leads a group of its own is ended too; on macOS the tree is the groups the run holds, and that child is left.
  The pumps over a streaming child are maxon's `helpers/stream/childPump.maxon`, `stdinFeed.maxon`, `childRun.maxon` and
  `streamCapture.maxon`, written by hand in the module (`childPump.maxon`, `stdinFeed.maxon`, `childRun.maxon`,
  `streamCapture.maxon` of `stdlib/system/subprocess`; not converted, so not in `stdlib/files.txt`): `ChildPump` (`of`, `next`,
  `nextWithin`, `poll`, `stop`, `release`, `drainAndRelease`) with `PumpEvent`, `ChildLineSink` and `DefaultPumpWaitMs`; `StdinFeed` (`never`, `afterLine`, `offer`), which queues
  its line on the anchor and pushes it as the pipe takes it, the pump watching the child's stdin while a push is blocked;
  `__ReadyPump` (`of`, `look`, `handOut`, `readable`), an addition beyond maxon that only the library tiers name (`E3185`), for an owner that must know, as it looks, all the child had written, as the debugger must at a stop, and `__ReadyWatch` (`untilReadable`), what a coroutine of that owner waits on for more output, which a look beside it neither completes nor ends;
  `__RunLossWatch` (`of`, `untilLost`), an addition beyond maxon that only the library tiers name, what a coroutine waits on for the loss of a `StreamingSubprocess`'s status while the child runs, as the debugger must between two stops of its program;
  `StreamCapture` with `OutputHealth`; and `awaitChildEnd`, `concludeChild` and `runChildFedAfterLine` with
  `WaitRefusal`, `ChildEnd`, `ChildRunReport` and `FedChildOutcome`, with maxon's names, behaviour and edge cases (next bullet
  for how the pump differs). A run's output is read to its end or to the run's deadline: the pump delivers every byte read and says
  `held` of a stream that a process other than the child still held at a deadline after the child's exit, which
  `runChildFedAfterLine` answers as `FedChildOutcome.outputHeld`; a deadline before the exit, one after it whose end left part
  of the tree running, a `RunEnd`, a failed wait or an exit taken elsewhere ignores a held stream. What ends a pump takes
  it `consumes` (`stop`, `release`, `drainAndRelease`, `concludeChild`), and a sink is a type parameter bound by `ChildLineSink`,
  since a `mutates` parameter
  of an interface type takes only an interface value.
- **The child pump is a plain record and needs no services.** maxon's `ChildPump` spawns a `ChildLineReader` service per
  stream and keeps an `async` call of each one's next line in its array of promises; here there is no `ChildLineReader`, and
  each read is a coroutine of the pump's strand that its reader moves into (a `consumes` argument) and comes back out of with
  the event, beside the tick and the stdin watch as maxon's are, since a promise whose call borrows the reader is tied and
  cannot be stored (`E3212`). A settled read re-arms its stream with the reader it gave back, whose backlog carries the line
  that was split. `stop` cancels the pending reads, which ends a read parked on the child's stream at once (see
  "Coroutines: async and await", `p.cancel()`), so a child whose grandchild holds its output open does not strand the pump;
  maxon's `stop` is an ordinary call that cancels the array's promises and shuts down the two reader services. Here, with no
  services to shut down, the pump is a droppable record with no destructor: dropping it does what `stop` does, cancelling
  the pending reads, which return at once. Neither releases the child, which the pump borrows rather than owns:
  `release(child)` stops the pump and then releases the child. **A line past the cap is handed out in pieces.** maxon's
  pump answers a line longer than the reader's cap with `broke(stream, reason: "a line ran past the reader's cap")` and
  reads that stream no more. Here `ChildPump.of(child, lineCap:)` (default `StreamMessageCap`) hands the line out as `said`
  pieces of at most the cap, each cut at a UTF-8 character boundary, and reads the stream on, so a child that writes one
  never blocks on a full pipe. The pump reads only the child's piped streams (see `spawnTraceable` above).
- **An open file is a linear value, and nothing closes it but its close.** maxon closes a `__ManagedFile` in its destructor
  when the value dies, which a close before makes a no-op (maxon's `close()` is idempotent). Here the language runs nothing
  when a value dies (there is no `deinit`): `__ManagedFile` is a record of the library whose one destructor is `close`, so
  it, and the `FileWriter`, the `FileSource` and the reader over one that hold it, have no copy and no drop. Every path that
  opens a file ends it once, by its close or by a write that closes it, or moves it on, and leaving it open, or closing it
  twice, is refused at compile time (`E3919`, `E3102`), as a linear value is. Exclusive access is proven the same way: a
  read or a write takes the file `mutates`, so no two calls are on one at once, where maxon's may be.
- **A shared segment is released by its drop.** maxon's `SharedSegment` has a `close()`, idempotent, after which every
  accessor throws `closed`, and a segment dropped without it leaks its mapping and, on Linux and macOS, its name. Here a segment
  has no `close()` and no `closed`: its drop unmaps the view, closes the handle and, for the publisher, withdraws the name
  (`stdlib/system/sharedmemory`, see "The OS" in SUBSET.md), since none of those steps can fail in a way a program could act on. A segment is
  released sooner by ending its owner's scope or by passing it to a function that consumes it. The conversion drops a
  `close()` statement of a local or a parameter where nothing from it to the end of the segment's scope (or the return that ends
  the function there) names the segment, names `SharedSegment` or calls a function of the file, and no loop lies between the
  segment's declaration and the close; it removes the `closed` arm from a match. A close it cannot drop stays.
- **A socket's deadline refuses a call, and a listener's backlog is the system's, as Go's are.** A read, a send or an accept
  made once its deadline has passed is `timedOut` before it takes or sends anything, the calls that never wait among them
  (`runtime/socket.maxon`'s `socketPrepare`), where maxon looks at a deadline only in a call that would wait. A `TcpListener`
  queues as many connections not yet accepted as the system allows (`listenerBacklog`), where maxon queues 128.
- **A socket is a linear value too, and its close throws.** maxon's `TcpClient` and `TcpListener` close their `__ManagedSocket`
  when the value dies, and `close()` throws nothing. Here `__ManagedSocket` (`stdlib/net/net/managedSocket.maxon`) is a record of the
  library over the socket rows of `__Builtins`, whose one destructor is `close`, as `__ManagedFile`'s is: it, `TcpClient` and
  `TcpListener` have no copy and no drop (`E3919`), and their `close()` throws `NetworkError` (`sendFailed` where the system's close
  reports an error, the socket closed all the same). A read, a send, an accept and a deadline's set take the socket `mutates`, so
  no two calls wait on one socket in one mode. `TcpClient.maxon` and `TcpListener.maxon` were converted from maxon's, and are edited by hand since they
  graduated (see "Modules" in COMPILER.md). `__ManagedSocket.tcpConnect(host, port:)` waits with no limit, as maxon's two-argument form
  does: its `milliseconds` defaults to 0. A spec test's program is written as maxon's runs it (`tools/convert/sockets.maxon`): a socket it lets
  die is closed where it dies, a discarded one at once, one that a try makes and no one takes after the try's handler where that exits, and an
  open one before a try of its scope that passes its failure on (a handler that closes it and throws the failure on), one that an element
  store moves into a collection is left to it, a
  port that maxon's code gives `tcpConnect` or `bindListener` by its place is given by its label (`port:`), a close is `try ... otherwise ignore` (maxon's throws nothing), a
  parameter that the function closes or moves on is passed `consumes` and one it only accepts, sends or reads on `mutates`
  (and is never closed by it), and an exit between an `async` call lent a socket and its await cancels the promise first, as
  maxon's drop of it does; the compiler's fixes do the rest. A spec test that
  names a type of a facility its target lacks is skipped there (`unsupported on <target>: ...`). A part of the library that a
  system lacks is a `facility` row of the target table, `maxon-bin/backend/targets.tsv`: a module outside the library that names one of its types in a
  compile for that system is refused at the name (`E3104`, maxon's `targetUnsupportedConstruct`). There is no row now, every system
  having its sockets (Windows's by AFD poll, `runtime/windows_poll.maxon`).
  **A name resolves to every address it has, IPv4 and IPv6, where maxon's resolves to one IPv4 address, and a connect dials them as
  Go's `Dialer` does.** A host is an address literal, read by the library (IPv4's dotted quad, IPv6's grammar without zone or
  brackets), or a name, which `getaddrinfo` on macOS and `GetAddrInfoW` on Windows (`__Builtins.socketResolve`) give for both families,
  the Windows call made again while it gives `WSATRY_AGAIN`, as Go's `lookupIP` does there. On Linux, which links no libc, the
  library resolves it (`stdlib/net/net/resolver.maxon` and its `dnsconfig`, `dnsclient`, `hosts`, `nss` and `addrselect`), as Go's own
  resolver does (`dnsclient_unix.go`, `dnsconfig_unix.go`, `hosts.go`, `nss.go`, `addrselect.go`), where maxon's sent a query of
  type A over TCP to each nameserver, looked a name up as written, with no search list and no ndots, and was IPv4-only. A lookup
  here reads `hosts` of `/etc/nsswitch.conf` for the order of `/etc/hosts` and DNS, and `/etc/resolv.conf` for at most 3
  nameservers of either family (the loopback's two where it names none), the search list (the machine's domain where it names
  none), `ndots`, `timeout`, `attempts`, `rotate`, `single-request`, `use-vc` and `trust-ad`. A name with fewer than `ndots` dots, a
  name with none by default, is completed by each search suffix before it is asked as it is, so a dotless name that maxon asked
  as written is asked first as `name.suffix.` (a name that ends in a dot is asked as written). A and AAAA go out together over UDP
  with a random ID and an EDNS0 record of 1232 bytes, and again over TCP where the answer is truncated (over TCP alone with
  `use-vc`); a server that fails passes the name to the next, and a name that does not exist is the answer. The addresses are
  sorted by RFC 6724 over this machine's routes, and `TcpClient.connect` dials them with `dialParallel` (`stdlib/net/net/dial.maxon`):
  the first address's family first, the other's 300 ms later or at once when the first has failed, each address given its share of
  the deadline (at least 2 s, Go's `partialDeadline`), and the first family's first error the dial's. A name with an AAAA record is
  so reached over IPv6, and `TcpListener.bind` takes a name's first IPv4 address, else its first. The deadline of `connect` bounds
  the resolution, where maxon's waited as long as a nameserver took: on macOS and Windows a thread of the runtime's own makes the system's
  call while the coroutine that asked parks, as Go's `doBlockingWithCtx` does (`runtime/offthread.maxon`). The Linux resolver keeps no cache of the two files (Go's lasts 5 s), leaves out an IPv6 address whose zone names an
  interface (Linux has no `if_nametoindex` in the runtime), follows no CNAME, and always sends the EDNS0 record.
  **A socket's readiness is a message** (`stdlib/net/net/TcpClient.maxon` and `TcpListener.maxon`, "Readiness as a message" in `runtime/eventqueue.maxon`,
  the concurrency plan's E5): `client.notifyReadable(h.post(Conn.Message.readable()))`, `notifyWritable` and a listener's
  `notifyAcceptable` arm the socket's mode with a posted message (`h.post(m)`, the library's `PostedMessage`, as notifyStopped
  takes), which the runtime posts to the service once the
  socket may be ready, and the arm is spent; the handler reads with `readAvailable(most)` (`bytes`, `wouldBlock` or `ended`),
  sends with `trySend(data)` (the count taken, 0 where none) and accepts with `tryAccept()` (`accepted` or `wouldBlock`), none of
  which waits, and arms the socket again. `readAvailableInto(buffer, most:)` reads into a buffer the caller lends, after its
  bytes (`read(count)`, `wouldBlock` or `ended`), so a read allocates nothing of its own; a buffer it grows comes from the
  thread's heap, whose size classes and kept runs are the pool.
  **A server's sends** (`stdlib/net/net/TcpClient.maxon`, `socketSendPair` and `socketSendFile` in `runtime/socket.maxon`):
  `sendPair(head, body:)` sends two buffers in one vectored send, `sendmsg` on Linux, `writev` on macOS and `WSASend` on Windows, so a response's
  head and body leave together with neither copied behind the other, and the rest as the socket takes it (on Windows a send of either
  kind asks for at most 512 KB, since Windows takes a send that does not wait whole however large it is, so that a peer that stops reading
  would never park the sender and its write deadline would never apply); `sendFile(reader, deadlineMs:)` sends
  what a `File.openRead` reader holds unread and then the file from its position, by `sendfile` on Linux and macOS and by reads
  and sends on Windows, a slice at a time, each under its own write deadline, and closes the file. macOS's `sendfile` sends from an
  offset and does not move the file's position, so the runtime reads the position (`lseek`) and moves it on by what was sent, which
  on a socket that does not wait may be part of a slice before it fails with EAGAIN. On Windows a call reads at most 256 KB at the
  file's position and gives them to one send, moves the position on by what the send took and frees what it read, so no send that
  waits holds a slice (`sendFileCall`). On every system a deadline that passes ends the send with `timedOut`, and leaves the
  connection open and the file's position just past what went. Go calls `TransmitFile` on a server version of Windows; the runtime does
  not, on any version: a `TransmitFile` that a deadline cancels resets the connection, on the loopback of a server version one
  whose bytes the peer's system holds, unread, completes only once the peer reads them, or else 1 to 2.5 s later, so that a shorter
  deadline ends the send of even a small file and takes back what had arrived, and a client version runs two of them at a time for
  the whole system. The end of the file is no slice: a deadline that passes once the whole file has gone ends no send. The interpreter sends
  the file's bytes from the handle's position on its loopback as `sendFrom` sends a buffer's, a count drawn from 1 up to what the peer has
  room for, and moves the position past it (`maxon-bin/dev/interp/socket.maxon`). No green thread is tied to an idle socket: the arm is the record in the entry's state
  word (the record plus 1, beside a green thread's address), set by one compare-exchange and no system call, since the
  registration stays edge-triggered; an event delivers it without a green thread or a processor, onto the take's list where
  its service is idle and behind the behaviour ahead where it is not. An edge that came before the arm posts the message at
  once, and a message may come with nothing to take, which the first call answers. Every arm is live and holds a hold on its
  service (the step's decisions 2 and 3), until its socket is closed or the service it would tell has ended: a close takes the arm back, its message never handled (a record its event queued already finds the socket closed
  as it starts, the socket kept until then), the end of a service takes back each arm of its armed list
  (`serviceArmedOffset`, one word a service), and a call that waits in an armed mode, `readSome`, `send` or `accept`, takes
  the arm back first (decision 5). A posted message takes no place in the gate (decision 6). The interpreter runs sockets on a loopback of its own and posts
  their readiness as the runtime does (`maxon-bin/dev/interp/socket.maxon`).
  **A connection probes an idle peer, as Go's does** (`runtime/socket.maxon`, connectedOptions): a connected or an accepted
  socket has keepalive on, its first probe after 15 s idle, then every 15 s, the connection ended after 9 unanswered (Go's
  defaultTCPKeepAlive* of net/dial.go). `client.setKeepAlivePeriod(milliseconds)` (`stdlib/net/net/TcpClient.maxon`, a
  `KeepAlivePeriodMs` of 0 to 32767000) sets the idle time, rounded up to a second, as Go's `TCPConn.SetKeepAlivePeriod` does, and
  0 turns keepalive off, as a negative `Dialer.KeepAlive` does in Go. **A listener on `::` is dual-stack, as Go's wildcard
  listen is**: it clears IPV6_V6ONLY before the bind, so it takes IPv4 connections too, whatever the system's default; a
  listener of any other IPv6 address keeps the system's. **A listener binds a port that a connection still holds in
  TIME_WAIT, as Go's does**, where maxon's sets nothing (`runtime/socket.maxon`, listenerOptions, Go's
  setDefaultListenerSockopts): SO_REUSEADDR before the bind on Linux and macOS, and nothing on Windows, which binds so by
  itself and whose SO_REUSEADDR would let a socket take a port another is listening on; so a server restarted at once gets
  its port back.
  A service whose state holds a socket implements `Ends` and closes it in its `finish`, which the compiler requires
  (`E3956`, "Stops"), where maxon's drop of the state closes it. `finish` may not wait on another party (`E3221`), so a
  graceful close that waits on the peer is a message the service handles before it is stopped. There is no 1M-connection benchmark (#438).
- **`TlsError` is a module of its own, `tlserror` (`stdlib/net/tlserror`), with `TlsAlert`, the type of its cases**,
  where maxon's are files of its library's root and of `helpers/tls`: `StreamError` has maxon's case `secure(error
  TlsError)`, and the stream module is below the tls module, whose streams are its sources. A program names them bare, as any
  public name of the library; the library's other modules write `tlserror.TlsError`. `TlsError`'s `certificateRejected`
  names `X509VerifyError`, which is a module of its own too.
- **`X509VerifyError` is a module of its own, `x509error` (`stdlib/crypto/x509error`), which names nothing beyond the
  core**, where maxon's is in its `X509.maxon`: `TlsError` has a case of it and `StreamError` a case of `TlsError`, so with
  the enum in `x509` every program that reads or writes a stream reached X.509, the curves and RSA. A program names it bare,
  as before; the library's modules write `x509error.X509VerifyError`.
- **TLS is maxon's, but for its sockets, its peer's refusal, its system roots and an HTTPS server's connections.** `stdlib/net/tls` has maxon's
  record layer and codecs, converted from `helpers/tls` (the cipher suites, the record protections and the record layer,
  the handshake wire, extensions and messages, the transcript, the key exchange, the TLS 1.2 PRF and the TLS 1.3 key
  schedule; `TlsRecordLayer.maxon`, `TlsRecordProtection.maxon` and `TlsExtensionScan.maxon` written by hand from maxon's),
  its handshakes (the signatures, the identities, the peer's authentication, the client's and the server's configurations,
  the TLS 1.3 and TLS 1.2 handshakes of both sides and the replays that drive them), and `TlsStream`, `TlsClient` and
  `TlsListener`, written by hand from maxon's. The peer's authentication (`TlsPeerAuthentication.maxon`) is written by hand
  too: a `TlsX509Peer` holds its roots as a pool frozen once (`frozen with X509RootPool`), which the client's options and a
  listener's settings parse when they are given the roots and every connection's peer shares, where maxon's peer parses
  them for each connection. The session, the two handshakes and the two TLS 1.2 flows are written by hand:
  maxon's handshake and its TLS 1.2 flow share one session and one peer, which here the handshake owns and lends to the flow
  on each call, and the loop that dispatches a record's messages is `TlsEndpoint`'s, an extension of the interface that opens
  every record where it lies and hands each message to the endpoint's `dispatch`, where maxon's is the session's
  `receive(record, handler)`; `TlsEndpoint.session()` lends the
  handshake's session to be changed (`function session(mutates self) returns borrowed TlsSession`, where maxon's returns the
  shared session), and so does an opened record its plaintext (`TlsOpenedRecord.plaintext() returns borrowed ByteArray`,
  where maxon's returns the plaintext the record shares), and, for the same reason, `HttpTransport.security()` takes `mutates
  self` where maxon's does not: it reads the stream's settled values, which a TlsStream gives only `mutates`. The replays
  are generic over the endpoints, as a `mutates` parameter of an interface type takes only an interface value here.
  - The default cipher suites follow the processor, as Go's and BoringSSL's do: AES-GCM first where it has the AES
    instructions and the carry-less product, ChaCha20 first otherwise, where maxon's put ChaCha20 first everywhere
    (`tlsSuiteOrder.maxon`); a server on the default order serves a client that puts ChaCha20 first with ChaCha20, as Go's
    does. `TlsClientOptions.setCipherSuites` and `TlsServerOptions.setCipherSuites` (a `TlsCipherSuiteArray`, at least one)
    set the suites and their order, which maxon's options cannot; a spec test that prints the suite its handshake settled on
    is given maxon's order so (`tools/convert/tls.maxon`'s `pinMaxonSuites`).
  - A `TlsStream` and a `TlsListener` hold a socket, and are linear values as a socket is: `close()` ends them (`destructs
    self`), and throws nothing, as maxon's. A stream holds its socket in a slot it can empty (`TlsTransport`, `open` or
    `closed`), takes it out for each use and puts it back, and closes it at once where maxon's does (a refusal, a failed
    handshake), the slot left closed; a constructor closes the socket it was given before it throws. A spec test's program
    closes a stream or a listener as it closes a socket (`tools/convert/sockets.maxon`).
  A stream that maxon lets die is closed by its close here, which sends close_notify, where maxon's dropped stream closes
  its socket without one, so a peer that maxon's test shows a truncation sees a clean end instead.
  - maxon's stream reads why the peer refused the other side's chain from the `TlsX509Peer` it shares with its handshake;
    here the stream asks its endpoint (`TlsEndpoint.peerRefusal(mutates self)`), which takes its peer out into a local,
    casts it back to the `TlsX509Peer` it is (a cast takes the value out of an interface value, and a failed cast of a
    local leaves it there), reads the refusal, and puts the peer back either way.
  - maxon's trust store (`SystemRoots`, `TrustSource`, `TrustStore`) is left out; the library's TLS files leave out what
    names it, and a program gives a client or a listener its own roots as maxon's
    `RootCertificates` (`stdlib/net/tls/RootCertificates.maxon`). Options that trust the system, `TlsClientOptions.create()`'s,
    verify as Go 1.27 does (`stdlib/net/tls/TlsSystemRoots.maxon`):
    - **On Linux, by the roots on disk**, which the first such connection loads while the others wait for it (Go's
      `once.Do(initSystemRoots)`): the first readable bundle of Go's list
      (`/etc/ssl/certs/ca-certificates.crt` and the others of root_linux.go) and every file of `/etc/ssl/certs` and
      `/etc/pki/tls/certs` but a link to another file of its directory, `SSL_CERT_FILE` in place of the bundles and
      `SSL_CERT_DIR` (directories apart by `:`) in place of the directories, both read then only. A file that exists and cannot be read is the load's failure where no
      certificate is found, and a missing one is not. The PEM certificates go to the runtime as DER, which indexes them by
      a hash of their raw subjects (a walk of the DER, no X.509 parse) and keeps them for the process
      (`runtime/trust_roots.maxon`, `__Builtins.systemRootsLoad`), as Go's lazy `CertPool` does. A handshake looks up the
      roots that each certificate the peer sent names as its issuer or is the subject of (`systemRootsFind`, the raw
      Names compared byte for byte after the hash), parses only those, and verifies over that pool
      (`TlsX509Peer.overSystem`). A load that found no certificate is kept as its failure: every such connection then
      fails with `trustStoreUnavailable`, never over an empty pool.
    - **On macOS and Windows, by the platform**, unless `SSL_CERT_FILE` or `SSL_CERT_DIR` is set, which overrides it with
      the roots on disk, as Go 1.27's does (`stdlib/net/tls/TlsPlatformTrust.maxon`, `TlsX509Peer.overPlatform`). The chain
      the peer sent goes to one intrinsic, `__Builtins.platformVerifyChain` (`runtime/trust.maxon`), with the host and the
      time (0 for the platform's clock, `setVerificationTime`'s otherwise), which answers the platform's status and the
      chains it passed; after a pass come Go's checks of them, each system's own: on Windows each chain's ECDSA signatures
      re-checked by this library's code (CVE-2020-0601) and a chain holding a key Go distrusts (`distrustedSPKIHashes`)
      dropped, the first left the answer; on macOS the chain holds no such key, its leaf names the host and every
      certificate allows the purpose. One mapping a system reads its status, as Go's: on Windows the trust status compared
      whole and the SSL policy's error (an expired chain, a wrong usage, another host) and every other status their default,
      unknownAuthority; on macOS an expired chain, another host and an untrusted root, and every other code, a revocation
      among them, `platformRefused`. On Windows it is crypt32's chain engine and SSL policy, in Go's order
      (`windows_trust.maxon`: `CertGetCertificateChain` asked for server authentication with the lower-quality chains, each
      chain's trust status, `CertVerifyCertificateChainPolicy`), reached by `LoadLibraryExA` and `GetProcAddress`.
      On macOS it is Security.framework's trust evaluation under the SSL policy, in Go's order
      (`macos_trust.maxon`: Security and CoreFoundation opened with `dlopen` and their functions found with `dlsym`, the
      imports the seed knows since its renewal; `SecTrustCreateWithCertificates`, `SecTrustSetVerifyDate`,
      `SecTrustEvaluateWithError`, and the chain it built, `SecTrustCopyCertificateChain`). The verification time is a
      CFDate, which `CFDateCreate` makes from a double, a float argument `__Raw.callHostN` does not pass, so it is read
      from a binary property list of one date (`CFPropertyListCreateWithData`), whose double the runtime writes from the
      Unix seconds. A platform that cannot be asked (its libraries or functions not found) fails the connection with
      `trustStoreUnavailable`, never accepting the chain: the peer keeps that it could not ask, which the connection reads
      with its refusal (`TlsPeerVerdict`, library-internal; maxon's `TlsPeerRefusal` keeps its two cases).
  - maxon's `HttpTransport` is a union of a `TcpClient` and a `TlsStream`; here it is a record whose one field is that union
    with an empty case (`HttpTransportLink`), which each method takes out by an exchange, uses and puts back, since a method
    may not exchange its own `self` and a match may not take apart a value with destructors. `HttpTransport.plain` and
    `HttpTransport.secure` make one, as maxon's cases do; its `close` and `closeAfterDraining` are its destructors, and
    `security()` is `mutates`, as a `TlsStream`'s settled values are.
  - A `TlsStream` has maxon's two closes as its destructors: `close`, and `closeAfterDraining`, which an HTTP transport
    takes, and which shuts its sending and reads what the peer still sends, for a bounded time, before it closes, so that
    the close does not reset what the peer has not read. Where a program lets a stream die, `maxon fix` writes its
    `close`, the one it picks where a type has more than one destructor that takes nothing.
  - The interfaces a message reaches through `HttpClient.send` require service, where maxon's carry no such clause:
    `TlsPeerAuthenticator`, `TlsClientHelloSource`, `TlsEndpoint`, `TlsRecordCipher`, `Aead` and `CombPoints` (the first two
    of them declared in files brought over from maxon's, which add the clause). So a message may make an http or an
    https request (`E3221` would refuse the calls through them as calls it cannot see), and a custom authenticator, or any
    other type that implements one of them, may sleep and do I/O but may not wait on another party (`E3210`, `E3221`, `E3957`
    at its conformance; see "An interface that requires service" in SUBSET.md).
  - `HttpServer.bindTls(host, port:, options:)` is maxon's, offering ALPN `http/1.1`, but its connections are this server's:
    each is the service that reads its socket by readiness, and its TLS a `TlsConnection` (`stdlib/net/tls/TlsConnection.maxon`,
    this compiler's own), the record logic a `TlsStream` runs too, fed the bytes each read takes and giving the plaintext and the
    records to send, so an idle TLS connection holds no green thread either. Once the handshake has ended, the connection drops it, its
    configuration, entropy, peer and flows, and keeps the session alone, without the transcript (`TlsConnection.settle`,
    `TlsEstablishedEndpoint`, which answers a KeyUpdate, a ticket and a HelloRequest as the handshakes do once connected); a
    handshake makes its TLS 1.2 flow only once a hello settles on TLS 1.2. The handshake runs under the head deadline, a
    TLS failure sends its alert and closes, a peer's close_notify is the end of the connection, a linger and a close send a
    close_notify first, and a file is read in records of 16 KiB, sealed, and sent four records a write, where a plain
    connection sends it by `sendfile`. The listener is taken apart (`TlsListener.apart`, a `TlsListenerParts`), and its
    connections share its settings.
- **The HTTP server is this compiler's own design, not the old compiler's** (`stdlib/net/http`). `HttpServer.bind(host, port:)`
  gives a linear server that `close()` or `serve(handler, config:)` ends, `config` a `ServerConfig.create()` where it is left
  out; `serve` gives an `HttpServing`, which holds the owner of the accept loop, so it cannot be dropped: a program ends it
  by `wait()`, which waits for the accept loop's end, or by `stop(deadlineMs)`, which
  closes the listener, closes each connection that holds no request at once, lets one whose request has begun to arrive
  finish its answer, closes those still open at the deadline, and returns once every connection has ended. The accept loop
  is a service on the listener's readiness (`acceptor.maxon`), which keeps each connection's owner in a slot table (a union
  with an empty case, emptied and filled by an exchange), learns of its end by `conn.notifyStopped(...)` and then stops the
  owner, and stops in its `finish` every connection left in the table; at `ServerConfig.maxConnections` it leaves the listener unarmed until a
  connection ends, so the kernel's backlog holds the rest. Each connection is a service of its own (`conn.maxon`), whose factory arms its socket and its head deadline under
  `self.handle`, so no message starts it, as the acceptor's factory starts accepting; it runs on its
  socket's readiness and one `Timer`, made at its first arm and moved by `reset` from phase to phase, so a phase makes no
  timer and no message, only an arm after a fire does (`rearm`); the timer runs on through the handler's call, which no
  deadline interrupts, and the fire that comes meanwhile is dropped by the arm of the phase after the answer, or found stale in
  the deferred phase. A readable message reads once where the read comes back short, which took all there was, since an arm
  posts on bytes that come after it and at once where some came before it; only a read that fills its 16 KiB chunk is followed
  by another, so a kept request costs one read system call. A connection that has sent no byte of a head when its head deadline passes is closed with no 408, as an
  idle one is. Around the handler, whose call through the frozen box is one indirect call, a kept request does roughly 20 to 30
  atomic operations, none of them contended at 4 processors and together under 1% of the samples (bench/README.md, "Requests
  a second"): the count of the service's handle that each message takes and drops, each posted record's hold on the service,
  the lock of the service's list of armed records, the event entry's compare-exchange and the scheduler's count of waiters
  at each arm, the queue's link of each message, and the timer's lock at each reset. `ServerConfig` holds the limits and deadlines, sized for clients that misbehave by
  bug, not for attackers. A request's head is parsed in place over the bytes that have come (`requestHead.maxon`,
  `parseRequestHead`, giving a `RequestHead`): its fields are ranges of one copy of the head, their names matched without regard
  to case against the bytes, and a target or a value becomes a String when it is asked for. The ranges are read into a
  `HeadFields` that the connection keeps from one request to the next, so their room is made once a connection, and each head
  keeps a copy of its own. A handler lists the fields in the order they
  came by index, `fieldCount()`, `fieldName(i)` and `fieldValue(i)`, each name and value an `HttpFieldName` and an
  `HttpFieldValue`, as an answer's fields are, made when it is asked for: the common case the name spells in any case (so a
  handler matches on `head.fieldName(i)`), or `custom` with its text as it came, and the common case the value is exactly, or
  `text` with its text. So the walk allocates nothing and a request whose fields are never listed pays nothing for it (an
  iterator would be a record, a box of its own). `field(name)` takes an `HttpFieldName` and compares it with the bytes that
  came, in place and without regard to case: a common one by its usual spelling, a custom one by its text; `hasField(name)`
  says whether there is one, compared the same way, and allocates nothing. A folded header line (obs-fold) in a request or
  its chunked trailers is joined to the line above it with one space before the value is read and judged, its bytes counted
  and its lines counted as one, as in Go's server and `HttpClient`; a fold with no line above it is a 400. Framing is strict:
  a bare CR or LF, whitespace before a colon, a control byte in a value, two Content-Lengths, Content-Length beside
  Transfer-Encoding, an HTTP/1.1 request with no Host, any request with two, a Host that is not a host and an optional port
  (userinfo, a path, a list, whitespace or an empty value: RFC 9112 §3.2), an absolute-form target whose authority is not
  such a host, and a last transfer coding that is not chunked, chunked twice and chunked in HTTP/1.0 (RFC 9112 §6.1, §6.3)
  are each a 400; another coding before one chunked is a 501, as an unknown method is, and a method longer than 34 bytes, which
  is answered as soon as its bytes have come; a version
  other than 1 is a 505, an expectation other than 100-continue a 417, a request line past its cap a 414, a head past its caps
  a 431 and a body past its cap a 413, answered from the head. `Expect: 100-continue` is answered `100 Continue` once a read of the body
  would wait with none of it come, and the answer to a HEAD carries its head alone. A connection is kept alive after an answer (RFC 9112 §9.3), idle
  under `ServerConfig.idleTimeoutMs`, whose next request's head deadline runs from its first byte, and is armed only where
  the head has not come whole in the message that read that byte: a request read whole moves no timer but the idle wait's.
  It keeps the buffer its
  requests are read into from an answer to the next request, so a kept request reads with no allocation, until it has been
  idle for real: `IdleBufferGraceMs` (1 s) into its idle wait, the first stretch of the wait the one timer runs, it gives the
  buffer back, and the one its answers are written into, and runs the rest of the wait, so a connection idle past the grace
  holds no buffer (a million of them hold none; a million that each answered within the last second hold at most the 16 KiB
  of a read and their last answer, its head and a body of at most 16 KiB, each). It closes after the answer
  only where the request said `Connection: close`, was HTTP/1.0 without `keep-alive` (an HTTP/1.0 one kept is answered
  `Connection: keep-alive`), was refused, or the server is stopping, and a stop closes an idle connection at once. Pipelined
  requests are answered in order: the bytes past a request are parsed as the next one in the same message, before the socket
  is armed again, where they lie (`parseRequestHead(bytes, from:)`), so no request's bytes are copied for those before it;
  the bytes of answered requests are dropped once, when a read leaves a request unfinished behind them or the last is
  answered. A request's body is copied once out of the bytes that have come, as a `ByteArray`. A request whose body has
  come with its head, or that has none, is answered at once, its head never held for the body and its body deadline never
  armed. A chunked body (RFC 9112 §7.1,
  `chunked.maxon`) is decoded in place as it comes: each chunk's data is moved down over the framing before it, and what is
  left of the framing is dropped after each read, so nothing is allocated per chunk and the bytes kept are the body's and at
  most one line not yet whole; the handler is given it whole, as a body of a Content-Length, under the same cap (413, at the
  size line that would pass it) and body deadline (408). It is strict: a size is at most 16 hex digits alone, an extension a
  token name and an optional token or quoted value, ignored, with whitespace only around its semicolon and `=`, a size line at
  most 4096 bytes, every line ended by CRLF, a chunk's data followed by CRLF, and each is a 400 otherwise; the trailer fields
  are read as a head's are and dropped, under the head's caps (431). Every answer carries a Date field after its status line (RFC 9110
  §6.6.1), the second it was sent in as an IMF-fixdate. The head holds a placeholder of its 29 bytes, and the send writes the field
  over it in the buffer the head is sent from (`__Builtins.httpDateInto(buffer, at)`, the runtime's `osHttpDateInto`,
  `runtime/httpdate.maxon`), copied out of the running processor's own Date field, which that processor formats again only on
  its first answer of a new second, from the clock read the answer makes (on Linux the vDSO's `clock_gettime` into a timespec of the reading
  function's frame): no String and no allocation for it, no timer refreshes it and no connection holds one for it. An answer is
  written into the buffer the connection's `Wire` keeps (`headWriter.maxon`, `writeAnswerHead`): its head, of literals, the
  code's digits and the reason, and its body behind it where that is at most 16 KiB (`MostCopiedBodyBytes`), so it leaves in
  one send from one buffer and writing it makes no String; a longer body is sent from its own bytes behind the head, in one
  vectored send. A connection that closes after an answer lingers first (RFC 9112 §9.6): it shuts its sending and reads and
  drops what its client still sends, for at most `lingerMs` and `lingerBytes`, so the close does not reset the answer before
  the client reads it. There is no drain of an unread body after an answer kept alive, and so no setting for one: every body
  is read whole before the handler is called and a refusal from the head closes, so no answer leaves a body unread; the drain
  comes with bodies streamed to the handler. maxon's `accept()`, `HttpServerLimits`, `HttpServeEnd` and accept deadline (`setAcceptDeadline`, ending `serve` as `acceptDeadlinePassed`) are not provided.
- **The HTTP server's deferred speed-ups** (a byte-view append, further allocation work, `zeroRange` removal) are not made (#435).
- **An absolute-form target decides a request's host** (RFC 9112 §3.2.2; SMUG-ABSOLUTE-URI-HOST-MISMATCH). The parser makes the
  target's authority the value of the head's Host line, by moving the line's range to it, so `field`, `hasField` and
  `fieldValue(i)` give one host, the target's, and the request that has another target pays nothing. The Host that came must
  still be one and a host, and `target()` is as it was sent. An HTTP/1.0 request with no Host line is given none.
- **Where RFC 9110 and RFC 9112 say SHOULD or MAY, the server's choices** (the cases Http11Probe and h1spec raised; every
  MUST they test is met and has its test in `tests/run`):
  - A transfer coding that is not known is a 501 where chunked is last (RFC 9112 §6.1, SHOULD), and a 400 where it is not
    (§6.3, MUST).
  - An empty member of a Transfer-Encoding list is a 400, while a Connection and an Expect may hold 16 of them in one head
    (RFC 9110 §5.6.1 asks for a few in every list): a proxy that does not pass over it frames `chunked,` otherwise, and Go
    refuses it too.
  - Two Content-Length lines, and a list of lengths, are a 400 also where the lengths are equal, which RFC 9112 §6.3 lets a
    recipient read as one.
  - An unknown method is a 501 (RFC 9110 §9.1, SHOULD), and so is a method past 34 bytes (RFC 9112 §3, SHOULD;
    MAL-LONG-METHOD). A request line may have 8192 bytes, `maxRequestLineBytes` (§3 recommends 8000 at least).
  - Up to four empty lines before a request line are skipped (RFC 9112 §2.2: SHOULD ignore at least one; COMP-LEADING-CRLF).
  - A target is handed to the handler as it was sent: a fragment, a backslash and a percent-escape of NUL or CRLF are not
    refused, and no escape is decoded (RFC9112-3.2-FRAGMENT-IN-TARGET, MAL-URL-BACKSLASH, MAL-URL-PERCENT-NULL, -CRLF).
  - A Content-Length with leading zeros is its decimal value (RFC 9110 §8.6 is `1*DIGIT`), and whitespace around any field
    value is not part of it (RFC 9110 §5.5) (SMUG-CL-LEADING-ZEROS, -DOUBLE-ZERO, -LEADING-ZEROS-OCTAL, -TRAILING-SPACE,
    -EXTRA-LEADING-SP, MAL-CL-TAB-BEFORE-VALUE). A field named `Transfer_Encoding` is not Transfer-Encoding, so a request with it
    and a Content-Length is framed by the length (SMUG-TRANSFER_ENCODING).
  - A body on GET, HEAD or OPTIONS is read by its framing and given to the handler (RFC 9110 §9.3.1, MAY;
    COMP-GET-WITH-CL-BODY, SMUG-HEAD-CL-BODY, SMUG-OPTIONS-CL-BODY). The bytes after a body are the next request's, so a byte
    past a `Content-Length: 0` begins it (SMUG-CL0-BODY-POISON: `XGET` is a 501).
  - An HTTP/1.0 request with no Host is served (RFC 9112 §3.2 asks it of HTTP/1.1; COMP-HTTP10-NO-HOST), but not one with two
    or with one that is not a host, and HTTP/1.2 is
    served as HTTP/1.1 (RFC 9110 §2.5; COMP-HTTP12-VERSION).
  - A chunked body's trailer fields are dropped, never merged into the head (RFC 9112 §7.1.2, MAY; SMUG-TRAILER-CL, -TE,
    -HOST, -AUTH, -CONTENT-TYPE). `Expect: 100-continue` sends no 100 where the body came with the head (SMUG-EXPECT-100-CL).
  - The Date field is sent on every final answer, a 5xx included (RFC 9110 §6.6.1: MAY there), and not on a 100 Continue.
  - A bare LF is never a line end (RFC 9112 §2.2: a recipient MAY recognize one), not before the request line either, and a
    request target or a chunk extension holds only what its grammar allows (a non-ASCII byte in a target, `5;a=`, `5;=b`
    are a 400), while whitespace around the extension's `;` and `=` is accepted (RFC 9110 §5.6.3, MUST); an HTTP/1.0
    request with a Transfer-Encoding is a 400 and closes, as §6.1's faulty framing; `HTTP/0.9` is a 505; an HTTP/1.0
    request that asks to be kept alive is (http-garden found most of gunicorn, waitress, nginx, hyper and Go's net/http
    accepting, or answering otherwise, each of these).
  - What an answer says beyond its framing is the handler's: OPTIONS's Allow (COMP-OPTIONS-ALLOW), two Content-Types
    (COMP-DUPLICATE-CT), Accept (COMP-ACCEPT-NONSENSE), conditional requests (the CAP- cases), Range (MAL-RANGE-OVERLAPPING)
    and cookies (the COOK- cases, which ask an application to echo them). No upgrade is served, so an Upgrade is never a 101
    (WS-UPGRADE-INVALID-VER).
- **The HTTP client reads a response by the rules the server reads a request by**, where maxon's client is lenient. Each of
  these is `invalidResponse` (RFC 9112 §2.2, §4, §6.1, §6.3, §7.1): a status line that is not HTTP/1.x's, or whose reason
  holds a control byte; a `Content-Length` beside a `Transfer-Encoding`; two `Content-Length` lines or a list of lengths,
  equal or not, as at the server; a coding other than one `chunked`, whose bytes the client would hand on still coded;
  `chunked` in HTTP/1.0; and a chunk extension or a trailer line outside its grammar. A response's heads, the interim ones
  and the final one together, are at most 64 KiB, and a head and a trailer section at most the 100 lines the server takes.
  Like the server, a field line folded over several is joined with a space before its value is read and judged (RFC 9112 §5.2),
  its bytes counted and its lines counted as one. Where the client reads what the server refuses, RFC 9110 and RFC 9112 ask
  it to: up to 16 empty members of the `Transfer-Encoding` lists are passed over (RFC 9110 §5.6.1). A status line may
  leave out its reason, and up to four empty lines before it are skipped. A response to a HEAD, a 204, a 304 and an
  interim response end at their heads whatever their fields say (RFC 9112 §6.3), so a framing that is refused in another
  response is not refused in them.
- **Every line of an HTTP head has one writer** (`stdlib/net/http/headWriter.maxon`), a request's, a response's and an
  answer's, which takes values only: an `HttpMethod`, an `HttpRequestTarget` (a URL's path and query, visible ASCII), a
  `StatusCode`, an `HttpFieldName` and an `HttpFieldValue`. The predicate that makes each is the one the parser reads it by.
  `HttpHeaders` holds the same names and values, so a field is sent spelled as `HttpFieldName` spells it, and a response read
  with several `Set-Cookie` lines is sent with as many.
- **A handler answers through a linear exchange and returns the token the answer gives** (`stdlib/net/http/exchange.maxon`).
  The connection calls `admit(head RequestHead) returns HttpAdmission` on the parsed head before checking the body length,
  sending `100 Continue` or reading the body. A handler returns `accepted` or `refused(answer HttpAnswer)`. After sending
  a refusal for a request with a body the connection lingers and closes. For a complete accepted request the connection
  calls `handle(consumes exchange HttpExchange) returns HttpAnswered`, which throws nothing,
  where maxon's is `handle(exchange mutable HttpExchange) throws HttpServerError` beside `faulted(fault)`, which is gone: a
  handler answers its own failures (`return exchange.fail(StatusCode.internalServerError)`). An `HttpExchange` owns the
  request (`request`, a `RequestHead`, and `requestBody`) and the connection's socket and the answer's outcome, a `Wire`,
  which the connection moves out of its state for the call; each way to answer, `respond(answer)`,
  `respondWith(code, body:, contentType:)`, `fail(code)`, `respondFile(opened, contentType:)` (the rest of an open file, by
  the system's file send, its length stated from the open file's size and position, so the connection is kept, and the file
  closed within the call; at most the stated length is sent, on a plain connection and under TLS, and a file that ends short of
  it breaks the connection, since another program may change the file while it goes) `abandon()` (a close with no answer),
  `respondLater()` and `respondLaterWatching(clientGone)`, consumes it and gives the
  one `HttpAnswered`, linear, which only the library makes, and from which the connection takes the `Wire` back. So
  answering twice is a use after a move (`E3102`), and a handler that does not answer has no value to return: maxon's
  run-time stage checks (`alreadyResponded`), its 500 in the handler's place and its report of an unanswered request are not
  here. A handler reads the request from `exchange.request` (`method`, `target()`, `field(name)`) and `exchange.requestBody`,
  where maxon's is `exchange.request()` with `url()`, `method()` and `body()`: there is no `url()`, and a handler that wants
  one builds it from the `Host` field, `target()` and the scheme `security()` gives. **`security()` reads what the
  connection settled** (`HttpConnectionSecurity`, public: `plaintext`, or `tls(protocol, cipherSuite, applicationProtocol,
  peerCertificates)`): `public function security(mutates self) returns HttpConnectionSecurity`, which throws nothing, as
  maxon's does not (a request is read only once the handshake has completed), and which is `mutates self` where maxon's is
  not, for the reason `HttpTransport.security()` is (the settled values are read from the connection's TLS session, which
  the connection gives only `mutates`): a handler reads it from an exchange it holds in a `var`, before it answers, since an
  answer consumes the exchange. A plain connection gives `plaintext`, as maxon's does. An answer is a parking send under
  the write deadline that throws nothing: a failed send is the connection's, which closes. The connection states each
  answer's length and its `Connection` field, as its keep-alive says. **An answer is sendable by the types of its parts**
  (`stdlib/net/http/answer.maxon`), so answering has no failure of its own and maxon's
  `invalidResponse` throw is gone: `respond` takes an `HttpAnswer` (a status, `HttpFields` and a body), the server's own,
  where maxon's takes the client's `HttpResponse`, which the client keeps. A field's name is an `HttpFieldName`, a union of
  a case for each common name (`accept`, `acceptEncoding`, `acceptLanguage`, `authorization`, `cacheControl`, `connection`,
  `contentDisposition`, `contentEncoding`, `contentLength`, `contentType`, `cookie`, `date`, `etag`, `expires`, `host`,
  `ifModifiedSince`, `ifNoneMatch`, `lastModified`, `location`, `origin`, `range`, `referer`, `server`, `setCookie`,
  `transferEncoding`, `userAgent`, `vary`, `xForwardedFor`) and `custom(name HttpCustomName)`, and its value an
  `HttpFieldValue`, a union of the common values (`plainText`, `html`, `css` and `javascript`, each with `charset=utf-8`,
  `json`, `octetStream`, `formUrlEncoded`, `noCache`, `noStore`) and `text(value HttpCustomValue)`. The custom types are
  opaque and have no public constructor: only `of` makes one from run-time text, `HttpFieldName.of(text)` (token bytes only)
  and `HttpFieldValue.of(text)` (no control byte but a tab), which throw `HttpFieldError` where the handler makes the part and can
  answer otherwise, and `from` from a literal, `HttpFieldName from "X-Made-By"`, which panics where `of` would throw.
  Each has one representation: text that spells a common name in any case is its case (`HttpFieldName from
  "Content-Type"` is `.contentType`), and a value that is a common one exactly is its case, so a part compares by `equals`
  (`Equatable`; `==` of union values is `E3066`, as in maxon) and hashes (`Hashable`), a custom name without regard to
  case, so either is a key of a `Map`. `name()` and `value()` give a common case's literal, which allocates nothing, or the custom text; the head
  writer writes those bytes. A module-level `let` holds a common case (`let Kind = HttpFieldName.contentType`) or a part written
  from a literal (`let MadeBy = HttpFieldName from "X-Made-By"`), which maxon's `from` allows there whatever `init` runs, so
  a handler names its parts as constants of its module. `HttpFields` sends its fields in name order, without regard to case, those of one name in the order they were added, and
  one that the connection writes itself (Date, Content-Length, Transfer-Encoding, Connection) goes as the handler gave it, in
  place of the connection's; there is no
  custom reason, an answer's reason being its status's (`reasonPhraseOf`); `respondWith`'s and `respondFile`'s
  `contentType` is an `HttpFieldValue`; and a body given with a status that has none (204, 304) is left out, the head sent
  and the connection kept. A handler in this style:

  <!-- within:
  service Tally has stopPolicy Drain
  	var seen as Count

  	static function create() returns Tally
  		return Tally{seen: 0}
  	end 'create'

  	export function record(mutates self) returns Count has backlogPolicy Keep
  		self.seen = try self.seen + 1 otherwise panic("out of range")
  		return self.seen
  	end 'record'
  end 'Tally'

  ...
  -->
  ```maxon fragment
  let MadeBy = HttpFieldName from "X-Made-By"

  let TheHandler = HttpFieldValue from "the handler"

  let RequestField = HttpFieldName from "X-Request"

  type Site implements HttpHandler
  	let tally as Tally.handle

  	static function create(tally Tally.handle) returns Self
  		return Self{tally: tally.clone()}
  	end 'create'

  	function admit(head RequestHead) returns HttpAdmission
  		return HttpAdmission.accepted
  	end 'admit'

  	function handle(consumes exchange HttpExchange) returns HttpAnswered
  		_ = try self.tally.record() otherwise return exchange.fail(StatusCode.serviceUnavailable)
  		let by = try exchange.request.field(RequestField) otherwise "nobody"
  		var fields = HttpFields.create()
  		fields.add(MadeBy, value: TheHandler)
  		fields.add(HttpFieldName.cacheControl, value: HttpFieldValue.noStore)
  		return exchange.respond(HttpAnswer.create(StatusCode.ok, fields: fields, body: "made for {by}"))
  	end 'handle'
  end 'Site'
  ```
 A
  `StatusCode` is a final status: `HttpStatusNumber` is 200 to 999, where maxon's is 100 to 999, so no answer carries an
  informational status, which only the connection sends (100 Continue), and no response a client gives its caller is one
  (the client skips an interim response, as maxon's does, and refuses a 101). The handler is shared frozen by every
  connection (`server.serve(freeze(Hello.create()))`), one count per connection, and is read only; a
  connection calls it in its own message, which `HttpHandler`'s `requires service` allows, so a handler waits on no service
  and names a policy for each kind it sends (`E3210`, `E3957`). A handler that must consult a service defers its answer:
  `let (responder, answered) = exchange.respondLater()` gives a linear `HttpResponder` beside the `HttpAnswered` it returns,
  and whoever holds the responder answers by one of `respond`, `respondWith`, `fail`, `openStream` and `abandon`, each of
  which ends it, so a responder dropped unanswered is refused at compile time (`E3919`); maxon's responder is linear too, but
  its answer may fail (`HttpResponderError.notSent`, which hands the responder back) and here it does not: an answer is a
  message to the connection (`Conn.deliver`, `has backlogPolicy Latest`) that keeps no reply, the connection writes it and a
  failed send is the connection's, and an answer to a connection that has ended goes nowhere. While it waits, the connection
  runs no timer (a deadline on the deferred work is the answering service's) and reads nothing unless its client is watched,
  so a request pipelined behind the deferred one is answered after it, in order; a stop lets it wait for the answer, and its
  deadline closes it. The connection's own handle is taken once per message, and an exchange lends it to `respondLater`, so
  only a deferred answer costs a count of it.
  **An answer sent in parts** is `responder.openStream(code, fields:)`, which gives a linear `HttpStream` that `finish()` or
  `abandon()` ends: the head goes at once with `Transfer-Encoding: chunked`, each `send(text)` is one chunk of its own, and
  `finish` writes the last chunk and keeps the connection, while `abandon` closes without it, so that a client can tell the
  body is unfinished (an HTTP/1.0 client, which takes no transfer coding, gets bare parts and a close either way). Each part
  is a message the connection keeps (`has backlogPolicy Keep`), so a client that reads slowly slows the service that sends.
  **A handler that defers may watch its client**: `respondLaterWatching(clientGone)` takes a `services.PostedMessage` that
  the connection posts once when the client's input ends or fails, a half-close among them, or a write of the stream fails.
  The connection then reads while it waits, keeping what comes for after the answer, up to `maxHeadBytes` and
  `maxBodyBytes` together; a connection that is not watched reads nothing, and costs what it costs without the option.
  A responder may be sent to a service in a message, under the rules of a kind that carries a value that cannot be dropped:
  the kind takes it `consumes` (`E3966`), names no policy or `has backlogPolicy Keep` (`E3967`), is not posted (`E3968`), and is
  sent through the service's own handle or the handle of an interface whose requirement takes the responder as declared
  (`E3177`). On a service whose stop policy may drop a message the kind has an unrun body, which answers the responder.
  So a service that receives responders is a Keep service. A send to it that fails gives
  the responder back to the sender in the message's own error (`Auth.check.sendError`, case `serviceStopped`), which
  must answer it, for example with `fail(StatusCode.serviceUnavailable)`.
- **There is no TEST-NET-1 short-circuit.** this compiler has no TEST-NET-1 short-circuit; a connect dials as Go's does and the OS's timeout applies, where the old compiler's runtime refuses `192.0.2.0/24` without dialling.
- **A file's close throws.** maxon's `close()` throws nothing and its drop discards what the system's close reports. Here,
  as Go's `Close` does, `close()` throws it, `__ManagedFileError.writeFailed`, which `FileWriter.close` throws as
  `FileWriteError.failed` and `FileSource.close` as `FileAccessError.failed` (`FileFailure.failed`), so a program that must know
  its bytes reached the file learns it from the close as well as from the write. The file is closed whether or not the close
  throws, and a close is never made again (Linux's `EINTR` is reported, as Go reports it). A call of a close is written with
  `try`, which `maxon fix` writes in maxon's code.
- **A read of a file and a look at it throw one error, `FileAccessError`.** maxon has an enum for each of the two, both
  of the same four cases. Here `File.readText`, `readBinary`, `openRead`, `info`, `mode`, `linkMode` and `setTimes`,
  `FileSource.open` and `close`, and `FileStamp.of` throw `FileAccessError` (`notFound`, `accessDenied`, `busy`, `failed`), as
  Go has one `*PathError` for every operation on a path; a delete, a write and a rename have enums of their own, whose cases differ.
- **`Timestamp` is a record of seconds and nanoseconds, not a count of whole seconds.** maxon's is `int(0 to u64.max)`, whole
  Unix seconds. Here, as Go's `time.Time` holds a moment, it is `Timestamp{seconds, nanos}`: `seconds` a signed `UnixSeconds`
  (a time before 1970 is kept, where maxon's runtime reads it as 0 on Windows) and `nanos` a `NanosOfSecond`, 0 to 999,999,999,
  so no moment is out of its form. File times carry the nanoseconds the file system gives (Windows' multiples of 100 ns), and
  `File.setTimes` sets them to that resolution (`utimensat` on Linux and macOS). It is `Equatable` and `Comparable` by the
  seconds and then the nanoseconds, and `Stringable` as the plain, lossless decimal `1600000000.000000500` (`-4.500000000`
  before 1970). `Timestamp.fromRfc3339` reads a calendar time with an offset, and `toRfc3339()` writes it in UTC
  when the UTC year fits four digits.
  `Timestamp.create(seconds, nanos:)`, `fromUnixSeconds` and `fromUnixNanos` make one, `unixSeconds()` and `unixNanos()` (which
  throws `ArithmeticError.overflow` more than about 292 years from 1970) read it, as Go's `Unix`, `UnixNano` do. The converter
  writes `x as Timestamp` as `Timestamp.fromUnixSeconds(x)` and the read of a file's time as a count as `.seconds`.
- **`FileInfo.createdTime` is a `FileCreatedTime`, `time(stamp)` or `notReported`.** maxon's is a `Timestamp`, which on Linux is
  `st_ctime`, the inode's last change, since a struct stat has no birth time. Here a file's birth time is given where the system
  records one, and `notReported` where it does not, so a program never takes a change time for a creation time; `FileInfo.create`
  takes one.
- **On Windows `File.info` reads the file itself and follows a link, as it does on Linux and macOS.** maxon's reads the parent
  directory's record of the path (`FindFirstFileW`), which NTFS brings up to date only when the directory is next opened or the
  file closed: a directory's modified time stays where it was after a file is added to it, a file still being written has its
  old size, and a link gives its own times and a size of 0. Here it is `GetFileAttributesExW`, and for a link the file it names
  opened and asked by its handle, so a dangling link is `notFound` and a drive's root (`C:\`) has an answer. The directory's
  record serves only a system paging file, which refuses even a read of its attributes. A reparse point that is no link is
  reported as itself, as Go's `os.Stat` reports it. `File.exists`, `Directory.exists` and `Directory.isDirectory` read the same, so
  a link whose target is gone is not there, where maxon's `GetFileAttributesW` answers for the link.
- **A file, an empty directory and a link are each deleted by one type's `delete` alone,** `File`, `Directory` and `Link`, on every
  system. maxon's `File.delete` is the system's own delete of a file, which removes a link too, and on Windows its
  `Directory.delete` is `RemoveDirectoryW`, to which a link to a directory and a junction are directories to remove. Here each delete
  refuses the other two kinds by name: `FileDeleteError` has the cases `isLink` and `isDirectory`, `DirectoryDeleteError` the cases
  `isLink` and `notADirectory`, and `LinkError` the case `notALink`. On Windows each opens the entry itself, judges that handle
  and disposes through it, so the kind judged is the kind deleted. A read-only entry is still deleted, and a running executable is `busy`.
- **A delete of a path that ends in a separator answers for the directory the path leads to,** on every system. maxon gives the
  system's delete the path as spelled, so what it does to a link or a file so spelled is the system's own. Here `File.delete` of
  such a path deletes nothing, and `Directory.delete` cuts the separators before its call, so neither acts through a link.
- **`URL.resolve` gives the URL that its text parses to,** where maxon's could give a path of two slashes with no authority, whose
  text names a host: such a path is written after a dot segment, `/.//a`. RFC 3986 §3.3 forbids the first form and does not say
  what to write for it; the second is a valid path. A test holds
  `URL.parse(u.toString())` to `u` over random texts (`specs/url.md`).
- **An open file has a size and a position, which maxon's has not.** `__ManagedFile.size()` is the open file's size, by `fstat` on
  Linux and macOS and `GetFileSizeEx` on Windows, and `position()` where its next read starts, by `lseek` and `SetFilePointerEx`;
  each throws `__ManagedFileError.readFailed` where the system refuses it. maxon's `File.info` stats a path. A server states the
  length of the file it sends from them (`HttpExchange.respondFile`).
- **A file has a sync, which maxon's has not.** maxon's `__ManagedFile` and `FileWriter` have no way to force a file's data to
  its device. Here `__ManagedFile.sync()` (`mutates self`) does, and `FileWriter.sync()` over it, as Go's `File.Sync` does on
  each system: on macOS `fcntl(F_FULLFSYNC)`, which has the device write its own cache, falling back to `fsync` where the file
  system has none (`ENOTSUP`, an SMB mount's); on Linux the `fsync` system call, made again after `EINTR`; on Windows
  `FlushFileBuffers`. It throws what the system reports as `__ManagedFileError.writeFailed`, the case of a failed write or
  close, which `FileWriter.sync` throws as `FileWriteError.failed`, and the file stays open whether or not it throws. A handle
  that the system refuses to sync, as Go's does, fails the same way and is not made to succeed: a pipe or a FIFO gives the
  system's error (`EINVAL` on Linux), and on Windows a handle that was not opened to write, or a console, gives Windows' own.
- **A file can be locked, which maxon's library cannot.** `FileLock` (`stdlib/system/filelock`) is an advisory lock of a whole
  file that every process sees, Go's `cmd/go/internal/lockedfile` and `filelock` in Maxon's terms: `FileLock.acquire(path, kind:)`
  waits for a lock another holds, `FileLock.tryAcquire(path, kind:)` gives `FileLockAttempt.acquired(lock)` or `heldByAnother` at
  once, and `release()` (`destructs self`), its one destructor, gives the lock up and closes the file, so a lock is a linear
  value that every path releases or moves on (`E3919`); each throws `FileWriteError`. `FileLock.acquireAnnouncing(path, kind:, line:,
  stream:)` takes the lock as `acquire` does and, where another holds one that keeps it out, writes `line` and a newline once to
  `stream` (a `LogStream`, `standardOutput` or `standardError`) before it waits. A `FileLockKind` is `exclusive` or `shared`.
  The file is made where it is not there and never emptied (`O_RDWR|O_CREAT`, as Go's lockedfile opens one, sharing reading,
  writing and deleting on Windows as every open of a file does), and the lock is its open handle's: on Windows `LockFileEx` of every byte from offset 0 (Windows has no
  lock of a file itself, and `UnlockFileEx` gives up only the range a lock took), on Linux and macOS `flock`, the lock of the open
  file description, which no close of another descriptor of the file gives up as a POSIX record lock of `fcntl` would, made again
  after `EINTR`. A try is `LOCKFILE_FAIL_IMMEDIATELY` or `LOCK_NB`, whose `ERROR_LOCK_VIOLATION` or `EWOULDBLOCK` is
  `heldByAnother`. A wait for a lock that the program itself holds parks its green thread, so that its coroutines run
  meanwhile and the program's deadlock check sees it; a wait for another process's lock is in the blocking bracket, so the
  processor's other green threads run meanwhile. The two are told apart only on file systems that are known to give each file an
  identity of its own; on any other each wait is in the bracket ("A wait for a file's lock" in COMPILER.md). A wait that is in the system behind another process's lock stays there when
  the program then gets the lock by another wait or try, and a deadlock from then on is not reported. A second
  lock of the same file in one process is kept out as another process's is, and the system gives a lock up when its handle is closed,
  however the process ends, so a killed holder leaves no stale lock, which is why it is a lock of a file and not a named mutex.
  It holds a `__ManagedFileLock` (`managedFileLock.maxon` beside it, of the library tiers), over the rows
  `__Builtins.fileOpenLock`, `fileLock` and `fileUnlock` (`rt.file.open`, `rt.file.lock`, `rt.file.unlock`), a module of its
  own so that a program that locks nothing compiles none of it; the interpreter runs the rows on its own model of a lock of a
  file ("The interpreter" in COMPILER.md), where every wait parks the green thread until the holder unlocks or closes.
  A program that must know its bytes are on the device asks for it, as it asks for the bytes to reach the file by its close. The
  interpreter's sync succeeds, as its files have no device, and on Windows fails for a handle not opened to write.
- **There is no `SharedValue`.** maxon's `SharedValue with T` is a cell that every thread reads and writes, and no atomic
  stands in for it: Hylo has no shared mutable cell, and neither has this compiler. A setting that changes lives in one service,
  and changing it is a message. A reader that needs it on a hot path keeps its own copy, refreshed by a message (the
  `Latest` backlog policy fits), as each logger keeps its own floor and takes a root's level change by a message (see "The log
  library").
- **TraceCapture is not brought over from maxon.** The spec tests that name it are left out of `specs/`.
- **On Windows a socket's readiness is a poll of AFD, which Microsoft does not document.** An idle socket must hold no green
  thread and no request of the runtime's, as it holds none on Linux and macOS, so the event queue polls the socket through
  `\Device\Afd` (`IOCTL_AFD_POLL` on the runtime's completion port, `runtime/windows_poll.maxon`), the interface under Winsock that
  libuv, mio and wepoll use, instead of keeping an overlapped read of no bytes on each socket. The interface is stable from Windows
  Vista on, and an armed idle socket costs about 1.1 KB of nonpaged pool for it, against about 0.5 KB for a zero-byte read
  (`runtime/README.md`, "The readiness of a socket on Windows"). The runtime loads `ws2_32.dll` at the first socket and finds
  its functions by name, since a program imports from kernel32 alone. A connected or accepted socket's keepalive (15 s, 15 s,
  9 probes) is set by `TCP_KEEPIDLE`, `TCP_KEEPINTVL` and `TCP_KEEPCNT`, which Windows 10 version 1709 has (1703 for the count),
  so on an earlier Windows the keepalive stays as the system has it.
  A connect to the loopback (127/8 or `::1`) first sets `SIO_TCP_INITIAL_RTO` to no SYN retransmission, as Go's `net/fd_windows.go` does, so
  that a connect to a closed port fails at once: Windows sends the SYN again twice after the RST and the connect waits 2 s for it
  (a loopback loses no packet; before Windows 10 version 1709 the system refuses the call and the connect keeps its 2 s).
  The connect itself is `ConnectEx`'s on a socket bound to its family's wildcard, as Go's is, its outcome read from its `OVERLAPPED`:
  after Winsock's `connect` on a socket that does not wait, `getsockopt(SO_ERROR)` and `getpeername` wait 10 ms to 25 ms for Winsock's
  account of the connect in about one loopback connect in fifty.
- **Maxon's implementation limits are not refused.** Maxon refuses with `E2015` ("Unsupported: ...") programs that its own
  layout cannot carry: more than 64 argument slots or type arguments, a byte-string literal of a `Byte` wider than one byte, a
  struct-backed enum's `rawValue` read whole, a closure that calls a static dispatching through `where` constraints, a
  block `try` that moves an outer value between two throwing calls, an interface type as a container's element, a payload
  or a function type's parameter, and the like; and with other codes, a float as a type argument (`E2062`) or widened to an
  interface value (`E3121`), since its type parameter's slot and the value half of its fat pointer are general-purpose words, and a type
  parameter inferred at an interface argument (`E3181`). This compiler has none of those bounds, so it compiles them. Nor does it refuse a program's declaration of a type
  name the compiler owns (`String`, `Ordering`, `CharacterSet`, ...): a program's module is its own namespace, so its
  declaration never contests the library's, and the bare name keeps meaning the compiler's type, so a static the program declares on its own `String` is refused as `E2073`. Maxon's `E4015`, a program's declaration named as a symbol the
  compiler emits (`mrt_start`), does not arise either: every link name starts with its module (see "Link names" in COMPILER.md).
  A generic type whose methods reach an instance of itself through an ever-growing type argument that its function reads is the
  one exception: it has no finite set of instances here either, so it is refused, with `E3906` as a growing generic function is, where
  maxon has `E2015`: it is one fault, and a type written past the depth has it too; a chain that grows only a
  parameter nothing reads is one instance and compiles, as in maxon (see "Generics" in SUBSET.md, Limits).
- **A parameter is read more coarsely than a descriptor is.** Maxon keys an instance of a function by the type parameters that
  its layout descriptors read (`DescriptorDependence`, `InstantiationGraph` in its `LowerMaxonToStd`), so a chain over a parameter
  that no descriptor reads is one instance. Here the instance is keyed by the positions its function reads in the sense of
  "Generics", Limits in SUBSET.md: any value of the body, parameter or result whose type mentions the parameter is a read, even
  where that type's layout does not depend on it. A chain that grows a parameter through such a type (a field, a parameter or a
  local of a type that builds on it) is `E2015` here where maxon, whose descriptor does not read it, compiles it.
