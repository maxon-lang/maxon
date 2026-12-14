#!/usr/bin/env node
import { readFileSync } from 'node:fs';
import { REPEAT, gh } from '../lib/gh.mjs';
import { requirePublicText } from './public-text.mjs';
import { endFailuresWithTheirMessage } from '../lib/failure.mjs';

endFailuresWithTheirMessage(import.meta.url);

const REPO = 'maxon-lang/maxon';

function fail(message) {
  console.error(`comment: ${message}`);
  process.exit(1);
}

const [issue, flag, path] = process.argv.slice(2);
if (!/^\d+$/.test(issue ?? '') || flag !== '--body-file' || !path) fail('usage: comment.mjs <issue number> --body-file <path>');

requirePublicText(readFileSync(path, 'utf8'), fail);
console.log(gh(['issue', 'comment', issue, '-R', REPO, '--body-file', path], { repeat: REPEAT.once }).trim());
