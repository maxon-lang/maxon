# Philosophy and Policies

What Maxon values, and what you can count on when you use it.

## Philosophy

Maxon makes a bet: the AI writes the code, so the code has to answer for itself. The principles below follow from it.

### Review, not keystrokes

When an agent writes the code, typing it costs little, and checking it is the work that is left. Where another language is
terse, Maxon is explicit. A block's end names the block it closes, a call that can fail says so with `try`, and a parameter
that a function changes is marked `mutates` or `sets`. What you look for in a review is on the page.

### Constraints live in types

A number's type states the values it may hold. `typealias Port = int(0 to 65535)` makes `70000 as Port` a compile error,
and a function that takes a `Port` does not check its range again. There is no null: a value that may be missing has a type
that says so, and the code that uses it says what happens when it is.

### An error rather than a surprise

Where the compiler cannot do what a program asks, Maxon prefers an error that names what is missing and how to put it right
to code that is silently slower or weaker. An error is a property of the program and not of a search that may end either
way, so an agent that applies the fix makes progress. Nothing in Maxon is undefined behaviour: an operation that can fail is
proved safe when the program is compiled, or handled with `try`. What is left, such as a stack that is exhausted or a system
that refuses the program more memory, stops the program with a message.

### Safety by ownership

An ordinary value has one owner and is freed when its owner ends, with no garbage collector and no call to free it. No two names
reach a value while one of them can change it, and state that threads share lives in a service. These rules refuse a use
after free, a double free and a data race between a program's threads when the program is compiled. The language reference lists
[each hazard and what Maxon does about it](LANGUAGE_REFERENCE.md#safety-guarantees). A program that compiles and breaks one of
those guarantees has found a bug in the compiler.

### Correct before compatible

When a better design is found, Maxon takes it, even if programs have to change. A language that refuses to break cannot
improve, and an agent can make the change that a release asks for.

## Policies

### Breaking changes

A release may break existing code. There is no deprecation period, and an old spelling is not kept beside a new one. Every
breaking change is in the [release notes](https://maxon.dev/docs/release-notes/) with a `Fix:` line that says how to put a
project right. The first build of a project file's target with a new release reports the changes since the release that last built it, and
`maxon breaking-changes` lists them ([Breaking changes since the last build](CLI_REFERENCE.md#breaking-changes-since-the-last-build)).

### Versions

Maxon is before 1.0, and any release may contain breaking changes. The release notes, not the version number, say whether
one does. Only the newest release gets fixes.

### Targets

Each release has a compiler for x64 Windows, x64 and arm64 Linux, and arm64 macOS. The compiler also builds programs for
`wasm32-wasi`, from any of those systems, and refuses a program that needs what that target does not have.
[Targets](CLI_REFERENCE.md#targets) says what each one needs.

### Security

Report a vulnerability in private, through GitHub's
[security advisory form](https://github.com/maxon-lang/maxon/security/advisories/new). The
[security policy](https://github.com/maxon-lang/maxon/blob/main/SECURITY.md) says what is in scope and what answer to expect.
Building a project can run code that the project contains, so treat building one you do not trust as you would treat running it.

### Usage data

The compiler collects no usage data. `maxon spec` contacts canra.dev when you run it, and so do the spec tools of
`maxon mcp` when an agent calls them, sending the search words, or the names and versions of the specs asked about, and the
compiler's name and version. Nothing else about the project is sent. Canra counts downloads.

### Contributions

Contributions are welcome, and a fix is worth more than a report. The
[contributing guide](https://maxon.dev/docs/contributing/) says how to make one, and where to propose an idea.

### Licence

The compiler, the standard library and the tools are open source, under
[MIT](https://github.com/maxon-lang/maxon/blob/main/LICENSE-MIT) or
[Apache-2.0](https://github.com/maxon-lang/maxon/blob/main/LICENSE-APACHE), whichever you choose.
