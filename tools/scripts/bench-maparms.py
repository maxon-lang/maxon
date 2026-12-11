#!/usr/bin/env python3
"""bench-maparms.py - one session of the Map arms (bench/maparms/README.md): the shared `Map` against hand-specialised copies
of it and Go's map, interleaved.

The arms, each its own process:
  G2  bench/maparms/<keys>.maxon as it is: the shared `Map`, whose `get` has two call sites, as in bench/hash.
  G1  G2 with `lastValue` reading through `contains`, so `get` has one call site.
  S2  G2 over a textual copy of the library's `Map` with `Key` and `Value` written out (`String, Count` or `Count, Count`).
  S1  S2 with `get` at one call site.
  P   S2 whose insert rows make their map at its final size (string keys only).
  K   S2 whose lookup row runs `get`'s probe in its own loop (string keys only).
  go  bench/maparms/go, which prints every row of both programs, each insert row also into a map made at its final size.

  R   S2 over the copy of Map.maxon at the git revision `--base` (default origin/main), so that R against S2 is what the
      tree's Map changes, in one session.

The growth arms, each S2 over a variant of the copy (VARIANT_PARTS), split the cost of a move between tables (maxon-lang/maxon#636).
  H   S2 whose insert rows hold every map they make until the clock is read, so no map's drop is timed: C's control.
  C   H whose map keeps each table it drains, so that the drop of a drained table (the walk of every slot and the free) is
      not timed either. The cost of a fresh table, which then never reuses a drained one's memory, stays in it.
  W   S2 that walks each drained table once more before its drop, clearing every slot: W - S2 bounds the drop's walk
      from above, as it also writes each slot and checks its index.

The specialised copy cannot be an ordinary program: `Map` stores its groups in `__GroupMemory`, which only a source file of
the library may name (E3185). So the harness stages a copy of the compiler with a copy of `stdlib/` and `runtime/` beside it,
writes each specialised copy into that `stdlib/` as a module of its own, derived from the staged `Map.maxon` by text
substitution (the derivation fails if any generic name is left), and builds the S and P arms with that compiler. The G arms
and the copies thus always measure the same `Map`. Every Maxon arm is built as bench/hash's are (`--count-allocations`, and
`--hash-env`, without which a program ignores the variable) and runs with `MAXON_HASH_TIER` forced to `--tier`.

Every row is 1,000,000 operations: a table of 62,500 or 1,000 entries is passed over 16 or 1,000 times. Each process takes
the best of `--repeats` repeats of each row, and the session the best of `--rounds` interleaved processes of each arm. The
arms must print the same digest for a row. It prints ns per operation by row and arm and writes them to `--json`.

Usage:
  python3 tools/scripts/bench-maparms.py [--rounds 5] [--repeats 5] [--tier aes] [--arms G2,S2,...] [--base <rev>] [--out-dir <dir>]
                                         [--json <file>]

Exit codes: 0 ok; 1 a verification failure; 2 a build failure; 3 usage.
"""
import argparse
import json
import os
import re
import shutil
import sys

import bench_common

BENCH_DIR = os.path.join(bench_common.REPO, "bench", "maparms")
GO_DIR = os.path.join(BENCH_DIR, "go")
DEFAULT_OUT_DIR = os.path.join(BENCH_DIR, "out")
MAP_SOURCE = ("stdlib", "collections", "map", "Map.maxon")
STAGE_MODULE = ("stdlib", "maparms")
TIER_VARIABLE = "MAXON_HASH_TIER"
TIERS = ("aes", "software")
GO_ARM = "go"
ROWS_PER_PROCESS = 1000000
DEFAULT_BASE = "origin/main"

ARM_BEGIN = "// The arm begins."
ARM_END = "// The arm ends."
SECOND_GET = '\treturn try map.get(last) otherwise panic("maparms: the last key was inserted")\n'
ONE_GET = ('\tif not map.contains(last) then panic("maparms: the last key was inserted")\n'
           '\treturn try keys.count() - 1 otherwise panic("maparms: the keys are never empty")\n')


