---
feature: compiler-directives
status: stable
keywords: directive, if, elseif, else, endif, conditional, preprocessor
category: language
---
# Compiler directives

## Documentation

Maxon supports conditional compilation via `#if` / `#elseif` / `#else` / `#endif` directives. The condition is evaluated at parse time against the active build target.

**Syntax:**
```maxon
#if os(Windows)
// Windows-only code
#elseif os(Linux)
// Linux-only code
#else
// code for every other system
#endif
```

**Arms:** `#elseif condition` stands between an `#if` and its `#else` or `#endif`, any number of times. The arm compiled
is the first whose condition holds, or the `#else` arm where none does. The condition of an `#elseif` that follows the arm
taken is not read, and an `#elseif` after the `#else` is never compiled.

**Supported predicates:**
- `os(Name)` — matches the build target's OS (`Windows`, `Linux`, `Macos`, `Wasi`).
- `arch(Name)` — matches the build target's CPU (`x64`, `arm64`, `wasm32`).
- `testing(true|false)`, `rcSanitize(true|false)`, `leakReport(true|false)` — build flags this compiler does not have; always false.
- `debugstream(true|false)` — true when the build carries `--debugstream` (the DebugStream producer).
- `bootstrap(true|false)` — true when the build is by a seed and carries `--bootstrap`; every other build has `bootstrap(false)`.

**Boolean operators:** `and`, `or`, `not`, plus parentheses for grouping.

**Nesting:** `#if`/`#endif` pairs may nest. Each `#endif` closes the most recent `#if`.

**Directives are valid at any of the following positions:**
- Top-level (between declarations)
- Inside a `type`, `enum`, `union`, `interface`, or `extension` body
- Inside a function body (between statements)

## Tests

<!-- test: directives.both-branches-balance -->
```maxon
function main() returns ExitCode
	#if os(Wasi)
		return 42
	#else
		return 42
	#endif
end 'main'
```
```exitcode
42
```

<!-- test: directives.not-doubles-back -->
```maxon
function main() returns ExitCode
	#if not os(Wasi)
		#if os(Wasi)
			return 99
		#else
			return 10
		#endif
	#else
		#if not os(Wasi)
			return 99
		#else
			return 10
		#endif
	#endif
end 'main'
```
```exitcode
10
```

<!-- test: directives.or-always-true -->
```maxon
function main() returns ExitCode
	#if os(Windows) or os(Linux) or os(Macos) or os(Wasi)
		return 5
	#else
		return 99
	#endif
end 'main'
```
```exitcode
5
```

<!-- test: directives.dead-branch-unparsed -->
```maxon
function main() returns ExitCode
	#if not os(Windows) and not os(Linux) and not os(Macos) and not os(Wasi)
		this_function_does_not_exist_and_should_not_be_parsed()
	#else
		return 13
	#endif
end 'main'
```
```exitcode
13
```

<!-- test: directives.arch-supported -->
```maxon
function main() returns ExitCode
	#if arch(x64) or arch(arm64) or arch(wasm32)
		return 7
	#else
		return 99
	#endif
end 'main'
```
```exitcode
7
```

<!-- test: directives.doc-comment-after-condition -->
```maxon
function main() returns ExitCode
	#if os(Windows) /// a doc comment riding the directive line
		return 7
	#else /// and on the else
		return 7
	#endif /// and the endif
end 'main'
```
```exitcode
7
```

<!-- test: directives.compiler-name-is-not-a-predicate -->
There is one compiler, so a condition asking WHICH ONE is compiling can only ever answer itself. `compiler`
is not among the accepted functions, and naming it is the same refusal any other unknown function gets —
loud, rather than a condition that is quietly always false.
```maxon
function main() returns ExitCode
	#if compiler(maxon)
		return 1
	#else
		return 31
	#endif
end 'main'
```
```maxoncstderr
error E2064: <fragment>:3:6: Unknown conditional compilation function 'compiler'. Expected 'os', 'arch', 'testing', 'rcSanitize', 'leakReport', 'debugstream', or 'bootstrap'.
```

<!-- test: directives.bootstrap-false-in-every-other-build -->
A build that no seed makes has `bootstrap(false)`, so the `#else` of `bootstrap(true)` is the branch it compiles.
```maxon
function main() returns ExitCode
	#if bootstrap(true)
		return 99
	#else
		return 21
	#endif
end 'main'
```
```exitcode
21
```

<!-- test: directives.bootstrap-true-in-a-build-by-a-seed -->
`<!-- Bootstrap -->` gives the case's compile the flag `--bootstrap`, as every build by a seed has it, so `bootstrap(true)`
holds and the `#else` branch is left out.
<!-- Bootstrap -->
```maxon
function main() returns ExitCode
	#if bootstrap(true)
		return 22
	#else
		return 99
	#endif
end 'main'
```
```exitcode
22
```
