#!/usr/bin/env node
import { PRIORITY_FIELD, unprioritizedIssues } from './items.mjs';
import { endFailuresWithTheirMessage } from '../lib/failure.mjs';

endFailuresWithTheirMessage(import.meta.url);

const missing = unprioritizedIssues();
for (const issue of missing) console.log(`#${issue.number} ${issue.title}`);
if (missing.length > 0) {
  console.error(`${missing.length} open Roadmap issue(s) without a ${PRIORITY_FIELD}; follow the file-issue skill (step 3) and set each with status.mjs <n> <status> <P0-P3>`);
  process.exit(1);
}
console.log('every open Roadmap issue has a priority');
