# gen — the generators, in Maxon

The generators of the repository's `*_gen.maxon` files. One program, a module per generator, shared helpers as modules:

| Module | Holds |
|---|---|
| `main.maxon` | `gen` runs every generator; `gen <name> [arguments]` runs one. The generators are the enum `Generator`, in the order `gen` runs them; `main` refuses a word after a generator's name that it does not take (only `diag` takes one, `--maxon=<maxon repository>`), calls the generator's `run`, which gives every output, and writes them |
| `diag/` | `maxon-bin/diag/codes.tsv`, `messages.tsv` to `codes_gen.maxon`, `descriptions_gen.maxon` (a line a code with its description, which `describeCode` reads) and `messages_gen.maxon`; `gen diag --maxon=<maxon repository>` checks the code table against maxon's `ErrorCodeRegistry.maxon` instead |
| `instructions/` | the preamble of `docs/WRITING_MAXON_CODE.md` (its text between the title and the first `##` heading, without the closing `---`) to `maxon-bin/mcp/instructions_gen.maxon`, the constant `AgentInstructions` that `maxon mcp` answers as its instructions; a preamble of 4,096 bytes or more, which Claude Code would cut, is refused |
| `skills/` | `docs/WRITING_MAXON_CODE.md` and `docs/CANRA_SPECS.md` to `maxon-bin/mcp/skills_gen.maxon` (`embeddedSkills`), the skills that `maxon mcp` serves, each file with its SHA-256 and byte count: `writing-maxon`, whose `SKILL.md` holds the syntax that does not exist, the mandatory rules and the preamble's closing checks, and whose reference files hold every other section, and `canra-specs`, the guide whole. `skills/table.maxon` (`headingTable`) gives each `##` section its file, or splits it and gives each of its `###` parts one; a heading with no row, a row with no heading, a link to a section or document that is not there and a link over two lines are refused. A link becomes a relative path within the skill or the name of the installed document, and the comments that only the samples step reads are left out |
| `markdown/` | the lines of a Markdown document, each with whether a fenced block holds it and the heading it is, and the closing break of a section, which `instructions/` and `skills/` share |
| `replay/` | copies the compiler's rerun command renderer from `maxon-bin/replay/line.maxon` into `tools/gate/replay/line_gen.maxon`, `tools/fuzzshards/replay/line_gen.maxon` and `tools/ci/replay/line_gen.maxon` so each project can call `replay.line` |
| `fuzzwalk/` | copies the record of a fuzz run's walk and the line of its counts, `maxon-bin/dev/fuzzwalk/walk.maxon` and `tally.maxon`, into `tools/fuzzshards/walk/walk_gen.maxon` and `tally_gen.maxon`, so that the nightly runner reads what the compiler's fuzz writes, and what the runner tells CI of its run, `maxon-bin/dev/fuzzwalk/annotations.maxon`, into `tools/fuzzshards/walk/annotations_gen.maxon` and `tools/ci/annotations_gen.maxon` |
| `testrule/` | copies the gate's rule of how a named file of tests is run from `tools/gate/suites/testrule.maxon` into `tools/ci/testrule_gen.maxon`, so that CI's tool runs a manual file by the command and the program the gate runs it by; with it the rows of the plants files (`tools/gate/suites/plantrows.maxon`) and the name of the variable that tells a test of `maxon-dev` (`tools/gate/compilers/developmentvariable.maxon`) |
| `targets/` | the one reader of a table of targets, `targets/table.maxon` (`TargetTable`), which `fuzzlanes/` reads `tools/scripts/targets/targets.tsv` with, and copies of it in `tools/gate/hosts/targets_gen.maxon`, `tools/ci/targets_gen.maxon` and `tools/release/targets_gen.maxon` for the gate, CI's tool and the release program |
| `benchrun` in `main.maxon` | copies the executable code size readers from `tools/gate/selftime/size.maxon` into `tools/benchrun/size_gen.maxon` so `benchrun maxon` and `gate selftime` measure code size alike, and the flags and file helpers of `tools/probes/` (`flags.maxon`, `files.maxon`) into `tools/benchrun/flags_gen.maxon` and `files_gen.maxon`, and the file helpers into `tools/benchrun/harness/files_gen.maxon` besides, each of which names the `Failure` of the module that compiles it |
| `releases/` | `RELEASE_NOTES.md` to `maxon-bin/driver/releases_gen.maxon`: the releases its `## X.Y.Z — <date>` headings name, newest first (`releasedVersions`), and the breaking changes of `## Unreleased` and of each release, in the file's order (`notedBreakingChanges`, a change's version being `unreleasedVersion` under `## Unreleased`), which `maxon-bin/driver/releases.maxon` reports from. It owns the format of a breaking change: a `- ` bullet under `### Breaking changes`, with exactly one `Fix:` line, both wrapping onto lines indented two spaces, `####` headings grouping them; a heading that is neither `## Unreleased`, first, nor a release older than the one above it, a line that is neither, a bullet with no fix or a second one, and a file with no release are refused at their line |
| `cheader/` | `maxon-bin/cheader/headers.tsv`, `include/` and `predefined/` to `maxon-bin/cheader/tables_gen.maxon`: the text of each standard header by its name and target (`standardHeader`), each target's list of predefined macros (`predefinedMacros`), the names that its compiler knows without one (`builtinName`) and the macros of its C libraries by header (`libraryMacros`, packed from the `library.<system>.tsv` that `probes macros` writes), with the names of the libraries that were measured (`measuredLibraries`), and the copies of the kinds of its rows (`maxon-bin/cheader/librarykinds.maxon`) and of `tools/probes/brought.maxon` that `tools/probes/` and `tools/gen/cheader/` compile. A header that no row of `headers.tsv` names, a target without a list, a name twice and a name that the list of a target of its row already defines are refused |
| `grammar/` | `maxon-bin/syntax/Maxon.g4` to `maxon-bin/ast/nodes_gen.maxon`, `maxon-bin/syntax/tokens_gen.maxon` (with the lexer's DFA), `maxon-bin/syntax/parser_gen.maxon` and `tools/convert/reserved_gen.maxon`; with `maxon-bin/syntax/keywords.tsv` (the class of each keyword and contextual word) and its template `grammar/maxon.tmLanguage.template.json`, the editor's grammar `vscode-extension/syntaxes/maxon.tmLanguage.json` (`textmate.maxon`), whose name has no marker, so the gate lists it (`sys.unmarkedGeneratedFiles`) |
| `ir/` | the table of IR operations, `maxon-bin/ir/ops.tsv`, to `maxon-bin/ir/ir_gen.maxon` (the records, constructors, accessors, printer, visitors and the queries of passes and of the machine model) and `maxon-bin/ir/evaluate_gen.maxon` (what each operation computes) |
| `library/` | `stdlib/files.txt` to `maxon-bin/project/librarydirs_gen.maxon`, the directories of the modules of the library that the listing names, which a `tier: stdlib/<module>` line may stage a case in |
| `target/` | `maxon-bin/backend/targets.tsv` to `maxon-bin/ast/targets_gen.maxon` (the target model, with the bytes of an address on each architecture, 4 or 8), `maxon-bin/backend/regs_<target>_gen.maxon` (each target's conventions and the masks of its registers) and `maxon-bin/target/registers_gen.maxon` (the register files the backend and the debugger both read) |
| `x64/` | the x64 instruction table, `maxon-bin/backend/x64.tsv`, to `maxon-bin/backend/x64_gen.maxon` (the encoder of every form, the choices and sequences, the form enum and the encoder of a machine instruction) and `maxon-bin/backend/x64_golden_gen.maxtest` (what the golden test asks of the table: the encoder of a name, the forms with the kinds of their parameters, the twins, the 256-bit forms, the choices and the sequences); the VEX twins and their 256-bit counterparts are derived from the legacy rows; it holds only its encoding and its own forms, and the rest of a form row is `insn/`'s |
| `arm64/` | the arm64 instruction table, `maxon-bin/backend/arm64.tsv`, to `maxon-bin/backend/arm64_gen.maxon` (the encoder of every form, the encodings of the immediates that are no plain field, the ladder that sets a register to any word, the form enum and the encoder of a machine instruction) and `maxon-bin/backend/arm64_golden_gen.maxtest` (the encoder of a name and the forms with the kinds of their parameters, for the golden test); the helpers and the ladder are text; it holds only its encoding and its own forms, and the rest of a form row is `insn/`'s |
| `machine/` | the instruction sets that `x64/` and `arm64/` read and check from their tables (`instructionSet`, as `isa/` describes one) and the register files of `maxon-bin/backend/targets.tsv` to `maxon-bin/backend/machine_gen.maxon` (what the machine IR asks of every form by FormID, and each architecture's register file and named forms) |
| `rule/` | the rewrite rules (`maxon-bin/opt/generic.rules`, `pressure.rules`) to `maxon-bin/opt/rewrite_gen.maxon` and each instruction set's selection rules (`maxon-bin/backend/x64.rules`, `arm64.rules`) to `maxon-bin/backend/lower_<isa>_gen.maxon`, checked against the IR table (`ir/`), the instruction sets (`x64/`, `arm64/`, with the shapes of their forms and choices) and the commutative cases, `maxon-bin/ir/commutative.tsv`; the types, constants and functions of the backend's hand-written source say which conversions need no `try`, their integers read by `source/` |
| `isa/` | an instruction set as `machine/` and `rule/` see it: what the machine IR asks of each form, the forms of the `named` rows by their roles, the shapes a selection rule may name (`Shape`, `ShapeParam`, `Role`) and the general registers, and the conditions of the machine IR in order (`conditionNames`) |
| `insn/` | what every instruction table says beyond its encoding, which `x64/` and `arm64/` read and check alike, as Go's `ssa/_gen/main.go` does for its architectures: the words of operand and form rows (`Access`, `readAccess`, none for `-`; `Effect`, the set `Effects`), a form's registers in machine order with its effects and allocation columns (`Form`: `uses`, `vectorMask`, `useLetter`, `registerParam`, `checkAlloc`, whose fixed registers are checked against the register file's `reserved`, and `machineForm`), the conditions (`Condition`, `checkConditionNames`) and named rows (`readNamed`), an encoder's parameters and the golden test's arguments (`Param`, `goldenArgs`), one `Problem` naming the table, and the driver `run`, which reads the table of an architecture (`Arch`) and gives what its `generate` makes of it |
| `abi/` | `maxon-bin/backend/abi.tsv` (the records laid out field by field, each `field` row lowering to the constant of its offset, checked for overlap, alignment, width, extent, offsets and missing fields; the named numbers of the boxes, Linux's and macOS's calls and records, the event entry's layout, the named bits of the runtime's words, two bits of a word at one place refused, the library functions of macOS and Windows an executable may call, and those of Linux that the worker of a foreign type calls, each with its C signature) to `runtime/layout_gen.maxon`, `maxon-bin/ast/layout_gen.maxon`, `maxon-bin/ir/layout_gen.maxon`, `maxon-bin/backend/layout_gen.maxon`, `maxon-bin/target/layout_gen.maxon` (its rows that name `target`), `maxon-bin/mxdbg/contract_gen.maxon` (the figures a debugger reads, its rows that name `debugger`), `maxon-bin/mxdbg/format_gen.maxon` (the byte layout of the `.mxdbg` sidecar, its rows that name `sidecar`, in bytes, under mxdbg's name of each), `maxon-bin/toolchild/layout_gen.maxon`, `maxon-bin/dev/model/layout_gen.maxon` (the machine model's figures, its rows that name `model`, and `linuxSyscallName`, which names each `linuxSys` row's call), `maxon-bin/dev/interp/park_gen.maxon` (`ParkKind` and `parkKindText`, its rows that are `waitReason`) and `maxon-bin/ast/imports_gen.maxon` (`HostImport`, a case for each import row with its system, C name and fixed words, `hostImportNamed` and `rtDll`; a Windows row with fixed words, a name twice in a system, two rows of one case and a system whose programs import nothing, by the target table's `reach`, are refused); a `workerImport` row is a case of `WorkerImport` in the backend's file, with its C name and signature |
| `syscalls/` | `maxon-bin/dev/model/syscalls.tsv` and `imports.tsv` to `syscalls_gen.maxon` and `imports_gen.maxon` in that module. The same generator turns `maxon-bin/dev/model/programs.tsv` into the shared loader and program call sequences in `programs_gen.maxon`, with the text of each script that a program runs, read from the support file of `tests/support/` that the table names, and `maxon-bin/dev/model/cfunctions.tsv`, what the model says of the C library that a foreign library's worker calls, into `cfunctions_gen.maxon`. A shared reader checks one row per `linuxSys` constant or Windows import in `maxon-bin/backend/abi.tsv`. Each answered call names a native test case, each Windows answer and each Linux choice a source. Each `workerImport` row of `abi.tsv` has a row of `cfunctions.tsv`, and each function that is answered there names its source and the case that holds it. The generated dispatch (`outcomeOfCall` and `windowsImport`) answers each call or names its gap. |
| `cache/` | the declarations of the types of `maxon-bin/diag`, `table`, `ast`, `ir`, `opt`, `check`, `cheader`, `safeffigen`, `projectfile`, `driver`, `dev.model` and `dev` (read by a short scan of each line) and `maxon-bin/driver/cache.tsv` (the stored types, `root`, the fields a stored value leaves out, `derived`, the fields that use a scalar encoding, `codec`, the digested types, `digest`, the one field a record's digest writes with its mask, `only`, and the keys of a digested map, `keys`) to `maxon-bin/<module>/cache_gen.maxon`, or, for what only the roots of a row written `module/stem` reach, to `<stem>_gen.maxon` of that module: the store and load functions of every type a stored value reaches (`emit.maxon`), and the digest of every type a digested value reaches (`digest.maxon`), which names a function or a type by its link name, writes a map in the order of its keys' link names, or of its keys where they are texts, and refuses any other position, naming the field; it reads `int(lo to hi)`'s bounds through `source/` and `bits(n)` as `fmt.Sscanf` does |
| `unicode/` | Unicode's data files in `runtime/ucd/` (`GraphemeBreakProperty.txt`, `emoji-data.txt`, `DerivedGeneralCategory.txt`, and for the properties `CaseFolding.txt`, `DerivedCoreProperties.txt`, `PropList.txt`, `PropertyAliases.txt`, `PropertyValueAliases.txt`, `ScriptExtensions.txt`, `Scripts.txt`, Unicode 16.0.0) and `runtime/unicode.tsv` (the grapheme cluster classes, `class`, and the General_Category values in maxon's numbering, `category`) to the grapheme table of `runtime/`, `maxon-bin/dev/interp/` and `maxon-bin/syntax/` (`unicode_gen.maxon`) and the category tables of `runtime/` and `maxon-bin/dev/interp/` (`ucdtables_gen.maxon`), and to `apps/maxgrep/regex/unicode_gen.maxon` the properties that `\p{…}` of a pattern names and the pairs of code points that differ only in case |
| `floatpowers/` | nothing but its own constants, to `runtime/floatpowers_gen.maxon` and `maxon-bin/ast/floatpowers_gen.maxon`: the powers of ten that the shortest digits of a float are scaled by (`runtime/floatdigits.maxon`), each rounded up to 128 bits and computed with whole numbers, six bits to a character (`unicode/`'s `pushDigits`), and the constants of its logarithms, which every run holds to whole numbers over every exponent of a double; the two files differ in `floatPowerChunk`, which reads eight characters as one word of raw memory in the runtime and a byte at a time in the compiler |
| `builtin/` | the tables of the built-ins, `maxon-bin/ast/builtins_types.tsv` (the built-in types), `maxon-bin/ast/builtins_functions.tsv`, `builtins_library.tsv` and `builtins_raw.tsv` (the functions and methods, read in that order) and `maxon-bin/ir/runtime_entries.tsv` (the runtime's units, entries and the functions that define them), which it reads and checks (`table.maxon`, `check.maxon`, `functions.maxon`, `entries.maxon`, `load.maxon`, which parses each row's signature, merges the rows of an intrinsic and holds each row's columns, spans, entry, family with the words of its parameters, and twin, and each row that is one call of its entry to the words and the result of the entry's function; `results.maxon` holds each row's result to what the runtime's function gives for it: a range, a Bool or an enum that the function does not declare too is refused, unless the row says `resultOf=inline`, and a record or a union with such a part (through the records and unions it holds) is refused unless the row says `resultParts=bounded`; what `resultOf=` and `resultParts=` claim of the lowering and the runtime is not checked, nor are the error word of a row that throws and the elements of an array or another generic instance; `families.maxon` reads and checks the `family` and `parameter` rows that declare each family's parameters, of the functions' tables and of the runtime entries' alike, and a row's words of them), to `maxon-bin/ast/builtins_gen.maxon` (`declare.maxon`), `maxon-bin/ast/builtins_record_gen.maxon`, `maxon-bin/ir/runtime_gen.maxon`, `maxon-bin/ir/intrinsics_gen.maxon`, `maxon-bin/check/builtins_gen.maxon`, `maxon-bin/dev/interp/builtins_gen.maxon` (which reads whether each entry function of `maxon-bin/dev/interp` throws, and the header of each handler of a family of the runtime entries' table), `maxon-bin/casewords/haltreasons_gen.maxon` (`HaltReason`, of the `reason` rows), `maxon-bin/dev/interp/failures_gen.maxon` (the error word of each `hostFailure` row's enum) and `tools/convert/builtins_gen.maxon` (`outputs.maxon`), the long functions cut into parts of at most 160 lines (`output.splitRows`); and the runtime's files the interpreter, the lexer, the compiler and the library share, copied to `maxon-bin/dev/interp/textops_gen.maxon` and `maxon-bin/syntax/textops_gen.maxon` (each ending in the host of the text operations for a module with no runtime, `textops_host.template`), the decoder of code points to `stdlib/text/json/Utf8Decoder_gen.maxon`, `maxon-bin/dev/interp/ucd_gen.maxon`, `maxon-bin/dev/interp/hashfold_gen.maxon`, `maxon-bin/dev/interp/hashfinish_gen.maxon`, `maxon-bin/ast/floatdigits_gen.maxon`, `maxon-bin/ast/floatprecision_gen.maxon`, `stdlib/text/parsable/FloatPrecision_gen.maxon`, `maxon-bin/ast/floatexact_gen.maxon`, `stdlib/core/HashFinish_gen.maxon` and the bytes that no path holds to `maxon-bin/dev/interp/pathBytes_gen.maxon` and `stdlib/system/directory/pathBytes_gen.maxon`; `types.maxon` reads a type or a parameter cell (`parseType`, `parseParam`, `parseSignature`). The public functions’ help column supplies both the hover text and `docs/BUILTINS_gen.md` |
| `fuzzlanes/` | `tools/fuzzshards/lanes.tsv`, the table of fuzz lanes (its header says what each column holds), and its template `fuzzlanes/nightly-fuzz.template.yml`, to `.github/workflows/nightly-fuzz.yml` (whose name has no marker, so the gate lists it, `sys.unmarkedGeneratedFiles`), `tools/gate/suites/fuzzlanes_gen.maxon` (the gate's fuzz steps), `tools/fuzzshards/lanes_gen.maxon` (the flags of the lanes that print no counts), `tools/reach/lanes_gen.maxon` (the lanes as `tools/reach/` runs them), `maxon-bin/dev/fuzzlanes_gen.maxtest` (the rows as the compiler's test reads them, held by `maxon-bin/dev/fuzzlanes.maxtest`) and `docs/FUZZ_LANES_gen.md`, and copies `fuzzlanes/limits.maxon`, the share of its limit over which a job is near it and GitHub's own limit, into `tools/ci/limits_gen.maxon`, so that the measured minutes and the verdict of a run are held to one share; a placeholder is a name between two `@@`, and a shape a part of the template filled once a job. It refuses, writing nothing and naming the file of each problem: a row of `tools/fuzzshards/times.tsv`, the measured minutes of each fuzz job on each target, that is over 75% of its job's bound, names no fuzz job or a target that the job does not run on (a job on the services runner runs on the target of the role `services`, every other on each of the role `nightly-fuzz`), is the second of its job and target, or is not a job, a target and whole minutes, and a table with no header; a nightly with no fuzz job, or with a fuzz job whose step is not bounded under the job's bound or names no `FUZZ_OUT`, or whose upload is not that whole directory under `if: failure()`; and a table of targets that does not give the role `services` to exactly one native target |
| `reach/` | copies for `tools/reach/`, the measure of what `maxon-dev fuzz` reaches: `tools/convert/lexer.maxon` to `tools/reach/lexer_gen.maxon` and `tools/fuzzshards/filedrun.maxon` to `tools/reach/filedrun_gen.maxon` |
| `tsv/` | reading a table: its rows with their line numbers, empty lines, comments and carriage returns left out, a cell's words (`fields`, Go's `strings.Fields`, with `isSpace`, which `grammar/` shares; `words`, none for `-`), text without the white space at its ends (`trimmed`, Go's `strings.TrimSpace` over ASCII, which `rule/`, `cache/`, `unicode/` and `builtin/` share), and a number cell, every one read by one reader (`numberOf`: a minus, then decimal or `0x` hex in either case, a leading 0 being no octal, each up to a word) as a signed word (`integer`), a word (`unsigned`) or a 64-bit pattern after `0x` (`pattern`), which `x64/` and `arm64/` share, a refusal naming the integers its column holds (`Holds`); a row's cell as text (`Row.text`, empty for `-`), a number that is not negative (`Row.number`) or one of two words (`Row.choice`), each refusal a `CellError` at the row's line, which names the words of its column, an enum's `allCaseNames` where an enum reads it, and which a generator's error wraps |
| `ascii/` | the classification of ASCII over bytes (`isDigit`, `isUpper`, `isLower`, `isHexDigit`), why digits of a base are no word (`valueOf`, the library's `Count.fromDigits` with its refusal told as none, a character that is no digit, or a word's overflow, which `tsv/` and `source/` read through), a sign and a magnitude as a signed word (`signedOf`), and the bounds of a word (`maxWord`, `maxSigned`, `signBit`) |
| `source/` | what the generators read of Maxon source: an integer as Go's `big.Int` reads it in base 0 (`integerOf`, a `Bound` with its sign and whether it is past 64 bits; `IntegerError` says why text is none), which `cache/` and `rule/` share, where a bracket closes (`closingAt`), and the functions whose declarations show that no call comes back (`neverReturning`), after whose calls `rule/` and `builtin/` write no return |
| `output/` | every read of an input and write of an output: `readText` (an input's text), `maxonFiles` (the Maxon files of a directory, in order), `written` (writes only a file whose text changes) and `removed` (deletes a file that exists), each taking the repository's root, joining it to the path in one place, and refusing with `FileError`, which names the path and which every generator's error wraps; `Output` (a `.maxon` one goes through the library's `writeLineIfs`) and `quoted` (a Maxon string literal, with `literal` for one whose braces are escaped too); and the body of a generated function of many rows cut into functions of at most 160 lines each (`splitRows`, `parts.maxon`), since the backend's time on a function grows faster than its length, which `builtin/` and `releases/` share |
| `fixture/` | what the tests (`*.maxtest`) share and no generator uses: `replacedOnce` (a table's text with its first place of a word replaced, panicking where it is absent) and `outputCode` (the text of the output at a path, panicking where there is none) |

Every generator is given the repository's root (`main` passes `.`, since the gate runs `gen` there) and names its files from there: a path stays as the repository spells it, and `output` joins the root to it where it touches the file system. A test passes the root as the path from its own directory (`../..`, a constant of the module's tests), since `maxon test` starts a test process in its file's directory.

## Who reads a generated declaration

A generated declaration is private to its directory, and a generator writes no visibility word. Each generator has a table of
its outside readers, `tools/gen/<generator>/outside.txt`: a row is a generated file and the name of a declaration of it, apart
by a tab, and an empty line or one that starts with `#` says nothing. A generator ends its `run` with
`output.withOutside(root, generator:, outputs:)`, which reads its table and writes `export ` on each named top-level declaration
and on the members of a named type, union, enum or extension; a row `Type.member` exports that member alone. A row that names no
declaration of its file is refused. A generator knows who reads its output from its table alone, never from its consumers' source:
a consumer outside the directory that starts to read a private declaration gets the compiler's visibility error, and adds the
declaration to the table. So an `export` is never left over (E3092 holds every one), and no generated file is exempt from it.
Output's tests fail on a literal of any other generator that holds `export `.

A helper that each row of a family could have (the bit of an IR effect, the text getter of a node's field, a convention's shadow
bytes, a declaration of a copy of a runtime file) is written only where the family's table asks for it, so no generated file holds
a declaration nothing reads (E3219 holds every one, and `lint --fix` leaves a generated file to its generator). Where the source
table has a column for it, the column asks: the `to` cell of a row of `maxon-bin/backend/abi.tsv`, the `const` cell of a case of
`maxon-bin/ast/builtins_types.tsv`, the flag `holds` of a form of `maxon-bin/backend/arm64.tsv`. Elsewhere a generator has a
table of helpers, `tools/gen/<generator>/helpers.txt`, of rows as `outside.txt`'s are: `output.Helpers.read` reads it, the
generator asks `Helpers.asks(path, name:)` before it writes such a helper, and `output.withHelpersAndOutside` ends its `run`,
refusing a row that names no declaration it wrote. A reader that starts to name a helper no row asks for gets the compiler's
error for an unknown name, and adds the row.

Neither audit judges the runtime's modules: a row that gives the runtime a declaration it does not read is caught by no
gate, so whoever removes the last reader in runtime/ takes the file off the row.

## How the gate runs it

`.\tools\gate.ps1 generate` runs every generator, and the gate's step `generators` runs it and fails when a `*_gen.*` file
changed. Both build `tools/gen/` with the seed (`tools/gate/programs`, shared with `tools/convert/`, which keeps the build with a stamp of
what it was built from and builds nothing while that stays as it is), so `tools/gen/` uses only what the seed compiles, as `tools/gate/` does.
`maxon-bin/.maxon/maxon` is built from the generated files that the generators write again, so it cannot build them: after a rebase that
kept main's copy of a generated file in conflict (`gate land`), `maxon-bin/` names what only the merged tables give, and no compiler
of the sources builds until the generators ran. A stale generated file fails the step. The build cache makes the build of an unchanged
`tools/gen/` about 0.06 s. The tests (`*.maxtest`) run in the step `generators' tests` (`maxon test tools/gen`), and the step
`layout` holds `tools/gen/` to `fmt`.

## A new generator

Write `tools/gen/<name>/` beside `diag/`, whose `run` gives every output it writes, and add it to `main.maxon`'s `Generator` and `outputsOf`; its tests go in `tools/gen/<name>/<name>.maxtest` (a test that
regenerates and diffs is the gate's step already). A generator that refuses its input `throws` a union of its problems, a case per problem with the line it is at, and the
case's `text()` writes the `path:line: what` that `main` prints (`CodeError`, `MessageError`, wrapped in
`DiagError`): the language's spelling of Go's `(T, error)`. It reads its inputs with `output.readText` and wraps the
`output.FileError` in a case of its union, so a file it cannot read is refused by its path, never read as empty.

## What was awkward

- A `try ... otherwise (error)` handler is a block, so wrapping one error type in another takes three lines a call
  (`readTables`).
- `for c in text` gives a `String` a grapheme and the library's `Ascii` takes a `Character`, so the classification of ASCII
  names is over bytes (`isDigit`, `isUpper`, `isLower` in `ascii/`, which `diag/` and `abi/` share); maxon's library has no
  such predicates, so they stay here, proposed as an addition to the library.
- The Go's regular expressions became short predicates; there is no regular expression library.
- A record is built only inside its own type's functions (`E3076`), so each row's type reads its own row (`Os.fromRow`,
  `Convention.fromRow` in `target/table.maxon`); a record that refers to another holds it, or its name, rather than an index,
  which every read would have to prove or `try`.
- `{mask:X}` of a `bits(64)` writes a mask as Go's `%X` does, and `trimEnd(CharacterSet.newlines)` is Go's
  `strings.TrimRight(s, "\n")` on generated text.
- Building text by `b = "{b}..."` is fast enough for every generated file.
- The range analysis proves many `get(i)` and `last()` in range, and refuses a `try` there (`E3944`); write the `try` only
  where it asks for one.
- The grammar's pointers (a rule, an alternative, an element, a field, a regular expression) are handles, indices into arrays
  of the grammar and the model, and the Go's closures (the branches of a choice, the lists' setters) are calls in turn
  (`choiceStart`, `choiceArm`, `choiceEnd`) or a record that says what to call. A lookahead string is a number, the pair of its
  terminals' numbers, which are given in the order of the terminals' names, so sorting the numbers sorts the names as the Go did.
- Go's `strings.Fields` has no counterpart in the library, nor a test of a byte for white space (`Ascii.isWhitespace` takes a
  `Character`), so `fields` and `isSpace` stay in `tsv/`, which `grammar/` and `ir/` share, proposed as additions to the library.
- An arm of a match statement is one statement after `then`, and a pattern list is `a or` and the next on its own line, so the
  Go's switches that write several lines an arm are match expressions that give the text (`maxonSets`, `relocated`) or `if`
  chains; the Go's closures of a dispatch's arms are the union `Arm`, an arm's text a function of each case (`ir/writer.maxon`).

- `panic` takes a string literal, so a message held in a value is panicked as `panic("{error.text()}")`; `end` and
  `implements` are words of the language, so a variable or a field is not named so (`stop`, `conforms` in `builtin/`).
- Go's `strings.Cut` has no counterpart in the library over bytes (`findFirst` gives a grapheme's `StringIndex`), so `Cut`
  stays in `builtin/types.maxon`, proposed as an addition to the library (`strings.TrimSpace` is the library's `trim()`); the Go's
  regular expressions over the library's files became `declaredFunction` and `declaresType` (`builtin/check.maxon`), and
  the one over the interpreter's source `entryDeclared` (`builtin/outputs.maxon`).
- A function of the Go that took a closure (`withRows` of its tests, the columns' `of`) is a loop at each place or a function
  of the column's name (`columnOf`); `in`, `function`, `requires`, `gives` and `throws` are words of the language, so the
  fields and variables are `each`, `query`, `requirement`, `result` and `isThrowing`.

## Decisions

- **A table that was defined in Go source** becomes a TSV beside the module it describes (`maxon-bin/<module>/<table>.tsv`, as
  `maxon-bin/diag/codes.tsv` and `maxon-bin/backend/targets.tsv`), and is a Maxon table module inside `tools/gen/` only where its rows need
  expressions: code, or values computed from other rows, that a TSV would have to spell in a language of its own. A table's
  rows are edited by whoever changes that module, and a TSV is the form that scales to a 5,000-line table: a row a line, so
  that a diff and a merge are of rows; no compile of `tools/gen/` to change a row; a problem is `path:line: what` from the
  generator's check rather than a compile error in a module of constructor calls; and any program reads it. A subject whose rows have several shapes is one file,
  the first column naming each row's kind and the header describing every kind (`targets.tsv`: `os`, `facility`, `target`,
  `registers`, `list`, `system`, `convention`); a cell holds a word, a number or a list of words apart by spaces, `-` is an
  empty cell, and a `list` row names a list that several rows repeat (`@args`). The built-ins' and the IR's tables are rows of
  that kind (types, signatures, intrinsics, IR records), so they are TSVs the same way; what is code in them (what an operation
  computes, the lowering bodies) is Maxon, not a table. `maxon-bin/ir/ops.tsv`
  is the first of them: its rows are the effects, the enums and their cases, the flags of the two records, and each
  instruction or terminator followed by its operands (`effect`, `enum`, `case`, `flag`, `termflag`, `instr`, `term`, `operand`);
  what an operation or a case computes is a cell that names a form and its arguments (`call negateWord negateFits`, `wrap wrapAdd
  addFitsUnsigned addFitsSigned`, `holds less equal`), and what each form computes is code, `tools/gen/ir/eval.maxon`.
- **The x64 table** is `maxon-bin/backend/x64.tsv`, of the kinds `const`, `cond`, `form`, `operand`, `twins`, `wide`, `choice`,
  `sequence` and `step` (its header describes each). What is derived from rows stays code: the VEX twins of the legacy xmm
  forms and their 256-bit counterparts (`x64/forms.maxon`), placed where the `twins` row is. The table refuses a `legacyOnly` form that
  is no SHA form, a SHA form with a twin, and a `wide` row whose form has no twin or reads the read-only data.
- **The arm64 table** is `maxon-bin/backend/arm64.tsv`, of the kinds `const`, `pattern` (a constant written as 64 bits), `cond`, `form`
  and `operand` (its header describes each); an operand row gives its field's bit and width, its access and its attributes
  (`vector`, `stack`, `signed`, `invert`), so the Go's constructors of operands (`threeReg`, `load`, the widths' loops) are rows.
  The helpers every encoder is written with and the ladder stay code, text functions of `arm64/helpers.maxon`.
- **The address cell** of a form row of both tables says what the form does with an address into the stack
  (`maxon-bin/backend/addresscheck.maxon` reads it, through `machine_gen.maxon`). `insn.Address` reads it and refuses an empty
  one, and `insn.Form.checkAddress` one that the operands and the effects of the row contradict, so a new form cannot be one the
  check of the stack's addresses says nothing of.
- **The golden test** of both encoders is `maxon-bin/backend/golden.maxtest`, which holds the shipped encoders to the bytes of
  real assemblers and manuals (docs/COMPILER.md, "The x64 encoder"); what it asks of a table is generated beside the encoder
  (`*_golden_gen.maxtest`), so the test itself knows no form.
- **The named forms** of an instruction set, those the target-neutral passes write or recognize (`jumpForm`, `isExclusiveOr`),
  are `named` rows of its table (`named jump JmpRel32`), which the Go's `Named()` methods held as literals and, for x64's
  exclusive or of vectors, derived from the twins: the row names the derived form.

- **The cache generator's roots and derived fields**, which the Go held as two map literals, are `maxon-bin/driver/cache.tsv`, beside
  the build cache they describe: `root <module> <types>` and `derived <module.Type.field> <expression>`. The types themselves
  stay the Maxon declarations of `maxon-bin/`, which the generator reads.
- **The digests of what keys the build cache** are generated from the same declarations, so that a field added to a digested
  record is in every digest of it, or generation fails naming it: `digest <module> <types>` names their roots, `only
  <module.Type.field> <mask>` the one field a record's digest writes (`ast.ParamSpec`'s inferred flags), and `keys
  <module.Type.field> <type>` what a map's keys are, which no declaration says (a `table.IntMap` is keyed by `Count`). A
  position other than a function's or a type's, whose link names the digest writes, has no name that is the same at every
  place among a compile's modules, so the generator refuses it; and it cannot tell a handle from a plain word that an alias
  names, so it refuses every such alias but the two.