class Program:
    """One program of bench/maparms: its file, the alias of the shared map in it, which is also the name of the specialised
    copy that replaces it, and the key and value types."""

    def __init__(self, stem, alias, key, value):
        self.stem = stem
        self.alias = alias
        self.key = key
        self.value = value
        self.source = os.path.join(BENCH_DIR, stem + ".maxon")


PROGRAMS = (Program("strings", "StringCounts", "String", "Count"), Program("counts", "CountCounts", "Count", "Count"))

# What the P and K arms add to their copy: `sized`, the tables a map of `entries` grows to, made empty up front; and `sumOf`, the
# lookup row's loop with `get`'s probe written into it.
EXTENSIONS = """\tpublic static function sized(entries Count) returns Self
\t\tvar map = Self{}
\t\tif entries <= groupSlots then return map
\t\tmap.seed = __Builtins.hashSeed() as MapHash
\t\tlet perTable = __TABLE__.maxGrowth(maxTableCapacity) as Count
\t\tif entries <= perTable 'one'
\t\t\tvar capacity = (groupSlots * 2) as Count
\t\t\twhile (__TABLE__.maxGrowth(try capacity as TableCount otherwise panic("sized: a capacity past a table's")) as Count) < entries 'double'
\t\t\t\tcapacity = try capacity * 2 otherwise panic("sized: a capacity past memory")
\t\t\tend 'double'
\t\t\tmap.tables.push(__TABLE__.create(try capacity as TableCount otherwise panic("sized: a capacity past a table's"), localDepth: 0, firstEntry: 0))
\t\t\tmap.tableDirectory.push(0)
\t\t\treturn map
\t\tend 'one'
\t\tvar count = 1 as Count
\t\tvar depth = 0 as Count
\t\twhile (try count * perTable otherwise panic("sized: entries past memory")) < entries 'deeper'
\t\t\tcount = try count * 2 otherwise panic("sized: tables past memory")
\t\t\tdepth = try depth + 1 otherwise panic("sized: a depth past memory")
\t\tend 'deeper'
\t\tlet localDepth = try depth as Depth otherwise panic("sized: a directory past the hash's bits")
\t\tfor i in 0 upto count 'tables'
\t\t\tmap.tables.push(__TABLE__.create(maxTableCapacity, localDepth: localDepth, firstEntry: i))
\t\t\tmap.tableDirectory.push(i)
\t\tend 'tables'
\t\tmap.globalDepth = localDepth
\t\treturn map
\tend 'sized'

\tpublic function sumOf(keys Array with __KEY__, passes Count) returns Count
\t\tvar sum = 0 as Count
\t\tfor _ in 0 upto passes 'eachPass'
\t\t\tfor key in keys 'eachKey'
\t\t\t\tlet hash = hashOf(key)
\t\t\t\tlet t = tableOf(hash)
\t\t\t\tlet wanted = controlOf(hash)
\t\t\t\tlet mask = (try tables.get(t) otherwise panic("tables: index out of range")).mask
\t\t\t\tvar group = firstGroup(hash, mask: mask)
\t\t\t\tvar step = 0 as GroupIndex
\t\t\t\tvar found = false
\t\t\t\twhile not found 'probe'
\t\t\t\t\tlet word = (try tables.get(t) otherwise panic("tables: index out of range")).control(group)
\t\t\t\t\tvar hits = matchControl(word, control: wanted)
\t\t\t\t\twhile hits != 0 'candidates'
\t\t\t\t\t\tlet slot = slotAt(group, index: firstMatch(hits))
\t\t\t\t\t\tif (try tables.get(t) otherwise panic("tables: index out of range")).groups.first(slot) == key 'hit'
\t\t\t\t\t\t\tsum = try sum + (try tables.get(t) otherwise panic("tables: index out of range")).groups.second(slot) otherwise panic("out of range")
\t\t\t\t\t\t\tfound = true
\t\t\t\t\t\t\tbreak 'candidates'
\t\t\t\t\t\tend 'hit'
\t\t\t\t\t\thits = withoutFirst(hits)
\t\t\t\t\tend 'candidates'
\t\t\t\t\tif not found 'next'
\t\t\t\t\t\tif matchEmpty(word) != 0 or step >= mask then panic("sumOf: a key was not found")
\t\t\t\t\t\tstep = step + 1
\t\t\t\t\t\tgroup = nextGroup(group, step: step, mask: mask)
\t\t\t\t\tend 'next'
\t\t\t\tend 'probe'
\t\t\tend 'eachKey'
\t\tend 'eachPass'
\t\treturn sum
\tend 'sumOf'

"""
LOOKUP_LOOP = ("\tfor _ in 0 upto passesOf(keys, iterations: iterations) 'eachPass'\n\t\tfor key in keys 'eachKey'\n"
               "\t\t\tsum = try sum + (try map.get(key) otherwise panic(\"maparms: every key was inserted\")) otherwise panic(\"out of range\")\n"
               "\t\tend 'eachKey'\n\tend 'eachPass'\n")
