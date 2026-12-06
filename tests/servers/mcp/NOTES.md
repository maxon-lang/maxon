# tests/servers/mcp: the old server's cases that are not here

The corpus is the old server's `tests/mcp` (65 cases in files, plus its `McpHarness`), brought through the converter and
reshaped onto `McpClient` and `ChildTree`, which drive `maxon mcp` over its stdio, and onto `harness/`. A case that does not
convert is REMOVED below with the issue that brings its subject back, or is COVERED by a case that holds its point.

## REMOVED

Counts per issue: #407 task 6: 12, #413: 1, #414: 1, #415: 5, #419: 8, #407's ruling: 5.

- `http-debug-session` and the debug-session no-traffic half of `http-idle-sweep-needs-no-traffic`, plus `debug-*` and the cases that hold a debug session (12 cases total: `http-debug-session`, `http-idle-sweep-needs-no-traffic` debuggee half, `a-fractional-stop-timeout-is-honoured`,
  `a-refused-debug-start-over-a-live-session-answers-its-final-lines`, `debug-builds-are-swept`, `debug-output-is-bounded`,
  `debug-start-over-a-live-session-answers-its-final-lines`, `debug-start-refuses-a-build-bound-on-an-executable`,
  `debug-start-refuses-a-test-file-by-name`, `debug-start-stops-a-source-build-at-its-bound`, `stdio-debug-tools`,
  `two-sessions-debug-one-source`): the `debug_*` tools are task 6 of #407.
- `breaking-changes-answers-the-changes-since-a-release`: `breaking_changes` waits for #413.
- `check-reports-a-discarded-pure-result`: the lint rules are not checked (#414); no diagnostic refuses a discarded pure result.
- `run-scale-test-*` (4 cases: `answers-its-document-and-leaves-none`, `answers-the-corpus-and-tree-digests-and-whether-the-last-row-was-comparable`,
  `check-row-answers-the-verdict-and-runs-no-ladder`, `measures-the-lint-checks`) and `scale-defaults-agree-with-help`: `run_scale_test`
  waits for #415.
- `rebuild*` (5 cases: `rebuild`, `rebuild-over-a-running-previous`, `rebuild-sweeps-retired-images`,
  `rebuild-that-cannot-stage-its-image-leaves-the-slot-untouched`, `rebuild-with-a-compile-error`), `build-rebuild-compiles-an-up-to-date-output`,
  and the two cases of the sweep of retired images beside a build's output (`a-build-into-an-output-with-no-previous-image-sweeps-nothing-beside-it`,
  `a-build-of-another-compiler-sweeps-the-retired-images-beside-its-output`): the `rebuild` tool, `--rebuild` and the staged
  output with its retired images are #419.
- `dev`: `--dev` and `repoRoot` are dropped. The compiler is chosen by the call's path (#407's ruling), and the cases of a path
  inside and outside a checkout cover it.
- `run-spec-test-bounds-a-failure-message`, `run-spec-test-cuts-a-failure-message-on-a-character` and
  `run-spec-test-caps-its-failures`: the 4000-byte message cut, `maxFailures` and `failuresOmitted` are dropped (#407's ruling),
  because every answer already carries the run's full `stdout`.
- `run-spec-test-counts-a-case-this-host-cannot-run`: `spec_test` takes no `target` argument and the saved results file has no
  `notRun` outcome (#407's ruling).

## COVERED

- `a-staged-snippet-is-removed-after-its-call` is `inline-source-is-staged-outside-the-project-and-removed`, and
  `snippets-an-ended-server-left-are-swept` is `scratch-an-ended-server-left-is-swept`: the server stages an inline `source` in
  one scratch directory per server process, named with the process's id, and sweeps the ones whose process has ended.
- `old-format-leftovers-are-swept-by-age` has no counterpart: the scratch directory has one format, and the sweep goes by the
  process id in its name. Its debug-build half is task 6 of #407.
- `execute-is-stopped-at-its-bound` is kept, and now asks what the answer of a stopped call carries (the program's first line
  and the deadline's text); that a deadline ends the child's tree is `a-child-past-its-deadline-is-answered-an-error-and-its-tree-is-gone`.

## REWRITTEN

Forms the server answers another way:

- `standard`: the roster is the nine tools of the ruling and the protocol revision is `2025-11-25` for any version asked;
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
  `path` and `version`'s `timeoutSeconds`, since the `debug_*` tools they used are task 6.
- `check-reports-a-type-error-and-writes-nothing`: a child answers it, and names its compiler (`compiler`) in place of `executable`
  and `stdlibRoot`.
- `reference-documents-every-tool`: it reads `### The MCP server`, under Commands.
- `reference-documents-the-agent-instructions`: the instructions are the preamble alone; the scriptlib section is not in them.
- `lookup-error-code-answers-from-the-compiled-table`: the four `lookup_error_code` cases of `standard`; the table holds a code and
  its description, so a name and a stage are not asked.
- `http-a-long-call-does-not-block-another-session` (replaces `http-a-request-queued-behind-a-long-call-keeps-its-session` and
  `http-every-request-queued-behind-a-long-call-keeps-its-session`): calls run concurrently rather than queuing behind one another,
  so another session's `tools/list` is answered while a long `execute` runs and both sessions survive.
- `http-session-lifecycle`: a missing `Mcp-Session-Id` is refused 400 (not 404), per #407's HTTP transport ruling.
