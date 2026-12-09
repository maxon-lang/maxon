import { spawnSync } from 'node:child_process';

const ATTEMPTS = 5;
const FIRST_RETRY_SECONDS = 2;
const MAX_BUFFER = 64 * 1024 * 1024;
const ARG_SHOWN_LENGTH = 60;
const TRANSIENT_FAILURE = /HTTP 5\d\d|connection reset|i\/o timeout|TLS handshake timeout|unexpected EOF/i;

// A call that creates something may have been applied before its error came back, so it is never repeated. Every call
// states which kind it is.
export const REPEAT = Object.freeze({ safe: 'safe', once: 'once' });

function describe(args) {
  return args
    .map(arg => arg.replace(/\s+/g, ' '))
    .map(arg => (arg.length > ARG_SHOWN_LENGTH ? `${arg.slice(0, ARG_SHOWN_LENGTH)}…` : arg))
    .join(' ');
}

export class GhError extends Error {
  constructor(args, result) {
    super(`gh ${describe(args)} exited ${result.status}: ${result.stderr?.trim() || result.error?.message}`);
    this.name = 'GhError';
  }
}

export function sleep(seconds) {
  Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, seconds * 1000);
}

function mayRepeat(repeat) {
  switch (repeat) {
    case REPEAT.safe:
      return true;
    case REPEAT.once:
      return false;
    default:
      throw new Error(`a gh call states whether it is safe to repeat (REPEAT.safe or REPEAT.once), not ${repeat}`);
  }
}

export function runGh(args, { repeat, input } = {}) {
  const retries = mayRepeat(repeat);

  for (let attempt = 1; ; attempt++) {
    const result = spawnSync('gh', args, {
      encoding: 'utf8',
      input,
      stdio: [input === undefined ? 'ignore' : 'pipe', 'pipe', 'pipe'],
      maxBuffer: MAX_BUFFER,
    });
    const transient = result.status !== 0 && TRANSIENT_FAILURE.test(result.stderr ?? '');
    if (!transient || !retries || attempt === ATTEMPTS) return result;

    const wait = FIRST_RETRY_SECONDS * 2 ** (attempt - 1);
    console.error(`gh: ${describe(args)} failed (${result.stderr.trim()}); retry ${attempt} of ${ATTEMPTS - 1} in ${wait} s`);
    sleep(wait);
  }
}

export function gh(args, options) {
  const result = runGh(args, options);
  if (result.status === 0) return result.stdout;
  throw new GhError(args, result);
}

export function api(method, path, { repeat, body } = {}) {
  const args = ['api', '-X', method, path];
  if (body !== undefined) args.push('--input', '-');
  const out = gh(args, { repeat, input: body === undefined ? undefined : JSON.stringify(body) });
  return out.trim() ? JSON.parse(out) : null;
}

// What read gives, or the GhError it ended with; any other error is a defect and is thrown.
export async function ghOutcome(read) {
  try {
    return { value: await read(), error: null };
  } catch (error) {
    if (error instanceof GhError) return { value: null, error };
    throw error;
  }
}