- **The basis of a module's checked state** is a record the row `basis <module> <types>` names, whose `basis<Type>` is the
  digest of what its store writes: every field, every position as the word it is. A digest is an input of a key across
  compiles, at any place among their modules, so it refuses positions; a basis is compared only at one module's own places, in
  a compile whose checked key fixed them, so positions are what it must hold. `ast.NameAnswers`, what a module's resolve
  answered, is compared the same way between two compiles of one process: the positions it holds are of the module's one text, and
  it names another module's declarations by their names wherever the two compiles hold two versions of the module.

- **The text generator's classes and categories**, which the Go held as two slice literals, are `runtime/unicode.tsv`, beside
  the text operations of the runtime that read the tables: `class <name> <property>` and `category <name>`, each in the order
  of its number. What a table is made of (the digits of an entry, the packing of a range above the BMP) stays code.

- **The rule generator's commutative cases**, the cases of the IR's operations whose two register operands can be swapped (a Go map
  literal), are `maxon-bin/ir/commutative.tsv`, beside the IR table they describe: `commutes <operation> <cases>`. The rule
  language's own words (its keywords, the names of the selector's context, which operand kinds a pattern can read) stay code.

- **The built-in types** are `maxon-bin/ast/builtins_types.tsv`, of the kinds `prim`, `rawPrim`, `library`, `threadBound`,
  `nativeDrop`, `absent`, `ranged`, `extraField`, `builtin`, `typealias`, `record` with its `field` rows, `view`, `union` and
  `enum` with their `case` rows and a union case's `payload` rows, `hostFailure`, `capability` and `marker` (its header describes each). A
  type or a parameter in a cell is written in Maxon's syntax (`Array with Byte`, `mutates out: X`), and `builtin/types.maxon`
  reads it.