INLINE_LOOKUP = "\tsum = map.sumOf(keys, passes: passesOf(keys, iterations: iterations))\n"

# The growth arms' variants of Map.maxon. Each part is a set of substitutions that fails unless it matches exactly as often as
# the variant expects: once for each table a grow or a split drops (DROPPED_TABLES).
DROPPED_TABLES = 2
DROPPED_TABLE = re.compile(r'_ = exchange\((try tables\.get\(\w\) otherwise panic\("tables: index out of range"\)), value: ([\w.()]+)\)$', re.M)
TABLES_FIELD = "\n\tvar tables = Tables.create(0)\n"
DROPPED_LINE = re.compile(r'^(\t+)_ = exchange\((try tables\.get\(\w\) otherwise panic\("tables: index out of range"\)), value: ([\w.()]+)\)\n', re.M)
# W's walk of a drained table before its drop: a clear of each slot, which tests each managed half as the drop's walk does.
WALK_CLEARED = """\tfunction walkCleared(mutates self) where Key implements Droppable, Value implements Droppable
\t\tfor s in 0 upto capacity() 'slots'
\t\t\tgroups.clear(s)
\t\tend 'slots'
\tend 'walkCleared'
"""


def substituted(text, pattern, replacement, expected, what):
    text, found = pattern.subn(replacement, text)
    if found != expected:
        raise bench_common.BuildFailure(f"{what}: expected {expected} of '{pattern.pattern}' in Map.maxon, found {found}")
    return text


def varied_map(text, parts):
    """Map.maxon with the growth arms' parts applied (VARIANT_PARTS)."""
    if "walkTwice" in parts:
        text = substituted(text, DROPPED_LINE, r"\1(\2).walkCleared()\n\1_ = exchange(\2, value: \3)\n", DROPPED_TABLES, "walkTwice")
        text = replaced_once(text, "\tend 'place'\n", "\tend 'place'\n\n" + WALK_CLEARED, "walkTwice")
    if "retired" in parts:
        text = substituted(text, DROPPED_TABLE, r"retired.push(exchange(\1, value: \2))", DROPPED_TABLES, "retired")
        text = replaced_once(text, TABLES_FIELD, TABLES_FIELD + "\tvar retired = Tables.create(0)\n", "retired")
    return text


# What the H and C arms change in a program: its insert rows keep every map they make, released with the outcome.
def held_source(text, program):
    text = replaced_once(text, ARM_END + "\n", f"{ARM_END}\n\npublic typealias Kept = Array with {program.alias}\n", program.stem)
    text = replaced_once(text, f"\tkeyed(value Count, table {program.alias})\n",
                         f"\tkeyed(value Count, table {program.alias})\n\tkept(value Count, table {program.alias}, tables Kept)\n", program.stem)
    text = replaced_once(text, "\t\t\tkeyed(value, _) gives value\n", "\t\t\tkeyed(value, _) gives value\n\t\t\tkept(value, _, _) gives value\n",
                         program.stem)
    text = replaced_once(text, f"\tvar held = new{program.alias}(0)\n", f"\tvar held = new{program.alias}(0)\n\tvar kept = Kept.create(0)\n",
                         program.stem)
    text, found = re.subn(r"\t\theld = (inserted\w+)\(keys\)\n", r"\t\tkept.push(exchange(held, value: \1(keys)))\n", text)
    if found != 1:
        raise bench_common.BuildFailure(f"{program.stem}: expected one 'held = inserted...(keys)', found {found}")
    return replaced_once(text, "\treturn Outcome.keyed(value, table: held)\n", "\treturn Outcome.kept(value, table: held, tables: kept)\n",
                         program.stem)


