---
title: MCP Server
description: "maxon mcp serves the Model Context Protocol to an agent: tools that build, run, test, format and check a project, look up an error code and report the compiler's version."
sidebar:
  order: 7
---

`maxon mcp` is the compiler's Model Context Protocol server. An agent starts it and calls its tools instead of running the
compiler's commands itself; each tool runs the command it is named for and answers what the command printed and its exit code. The
server speaks protocol revision 2025-11-25 on standard input and standard output, one JSON message per line, and it answers a
client that asks for another revision with that one.

## Starting the server

An agent runs `maxon mcp`, which takes no option. Claude Code starts it from a `.mcp.json` file in the project:

```json
{
  "mcpServers": {
    "maxon": {
      "type": "stdio",
      "command": "maxon",
      "args": ["mcp"]
    }
  }
}
```

`maxon` must be on the `PATH` of the agent. The compiler repository's own `.mcp.json` is this file, so that no agent session holds
a checkout's compiler open while it is rebuilt.

On `initialize` the server sends the agent the rules for writing Maxon, the opening of
[Writing Maxon Code](/docs/best-practices/writing-maxon-code/), as the server's instructions.

## The tools

| Tool | What it does |
|------|--------------|
| `build` | `maxon build`: builds a file or a project directory; `output`, `target` and `emitIr` are `--output=`, `--target=` and `--emit-ir` |
| `execute` | `maxon execute`: compiles and runs a program, with `arguments` as its command line |
| `test` | `maxon test --json`: runs a project's tests, selected by `filter`, and answers the report as `report` |
| `spec_test` | `maxon spec-test --save-results=<scratch>`: runs spec tests, selected by `filter`, `only` or `shard`, and answers pass/fail counts, `failures` and optional `cases` |
| `fmt` | `maxon fmt`: formats the source under `path` in place |
| `check` | `maxon check`: reports the diagnostics of a program and writes nothing |
| `dump_ir` | `maxon build --emit-ir`: the IR a program compiles to |
| `lookup_error_code` | what an error code means (`E3014` or `3014`), from the table of the compiler's own codes |
| `version` | `maxon version` |

Every tool also takes `timeoutSeconds`, from 1 to 3600 (default 600). An argument a tool does not take, one of the wrong kind, or
a missing required one is refused by name before anything runs. The answer of a tool carries the same JSON as `structuredContent`
and as text: the `tool`, the `compiler` that ran it, its `exitCode`, `stdout` and `stderr`, and the call is an error when the exit
code is not 0.

## Which compiler answers

Each call chooses its compiler from its `path`. A path inside a checkout of the compiler (a directory that holds `stdlib/`,
`runtime/` and `maxon-bin/`) is answered by the compiler built into that checkout, `maxon-bin/.maxon/maxon`, so an agent working
on the compiler always runs the compiler it just built. Any other path is answered by the compiler that started the server. When
a checkout has no compiler yet, or its compiler is still being written, the call is an error that says so, and the agent asks
again once the build is done.

## Calls, deadlines and cancelling

Calls run at once, and each is answered when it ends. A call that runs past its `timeoutSeconds` has its whole process tree ended
and is answered as an error with what it had printed; the same ends a call that the client cancels with
`notifications/cancelled`, which is not answered. A compiler that panics or crashes answers an error and the server keeps
serving.

[The CLI reference](/docs/cli/#the-mcp-server) lists the framing, the answers' fields and every tool's arguments.

## What returns in a later release

The `debug_*` tools, the HTTP transport, and the `breaking_changes`, `rebuild` and `run_scale_test` tools
are not served yet. See [Returns in a Later Release](/docs/cli/later-releases/).
