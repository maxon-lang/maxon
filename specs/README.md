# specs

The spec tests, edited by hand as any test is. A test is added, changed or deleted in its file, and a language change that
makes a listed test wrong edits that test there. No line of a file leaves a test out for a difference of the language:
a case is left out of a run by its target (`<!-- unsupported-targets: ... -->`), its host (`<!-- host: ... -->`), its flags
(`<!-- network: live -->`) or `<!-- manual: reason -->`, and the one `<!-- skip: ... -->` line the runner reads is for a case
that waits on a filed issue, which its reason names as `maxon-lang/maxon#N`. The runner alone writes
`passed.txt`: `.\tools\gate.ps1 specs --record` writes it again from a run of every test, and a record that
`--only=<file.md>`, `--filter=` or `--shard=` narrows rewrites the rows of the tests it ran, drops those of its tests that their
files no longer hold (a deleted file's, named by `--only=`), and writes every other row back as it was.

The files keep maxon's format (`docs/SPECS.md`): front matter, prose, and under `## Tests` each test as
`<!-- test: name -->` (the name must be non-empty, and a spec file's name cannot contain `: `, which separates the file name
from the test name in keys), optional directives, a ```` ```maxon ```` block and the expectation blocks
(```` ```exitcode ````, ```` ```stdout ````, ```` ```stderr ````, ```` ```maxoncstderr ```` and the target-qualified forms).
The runner reads a file strictly: a comment line or a block it does not read is a refusal of the whole file, naming the line.

The runner holds a ```` ```maxoncstderr ```` block to the compiler's diagnostics exactly, trimmed: the lines that `maxon` prints for them, in
the order it prints them, with the file made `<fragment>`. The message, the notes, the lines that continue a message, the place
(`<fragment>:line:column`) and the count of errors all match. `maxon-dev spec-test --update-errors` writes the compiler's text into a block that
lists the compiler's codes in order and words or places them otherwise, and counts the test as passed; a block that lists other codes
fails and is not rewritten. The command updates the default unless the target has its own block.
Add a ```` ```Maxoncstderr:<target> ```` block only for a diagnostic that differs on that target.

`maxon fix <file.md>` checks the program of every test that runs a program, applies the change that each diagnostic's message
names (a `try ... otherwise panic(...)` around arithmetic or a cast that may fail, `as T` where an integer of another alias is
needed, `.clone()` where a borrowed value would be moved, `consumes` on a parameter that is stored whole and cannot be
copied, `mutates` on a parameter that is written, `mutates self` on a method that writes its receiver, `var` for a `let`
that is changed, and the bound `where T implements Copyable` or `Droppable` in the header of a function whose body copies or
drops a value of the type parameter `T`), formats the block and checks again, until it is clean or what is left names no change.
These are the compiler's language differences (`docs/DIFFERENCES.md`, "Where it differs from Maxon"). A test that expects a
compile error gets the fixes of the errors whose code is not the expected one, in rounds as a run test does, until the first
reported code is the expected one; its `maxoncstderr` block then becomes the diagnostics of the fixed program, where it lists
their codes in order, since the fixes moved the text its places name. A test whose fixes never make the expected code first keeps its
text and fails. A test that expects maxon's run-time trap where the fix would add a `try` is left as it is and named, since
the fix turns the trap into the panic of a `try`. Prose and expectation blocks are not touched.

## The list of passed tests

`maxon-dev spec-test specs` runs every spec test. The count of passed tests is the measure of progress: each feature that
lands fixes tests, so it only goes up.

`passed.txt` lists the tests that pass, one `file.md: test name` per line, sorted. Only the runner writes it. Until the
parallel driver of Phase 3 makes the full run fast, a test that has passed is not run again: `.\tools\gate.ps1 check` runs
`spec-test specs --skip-passed`, which skips the listed tests without compiling them (the one reason `passed before
(specs/passed.txt)`), runs the rest and prints `NEW file.md: test` for each of those that passes now. `--record-passed` with
`--skip-passed` then writes the list again as the old one plus those tests (`gate specs --record` does this after a regeneration);
alone it is the full run that writes the list for the first time, and a usage error when the list exists. A regression in a
listed test therefore shows only once Phase 3 brings the full run back, and plain `spec-test specs` (a full run, which reads
and writes nothing) is the way to see it before. `gate specs --record` runs every spec test and writes `specs/passed.txt` again; `gate specs --record <file.md>...` runs the tests of the named files alone and rewrites their rows, writing every other row back as it was. A landing records the files its change touches by itself.
