---
feature: terminal-color-detection
status: stable
keywords: [terminal, tty, color, colour, ansi, NO_COLOR, TERM, Console.stdoutWantsColor, stdoutWantsAnsiColor]
category: system
---

# `Console.stdoutWantsColor()` — may this program's output carry ANSI escapes?

## Documentation

| Function | Meaning |
|---|---|
| `Console.stdoutWantsColor() returns bool` | `true` when this process's standard output is a terminal that wants colour |

### When to use colour

The library calls `__Builtins.stdoutWantsAnsiColor()`, which returns a `bool`. Automatic colour requires
all three conditions.

1. **Standard output is a character device.** Windows checks `GetFileType` for `FILE_TYPE_CHAR`.
   Linux and macOS check the file type from `fstat` for `S_IFCHR`. An ordinary file or a pipe gives
   `false`, so captured text stays free of automatic colour escapes.
2. **`NO_COLOR` is unset.** Its presence disables colour, even with an empty value.
3. **`TERM` differs from `dumb`,** compared case-insensitively. An unset `TERM` passes this check.

When these conditions hold on a Windows console, the runtime enables processed output and virtual
terminal processing before returning `true`. It preserves all other mode bits and returns `false` if
it cannot enable those modes. Other character devices, including `NUL`, need no console mode change.

On `wasm32-wasi`, the component receives an output stream without a way to ask what is connected to it.
The call compiles there and always returns `false`. A caller can use the same code on every target.

### Colour in test reports

`maxon test --color=auto` calls `Console.stdoutWantsColor()`. With `--color=always` the report includes
ANSI escapes even when redirected. On a Windows console the runtime also requests virtual terminal
processing when writing an escape character, so callers that explicitly request colour can use it
without first asking the predicate. A pipe or file receives the original bytes.

## Tests

<!-- test: terminal-color-detection.answers-false-when-stdout-is-captured -->
The spec runner captures standard output, so this case must get `false`. The Windows runtime corpus
also runs a child on a pseudo console with virtual terminal processing disabled. It checks that a
successful colour query enables both required modes and preserves the other flags.

With `NO_COLOR` and `TERM` unset, a terminal, Windows `NUL` and Unix `/dev/null` give `true`.
On those devices `NO_COLOR` set to any value gives `false`. With `NO_COLOR` unset, the values
`dumb`, `DUMB` and `DuMb` for `TERM` give `false`, while `xterm`, `dumber` and `dum` give `true`.
```maxon
function main() returns ExitCode
	if Console.stdoutWantsColor() 'wantsColor'
		return 1
	end 'wantsColor'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: terminal-color-detection.is-stable-across-calls -->
With the same standard output and environment the two calls agree. Enabling the console modes
again leaves them enabled.
```maxon
function main() returns ExitCode
	let first = Console.stdoutWantsColor()
	let second = Console.stdoutWantsColor()
	if first == second 'agree'
		return 0
	end 'agree'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: terminal-color-detection.degrades-to-false-on-a-lane-with-no-terminal-notion -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
The WASI component must build and return `false` because the host gives it only an output stream.
```maxon
function main() returns ExitCode
	if Console.stdoutWantsColor() 'wantsColor'
		return 1
	end 'wantsColor'
	return 0
end 'main'
```
```exitcode
0
```
