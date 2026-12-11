Your scope is this task as written, plus every defect you find while doing it: fix it in this task and
never work around it. A fix in files another open task owns is a FOUND instead, and you wait for the
answer. New work that is not a defect is a QUESTION.
A design question goes to a planner you dispatch yourself: carry on with its ruling. Land as few times
as the task allows.
Message me only for a QUESTION, FOUND or BLOCKED, a landing (PROGRESS with its Landed: line), and the
DONE: a RULED: line, a defect you fixed and a detail you settled ride in the next of those.
Keep your context small: surveys, code reading, logs, gate output and traces go to agents that return
their conclusion; read only what you must to judge it.
Split the /land into pieces and pick each piece's model (AGENTS.md). Heartbeat with --task {task}.
Test only what your change touches: `--filter`ed specs while you work, the focused gate (`gate land`) once at the end.
The full gate (`.\tools\gate.ps1 check`, `./tools/gate.sh check`) is CI's.
No dropped tests: a case is never deleted, skipped, parked or weakened unless what it pins no longer exists; a case you cannot make pass or deterministic is a QUESTION.
Push to a branch of your own if you cannot push main, then DONE {task} <sha> <branch>.
