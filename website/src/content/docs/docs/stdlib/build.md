---
title: Build
description: The API a build.maxon program uses to describe a build.
sidebar:
  order: 9
---

`Build` is how a target of a `.maxproj` project file, or a task of a `.maxtasks` file, describes what
`maxon build` compiles. A target is an exported function of no parameters returning `ExitCode`, and every build checks every
exported function of the file for that shape
(E3225,
E3002,
E3054); these
calls write the description as JSON to the file the driver names in `MAXON_BUILD_DESCRIPTION`, and the
compiler reads it back. With that variable unset the description goes to stdout, so a project file run
by hand can be inspected. A target describes one build, and a second description in the same run is
refused. The contract with the command line is documented under `maxon build` in
[CLI_REFERENCE.md](/docs/cli/).

```maxon
// app.maxproj
export function app() returns ExitCode
	Build.build("src")
	return 0
end 'app'

export function gen_tool() returns ExitCode
	Build.build("tools/gen.maxon", output: ".maxon/gen", debugInfo: false)
	return 0
end 'gen_tool'
```

## Build

| Function | Returns | Description |
|----------|---------|-------------|
| `Build.build(source String, output String = "", debugInfo bool = true, version String = "", defines StringArray = empty, rebuildWithOutput bool = false, inputs StringArray = empty)` | — | Describe one source file or directory compiled to one output. An empty `output` builds `.maxon/<name>`, `<name>` being the project or task file's own name. |
| `Build.buildWithConfig(config BuildConfig)` | — | Describe one full `BuildConfig`. A build compiles one source root, so a `sources` of more than one path is refused. |
| `Build.delegate(directory String, target String = "", inputs StringArray = empty)` | — | Describe a build by handing it to `directory`, built as `maxon build <directory>` builds it: a target of its own `.maxproj` file, run with that directory as its working directory, or, where it holds none, the directory as its own root, compiled as one program. `target` names one of its targets as `maxon build` does, each `_` written `-`; empty means its sole one, and one named for a directory with no `.maxproj` file is refused. `inputs` joins the delegated project's own. |
| `Build.emitBuildConfig(config BuildConfig)` | — | Write one configuration as a JSON object, every string JSON-escaped; `build`, `buildWithConfig` and `delegate` use it. |

`output` omits the extension; the compiler adds `.exe` on Windows.
`debugInfo` controls the `<output>.mxdbg` debug sidecar, which is written unless `--no-debug-info` is given on the command line.

| Constant | Type | Description |
|----------|------|-------------|
| `BuildDescriptionVariable` | `String` | `MAXON_BUILD_DESCRIPTION`, the environment variable that names the file the description is written to. |

## BuildConfig

| Field | Type | Description |
|-------|------|-------------|
| `output` | `String` | Where the executable goes, without an extension. Empty means `.maxon/<name>`, as for `Build.build`. |
| `sources` | `StringArray` | The one file or directory compiled as the program. An empty list is refused, and so is a list of more than one path: name the directory that holds them all. |
| `debug_info` | `bool` | Write the `.mxdbg` sidecar. |
| `version` | `String` | A dotted product version stamped into the binary (a `VS_VERSIONINFO` resource on Windows, `LC_SOURCE_VERSION` on macOS); empty means unversioned. A component that is not a number, or that the target's version field cannot hold, refuses the build. |
| `defines` | `StringArray` | `name=value` pairs, each replacing a top-level `String` constant's default, as `maxon build --define` does. |
| `directory` | `String` | The directory this build hands the work to, built as `maxon build <directory>` builds it: by its own `.maxproj` file, or, where it holds none, as its own root. Empty for an ordinary build; stating it alongside `sources` is refused. |
| `delegateTarget` | `String` | With `directory`, which of the delegated project's targets to build; refused where `directory` holds no `.maxproj` file. |
| `rebuildWithOutput` | `bool` | Once a build for the host succeeds, run the written program with the same command line in the same directory, adding `MAXON_SECOND_STAGE=1`, and exit with its exit code; a build that finds `MAXON_SECOND_STAGE` set ends at its own output. Stating it alongside `directory` is refused. See [Building again with the written program](/docs/cli/project-structure/#building-again-with-the-written-program). |
| `inputs` | `StringArray` | Files besides the sources whose contents the description depends on, resolved against the project file's directory. |

| Member | Returns | Description |
|--------|---------|-------------|
| `BuildConfig.create(sources StringArray, output String = "", debug_info bool = true, version String = "", defines StringArray = empty, directory String = "", delegateTarget String = "", rebuildWithOutput bool = false, inputs StringArray = empty)` | `BuildConfig` | A configuration with these fields. |

`defines` is how a project file puts something it computed into the binary, such as a version derived
from git. A define names a top-level constant of the program's own modules only; a name that matches no such constant, a constant of the standard
library included, or more than one, is refused (E3149, E3150), as is a
constant whose initializer is something other than a plain string literal (E3151). A `--define` on the
command line wins over the described build's.
