---
title: Testing
description: The expectation API tests are written with.
sidebar:
  order: 8
---

`Expect` is the assertion library a `test` declaration uses. Every matcher throws `TestFailure.assertion`
when it does not hold, so a test stops at its first failed assertion. A test body calls matchers without
`try`; in a helper function a test calls, a matcher needs `try` like any throwing call.
`maxon test` runs a project's tests — see [CLI_REFERENCE.md](/docs/cli/#commands).

```maxon
test 'splits on commas'
	let parts = "a,b,c".split(",")
	Expect.equal(parts.count(), expected: 3)
	Expect.equal("a,b".replace(",", with: ";"), expected: "a;b")
	Expect.close(0.1 + 0.2, expected: 0.3, within: 0.000001)
	Expect.isTrue(parts.count() == 3, message: "three parts")
	Expect.contains("haystack", needle: "st")
end 'splits on commas'
```

A failure prints a report to stderr at the assertion, naming the caller's file and line:

```text
FAIL split.maxtest:20: Expect.equal
  expected: 5
  received: 4
  message: two plus two
```

The `message:` line appears only when a message was given.

## Expect

Every matcher also takes `message String = ""`, `file String = __file__` and
`line SourceLineNumber = __line__`; only `fail` requires its message.

| Matcher | Argument types | Holds when |
|---------|----------------|------------|
| `Expect.equal(actual, expected:)` | any `Equatable` type | `actual == expected` |
| `Expect.notEqual(actual, expected:)` | any `Equatable` type | `actual != expected` |
| `Expect.greaterThan(actual, than:)` | any `Comparable` type | `actual > than` |
| `Expect.lessThan(actual, than:)` | any `Comparable` type | `actual < than` |
| `Expect.atLeast(actual, than:)` | any `Comparable` type | `actual >= than` |
| `Expect.atMost(actual, than:)` | any `Comparable` type | `actual <= than` |
| `Expect.close(actual, expected:, within:)` | `AssertedReal` | `abs(actual - expected) <= within` |
| `Expect.isTrue(actual)` | `bool` | `actual` is `true` |
| `Expect.isFalse(actual)` | `bool` | `actual` is `false` |
| `Expect.contains(haystack, needle:)` | `String` | `haystack` contains `needle` |
| `Expect.startsWith(haystack, needle:)` | `String` | prefix match |
| `Expect.endsWith(haystack, needle:)` | `String` | suffix match |
| `Expect.isEmpty(haystack)` | `String` | no characters |
| `Expect.fail(message)` | — | never; fails unconditionally |

`equal`, `notEqual` and the four ordering matchers are each one
[generic function](/docs/language/composite-types/#generic-functions): the type is inferred from the two arguments, so
`Expect.equal(parts.count(), expected: 3)` compares two `Count` values and a value of any alias needs
no cast. Each value is printed as its interpolation prints it; `String` values are quoted, so empty or
space-padded values stay visible.

`close` compares two floats within a tolerance and takes `AssertedReal`, so a non-float argument is refused
at the call. NaN satisfies no comparison, so it fails `close` and every ordering matcher.

`isTrue` is the general form for any predicate:
`Expect.isTrue(a == b, message: "expected {b}, got {a}")`.

## TestFailure

The error every matcher throws when it does not hold.

```maxon
enum TestFailure implements Error
	assertion
end 'TestFailure'
```

A `test` declaration is implicitly `throws TestFailure`. An error of any other type raised in a test body is
reported as a failure naming the error and the line of the operation that threw it.

## TestScratch

`TestScratch` names the two directories `maxon test` makes for each test process, empty when the process
starts ([Scratch directories](/docs/cli/#commands)). The runner removes both when the process ends,
and a process that passes but leaves an entry in either fails, naming the entry. Each directory is named by
its physical path, every symbolic link along it resolved.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `TestScratch.outsideCheckout()` | `FilePath` | `TestScratchError.unavailable` | A directory in the system temp area, outside every checkout and project: where a test stages a project, since a `.maxproj` inside another project is refused (E2074). |
| `TestScratch.insideProject()` | `FilePath` | `TestScratchError.unavailable` | A directory under the project's `.maxon/test/`, for what must sit inside the tree, such as a copy of a compiler that finds `stdlib/` by walking up from itself. |
| `TestScratch.outsideCheckoutVariable` | `String` | — | `MAXON_TEST_SCRATCH`, the variable that names the first directory. |
| `TestScratch.insideProjectVariable` | `String` | — | `MAXON_TEST_PROJECT_SCRATCH`, the variable that names the second. |

Both throw `unavailable` in a process `maxon test` did not start, where the variable is unset, empty or unparseable as
a path.

## TestScratchError

The error `TestScratch` and `TestCompiler` throw in a process `maxon test` did not start.

```maxon
enum TestScratchError implements Error
	unavailable
end 'TestScratchError'
```

## TestCompiler

`TestCompiler` names the compiler that runs the tests: `maxon test` names the run's copy of its own executable to each test process it
starts, so that a test that runs the compiler (a language server, a build) runs the one under test and not another that
the machine has.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `TestCompiler.path()` | `FilePath` | `TestScratchError.unavailable` | The path of the run's copy of the `maxon` executable whose `maxon test` started this process, in the run's scratch directory: a build of the compiler while the run goes on changes no test's compiler. It throws `unavailable` in a process `maxon test` did not start, where the variable is unset, empty or unparseable as a path. |
| `TestCompiler.variable` | `String` | — | `MAXON_TEST_COMPILER`, the variable that names it. |
