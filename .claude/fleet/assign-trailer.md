Your scope is this task as written, plus every defect you find while doing it: fix it in this task and
never work around it. A defect another open task's own change is fixing or
rewriting is a FOUND instead, and you wait for the answer. Files are not fenced: another task may change the
same files, and you rebase onto main's tip and merge when you land. New work that is not a defect is a QUESTION.
A design question goes to a planner you dispatch yourself: carry on with its ruling. The task lands once:
batch every fix into one gate at the end. Only the fix of a red your landing caused, or a piece another task
waits on, lands early.
Message me only for a QUESTION, FOUND or BLOCKED, a landing (PROGRESS with its Landed: line), and the
DONE: a RULED: line, a defect you fixed and a detail you settled ride in the next of those.
Keep your context small: surveys, code reading, logs, gate output and traces go to agents that return
their conclusion; read only what you must to judge it.
Subagents do the work: split the /land into narrow pieces, each one a fresh subagent, run in parallel where
they are independent. Sonnet is the default; Opus only where Sonnet is clearly not enough (the fleet-worker skill). Heartbeat with --task {task}.
Test only what your change touches: `--filter`ed specs while you work, the focused gate (`gate land`) once at the end.
The full gate (`.\tools\gate.ps1 check`, `./tools/gate.sh check`) is CI's.
No dropped tests: a case is never deleted, skipped, parked or weakened unless what it pins no longer exists; a case you cannot make pass or deterministic is a QUESTION.
Push to a branch of your own if you cannot push main, then DONE {task} <sha> <branch>.