def specialised_map(text, program, extended):
    """The library's Map.maxon with Key and Value written out and its types renamed after the copy; fails on a leftover."""
    table, iterator = program.alias + "Table", program.alias + "Iterator"
    # The copy is a module of its own, so the Map module's public names are reached through it, and a typealias may not name
    # a plain type (E2015), so the table's own aliases are written out.
    text = re.sub(r"\n(//[^\n]*\n)*public enum MapError .*?\nend 'MapError'\n", "\n", text, flags=re.S)
    text = re.sub(r"\n(//[^\n]*\n)*public typealias EntryCount [^\n]*\n", "\n", text)
    text = re.sub(r"\b(MapError|EntryCount)\b", r"map.\1", text)
    text = re.sub(r"\n[ \t]*(export )?typealias (Table|IterTable|Moving) = [^\n]*", "", text)
    text = re.sub(r"\b(Table|IterTable|MapTable)\b", table, text)
    text = re.sub(r"\bMoving\b", "MovingTable", text)
    text = re.sub(r" uses Key, Value\b", "", text)
    text = re.sub(r" where Key implements [^\n]*", "", text)
    text = re.sub(r"\bMapIterator\b", iterator, text)
    text = re.sub(r"\bMap\b", program.alias, text)
    text = re.sub(r"\bKey\b", program.key, text)
    text = re.sub(r"\bValue\b", program.value, text)
    text = re.sub(rf"\b({table}|MovingTable) with {program.key}, {program.value}", r"\1", text)
    text = re.sub(r"\n{3,}", "\n\n", text)
    code = "\n".join(line for line in text.splitlines() if not line.lstrip().startswith("//"))
    leftover = re.search(r"\b(Key|Value|uses Key|where Key|MapTable|MapIterator)\b", code)
    if leftover:
        raise bench_common.BuildFailure(f"the copy {program.alias} keeps '{leftover.group(0)}' of the generic Map")
    if extended:
        anchor = "\t/// Create an empty map\n"
        if text.count(anchor) != 1:
            raise bench_common.BuildFailure(f"Map.maxon no longer has one '{anchor.strip()}' to put the P and K arms' members before")
        text = text.replace(anchor, EXTENSIONS.replace("__TABLE__", table).replace("__KEY__", program.key) + anchor)
    return text


def stage(out_dir, name, extended, parts, base):
    """A compiler beside copies of stdlib/ and runtime/, with each program's specialised copy as a module of that stdlib/:
    a copy of Map.maxon, the tree's or the base revision's, with the variant's parts applied."""
    root = os.path.join(out_dir, "stage-" + name)
    shutil.rmtree(root, ignore_errors=True)
    for library in ("stdlib", "runtime"):
        shutil.copytree(os.path.join(bench_common.REPO, library), os.path.join(root, library))
    compiler = os.path.join(root, *bench_common.COMPILER_SEGMENTS)
    os.makedirs(os.path.dirname(compiler))
    shutil.copy2(bench_common.SLOT_COMPILER, compiler)
    if BASE_PART in parts:
        shown = bench_common.run(["git", "-C", bench_common.REPO, "show", f"{base}:{'/'.join(MAP_SOURCE)}"])
        if shown.returncode != 0:
            raise bench_common.BuildFailure(f"--base {base}: git show of Map.maxon failed:\n{shown.stderr}")
        map_text = varied_map(shown.stdout, parts)
    else:
        with open(os.path.join(root, *MAP_SOURCE), encoding="utf-8") as f:
            map_text = varied_map(f.read(), parts)
    for program in PROGRAMS:
        module = os.path.join(root, *STAGE_MODULE, program.alias.lower())
        os.makedirs(module)
        with open(os.path.join(module, program.alias + ".maxon"), "w", encoding="utf-8", newline="\n") as f:
            f.write(specialised_map(map_text, program, extended))
    return compiler


