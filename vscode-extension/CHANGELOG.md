# Changelog

Versions are `YEAR.MONTH.PATCH`, the month a release shipped, and are independent of the compiler's.

## Unreleased

### Added

- Restricted Mode: in an untrusted workspace the language server reads each project as its directory and
  runs no `.maxproj`, the Test Explorer lists and runs no test, debugging is refused, and a `maxon.serverPath`
  set in the workspace is ignored. Trusting the workspace tells the running server, which reads each project again.
- **Install** names the directory it installs the compiler into, before, during and after the install,
  and, when `claude` is on `PATH`, asks whether to install Claude Code's `maxon-lsp` plugin too.
- The capability word `frozen` and block labels have colours of their own, from the language server's
  semantic tokens.

### Changed

- Every wait on the compiler ends with its cause. A Test Explorer or spec listing still running after 180 s is
  ended, and its folder shows that it did not finish. The new setting `maxon.testExplorer.runDeadlineSeconds`
  bounds a run, which has no bound while it is unset. A listing or run past its bound has its compiler asked for
  the dump of its runtime's state, then ended by the close of its standard input (it ends every program it runs and exits; one that has not exited 6 s later is killed), and shows the command, its process
  and the dump. A listing or run whose compiler exited while a process it started still holds its output fails
  5 s later, naming the command and its process, instead of waiting for that process. A language server that
  does not answer `maxon/compiler` within 30 s fails the listing or the run, naming the request, and one that
  does not answer `maxon/listProjects` within 30 s shows the status bar's projects as unavailable, saying so.
  **Stop** ends a run's compiler the same way, without asking for a dump.

- Every `maxon` the extension starts (the language server, the debug adapter and each listing and run) is started as
  `maxon --exit-on-stdin-eof <command>` with its standard input a pipe, so it ends every program it runs and exits when
  the editor closes its input or goes. A compiler older than that flag (release 0.6.0 and before) ends at once: the
  language server and the debug adapter then say the compiler is older than the extension works with and to install the
  current Maxon, and a `maxon test` that exits with 2 says so too.

- Two Test Explorer runs of one root run at once: each `maxon test` stages and builds in a directory of its own.
  Two debug sessions of one root still take turns, since both build its one reported test binary.

- Debugging now runs through `maxon dap` (started from the session's compiler, `maxon/compiler`, with
  **Debug Test** delegating test launch and verdict to `maxon dap`'s `test` target and `maxonTestVerdict`
  event, and `stopTimeoutSeconds` bounded at 0.001–3600 s). Debugging runs on x64 Windows only until #408;
  on other hosts, launch is refused with `maxon debug`'s message.
- The extension starts the compiler's own language server, `maxon lsp`, from the compiler
  `maxon.serverPath` names, else `maxon` on `PATH`, else the install directory. In a Maxon checkout
  that compiler passes the session to the checkout's own build, and the extension asks the server which
  compiler answers the session (`maxon/compiler`) and runs tests with that one.
- A compiler without `maxon lsp`, which ends before it answers the editor, is named in one message
  offering **Install**, and the server stays stopped; no other compiler is started in its place.
- The Test Explorer and the **Maxon Spec Suite** list and run tests through the compiler:
  `maxon test --list --json` and `maxon test --json`, and `maxon spec-test --list --json` and
  `--save-results`. The extension reads no test declaration itself.
- The syntax highlighting is generated from the compiler's grammar, so it follows the current syntax.
- Every Maxon document is served by the language server, an unsaved one included, which is checked as a
  program of its own.
- The **Maxon Language Server** output channel is a log channel.

### Removed

- The `maxon.formatting.insertSpaces` and `maxon.formatting.tabSize` settings: formatting is
  `maxon fmt`'s layout, which reads no editor option.

## 2026.10.1

### Changed

- In a workspace folder that is a Maxon source checkout, the extension runs that checkout's own built
  compiler ahead of one on `PATH`, and moves to it when it is rebuilt. The compiler is looked for again
  whenever the server restarts, a workspace folder is added or removed, or `maxon.serverPath` changes.
- The status bar tooltip shows the compiler's version and path, and lists a single file by its path.
- Only a `.maxproj` marks a project. A file with no `.maxproj` above it, up to its workspace folder, is
  checked alone against the standard library, and the Test Explorer runs a test file with none as that
  file alone.

## 2026.10.0

### Added

