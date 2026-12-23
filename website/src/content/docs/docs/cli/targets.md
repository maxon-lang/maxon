---
title: Targets
description: The platforms maxon compiles for, cross-compiling, and what each target supports.
sidebar:
  order: 5
---

`--target=<arch>-<os>` (on `build`, `run`, `check`, `test` and the runners `selftest`, `corpus` and `spec-test`; `execute` takes none, as maxon's) names what a compile is for, as maxon spells it: `x64-windows`, a PE
executable that imports kernel32 (the one it makes for a program that runs a child process needs Windows 10 or later, whose ntdll
has the wait completion packets that the run watches the child's exit with: `NtCreateWaitCompletionPacket`,
`NtAssociateWaitCompletionPacket` and `NtCancelWaitCompletionPacket`; on a system without either, as Wine can be, the run stops with a
message that says so), or `x64-linux` or `arm64-linux`, a static ELF executable (`ET_EXEC` at maxon's fixed load
address, 0x400000, with no interpreter, no dynamic section and no relocation, `EM_X86_64` or `EM_AARCH64`) that calls the kernel
itself; the one it makes for a program that runs a child process needs Linux 5.3 or later, whose `pidfd_open` the run watches the child's exit with (on a kernel without it the run stops with a message that says so, and never polls instead), and `/proc` mounted, since each run's reaper is the program's own executable started again through `/proc/self/exe` (a start fails with `spawnFailed`, naming `/proc/self/exe`, where it is not). A name of no target is refused
with exit code 1 and the one line `error: unknown --target '<name>' (expected one of: x64-windows, x64-linux, arm64-linux, arm64-macos, wasm32-wasi)` on standard error, the targets in that order, as maxon's is. The default is the system the compiler runs on (`hostTarget`, the
`#if`s of `maxon-bin/driver/targets.maxon`: the architecture and the system the compiler was compiled for), and a `build` with no `--output=` names its executable with the target's extension, `.exe` or
none. The target picks the branches of every `#if` of the compile, the runtime's among them (see "The runtime" in COMPILER.md), and is part of
the key of every module in the build cache. Code generation is one IR for every target, and on each architecture one
selection and one internal convention; what differs is stated in tables (the target table `maxon-bin/backend/targets.tsv`, its target model and systems,
the ABI table `maxon-bin/backend/abi.tsv`'s imports and Linux numbers, the arm64 kernel's among them) and behind one choice per place. The target
model is generated (`maxon-bin/ast/targets_gen.maxon`): an `ast.Target` is an architecture (`ast.TargetArch`: x64, arm64 and wasm32) on a
system (`ast.TargetSystem`: Windows, Linux, macOS and Wasi), each system with its format of executable (`imageFormatOf`: PE, ELF, Mach-O, wasm), the way its programs
reach it (`systemReach`: imports, system calls or components, each refused by the backend on a system that reaches it another way),
the suffix of an executable's name, and `knownTargets`, every architecture on each system its table runs. The backend
matches on the architecture where its code is the processor's (the selection, the encoder, the entry stub; wasm32 has none of them, its code being the emitter's own, below) and on the
system's table where it is the system's: the entry stub (`entry.maxon`, `entry_linux.maxon`, `entry_arm64.maxon`,
`entry_macos.maxon`), the writer
of the executable (`buildImage`, `writePointers` and `writeImage`: `pe.maxon`, `elf.maxon` or `macho.maxon`), the host and
system call conventions (`x64HostArg(system, index:)`), and the read of a thread's context (`x64ThreadContext`, which
`x64.rules` reads; on arm64-linux `tpidr_el0` holds the context itself). The runtime's Linux source is one for both
architectures: the arm64 kernel's numbers and layouts that differ are `layout_gen.maxon`'s rows under `#if arch(arm64)`, and
the few calls that arm64's kernel lacks (`mkdir`, `unlink`, `rename`, `epoll_wait`) are made by the one relative to a
directory or with a signal mask in an `#if arch(arm64)` at their place. `maxon corpus --target=x64-linux` on Windows
compiles each test for Linux and runs its executable through WSL as the library's `Wsl.maxonRun` does (`wsl.exe --exec /bin/sh -c "exec '<launcher under /mnt/>' \"$(printf '\001maxon-launch-deadline')\" '<token>' <deadline ms> <dump grace ms> '<path under /mnt/>' '<argument>'..."`
in the default distribution, each argument in POSIX single quotes so that an empty one, which `wsl.exe` refuses, reaches
the executable, and `exec` leaving no shell in its process tree), as maxon's `targets.tsv` names a runner for each target. WSL counts as that runner only once a probe has run a program in its default distribution (`Wsl.readiness`, asked once by a run that starts executables and never by `--compile-only`): a host whose `wsl.exe` starts and runs nothing, as one with no distribution installed, has no runner for `x64-linux`, and the run is refused as for any target with no runner, naming why and the fix (`test: no runner on x64-windows starts the executables of x64-linux: WSL's default distribution did not run a program (wsl.exe exited <code>): install one (wsl --install -d Ubuntu) and start it once`). And `--target=arm64-linux` on a host that is not arm64 Linux refuses, as a target with no runner does
(its executables run only on an arm64 Linux host).

`test` and `selftest` run module tests only on the host target. For another target, pass `--compile-only`
with `--target=<arch>-<os>` to build the tests without running them.

To run `corpus` or `spec-test` with `--target=wasm32-wasi`, install Wasmtime 27.0.0 or later and put
`wasmtime` on `PATH`. A compiler running from a checkout looks first in the checkout's `vendor/wasmtime/`
and falls back to `PATH`. Only a checkout compiler suggests running `tools/scripts/fetch-vendor.sh wasmtime`
when it finds no runner. The gate and CI use the pinned copy in `vendor/wasmtime/`.

Maxon checks the version of `wasmtime` found on `PATH` and reports both the version it found and the minimum
if the tool is too old for `-S cli-exit-with-code=y`. It calls `wasmtime run -S cli-exit-with-code=y` with
one `--env NAME=VALUE` for each variable the run gives the program, then the component and its arguments.
Wasmtime passes the program none of its own variables. Maxon replaces the module's path in a trap report with
`<module>`. `spec-test --target=wasm32-wasi` checks the tests against `specs/passed.wasm32-wasi.txt`, the
target's own list of unscoped rows, which `--record-passed` writes on any host that runs the target.

Under WSL each executable starts under a launcher.
The launcher is a program of the run's own, which does nothing but call `Wsl.serveLaunch()`: a run that starts executables
through WSL compiles it for x64 Linux in its temporary directory before the first thing it starts there, its probes of the
host among them, and removes it with that directory. The launcher (`runtime/README.md`, `linux_reaper.maxon`) starts the
executable, passes it every signal, and ends as it ended, by its exit code or its signal: WSL's `Relay`, which can lose the
last output of a process it reaps among orphans it adopted, then has one child, and every orphan of the program's tree is the
launcher's, so the program's parent is `maxon-launch` under WSL as it is `maxon-reaper` in a run on Linux. A start that is
refused is reported as not started: as a native start says it where the launcher could not execute the program, and naming
the run's launcher, with the shell's status and message, where WSL's shell could not execute the launcher.
When a signal ends the program before its deadline, the launcher reports the signal number with the run's token before
raising the signal itself. The runner removes that report from standard error. This lets it distinguish a program that
exited with code 13 from one that died from SIGPIPE, even when `wsl.exe` returns 13 for both. The corpus expects 141 for
SIGPIPE (128 + 13). A dump requested at the deadline still counts as a timeout.
The executables' count of workers
reaches WSL through `WSLENV=MAXON_MAX_PROCS`, which the caller sets, and `--verify-ir` has `test` compile every program with
it. A program that the target cannot run says so with `// unsupported-targets: x64-linux` (maxon's directive of a spec
test), and a run for that target prints it as `SKIP` and counts it as not supported; `os-io`, `subprocess`,
`file-permission` and `conditional-compilation` are Windows', `os-io-on-linux`, `subprocess-on-linux` and
`file-permission-on-linux` Linux's (which macOS runs too, its paths and programs being POSIX's), as
`children-started-at-once-each-read-their-own-output-on-posix` is the twin of the cmd.exe one that WSL runs too, and the
programs that E5001 refuses for x64's register count are not arm64's, which has more registers.
A program that needs a capability of the machine it runs on says so with `// host: <capability>` (a spec test's
`<!-- host: <capability> -->`): `ipv6`, `openssl` (OpenSSL 1.1.1 or later on `PATH`) or `submillisecond-wake` (kernel waits that end
within a quarter of a millisecond). The runner probes the host once for each capability that a program it runs names, and on a host
that lacks one it prints the program as `SKIP` and names it at the end, on a line `skipped for this run or host: <program>
(<reason>)`, apart from the programs not supported on the target. A program that says `// network: live` is skipped and named so
unless the run is given `--network` or only compiles.
The two programs that listen on IPv6's wildcard, `::`, are `unsupported-targets: x64-windows`, since Windows Firewall asks the
user to allow a program that listens on a non-loopback address, once for each executable path, and each test executable has a path
of its own: no gate run raises a prompt. Every other listener of the corpus, the benchmark and the spec tests binds a loopback
address. Each of the two says in its comment how it is run by hand on Windows.
On macOS a listener on `::` with port 0 may be given a port that another program already listens on at 127.0.0.1, since the
system chooses the port of a bind of IPv6 among the ports that no IPv6 socket holds, and a listener on a wildcard (`::` or
`0.0.0.0`) at a port the caller chose binds beside such a listener, as it takes SO_REUSEADDR as Go's does. In both cases an IPv4
connection to 127.0.0.1 goes to the more specific listener, the other program's, as it does with Go's and maxon's listen. A program
whose clients are local listens on the loopback address; the two programs above accept with a deadline and listen again where the
port they were given was taken so.
The compiler cross-compiles itself: `build maxon-bin --target=x64-linux` makes a Linux compiler, which checks and builds programs
under WSL, and builds itself there to the same bytes. On Linux a compiler finds `runtime/` as on Windows and reads and
joins paths as the library's `FilePath` does there, `/` their one separator and `\` a byte of a name; its build cache is in maxon's cache root as Linux has it (`HOME`, then `TMPDIR`; see
"Build cache"), and `execute` and `test` put their executables under `TMPDIR`.