def replaced_once(text, old, new, what):
    if text.count(old) != 1:
        raise bench_common.BuildFailure(f"{what}: expected one '{old.strip()}', found {text.count(old)}")
    return text.replace(old, new)


def arm_source(program, kind):
    with open(program.source, encoding="utf-8") as f:
        text = f.read()
    if kind in SPECIALISED:
        begin, end = text.index(ARM_BEGIN), text.index(ARM_END)
        arm = text[begin:end]
        arm = replaced_once(arm, f"public typealias {program.alias} = Map with {program.key}, {program.value}\n", "", program.stem)
        if kind == "P":
            arm = replaced_once(arm, f"\treturn {program.alias}.create()\n", f"\treturn {program.alias}.sized(expected)\n", program.stem)
        text = text[:begin] + arm + text[end:]
    if kind == "K":
        text = replaced_once(text, LOOKUP_LOOP, INLINE_LOOKUP, program.stem)
    if kind in ONE_GET_KINDS:
        text = replaced_once(text, SECOND_GET, ONE_GET, program.stem)
    if kind in HELD_KINDS:
        text = held_source(text, program)
    return text


# Each specialised kind: the parts of its variant of Map.maxon (varied_map) and whether its copy has the P and K arms' members.
# The part that takes Map.maxon from the base revision rather than the tree.
BASE_PART = "base"
SPECIALISED = {"S2": ((), False), "S1": ((), False), "P": ((), True), "K": ((), True), "R": ((BASE_PART,), False),
               "H": ((), False), "C": (("retired",), False), "W": (("walkTwice",), False)}
HELD_KINDS = ("H", "C")
ONE_GET_KINDS = ("G1", "S1")
GROWTH_KINDS = ("R", "H", "C", "W")
# Each arm: the program and the kind of arm (the module's docstring).
ARMS = (((0, "G2"), (0, "G1"), (0, "S2"), (0, "S1"), (0, "P"), (0, "K"), (1, "G2"), (1, "G1"), (1, "S2"), (1, "S1"))
        + tuple((index, kind) for index in (0, 1) for kind in GROWTH_KINDS))


def build_arms(out_dir, kinds, base):
    compilers = {}
    sources_dir = os.path.join(out_dir, "sources")
    os.makedirs(sources_dir, exist_ok=True)
    arms = []
    for index, kind in ARMS:
        if kind not in kinds:
            continue
        program = PROGRAMS[index]
        name = f"{program.stem}-{kind}"
        source = os.path.join(sources_dir, name + ".maxon")
        with open(source, "w", encoding="utf-8", newline="\n") as f:
            f.write(arm_source(program, kind))
        compiler = bench_common.SLOT_COMPILER
        if kind in SPECIALISED:
            parts, extended = SPECIALISED[kind]
            if (parts, extended) not in compilers:
                stage_name = "-".join(("extended" if extended else "copies",) + parts)
                compilers[(parts, extended)] = stage(out_dir, stage_name, extended=extended, parts=parts, base=base)
            compiler = compilers[(parts, extended)]
        exe = bench_common.compile_in_arm(compiler, name, os.path.join(out_dir, "arms"), source, name,
                                          build_args=[bench_common.HASH_ENV_FLAG], companions=[bench_common.COMMON_MAXON_SOURCE])
        arms.append((name, exe))
    return arms


