# Maxon Language Support (VS Code Extension)

Visual Studio Code extension that provides syntax highlighting and Language Server Protocol (LSP) support for the Maxon programming language.

## Features
- Syntax highlighting for `.maxon` sources, `.maxproj` project files, `.maxtasks` task files and
  `.maxtest` test files using a TextMate grammar
- Language Server Protocol support (completion, diagnostics, go-to-definition, etc.) from the compiler's own `maxon lsp`
- **Go to definition and hover across files, and into their members**: F12 on a name declared in another
  file of your project, or in the standard library, opens that file, and hovering one renders its
  declaration as written, the comment above it and what the compiler made of it (a variable's type, a
  parameter's convention). A member resolves on the type of its receiver, as the compiler typed it.
  **Completion** after a `.` offers the members of the receiver that the file may name. Hover also says that a value read
  there was moved or lent, and at which line, and why a function may wait.
- **Across the program**: rename, find all references, find implementations, the call hierarchy and a search of the
  workspace's symbols.
- **Which project a file is in**: the outermost directory above the file, searched up to the workspace
  folder that contains it, that holds a `.maxproj` file, or the source tier of a Maxon checkout (such as `stdlib/` or
  `runtime/`) that holds it. In a trusted workspace a `.maxproj` that declares targets is run, as `maxon test` runs it, and
  the project is the source root its build describes. A file that no such directory holds, an unsaved
  buffer among them, is a program of its own, checked with the standard library. In a multi-root window
  every folder caps the search for its own files, and a folder added to the window does so at once.
- **Diagnostics that know about your other files**: a project is checked as a whole with your unsaved
  text, and each file shows what `maxon lint` reports on it. Typing stops the check that is running and
  checks again from the text as it is. Each project check writes an outcome line to the
  **Maxon Language Server** output channel.
- **Quick fixes**: a diagnostic that names a fix carries a lightbulb that applies it to the unsaved
  buffer. The fix is the one `maxon fix` makes from the command line, and where a file has several
  that are each the only change, **Fix every problem of this file that has one repair** applies them all
  at once. Only a quick fix you pick edits the file.
- **Breaking changes on the `.maxproj`**: a project's `.maxproj` shows one information diagnostic for each
  breaking change made since the compiler release that last built the project, each with its fix.
- Language configuration: comment support, bracket pairing, and auto-closing pairs
- **Code formatting**: the language server's formatter, applied on save by default
- **Compiler Explorer**: View the Target IR the compiler lowers a program to
- **Test Explorer**: The tests of your `*.maxtest` files, listed and run by `maxon test`, with a **Debug** profile (**Debug Test**) that debugs a selected test through `maxon dap`'s `test` target and reports its compiler verdict. A listing still running after 180 s is ended, and its folder shows why. A run has no bound unless you set `maxon.testExplorer.runDeadlineSeconds` (whole seconds, at least 1): past it, the compiler is asked for the dump of its runtime's state, then ended by the close of its standard input, which has it end every program it runs and exit (one that has not exited 6 s later is killed), and each test of the run shows the dump
- **Debugging**: Launch a `.maxon` file, project directory or debug-info executable through `maxon dap` using the compiler `maxon/compiler` names, with source and conditional breakpoints, function breakpoints, green-thread call stacks, Variables, Watch, hover, Debug Console, stepping and pause. Debugging runs only where `maxon debug` runs (x64 Windows, x64 and arm64 Linux and arm64 macOS); on other hosts, launch is refused with `maxon debug`'s message.
  A `launch.json` configuration of type `maxon` takes `program` (a `.maxon` file, a project directory or an executable built with
  debug info), `args`, `env`, `cwd`, `stopOnEntry`, `trace` (for the Debug Console's `trace` command), `stopTimeoutSeconds` and
  `maxProcs`.

The language and debugging features come from the Maxon compiler itself, which serves the Language Server
Protocol (`maxon lsp`) and the Debug Adapter Protocol (`maxon dap`). This extension is its client.

## Requirements
- Visual Studio Code 1.107.0 or later, or an editor built on it
- The Maxon compiler. If the extension cannot find one it offers to install it, using the same
  one-line installer as the [installation page](https://maxon.dev/docs/getting-started/installation/).

## Installation

Install **Maxon** from the [Visual Studio Marketplace](https://marketplace.visualstudio.com/items?itemName=maxon-lang.maxon-lsp-client)
or [Open VSX](https://open-vsx.org/extension/maxon-lang/maxon-lsp-client).

### Finding the compiler

The extension looks in this order:

1. The `maxon.serverPath` setting, if you set one.
2. `maxon` on your `PATH`.
3. `~/.maxon/bin` (`%USERPROFILE%\.maxon\bin` on Windows), or `$MAXON_INSTALL/bin` — where the install
   script puts it. Searched directly, because a VS Code started from the dock or the Start menu gets the
   desktop's `PATH`, without your shell profile's additions.

If none of those finds one, it offers **Install**, which runs the installer for your account into the
directory the installer reports (`~/.maxon`, `%USERPROFILE%\.maxon` on Windows, or `$MAXON_INSTALL`
when it is set), and names that directory in the prompt, the progress notification, the closing
message and the output channel; and
**Locate…**, which lets you pick a compiler you already have. When `claude` is on `PATH`, **Install** first asks
whether to install Claude Code's `maxon-lsp` plugin too, which gives Claude Code the language server.

The language server is the compiler it finds, run as `maxon lsp`. The extension searches again each
time the server restarts, when the workspace is trusted, and when `maxon.serverPath` changes, and moves
the server to the compiler that search finds.

The extension starts every `maxon` it runs as `maxon --exit-on-stdin-eof <command>`, which ends every program the command runs when its standard input closes. A compiler without `maxon lsp`, or older than that flag (release 0.6.0 and before), ends before it answers the editor. The extension
then shows one message naming that compiler, saying it is older than the extension works with or has no language server, and offering
**Install**; the server stays stopped, and no other compiler is started in its place. The status bar
tooltip says the same. A debug adapter that ends before its first message and a `maxon test` that exits with 2 say so too.

The `maxon lsp` that the extension starts passes the session to a compiler that it starts and watches.
A compiler that fails is replaced and the session goes on, and `maxon upgrade` hands the running
session over to the new compiler, with no restart of the server or of VS Code.

**In a Maxon source checkout** (a workspace folder holding `stdlib/`, `runtime/` and `maxon-bin/`),
that compiler is the checkout's own build, `maxon-bin/.maxon/maxon`, and the session is passed again
whenever that build is replaced, so the checkout is served by the compiler built from it. That is the
compiler's decision, not the extension's: the extension asks the server which compiler answers the
session (the `maxon/compiler` request): `maxon test` is run by that one, and the spec tests by the checkout's
`maxon-dev`, which the answer names. See
[The language server](https://maxon.dev/docs/cli/#the-language-server).

### From source (for working on the extension)
1. Build the compiler in the repository root (see the repository README), and put a compiler that
   has `maxon lsp` on `PATH` or in `maxon.serverPath`. In the checkout, it passes the session to
   `maxon-bin/.maxon/maxon`.

2. Install extension dependencies and compile the extension:

```powershell
cd vscode-extension
npm ci
npm run compile
```

3. Package and install it, from the repository root:

```powershell
./maxon-bin/.maxon/maxon run build-extension     # vscode-extension/extension.vsix
./maxon-bin/.maxon/maxon run install-extension   # packages it, then installs it into VS Code
```

Both are tasks of the repository root's `maxon.maxtasks`, and both run `npm ci` first, which installs what
`package-lock.json` names and leaves the checkout's tracked files as they are.
`install-extension` installs with the `code` command, replacing any
installed copy; VS Code puts `code` on `PATH` (on macOS, through **Shell Command: Install 'code' command
in PATH**). The words after the task go to `code` after the package, so a VS Code that keeps its extensions
elsewhere is named as `maxon run install-extension -- --extensions-dir <directory>`. `build-extension` takes no words.

## Usage
- Open a `.maxon` file in VS Code. Once the extension has found a compiler, you get diagnostics, completion and navigation from its language server.
- `.maxproj`, `.maxtasks` and `.maxtest` files are Maxon documents too. A `.maxtest` file is checked with its project's other test files in view, and a `.maxon` file with the production sources only.
- A `.test` file (a spec fragment in the Maxon checkout) is highlighted as Maxon and sent to the language server whole, exactly like a `.maxon` file.
- An unsaved buffer whose language is Maxon is served too, as a program of its own.
- Syntax highlighting needs no compiler.

## Restricted Mode

A test run and a project's `.maxproj` file each run the workspace's code, so in an untrusted workspace
(VS Code's Restricted Mode) the extension keeps to the features that read it:

- **The language server reads each project as its directory.** A `.maxproj` whose targets would be
  run carries one information diagnostic saying its source list applies once the workspace is trusted.
- **The Test Explorer lists no test**, since listing one runs its project's `.maxproj`, and **a test
  it or the spec suite is asked to run** is marked with a refusal that names trust.
- **Debugging is refused**, since launching a program or test builds and runs the workspace's code.
- **The compiler comes from your user `maxon.serverPath`, `PATH` or the install.** A `maxon.serverPath`
  set in the workspace is passed over, and the language server passes no checkout's session to that
  checkout's own build.

Trusting the workspace tells the running language server, which then reads each project's `.maxproj`,
and searches for the compiler again.

## Development
- Use the `watch` script during development to compile TypeScript and auto-emit changes:

```powershell
cd vscode-extension
npm run watch
```

- In VS Code, open the `vscode-extension` folder and launch the extension host via the Run/Debug panel to test and iterate quickly.

### Extension build and packaging
- `npm run compile` — compile TypeScript to JavaScript (output is `out/`)
- `npm run package` — build `extension.vsix` with `vsce`, the one packaging command: CI and the publish
  workflow run it too, on the Node version `.node-version` names
- `maxon run build-extension` and `maxon run install-extension`, at the repository root — package the
  extension, and package then install it into VS Code

## Testing
- The extension uses `@vscode/test-electron` for integration tests and `mocha` for unit testing.
- To run tests:

```powershell
cd vscode-extension
$env:MAXON_E2E_COMPILER = "..\maxon-bin\.maxon\maxon.exe"   # MAXON_E2E_COMPILER=../maxon-bin/.maxon/maxon on Linux and macOS
npm test
```

- `npm test` runs the end-to-end suite against the compiler `MAXON_E2E_COMPILER` names, and refuses to
  run without it (see `src/test/README.md`).
- `npm run test:unit` compiles the extension and runs the unit tests that need no VS Code instance
  (`src/test/unit/`), such as how a `maxon test --json` report maps onto Test Explorer results.
- `npm run test:grammar` checks the TextMate grammar against the snapshots in `test-fixtures/`.

## Code Formatting

The extension has no formatter of its own. **Format Document** (**Shift+Alt+F**, or **Shift+Option+F** on
Mac) sends `textDocument/formatting` to the language server, which re-prints the whole document with the
compiler's formatter and answers with one edit replacing all of it — or with nothing when the document is
already formatted or the formatter refuses it (an unclosed block, a keyword where a name must stand).

The extension sets `editor.formatOnSave` to `true` for Maxon files, so saving formats. Turn it off in your
settings to format only on request:

```json
{
  "[maxon]": {
    "editor.formatOnSave": false
  }
}
```

The layout is `maxon fmt`'s, which indents with tabs: the editor's `editor.insertSpaces` and
`editor.tabSize` do not change it.

## Compiler Explorer

The Compiler Explorer panel shows the Target IR the compiler lowers a program to — the same text `maxon build --emit-ir` writes: every function of the program, the runtime's and the standard library's among them. Nothing is written to disk.

### Opening the Compiler Explorer

1. Open the Command Palette (**Ctrl+Shift+P** / **Cmd+Shift+P**)
2. Run **Maxon: Open Compiler Explorer**

The panel is the view under the **Maxon** icon of the activity bar, which opens it too.

### Using the Panel

Type or paste a whole program into the **Source** pane. The **Target IR** pane updates shortly after you stop typing. If the program does not compile, the pane lists each error with its line and column instead.

## Test Explorer

The extension contributes a **Maxon Tests** controller to VS Code's Test Explorer. It shows the tests of
the workspace's `*.maxtest` files, one node per project root with its files of tests beneath it and their
tests beneath each, as the compiler the language server names for its session lists them (see
[Finding the compiler](#finding-the-compiler)), and runs them with
[`maxon test`](https://maxon.dev/docs/cli/#maxon-test) of that compiler. The extension reads no test
declaration and works out no project itself: which tests a file holds, and the root they are compiled
from, are the compiler's answers. Nothing is listed until the language server runs, and nothing in an
untrusted workspace.

### Discovery

Each workspace folder is listed by one process, run in the folder:

```text
maxon test <folder> --list --json
```

Its `roots` name every project whose files of tests the folder holds, each by its absolute `root`
(see [Which project a path is in](https://maxon.dev/docs/cli/project-structure/#which-project-a-path-is-in)):
a project file below another is no project's, so its tests are listed under the outer project's root.
Each root becomes a node, with each test it lists by `file`, `name` and `line`. A test that `#if`
leaves out of this target's build (`"leftOut": true`) is not shown, since no run can select it. The
compiler lists no file beneath a `.maxonignore` or in a `.maxon/` directory, so neither does the tree.

A root the compiler refuses to list (a project file that does not compile, or a file of tests that does
not parse) is a node with no tests that shows the compiler's message, its `refused` text, as its error.
A folder the compiler cannot list at all shows its message on the folder's node.

The tree follows the files of tests, `.maxproj` files and `.maxonignore` markers as they are created,
saved and deleted, listing the folder that holds them again, and lists a folder added to the workspace.
The refresh button lists every folder again.

### Running

Each root the selection touches is one invocation, run in that root:

```text
maxon test <root> --json [--filter=<patterns>]
```

A folder that holds other projects is never run itself, since the compiler refuses that run: only the roots
its listing reports are. Running every test of a root passes no filter, when a folder at or above the
root listed it, so that its listing named all of the root's tests. Otherwise the filter names each file whose
tests are all selected by its path as a run of the root reports it (below the root, with forward slashes),
and each other selected test by its name. The compiler matches a pattern as a case-insensitive substring, so
the run may include more tests than you selected; only the selected ones are reported. Two runs of one root
never wait for each other, since each stages and builds in a directory of its own; two debug sessions of one root
wait for each other, since both build the one binary of its `.maxon/test/` directory.

### Results

`--json` prints one report, which names the root it compiled the tests from and is matched to the tree
by file and test name:

| `state` | Test Explorer |
|---------|---------------|
| `passed` | passed, with its duration |
| `failed` | failed, with what the test printed |
| `crashed`, `timedOut`, `leaked` | failed, saying which |
| `didNotRun` | errored |

A failure is shown where the report's `failedAt` puts it: the operation of the test's body whose failure
ended the test, such as the body's call of a helper whose assertion failed, or the call that threw an
error other than `TestFailure`. A failure without `failedAt` (a crash, a timeout, a panic) is shown at
the test's declaration. A test that threw an error nothing caught names the error. Anything a test
printed goes to the run's output. A test that passed beside the other tests of its process, and whose verdict
is that of a run of it alone, says so above the failure: the report's `note`.

When `maxon test` exits with a code other than 0 or 1 it printed no report — a compile error, most
often — and every test of that root is errored with what it printed. A report whose root is not the
root the tests were listed in errors them and lists the workspace again. A selected test missing from
the report is errored too, with the report's reason when it ran nothing: the compiler reads saved
files, so a test that is not saved yet is not in it.

### The spec suite

When the language server's session is for a Maxon compiler checkout (`maxon/compiler` names one), a
second controller, **Maxon Spec Suite**, shows that checkout's spec tests as its `maxon-dev` lists them,

```text
maxon-dev spec-test --list --json
```

one node per spec file (`file`), described by the `feature` its front matter names, with its tests
(`name`, at their marker's `line`) beneath it. A test a run leaves out is shown with the reason (`leftOut`, such as `run by hand`). The listing's `root`, the
spec directory, is watched, and a spec file changed there is listed again with `--only=<file>`.

`maxon-dev` is the compiler's development program, which `gate build --dev` builds beside the checkout's `maxon`.
Where it is not built, the suite is not listed and a run says to build it.

A run is one process of `spec-test` of that `maxon-dev`, in the checkout:

```text
maxon-dev spec-test [--filter=<pattern>]... --save-results=<scratch file>
```

A run of every spec passes no filter; otherwise each whole spec file adds `--filter=<spec>/`, the part of
its tests' labels before the name, and each single test its label, `--filter=<spec>/<test>`. The results
are read from the `--save-results` file by each test's `key`: `P` passed, `F` failed with the reason the file records, `U` skipped, and `M` (run by hand)
skipped with a line in the run's output. A selected test with no result in the file is errored; a file
that is missing or not whole (a refused filter, or a run that did not end) errors every selected test
with what `spec-test` printed. The run's output is shown, never read.

## License

Licensed under either of:

- Apache License, Version 2.0 ([LICENSE-APACHE](https://github.com/maxon-lang/maxon/blob/main/LICENSE-APACHE) or http://www.apache.org/licenses/LICENSE-2.0)
- MIT license ([LICENSE-MIT](https://github.com/maxon-lang/maxon/blob/main/LICENSE-MIT) or http://opensource.org/licenses/MIT)

at your option.

## Notes and Troubleshooting
- Language server errors are written to the **Maxon Language Server** output channel, and the status bar
  item turns red while the server is stopped. If the server fails to start, that channel says which
  compiler it found, or that it found none. See [Finding the compiler](#finding-the-compiler).
- The status bar item turns yellow while the server loads a project, which happens when a document of
  that project opens (see the project rule above). Its tooltip shows the compiler's version (as `maxon version` prints it, reported by
  the server when it starts) and its location, lists the projects loading and loaded, and ends with **Restart** and **Show Output** links (also the commands
  **Maxon: Restart Language Server** and **Maxon: Show Language Server Output**).
- For LSP server issues, the server's code is in `maxon-bin/lsp/`.

---
If you need help with building or testing the extension, open an issue on the repository with your platform, VS Code version, and steps to reproduce the problem.
