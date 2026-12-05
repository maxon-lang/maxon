---
title: MCP Server
description: The Model Context Protocol server returns in a later release; how an agent works with the compiler until then.
sidebar:
  order: 7
---

:::caution[Returns in a later release]
`maxon mcp-server` is not in this release. The compiler of v0.6.0 is a new one, written in Maxon, and does not yet serve the Model
Context Protocol, nor the agent instructions the server gave at `initialize`. The server returns in a later release, and this page
is restored with it.
:::

## What is missing for now

- **The server itself**: its tools to build, run, test, format, check and debug a project, and to look up a compiler error code, over
  standard input and output or over HTTP on the loopback.
- **The agent instructions** it served. The same rules are published as [Writing Maxon Code](/docs/best-practices/writing-maxon-code/),
  and the install script puts them under `docs` in the install directory.
- **The `breaking_changes` tool**, which listed the breaking changes since the release that last built a project. The
  [release notes](/docs/release-notes/) list them, and the first build of a project no longer prints them.

## What an agent does today

An agent that can run commands uses the compiler directly. Each of these exits non-zero on failure and prints diagnostics with their
codes, which [Error Codes](/docs/cli/error-codes/) explains:

- `maxon check <file|dir>` to find errors without producing code.
- `maxon execute <file> [args...]` to run a program, `maxon build` to produce an executable.
- `maxon test [dir|file.maxtest]` to run tests, and `maxon fmt` to format.
- `maxon version` to read the compiler's version.
