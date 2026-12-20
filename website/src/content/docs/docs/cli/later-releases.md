---
title: Returns in a Later Release
description: The commands and options of the previous compiler that the new one does not have yet, and where each is described.
sidebar:
  order: 9
---

The compiler of v0.6.0 is a new one, written in Maxon, and it does not carry everything the previous one had. Each of these returns in a
later release, and a command or option that is not here is refused, never ignored.

| What | Returns as | Until then |
|------|-----------|------------|
| `maxon lint` options ([#794](https://github.com/maxon-lang/maxon/issues/794)) | `--define`, `--metrics` and a target word | `maxon check` and `maxon build` |
| `maxon debug --dump-info` ([#795](https://github.com/maxon-lang/maxon/issues/795)) | the section `statements`, and a `.mxdbg` path as its input | the other sections of the sidecar of an executable |

Two options of the previous compiler's `build` are not coming back as they were: `--census-by-tag` and `--allocations-by-tag` are one heap
profile here, `build --heap-profile` read by `maxon heap run|report`, whose tag is the stack that allocated a box, never a compile phase.

[Breaking Changes in v0.6.0](/docs/release-notes/) lists every difference from the previous compiler, and
[the CLI reference](/docs/cli/) lists what this compiler has.