def session(arms, go_exe, args):
    runnables = [bench_common.runnable(name, bench_common.KIND_MAXON, os.path.dirname(exe), [exe, str(args.repeats)],
                                       environment={TIER_VARIABLE: args.tier}) for name, exe in arms]
    runnables.append(bench_common.runnable(GO_ARM, bench_common.KIND_GO, os.path.dirname(go_exe), [go_exe, str(args.repeats)]))
    measured = bench_common.interleave(runnables, lambda r: r["name"], 0, args.rounds, bench_common.run_once)
    best, digests, rows = {}, {}, []
    for name, rounds in measured.items():
        for results, clocks in rounds:
            resolution = clocks[0] if clocks else 0
            for row, cell in results.items():
                if cell["iterations"] != ROWS_PER_PROCESS:
                    raise bench_common.VerificationFailure(f"{name} ran {row} for {cell['iterations']} operations")
                if cell["nanos"] < bench_common.RESOLVABLE_TICKS * resolution:
                    raise bench_common.VerificationFailure(f"{name} timed {row} under its clock's resolution")
                if row not in rows:
                    rows.append(row)
                best[(row, name)] = min(best.get((row, name), cell["nanos"]), cell["nanos"])
                digests.setdefault(row.replace("-presized", "").replace("-copies", ""), {}).setdefault(cell["digest"], set()).add(name)
    for row, seen in digests.items():
        if len(seen) != 1:
            raise bench_common.VerificationFailure(f"the arms disagree on {row}: {seen}")
    return {name: {row: best[(row, name)] / ROWS_PER_PROCESS for row in rows if (row, name) in best} for name in measured}


def print_session(table):
    names = list(table)
    rows = []
    for name in names:
        rows += [row for row in table[name] if row not in rows]
    print("  " + "row".ljust(30) + "".join(name.rjust(12) for name in names))
    for row in rows:
        print("  " + row.ljust(30) + "".join((f"{table[name][row]:.2f}" if row in table[name] else "-").rjust(12) for name in names))


def run_harness(args):
    if args.tier not in TIERS:
        raise bench_common.UsageFailure(f"--tier is one of {', '.join(TIERS)}, not {args.tier!r}")
    known = list(dict.fromkeys(kind for _, kind in ARMS))
    kinds = args.arms.split(",") if args.arms else known
    unknown = [kind for kind in kinds if kind not in known]
    if unknown:
        raise bench_common.UsageFailure(f"--arms names {', '.join(unknown)}; the arms are {', '.join(known)}")
    out_dir = os.path.abspath(args.out_dir)
    os.makedirs(out_dir, exist_ok=True)
    go = bench_common.locate_go()
    go_executables, go_version = bench_common.build_go_variants(go, GO_DIR, os.path.join(out_dir, "go"), None, bench_common.EXE,
                                                                {"default": []}, dependency_dirs=[bench_common.COMMON_GO_DIR])
    arms = build_arms(out_dir, kinds, args.base)
    print(f"bench-maparms: {bench_common.cpu_model()}, {go_version}, tier {args.tier}, {args.rounds} rounds of {args.repeats} repeats")
    table = session(arms, go_executables["default"], args)
    print_session(table)
    if args.json:
        with open(args.json, "w", encoding="utf-8") as f:
            json.dump({"cpu": bench_common.cpu_model(), "go": go_version, "tier": args.tier, "rounds": args.rounds,
                       "repeats": args.repeats, "nanos_per_op": table}, f, indent=1)
    return bench_common.EXIT_OK


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--rounds", type=int, default=5, help="interleaved processes of each arm (default 5)")
    ap.add_argument("--repeats", type=int, default=5, help="repeats of each row in one process (default 5)")
    ap.add_argument("--tier", default="aes", help=f"MAXON_HASH_TIER for every Maxon arm, one of {', '.join(TIERS)} (default aes)")
    ap.add_argument("--arms", help="the kinds of arm to build and run, comma-separated (default every one; Go always runs)")
    ap.add_argument("--base", default=DEFAULT_BASE, help=f"the git revision whose Map.maxon the R arm copies (default {DEFAULT_BASE})")
    ap.add_argument("--out-dir", default=DEFAULT_OUT_DIR, help="where the stages, arms and Go program are built")
    ap.add_argument("--json", help="write the session's ns per operation, by arm and row, to this file")
    args = ap.parse_args()
    return bench_common.guarded_main(lambda: run_harness(args))


if __name__ == "__main__":
    sys.exit(main())
