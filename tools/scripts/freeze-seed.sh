#!/usr/bin/env bash
#
# Freeze this tree's compiler as a bootstrap seed: build it for the four native targets, package each
# like a release archive, and write SHA256SUMS and the release notes. It publishes nothing and does not
# move the pin: `tools/seed.ps1` and `tools/seed.sh` run it after `gate chain`, then `tools/scripts/publish-seed.sh` publishes and pins what it wrote.
#
# ⭐ A SEED IS A COMPILER THAT ACCEPTS THE TREE IT BUILDS. `tools/scripts/fetch-seed.sh` downloads the tag
# `tools/scripts/seed-tag` names, and `tools/scripts/build-from-seed.sh` builds the tree with it.
#
# ⛔ THE SEED CARRIES ITS LIBRARY. Each archive holds one directory with `maxon` (`maxon.exe` for
# x64-windows) and, beside it, the `runtime/` and `stdlib/` of the commit it was built from
# (`stage_library`), laid out as a release archive is. `fetch-seed.sh` puts the binary alone into the seed's
# slot and stages the archive's library apart, with a second copy of the binary that every build by the seed runs:
# C1, `tools/gate/`, `tools/gen/`, `tools/sitesync/` and `tools/ci/` are built against the library the seed was frozen with, and only C1 and the
# compilers after it compile the tree's own `runtime/` and `stdlib/`.
#
# ⛔ THE COMPILER THAT RUNS THIS MUST BE BUILT FROM THE COMMIT IT FREEZES: the gate's compiler at
# `maxon-bin/.maxon/` after `./tools/gate.sh build` or `.\tools\gate.ps1 build`. The seed is whatever
# that compiler writes for each target, so a slot older than a source it compiles freezes a compiler
# the tree no longer describes. This script refuses a slot older than any source under `maxon-bin/`,
# `stdlib/` or `runtime/` (prose is not source), and refuses an uncommitted change under those
# directories, because the tag is cut at `HEAD` and a seed built from more than `HEAD` is not
# reproducible from it.
#
# ⚠ THE BINARIES ARE BUILT UNDER THEIR FINAL NAME. `MachOWriter` bakes the output file name into the
# macOS code-signature identifier, so a post-build rename leaves a signature naming a file that no longer
# exists. Each target is built with the arguments of the gate's own builds of the compiler (`gate selfargs`: the
# version defines of HEAD and `--hash-env`) and `--target=<t>`, so the version it reports is the git-derived one.
#
# Usage:
#   tools/scripts/freeze-seed.sh                       # tag seed-<today>-<first 12 of HEAD>
#   tools/scripts/freeze-seed.sh --date=2026-10-14     # tag seed-2026-10-14-<first 12 of HEAD>
#
# Writes under `temp/seed/`: `dist/` (the four archives, SHA256SUMS, NOTES.md), `stage/` (scratch),
# and `build-<target>.log`.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$repo_root"
. tools/scripts/lib/host-binaries.sh
. tools/scripts/lib/selfargs.sh
. tools/scripts/lib/archive.sh
. tools/scripts/lib/checksums.sh
. tools/scripts/lib/seed.sh

CompilerSourceDirectories="maxon-bin stdlib runtime"
StageDirectory="$SeedWorkDirectory/stage"

date_stamp="$(date +"$SeedDateFormat")"

for argument in "$@"; do
	case "$argument" in
		--date=$SeedDatePattern) date_stamp="${argument#--date=}" ;;
		*) echo "freeze-seed.sh: unknown argument: $argument" >&2; exit 2 ;;
	esac
done

maxon="${MAXON_COMPILER:-maxon-bin/.maxon/maxon$MAXON_EXE_EXT}"
commit="$(git rev-parse HEAD)"
tag="$(seed_tag "$date_stamp" "$commit")"

[ -x "$maxon" ] || { echo "freeze-seed.sh: no compiler at $maxon — run: ./tools/gate.sh build" >&2; exit 1; }

