# maxgrep

maxgrep searches files for lines that match a pattern. It takes ripgrep's flags and gives ripgrep 16's output, and is written in
Maxon alone: the regular expressions, the walk, the ignore rules, the decoding of text and the zstd reader are all here.

```bash
maxon build apps/maxgrep --output=maxgrep
maxgrep 'fn \w+' src
maxgrep --help
```

`maxgrep --help` lists every flag. The exit code is 0 where something matched, 1 where nothing did and 2 for an error.

## Patterns

- A pattern is one of Rust's `regex` crate, matched in time linear in the text. `-P`, or `--engine=auto` where the pattern needs it,
  reads it as PCRE2 does, with look-around, back references, atomic groups and possessive repeats, by backtracking. Recursion
  (`(?1)`) and the verbs (`(*SKIP)`) are refused.
- Classes, `\w`, `\b` and case folding are those of Unicode 16; `--no-unicode` makes them ASCII's.
- `-U` lets a match span lines.

## Files

- A walk leaves out hidden files, binary files and what `.gitignore`, `.ignore`, `.rgignore`, `.git/info/exclude` and git's global file
  name. `-u` turns that off, once for the ignore files, twice for hidden files and three times for binary ones.
- A NUL byte makes a file binary. A walk leaves out such a file from the 64 KB that hold its first NUL on, and what was found before is
  written with a warning. For a file that is named, for standard input and with `--binary`, the lines from there on are not written, only that
  the file matches. Where lines around a match are asked for, ripgrep tells of no match in some such files; maxgrep tells of each. `-a` takes every file for text.
- `-z` reads gzip and zstd files by itself, and those of bzip2, xz, lz4, Brotli and compress by their programs, which must be
  installed; `-E` names an encoding, and a UTF-16 or UTF-8 mark is followed
  without it.

## The cache

`--cache`, or `MAXGREP_CACHE=1`, keeps an index of what the files of a directory hold, with which a later search passes over the files
that cannot match. A file whose size or times changed is read again. **A file that is changed in place to the same size, and whose
times are then put back, is not noticed.** The index is below `MAXGREP_CACHE_DIR`, or else `XDG_CACHE_HOME`, `LOCALAPPDATA` or `~/.cache`, and
`MAXGREP_NO_CACHE=1` turns it off.

## Settings

`MAXGREP_CONFIG_PATH`, or else `RIPGREP_CONFIG_PATH`, names a file of flags, one on a line, which come before those of the command
line.

## Its parts

| Directory | Holds |
|---|---|
| `settings/` | the flags, their table and what they come to |
| `walk/` | the directories, the ignore rules, the globs and the file types |
| `regex/` | the parser, the program, the lazy automaton, the simulation, the backtracking matcher and the literals that a search looks for first |
| `search/` | the search of one file, its decoding and its output |
| `run/` | the threads, the order of their output, and the parts that a large file is searched in |
| `cache/` | the index of `--cache` |
| `zstd/` | the reader of zstd |

`maxon test apps/maxgrep` runs its tests. `regex/unicode_gen.maxon` is written by `tools/gen/unicode/`.
