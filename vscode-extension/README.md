# Maxon Language Support (VS Code Extension)

Visual Studio Code extension that provides syntax highlighting and Language Server Protocol (LSP) support for the Maxon programming language.

## Features
- Syntax highlighting for `.maxon` sources, `.maxproj` project files, `.maxtasks` task files and
  `.maxtest` test files using a TextMate grammar
- Language Server Protocol support (completion, diagnostics, go-to-definition, etc.) from the compiler's own `maxon lsp`
- **Go to definition and hover across files, and into their members**: F12 on a name declared in another
  file of your project, or in the standard library, opens that file, and hovering one renders its
  declaration, whether top-level or a field or method of such a type. The project is the nearest
  directory above the file that holds a `.maxproj` file, searched up to the workspace folder that
  contains the file; failing that, the file is a single file, resolved against the standard library
  and itself. A file of the standard library's `stdlib/` or `runtime/` belongs to that directory's
  project. In a multi-root window every folder caps the search for its own files, and a folder added to
  the window does so at once. Hover and completion also resolve a
  receiver typed by `self`, by a call, by a `try … otherwise`, by a field of the enclosing type, by a
  `for … in` loop variable, by a chain of any of these (`a.b.c`, `a.m().n()`), by a generic-instance type alias, by
  an element taken out of a generic container, or by a service handle, which offers its service's messages
  plus `shutdown` and `clone`. A directory-qualified name (`sub.Calc.make()`) hovers and goes to definition
  as the compiler resolves it.
- **Diagnostics that know about your other files**: a name a sibling file of the project declares
  counts as declared. Each buffer is checked on its own at once; in a project with a `.maxproj`, the
  whole project is then compiled with your unsaved text, a moment after you stop typing, and the file
  shows the errors `maxon build`'s checks report on it. Outside `stdlib/` and `runtime/`, a file with no
  `.maxproj` in or above its directory is checked alone. Each project check writes an outcome line to the
  **Maxon Language Server** output channel.
- **Quick fixes**: a diagnostic the compiler has one mechanical repair for — a dropped result, an unneeded
  cast, a `var` never reassigned, an unused declaration or `export`, among others — carries a lightbulb
  that applies it to the unsaved buffer, and **Apply all *n* quick fixes in this file** applies every one
  at once. These are the repairs `maxon lint --fix` writes from the command line, and only a quick fix you
  pick edits the file.
- **Breaking changes on the `.maxproj`**: a project's `.maxproj` shows one information diagnostic for each
  breaking change made since the compiler release that last built the project, each with its fix.
- Language configuration: comment support, bracket pairing, and auto-closing pairs
- **Code formatting**: the language server's formatter, applied on save by default
- **Compiler Explorer**: View the Target IR the compiler lowers a program to
- **Test Explorer**: Discover the `test` declarations in your `*.maxtest` files and run them with `maxon test`

The language features come from the Maxon compiler itself, which serves the Language Server
Protocol (`maxon lsp`). This extension is its client.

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

A compiler without `maxon lsp` (a release before it) ends before it answers the editor. The extension
then shows one message naming that compiler, saying it has no language server, and offering
**Install**; the server stays stopped, and no other compiler is started in its place. The status bar
tooltip says the same.

