# VSCode Extension Tests

This directory contains tests for the Maxon VS Code extension.

## Test Structure

- `runTest.ts` - Entry point for running tests using @vscode/test-electron. It opens a workspace of
  two folders, the checkout root and the fixtures directory, and pins the language server to the compiler `MAXON_E2E_COMPILER` names. The
  suite refuses to run when it is unset or names no file.
- `fixturesDirectory.ts` - where the fixture projects are staged, which `runTest.ts` opens as a folder
- `processes.ts` - the listing of the running processes, which only this harness needs
- `heldDeadline.ts`, `fakeCompiler.ts` - a deadline a test passes by hand, and compilers for node that answer or ignore the ask for a dump and the end of their input
- `suite/run-ends.test.ts` - `maxon test` on a test that sleeps, its deadline passed by hand: the reason holds the compiler's dump and the test's program is gone
- `processTree.ts` - Lists the running processes and holds `runTest.ts` until none of those using the
  temporary user-data directory is left
- `suite/index.ts` - Mocha test suite configuration and test file discovery
- `suite/fixtures.ts` - the extension id (derived from `package.json`), and staging for the fixture
  projects the end-to-end tests drive the server against
- `suite/compiler-explorer.test.ts` - `maxon.generateIR` against the compiler: a program that compiles
  answered with its Target IR, and one that does not with no IR and its error at its 1-based line and column
- `suite/contributions.test.ts` - every command the manifest contributes is registered, and every token
  type of the server's legend is one VS Code colours or one the manifest contributes with a scope
- `suite/definition.test.ts` - go to definition, end to end, judged on the answer's URI
- `suite/lsp-integration.test.ts` - the rest of the language features, each one a real request, and
  `maxon/compiler` through the extension's one wrapper of it
- `suite/old-compiler.test.ts` - a compiler that refuses `maxon lsp` (a program built to exit at once),
  named in the extension's one message while the server stays stopped
- `suite/test-explorer.test.ts` - the Test Explorer and the spec suite driven through their run
  profiles: the fixtures folder listed by `maxon test <folder> --list --json`, each root it reports run
  from that root (a project with a nested project directory, two roots, a refused root, and a failure
  shown at its `failedAt`), and a spec file of the checkout listed with its `feature` by
  `spec-test --list --json`, run through its filter and read from its `--save-results` file
- `unit/` - Tests of modules that do not import `vscode`, run under plain mocha by `npm run test:unit`;
  `languageManifest.test.ts` holds the activation events, the file watcher and the Claude Code plugin's
  `.lsp.json` to the manifest's list of file extensions

## Running Tests

To run the tests:

```bash
MAXON_E2E_COMPILER=../maxon-bin/.maxon/maxon npm test
```

This will:
1. Discard `out/` and recompile, so a suite deleted from `src/` cannot go on running from a stale build
2. Run the TextMate grammar snapshot tests
3. Download a VS Code instance for testing (if not already downloaded)
4. Launch VS Code and run the end-to-end suite
5. Display test results in the console

The end-to-end tests need a built compiler, because the compiler *is* the language server:
`tools/gate.sh build --dev` (`tools\gate.ps1 build --dev` on Windows) builds `maxon-bin/.maxon/maxon` and, beside it,
`maxon-dev`, which the suite's spec tests run. Name the executable under test, under any file name, in
`MAXON_E2E_COMPILER`; nothing is searched for. `runTest.ts` pins it by setting `maxon.serverPath` in a temporary
`--user-data-dir`. The workspace's first folder is the checkout, so the compiler named passes the session to the
checkout's own build where it is not that build itself (see "Serving a checkout" in `docs/CLI_REFERENCE.md`).
`MAXON_E2E_GREP` limits the run to the
cases whose full title matches that regular expression, for example `MAXON_E2E_GREP="Go to Definition" npm test`;
a pattern that is not a regular expression, or that selects no case, fails the run. `runTests` resolves
when the process it launched exits, while the editor's helper processes can still hold files under that
directory, so
`processTree.ts` waits for every process that names the directory, and every descendant of one, to exit
before `runTest.ts` removes it; a process that outlives 180 seconds (the 120 of one listing, then 60) fails the run and is named, and the
directory is still removed. The processes waited for are those whose arguments name the directory and
their descendants. The downloaded VS Code is one copy of each version for the user, outside every checkout
(`scripts/vscodeCache.js`): `%LOCALAPPDATA%\maxon\vscode-test` on Windows, `~/Library/Caches/maxon/vscode-test` on
macOS, and `maxon/vscode-test` under `$XDG_CACHE_HOME` or `~/.cache` on Linux. `scripts/vscode-cli.js`, which the
gate's step `driver tasks` runs, takes it from there too.

Both run the newest stable VS Code that the manifest's `engines.vscode` takes, downloaded where the cache lacks it. Where that
version cannot be had, because nothing answers or a proxy refuses the connection, or where the list of versions is answered with
an error or with anything that is no list, they run the newest whole copy in the cache that `engines.vscode` takes, and with none
they fail naming the cause; an error that the server answers to the download of the version itself fails them. Where a failure is of
the network (a connection that is refused, cut or not answered, a name that is not resolved, an answer 429 or 5xx to a question
asked before the download), finding and downloading are tried again a few times with growing waits. The requests go
as the download does, through npm's proxy settings (`npm_config_https_proxy`, `npm_config_proxy`) where those are set.

## Fixtures

Each end-to-end case stages its own project under `<checkout>/temp/vscode-e2e/<case>/`, written to
disk rather than edited into an unsaved buffer — a cross-file answer is read from disk. `temp/` is
gitignored and carries a `.maxonignore`, so a fixture is in neither the repository nor any project
walk rooted above it. The runner opens the directory as the workspace's second folder, which the Test
Explorer lists by name, while its listing of the checkout skips it. The server roots the project at the fixture's own `build.maxon`, which is also
what keeps it from climbing to the checkout root and indexing the whole tree.

## Test Coverage

1. **Extension Activation** - presence, activation, language registration, manifest contributions
2. **Go to definition** - into the stdlib, into a sibling file, and within the buffer being edited
3. **Language server** - the handshake's advertised capabilities, diagnostics, hover, formatting and
   document symbols, each driven through the editor's own provider commands, and the `maxon/compiler`
   answer for the checkout
4. **Grammar** - the TextMate grammar's structure, and its snapshots (`npm run test:grammar`)
5. **A compiler without a language server** - the one message naming it, a stopped server, and the
   server running again once `maxon.serverPath` names a compiler that has one
6. **The manifest's contributions** - its commands registered, its token types coloured
7. **Compiler Explorer** - `maxon.generateIR` answered by the compiler

## Prerequisites

Before running tests, ensure dependencies are installed:

```bash
npm install
```

## Writing New Tests

To add new tests:

1. Create a new `.test.ts` file in the `suite/` directory
2. Use the Mocha TDD interface (`suite` and `test` functions)
3. Stage what the test needs with `stageProject` from `./fixtures`, and ask for the extension with
   `maxonExtension()` rather than spelling its id
4. A test that drives the server raises its own timeout; the suite default is 10 s

Example:

```typescript
import * as assert from 'assert';
import * as vscode from 'vscode';

suite('My Test Suite', () => {
    test('My Test', () => {
        assert.strictEqual(1 + 1, 2);
    });
});
```

## Troubleshooting

If tests fail to run:
1. Ensure all dependencies are installed (`npm install`)
2. Check that TypeScript compilation succeeds (`npm run compile`)
3. Verify `MAXON_E2E_COMPILER` is set and names a built compiler —
   `runTest.ts` says so and stops
4. Check console output for specific error messages
