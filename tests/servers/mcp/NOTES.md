# tests/servers/mcp: the old server's cases that are not here

The corpus is the old server's `tests/mcp` (65 cases in files, plus its `McpHarness`), brought through the converter and
reshaped onto `McpClient` and `ChildTree`, which drive `maxon mcp` over its stdio, and onto `harness/`. A case that does not
convert is REMOVED below with its reason, or is COVERED by a case that holds its point.

## REMOVED

- `check-reports-a-discarded-pure-result`: `check` leaves lint rules out (`maxon lint` checks them, not `check`).
- `run-scale-test-*` (4 cases: `answers-its-document-and-leaves-none`, `answers-the-corpus-and-tree-digests-and-whether-the-last-row-was-comparable`,
  `check-row-answers-the-verdict-and-runs-no-ladder`, `measures-the-lint-checks`) and `scale-defaults-agree-with-help`: `gate scale` is a command
  of the gate with no MCP tool.
- `rebuild-sweeps-retired-images` and the two cases of the sweep of retired images beside a build's output
  (`a-build-into-an-output-with-no-previous-image-sweeps-nothing-beside-it`,
  `a-build-of-another-compiler-sweeps-the-retired-images-beside-its-output`): a build keeps no `.previous` image and no retired
  image beside its output, so there is none to sweep. What a build leaves beside its output is its staging directory, and a later
  build removes the entries of ended processes from it.
- `dev`: `--dev` and `repoRoot` are dropped. The compiler is chosen by the call's path (#407's ruling), and the cases of a path
  inside and outside a checkout cover it.