**In a Maxon source checkout** (a workspace folder holding `stdlib/`, `runtime/` and `maxon-bin/`),
the compiler the extension starts passes the session to the checkout's own build,
`maxon-bin/.maxon/maxon`, and passes it again whenever that build is replaced, so the checkout is
served by the compiler built from it. That is the compiler's decision, not the extension's: the
extension asks the server which compiler answers the session (the `maxon/compiler` request) and runs
`maxon test` and `maxon spec-test` with that one. See
[The language server](https://maxon.dev/docs/cli/#the-language-server).

### From source (for working on the extension)
1. Build the compiler in the repository root (see the repository README), and put a compiler that
   has `maxon lsp` on `PATH` or in `maxon.serverPath`. In the checkout, it passes the session to
   `maxon-bin/.maxon/maxon`.

2. Install extension dependencies and compile the extension:

```powershell
cd vscode-extension
npm install
npm run compile
```

3. Package and install it, from the repository root:

```powershell
./maxon-bin/.maxon/maxon run build-extension     # vscode-extension/maxon-lsp-client.vsix
./maxon-bin/.maxon/maxon run install-extension   # packages it, then installs it into VS Code
```

Both are tasks of the repository root's `maxon.maxtasks`, and both run `npm install` first.
`install-extension` installs with the `code` command, replacing any
installed copy; VS Code puts `code` on `PATH` (on macOS, through **Shell Command: Install 'code' command
in PATH**).

## Usage
- Open a `.maxon` file in VS Code. If the LSP server binary is available and runs correctly, you should get diagnostics, code completion, and basic navigation features.
- `.maxproj`, `.maxtasks` and `.maxtest` files are Maxon documents too. A `.maxtest` file is checked with its project's other test files in view, and a `.maxon` file with the production sources only.
- A `.test` file (a spec fragment in the Maxon checkout) is highlighted as Maxon and sent to the language server whole, exactly like a `.maxon` file.
- If you only want syntax highlighting, no LSP server is required.

## Restricted Mode

A test run and a project's `.maxproj` file each run the workspace's code, so in an untrusted workspace
(VS Code's Restricted Mode) the extension keeps to the features that read it:

- **The language server reads each project as its directory.** A `.maxproj` whose targets would be
  run carries one information diagnostic saying its source list applies once the workspace is trusted.
- **A test the Test Explorer or the spec suite is asked to run** is marked with a refusal that names
  trust.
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
- `npm run package` — build a `.vsix` package using `vsce`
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

The Compiler Explorer panel shows the Target IR the compiler lowers a program to — the same text `maxon build --emit-ir` writes, for your program's own functions. It compiles for the machine VS Code runs on, and nothing is written to disk.

### Opening the Compiler Explorer

1. Open the Command Palette (**Ctrl+Shift+P** / **Cmd+Shift+P**)
2. Run **Maxon: Open Compiler Explorer**

### Using the Panel

Type or paste a whole program into the **Source** pane. The **Target IR** pane updates shortly after you stop typing. If the program does not compile, the pane lists each error with its line and column instead.

## Test Explorer

The extension contributes a **Maxon Tests** controller to VS Code's Test Explorer. It lists every
`test '<name>'` declaration in the workspace's `*.maxtest` files, one node per file with its tests
beneath it, and runs them with [`maxon test`](https://maxon.dev/docs/cli/#maxon-test) — the compiler the
language server names for its session (see [Finding the compiler](#finding-the-compiler)). The tests are
listed even when no compiler is found; running them then reports that none was, or why the language
server is not running.

### Discovery

Test files are read from disk, and the tree follows them as they are created, saved and deleted. A file
beneath a directory holding a `.maxonignore` is not listed, because no `maxon test` run compiles it. The
refresh button in the Test Explorer re-reads every test file. A rescan that follows a `.maxonignore`
being added or removed re-reads only the files whose size or modification time changed.

### Which project a test runs in

A test file's project is the nearest directory holding a `.maxproj`, from the file's own directory up to
the workspace folder, and the test runs as `maxon test <that directory>`, which compiles the project's
sources together with their tests as one program: the `sources` its `.maxproj` target lists, or every
`.maxon` file beneath the directory when the `.maxproj` declares no target. A project with several
targets is refused there, listing them, because the run names none. A test file with no `.maxproj` there runs alone,
as `maxon test <file>`: it is compiled with the library tiers and nothing else, as the language server
checks it. So `lib/math.maxtest` runs with the whole project when an `app.maxproj` sits at the root, and
by itself when nothing marks a project.

The compiler runs in the workspace folder, so a relative path inside a test means what it means in a
terminal opened there.

### Running

Each project, or lone test file, the selection touches is one invocation:

```text
maxon test <project or file> --json [--filter=<patterns>]
```

Running every test of a project or file passes no filter. Otherwise the filter names each file whose tests are
all selected by its path, and each other selected test by its name. The compiler matches a pattern as a
case-insensitive substring, so the run may include more tests than you selected; only the selected
ones are reported.

### Results

`--json` prints one report, which the extension matches to the tree by file and test name:

| `state` | Test Explorer |
|---------|---------------|
| `passed` | passed, with its duration |
| `failed` | failed, with the assertion's output, located at the assertion's line |
| `crashed`, `timedOut`, `leaked` | failed, saying which |
| `didNotRun` | errored |

A test that threw an error nothing caught names the error, and points at where it was thrown when that
file exists. Anything a test printed goes to the run's output.

When `maxon test` exits with code 2 it could not run at all — a compile error, most often — and every
test in that project is errored with what it printed. A selected test missing from the report is errored
too, with the report's reason when it ran nothing: the compiler reads saved files, so a test that is not
saved yet is not in it.

### The spec suite

When the language server's session is for a Maxon compiler checkout (`maxon/compiler` names one), a
second controller, **Maxon Spec Suite**, lists the `<!-- test: name -->` markers in that checkout's
`specs/*.md` under one node per spec, and runs them with `spec-test` of the compiler the server names,
that checkout's own build, in one process per run. A run of every spec passes no filter; otherwise each whole spec adds `--filter=<spec>/`
and each single test `--filter=<spec>/<test>`.
Verdicts are read from the `PASS`, `FAIL`, `SKIP` and `NOTRUN` lines on stdout; a selected test with no
verdict is skipped when the run reached its `<n> passed, <m> failed` summary, and errored with the
runner's stderr when it did not. A filter that selects nothing on this host refuses the whole run, so
every selected test is then errored with the runner's message.

## License

Licensed under either of:

- Apache License, Version 2.0 ([LICENSE-APACHE](../LICENSE-APACHE) or http://www.apache.org/licenses/LICENSE-2.0)
- MIT license ([LICENSE-MIT](../LICENSE-MIT) or http://opensource.org/licenses/MIT)

at your option.

## Notes and Troubleshooting
- Language server errors are written to the **Maxon Language Server** output channel, and the status bar
  item turns red while the server is stopped. If the server fails to start, that channel says which
  compiler it found, or that it found none. See [Finding the compiler](#finding-the-compiler).
- The status bar item turns yellow while the server loads a project, which happens when a document of
  that project opens. A project is a directory holding a `.maxproj`, `stdlib/` or `runtime/`. Its tooltip shows the compiler's version (as `maxon version` prints it, reported by
  the server when it starts) and its location, lists the projects loading and loaded, and ends with **Restart** and **Show Output** links (also the commands
  **Maxon: Restart Language Server** and **Maxon: Show Language Server Output**).
- For LSP server issues, the server's code is in `maxon-bin/lsp/`.

---
If you need help with building or testing the extension, open an issue on the repository with your platform, VS Code version, and steps to reproduce the problem.
