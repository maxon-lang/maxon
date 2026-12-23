---
title: Project Structure
description: Which files a build includes, the build manifest, ignored directories, the .maxon/ directory, and the tree lock.
sidebar:
  order: 2
---

A Maxon project is a directory of `.maxon` files marked by a `<name>.maxproj` project file at its root.
This page covers what the command-line tools read from and write into a project. The language side of
project and task files is described in [Build System](/docs/language/build-system/), and how files
map to namespaces in [Namespaces](/docs/language/namespaces/).

```text
myproject/
├── myproject.maxproj    # the project file: marks the root, describes the builds
├── myproject.maxtasks   # optional: the tasks `maxon run` offers
├── main.maxon           # the entry point (contains main)
├── utils.maxon
├── lib/
│   ├── math.maxon
│   └── io.maxon
├── pricing.maxtest      # tests: compiled by `maxon test` only
└── fixtures/
    ├── .maxonignore     # this directory is skipped
    └── sample.maxon
```

Each kind of file has its own extension, and each command reads its own kinds:

| File | Read by |
|------|---------|
| `*.maxon` | every build, `maxon check`, `maxon test` and `maxon execute` |
| `*.maxtest` | `maxon test`, beside the project's `.maxon` sources, or alone when named |
| `<name>.maxproj` | `maxon build` with no path, with a target word or with its directory, and a delegation to its directory; `maxon check`, `maxon lint` and `maxon fix` when named; `maxon lsp`, which runs its targets to learn the project's sources |
| `<name>.maxtasks` | `maxon run`; `maxon check`, `maxon lint` and `maxon fix` when named |

A directory holds one `.maxproj` file and one `.maxtasks` file at most; two of one kind in one directory
are refused, naming both. A file named `project.maxon` or `tasks.maxon` is an ordinary source file.

## Which files a build includes

`maxon build <directory>` of a directory that holds no `.maxproj` file compiles every `.maxon` file beneath the directory as
one program, one module per directory, except in the directories the walk skips (below). `.maxproj`, `.maxtasks` and `.maxtest`
files are outside every build: test sources are a separate category that only `maxon test` compiles.

### Building a directory