- Debugging, on x64-windows, x64-linux, arm64-linux and arm64-macos. F5 on a `.maxon` file builds it
  with debug info and runs it under the compiler's own debug adapter, `maxon dap-server`, with no
  `launch.json` needed; a project directory or an already-built executable can be debugged too.
  Breakpoints in the gutter, with conditions, and function breakpoints; the Call Stack, with every green
  thread as a thread; the Variables pane, hover, Watch and the Debug Console; Step Over, Step Into, Step
  Out and Pause. A crash stops the session as an exception, and the program's output appears in the
  Debug Console.
- **Debug Test** in the Test Explorer. It builds each project's tests once with debug info
  (`maxon test --list --build`), debugs each selected test in turn under a copy of the same test binary
  `maxon test` runs, and reports it passed or failed from how that binary exits. Cancelling the run
  stops the live session.
- The status bar item turns yellow while the language server loads a project and lists the projects
  loading; its tooltip links to Restart and to the new **Maxon: Show Language Server Output** command.

### Changed

- Project, task and test files are `.maxproj`, `.maxtasks` and `.maxtest`, and the extension activates
  on each. The Test Explorer lists the tests in `.maxtest` files.
- Language server errors are written to the output channel instead of appearing as notifications.

## 2026.9.4

### Added

- The Test Explorer lists the `test` declarations in your project's `*.test.maxon` files and runs them
  with `maxon test`, using the compiler the language server uses. A failed assertion is shown at its own
  line, and a test that crashed, timed out, leaked or did not run says so.

### Changed

- The spec-suite explorer appears only in the Maxon compiler checkout, as its own **Maxon Spec Suite**
  controller.

### Fixed

- The status bar's project list says why it could not be read, instead of reporting that no projects are
  loaded.

### Removed

- The `label.level0` to `label.level5` semantic token colours. The language server produces no such
  tokens, so they coloured nothing; labels keep the grammar's colour.

## 2026.9.3

### Fixed

- The Compiler Explorer shows the Target IR of the program you type, or its errors with their line and
  column. Every request used to be refused by the language server, so the panel stayed empty.
- Running spec tests from the Test Explorer reports each test's result. The run passed an option the
  compiler refuses and read a report format it no longer prints, so no test was ever marked passed or
  failed.

### Removed

- The Compiler Explorer's Assembly view and its Optimized toggle, and the `Maxon: Generate Assembly
  (internal)` command. The compiler has no assembly listing and no optimization levels to choose
  between; the panel is a single Target IR view.

## 2026.9.2

### Changed

- Nothing in the extension. The version moves because 2026.9.1 was published from a release that was
  cut again, and a version already on the Marketplace cannot be published twice.

## 2026.9.1

### Changed

- The requirements section links to the installation page in Maxon's documentation. Nothing else
  in the extension changed.

## 2026.9.0

### Added

- **Install** in the compiler-not-found prompt runs Maxon's one-line installer for your account, on
  every platform, and starts the language server when it finishes. Its output is in the Maxon
  Language Server output channel.
- The extension finds a compiler installed by the install script in `~/.maxon/bin` (or
  `$MAXON_INSTALL/bin`) even when VS Code was started without your shell's `PATH`.

### Changed

- The extension installs in editors built on VS Code 1.107 or later, Antigravity included.

### Removed

- The Maxon file icon theme. Maxon files carry the language's own icon in any theme.

### Fixed

- Diagnostics, hover and completion work with an installed compiler. The language server is the
  compiler itself (`maxon lsp-server`), so it reads the standard library the compiler does, and a
  rebuilt compiler restarts it. The extension no longer keeps a `maxon-lsp` copy in its storage, and
  removes one it finds there.

## 0.1.0

The first published release, alongside Maxon 0.1.0.

### Language support

- Diagnostics, hover, go-to-definition, completion, rename, document symbols, semantic tokens and
  formatting, from the language server the compiler itself provides (`maxon lsp-server`).
- Syntax highlighting and a Spec Test explorer.

### Finding the compiler

The extension needs a `maxon` compiler; it looks in this order:

1. The `maxon.serverPath` setting, if you set one.
2. `maxon` on your `PATH` — where an installed Maxon puts itself.
3. This workspace's own build at `maxon-bin/.maxon/`, so a contributor with a built tree needs no
   configuration.

If none of those finds one, the extension offers **Locate…** to pick a compiler you already have,
rather than reporting a dead end.