`--target=arm64-macos` builds an arm64 macOS executable. Apple's system calls are not a stable interface, so every call of
the system is one of a libSystem function: the runtime's macOS source (`macos.maxon`, `macos_green.maxon`,
`macos_subprocess.maxon`, all of it in `#if os(macOS)`, beside the Linux files they mirror) calls them by
`__Raw.callImportN("name", ...)`, the C name, and the entry stub by `arm64CallImport`. The ABI table (`maxon-bin/backend/abi.tsv`) lists the functions
a macOS executable may call (its `macos` import rows, each variadic one with the words it fixes: `open`'s mode goes on the stack, as
Apple's AAPCS64 passes every variadic argument) and macOS's numbers and layouts (its macOS rows: the flags, `struct stat`,
`struct dirent`, the errno values, `struct sigaction` of libSystem's wrapper, `stack_t`, `siginfo_t`, the `ucontext_t` whose
`uc_mcontext` points at the registers, `struct kevent`, the sizes of the pthread objects). A call is `adrp`/`ldr` of its
`__got` slot and `blr`; the link binds only the functions its live code calls, numbered in the order of those rows
(`LinkImports`), as a PE binds only the kernel32 functions its live code calls, in the order of their names. A libSystem function that fails returns -1 with the error in errno,
which the runtime's `checked` turns into -errno, so the macOS source reads its calls as the Linux source reads system calls,
and an `int` result is sign-extended from its lower half (`intResult`), which AAPCS64 leaves the upper half of undefined.
dyld calls the entry, `LC_MAIN`, as C's main: the entry keeps the word before the arguments as where the process started
(the kernel lays out the count, the arguments and the environment as Linux's does), makes the `pthread_key_create` key
whose slot of a thread's TSD array (`tpidrro_el0`) holds its context, gives the main thread its context there, moves to a
stack of the reserve, gives each thread a `sigaltstack` (with a guard page below it) and the fault handler (the action of each signal
the ABI table marks throw or panic: `SIGSEGV`, `SIGBUS`, `SIGFPE`, `SIGILL`, `SIGTRAP`, `SIGABRT`, `SIGSYS`, `SIGEMT`, `SIGQUIT`) through
libSystem's `sigaction`, whose trampoline the handlers return through, and exits by `_exit`. A worker starts in
`rt.threadStart`, which `pthread_create` runs on a stack of the reserve (`pthread_attr_setstacksize`); a parked thread
waits on a mutex and a condition of its own (macOS 13, maxon's floor, has no futex); preemption is `SIGURG` through
`pthread_kill`, as on Linux; the event queue is a kqueue whose user events (`EVFILT_USER`) break its wait and signal each user
event's event entry, and whose read and write filters (`EV_CLEAR`) report a handle's; a run of a program is `posix_spawn` with `POSIX_SPAWN_CLOEXEC_DEFAULT`.

The executable is written by `macho.maxon`, after maxon's `MachOWriter.maxon`: a PIE `MH_EXECUTE` for arm64 with 16 KB
pages, `__PAGEZERO` over the low 4 GB, `__TEXT` from the start of the file at 0x100000000 (the headers, `__text` and `__const`, the read-only data),
`__DATA` (`__data`, then `__got` on a page of its own) and `__LINKEDIT`, and 14 load commands: the four segments,
`LC_SYMTAB` and `LC_DYSYMTAB` (one local symbol of `__text`, `rt.sigreturn`, the trampoline the program's signals are
delivered through, where the program has one, which the debugger's frame walk steps out of; none otherwise), `LC_LOAD_DYLINKER`, `LC_MAIN`, `LC_UUID` (the first 16 bytes of the code's
SHA-256), `LC_LOAD_DYLIB` of libSystem, `LC_BUILD_VERSION` (macOS 13.0), `LC_SOURCE_VERSION`, `LC_DYLD_CHAINED_FIXUPS`, an empty
`LC_DYLD_EXPORTS_TRIE` and `LC_CODE_SIGNATURE`; maxon's `LC_SOURCE_VERSION` is left out, since a program here has no
version. `buildMachOImage` is given the Mach-O symbols to bind (`_exit`, the C name with the platform's underscore), one 8-byte slot of `__got` each, bound by name
through chained fixups (`DYLD_CHAINED_PTR_64_OFFSET`, `DYLD_CHAINED_IMPORT`), and `writePointers` makes each word of the
data that holds an address a chained rebase of the target's offset from the base, each page of `__DATA` a chain of its
own. `writeImage` signs a Mach-O image under its file's name, as ld64 does (`codesign.maxon`): an ad-hoc CodeDirectory
(version 0x20400, its executable segment `__TEXT`) of the SHA-256 of each 4 KB page of the file before the signature, hashed
by the library's `sha256` (`crypto/sha2`), as the build id of the code and the parts of a sharded spec run are. The output of
`build` (and of the build tasks of `run`) is linker-signed and carries no entitlement. An image the compiler builds to run
itself, in its temporary directory (`execute`, `maxon <file>.maxon`, `test`, `corpus`, `spec-test`, `selftest` and `fuzz
--native`), is plain ad-hoc instead and carries the `get-task-allow` entitlement, as a plist blob and a DER blob in the
CodeDirectory's special slots 5 and 7, so that another process of the same user may take its task, as a sampler does; macOS
takes no entitlement from a linker-signed signature. The tests of `maxon-bin/backend` build an executable that calls
`_exit(0)`, signed both ways, and one that writes through a rebased pointer and exits with a byte that another one points
to, and read them back: the load commands, the segments, the fixup chains from the page starts, and the signature's hashes
and blobs.

`--target=wasm32-wasi` builds a WebAssembly component of WASI 0.2.6, a `.wasm` file, and the compiler writes all of it: no external tool is
run or needed at build time (the release carries no `wasm-tools`). Each module's IR is translated into wasm function bodies by `backend/wasm_emit.maxon` (with
`wasm_ops.maxon` for the operations and `wasm_routines.maxon` for the drop and copy routines), with no instruction selection or
register allocation, since a function has as many locals as it wants; `wasm_link.maxon` keeps the live code and data and lays out one core
module that imports 12 fixed WASI functions and exports its memory, `cabi_realloc` and `wasi:cli/run@0.2.6#run`; and `wasm_component.maxon` wraps
that module in the envelope a runtime runs, written by the compiler's own encoder (`wasm_binary.maxon`) and the same bytes for every program but the module it embeds. A word is 64 bits and an
address 32, memory grows by the page (the host takes none back), and the frames of the functions that have slots lie on a shadow stack in it. A build for the target
takes no build cache and writes no debug info, and refuses what needs what a component has not, as `error: <option> has no wasm32-wasi implementation: <why>` and
the refused exit code of the command (1 for `build`): `--coverage` and `--heap-profile` (no sidecar places what they count), `--debugstream` (no segment to share with
a monitor), `--emit-map` (the functions of a module are numbered, not named) and `--fast-preemption` (a program is never preempted).

A program of the target is one thread with no scheduler. It writes standard output and standard error, reads its arguments and its environment, the clocks and
`Random`, sleeps (`sleep` blocks the whole program) and ends with its exit code, through the host's exit-with-code, which `ExitCode`'s range of 0 to 255 needs and the runner's
`-S cli-exit-with-code=y` allows; a panic prints `panic at <file>:<line>: <message>` and exits with 2, as on every target.
It prints no trace of the calls, since WASI gives a program no way to read its own stack and the host is told of an exit, not of a failure. A trap, such as a
recursion that outgrows the host's stack, is reported by the host in its own words and with its own exit code: Wasmtime lists the calls by the names of their functions, with no source lines. The hash tier of the target is the software one. What the 12
imports have no function for is refused at compile time with **E3104**, at the call or construct of the program's own code that lowers to a runtime entry the system has no
implementation of, or where that code names as a value a function of the library that does, and the message names the entry (`'File.readText(...)' lowers to the runtime entry '<symbol>', which has no wasm32-wasi implementation`): files and
directories, standard input, process identity and the path of the executable, `Subprocess`, sockets (`TcpClient`, `TcpListener` and what is built on them, TLS and HTTP), shared memory, the processor count and the
threads' clocks, and the scheduler: green threads, `async`, `parallel` loops, `spawn`, services and their messages, behaviours and the scheduler's queries. The runtime's own source, which shares its files with the other systems, is not refused; a call there of what the system
does not lower is a trap where it is reached. A program that drops or clones a type that leads back to itself (a linked list) uses WebAssembly's tail calls (`return_call`), so an engine without them cannot run it. To run a component directly, use `wasmtime run -S cli-exit-with-code=y <file>.wasm`, as the
runner of `corpus` and `spec-test` does (above).
