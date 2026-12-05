---
title: Editor Support
description: The VS Code extension, the language server and the debug adapter return in a later release; what works today.
sidebar:
  order: 6
---

:::caution[Returns in a later release]
The language server, the debug adapter and the VS Code features that need them are not in this release. The compiler of v0.6.0
is a new one, written in Maxon, and does not yet have a `maxon lsp-server` or `maxon dap-server`. Each returns in a later release,
and this page is restored with it.
:::

## What is missing for now

- **`maxon lsp-server`**: diagnostics with their quick fixes, completion, hover, go-to-definition, rename and formatting through the
  Language Server Protocol. An editor that runs it finds the command refused.
- **`maxon dap-server`**: the Debug Adapter Protocol, so that an editor drives the debugger. The command-line debugger is described
  in [Debugging and Profiling](/docs/cli/debugging/).
- **The VS Code extension's features that need the server.** Update the extension only to the release that restores the server; its
  syntax highlighting does not need one.
- **The `maxon-lsp` plugin for Claude Code**, which gives Claude Code the language server.

## What works today

- **Syntax highlighting.** This site highlights Maxon with the grammar of the current syntax, and an editor that reads a TextMate
  grammar can read [the same file](https://github.com/maxon-lang/maxon/blob/main/website/src/grammars/maxon.tmLanguage.json).
- **Formatting.** `maxon fmt <path>` formats Maxon source from the command line, and `maxon fmt --check <path>` reports what would change.
  Run it from the editor's task or save hook.
- **Checking.** `maxon check <file|dir>` reports every diagnostic without producing code, and is fast enough to run on save. Its
  diagnostics carry the file, line and column.
- **Running and testing.** `maxon execute`, `maxon build` and `maxon test` from the terminal, as in [the CLI reference](/docs/cli/).
