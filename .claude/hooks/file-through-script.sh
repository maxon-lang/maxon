#!/usr/bin/env bash

input=$(cat)

raw_create='"tool_name"[[:space:]]*:[[:space:]]*"(Bash|PowerShell)".*gh[[:space:]]+issue[[:space:]]+create[^;&|]*maxon-lang/maxon([^-]|$)'
raw_comment='"tool_name"[[:space:]]*:[[:space:]]*"(Bash|PowerShell)".*gh[[:space:]]+issue[[:space:]]+comment[^;&|]*maxon-lang/maxon([^-]|$)'

if printf '%s' "$input" | grep -Eq -e "$raw_create"; then
	echo "File public Maxon issues with .claude/roadmap/file.mjs (it puts each on the right board, refuses an accepted bug or design without --priority, and refuses text that names the private fleet; follow the file-issue skill)." >&2
	exit 2
fi

if printf '%s' "$input" | grep -Eq -e "$raw_comment"; then
	echo "Comment on public Maxon issues with .claude/roadmap/comment.mjs <n> --body-file <path> (it refuses text that names the private fleet)." >&2
	exit 2
fi