dirty="$(git status --porcelain -- $CompilerSourceDirectories ':!*.md')"
[ -z "$dirty" ] || { echo "freeze-seed.sh: uncommitted changes under $CompilerSourceDirectories — the seed is cut at HEAD:" >&2; echo "$dirty" >&2; exit 1; }

newer="$(find $CompilerSourceDirectories -path '*/.maxon' -prune -o -type f ! -name '*.md' -newer "$maxon" -print | head -n1)"
[ -z "$newer" ] || { echo "freeze-seed.sh: $newer is newer than $maxon — rebuild it first: ./tools/gate.sh build" >&2; exit 1; }

rm -rf "$SeedDistDirectory" "$StageDirectory"
mkdir -p "$SeedDistDirectory" "$StageDirectory"
printf '%s\n' "$tag" > "$SeedWorkDirectory/tag"

freeze_one() {
	local target="$1"
	local stage_name exe_ext archive_name stage binary archive log

	stage_name="$(maxon_archive_stem "$tag" "$target")"
	exe_ext="$(maxon_target_exe_ext "$target")"
	archive_name="$(maxon_archive_file "$tag" "$target")"
	stage="$StageDirectory/$stage_name"
	binary="$stage/maxon$exe_ext"
	archive="$SeedDistDirectory/$archive_name"
	log="$SeedWorkDirectory/build-$target.log"

	mkdir -p "$stage"
	echo "freeze-seed.sh: building $target (log: $log)"
	maxon_selfargs freeze-seed.sh sh ./tools/gate.sh selfargs "$maxon" "$binary" --target="$target" || return 1
	"$maxon" "${maxon_selfargs_out[@]}" > "$log" 2>&1 \
		|| { echo "freeze-seed.sh: the $target build failed — see $log" >&2; return 1; }
	[ -f "$binary" ] || { echo "freeze-seed.sh: the $target build wrote no $binary — see $log" >&2; return 1; }

	find "$stage" -maxdepth 1 -type f -name '*.mxdbg' -delete
	chmod +x "$binary"
	stage_library "$stage" || { echo "freeze-seed.sh: staging the runtime and library of $commit for $target failed" >&2; return 1; }

	make_archive "$archive" "$stage"

	[ -s "$archive" ] || { echo "freeze-seed.sh: packaging $target wrote no $archive" >&2; return 1; }
	echo "freeze-seed.sh: wrote $archive"
}

archives=()

for target in $MaxonTargets; do
	freeze_one "$target"
	archive_name="$(maxon_archive_file "$tag" "$target")"
	archives+=("$archive_name")
done

write_checksums "$SeedDistDirectory" "${archives[@]}"

host_target="$(maxon_host_target)"
host_stage_name="$(maxon_archive_stem "$tag" "$host_target")"
host_exe_ext="$(maxon_target_exe_ext "$host_target")"
host_binary="$StageDirectory/$host_stage_name/maxon$host_exe_ext"
seed_version="$("$host_binary" version)"

{
	printf 'Frozen bootstrap seed, not a release. Built from commit %s by `tools/scripts/freeze-seed.sh`.\n\n' "$commit"
	printf 'Each archive holds the compiler for one target, with the `runtime/` and `stdlib/` of that commit beside it.\n'
	printf '`tools/scripts/seed-tag` pins this tag and\n'
	printf '`tools/scripts/fetch-seed.sh` downloads it; CI and `tools/scripts/build-from-seed.sh` build the tree with it.\n'
	printf 'It is a pre-release so that `releases/latest`, which the installers and `maxon upgrade` follow, never\n'
	printf 'resolves to it. Never move this tag or replace an asset: the pin means exactly these bytes.\n\n'
	printf 'Compiler: %s\n\n' "$seed_version"
	printf '`%s` lists the archives.\n' "$ChecksumsAsset"
} > "$SeedNotesFile"

echo
echo "freeze-seed.sh: $tag is ready and NOT published. Compiler: $seed_version"
sed 's/^/  /' "$SeedChecksumsFile"
