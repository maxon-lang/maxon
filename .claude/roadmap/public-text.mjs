import { execFileSync } from 'node:child_process';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const FLEET_SCRIPT = join(dirname(fileURLToPath(import.meta.url)), '..', 'fleet', 'fleet.mjs');

function escaped(term) {
  return term.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

// Public text never names the fleet: what `fleet.mjs private-terms` lists, as whole words, and a fleet task number.
export function privateTermsIn(text) {
  const terms = JSON.parse(execFileSync('node', [FLEET_SCRIPT, 'private-terms'], { encoding: 'utf8' }));
  const found = terms.filter(term => new RegExp(`(^|[^\\w-])${escaped(term)}($|[^\\w-])`).test(text));
  if (/\bfleet task\b|\btask #?\d+\b/i.test(text)) found.push('a fleet task number');
  return found;
}

export function requirePublicText(text, fail) {
  const found = privateTermsIn(text);
  if (found.length > 0) fail(`the text names the private fleet (${found.join(', ')}); Maxon is public, so reword it without them`);
}
