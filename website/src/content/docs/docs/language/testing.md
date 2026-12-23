---
title: Testing
description: "Writing tests in Maxon: test declarations, expectations, and running them with maxon test."
sidebar:
  order: 11
---

Tests are part of the language: a `test` declaration sits beside the code it tests, and
[`maxon test`](/docs/cli/) finds, compiles and runs them.

## Test Declarations

A `test` is a top-level declaration named with a quoted phrase instead of an identifier:

```maxon
test 'adds two numbers'
	Expect.equal(2 + 2, expected: 4)
end 'adds two numbers'
```

- The name may contain any character except `'`, which it writes `\'` (a `\` passes the character after it), and the
  `end` label repeats it exactly as written, backslashes included (**E2008** on a mismatch). An empty name is **E2059**.
- A test takes no parameters and has no `returns` clause.
- `test` is a contextual keyword: it opens a declaration only at the top level and only when a quoted name
  follows, so `test` remains usable as a variable or parameter name.

## Test Files

Tests live in files whose names end in **`.maxtest`**. A `test` in any other file is **E2058**, and its
message names the file to rename it to (`pricing.maxon` becomes `pricing.maxtest`). A regular build
compiles `.maxon` files only, and `maxon test` compiles the `*.maxtest` files together with the rest of
the project and a generated entry point — the project needs no `main`.

```text
temperature/
├── temperature.maxon          # the code
└── temperature.maxtest        # its tests
```

## Assertions

Every test implicitly declares `throws TestFailure` (you cannot write the clause yourself). The `Expect`
assertions throw `TestFailure.assertion` when they fail, and a test body calls them without `try`: the test
handles every error its body raises ([Uncaught Errors in Tests](#uncaught-errors-in-tests)), and a
`TestFailure` fails it. Outside a test — in a helper function a test calls — an assertion needs `try` like
any throwing call, and a forgotten one is a compile error (**E3057**), never an assertion whose failure goes
unnoticed. A failed assertion prints its report to standard error before it throws; inside a
[parallel loop](/docs/language/async/#the-parallel-loop--parallel) the reports of the iterations come in index order, as the plain `for`
prints them, up to those of the lowest index that failed.

`temperature.maxon`:

```maxon
export typealias Celsius = int(-273 to 10000)

export typealias Fahrenheit = int(-460 to 18032)

/// Converts a Celsius reading to Fahrenheit, rounding toward zero.
export function toFahrenheit(c Celsius) returns Fahrenheit
	return c * 9 / 5 + 32
end 'toFahrenheit'

export function describe(c Celsius) returns String
	if c <= 0 'freezing'
		return "freezing"
	end 'freezing'
	return "above freezing"
end 'describe'
```

`temperature.maxtest`:

```maxon fragment
test 'boiling point converts'
	Expect.equal(toFahrenheit(100), expected: 212)
end 'boiling point converts'

test 'zero is freezing'
	Expect.equal(describe(0), expected: "freezing")
	Expect.startsWith(describe(5), needle: "above")
end 'zero is freezing'

test 'body temperature'
	Expect.equal(toFahrenheit(37), expected: 98, message: "rounds toward zero")
end 'body temperature'
```

```text
$ maxon test temperature --no-timing
temperature/temperature.maxtest:
  ✓ boiling point converts
  ✓ zero is freezing
  ✓ body temperature

 3 pass
 0 fail

 3 tests across 1 file.
```

The comparing matchers are [generic functions](/docs/language/composite-types/#generic-functions): the type is inferred from the two
arguments, so a value of any alias is passed as it is. `close` takes `AssertedReal` floats. The matchers:

| Matcher | Checks |
|---------|--------|
| `Expect.equal(actual, expected:)`, `Expect.notEqual(actual, expected:)` | any `Equatable` type |
| `Expect.greaterThan(actual, than:)`, `lessThan`, `atLeast`, `atMost` | any `Comparable` type |
| `Expect.close(actual, expected:, within:)` | floats within a tolerance |
| `Expect.isTrue(actual)`, `Expect.isFalse(actual)` | booleans |
| `Expect.contains(haystack, needle:)`, `startsWith`, `endsWith`, `isEmpty` | strings |
| `Expect.fail(message)` | always fails |

Every matcher also takes an optional `message:` that is printed when it fails, and reports the line of the
assertion itself. A failing assertion prints what it expected and what it received — had the last test
expected `99`, the run would report:

```text
FAIL  temperature/temperature.maxtest > body temperature
  FAIL temperature.maxtest:11: Expect.equal
    expected: 99
    received: 98
    message: rounds toward zero
```

The full assertion reference is on the [Testing](/docs/stdlib/testing/) page of the standard library.

## Uncaught Errors in Tests

Inside a test body, a call to a throwing function, a call to a throwing interface method and an `await` of
a throwing promise need no `try`: the test handles every error its body raises, of **any** error type — not
only `TestFailure`. Any other error fails that test and reports the error and the line of the operation that
threw it:

```maxon fragment
test 'a missing user throws'
	let name = lookup(0) // lookup throws LookupError
	Expect.equal(name, expected: "user")
end 'a missing user throws'
```

```text
FAIL  users/lookup.maxtest > a missing user throws
  threw LookupError.notFound
  at lookup.maxtest:2
```

The error is named as the test's file would write it, so a library error whose name the project also
declares is reported as `stdlib.ParseError.invalidFormat`.

- A bare `try` means the same thing, and an `otherwise` clause you write always takes precedence. An
  explicit `try` covers its whole expression, a throwing argument or operand inside it included, and a failure
  outside any `try` is handled by the test. A [`try` block](/docs/language/error-handling/#try-blocks) inside the test handles its own body's errors first.
- A failure that no handler catches ends the test, so a bare failing call, a `try` and a `throw` alike may leave there a
  value that must be ended (**E3919** anywhere else) or a live promise (**E3213**, or **E3212** for a tied one), and may
  carry an error that borrows what ends there (**E3927**), since a failed test is the last that its process runs; a
  `return`, a scope's end, an overwrite and a failure that a handler catches are checked as in any function.
- A [value in flight](/docs/language/ownership-and-borrowing/#values-in-flight) that a failure ending the test leaves is asked nothing either. A coroutine runs
  on past that drop, so such a failure is **E3186** where a coroutine still reads what the value lent.
- In the body of a `parallel` loop a failure ends its iteration while the ones below it run on, so what the iteration
  began is checked as in any function, for a bare failing call, a `try` and a `throw` alike, and what the test began
  before the loop may be left. The iteration drops the error before its locals end, so the error may borrow what the
  iteration declares, and it must be one that can be dropped (**E3919**).
- The rule applies to the test body only. In an ordinary function a throwing call without `try` is still
  **E3057** and a bare `try` on another error type is still **E3059**, and a closure written inside a test
  is an ordinary function.
- A `panic` cannot be caught; the test is reported as crashed. So is the last test that ended in a process that a panic, a
  fault or a signal ends after it (see [Running Tests](#running-tests)).

## Test Diagnostics

| Code | Cause |
|------|-------|
| E2008 | the `end` label does not repeat the test's name |
| E2058 | a `test` declaration outside a `*.maxtest` file |
| E2059 | an empty test name |
| E3057 | an assertion (or other throwing call) without `try` outside a test body — in a helper function, or in a closure written inside a test |
| E3107 | two tests in one file whose names compile to the same symbol — each character outside `A–Z`, `a–z`, `0–9` and `_` becomes `_`, so `'adds two'` and `'adds-two'` collide |

## Running Tests

`maxon test [directory]` discovers every `test` in the project's sources — the directory, or the `sources`
its `.maxproj` target lists, as `maxon build` compiles them — runs them and exits `0` when all pass,
`1` when any fails (or there are none), and `2` when the tests do not compile. `--list` prints the tests
without running them. A test binary's heap is checked for leaks like any program's, and a leaking test is
reported as such. `maxon test <file>.maxtest` runs that one file's tests, compiled with the source of the
project it is in and no other file of tests: its directory's source where no `.maxproj` file or tier of the compiler's home
states another root (see [which project a path is in](/docs/cli/project-structure/#which-project-a-path-is-in)). See the [CLI reference](/docs/cli/) for its flags.

Each run draws a new hash seed, and the order in which a `Map` or a `Set` is walked follows it. A failed test names the
`MAXON_HASH_SEED` and `MAXON_HASH_TIER` that its process ran under, and a report with a failure ends with a `rerun:`
line that sets both and runs the same command again.

A test that fails is the last that its process runs, and the tests after it run in a new one. So nothing that a failed
test left in its process reaches another test, be it a pinned thread, a file lock, a listening socket, an environment
variable or a running service; what it left outside the process, as a file it wrote, stays. The report is one run's all
the same. The executable that `--list --build` writes, run directly, stops at its first failed test: run it once for
each test, with that test's `select`.

What a test starts can also end the process after the test has: a service that it left running panics while the process
shuts down. A process that dies so, by a panic, a fault or a signal, fails the run whatever its tests said. The last test
that ended there is reported as crashed, with how the process ended and the text of its end; one that had failed keeps its
own report, and has them after it:

```text
CRASHED  desk/desk.maxtest > takes an order
  the test had ended when its process died (the process exited 2); end what a test starts, and wait for its end, before the test ends:
  panic at desk.maxon:15: no such order
  stack trace, build 1cc76c23ca8c69e2
  green thread 0x7f5655664630 running, id 2: 0x187a2 0x18775 0x1873d 0x18665 0x186a1 0x31bc2 0x31edf 0x31fa0 0x11436 0x11309 0x12d5
  green thread 0x7f5655664630 running, id 2:
    in desk::Desk.order at desk/desk.maxon:15:3
    in desk::test 'takes an order'$fn1 at desk/desk.maxtest:3:22
```

An exit code that a test sets itself, with `Process.setExitCode` or `Process.exit` once the tests have ended, fails nothing.

A test inside an [`#if`](/docs/language/overview/#conditional-compilation) branch that the target does not build is left out: it is
never compiled or run, `--list` marks it `left out by #if`, and the count line counts it:

```text
 2 tests across 1 file, 1 left out by #if.
```

A `--filter` that matches only left-out tests names them (`1 test matching 'windows' is left out by #if on
x64-linux`) and exits `0`. A file of tests that does not parse stops the run with its diagnostics and exit `2`.