- `run-spec-test-bounds-a-failure-message`, `run-spec-test-cuts-a-failure-message-on-a-character` and
  `run-spec-test-caps-its-failures`: the 4000-byte message cut, `maxFailures` and `failuresOmitted` are dropped (#407's ruling),
  because every answer already carries the run's full `stdout`.
- `run-spec-test-counts-a-case-this-host-cannot-run`: `spec_test` takes no `target` argument and the saved results file has no
  `notRun` outcome (#407's ruling).
- The cases of HTTP sessions (`http-a-long-call-keeps-its-session`, `http-session-lifecycle`): HTTP serves revision 2026-07-28,
  which has no sessions, so there is no `Mcp-Session-Id`, `DELETE`, `--idle-timeout` or `--max-sessions` to hold. The idle
  end and the limit of debug sessions are in `debug-sessions-are-named`, `http-idle-sweep-needs-no-traffic` and
  `http-a-call-in-flight-keeps-its-debug-session`.

## COVERED

- `a-staged-snippet-is-removed-after-its-call` is `inline-source-is-staged-outside-the-project-and-removed`, and
  `snippets-an-ended-server-left-are-swept` is `scratch-an-ended-server-left-is-swept`: the server stages an inline `source` in
  one scratch directory per server process, named with the process's id, and sweeps the ones whose process has ended.
- `old-format-leftovers-are-swept-by-age` has no counterpart: the scratch directory has one format, and the sweep goes by the
  process id in its name. A debug session's build lies in that scratch directory too, so its debug-build half is
  `debug-builds-are-swept` with `scratch-an-ended-server-left-is-swept`.
- `execute-is-stopped-at-its-bound` is kept, and now asks what the answer of a stopped call carries (the program's first line
  and the deadline's text); that a deadline ends the child's tree is `a-child-past-its-deadline-is-answered-an-error-and-its-tree-is-gone`.

## REWRITTEN

Forms the server answers another way:

- `standard`: the roster includes `references`, `incoming_calls`, `outgoing_calls`, `implementations`, `workspace_symbols`, `breaking_changes`, `spec_search`, `spec_add`, `spec_outdated`, `spec_update` and the `debug_*` tools. The protocol revision is `2025-11-25` for any version asked,
  `info` is `version`; a refused argument is an error answer that names it (not a protocol error), and a tool that is not
  served is protocol error `-32602`.
- `spec-test-incomplete-results-answers-error` (`run-spec-test-lists-a-harness-error-raised-outside-every-case`): a run that ends
  without a whole results file answers `isError` with its `stderr` and the reader's reason, and no count keys.
- `spec-test-lists-no-failure-at-zero` (`run-spec-test-lists-no-failure-at-zero`): `maxFailures` is dropped; holds that a run
  with zero failures answers an empty `failures` list.
- `spec-test-*` (`answers-its-failures`, `filter-union`, `shard`, `lists-cases-on-request`, `omits-cases-by-default`,
  `a-printed-verdict-is-not-a-failure`, `never-reads-another-runs-document`, `removes-the-document-of-a-stopped-run`): reshaped
  onto `spec_test` (`path`, list `filter`, `only`, `shard`, `cases`), reading `--save-results=` from the call's scratch directory
  with `<file>.md` in `spec`, lowercase `status` (`passed`, `failed`, `skipped`, `manual`), and uncut `failures`.
- `an-empty-string-argument-is-refused-by-name` and `a-fractional-whole-number-argument-is-refused-by-name`: they ask `check`'s
  `path` and `version`'s `timeoutSeconds`, in place of the `debug_*` tools' arguments the old cases used.
- `rebuild`, `rebuild-over-a-running-previous`, `rebuild-with-a-compile-error` and
  `rebuild-that-cannot-stage-its-image-leaves-the-slot-untouched`: there is no `rebuild` tool, and a build places its output over the image it
  runs. They are `build-over-the-image-a-running-server-was-started-from-replaces-it` (the
  server keeps answering while a `build` onto its own slot replaces its image, and the next build leaves only the slot and its
  debug info in the slot's directory), `build-that-fails-to-compile-leaves-the-image-a-running-server-runs` and
  `build-that-cannot-stage-its-files-leaves-the-slot-untouched` (E6002, the slot and its debug info as they were), each over a
  server started from the staged checkout's slot.
- `build-rebuild-compiles-an-up-to-date-output` is `build-with-rebuild-compiles-an-up-to-date-output`: the `build` tool's boolean
  `rebuild` passes `--rebuild`, and a `rebuild` of false is no flag.
- `check-reports-a-type-error-and-writes-nothing`: a child answers it, and names its compiler (`compiler`) in place of `executable`
  and `stdlibRoot`.
- `reference-documents-every-tool`: it reads `### The MCP server`, under Commands.
- `reference-documents-the-agent-instructions`: the instructions are the preamble alone; the scriptlib section is not in them.
- `lookup-error-code-answers-from-the-compiled-table`: the four `lookup_error_code` cases of `standard`; the table holds a code and
  its description, so a name and a stage are not asked.
- `breaking-changes-answers-the-changes-since-a-release`: the tool runs `maxon breaking-changes --json`, whose document is the
  answer's `report` where maxon's fields stood at the top of the answer, and `path` may be left out; the case holds too that no
  records directory is made, and its second test reads a record the case planted.
- `http-a-long-call-does-not-block-another-post` (replaces `http-a-request-queued-behind-a-long-call-keeps-its-session` and
  `http-every-request-queued-behind-a-long-call-keeps-its-session`): calls run concurrently rather than queuing behind one
  another, so a `tools/list` POST is answered while a long `execute` runs.

The debug cases, per #407's ruling on the debug tools (comment "Task 6 (debug tools), ruling"). A program whose timing the case
cannot control is held, never slept past: it waits for a file the case writes, or never stops under a `continue` whose stop
wait outlasts the case (`holdSession`):

- `debug-start-refuses-a-build-bound-on-an-executable` is `debug-start-bounds-the-launch-of-an-executable`: `timeoutSeconds`
  bounds a `debug_start` up to its first `ready`, with or without a build, so an `executable` takes it.
- `a-fractional-stop-timeout-is-honoured`: a refused `stopTimeoutSeconds` is an error answer that names it, not protocol error
  `-32602`; the case also holds that half a second ends the stop wait.
- `debug-start-stops-a-source-build-at-its-bound`: `timeoutSeconds` is whole seconds, so the build is held by a stand-in compiler
  in a checkout's slot that never ends, not by a bound of 0.001 s, and the build's tree is checked gone.
- `debug-builds-are-swept`: a debug build lies in the session's scratch directory in the server's, not in a cache directory
  with names minted per owner; the case holds that it is there while its session lives, kept by another `debug_start`, and gone
  once its `debug_stop` is answered.
- `two-sessions-debug-one-source`: two stdio servers sharing one temporary area, each with its own build of one path.
- `a-refused-debug-start-over-a-live-session-answers-its-final-lines` is
  `a-refused-debug-start-leaves-the-open-session-alone`: a start ends no other session, so the open session's lines come with
  its own `debug_stop`. `debug-start-over-a-live-session-answers-its-final-lines` has no counterpart for the same reason.
- `debug-start-refuses-a-test-file-by-name`: the file is given as `executable` and as `path`, and the refusal in `stderr` names
  `maxon test <file>`.
- `http-debug-session`: the old case's two tests are its first, one session across POSTs, which a launch answers `parked`, and
  whose executable can be removed once `debug_stop` is answered; its other two hold that the end of the server ends the
  session's tree with no request in flight, and that a `debug_stop` POSTed during a held `continue` answers both.
- `debug-step-until-and-debug-pause` has no old counterpart: the old cases did not ask `debug_step`'s `until` or
  `debug_pause`. Its program is not held for the pause: it sleeps once it has written its process id, and the case reads that
  first, so a pause stops it where it stands, wherever that is.
- `debug-trace-answers-the-debug-stream` has no old counterpart: the old cases did not ask `debug_trace`. It holds the count
  of lines `debug_trace` is given, the refusal of a count past the debugger's bound by the argument's name, the refusal
  `not-traced` of a session started without `trace`, the refusal of a traced start of a program built without
  `--debugstream` before its launch, which on a host that runs no session is the host's refusal, and a traced start of a
  `path`, which the server builds with `--debugstream` itself and `debug_trace` then answers from.
- `debug-threads-and-debug-gt-act-on-green-threads` has no old counterpart: the old cases did not ask `debug_threads` or
  `debug_gt`. The program runs on one processor (`debug_start`'s `maxProcs: 1`), so at main's print its two
  coroutines wait in their sleeps; the case tells them apart by their backtraces, not by their ids. A held coroutine never runs,
  so its line coming after the stop that the other one's end lets main reach is deterministic. Its second test holds a program
  that starts no scheduler to `scheduler:false` and the refusal `no-scheduler`.
- The debuggee half of `http-idle-sweep-needs-no-traffic`: a debug session is stopped at the program's sleep with no request in
  flight, and once the idle gate opens its tree is ended.
