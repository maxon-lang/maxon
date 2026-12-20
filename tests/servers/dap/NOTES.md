# tests/servers/dap: the old server's cases and their fate

The corpus is the old server's `tests/dap` (39 `.maxtest` cases across 42 files, plus `DapClient.maxon`, `dap.maxproj` and `ci.txt`), brought through the converter and reshaped onto `tests/servers/dap/DapClient.maxon` and `tests/servers/harness/`.

## Counts

- Old cases: 39
- Converted: 39 of 39 (0 removed)
- Added: 1 (`launch-stops-at-a-source-breakpoint-and-runs-to-its-exit`, covering host refusal, smoke launch, stack walk and exit)
- Total: 40 `.maxtest` files (41 tests, as `a-breakpoint-in-a-test-body-is-verified` pins both passing and failing `maxonTestVerdict` outcomes)

## Reshaped

- `a-breakpoint-in-a-test-body-is-verified`: launches through DAP's `test: {path, select}` target (R12) rather than pre-building a test binary in the test itself, and asserts both the verified breakpoint stop in the test body and the `maxonTestVerdict` event (`passed` and `failed`) before `exited` and `terminated`.
- `a-stop-timeout-past-the-bound-is-refused-by-name`: pins the shared stop-timeout bound (`debugger.stopTimeoutMs`, 0.001–3600 s).
- `step-over-and-out`, `a-step-after-a-pause-steps`, `a-step-over-a-long-call-answers-pause`, `a-step-typed-in-the-debug-console-reaches-its-stop`, `a-step-while-a-step-walks-answers-failure`, `a-console-clear-of-a-walks-return-point-leaves-no-trap`: use fixtures that hold the program where the case needs it (`clearedreturn`, `livespin`, `spinsignal`) so timing does not depend on sleeps; `clearedreturn` is held at a loopback rendezvous (`cameTo`) until the case lifts its gate.
- `pause-stops-an-idle-program-with-the-stack-it-waits-in`, `threads-lists-green-threads`, `green-thread-ids-never-name-the-main-thread`: updated for minimaxon's scheduler and green-thread naming.
- `stderr-is-not-starved-behind-a-stdout-backlog`: pins the session's bounded output queue (~4 MiB) and stdout/stderr fairness.
- `inlined-frame-has-its-locals-and-its-call-site`, `a-breakpoint-on-an-inlined-call-line-is-verified`: pin call-entry rows and hidden-frame presentation (mxdbg format 13).
