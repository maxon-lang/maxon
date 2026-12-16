import test from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, mkdirSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { checkCitedRepoPathsIn, checkRuntimeVariablesIn } from './sync-docs.mjs';

test('checkCitedRepoPathsIn checks tracked paths and skips globs, build outputs, MCP methods, and fences', () => {
  const root = mkdtempSync(join(tmpdir(), 'sync-docs-paths-'));
  try {
    mkdirSync(join(root, 'docs'), { recursive: true });
    mkdirSync(join(root, 'stdlib/core'), { recursive: true });
    mkdirSync(join(root, 'maxon-bin/diag'), { recursive: true });

    writeFileSync(join(root, 'README.md'), '# Root\n');
    writeFileSync(join(root, 'stdlib/core/Array.maxon'), '// array\n');
    writeFileSync(
      join(root, 'docs/SAMPLE.md'),
      [
        '# Sample',
        'Good file `stdlib/core/Array.maxon`, good dir `stdlib/core/`, good root `README.md`.',
        'Missing file `stdlib/Builtins.maxon` and missing dir `maxon-bin/Debug/`.',
        'Globs `stdlib/*.maxon` and placeholders `maxon-bin/<target>/regs.maxon` are skipped.',
        'Build output `maxon-bin/.maxon`, `maxon-bin/.maxon/maxon`, and `maxon-bin/.maxon/maxon.stamp` are skipped.',
        'MCP method names `tools/list` and `tools/call` are skipped.',
        '```bash',
        'cat `stdlib/DoesNotExistInFence.maxon`',
        '```',
      ].join('\n') + '\n',
    );
    writeFileSync(
      join(root, 'maxon-bin/diag/messages.tsv'),
      [
        '# comment citing `stdlib/IgnoredInComment.maxon`',
        'goodRow\tErrExample\tSee `stdlib/core/Array.maxon`',
        'badRow\tErrExample\tSee `stdlib/MissingFromMessages.maxon`',
      ].join('\n') + '\n',
    );

    const problems = checkCitedRepoPathsIn(root);
    assert.deepEqual(problems, [
      'docs/SAMPLE.md:3: cited repository path `stdlib/Builtins.maxon` does not exist',
      'docs/SAMPLE.md:3: cited repository path `maxon-bin/Debug` does not exist',
      'maxon-bin/diag/messages.tsv:3: cited repository path `stdlib/MissingFromMessages.maxon` does not exist',
    ]);
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});

const ABI_ROWS = [
  '# the table',
  'const\twordBytes\t8\tplain\truntime\t-\tthe size of a word.',
  'variable\tmaxProcsVariable\tMAXON_MAX_PROCS\truntime ir\tthe worker count.',
  'variable\tcountPreemptsVariable\tMAXON_COUNT_PREEMPTS\truntime\tthe preemption counts.',
  'variable\tcountSlowedVariable\tMAXON_COUNT_SLOWED_SENDS\truntime\tthe slowed sends.',
  'variable\tcompilerOnlyVariable\tMAXON_COMPILER_ONLY\tir\tread by the compiler alone.',
];

function runtimeVariablesRoot(documented) {
  const root = mkdtempSync(join(tmpdir(), 'sync-docs-variables-'));
  mkdirSync(join(root, 'docs'), { recursive: true });
  mkdirSync(join(root, 'maxon-bin/backend'), { recursive: true });
  writeFileSync(join(root, 'maxon-bin/backend/abi.tsv'), ABI_ROWS.join('\n') + '\n');
  writeFileSync(
    join(root, 'docs/CLI_REFERENCE.md'),
    [
      '# CLI',
      '| `MAXON_COMPILER_ONLY` | `build` | Not read by a compiled program |',
      '',
      '**Read by a compiled program at run time:**',
      '',
      '| Variable | Effect |',
      '|----------|--------|',
      ...documented.map((row) => `| ${row} | Effect |`),
      '',
      'Prose after the table naming `MAXON_NOT_A_ROW` stays free.',
    ].join('\n') + '\n',
  );
  return root;
}

test('checkRuntimeVariablesIn holds the run-time table to the variable rows that go to the runtime', () => {
  const root = runtimeVariablesRoot(['`MAXON_MAX_PROCS`', '`MAXON_COUNT_PREEMPTS`, `MAXON_COUNT_SLOWED_SENDS`']);
  try {
    assert.deepEqual(checkRuntimeVariablesIn(root), []);
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});

test('checkRuntimeVariablesIn names a variable row the table lacks and a table row no variable row has', () => {
  const root = runtimeVariablesRoot(['`MAXON_MAX_PROCS`', '`MAXON_COUNT_PREEMPTS`, `MAXON_GONE`', '`MAXON_COMPILER_ONLY`']);
  try {
    assert.deepEqual(checkRuntimeVariablesIn(root), [
      'docs/CLI_REFERENCE.md:9: `MAXON_GONE` is in the table of the variables a compiled program reads at run time, and no variable row of maxon-bin/backend/abi.tsv that goes to the runtime has that name',
      'docs/CLI_REFERENCE.md:10: `MAXON_COMPILER_ONLY` is in the table of the variables a compiled program reads at run time, and no variable row of maxon-bin/backend/abi.tsv that goes to the runtime has that name',
      'maxon-bin/backend/abi.tsv:5: the variable row `MAXON_COUNT_SLOWED_SENDS` goes to the runtime and is not in the table of the variables a compiled program reads at run time, docs/CLI_REFERENCE.md',
    ]);
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});

test('checkRuntimeVariablesIn refuses a document with no such table', () => {
  const root = runtimeVariablesRoot([]);
  writeFileSync(join(root, 'docs/CLI_REFERENCE.md'), '# CLI\n');
  try {
    assert.deepEqual(checkRuntimeVariablesIn(root), ['docs/CLI_REFERENCE.md: has no table headed "**Read by a compiled program at run time:**"']);
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});
