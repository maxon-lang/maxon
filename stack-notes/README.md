# Notes for stacks that grow (#993)

Not for main. `Design-growing-stacks.md` is the text of the wiki page and holds the decisions, the last parts of its section 9 first. `p4-plan.md` cuts the
largest piece into commits K1 to K11, and `p4-notes.md` is what the finished ones leave to the later. `review-of-the-rule.md` is the review that section 9 answers.

| branch | what it holds |
|---|---|
| `wip/718-p1-rebased` | a library's code on the worker thread's stack, on main |
| `wip/718-p2` | the same on an older main, a stop in 512 bytes, and the mend of a slower switch |
| `wip/718-p3` | frames told by their distance from a stack's end |
| `wip/718-k4` | K4, the address check, finished |
| `wip/718-k5a-done` | K5a, the link's choice of checks, finished |
| `wip/718-k3` | a snapshot of K3, not finished |
| `wip/718-windows-dispatch` | the probe of small stacks on Windows, with its results |

The first three land in that order, one commit each, before anything of K1 to K11.
