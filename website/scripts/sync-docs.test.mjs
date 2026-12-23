import test from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { mkdtempSync, mkdirSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import {
  assemblePages,
  checkCitedRepoPathsIn,
  checkCodeSpansIn,
  checkHaltReasonsIn,
  checkRuntimeVariablesIn,
  embedGeneratedBlock,
  generatedPage,
  handWrittenPageProblems,
  loadRenderers,
  modelSource,
} from './sync-docs.mjs';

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

test('embedGeneratedBlock rewrites what lies between its markers, indented as the begin marker is, and nothing else', () => {
  const text = ['before', '    # >>> generated from lib.ps1 by website/scripts/sync-docs.mjs: stale', '    $Old = 1', '    # <<< generated', 'after'].join('\n');
  const problems = [];
  const next = embedGeneratedBlock(text, 'install.ps1', 'lib.ps1', ['$Attempts = 6', '', 'function Get-Url {', '    return 1', '}'], (problem) => problems.push(problem));
  assert.deepEqual(problems, []);
  assert.equal(
    next,
    [
      'before',
      '    # >>> generated from lib.ps1 by website/scripts/sync-docs.mjs: edit that file, never this block',
      '    $Attempts = 6',
      '',
      '    function Get-Url {',
      '        return 1',
      '    }',
      '    # <<< generated',
      'after',
    ].join('\n'),
  );
  assert.equal(embedGeneratedBlock(next, 'install.ps1', 'lib.ps1', ['$Attempts = 6', '', 'function Get-Url {', '    return 1', '}'], () => assert.fail('a block is its own fixed point')), next);
});

test('embedGeneratedBlock refuses a file without exactly one pair of markers in order', () => {
  const problems = [];
  const report = (problem) => problems.push(problem);
  assert.equal(embedGeneratedBlock('no markers\n', 'install.sh', 'lib.sh', ['A=1'], report), null);
  assert.equal(embedGeneratedBlock('# <<< generated\n# >>> generated from lib.sh x\n', 'install.sh', 'lib.sh', ['A=1'], report), null);
  assert.equal(embedGeneratedBlock('# >>> generated from lib.sh x\n# <<< generated\n# >>> generated from lib.sh x\n# <<< generated\n', 'install.sh', 'lib.sh', ['A=1'], report), null);
  assert.equal(problems.length, 3);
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

const REASON_ROWS = [
  '# the table',
  'unit\tRuntime\tthe runtime unit',
  'reason\tstreams\tdrives a child that is still running',
  'reason\tdebugger\tdrives another process',
  'reason\tcapacity\tis the native buffer policy',
];

function haltReasonsRoot(documented) {
  const root = mkdtempSync(join(tmpdir(), 'sync-docs-reasons-'));
  mkdirSync(join(root, 'docs'), { recursive: true });
  mkdirSync(join(root, 'maxon-bin/ir'), { recursive: true });
  writeFileSync(join(root, 'maxon-bin/ir/runtime_entries.tsv'), REASON_ROWS.join('\n') + '\n');
  writeFileSync(
    join(root, 'docs/COMPILER.md'),
    [
      '# Compiler',
      '| `// native-only` | `streams` is a word of the directive table |',
      '',
      '**Reasons the interpreter halts:**',
      '',
      '| Reason | What halts with it |',
      '|--------|--------------------|',
      ...documented.map((row) => `| ${row} | Prose |`),
      '',
      'Prose after the table naming `notAReason` stays free.',
    ].join('\n') + '\n',
  );
  return root;
}

test('checkHaltReasonsIn holds the halt reasons table to the reason rows', () => {
  const root = haltReasonsRoot(['`streams`', '`debugger`', '`capacity`']);
  try {
    assert.deepEqual(checkHaltReasonsIn(root), []);
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});

test('checkHaltReasonsIn names a reason row the table lacks and a table row no reason row has', () => {
  const root = haltReasonsRoot(['`streams`', '`gone`', '`capacity`']);
  try {
    assert.deepEqual(checkHaltReasonsIn(root), [
      'docs/COMPILER.md:9: `gone` is in the table of the interpreter\'s halt reasons, and no reason row of maxon-bin/ir/runtime_entries.tsv has that name: remove the row from docs/COMPILER.md or add the reason row to maxon-bin/ir/runtime_entries.tsv',
      'maxon-bin/ir/runtime_entries.tsv:4: the reason row `debugger` is not in the table of the interpreter\'s halt reasons, docs/COMPILER.md: add its row under "**Reasons the interpreter halts:**"',
    ]);
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});

test('checkHaltReasonsIn refuses a document with no such table', () => {
  const root = haltReasonsRoot([]);
  writeFileSync(join(root, 'docs/COMPILER.md'), '# Compiler\n');
  try {
    assert.deepEqual(checkHaltReasonsIn(root), ['docs/COMPILER.md: has no table headed "**Reasons the interpreter halts:**"']);
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});

const GENERATED_LINE = '# generated by website/scripts/sync-docs.mjs';

test('generatedPage says in its front matter that it is generated, once, and keeps the rest as written', () => {
  const written = '---\ntitle: Types\ndescription: "Types: all of them"\n---\n';
  const marked = `---\n${GENERATED_LINE}\ntitle: Types\ndescription: "Types: all of them"\n---\n`;

  assert.equal(generatedPage(written, 'Body.\n\n'), marked + '\nBody.\n');
  assert.equal(generatedPage(marked, 'Body.'), marked + '\nBody.\n');
});

test('handWrittenPageProblems refuses the generated line in a page the sync does not write', () => {
  assert.deepEqual(handWrittenPageProblems('about.md', '---\ntitle: About\n---\n'), []);
  assert.deepEqual(handWrittenPageProblems('about.md', `---\ntitle: About\n${GENERATED_LINE}\n---\n`), [
    `about.md: its front matter holds "${GENERATED_LINE}", and the sync does not write this page: the gate would leave its programs unchecked, so remove the line`,
  ]);
});

async function bodyOfSample(sectionLines) {
  const renderers = await loadRenderers();
  const spec = { source: 'docs/SAMPLE.md', pages: [{ page: 'language/sample.md', sections: ['One'] }], notPublished: [] };
  const model = await modelSource(spec, renderers, ['# Sample', '', '## One', '', ...sectionLines].join('\n') + '\n');
  assert.notEqual(model, null);
  await assemblePages(model, renderers, { routes: new Map() });
  return model.pages[0];
}

test('a generated page leaves out the surroundings of its blocks, and reads no heading in them', async () => {
  const page = await bodyOfSample([
    'Text.',
    '',
    '<!-- within:',
    '# not a heading, and [not a link](MISSING.md)',
    'function main()',
    '\t...',
    "end 'main'",
    '-->',
    '```maxon fragment',
    'let a = 1',
    '```',
    '',
    '- An item:',
    '',
    '  <!-- within:',
    '  function main()',
    '  \t...',
    "  end 'main'",
    '  -->',
    '  ```maxon error',
    '  let b = c',
    '  ```',
  ]);

  assert.equal(page.body, ['Text.', '', '```maxon fragment', 'let a = 1', '```', '', '- An item:', '', '  ```maxon error', '  let b = c', '  ```'].join('\n'));
  assert.deepEqual(page.sourceLines, [5, 6, 13, 14, 15, 16, 17, 18, 24, 25, 26]);
});

test('the marker lines of surroundings may end in white space', async () => {
  const page = await bodyOfSample(['<!-- within: ', 'function main()', '\t... ', "end 'main'", '-->\t', '```maxon fragment', 'let a = 1', '```']);

  assert.equal(page.body, ['```maxon fragment', 'let a = 1', '```'].join('\n'));
});

test('the fence below surroundings may have more than three backticks', async () => {
  const fenced = ['````maxon fragment', 'let a = 1', '````'];
  const page = await bodyOfSample(['<!-- within:', '\t...', '-->', ...fenced]);

  assert.equal(page.body, fenced.join('\n'));
});

test('a generated page keeps a comment that is not surroundings', async () => {
  const comments = [
    ['<!-- within:', 'function main()', "end 'main'", '-->', '```maxon fragment', '```'],
    ['<!-- within:', '\t...', '\t...', '-->', '```maxon fragment', '```'],
    ['<!-- within:', '\t...', '-->', '', '```maxon fragment', '```'],
    ['<!-- within:', '\t...', '-->', '```text', '```'],
    ['<!-- within: a note', '\t...', '-->', '```maxon fragment', '```'],
    ['````markdown', '<!-- within:', '\t...', '-->', '```maxon fragment', '```', '````'],
  ];

  for (const lines of comments) {
    assert.equal((await bodyOfSample(lines)).body, lines.join('\n'));
  }
});

test('checkCodeSpansIn names the line of a backtick that no other closes', () => {
  const root = mkdtempSync(join(tmpdir(), 'sync-docs-spans-'));
  try {
    mkdirSync(join(root, 'docs'), { recursive: true });
    writeFileSync(
      join(root, 'docs/SAMPLE.md'),
      ['A span over `two', 'lines`, one of `\\`, ``one of `another` ``, and an escaped \\` stand.', '', '- `item`', '- an `open', '  item', '', '```bash', 'echo `', '```'].join('\n') + '\n',
    );
    execFileSync('git', ['init', '-q'], { cwd: root });
    execFileSync('git', ['add', '-A'], { cwd: root });
    assert.deepEqual(checkCodeSpansIn(root), ['docs/SAMPLE.md:5: a backtick that no other closes']);
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});
