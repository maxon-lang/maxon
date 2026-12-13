import test from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, mkdirSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { checkCitedRepoPathsIn } from './sync-docs.mjs';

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