A directory is built one way, whether `maxon build <directory>` names it or a project file or task file delegates to it
(`Build.delegate`, [Delegating to another directory](#delegating-to-another-directory)):

- **It holds a `.maxproj` file:** its target is built as `maxon build` run inside the directory builds it, with the directory
  as the project file's working directory, so `maxon build app` and `cd app && maxon build` write the same output. The one
  target is built where it declares one, and several are listed and refused; a delegation's `target:` picks one of them.
- **It holds none:** the directory is its own root, compiled as one program (above) to `<directory>/<directory name>` with the
  target's extension unless `--output=` names the output. No target can be asked for there: a delegation that names one
  is refused, `` error: <file> asks for the target `<word>` of `<directory>`, which holds no `.maxproj` file, so it has no
  targets: drop `target:`, or give `<directory>` a project file ``.

A file is always compiled as it is; `maxon build app.maxon` compiles that file whatever project file sits beside it.

**One project per tree.** A `.maxproj` file inside the tree of another project is refused with
`E2074`, whichever of the two projects is built, and `maxon init` refuses to create one there. A nested project file is refused
before any target of it runs, whether `build` or the language server reads it.

The standard library is part of every compilation; the compiler finds it by walking up from its own
executable, so nothing in the project refers to it. See the [Standard Library](/docs/stdlib/).

## The project file

`maxon build` with no path looks for the **`.maxproj`** file in the current directory, compiles it, runs
the chosen target, and performs the build that target describes.

**A project file is a program.** It is ordinary Maxon with the whole standard library available, so a
build can compute what it compiles (read a directory, choose by host, derive a version from git) as well
as list it. **Its targets are its exported functions of no parameters returning
`ExitCode`**, declared at the top level, outside any `#if` or in a branch of one that the project file's own compile, for this host, keeps. A non-zero return or a crash fails the build and nothing is
compiled. Every exported function of the file is a target, and every build checks all of
them when the project file compiles, before anything runs: one that declares a parameter is `E3225` and one that does
not return `ExitCode` is `E3002`. So `maxon build app` is refused when another export `helper` has the wrong shape; a helper
drops its `export`.

```maxon
// myapp.maxproj
export function build() returns ExitCode
	Build.build("src", version: "1.4.2")
	return 0
end 'build'
```

The project file is compiled **for the host**, whatever `--target` says, because this machine runs it. It is compiled on its
own (the project's other files are outside it), to an executable in the compiler's directory of temporary files that is deleted
once it has run, and every build compiles it again: there is no cache of the runner, and no build record. The compile is
**silent** apart from one line on standard output, ahead of the build's own report, `Compiled -> <path>` or `Up to date -> <path>`:

```text
Compiled the build runner (myapp.maxproj)
Compiled -> .maxon\myapp.exe
```
A project file that fails to compile prints its diagnostics and `error: <file> could not be built — the reason is above`.

### Describing a build

A target describes **one** build by calling `stdlib/system/build/Build.maxon`, which writes it as JSON to the file the
driver names in **`MAXON_BUILD_DESCRIPTION`**. The compiler reads that file back. A target or task that
describes a second build in one run is refused, as is one that describes something that is not a build.

**The description has a channel of its own so that stdout stays the program's.** A target or a task can
print whatever it likes as it works, and it streams to the caller live. With the variable unset, the
description goes to stdout, which is the one way to inspect it directly.

The program runs, and exits, before the build it describes starts. The driver names itself in
**`MAXON_COMPILER`** — the path of the compiler running the command — so a target or task can ask the
compiler that is about to build, for example which commit its `maxon version` reports.

A target whose program ends without describing a build is refused, with the program's own exit code (1 for an exit of 0) and
`error: <file> exited <code> and described no build`. A crash is named: `exited -1073741819 (0xc0000005 access violation)` on
Windows, `was killed by signal 11 (segmentation violation)` elsewhere. A program that something else ended (on Windows an exit of
`0xc0000142` or `0xc000013a`, which the system gives a program whose console went away or that Ctrl-C ended; elsewhere a kill by
SIGKILL, SIGTERM, SIGHUP or SIGINT) did nothing wrong and is refused as `error: <file> was ended from outside before it described a
build: exit code -1073741502 (0xc0000142 DLL initialization failed)` or `signal 9 (kill)`, with exit code 1. A task keeps its own exit
code in both cases. Where a task's or a target's program has the command's standard input and SIGINT, SIGTERM or SIGHUP ends it, the
command ends by that signal in place of either ([A program that a command runs](/docs/cli/#a-program-that-a-command-runs)).

| Call | Meaning |
|---|---|
| `Build.build(source, output:, debugInfo:, version:, defines:, rebuildWithOutput:, inputs:)` | Build one directory or file to one output. The common case. |
| `Build.buildWithConfig(config)` | Build one `BuildConfig`. Its `sources` must hold exactly one path: an empty list is refused, and so is more than one, which names the directory that holds them all instead |
| `Build.delegate(directory, target:, inputs:)` | Hand the whole description to another directory: a target of its `.maxproj` file, or with none the directory as its own root. |

`output` defaults to `""`, `debugInfo` to `true`, `version` to `""`, `defines` to an empty list,
`rebuildWithOutput` to `false` and `inputs` to an empty list. **A
build that states no output is written to `.maxon/<name>`**, `<name>` being the project file's name
without its extension (for a task, the `.maxtasks` file's), with the target's extension (`.exe` for Windows, none for Linux
and macOS); the compiler creates the output directory if it is missing. The keys the driver reads from the JSON are:

| Key | Type | Meaning |
|-----|------|---------|
| `output` | string, required unless `directory` | Where the executable goes; the compiler adds the target's extension where the path does not end in it. Relative to the current directory. Empty means `.maxon/<name>`. |
| `sources` | list of strings, required unless `directory` | The one file or directory to compile. |
| `directory` | string | A directory built as `maxon build <directory>` builds it: by its own `.maxproj` file, or with none as its own root. Stating it alongside `sources` or `rebuild_with_output` is refused, and so is an empty string. |
| `target` | string | With `directory`, which of the delegated project's targets to build, as `maxon build` spells it; without it, its sole one. An empty string is refused, and so is any where the directory holds no `.maxproj` file. |
| `debug_info` | `true` or `false` | Whether the description allows the `.mxdbg` sidecar (default `true`); it is written unless the command line gives `--no-debug-info`. |
| `version` | string | A dotted version stamped into the binary: a `VS_VERSIONINFO` resource on Windows and `LC_SOURCE_VERSION` on macOS. Linux binaries carry no product version. Without it, the binary reports `0.0.0.0`, and a missing component is 0. A component that is not a number is refused on every target, and one the target's field cannot hold is refused too: each Windows component holds 0 to 65535 (four at most); on macOS the first holds 0 to 16777215 and the next four 0 to 1023. |
| `defines` | list of `name=value` strings | The same as `--define=` on the command line, for every command that compiles the root: `build`, `check`, `lint`, `fix`, `test`, `interp`, `rename` and `rewrite --services` of it, and of a file of tests in it, and the language server's checks of it and its `maxon/generateIR` of a file in it. |
| `rebuild_with_output` | `true` or `false` | Run the written program with this command's own arguments once the build succeeds (default `false`). See [Building again with the written program](#building-again-with-the-written-program). |
| `inputs` | list of strings | Files besides `sources` whose contents the description depends on, resolved against the project file's directory. A build checks them and nothing else; `maxon lsp` runs the project file again when one of them appears, disappears or changes its bytes (see [The language server](/docs/cli/#the-language-server)). A directory is refused: ``error: myapp.maxproj's `inputs` holds `<entry>`, which is a directory, not a file``. |

A field that is present but malformed is **refused**, naming the key, for example
``error: myapp.maxproj's `sources` is not a list of strings``.

### Delegating to another directory

A target can hand the whole description to another directory, which is then built as `maxon build <directory>` builds it
(see [Building a directory](#building-a-directory)):

```maxon
export function build() returns ExitCode
	Build.delegate("app")
	return 0
end 'build'
```

Where the directory holds a `.maxproj` file, the compiler runs it **with the directory as its working directory**, and
resolves the relative `sources` and `output` it states against it — so the delegated project builds the
same thing whether it is reached from above or built from inside. `target:` picks one of its targets the
way `maxon build <word>` does; left empty, a project with one target builds it and one with several
lists them and refuses. Where it holds none, the directory is compiled as its own root, to `<directory>/<directory name>`,
and a `target:` is refused. The command line's `--output=`, `--target` and `--define` are
applied afterwards, as they are to a build described in place. Delegation more than eight deep
is refused as a cycle, and a directory that is not there is refused, `error: directory not found: <directory>`.

The delegated project owns the rest of the description, so a delegating one that also states `sources`
or `rebuild_with_output` is refused, naming the key:

```text
error: maxon.maxtasks states both a `directory` and `rebuild_with_output`.
A delegated build hands the whole description to that directory's `.maxproj` file; it cannot also state `rebuild_with_output` of its own.
```

### The task file

A `<name>.maxtasks` file holds the tasks `maxon run` offers in its directory. It sits
wherever tasks are wanted — beside a project file, or in a directory that is no project at all. The two
kinds of file have separate jobs:

- **The `.maxproj` file says what the project IS.** Its presence marks where a project begins and its targets describe the builds.
- **The `.maxtasks` file says what a person DOES here.** It marks nothing, so a directory of scripts
  holding one stays a directory of scripts.

Both stand apart from the program (see [Which files a build includes](#which-files-a-build-includes)). A task is an exported
function of no parameters returning `ExitCode`, asked for by its name with each `_` written `-`, but a leading `_`, which stays
`_` because a word that starts with `-` would read as an option (`_warm_up` is asked for as `_warm-up`); a name that starts
with `__` is reserved for the library tier and is never listed. The words after it are its
command line, and with no task named `maxon run` lists them. A task that describes no build ends the command with its exit
code; one that describes a build has it built with the options of `build`.

At the root of a checkout of the Maxon repository, `maxon run` runs the repository's own tasks with the release that
`tools/scripts/release-tag` names, fetched once into `.bootstrap/release/`, so that `maxon run build` builds the compiler whichever
`maxon` runs it.

### Several targets

```maxon
// myapp.maxproj
export function app() returns ExitCode
	Build.build("src")
	return 0
end 'app'

export function gen_tool() returns ExitCode
	Build.build("tools/gen.maxon", output: ".maxon/gen")
	return 0
end 'gen_tool'
```

```bash
maxon build            # with one target, builds it; with several, lists them and exits 1
maxon build app        # builds the target `app`, into .maxon/myapp.exe
maxon build gen-tool   # builds the target `gen_tool`
```

The listing spells each target as `maxon build` takes it, with each `_` written `-` but a leading one, which stays `_` since
a word that starts with `-` would read as an option (`_warm_up` is built as `maxon build _warm-up`); a name that starts with `__` is
reserved for the library tier and is never listed. A target name
**outranks a path of the same spelling**: `maxon build app` builds the target even if a directory `app/`
exists. A word no target declares is a path, so `maxon build some/file.maxon` builds that file in any
project. Two or more positionals are refused.

### The command line wins

| Command line | Described build | Result |
|--------------|-----------------|--------|
| `--output=<path>` | `output` | The command line's path |
| `--define=<name>=<value>` | `defines` | Both apply; for the same name, the command line's value wins |
| `--no-debug-info` | `debug_info` | The sidecar is written unless the command line gives the flag or the description says `false` |
| `--target=<cpu>-<os>` | *(no key)* | The built program uses the command line's target; the project file itself is always built for the host |

### Building again with the written program

A build that states `rebuild_with_output` (`Build.build(…, rebuildWithOutput: true)`) is repeated by
the program it writes. Once the build succeeds, the driver prints

```text
Repeating this build with the program it just wrote, <absolute path of the output>
```

and runs that program with this command's own arguments, word for word, in the same working directory
and with the same streams, adding `MAXON_SECOND_STAGE=1` to its environment. The command exits with
that program's exit code. A build that finds `MAXON_SECOND_STAGE` already set ends at its own output,
so the repetition happens once.

It serves a compiler building itself: a compiler emits its runtime into every program it writes, so
the compiler a build writes carries the runtime of the compiler that built it, and a second build by
the new compiler gives it its own. A program built for another target than the host's is left as
written, and the build says why:

```text
Not repeating this build with the program it wrote: dist/maxon is built for x64-linux, and this host is x64-windows.
```

### Breaking changes since the last build

A build of a target of a `.maxproj` file, and a run of its tests, reports on standard error, before it compiles, the breaking
changes made since the compiler release that last built the project, and then goes on as usual:

```text
This project was last built with maxon 0.4.0. Breaking changes since then:
0.5.0: `Utf8ByteCount`, `CodepointCount` and `Utf16UnitCount` are removed.
  Fix: use `Count`.
```

Each entry is one bullet of a `### Breaking changes` section of the [release notes](https://maxon.dev/docs/release-notes/) of a release after
the recorded one, up to this compiler's, newest first, with its fix. A project that has no record, or whose record names this
compiler's release or a later one, reports nothing. A compiler whose version is no release (`dev`, one built from a checkout)
records the newest release the notes name and reports every change after the recorded release, those under `## Unreleased`
included. The language server shows the same changes on the project file (see
[The language server](/docs/cli/#the-language-server)), and `maxon breaking-changes` prints them on standard output, or as JSON, and the
MCP server's `breaking_changes` answers them: these read the record and never write it, nor make its directory, which only a
command that records makes. A read looks in the cache root a record is written in alone (see
[Environment Variables](/docs/cli/#environment-variables)), so a record in another root is never reported.

Once the command succeeds (the build is written; every selected test passed), it records this compiler's release; a command
that fails keeps the record, so the project reports the same changes until it builds. The **compiler-version record** is one
line, the release, in the cache root and never in the project's tree, at `<cache>/projects/v1/<key>.mxpv`: `<cache>` is the
directory the build cache lives under (`<value>/maxon` for `MAXON_RUN_CACHE_ROOT`; see
[Environment Variables](/docs/cli/#environment-variables)), and
`<key>` 16 hexadecimal digits of a digest of the project directory's physical path, every symbolic link followed, so each
spelling of the project reaches one record. A record is written whole and renamed into place, only when its line changes, and
the directory keeps about 4,096 records, the least recently written going first. `maxon cache clear` deletes the records, and a
trim never does. With the cache off, or a root that cannot be made (which the command's one `warning: the build cache is off`
names), nothing is read or recorded, and a project in the system's directory of temporary files has no record, read or
written, when the cache root lies outside it, as no later build would read one; a project directory whose physical path cannot be resolved
keeps no record, which a build that succeeded says in a `warning:` without changing its exit code.

A record that cannot be read, or that names no release, refuses the command with exit 1, naming the record and the cure:

```text
error: the compiler-version record <path> holds 'banana', which is not a release version, X.Y.Z. Delete it, or run `maxon cache clear`.
```

## Which project a path is in

A directory given to `maxon test`, and a file of tests (`.maxtest`) given to `maxon test`, `maxon check`, `maxon lint`,
`maxon fix`, `maxon qualify`, `maxon rename`, `maxon rewrite --owners`, `maxon rewrite --services` or `maxon interp`, is part
of a project, and is compiled from that project's root, so its tests name the project's modules as the project's build names
them. `build`, `execute`, `debug` and `profile` refuse a file of tests, naming `maxon test`. The compiler finds the root the
same way for each of them:

- It climbs from the path (from the directory that holds it, for a file) to the outermost directory that holds a `.maxproj` file.
  Projects do not nest (see "One project per tree"), so a project file below another is no project's, and a path below both is
  part of the outer project. If a project file disappears before the compiler can read it, the outermost remaining
  project file governs the path.
- It runs that project file's targets, in the order they are declared, as far as each describes its sources, and the root is
  the first source root they describe that holds the path. A project file that declares no target has its own directory as
  the root; of its code the command reads only whether it parses, and one that does not is refused with the error.
- A project file that does not compile, or a target that fails or is refused, refuses the command with its own error. A
  command that walks many programs (`fix`, `rewrite --owners`, `rewrite --services`) prints that error, goes on with the other
  programs and exits 1.
- A path below the project file that no target's root holds is refused with `E1905`, which names the roots:

  ```text
  error E1905: /home/me/app/app.maxproj:1:1: 'tools' lies in no source root of app.maxproj, whose targets build '/home/me/app/src': name a path below one of them, or make a target build a root that holds it
  ```

- A path in a tier of the compiler's home, the `stdlib/`, `runtime/`, `scriptlib/` and `maxon-bin/` found above the running
  compiler's executable (the standard library's may be a copy staged in its place), however it is spelled (through a link to
  the tier, or to a directory above it, too: a path lies in a tier when it or one of its directories is the tier's place), is rooted at the library, the runtime or
  `maxon-bin/` as a whole; a path below `scriptlib/` is rooted at its package directory, `scriptlib/<package>`, and the
  `scriptlib/` directory itself at the scriptlib. So `maxon test stdlib/net/tls` compiles that module's tests with every
  library module, and they may name a sibling module (`net.NoDeadlineMs`) as the library's own code does. This is decided
  before any project file is looked for, and for every command that takes a program, whatever the path names: the library,
  the runtime and the scriptlib are part of every program and never one program's source, and `maxon-bin/` is a program.
  - `build`, `execute`, `interp`, `debug` and `profile` refuse a path in the library, the runtime or the scriptlib, under
    every spelling, before they load anything, with one `error:` line that names the path, the tier and the command that
    checks it, and exit 1 (the debug adapter's launch answers with the same words):

    ```text
    error: build: 'runtime/arrays.maxon' lies in the compiler's runtime at '/opt/maxon/runtime', which is part of every program and never one of its own: `maxon check /opt/maxon/runtime` checks it, and a program goes in a directory outside the compiler's home
    ```

  - `check`, `lint`, `fix`, `qualify`, `rename` and `rewrite` of such a path take its tier as a whole: `check
    runtime/arrays.maxon` is `check runtime`, `check stdlib/system/clock` is `check stdlib`, and a path below `scriptlib/` is
    `check scriptlib`.
  - A program whose root holds a tier, as a `main.maxon` written in the directory of an install that holds `stdlib/` does, or
    lies in one, is refused with `E1911` at the place of the program that reaches the tier.
- With no project file above the path, the root is the path given, and for a file of tests the directory that holds it, as
  `build` and `check` of a directory take it. A program of several modules that runs the tests of one of them states its root
  with a `.maxproj` file in the directory meant as the root; one that declares no target roots the project at its own directory.
- The files of tests below a directory given to `maxon test` belong to the project of the path given, except those that a
  `.maxproj` file or a tier of the compiler's home below it states: a directory that holds a `.maxproj` file, or lies in such
  a tier, is another project's, and its files of tests are compiled from its own root, never from the path given.

So in a project whose `app.maxproj` builds `src`, `maxon test src/lib` is compiled from the root `src`, where its directory is
the module `lib`, and `maxon test tools` is refused. With no `.maxproj` above it, `maxon test src/lib` compiles `src/lib` as the
whole program, and `maxon check src/lib/x.maxtest` the same. `maxon test <target>` tests the root that its target describes, and `build`, `check`,
`execute`, `fix` and `qualify` of a directory compile the directory as the root.

The root is decided from the path, never from how it is spelled: a relative path, the same path from the root of the drive, `.`
and no path at all are one decision. A lone word given to `maxon test` or `maxon build` names a target of the working directory's
project file where it declares one; a project file below another project's directory is no project's and names no target, so in
its directory a word that names a file or a directory is that path, part of the outer project, and any other word is refused
with that project file's `E2074`.

Each file of tests below a directory given to `maxon test` is part of the project its own directory is in, found the same way. A
file of another project than the directory's compiles from that project's root, never from the directory's: a run of the directory
is refused, naming those roots, and `--list` lists each project's tests under its own root (`roots` with `--json`).

## Ignoring directories

A build, `maxon test` and `maxon check` skip a directory whose name starts with `.` or is `bin` or `obj`, and any directory
that holds a `.maxonignore` file, with everything beneath it. The file is a flag; its contents are never read.

The marker means "do not sweep me into somebody else's program", not "this may not be compiled":
**it excludes a directory the walk discovers, and never a path you named**. `maxon build
fixtures/sample.maxon` compiles that file, and so does `maxon build fixtures` where `fixtures/` holds the marker itself. Only a
marker *below* the path you named can exclude anything. `maxon test` of a directory or a file of tests below its project's root
compiles the source of the walk from the root, which goes into each directory from the root to the path named whatever it holds,
so `maxon test app/fixtures` runs the tests of `fixtures/` with its source where it holds the marker, which keeps it out of
`maxon test app`. `maxon corpus`, `maxon fmt`, `maxon fix`, `maxon rewrite` (both its file and program walks), `maxon dupescan` and `maxon waitscan` walk a directory they are given by the same rule: they skip these
directories below it, so the staged sources of a `.maxon/` products directory and a checkout kept under a dot directory are
read by none of them, and they read a file or a directory they are given whatever its name.

## The `.maxon/` directory

`.maxon/` holds a project's build products and is safe to delete or ignore in version control:

- `maxon test` stages its build in `<project>/.maxon/test/`, and a test file's run alone in
  `<its directory>/.maxon/test/<file name>/`, under a `.maxonignore` in `.maxon/test/`: each run in a directory
  of its own there, `scratch-<space>-<pid>`, which it removes as it ends, so two runs of one directory can run at once; a
  later run removes the one a killed run left. `<space>` names the run's pid space (twelve hexadecimal digits of the SHA-256 of
  the system's name and `Process.namespace()`), and a run judges only the directories of its own space, so a run under WSL and
  one on Windows in the same checkout never remove each other's; a run on a host that names no pid space removes none.
  `--list --build` writes the binary it reports as `maxon-test` in that directory, where it outlives the run.
- A project target's build that states no output is written there, as `.maxon/<name>` for the project
  file `<name>.maxproj`, and the compiler creates the output directory if it is missing.

A plain `maxon build <directory>` of a directory with no `.maxproj` file, without `--output=`, writes the executable into the
directory, named for it (`maxon build app` writes `app/app.exe` on Windows). Pass `--output=` or build a project target
to choose the location; a directory that holds a `.maxproj` file builds its target, to the output that target states.

## How a build places its output

Every executable the compiler writes (`build`, `run`, `execute`, a runner's and a spec case's) is placed with the files
beside it that the build makes, its debug info (`<output>.mxdbg`) and its symbol map (`<output>.map`, with `--emit-map`), as
one set. The build writes the whole set into a directory of its own process in `.staging-<hex>/` beside the output, where
`<hex>` is 12 hexadecimal digits of the SHA-256 of the output's file name, then renames each file into place, the executable
last. Where the system refuses to rename a file over the one at its name, as Windows does over an executable that a program
runs, the earlier file is moved aside into the staging directory and the new one renamed in, on every system, so a build
replaces a program that is running, the compiler's own image among them. If a file cannot be placed, every file already
placed is put back, so the output's files are all the earlier ones or all the new ones; a compile that fails leaves them as
they were. What an earlier build or run left that the set has no file for is moved aside before the executable is placed,
so the new executable never lies beside it, and deleted once the set is placed: the counts of a coverage run of the earlier
executable (`<output>.mxcov`), and, where the build writes no debug info (`--no-debug-info`, `debug_info: false`), the
earlier `<output>.mxdbg`. That one is removed only where it starts as a `.mxdbg` file does, of any version: any other file
or a directory at its path stays, as does a file the build may not read. Where the system will not move one of them aside,
the build is refused as where it will not rename a file into place, and the output's files stay as they were. A `build`
that would say `Up to date` compiles where such a `.mxdbg` lies beside its output.
Whether the output can be replaced is the directory's permission, never the output's read-only mark.

The staging directory stays beside the output as its one hidden companion: it holds the lock, `lock`, that every `build` of
the output holds from before it decides whether to compile until its files are placed and its record written, so that two
builds of one output, with the build cache or without it, never place it at once; a build that finds it held says `waiting for
another build of <path>` once on standard error and waits. A lock's file is never deleted, since a build that has it open would
hold a file another build no longer finds. A process removes its own entry once it is empty. A file the system will not
remove, as a program that runs holds its executable on Windows, stays in its process's entry, and a later build of the output
removes the entries of processes that have ended, judged by whether the process runs, never by age, and never the lock;
`--log=build:debug` names one it could not remove. `run`, `execute`, the runners and the language server build to names of
their own process and take no lock.

A rename or a delete of the placement that the system refuses as busy, a file that another program such as a virus scanner
holds for a moment (on Windows), is asked again, after pauses that double from 1 ms to 100 ms, for up to 2 seconds; any other
refusal, a running executable's included, is final at once. Clearing the staging directory's leftovers asks once.

A build whose set cannot be placed fails with `E6002`, exit 1, and one line on standard error that names the output, the
step the system refused and its reason. `E6002` covers every step of the placement under an output directory that is there; a
directory missing from the output's path is the user's path, not a placement, and is refused without a code (below):

```
error E6002: could not replace the build output at <output>: <step> was refused (<reason>), so the output and the files beside it are as they were
```

A directory at the path of a file of the set is never moved or replaced: its rename is refused with the reason `a directory is at
that path, which a file cannot replace`, on every system. A build whose output path names a directory (an `--output=` that
is one, or the `<name>/<name>` that a directory is built into, on a system whose executables have no extension, where it holds
a directory of that name) is refused before it compiles, with the step `placing <output>`, and makes no staging directory.

A build whose lock cannot be made or opened is refused the same way before it compiles, with the step `locking the output
with <staging>/lock` and the system's reason, and the output is left as it was; no build places its output unlocked.

Where putting the earlier files back was refused too, the line names that refusal and where the earlier and the new files
are, to move into place by hand. A file the line names lies in the staging directory under a name that starts `stranded-`,
which no build removes: the compiler never deletes a file that `E6002` names for recovery, and it is yours to move or delete.
Any other file the compiler cannot write is `error: cannot write <path>: <reason>`, with no code. The compiler makes no directory
of the output's path but the staging directory, so a build into a directory that is not there is refused before it compiles with
`error: cannot write <output>: a directory of the path does not exist`, exit 1, and a build into a directory below one the
system will not let it search with `error: cannot write <output>: the system denies access to a directory of the path`. An
`--output=` that names no path the system can make (a URL) is refused before anything is read with
`error: cannot write <output>: it is not a path the system can name`, `<output>` as it was given.
