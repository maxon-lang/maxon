---
feature: maxonignore
status: stable
keywords: [maxonignore, source-walk, project, directory, build, duplicate-function]
category: organization
---

# `.maxonignore` and programs in marked directories

## Documentation

`maxon build <directory>` walks the directory for `.maxon` files. By default it skips each
subdirectory holding a `.maxonignore` file and everything beneath it.

`maxon build <directory> --program=dev` includes the marked child `dev` alongside the ordinary
modules. It starts at the `main` in that subtree. A `main` elsewhere in the root is an ordinary
function. The selected program can use the ordinary modules' exports. Its own exports are visible
only within the selected subtree. Other marked directories, including any inside `dev`, stay out.

The marker is a **flag, not a pattern file** — its contents are never read. Some of the markers in
this repository carry a paragraph of prose explaining what they are for; that prose is for the human
reading the tree, and a line in one that looks like a rule (`!keep-me.maxon`) selects nothing.

### What it is for

Some directories hold `.maxon` files that are deliberately not part of the project around them:
grammar fixtures whose bytes are pinned by a snapshot test, data piped at a tool by its test suite,
or a whole second program parked inside a compiler's own tree. Each of those tends to declare its
own `main`, so without a way to say *"not mine"* the enclosing project would not build at all.

### What it does NOT do

**It does not stop a path being compiled when you NAME it.** `maxon build marked/prog.maxon`
compiles that file, and `maxon build marked` compiles that directory. The marker excludes a directory
from a **walk**. Naming the directory directly starts a separate walk there.

**It does not reach up past the root you named.** A marker sitting on the build root itself — or in
any directory above it — excludes nothing, because the root was named rather than discovered. Both
`maxon build marked` and `maxon build marked/deeper` compile what is under them. The rule is the same
one as above, stated for the directory that starts the walk: only what the walk finds for itself can
be excluded.

## Tests

<!-- test: prunes-a-marked-directory -->
The headline case. `fixtures/` declares a second `main`, which in one program with the first is
`E3006`. The marker is what makes them two programs.
```maxon
// --- file: main.maxon
function main() returns ExitCode
	return 42
end 'main'

// --- file: fixtures/.maxonignore

// --- file: fixtures/second-program.maxon
function main() returns ExitCode
	return 1
end 'main'
```
```exitcode
42
```

<!-- test: prunes-every-depth-below-the-marker -->
The marker excludes the whole subtree, not just the directory holding it — a rule that has to be
stated by a case, because a walk that tested each directory for its OWN marker and nothing else
would pass the case above and fail this one.
```maxon
// --- file: main.maxon
function main() returns ExitCode
	return 42
end 'main'

// --- file: fixtures/.maxonignore

// --- file: fixtures/nested/deeper/second-program.maxon
function main() returns ExitCode
	return 1
end 'main'
```
```exitcode
42
```

<!-- test: marker-contents-are-never-read -->
The marker is a flag. Its text here is a plausible-looking negation of exactly the file it excludes,
and it selects nothing: reading the contents at all would make this program stop compiling.
```maxon
// --- file: main.maxon
function main() returns ExitCode
	return 42
end 'main'

// --- file: fixtures/.maxonignore
# every line of this file is inert, including the two below
!second-program.maxon
fixtures/nested/

// --- file: fixtures/second-program.maxon
function main() returns ExitCode
	return 1
end 'main'
```
```exitcode
42
```

<!-- test: prunes-only-the-marked-subtree -->
⚠ THE OVER-PRUNE GUARD, and the case that makes the three above mean something. A walk that simply
stopped at the first marker — or one that excluded every subdirectory — would pass all of them and
fail this: `helpers/` carries no marker, so its `contributed()` is in the program, and the exit code
is proof that it resolved. Under-compiling is the failure mode a passing suite cannot otherwise see.
```maxon
// --- file: main.maxon
function main() returns ExitCode
	return helpers.contributed()
end 'main'

// --- file: fixtures/.maxonignore

// --- file: fixtures/second-program.maxon
function main() returns ExitCode
	return 1
end 'main'

// --- file: helpers/value.maxon
export function contributed() returns ExitCode
	return 42
end 'contributed'
```
```exitcode
42
```

<!-- test: error.an-unmarked-directory-is-compiled -->
⚠ THE NEGATIVE CONTROL, and the reason the four cases above are not vacuous. It is
`prunes-a-marked-directory` with the marker deleted and nothing else changed: the second `main` joins
the program and the build is refused. Every green above is attributable to the marker alone. The refusal
lands on `main.maxon`'s `main`, because `fixtures/second-program.maxon` precedes `main.maxon` in path
byte order.
```maxon
// --- file: main.maxon
function main() returns ExitCode
	return 42
end 'main'

// --- file: fixtures/second-program.maxon
function main() returns ExitCode
	return 1
end 'main'
```
```maxoncstderr
error E3006: <fragment>:3:10: duplicate definition of 'main' — already declared as `function main`
```