- **The runtime's entries** are `maxon-bin/ir/runtime_entries.tsv`, beside the `Rt` they become, of the kinds `unit`, `entry` and
  `function` (its header describes each): the units of the backend's runtime, the symbols the runtime defines with their unit,
  role, effect on arrays and the array a call of it may grow (`builtin/grows.maxon`), and the function of `runtime/` that defines an entry, its signature a cell in Maxon's syntax
  (`alloc(bytes Count) Count`). `builtin/entries.maxon` reads and checks it (a unit, role and effect of the table's, at most
  one function an entry and none for a global, a signature of words and no place, a native drop's entry internal). Its `reason`
  rows are the reasons the interpreter halts a run for, which become `HaltReason` in `maxon-bin/casewords/haltreasons_gen.maxon`, and a
  `family` row that says a reason (the last column) makes every entry of the family throw that halt; the check refuses an
  unknown reason, a reason with a handler or a parameter, and a halting family with none.

- **The built-in functions** are three tables by subject, so that the rows an agent adds for one subject do not meet another's
  in a merge: `maxon-bin/ast/builtins_functions.tsv` (the methods of the built-in types and the free functions),
  `builtins_library.tsv` (the static functions of `__Builtins`, the raw calls of the library's wrappers, with the methods of
  the two types only those wrappers name) and `builtins_raw.tsv` (the `__Raw` intrinsics of the runtime). They are read in
  that order, which is the order of the rows in every output, so a row goes in the table of its subject and, within it,
  beside its kin. A row is `function owner name receiver params result throws intrinsic facts instead`: the parameters are
  cells of Maxon's syntax apart by `, ` (a type's arguments in parentheses among them), read by `parseParam`; the Go's
  boolean and rare columns are words of the facts cell (`checked`, `lends`, `requires=room`, `width=8`, `proven=ArrayGetProven`,
  `bound=T:Copyable`, with `:` for the space of `T Copyable`), so that the common row is ten short cells rather than
  twenty-seven; and a door of the raw surface is a `raw` row after its function, since its two texts are long. The families
  the Go generated by loops (`callHost0` to `callHost11`, `callImport0` to `callImport10`, `syscall0` to `syscall6`) are
  rows written out: a table has no loops, and a new count is a new row.

- **The single-line ifs of generated text** are `output/`'s `writeLineIfs`, over text in memory;
  `maxon-bin/syntax/lineif.maxon` holds the compiler's own rule over the tree, which `gen`'s output is held to by the step
  `single-line ifs`.
- **The listing's readers.** `stdlib/files.txt` is read by `tools/convert/listing.maxon`
  and by `library/`: two programs cannot share a module, and the listing is no part of the library, so the two Maxon readers
  stay apart until a module can be shared by the repository's programs, proposed as such.
