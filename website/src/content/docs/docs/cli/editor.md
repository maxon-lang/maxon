---
title: Editor Support
description: The language server (maxon lsp) for editors and Claude Code, how it finds a file's project and runs a project file, and what an editor gets from the compiler's other commands.
sidebar:
  order: 6
---

`maxon lsp` is the language server. It speaks the Language Server Protocol over standard input and output, and its
diagnostics are what [`maxon lint`](/docs/cli/) prints for the same texts: it runs the same compile, the lint
rules included, over the texts of the open buffers. `maxon dap` is the Debug Adapter Protocol server, driving the debugger's session
over standard input and output; see [Debugging and Profiling](/docs/cli/debugging/).

## Starting the server

An editor starts `maxon lsp` as a language server for `.maxon`, `.maxproj`, `.maxtasks` and `.maxtest` files, and for the
`.test` spec fragments of a checkout of the compiler, and speaks to it on the process's standard input and output. It needs no
option. Claude Code starts it through the `maxon-lsp` plugin of this repository's marketplace (`claude-code-plugin/`, which
runs `maxon lsp` for those file types).

The VS Code extension, **Maxon** on the
[Visual Studio Marketplace](https://marketplace.visualstudio.com/items?itemName=maxon-lang.maxon-lsp-client) and
[Open VSX](https://open-vsx.org/extension/maxon-lang/maxon-lsp-client), starts `maxon lsp` from the compiler its
`maxon.serverPath` setting names, else from `PATH`, else from the install directory (`~/.maxon/bin`), and a compiler that is older than the extension works with, or has
no `maxon lsp`, is named in one message offering Install. It hands the server every document whose language is Maxon, an
unsaved buffer included, which the server checks as a program of its own. It also debugs programs and tests through `maxon dap`
with the compiler the language server names (`maxon/compiler`), on hosts where `maxon debug` runs (x64 Windows, x64 and arm64 Linux and arm64 macOS; on other hosts,
launch is refused with `maxon debug`'s message). Its Test Explorer lists and runs tests through `maxon test` with that compiler: a
listing has 180 s, and a run is bounded only by its `maxon.testExplorer.runDeadlineSeconds` setting (whole seconds, at least 1),
past which the compiler is asked for the dump of its runtime's state, then ended by the close of its standard input, which has it end every program it runs and exit (one that has not exited 6 s later is killed), and the tests show
the dump. Its syntax highlighting does not need the server.

Any other editor needs `maxon` on its `PATH`. When the server is started for a checkout of the compiler (a workspace folder
that holds `stdlib/`, `runtime/` and `maxon-bin/`) and the workspace is trusted, a compiler other than that checkout's own build
passes the session to `maxon-bin/.maxon/maxon lsp` and replays it whenever that binary is replaced, so a rebuilt compiler is the one that answers.

## What it answers

- **Diagnostics** show the code and location that `maxon lint` reports for each document. When several problems each
  have one repair, "Fix every problem of this file that has one repair" applies them together.
- **Collection warnings** flag an array element or map value that could take at most half the bytes (`W3001`) or
  avoid an allocation (`W3002`). To keep the declaration, choose "Accept W3001 here" or "Accept W3002 here".
  The quick fix inserts a comment such as `// lint: accept W3001` immediately above the declaration at its indentation.
  You can append a comma and a reason. Each action accepts one warning. Fixing every problem together never accepts one.
  If the warning no longer applies, `E3230` offers to remove the comment. When a program depends on the target,
  the editor checks only one target and leaves the comment in place. Use `maxon lint --fix` to check all targets
  before removal. Correct malformed comments and unknown codes by hand.
- **Hover**, **go to definition**, **find references** and **rename** (throughout the program), **completion** after a `.`, **semantic tokens**,
  **document symbols**, **folding** and **linked editing** of a block's name and its `end` label, and **formatting** (one edit
  that lays the document out as `maxon fmt` does).
- **Find implementations** of an interface or of a requirement, the **call hierarchy** of a function and a search of the
  **workspace's symbols**.
- **Hover** also says what the check found where the cursor is: that a value read there was moved or lent, and at which
  line, why a function may wait, and which capabilities the calls of a parameter that is only read pass it.
- Hover and definition answer nothing inside what does not parse, never a guess, and rename is refused while any module of the
  program fails to parse or check; the outline and the folds are read from a parse that recovers.

[The CLI reference](/docs/cli/#the-language-server) lists every request, the capabilities and the messages the server adds
(`maxon/listProjects`, `maxon/projectLoading`, `maxon/workspaceTrust`, `maxon/compiler` and `maxon/generateIR`).

## Which project a file is in

The server checks a project as a whole, once for all its open documents, with the open buffers read in place of their files.

- A file under a source tier of the compiler (`runtime/`, `stdlib/`, `maxon-bin/` or `scriptlib/`) is in that tier's
  project. Any other file is in the project of the outermost directory above it, up to the workspace folder, that holds a
  `.maxproj` file, as the command line takes it. A `.maxtest` file is checked with the project around it, as
  `maxon lint --tests` checks it.
- A file that no such directory holds, an unsaved buffer among them, is a program of its own, checked with the standard
  library, as `maxon lint <file>` checks it.
- A project's diagnostics come back as its files change: a change to a document stops the check that is running for its
  project, drops what that check found, and checks again from the texts as they are.

## Project files

A directory with a `<name>.maxproj` file is built by the targets of that file (see
[Project structure](/docs/cli/project-structure/)). The server learns which sources a project has the way `maxon test` does, by
running the project file's targets, so the project is the one source root a target describes, not the directory around it.

- **A trusted workspace** runs the targets of the project file in the order it declares them. Each distinct source root a
  target describes is a project; a document is in the first target's project whose root holds it, and a document under the
  project file's directory that no target's root holds is a program of its own. A project file that declares no target leaves the
  project its directory, and its own code is checked all the same, so one that does not parse is shown its error as one that
  declares a target is.
- **An untrusted workspace** does not run the project file. The project is its directory, and the project file carries one
  diagnostic of severity Information at its first character, "this project's source list applies once the workspace is trusted;
  until then the project is its directory". An editor that offers workspace trust tells the server with `maxon/workspaceTrust`,
  and every open document is then placed and checked again. A client that sends no trust is trusted.
- **While a project file runs**, the first time and again whenever the project file, a project file it delegates to or a file
  its description declares in `inputs` changes its bytes, appears or disappears, the documents under it are held back: none is
  checked and nothing is published from a source list the build may no longer use. Requests about such a document are
  answered from the previous resolution, or wait for the first run. The server sends `maxon/projectLoading` around every
  run, one bracket for each load of a project: `loading: true` when the run begins and `loading: false` when the first check
  of the project it describes ends (or when the run settles, for a project that was loaded already), on the project file's
  directory, so that an editor can show that the project is loading.
- **A refused project file** is published as an error on the project file, with no code unless the compiler has one, at the name
  of the target that was run, or at the first character where the whole file was refused; the documents it held have their
  diagnostics cleared. A target that describes no build, a project file that does not lex or compile, one that cannot be read
  (`E1904`) and one below another project's (`E2074`, at the start of the file) are refused. The project file's own code is
  checked first, whether or not it declares a target, and no target runs while that finds an error.
- **The breaking changes since the compiler release that last built the project** are on the project file, each a
  diagnostic of severity Information at its first character, as `maxon build` reports them (see
  [Breaking changes since the last build](/docs/cli/project-structure/#breaking-changes-since-the-last-build)); a record that
  cannot be read or names no release is an error there instead. The server reads the record in a trusted and an untrusted
  workspace alike and never writes it, so the notices stay until a build of the project succeeds, and the next change or
  request after that build clears them.
- **A project file opened on its own** lists and loads the project it describes (the first root its run names, or its
  directory where the workspace is untrusted, no target runs or no root is named), and `maxon/listProjects` names that
  project, never the file. Its own diagnostics come from its check. A project file the disk does not hold, such as an unsaved
  buffer, is a program of its own and is not run.

`maxon check <file>.maxproj` checks a project file as a build of its first target compiles it, so a project file whose targets
are `build` and `test` and which has no `main` is clean, and the language server compiles it the same way.

## Without the server

The commands run from the terminal, or from a task or save hook of an editor.

- **Syntax highlighting.** This site highlights Maxon with the grammar of the current syntax, and an editor that reads a TextMate
  grammar can read [the same file](https://github.com/maxon-lang/maxon/blob/main/vscode-extension/syntaxes/maxon.tmLanguage.json).
- **Formatting.** `maxon fmt <path>` formats Maxon source from the command line, and `maxon fmt --check <path>` reports what would change.
- **Checking.** `maxon lint <path>` reports what the server reports, without producing code; `maxon check <file|dir>` leaves the
  lint rules out. Their diagnostics carry the file, line and column.
- **Running and testing.** `maxon execute`, `maxon build` and `maxon test` from the terminal, as in [the CLI reference](/docs/cli/).
