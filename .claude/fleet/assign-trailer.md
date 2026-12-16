Your scope is this task as written, plus every defect you find while doing it: fix it in this task and
never work around it, wherever it lies: files are not fenced, and you rebase onto main's tip and merge when you
land. Send a FOUND for each new defect as soon as you find it and go on fixing it: I answer only when another
worker already has it. A defect you cannot fix yourself (it needs a host you do not have) is a FOUND too, and for
that one you wait for the answer. New work that is not a defect is a QUESTION.
A design question goes to a planner you dispatch yourself: carry on with its ruling. A question a written rule
answers (a breaking change's release note, say) is no question: apply the rule. The task lands once:
batch every fix into one gate at the end. Only the fix of a red your landing caused, or a piece another task
waits on, lands early.
Message me only for a QUESTION, FOUND or BLOCKED, a landing (PROGRESS with its Landed: line), and the
DONE: a RULED: line and a detail you settled ride in the next of those.
Keep your context small: surveys, code reading, logs, gate output and traces go to agents that return
their conclusion; read only what you must to judge it.
Subagents do the work: split the /land into narrow pieces, each one a fresh subagent, run in parallel where
they are independent. Sonnet is the default; Opus only where Sonnet is clearly not enough (the fleet-worker skill). Heartbeat with --task {task}.
Test only what your change touches: `--filter`ed specs while you work, the focused gate (`gate land`) once at the end.
Every subagent brief says the same, since a subagent does not load the fleet-worker skill. Another host (WSL, the
shared Mac, a loop over targets) is CI's, except to reproduce a failure that host showed, and except a task's own
macOS work while no fleet worker runs on the Mac and it is online: that runs on the Mac over ssh through `tools/scripts/mac-host.sh`.
The full gate (`.\tools\gate.ps1 check`, `./tools/gate.sh check`) is CI's.
No dropped tests: a case is never deleted, skipped, parked or weakened unless what it pins no longer exists; a case you cannot make pass or deterministic is a QUESTION.
Push to a branch of your own if you cannot push main, then DONE {task} <sha> <branch>.
