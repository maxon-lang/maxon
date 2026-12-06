---
title: MCP Server
description: "maxon mcp serves the Model Context Protocol to an agent: tools that build, run, test, format and check a project, look up an error code and report the compiler's version."
sidebar:
  order: 7
---

`maxon mcp` is the compiler's Model Context Protocol server. An agent starts it and calls its tools instead of running the
compiler's commands itself; each tool runs the command it is named for and answers what the command printed and its exit code. The
server speaks protocol revision 2025-11-25 on standard input and standard output (one JSON message per line) or over MCP Streamable
HTTP on `127.0.0.1` (`--http`), and it answers a client that asks for another revision with that one.

## Starting the server

By default `maxon mcp` serves on standard input and standard output. Claude Code starts it from a `.mcp.json` file in the project:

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

## HTTP transport

Pass `--http` to serve MCP Streamable HTTP on `127.0.0.1` at `/mcp` with an OS-chosen port, or `--http=<port>` (`1` to `65535`) for
a fixed loopback port. After binding, the server writes one flushed line on stdout:

```json
{"endpoint":"http://127.0.0.1:<port>/mcp"}
```

Options for `--http` (refused without it):

- `--idle-timeout=<seconds>` — reap idle sessions after `<seconds>` (`1` to `86400`, default `300`). A session with a request in
  flight is never idle.
- `--max-sessions=<n>` — cap concurrent sessions (`1` to `4096`, default `8`; `429` past the cap).
- `--exit-on-stdin-eof` — exit 0 cleanly when standard input closes (without it, the HTTP server outlives its stdin).

Every request must carry a loopback `Host` (`127.0.0.1:<port>` or `localhost:<port>`) and, when present, a matching `Origin`
(`403` otherwise). `POST /mcp` requires `Content-Type: application/json` (`415` otherwise) and holds the request open until its
answer is ready; notifications and client responses return `202`. `initialize` mints a 32-hex `Mcp-Session-Id` header, which
subsequent requests must send (`400` if missing, `404` if unknown or expired), and `DELETE /mcp` ends a session and its running
calls' process trees (`204`). Calls across all sessions run concurrently.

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

The `debug_*`, `breaking_changes`, `rebuild` and `run_scale_test` tools are not served yet. See
[Returns in a Later Release](/docs/cli/later-releases/).
