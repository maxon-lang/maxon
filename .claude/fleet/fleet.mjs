#!/usr/bin/env node
import { spawnSync } from 'node:child_process';
import { readFileSync, existsSync, readdirSync, statSync, openSync, readSync, closeSync, writeFileSync, renameSync, rmSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { homedir, hostname } from 'node:os';
import { dirname, join, relative, resolve, isAbsolute } from 'node:path';
import { fileURLToPath } from 'node:url';
import { NEEDS_APPROVAL_LABEL, STATUS, awaitsApproval, claimedIssues, assignableIssues, isClassWork, roadmapIssue, unprioritizedIssues } from '../roadmap/items.mjs';
import { REPEAT, GhError, gh, api, runGh, ghOutcome, sleep } from '../lib/gh.mjs';
import { LIVE_HEARTBEAT_MINUTES, SILENT_HEARTBEAT_MINUTES, SCOPE_SEPARATOR, PAUSE_ACTION, STOP_ACTION, HELD_ACTION, ORCHESTRATOR_ID, PACE, STATE, POLL_INTERVAL_MINUTES, RECORD_KIND, PROVIDER, ACCOUNT_LABEL_LENGTH, accountLabel, budgetInput, planBudget, taskOwner, CLOUD_ID_PATTERN } from './budget.mjs';
import { endFailuresWithTheirMessage } from '../lib/failure.mjs';

endFailuresWithTheirMessage(import.meta.url);

const SESSION_KEY = 'session';
const STATUS_LINE_LIMIT_KINDS = { five_hour: SESSION_KEY, seven_day: 'weekly_all' };
const USAGE_COMMAND = '/usage';
const DEFAULT_POLL_SECONDS = 30;
const WAITING_HEARTBEAT_SECONDS = 600;
const WAIT_TIMEOUT_EXIT = 3;
const ACCOUNT_NAME_KIND = 'account';
const ACCOUNT_NAME_WIDTH = 12;
const STATES = Object.values(STATE);
const LIVENESS = { waiting: 'waiting', live: 'live', stale: 'stale', silent: 'silent' };
// `ciRed` marks a red on main: a public issue when no open task takes it, or a fleet task that holds one as part of its work.
const LABELS = { mailbox: 'mailbox', task: 'task', fleet: 'fleet', ciRed: 'ci-red' };
// A fleet task names the public issues it works on as maxon#<n> in its title; its body names others it must not touch.
const PUBLIC_ISSUE_REFERENCE = /maxon#(\d+)/g;
const FLEET_ISSUE_TITLE = 'fleet';
const USAGE_FILE = 'plan-usage.json';
const READ_REACTION = '+1';
const WATERMARK_KIND = 'watermark';
const WATERMARK_PATTERN = new RegExp(`<!-- fleet-${WATERMARK_KIND}:(.*?) -->`);
const ACK_SEPARATOR = ',';
const HTTP_NOT_MODIFIED = 304;
const SESSION_ENV = 'CLAUDE_CODE_SESSION_ID';
const TRANSCRIPTS_DIR = 'projects';
const TRANSCRIPT_TAIL_BYTES = 1024 * 1024;
const TOKENS_PER_THOUSAND = 1000;
const UNKNOWN_FIGURE = '-';
const PUBLIC_REPO = 'maxon-lang/maxon';
// The cloud environment a cloud worker runs in: it carries the toolchain and the network access a landing needs.
// A cloud worker starts from a one-time scheduled task run now: a start_session card waits for the user to approve it.
const CLOUD_ENVIRONMENT = 'maxon agent';
const CI_WORKFLOW = 'ci';
const CI_VERDICT_CONTEXT = 'ci/main-verdict';
const VERDICT_GREEN = 'SUCCESS';
const VERDICT_RED = 'FAILURE';
const VERDICTS_DECIDED = [VERDICT_GREEN, VERDICT_RED];
const MAIN_COMMITS_SCANNED = 100;

function fail(message) {
  console.error(`fleet: ${message}`);
  process.exit(1);
}

const FLEET_REPO_CONFIG_KEY = 'maxon.fleetRepo';

let fleetRepo = null;

function globalGitConfig(key) {
  const result = spawnSync('git', ['config', '--global', '--get', key], { encoding: 'utf8' });
  return result.status === 0 ? result.stdout.trim() : '';
}

function repo() {
  if (fleetRepo) return fleetRepo;
  const name = globalGitConfig(FLEET_REPO_CONFIG_KEY);
  if (!name) fail(`git config --global ${FLEET_REPO_CONFIG_KEY} is not set; set it to the private fleet repository, owner/name`);
  fleetRepo = name;
  return fleetRepo;
}

const responses = new Map();

function header(head, name) {
  return new RegExp(`^${name}:\\s*(.*)$`, 'im').exec(head)?.[1].trim() ?? null;
}

function get(path) {
  const cached = responses.get(path);
  const args = ['api', '-i', path];
  if (cached) args.push('-H', `If-None-Match: ${cached.etag}`);
  const result = runGh(args, { repeat: REPEAT.safe });
  const separator = /\r?\n\r?\n/.exec(result.stdout);
  const head = separator ? result.stdout.slice(0, separator.index) : result.stdout;
  const status = Number(/^HTTP\/\S+ (\d{3})/.exec(head)?.[1]);

  if (cached && status === HTTP_NOT_MODIFIED) return { data: JSON.parse(cached.text), next: cached.next };
  if (result.status !== 0) throw new GhError(args, result);
  if (!separator) throw new Error(`gh api ${path} answered HTTP ${status} with no headers`);

  const text = result.stdout.slice(separator.index + separator[0].length);
  const next = /rel="next"/.test(header(head, 'Link') ?? '');
  const etag = header(head, 'ETag');
  if (etag) responses.set(path, { etag, text, next });
  return { data: JSON.parse(text), next };
}

function apiAll(path) {
  const first = get(path);
  if (!first.next) return first.data;
  return JSON.parse(gh(['api', '--paginate', '--slurp', path], { repeat: REPEAT.safe })).flat();
}

const DRY_RUN_OPTION = 'dry-run';
const SWITCH_OPTIONS = [`--${DRY_RUN_OPTION}`];

function parseArgs(argv) {
  const options = {};
  const positional = [];

  for (let i = 0; i < argv.length; i++) {
    const arg = argv[i];

    if (SWITCH_OPTIONS.includes(arg)) {
      options[arg.slice(2)] = true;
    } else if (arg.startsWith('--')) {
      const value = argv[i + 1];
      if (value === undefined || value.startsWith('--')) fail(`${arg} needs a value`);
      options[arg.slice(2)] = value;
      i++;
    } else {
      positional.push(arg);
    }
  }

  return { options, positional };
}

function required(options, name) {
  const value = options[name];
  if (value === undefined) fail(`--${name} is required`);
  return value;
}

function seconds(options, name, fallback) {
  const raw = options[name];
  if (raw === undefined) return fallback;
  const value = Number(raw);
  if (!Number.isFinite(value) || value <= 0) fail(`--${name} must be a positive number of seconds`);
  return value;
}

function nowSeconds() {
  return Date.now() / 1000;
}

function reportGhFailure(what, { error }) {
  if (error) console.error(`fleet: ${what} failed, and the watch goes on: ${error.message}`);
}

// Inside the loop a heartbeat or a poll whose gh calls still fail after their retries is reported, not thrown: the next poll
// tries again, and the next heartbeat is due a period later.
async function watch(interval, max, beat, evaluate) {
  await commandHeartbeat(beat);
  const start = nowSeconds();
  let lastBeat = start;

  for (;;) {
    if (nowSeconds() - lastBeat >= WAITING_HEARTBEAT_SECONDS) {
      lastBeat = nowSeconds();
      reportGhFailure('a heartbeat', await ghOutcome(() => commandHeartbeat(beat)));
    }

    const poll = await ghOutcome(evaluate);
    reportGhFailure('a poll', poll);
    if (poll.value) return poll.value;

    if (nowSeconds() - start + interval > max) {
      await commandHeartbeat(beat);
      return null;
    }
    sleep(interval);
  }
}

function openIssues(label) {
  return apiAll(`repos/${repo()}/issues?labels=${encodeURIComponent(label)}&state=open&per_page=100`);
}

function matchingIssues(label, title) {
  return openIssues(label).filter(issue => issue.title === title).sort((a, b) => a.number - b.number);
}

function findIssue(label, title) {
  return matchingIssues(label, title)[0];
}

function ensureIssue(label, title) {
  return findIssue(label, title) ?? api('POST', `repos/${repo()}/issues`, { repeat: REPEAT.once, body: { title, labels: [label] } });
}

function comments(issue, since = null) {
  const after = since ? `&since=${encodeURIComponent(since)}` : '';
  return apiAll(`repos/${repo()}/issues/${issue.number}/comments?per_page=100${after}`);
}

function mailboxTitle(id) {
  return `mailbox: ${id}`;
}

function mailboxes(id) {
  return matchingIssues(LABELS.mailbox, mailboxTitle(id));
}

function watermark(box) {
  return WATERMARK_PATTERN.exec(box.body ?? '')?.[1] ?? null;
}

function mailboxComments(box) {
  return comments(box, watermark(box));
}

function isUnread(comment) {
  return (comment.reactions?.[READ_REACTION] ?? 0) === 0;
}

function unread(id) {
  return mailboxes(id).flatMap(box => mailboxComments(box).filter(isUnread));
}

function advanceWatermark(box, acked) {
  const seen = mailboxComments(box);
  const pending = seen.filter(comment => isUnread(comment) && !acked.has(String(comment.id)));
  const times = (pending.length > 0 ? pending : seen).map(comment => comment.created_at).sort();
  if (times.length === 0) return;

  const next = pending.length > 0 ? times[0] : times[times.length - 1];
  if (next === watermark(box)) return;
  api('PATCH', `repos/${repo()}/issues/${box.number}`, { repeat: REPEAT.safe, body: { body: marker(WATERMARK_KIND, next) } });
}

function formatMessage(message) {
  return `=== ${message.id} ${message.created_at}\n${message.body}\n`;
}

function printMessages(messages) {
  if (messages.length === 0) {
    console.log('no messages');
    return;
  }

  for (const message of messages) console.log(formatMessage(message));
}

function marker(kind, key) {
  return `<!-- fleet-${kind}:${key} -->`;
}

function jsonBody(kind, key, data) {
  return `${marker(kind, key)}\n\`\`\`json\n${JSON.stringify(data, null, 2)}\n\`\`\``;
}

function parseJsonBody(body) {
  const match = /```json\n([\s\S]*?)\n```/.exec(body);
  if (!match) throw new Error('a fleet comment has no json block');
  return JSON.parse(match[1]);
}

function upsertComment(issue, existing, kind, key, data) {
  const body = jsonBody(kind, key, data);
  if (existing) return api('PATCH', `repos/${repo()}/issues/comments/${existing.id}`, { repeat: REPEAT.safe, body: { body } });
  return api('POST', `repos/${repo()}/issues/${issue.number}/comments`, { repeat: REPEAT.once, body: { body } });
}

function fleetIssue() {
  const issue = findIssue(LABELS.fleet, FLEET_ISSUE_TITLE);
  if (!issue) fail('no fleet issue; run `fleet.mjs init` once');
  return issue;
}

function readFleet() {
  const issue = fleetIssue();
  const all = comments(issue);
  const pick = kind => all
    .filter(comment => comment.body.startsWith(`<!-- fleet-${kind}:`))
    .map(comment => ({ comment, key: /^<!-- fleet-\w+:(.*?) -->/.exec(comment.body)[1], data: parseJsonBody(comment.body) }));
  const names = new Map(pick(ACCOUNT_NAME_KIND).map(entry => [entry.key, entry.data.name]));
  const retired = new Set(pick(RETIRED_KIND).map(entry => entry.key));
  const beats = pick(RECORD_KIND.heartbeat);
  return { issue, pick, finished: pick(FINISHED_KIND), retired, heartbeats: beats.filter(entry => !retired.has(entry.key)), retiredBeats: beats.filter(entry => retired.has(entry.key)), histories: pick(RECORD_KIND.history), baselines: pick(BASELINE_KIND), gates: pick(GATE_KIND), usages: pick(USAGE_KIND), holds: pick(HOLD_KIND), clouds: pick(CLOUD_KIND).filter(entry => !entry.data.assignedAt), cloudRequests: pick(CLOUD_KIND), starts: pick(START_KIND), notices: pick(NOTICE_KIND), names };
}

function configDir() {
  return process.env.CLAUDE_CONFIG_DIR || join(homedir(), '.claude');
}

function transcriptPath() {
  const session = process.env[SESSION_ENV];
  const projects = join(configDir(), TRANSCRIPTS_DIR);
  if (!session || !existsSync(projects)) return null;
  return readdirSync(projects).map(dir => join(projects, dir, `${session}.jsonl`)).find(existsSync) ?? null;
}

function promptTokens(line) {
  const entry = JSON.parse(line);
  const usage = entry.message?.usage;
  if (entry.type !== 'assistant' || entry.isSidechain || !usage) return null;
  return usage.input_tokens + (usage.cache_creation_input_tokens ?? 0) + (usage.cache_read_input_tokens ?? 0);
}

function contextTokens() {
  const path = transcriptPath();
  if (!path) return null;
  const size = statSync(path).size;
  const fd = openSync(path, 'r');

  try {
    for (let span = TRANSCRIPT_TAIL_BYTES; ; span *= 2) {
      const start = Math.max(0, size - span);
      const buffer = Buffer.alloc(size - start);
      readSync(fd, buffer, 0, buffer.length, start);
      const lines = buffer.toString('utf8').split('\n').slice(start > 0 ? 1 : 0, -1).reverse();

      for (const line of lines) {
        if (!line.includes('"type":"assistant"')) continue;
        const tokens = promptTokens(line);
        if (tokens !== null) return tokens;
      }

      if (start === 0) return null;
    }
  } finally {
    closeSync(fd);
  }
}

const ACCOUNT_LABEL_PATTERN = new RegExp(`^[0-9a-f]{${ACCOUNT_LABEL_LENGTH}}$`);
const ACCOUNT_ENV = 'MAXON_FLEET_ACCOUNT';
const SESSION_ORG_ENV = 'CLAUDE_CODE_ORGANIZATION_UUID';
const UNKNOWN_PLAN_TIER = 'unknown';
const PROVIDER_ENV = 'MAXON_FLEET_PROVIDER';
const PROVIDERS = Object.values(PROVIDER);
const AGY_USAGE_COMMAND = 'agy usage --json';
const AGY_PACED_GROUP = 'Gemini Models';
const AGY_WINDOW_KINDS = { weekly: 'weekly_all', '5h': 'session' };
// `agy usage` gives a bucket whose window has not started no reset time, or the epoch's.
const AGY_WINDOW_STARTED_AFTER_MS = Date.UTC(2000, 0, 1);
const ACCOUNT_OPTION_HINT = `pass --account <label> or set ${ACCOUNT_ENV}, the account's label as \`fleet.mjs status\` shows it`;

function provider(options) {
  const given = options.provider ?? process.env[PROVIDER_ENV] ?? PROVIDER.claude;
  if (!PROVIDERS.includes(given)) fail(`--provider must be one of ${PROVIDERS.join(', ')}`);
  return given;
}

function account(options) {
  const given = options.account ?? process.env[ACCOUNT_ENV];
  if (given !== undefined && !ACCOUNT_LABEL_PATTERN.test(given)) fail(`the account label must be ${ACCOUNT_LABEL_LENGTH} lowercase hex digits; ${ACCOUNT_OPTION_HINT}`);

  if (provider(options) === PROVIDER.agy) {
    const label = given ?? accountLabel(PROVIDER.agy);
    return { label, planTier: UNKNOWN_PLAN_TIER, sampled: label };
  }

  const result = spawnSync('claude auth status', { encoding: 'utf8', shell: true });
  const login = result.status === 0 ? JSON.parse(result.stdout) : {};
  const loginTier = login.planTier ?? login.subscriptionType ?? UNKNOWN_PLAN_TIER;
  const sessionOrg = process.env[SESSION_ORG_ENV] || login.orgId;

  if (!sessionOrg) {
    if (given !== undefined) return { label: given, planTier: loginTier, sampled: given };
    if (result.status !== 0) fail(`claude auth status exited ${result.status}; ${ACCOUNT_OPTION_HINT}`);
    fail(`claude auth status names no organisation, as in a cloud session; ${ACCOUNT_OPTION_HINT}`);
  }

  const label = accountLabel(sessionOrg);
  if (given !== undefined && given !== label) fail(`account label ${given} is not this session's account, ${label}`);

  return {
    label,
    planTier: login.orgId === sessionOrg ? loginTier : UNKNOWN_PLAN_TIER,
    sampled: login.orgId ? accountLabel(login.orgId) : label,
  };
}

function limitKey(limit) {
  const model = limit.scope?.model?.display_name;
  return model ? `${limit.kind}${SCOPE_SEPARATOR}${model}` : limit.kind;
}

async function sdkUsage() {
  const { query } = await import('@anthropic-ai/claude-agent-sdk');

  for await (const message of query({ prompt: USAGE_COMMAND, options: { maxTurns: 1, settingSources: [] } })) {
    const limits = message.usage_report?.rate_limits?.limits;
    if (!limits) continue;
    return {
      at: Math.round(nowSeconds()),
      source: 'sdk',
      limits: limits
        .filter(limit => limit.resets_at)
        .map(limit => ({ key: limitKey(limit), used: limit.percent, resetsAt: Math.round(Date.parse(limit.resets_at) / 1000), active: limit.is_active })),
    };
  }

  throw new Error(`${USAGE_COMMAND} returned no usage report`);
}

function statusLineUsage() {
  const path = join(configDir(), USAGE_FILE);
  if (!existsSync(path)) return null;
  const sample = JSON.parse(readFileSync(path, 'utf8'));
  return {
    at: sample.at,
    source: 'status-line',
    limits: Object.entries(sample.rate_limits ?? {})
      .filter(([name]) => STATUS_LINE_LIMIT_KINDS[name])
      .map(([name, window]) => ({ key: STATUS_LINE_LIMIT_KINDS[name], used: window.used_percentage, resetsAt: window.resets_at })),
  };
}

function agyUsage(env = process.env) {
  const result = spawnSync(AGY_USAGE_COMMAND, { encoding: 'utf8', shell: true, env });
  if (result.status !== 0) throw new Error(`${AGY_USAGE_COMMAND} exited ${result.status}`);

  const groups = JSON.parse(result.stdout).command?.data?.groups;
  if (!Array.isArray(groups)) throw new Error(`${AGY_USAGE_COMMAND} returned no quota groups`);

  const limits = [];
  for (const group of groups) {
    for (const bucket of group.buckets) {
      const kind = AGY_WINDOW_KINDS[bucket.window];
      if (kind === undefined) throw new Error(`${AGY_USAGE_COMMAND} names a window this tool does not know: ${bucket.window}`);

      const resetsAtMs = Date.parse(bucket.reset_time);
      if (!(resetsAtMs >= AGY_WINDOW_STARTED_AFTER_MS)) continue;
      limits.push({
        key: group.name === AGY_PACED_GROUP ? kind : `${kind}${SCOPE_SEPARATOR}${group.name}`,
        used: Math.round((1 - bucket.remaining_fraction) * 100),
        resetsAt: Math.round(resetsAtMs / 1000),
      });
    }
  }
  return { at: Math.round(nowSeconds()), source: PROVIDER.agy, limits };
}

async function usageSample(session, sampled, from) {
  if (from === PROVIDER.agy) return { ...agyUsage(), account: sampled };

  try {
    return { ...await sdkUsage(), account: sampled };
  } catch (error) {
    console.error(`fleet: the SDK usage report failed (${error.message}); using the status line's sample. If the SDK is missing, run \`npm ci --prefix .claude/fleet\` once in this checkout`);
    const sample = statusLineUsage();
    return sample && { ...sample, account: session };
  }
}

const USAGE_KIND = RECORD_KIND.usage;
const POLL_SOURCE = 'poll';
const POLL_TASK_NAME = 'MaxonFleetUsagePoll';
const POLL_HEADLESS_HOST = ['conhost.exe', '--headless'];
const WINDOWS_PLATFORM = 'win32';
const OAUTH_API_BASE = 'https://api.anthropic.com';
const OAUTH_USAGE_PATH = '/api/oauth/usage';
const OAUTH_PROFILE_PATH = '/api/oauth/profile';
const OAUTH_BETA = 'oauth-2025-04-20';
const POLL_USER_AGENT = 'maxon-fleet-poller/1.0';
const POLL_HTTP_TIMEOUT_MS = 20000;
const MS_PER_SECOND = 1000;
const TOKEN_EXPIRY_MARGIN_SECONDS = 60;
const HTTP_REJECTED = [401, 403];
const CREDENTIALS_FILE = '.credentials.json';
const ACCOUNT_PROVIDER = { claude: 'claude', gemini: 'gemini' };
const USAGE_ACCOUNTS_CONFIG_KEY = 'maxon.fleetUsageAccounts';
const DEFAULT_LOGIN_DIR = join(homedir(), '.claude');
const REPOSITORY_ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '..', '..');
const FLEET_SCRIPT = fileURLToPath(import.meta.url);
const LEGACY_USAGE_WINDOWS = {
  ...STATUS_LINE_LIMIT_KINDS,
  seven_day_opus: `weekly_scoped${SCOPE_SEPARATOR}Opus`,
  seven_day_sonnet: `weekly_scoped${SCOPE_SEPARATOR}Sonnet`,
};
const SCHEMA_CHANGED_FIX = 'the endpoint changed shape; update `windowLimit` and `usageLimits` in .claude/fleet/fleet.mjs';
const OAUTH_TOKEN_URL = 'https://platform.claude.com/v1/oauth/token';
const CLAUDE_CODE_CLIENT_ID = '9d1c250a-e61b-44d9-88ed-5944d1962f5e';
const REFRESH_LOCK_FILE = '.credentials.fleet-lock';
const DEAD_REFRESH_FILE = '.credentials.fleet-dead';
const REFRESH_LOCK_STALE_SECONDS = 60;
const REFRESH_LOCK_WAIT_SECONDS = 30;
const REFRESH_LOCK_RETRY_SECONDS = 0.25;
const REFRESH_REFUSED = [400, 401];
const REFRESH_GRANT_DEAD = 'invalid_grant';
const PRIVATE_FILE_MODE = 0o600;

class PollError extends Error {
  constructor(message, fix) {
    super(message);
    this.fix = fix;
  }
}

function claudeCommand(dir) {
  return dir === DEFAULT_LOGIN_DIR ? 'claude' : `CLAUDE_CONFIG_DIR=${dir} claude`;
}

function reloginFix(dir) {
  return `log in again with \`${claudeCommand(dir)} auth login\``;
}

function readOauth(path, dir) {
  if (!existsSync(path)) throw new PollError(`${path} does not exist`, reloginFix(dir));

  let credentials;
  try {
    credentials = JSON.parse(readFileSync(path, 'utf8'));
  } catch {
    throw new PollError(`${path} is not readable JSON`, 'nothing, when Claude Code was writing it: the next poll reads it again');
  }
  if (!credentials.claudeAiOauth?.accessToken) throw new PollError(`${path} holds no claudeAiOauth access token`, reloginFix(dir));
  return { credentials, oauth: credentials.claudeAiOauth };
}

function stillValid(oauth) {
  return oauth.expiresAt / MS_PER_SECOND - nowSeconds() >= TOKEN_EXPIRY_MARGIN_SECONDS;
}

function tokenDigest(token) {
  return createHash('sha256').update(token).digest('hex');
}

// Refresh tokens are single-use, and replaying a spent one can get the whole login revoked. So a refresh holds a lock
// file beside the credentials, re-reads them inside it (Claude Code may have rotated them already), never resends a
// token the server refused (its digest is kept beside the credentials), and merges its answer into the file as it is
// at the write.
function withRefreshLock(dir, body) {
  const lock = join(dir, REFRESH_LOCK_FILE);
  const giveUp = nowSeconds() + REFRESH_LOCK_WAIT_SECONDS;

  for (;;) {
    try {
      closeSync(openSync(lock, 'wx', PRIVATE_FILE_MODE));
      break;
    } catch (error) {
      if (error.code !== 'EEXIST') throw error;
      if (nowSeconds() - statSync(lock).mtimeMs / MS_PER_SECOND > REFRESH_LOCK_STALE_SECONDS) {
        rmSync(lock, { force: true });
        continue;
      }
      if (nowSeconds() > giveUp) throw new PollError(`${lock} has been held for over ${REFRESH_LOCK_WAIT_SECONDS} s`, 'nothing, while another poll refreshes this login: the next poll reads its answer');
      sleep(REFRESH_LOCK_RETRY_SECONDS);
    }
  }

  return body().finally(() => rmSync(lock, { force: true }));
}

async function refreshedAccessToken(dir, path) {
  return withRefreshLock(dir, async () => {
    const { oauth } = readOauth(path, dir);
    if (stillValid(oauth)) return oauth.accessToken;

    const spent = oauth.refreshToken;
    const deadFile = join(dir, DEAD_REFRESH_FILE);
    if (!spent) throw new PollError(`${path} holds no refresh token`, reloginFix(dir));
    if (existsSync(deadFile) && readFileSync(deadFile, 'utf8').trim() === tokenDigest(spent)) {
      throw new PollError(`its refresh token was refused for good`, reloginFix(dir));
    }

    let response;
    try {
      response = await fetch(OAUTH_TOKEN_URL, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', 'User-Agent': POLL_USER_AGENT },
        body: JSON.stringify({ grant_type: 'refresh_token', refresh_token: spent, client_id: CLAUDE_CODE_CLIENT_ID }),
        signal: AbortSignal.timeout(POLL_HTTP_TIMEOUT_MS),
      });
    } catch (error) {
      throw new PollError(`the token refresh was not reached (${error.cause?.code ?? error.name})`, 'check the network; the next poll tries again');
    }

    if (!response.ok) {
      const latest = readOauth(path, dir).oauth;
      if (latest.refreshToken !== spent && stillValid(latest)) return latest.accessToken;

      const answer = await response.text();
      if (REFRESH_REFUSED.includes(response.status) && answer.includes(REFRESH_GRANT_DEAD)) {
        writeFileSync(deadFile, tokenDigest(spent), { mode: PRIVATE_FILE_MODE });
        throw new PollError(`its refresh token was refused for good (HTTP ${response.status})`, reloginFix(dir));
      }
      throw new PollError(`the token refresh answered HTTP ${response.status}`, 'the next poll tries again; if it keeps failing the endpoint changed');
    }

    const answer = await response.json();
    if (!answer.access_token) throw new PollError('the token refresh answered with no access_token', 'the endpoint changed shape; update `refreshedAccessToken` in .claude/fleet/fleet.mjs');

    const { credentials } = readOauth(path, dir);
    const merged = credentials.claudeAiOauth;
    merged.accessToken = answer.access_token;
    if (answer.refresh_token) merged.refreshToken = answer.refresh_token;
    if (answer.expires_in) merged.expiresAt = Math.round((nowSeconds() + Number(answer.expires_in)) * MS_PER_SECOND);

    const staged = `${path}.fleet-tmp`;
    writeFileSync(staged, JSON.stringify(credentials, null, 2), { mode: PRIVATE_FILE_MODE });
    renameSync(staged, path);
    return merged.accessToken;
  });
}

async function accessToken(dir) {
  const path = join(dir, CREDENTIALS_FILE);
  const { oauth } = readOauth(path, dir);
  return stillValid(oauth) ? oauth.accessToken : refreshedAccessToken(dir, path);
}

async function oauthGet(base, path, token, rejectedFix) {
  let response;
  try {
    response = await fetch(`${base}${path}`, {
      headers: { Authorization: `Bearer ${token}`, 'anthropic-beta': OAUTH_BETA, 'User-Agent': POLL_USER_AGENT },
      signal: AbortSignal.timeout(POLL_HTTP_TIMEOUT_MS),
    });
  } catch (error) {
    throw new PollError(`${path} was not reached (${error.cause?.code ?? error.cause?.errors?.[0]?.code ?? error.name})`, `check the network; the next poll tries again`);
  }

  if (HTTP_REJECTED.includes(response.status)) throw new PollError(`${path} rejected its token (HTTP ${response.status})`, rejectedFix);
  if (!response.ok) throw new PollError(`${path} answered HTTP ${response.status}`, 'the next poll tries again; if it keeps failing the endpoint changed');
  return response.json();
}

function windowLimit(key, percent, resetsAt, active) {
  const resetsAtMs = Date.parse(resetsAt);
  if (typeof percent !== 'number' || !Number.isFinite(resetsAtMs)) {
    throw new PollError(`${OAUTH_USAGE_PATH} gave an unreadable ${key} window (percent ${percent}, resets_at ${resetsAt})`, SCHEMA_CHANGED_FIX);
  }
  return { key, used: percent, resetsAt: Math.round(resetsAtMs / MS_PER_SECOND), active };
}

// `limits` where the response has them, the older named windows for what they do not list.
function usageLimits(body) {
  const listed = Array.isArray(body.limits) ? body.limits : [];
  if (!Array.isArray(body.limits) && !Object.keys(LEGACY_USAGE_WINDOWS).some(name => name in body)) {
    throw new PollError(`${OAUTH_USAGE_PATH} answered with neither \`limits\` nor a named window`, SCHEMA_CHANGED_FIX);
  }

  const limits = listed
    .filter(limit => limit.resets_at)
    .map(limit => windowLimit(limitKey(limit), limit.percent, limit.resets_at, limit.is_active));

  for (const [name, key] of Object.entries(LEGACY_USAGE_WINDOWS)) {
    const window = body[name];
    const wanted = listed.length === 0 || (key === SESSION_KEY && !limits.some(limit => limit.key === key));
    if (wanted && window?.resets_at && window.utilization != null) limits.push(windowLimit(key, window.utilization, window.resets_at, true));
  }
  return limits;
}

async function claudeUsage(dir, base) {
  const rejectedFix = reloginFix(dir);
  const fromRoot = relative(REPOSITORY_ROOT, resolve(dir));
  if (!fromRoot.startsWith('..') && !isAbsolute(fromRoot)) {
    throw new PollError(`${dir} is inside the repository`, 'keep a login directory outside the checkout, where no commit can pick its credentials up');
  }

  const token = await accessToken(dir);
  const orgId = (await oauthGet(base, OAUTH_PROFILE_PATH, token, rejectedFix)).organization?.uuid;
  if (!orgId) throw new PollError(`${OAUTH_PROFILE_PATH} names no organization`, SCHEMA_CHANGED_FIX);

  const account = accountLabel(orgId);
  const limits = usageLimits(await oauthGet(base, OAUTH_USAGE_PATH, token, rejectedFix));
  return { account, usage: { at: Math.round(nowSeconds()), source: POLL_SOURCE, account, limits } };
}

function geminiUsage(geminiDir) {
  const env = geminiDir ? { ...process.env, ANTIGRAVITY_GEMINI_DIR: geminiDir, AGY_CLI_FORCE_FILE_TOKEN_STORAGE: '1' } : process.env;
  const account = accountLabel(PROVIDER.agy);

  try {
    return { account, usage: { ...agyUsage(env), source: POLL_SOURCE, account } };
  } catch (error) {
    throw new PollError(error.message, `run \`${AGY_USAGE_COMMAND}\` in a terminal to see why, and sign in to agy there if it asks`);
  }
}

function expandPath(text) {
  return text.replace(/^~(?=$|[\\/])/, homedir()).replace(/%([^%]+)%/g, (whole, name) => process.env[name] ?? whole);
}

// The accounts file names logins, so it lives outside the repository, on the polling machine only.
function pollTargets(options) {
  const file = options.accounts ?? globalGitConfig(USAGE_ACCOUNTS_CONFIG_KEY);
  if (!file) fail(`\`poll\` needs the fleet's accounts file: pass --accounts <path>, or run \`git config --global ${USAGE_ACCOUNTS_CONFIG_KEY} <path>\` (a JSON file outside the repository: {"accounts": [{"name", "config_dir"} or {"name", "provider": "${ACCOUNT_PROVIDER.gemini}", "gemini_dir"?}]})`);
  if (!existsSync(file)) fail(`the fleet's accounts file ${file} does not exist; \`poll\` reads its accounts from it`);

  const listed = JSON.parse(readFileSync(file, 'utf8')).accounts;
  if (!Array.isArray(listed) || listed.length === 0) fail(`${file} has no "accounts" list: name every account to poll, each with its own config_dir`);

  const targets = [];
  for (const entry of listed) {
    const kind = entry.provider ?? ACCOUNT_PROVIDER.claude;
    if (kind === ACCOUNT_PROVIDER.gemini) targets.push({ title: entry.name, geminiDir: entry.gemini_dir && expandPath(entry.gemini_dir) });
    else if (kind === ACCOUNT_PROVIDER.claude && entry.config_dir) targets.push({ title: entry.name, dir: expandPath(entry.config_dir) });
    else fail(`${file}: the account ${entry.name} has neither a config_dir nor provider "${ACCOUNT_PROVIDER.gemini}"`);
  }

  const seen = new Set();
  return targets.filter(target => {
    const dir = target.dir && resolve(target.dir).toLowerCase();
    if (dir && seen.has(dir)) return false;
    if (dir) seen.add(dir);
    return true;
  });
}

function describeLimits(usage) {
  if (usage.limits.length === 0) return 'no open window';
  return usage.limits.map(limit => `${limit.key} ${limit.used}% resets ${new Date(limit.resetsAt * MS_PER_SECOND).toISOString()}`).join('; ');
}

async function commandPoll(options) {
  const base = options['api-url'] ?? OAUTH_API_BASE;
  const polled = [];
  const failures = [];

  for (const target of pollTargets(options)) {
    try {
      const result = 'geminiDir' in target ? geminiUsage(target.geminiDir) : await claudeUsage(target.dir, base);
      const twin = polled.find(other => other.account === result.account);
      if (twin) throw new PollError(`it reads the same account, ${result.account}, as ${twin.target.title}`, 'remove one of the two from the account list');
      polled.push({ target, ...result });
    } catch (error) {
      failures.push(error instanceof PollError ? `${target.title}: ${error.message}. Fix: ${error.fix}` : `${target.title}: ${error.stack}`);
    }
  }

  const dry = options[DRY_RUN_OPTION] === true;
  if (!dry && polled.length > 0) {
    const { issue, usages } = readFleet();
    for (const { account, usage } of polled) upsertComment(issue, usages.find(entry => entry.key === account)?.comment, USAGE_KIND, account, usage);
  }

  for (const { target, account, usage } of polled) console.log(`${dry ? 'would record' : 'recorded'} ${account} ${target.title}: ${describeLimits(usage)}`);
  for (const failure of failures) console.error(`fleet: poll: ${failure}`);
  if (failures.length > 0) process.exit(1);
}

function schtasksArguments() {
  const action = [...POLL_HEADLESS_HOST, `"${process.execPath}"`, `"${FLEET_SCRIPT}"`, 'poll'].join(' ');
  return ['/Create', '/TN', POLL_TASK_NAME, '/SC', 'MINUTE', '/MO', String(POLL_INTERVAL_MINUTES), '/TR', action, '/F'];
}

// `/F` replaces a task of the same name, so running this again re-points it at this checkout. With no `/RU` the task runs as the
// current user and only while that user is logged on.
function commandInstallPoller(options) {
  if (process.platform !== WINDOWS_PLATFORM) fail('install-poller registers a Windows Task Scheduler entry; the poll machine is Windows');

  const args = schtasksArguments();
  const shown = args.map(arg => (/[\s"]/.test(arg) ? `"${arg.replaceAll('"', '\\"')}"` : arg)).join(' ');
  if (options[DRY_RUN_OPTION] === true) {
    console.log(`would run: schtasks ${shown}`);
    return;
  }

  const result = spawnSync('schtasks', args, { encoding: 'utf8' });
  if (result.status !== 0) fail(`schtasks ${shown} exited ${result.status}: ${(result.stderr || result.stdout).trim()}`);
  console.log(`${POLL_TASK_NAME} runs \`fleet.mjs poll\` every ${POLL_INTERVAL_MINUTES} minutes, while this user is logged on`);
}

function commandInit() {
  for (const name of Object.values(LABELS)) {
    try {
      api('POST', `repos/${repo()}/labels`, { repeat: REPEAT.once, body: { name } });
    } catch {
      if (!apiAll(`repos/${repo()}/labels?per_page=100`).some(label => label.name === name)) fail(`could not create label ${name}`);
    }
  }

  const issue = ensureIssue(LABELS.fleet, FLEET_ISSUE_TITLE);
  console.log(`fleet issue #${issue.number} ready in ${repo()}`);
}

const ASSIGN_KIND = 'ASSIGN';
const OVER_BUDGET_OPTION = 'over-budget';
const OVER_BUDGET_CONSENT = 'yes';

// A requested cloud worker has no heartbeat before its first ASSIGN, and bills the account its request recorded.
function recipient(to, options, fleet = readFleet()) {
  if (options.account !== undefined && !ACCOUNT_LABEL_PATTERN.test(options.account)) fail(`the account label must be ${ACCOUNT_LABEL_LENGTH} lowercase hex digits`);
  const known = fleet.heartbeats.find(entry => entry.key === to)?.data.account ?? fleet.clouds.find(entry => entry.key === to)?.data.account;
  if (options.account === undefined && !known) fail(`${to} has no heartbeat, so its account's budget is unknown; pass --account <label> for the account it will run on`);
  return options.account ?? known;
}

// An ASSIGN for a task already open is weighed without that task: counted, it would be the account's floor task refusing its
// own delivery.
function requireBudgetRoom(to, options, deliveredTask = null) {
  const acct = recipient(to, options);
  const entry = budgetPlan(readFleet(), deliveredTask).find(row => row.account === acct);
  if (!entry || ![PAUSE_ACTION, STOP_ACTION, HELD_ACTION].some(action => entry.action.startsWith(action))) return;

  const reason = `account ${acct} reads "${entry.action}"`;
  if (options[OVER_BUDGET_OPTION] === OVER_BUDGET_CONSENT) {
    console.error(`fleet: ${reason}; sending the ASSIGN to ${to} anyway (--${OVER_BUDGET_OPTION} ${OVER_BUDGET_CONSENT})`);
    return;
  }
  const windows = entry.windows.map(window => `${window.key} ${window.used}% (${window.why})`).join('; ');
  fail(`refusing ASSIGN to ${to}: ${reason} (${windows}). Such an account takes no new task; reply PAUSE instead. Only on the user's explicit word, pass --${OVER_BUDGET_OPTION} ${OVER_BUDGET_CONSENT}`);
}

function publicIssuesOf(task) {
  return [...new Set([...task.title.matchAll(PUBLIC_ISSUE_REFERENCE)].map(match => Number(match[1])))];
}

// One task per worker, and no public issue in two open tasks: `others` are the open tasks besides the one being given.
function requireFreeWorker(to, others) {
  const held = others.find(issue => taskOwner(issue.title) === to);
  if (held) fail(`${to} already holds task ${held.number}: one task per worker. Clear it, or close it as not planned, first`);
}

function requireUnclaimed(numbers, others) {
  for (const number of numbers) {
    const twin = others.find(issue => publicIssuesOf(issue).includes(number));
    if (twin) fail(`maxon#${number} is already task ${twin.number}'s (${taskOwner(twin.title)}); no issue is assigned twice`);
  }
}

// The task issue's `<worker>: ` title names its owner.
function requireAssignable(to, taskNumber) {
  const tasks = openIssues(LABELS.task);
  const task = tasks.find(issue => issue.number === taskNumber);
  if (!task) fail(`task ${taskNumber} is not an open task issue`);
  if (taskOwner(task.title) !== to) fail(`task ${taskNumber} is ${taskOwner(task.title) ?? 'nobody'}'s (its title's prefix), not ${to}'s`);

  const others = tasks.filter(issue => issue.number !== taskNumber);
  requireFreeWorker(to, others);
  requireUnclaimed(publicIssuesOf(task), others);
}

function postMessage(from, to, text) {
  const box = ensureIssue(LABELS.mailbox, mailboxTitle(to));
  return api('POST', `repos/${repo()}/issues/${box.number}/comments`, { repeat: REPEAT.once, body: { body: `FROM ${from}\n\n${text}` } });
}

function commandSend(options) {
  const from = required(options, 'as');
  const to = required(options, 'to');
  const text = readFileSync(required(options, 'file'), 'utf8').trim();
  const [kind, task] = text.split(/\s+/, 2);
  const assigning = kind === ASSIGN_KIND;
  if (assigning) {
    if (!/^\d+$/.test(task ?? '')) fail('an ASSIGN names its task number first: ASSIGN <task> …');
    requireAssignable(to, Number(task));
    requireBudgetRoom(to, options, Number(task));
  }
  console.log(`sent ${postMessage(from, to, text).id} to ${to}`);

  if (assigning) {
    const fleet = readFleet();
    recordAssignStart(fleet, to, recipient(to, options, fleet), Number(task));
  }
}

// Every ASSIGN starts a worker on its account, whichever command sends it; a requested cloud worker's start was recorded when
// it was requested. Its request stays, marked assigned, for the panel's activity log to show; the budget counts only the
// unassigned ones.
function recordAssignStart(fleet, to, acct, task) {
  const now = Math.round(nowSeconds());
  const request = fleet.clouds.find(entry => entry.key === to);
  if (request) upsertComment(fleet.issue, request.comment, CLOUD_KIND, to, { ...request.data, task, assignedAt: now });
  else recordStart(fleet, acct);

  for (const old of fleet.cloudRequests.filter(entry => entry.data.assignedAt && entry.data.assignedAt < now - CLOUD_REQUEST_KEEP_HOURS * SECONDS_PER_HOUR)) {
    api('DELETE', `repos/${repo()}/issues/comments/${old.comment.id}`, { repeat: REPEAT.safe });
  }
}

const HOLD_RELEASE_OPTION = 'release';

function commandHold(options) {
  const label = required(options, 'account');
  if (!ACCOUNT_LABEL_PATTERN.test(label)) fail(`the account label must be ${ACCOUNT_LABEL_LENGTH} lowercase hex digits`);
  const fleet = readFleet();
  const existing = fleet.holds.find(entry => entry.key === label);

  if (options[HOLD_RELEASE_OPTION] === 'yes') {
    if (existing) api('DELETE', `repos/${repo()}/issues/comments/${existing.comment.id}`, { repeat: REPEAT.safe });
    console.log(`account ${accountTitle(fleet.names, label)} is no longer held`);
    return;
  }

  const until = Date.parse(required(options, 'until')) / 1000;
  if (!Number.isFinite(until) || until <= nowSeconds()) fail('--until must be a future ISO time, e.g. 2026-12-12T05:00Z');
  const reason = required(options, 'reason');
  upsertComment(fleet.issue, existing?.comment, HOLD_KIND, label, { until, reason, at: Math.round(nowSeconds()) });
  console.log(`account ${accountTitle(fleet.names, label)} takes no work until ${new Date(until * 1000).toISOString()}: ${reason}`);
}

// Every word that would tie public text to the fleet: session ids, machines, account labels and names. The fleet repository's
// owner is left out, since the public issues are assigned to that login anyway, and so is a term too short to name anything
// by itself (a machine called `vm`), which would refuse ordinary compiler prose.
const MIN_PRIVATE_TERM_LENGTH = 4;

function privateTerms(fleet = readFleet()) {
  const owner = repo().split('/')[0];
  const beats = [...fleet.heartbeats, ...fleet.retiredBeats].map(entry => entry.data);
  const terms = [
    ...beats.flatMap(row => [row.id, row.machine, row.account]),
    ...fleet.finished.map(entry => entry.key),
    ...fleet.retired,
    ...fleet.names.keys(),
    ...fleet.names.values(),
    hostname(),
  ];
  return [...new Set(terms.filter(term => typeof term === 'string' && term.length >= MIN_PRIVATE_TERM_LENGTH && term !== ORCHESTRATOR_ID))]
    .filter(term => term.toLowerCase() !== owner.toLowerCase())
    .sort();
}

function commandPrivateTerms() {
  console.log(JSON.stringify(privateTerms()));
}

const STATUS_SCRIPT = join(dirname(FLEET_SCRIPT), '..', 'roadmap', 'status.mjs');
const ASSIGN_TRAILER = join(dirname(FLEET_SCRIPT), 'assign-trailer.md');
const PROCESSES = ['land', 'plan-and-land'];
const CLOUD_PROMPT = id => `Join the Maxon fleet as a worker with the id ${id}: run \`/fleet-worker ${id}\`, follow the fleet-worker skill, send READY to the orchestrator, and start only on its ASSIGN.`;

function setRoadmapStatus(number, status) {
  const result = spawnSync(process.execPath, [STATUS_SCRIPT, String(number), status], { encoding: 'utf8' });
  if (result.status !== 0) throw new Error(`status.mjs ${number} ${status}: ${(result.stderr || result.stdout).trim()}`);
}

// The fleet's claim on a public issue is its assignee and its Roadmap status; `@me` is the fleet repository's owner.
function claimIssue(number) {
  gh(['issue', 'edit', String(number), '-R', PUBLIC_REPO, '--add-assignee', '@me'], { repeat: REPEAT.safe });
  setRoadmapStatus(number, STATUS.inProgress);
}

function unclaimIssue(number) {
  gh(['issue', 'edit', String(number), '-R', PUBLIC_REPO, '--remove-assignee', '@me'], { repeat: REPEAT.safe });
  setRoadmapStatus(number, STATUS.ready);
}

function taskIssueNumbers(tasks = openIssues(LABELS.task)) {
  return new Set(tasks.flatMap(publicIssuesOf));
}

const DEFAULT_NEXT_SHOWN = 10;

function commandNext(options) {
  const taken = taskIssueNumbers();
  const shown = Number(options.limit ?? DEFAULT_NEXT_SHOWN);
  const ready = assignableIssues().filter(issue => !taken.has(issue.number)).slice(0, shown);
  if (ready.length === 0) {
    console.log('no Roadmap issue is ready to assign');
    return;
  }
  for (const issue of ready) {
    const labels = issue.labels.nodes.map(label => label.name).join(',');
    const blocking = issue.blocking.nodes.filter(link => link.state === 'OPEN').length;
    console.log(`#${issue.number} ${issue.priority} [${labels}]${issue.milestone ? ` ${issue.milestone.title}` : ''}${blocking ? ` unblocks ${blocking}` : ''} ${issue.title}`);
  }
}

function cloudNote(id, acct) {
  return CLOUD_ID_PATTERN.test(id)
    ? `\n\n**Cloud:** heartbeat with \`--account ${acct}\` (a cloud session cannot name its own account). Never force-push: to replace your branch, delete it and push again under the same name. Heartbeat while you work.`
    : '';
}

// What needs judgment arrives in --body-file (the goal, area, rulings, the open tasks it meets, scope and report); the rest of the
// assign-task skill's steps are done here, in its order, and every check runs before the first write.
function commandAssign(options) {
  const to = required(options, 'to');
  const goal = required(options, 'goal');
  const process = options.process ?? PROCESSES[0];
  if (!PROCESSES.includes(process)) fail(`--process is one of ${PROCESSES.join(', ')}`);
  const numbers = required(options, 'issue').split(',').map(Number);
  if (numbers.some(number => !Number.isInteger(number) || number <= 0)) fail('--issue takes public issue numbers, comma-separated');
  const body = readFileSync(required(options, 'body-file'), 'utf8').trim();
  if (/^Owner:/m.test(body)) fail('the body file starts after the Owner line, which assign writes');

  const fleet = readFleet();
  const tasks = openIssues(LABELS.task);
  requireFreeWorker(to, tasks);
  requireUnclaimed(numbers, tasks);
  for (const number of numbers) {
    const issue = roadmapIssue(number);
    if (!issue) fail(`maxon#${number} is not an open issue on the Roadmap; only Roadmap work is assigned`);
    if (isClassWork(issue)) fail(`maxon#${number} is a class plan or one of its stages: those are the maintainer's, never the fleet's`);
    if (awaitsApproval(issue)) fail(`maxon#${number} carries ${NEEDS_APPROVAL_LABEL}: its ruling waits on the maintainer, who removes the label to approve it`);
    const others = issue.assignees.nodes.map(node => node.login).filter(login => login.toLowerCase() !== repo().split('/')[0].toLowerCase());
    if (others.length > 0) fail(`maxon#${number} is assigned to ${others.join(', ')}; never assign one someone else holds`);
  }
  const acct = recipient(to, options, fleet);
  requireBudgetRoom(to, { ...options, account: acct });

  // The task issue goes first: the wake's stale-claim check reverts an issue In progress that no open task names.
  const references = numbers.map(number => `maxon#${number}`).join(', ');
  const owner = `Owner: ${to} (${fleet.names.get(acct) ?? acct})`;
  const taskBody = `${owner}\n\n${body}${cloudNote(to, acct)}`;
  const task = api('POST', `repos/${repo()}/issues`, { repeat: REPEAT.once, body: { title: `${to}: ${goal} (${references})`, body: taskBody, labels: [LABELS.task] } });
  for (const number of numbers) claimIssue(number);

  const trailer = readFileSync(ASSIGN_TRAILER, 'utf8').trim().replaceAll('{task}', String(task.number));
  const message = `${ASSIGN_KIND} ${task.number} /${process} maxon-lang/maxon#${numbers[0]} — ${goal}\n\n${taskBody}\n\n${trailer}`;
  const sent = postMessage(ORCHESTRATOR_ID, to, message);
  recordAssignStart(fleet, to, acct, task.number);
  console.log(`task ${task.number} opened for ${to}: ${task.html_url}; ${references} claimed; ASSIGN ${sent.id} sent`);
}

function nextCloudId(fleet) {
  const ids = [
    ...fleet.heartbeats.map(entry => entry.key),
    ...fleet.retiredBeats.map(entry => entry.key),
    ...fleet.retired,
    ...fleet.finished.map(entry => entry.key),
    ...fleet.clouds.map(entry => entry.key),
    ...openIssues(LABELS.mailbox).map(issue => issue.title.replace(mailboxTitle(''), '')),
  ];
  const used = ids.map(id => CLOUD_ID_PATTERN.exec(id)?.[1]).filter(Boolean).map(Number);
  return `cloud-${Math.max(0, ...used) + 1}`;
}

function recordStart(fleet, acct) {
  upsertComment(fleet.issue, fleet.starts.find(entry => entry.key === acct)?.comment, START_KIND, acct, { at: Math.round(nowSeconds()) });
}

// A cloud session bills the account of the app that starts it: the orchestrator's own on its account, a worker's on any other.
function commandCloud(options) {
  const acct = required(options, 'account');
  if (!ACCOUNT_LABEL_PATTERN.test(acct)) fail(`the account label must be ${ACCOUNT_LABEL_LENGTH} lowercase hex digits`);
  if (acct === accountLabel(PROVIDER.agy)) fail(`account ${acct} runs in the agy CLI, which has no cloud sessions: ask the user to start another session there`);
  const fleet = readFleet();
  const id = nextCloudId(fleet);
  const prompt = CLOUD_PROMPT(id);
  const orchestrator = fleet.heartbeats.find(entry => entry.key === ORCHESTRATOR_ID)?.data.account;
  const record = by => {
    api('POST', `repos/${repo()}/issues/${fleet.issue.number}/comments`, { repeat: REPEAT.once, body: { body: jsonBody(CLOUD_KIND, id, { account: acct, by, at: Math.round(nowSeconds()) }) } });
    recordStart(fleet, acct);
  };

  if (acct === orchestrator) {
    record(ORCHESTRATOR_ID);
    console.log(`start ${id} yourself: a one-time cloud scheduled task (the schedule skill) run now, environment "${CLOUD_ENVIRONMENT}", repository ${PUBLIC_REPO}, branch ${MAIN_BRANCH}, prompt:\n${prompt}`);
    return;
  }

  const starter = heartbeatRows(fleet).find(row => row.account === acct && row.id !== ORCHESTRATOR_ID && liveness(row) !== LIVENESS.silent && !CLOUD_ID_PATTERN.test(row.id));
  if (!starter) fail(`no live session on account ${accountTitle(fleet.names, acct)} can start a cloud worker; ask the user to start a session there`);
  const keep = starter.task ? ` Keep working on task ${starter.task} yourself.` : '';
  const request = `REQUEST${starter.task ? ` ${starter.task}` : ''} start one cloud agent on your account (${fleet.names.get(acct) ?? acct}) as a new fleet worker.${keep}\n\n- Start it with a one-time cloud scheduled task (the schedule skill) that runs now, never a start_session card: the user does not approve each worker.\n- Launch it in the "${CLOUD_ENVIRONMENT}" environment, on ${PUBLIC_REPO}, from ${MAIN_BRANCH}.\n- Its prompt: "${prompt}"\n- Reply with one line: the cloud session's name or link, or why you couldn't start it.`;
  postMessage(ORCHESTRATOR_ID, starter.id, request);
  record(starter.id);
  console.log(`asked ${starter.id} to start ${id} on account ${accountTitle(fleet.names, acct)}; assign it on its READY`);
}

function commandInbox(options) {
  printMessages(unread(required(options, 'as')));
}

function commandAck(options, given) {
  const id = required(options, 'as');
  const ids = given.flatMap(arg => String(arg).split(ACK_SEPARATOR)).filter(Boolean);
  if (ids.length === 0) fail('ack needs the ids of the messages read');
  const boxes = mailboxes(id);
  const own = new Set(boxes.flatMap(box => mailboxComments(box)).map(comment => String(comment.id)));
  const foreign = ids.filter(comment => !own.has(comment));
  if (foreign.length > 0) fail(`ack: ${foreign.join(', ')} not in ${id}'s mailbox; a sender never acks its own message`);
  for (const comment of ids) api('POST', `repos/${repo()}/issues/comments/${comment}/reactions`, { repeat: REPEAT.safe, body: { content: READ_REACTION } });
  const acked = new Set(ids.map(String));
  for (const box of boxes) advanceWatermark(box, acked);
  console.log(`acknowledged ${ids.length}`);
}

function waitHeartbeat(id, options) {
  const last = readFleet().heartbeats.find(entry => entry.key === id)?.data;
  const model = options.model ?? last?.model;
  if (model === undefined) fail(`wait heartbeats while it waits and needs --model: ${id} has no earlier heartbeat to take it from`);
  return {
    ...options,
    as: id,
    model,
    state: options.state ?? last?.state ?? STATE.idle,
    task: options.task ?? last?.task ?? undefined,
    account: options.account ?? process.env[ACCOUNT_ENV] ?? last?.account,
  };
}

async function commandWait(options) {
  const id = required(options, 'as');
  const max = seconds(options, 'max', Infinity);
  const beat = waitHeartbeat(id, options);

  const messages = await watch(seconds(options, 'interval', DEFAULT_POLL_SECONDS), max, beat, () => {
    const found = unread(id);
    return found.length > 0 ? found : null;
  });

  if (!messages) {
    console.log(`no messages for ${id} within ${max} s`);
    process.exit(WAIT_TIMEOUT_EXIT);
  }

  printMessages(messages);
}

async function commandStep(options) {
  if (options.ack !== undefined) commandAck(options, [options.ack]);
  await commandHeartbeat(options);
  commandInbox(options);
}

async function commandHeartbeat(options) {
  const id = required(options, 'as');
  const state = required(options, 'state');
  if (!STATES.includes(state)) fail(`--state must be one of ${STATES.join(', ')}`);
  if (state === STATE.paused && options.task === undefined) fail('--state paused needs --task: a session paused with no task is idle (--state idle)');
  const model = required(options, 'model');
  const { label, planTier, sampled } = account(options);
  const usage = await usageSample(label, sampled, provider(options));
  const context = contextTokens();
  const data = {
    id,
    account: label,
    planTier,
    model,
    machine: hostname(),
    state,
    task: options.task ?? null,
    at: Math.round(nowSeconds()),
    contextTokens: context,
    usage,
  };
  const { issue, heartbeats, retired } = readFleet();
  if (retired.has(id)) fail(`${id} is retired: end this session; a retired id never heartbeats again`);
  upsertComment(issue, heartbeats.find(entry => entry.key === id)?.comment, RECORD_KIND.heartbeat, id, data);
  const sampleNote = !usage ? ' (no usage sample yet)' : usage.account === label ? '' : ` (its usage sample is account ${usage.account}'s)`;
  console.log(`heartbeat ${id} ${state} on account ${label}${sampleNote}${context === null ? ' (no context size)' : ''}`);
}

function ageMinutes(at) {
  return (nowSeconds() - at) / 60;
}

function heartbeatRows(fleet) {
  return fleet.heartbeats
    .map(entry => entry.data)
    .sort((a, b) => a.account.localeCompare(b.account) || a.id.localeCompare(b.id));
}

function liveness(row) {
  const age = ageMinutes(row.at);
  // A paused session has stopped on the budget's word and sends no heartbeat until RESUME.
  if (row.state === STATE.paused) return LIVENESS.waiting;
  if (row.task != null && age >= SILENT_HEARTBEAT_MINUTES) return LIVENESS.silent;
  if (row.state !== STATE.working) return LIVENESS.waiting;
  return age < LIVE_HEARTBEAT_MINUTES ? LIVENESS.live : LIVENESS.stale;
}

function contextFigure(row) {
  return row.contextTokens == null ? UNKNOWN_FIGURE : `${Math.round(row.contextTokens / TOKENS_PER_THOUSAND)}k`;
}

function accountTitle(names, label) {
  return names.has(label) ? `${names.get(label)} (${label})` : label;
}

function commandName(options) {
  const label = required(options, 'account');
  if (!ACCOUNT_LABEL_PATTERN.test(label)) fail(`the account label must be ${ACCOUNT_LABEL_LENGTH} lowercase hex digits`);
  const name = required(options, 'name');
  const issue = fleetIssue();
  const existing = comments(issue).find(comment => comment.body.startsWith(marker(ACCOUNT_NAME_KIND, label)));
  upsertComment(issue, existing, ACCOUNT_NAME_KIND, label, { name });
  console.log(`account ${label} is named ${name}`);
}

function commandStatus() {
  const fleet = readFleet();

  for (const row of heartbeatRows(fleet)) {
    console.log(`${row.account}  ${(fleet.names.get(row.account) ?? '').padEnd(ACCOUNT_NAME_WIDTH)} ${row.id.padEnd(24)} ${row.state.padEnd(8)} ${String(row.model).padEnd(18)} ${row.machine.padEnd(16)} ${liveness(row)} ${Math.round(ageMinutes(row.at))}m  ctx ${contextFigure(row).padEnd(6)} ${row.task ?? ''}`);
  }
}

function budgetPlan(fleet = readFleet(), leftOutTask = null) {
  const openTasks = openIssues(LABELS.task).filter(task => task.number !== leftOutTask).map(task => ({ number: task.number, title: task.title }));
  const { plan, changed } = planBudget(budgetInput({ pick: fleet.pick, names: fleet.names, openTasks, now: nowSeconds() }));
  for (const { account, comment, history } of changed) upsertComment(fleet.issue, comment, RECORD_KIND.history, account, history);
  return plan;
}

function commandBudget() {
  console.log(JSON.stringify(budgetPlan(), null, 2));
}

const MAIN_REMOTE = 'origin';
const MAIN_BRANCH = 'main';
const FINISHED_KIND = 'finished';
// A reaped cloud worker's id is never reused, and its session may still post one last heartbeat after
// the reap: the marker keeps that id off every reader and refuses its heartbeats.
const RETIRED_KIND = RECORD_KIND.retired;
// The user's ruling that an account takes no work until a time.
const HOLD_KIND = RECORD_KIND.hold;
// A cloud worker requested and not yet heard from, with the account it will bill.
const CLOUD_KIND = RECORD_KIND.cloud;
// The fleet-panel's activity log covers 48 hours; an assigned request is kept as long, so it shows there for its whole window.
const CLOUD_REQUEST_KEEP_HOURS = 48;
const SECONDS_PER_HOUR = 3600;
// The last session started on an account: `budget` allows no further start there until it has a burn rate measured since.
const START_KIND = RECORD_KIND.start;
// What the wake has already done once about a finding (a PING, a PAUSE, a question about a red main), keyed by what it
// acted on, so that a later round or a restarted wake does not do it again.
const NOTICE_KIND = 'notice';

function git(args) {
  const result = spawnSync('git', args, { encoding: 'utf8' });
  if (result.status !== 0) fail(`git ${args.join(' ')}: ${(result.stderr || result.stdout).trim().split('\n')[0]}`);
  return result.stdout.trim();
}

const SHORT_SHA_LENGTH = 9;
const FIXES_PATTERN = /\b(?:fix(?:es|ed)?|close[sd]?|resolve[sd]?)\s+#(\d+)/gi;

// A cloud session pushes only to its own branch: its one commit fast-forwards main, and the branch goes. Origin's fast-forward
// check on main decides who lands; the worker rebases when main has moved.
function branchRefusal(branch) {
  const main = `${MAIN_REMOTE}/${MAIN_BRANCH}`;
  const tip = `${MAIN_REMOTE}/${branch}`;
  git(['fetch', '--quiet', MAIN_REMOTE, MAIN_BRANCH, branch]);
  const ahead = Number(git(['rev-list', '--count', `${main}..${tip}`]));
  if (ahead !== 1) return `${branch} holds ${ahead} commits on ${main}; the worker squashes it to one`;
  if (spawnSync('git', ['merge-base', '--is-ancestor', main, tip]).status !== 0) return `${branch} does not fast-forward ${main}; the worker rebases it`;
  if (git(['rev-list', '--merges', `${main}..${tip}`])) return `${branch} holds a merge commit; the worker rebases it`;
  return null;
}

function landBranch(branch) {
  const refused = branchRefusal(branch);
  if (refused) fail(refused);

  const tip = `${MAIN_REMOTE}/${branch}`;
  const sha = git(['rev-parse', `--short=${SHORT_SHA_LENGTH}`, tip]);
  const pushed = spawnSync('git', ['push', '--quiet', MAIN_REMOTE, `${tip}:refs/heads/${MAIN_BRANCH}`], { encoding: 'utf8' });
  if (pushed.status !== 0) {
    fail(branchRefusal(branch) ?? `push of ${branch} to ${MAIN_BRANCH}: ${(pushed.stderr || pushed.stdout).trim().split('\n')[0]}`);
  }
  git(['push', '--quiet', MAIN_REMOTE, '--delete', branch]);
  return sha;
}

function requireOnMain(given) {
  git(['fetch', '--quiet', MAIN_REMOTE, MAIN_BRANCH]);
  const sha = git(['rev-parse', `--short=${SHORT_SHA_LENGTH}`, `${given}^{commit}`]);
  if (spawnSync('git', ['merge-base', '--is-ancestor', sha, `${MAIN_REMOTE}/${MAIN_BRANCH}`]).status !== 0) fail(`${sha} is not on ${MAIN_REMOTE}/${MAIN_BRANCH}; a DONE names a landed commit, or pass --branch for one to land`);
  return sha;
}

function publicIssueState(number) {
  return JSON.parse(gh(['api', `repos/${PUBLIC_REPO}/issues/${number}`], { repeat: REPEAT.safe })).state;
}

// A DONE, as the orchestrator's table says: the commit is on main, every issue its message fixes is closed, an issue the task
// named and left open goes back to Ready unless another open task names it, the gate time is recorded, waiters are released,
// and a cloud worker, which does one task, is retired.
// One landing of an open task: its commit is put on main (or found there), every issue its message fixes is closed, its gate
// time is recorded, and the task's issue says so. Both a DONE and a landing inside a task go through it.
function landTaskCommit(options) {
  const number = Number(required(options, 'task'));
  const task = get(`repos/${repo()}/issues/${number}`).data;
  if (task.state !== 'open') fail(`task ${number} is not open`);
  if ((options.branch === undefined) === (options.sha === undefined)) fail('give --sha for a commit on main, or --branch for a worker\'s branch to land');
  const owner = taskOwner(task.title);

  const sha = options.branch ? landBranch(options.branch) : requireOnMain(options.sha);
  const fixed = [...git(['log', '-1', '--format=%B', sha]).matchAll(FIXES_PATTERN)].map(match => Number(match[1]));
  for (const issue of fixed.filter(issue => publicIssueState(issue) === 'open')) {
    gh(['issue', 'close', String(issue), '-R', PUBLIC_REPO, '-c', `Fixed by ${sha}.`], { repeat: REPEAT.safe });
    console.log(`maxon#${issue} closed: ${sha} fixes it`);
  }

  if (options['gate-seconds'] !== undefined) {
    const machine = options.machine ?? readFleet().heartbeats.find(entry => entry.key === owner)?.data.machine;
    if (!machine) fail(`${owner} has no heartbeat to name its machine; pass --machine`);
    commandGate({ machine, commit: sha, seconds: options['gate-seconds'] });
  }

  const how = options.branch ? `Landed as ${sha} (${options.branch} fast-forwarded to ${MAIN_BRANCH} and deleted).` : `Landed as ${sha}.`;
  api('POST', `repos/${repo()}/issues/${number}/comments`, { repeat: REPEAT.once, body: { body: how } });
  return { number, task, owner, sha, fixed };
}

// A landing inside a task whose worker cannot push main: the task stays open and its worker carries on.
const UNPRUNED_BRANCHES = new Set([MAIN_BRANCH, 'HEAD']);

// A squashed or rebased landing leaves its branch unmerged in git's eyes, and a cloud session's origin refuses its
// delete: a branch is landed when every commit it holds past main has its subject on main, or when its tip holds the
// tree of a commit on main (a session that cannot delete its branch merges main into it, leaving it equal to main).
function pruneBranches() {
  git(['fetch', '--quiet', '--prune', MAIN_REMOTE]);
  const main = `${MAIN_REMOTE}/${MAIN_BRANCH}`;
  const branches = git(['for-each-ref', `refs/remotes/${MAIN_REMOTE}`, '--format=%(refname:lstrip=3)'])
    .split('\n').filter(branch => branch && !UNPRUNED_BRANCHES.has(branch));
  const ahead = new Map(branches.map(branch => [branch, git(['log', '--format=%ct %s', `${main}..${MAIN_REMOTE}/${branch}`]).split('\n').filter(Boolean)]));
  const oldest = Math.min(...[...ahead.values()].flat().map(line => Number(line.split(' ', 1)[0])));
  const since = Number.isFinite(oldest) ? [`--since=@${oldest - SECONDS_PER_DAY}`] : ['-1'];
  const landed = new Set(git(['log', main, ...since, '--format=%s']).split('\n'));
  const mainTrees = new Set(git(['log', main, ...since, '--format=%T']).split('\n'));

  const gone = [];
  for (const [branch, commits] of ahead) {
    const unlanded = commits.filter(line => !landed.has(line.slice(line.indexOf(' ') + 1)));
    if (unlanded.length === 0 || mainTrees.has(git(['rev-parse', `${MAIN_REMOTE}/${branch}^{tree}`]))) gone.push(branch);
    else console.log(`${branch} kept: ${unlanded.length} of its ${commits.length} commits are not on ${MAIN_BRANCH}`);
  }
  if (gone.length === 0) return;
  git(['push', '--quiet', MAIN_REMOTE, '--delete', ...gone]);
  console.log(`deleted ${gone.length} landed branches: ${gone.join(', ')}`);
}

function commandLand(options) {
  const { number, owner, sha } = landTaskCommit(options);
  console.log(`task ${number} landed ${sha} and stays open${owner ? `: tell ${owner} it landed` : ''}`);
  pruneBranches();
}

function commandDone(options) {
  const { number, task, owner, sha, fixed } = landTaskCommit(options);

  const stillNamed = taskIssueNumbers(openIssues(LABELS.task).filter(issue => issue.number !== number));
  for (const issue of publicIssuesOf(task).filter(issue => !fixed.includes(issue) && !stillNamed.has(issue))) {
    if (publicIssueState(issue) !== 'open') continue;
    unclaimIssue(issue);
    console.log(`maxon#${issue} stays open with work left: back to Ready, unassigned`);
  }

  api('PATCH', `repos/${repo()}/issues/${number}`, { repeat: REPEAT.safe, body: { state: 'closed' } });
  console.log(`task ${number} closed at ${sha}`);
  releaseWaiters(number);

  if (owner && CLOUD_ID_PATTERN.test(owner)) {
    postMessage(ORCHESTRATOR_ID, owner, `RETIRE\n\nTask ${number} landed as ${sha}. A cloud worker does one task: your session ends here.`);
    commandRetire({ id: owner, cloud: 'yes' });
  } else if (owner) {
    console.log(`${owner} is free: fleet.mjs next, then fleet.mjs assign --to ${owner}`);
  }

  pruneBranches();
}

const WAITS_ON_PATTERN = /^Waits on:\s*(.+)$/im;

function waitsOn(issue) {
  const match = WAITS_ON_PATTERN.exec(issue.body ?? '');
  return match ? [...match[1].matchAll(/#(\d+)/g)].map(found => Number(found[1])) : [];
}

function isOpen(number) {
  return get(`repos/${repo()}/issues/${number}`).data.state === 'open';
}

function parkedTasks(closed = null) {
  return openIssues(LABELS.task)
    .filter(issue => waitsOn(issue).length > 0 && (closed === null || waitsOn(issue).includes(closed)))
    .map(issue => ({ issue, owner: taskOwner(issue.title), pending: waitsOn(issue).filter(number => number !== closed && isOpen(number)) }));
}

function taskNumbers(numbers) {
  return numbers.map(number => `#${number}`).join(', ');
}

// The `Waits on:` line becomes `Waited on:`, so a released task is never parked, or released, again.
function releaseTask({ issue: waiter, owner }) {
  if (!owner) return `task ${waiter.number} has nothing open left to wait on, but no owner in its title: tell its worker yourself`;
  postMessage(ORCHESTRATOR_ID, owner, `GO ${waiter.number}\n\nEvery task it waited on is closed. Rebase onto origin/main and carry on.`);
  const body = waiter.body.replace(WAITS_ON_PATTERN, (line, list) => `Waited on: ${list} (released ${new Date().toISOString()})`);
  api('PATCH', `repos/${repo()}/issues/${waiter.number}`, { repeat: REPEAT.safe, body: { body } });
  return `task ${waiter.number}: GO sent to ${owner}`;
}

function releaseWaiters(closedTask) {
  for (const parked of parkedTasks(Number(closedTask))) {
    console.log(parked.pending.length > 0 ? `task ${parked.issue.number} (${parked.owner}) still waits on ${taskNumbers(parked.pending)}` : releaseTask(parked));
  }
}

function parkedLine({ issue, owner, pending }) {
  return `task ${issue.number} (${owner ?? '?'}): waits on ${taskNumbers(pending)}`;
}

function commandWaiting() {
  const parked = parkedTasks();
  if (parked.length === 0) {
    console.log('no task is waiting on another');
    return;
  }
  for (const task of parked) console.log(parkedLine(task));
}

const METRICS_FILE = 'docs/self-compile-times.md';
const METRICS_TABLE_HEAD = '| Date |';
const METRICS_COLUMNS = {
  commit: 'Commit',
  compilerLines: '`maxon-bin/` lines',
  libraryLines: 'Library lines',
  c2: 'C2 ms',
  peak: 'Peak MB',
  host: 'Host',
};
const METRICS_COORDINATOR_HOST = 'coordinator';
const METRICS_DEFAULT_TARGET = 'x64-windows';
const LINES_PER_THOUSAND = 1000;
const MEDIAN_ROWS = 5;
const MIN_MEDIAN_ROWS = 3;
const BASELINE_KIND = 'baseline';
const GATE_KIND = 'gate';
const GATE_ROWS_KEPT = 20;
const DRIFT_OVER = 1.10;
const GATE_OVER = 1.15;

const LANDING_METRICS = [
  { name: 'C2 ms', of: row => row.c2, over: 1.03, landings: 2 },
  { name: 'C2 ms per 1000 lines', of: row => row.c2 / row.lines * LINES_PER_THOUSAND, over: 1.03, landings: 2 },
  { name: 'peak MB', of: row => row.peak, over: 1.05, landings: 1 },
];

const DRIFT_METRICS = [
  { name: 'C2 ms per 1000 lines', of: row => row.c2 / row.lines * LINES_PER_THOUSAND },
  { name: 'peak MB per 1000 lines', of: row => row.peak / row.lines * LINES_PER_THOUSAND },
];

function median(values) {
  const sorted = [...values].sort((a, b) => a - b);
  const middle = Math.floor(sorted.length / 2);
  return sorted.length % 2 === 1 ? sorted[middle] : (sorted[middle - 1] + sorted[middle]) / 2;
}

function percentOver(value, reference) {
  return ((value / reference - 1) * 100).toFixed(1);
}

function metricsHost(cell) {
  if (cell === '') return `${METRICS_COORDINATOR_HOST} ${METRICS_DEFAULT_TARGET}`;
  return cell.includes(' ') ? cell : `${METRICS_COORDINATOR_HOST} ${cell}`;
}

// A table is read only when it holds every column but the library's, so a table of another kind that shares a heading
// (the growth table's Host) is never read as self-compile rows.
function selfCompileColumns(headings) {
  const column = {};
  for (const [name, heading] of Object.entries(METRICS_COLUMNS)) {
    const at = headings.indexOf(heading);
    if (at >= 0) column[name] = at;
  }
  const required = Object.keys(METRICS_COLUMNS).filter(name => name !== 'libraryLines');
  return required.every(name => column[name] !== undefined) ? column : undefined;
}

function selfCompileRows() {
  const file = get(`repos/${PUBLIC_REPO}/contents/${METRICS_FILE}?ref=${MAIN_BRANCH}`).data;
  const lines = Buffer.from(file.content, file.encoding).toString('utf8').split(/\r?\n/);
  const hosts = new Map();
  let column;

  for (const line of lines) {
    if (!line.startsWith('|')) {
      column = undefined;
      continue;
    }
    const cells = line.split('|').slice(1, -1).map(cell => cell.trim());
    if (line.startsWith(METRICS_TABLE_HEAD)) {
      column = selfCompileColumns(cells);
      continue;
    }
    if (column === undefined) continue;

    const cell = name => (column[name] === undefined ? '' : cells[column[name]] ?? '');
    const number = name => (cell(name) === '' ? NaN : Number(cell(name)));
    // Lines compiled count the library: a row from before the library had a column gives no per-line figure, rather
    // than one on a smaller base that would read as a regression against every row after it.
    const row = {
      commit: cell('commit'),
      lines: number('compilerLines') + number('libraryLines'),
      c2: number('c2'),
      peak: number('peak'),
    };
    if (!Number.isFinite(row.c2)) continue;

    const key = metricsHost(cell('host'));
    hosts.set(key, [...(hosts.get(key) ?? []), row]);
  }

  return hosts;
}

function landingFindings(host, rows) {
  const findings = [];
  for (const metric of LANDING_METRICS) {
    const measured = rows.map(row => ({ row, value: metric.of(row) })).filter(entry => Number.isFinite(entry.value));
    const recent = measured.slice(-metric.landings);
    const before = measured.slice(-(metric.landings + MEDIAN_ROWS), -metric.landings).map(entry => entry.value);
    if (recent.length < metric.landings || before.length < MIN_MEDIAN_ROWS) continue;

    const reference = median(before);
    if (!recent.every(entry => entry.value > reference * metric.over)) continue;

    const last = recent[recent.length - 1];
    const span = metric.landings > 1 ? ` on its last ${metric.landings} landings` : '';
    findings.push({
      key: `${host} ${last.row.commit} ${metric.name}`,
      line: `${host}: ${metric.name} is ${last.value.toFixed(1)} at ${last.row.commit}, ${percentOver(last.value, reference)}% over the median ${reference.toFixed(1)}${span}`,
    });
  }
  return findings;
}

function recentMedian(rows, metric) {
  const values = rows.map(metric.of).filter(Number.isFinite).slice(-MEDIAN_ROWS);
  return values.length < MIN_MEDIAN_ROWS ? null : median(values);
}

function driftFindings(host, rows, baseline) {
  const findings = [];
  for (const metric of DRIFT_METRICS) {
    const pinned = baseline.figures[metric.name];
    const current = recentMedian(rows, metric);
    if (pinned === undefined || current === null || current <= pinned * DRIFT_OVER) continue;

    findings.push({
      key: `${host} drift ${metric.name} ${baseline.commit}`,
      line: `${host}: ${metric.name} is ${current.toFixed(2)}, ${percentOver(current, pinned)}% over the ${pinned.toFixed(2)} pinned at ${baseline.commit}`,
    });
  }
  return findings;
}

function gateFindings(fleet) {
  const findings = [];
  for (const { key: machine, data: rows } of fleet.gates) {
    const last = rows[rows.length - 1];
    const before = rows.slice(-(MEDIAN_ROWS + 1), -1).map(row => row.seconds);
    if (before.length < MIN_MEDIAN_ROWS) continue;

    const reference = median(before);
    if (last.seconds <= reference * GATE_OVER) continue;

    findings.push({
      key: `${machine} gate ${last.commit}`,
      line: `${machine}: the landing gate of ${last.commit} worked ${last.seconds} s, ${percentOver(last.seconds, reference)}% over the median ${reference} s`,
    });
  }
  return findings;
}

function metricsFindings(fleet) {
  const findings = gateFindings(fleet);
  for (const [host, rows] of selfCompileRows()) {
    findings.push(...landingFindings(host, rows));
    const baseline = fleet.baselines.find(entry => entry.key === host);
    if (baseline) findings.push(...driftFindings(host, rows, baseline.data));
  }
  return findings;
}

function commandBaseline(options) {
  const fleet = readFleet();
  const hosts = selfCompileRows();
  const chosen = options.host === undefined ? [...hosts.keys()] : [options.host];

  for (const host of chosen) {
    const rows = hosts.get(host);
    if (!rows) fail(`no self-compile row for host "${host}"; the hosts are ${[...hosts.keys()].join(', ')}`);

    const figures = {};
    for (const metric of DRIFT_METRICS) {
      const current = recentMedian(rows, metric);
      if (current !== null) figures[metric.name] = Number(current.toFixed(3));
    }
    if (Object.keys(figures).length === 0) continue;

    const commit = rows[rows.length - 1].commit;
    upsertComment(fleet.issue, fleet.baselines.find(entry => entry.key === host)?.comment, BASELINE_KIND, host, { commit, figures });
    console.log(`baseline of ${host} pinned at ${commit}: ${JSON.stringify(figures)}`);
  }
}

function commandGate(options) {
  const machine = required(options, 'machine');
  const commit = required(options, 'commit');
  required(options, 'seconds');
  const worked = seconds(options, 'seconds', 0);

  const fleet = readFleet();
  const stored = fleet.gates.find(entry => entry.key === machine);
  const rows = [...(stored?.data ?? []).filter(row => row.commit !== commit), { commit, seconds: worked, at: Math.round(nowSeconds()) }].slice(-GATE_ROWS_KEPT);
  upsertComment(fleet.issue, stored?.comment, GATE_KIND, machine, rows);
  console.log(`gate of ${commit} on ${machine}: ${worked} s (${rows.length} recorded)`);
}

const MAIN_VERDICTS_QUERY = `query($owner: String!, $name: String!, $branch: String!, $depth: Int!) {
  repository(owner: $owner, name: $name) {
    ref(qualifiedName: $branch) {
      target { ... on Commit { history(first: $depth) { nodes { oid committedDate messageHeadline status { context(name: "${CI_VERDICT_CONTEXT}") { state targetUrl } } } } } }
    }
  }
}`;

// The commit a self-compile row records lands with its own row commit, which changes no code a lane runs.
const METRICS_ROW_HEADLINE = /^Self compile time of /;

// Main's last decided verdict (docs/COMPILER.md, "Continuous integration"): a commit whose verdict is undecided (pending or
// error, a lane GitHub never gave a runner) is passed over, as the next decided run covers it. The suspects of a red are the
// commits this verdict is the first decided one on, back to the previous decided verdict of either colour: a red that was
// already red was reported when it first was, so only the commits since can have broken it again.
// A red that a red owner's landing follows waits for the verdict on that landing, which may be green. It was never reported,
// so it is no previous verdict: the next red's suspects and failures reach back past it.
function redMain() {
  const [owner, name] = PUBLIC_REPO.split('/');
  const answer = JSON.parse(gh(['api', 'graphql', '-f', `query=${MAIN_VERDICTS_QUERY}`, '-f', `owner=${owner}`, '-f', `name=${name}`,
    '-f', `branch=${MAIN_BRANCH}`, '-F', `depth=${MAIN_COMMITS_SCANNED}`], { repeat: REPEAT.safe }));
  const commits = answer.data.repository.ref.target.history.nodes;
  const verdict = commit => commit.status?.context?.state;
  const decided = index => VERDICTS_DECIDED.includes(verdict(commits[index]));
  const red = commits.findIndex((commit, index) => decided(index));
  if (red < 0 || verdict(commits[red]) !== VERDICT_RED) return [];

  const landings = landingsSince(commits[commits.length - 1].committedDate);
  const fixLanded = (from, to) => commits.slice(from, to)
    .some(commit => landings.some(landing => landing.redOwner && sameCommit(landing.sha, commit.oid)));
  if (fixLanded(0, red)) return [];

  let newer = red;
  let previous = -1;
  for (let index = red + 1; index < commits.length && previous < 0; index++) {
    if (!decided(index)) continue;
    if (verdict(commits[index]) === VERDICT_RED && fixLanded(newer, index)) newer = index;
    else previous = index;
  }

  const afterRed = previous >= 0 && verdict(commits[previous]) === VERDICT_RED;
  const url = commits[red].status.context.targetUrl;
  const sameRed = afterRed && redStillOwned(url, commits[previous].status.context.targetUrl);
  const suspects = sameRed ? [] : commits.slice(red, previous < 0 ? commits.length : previous)
    .filter(commit => !METRICS_ROW_HEADLINE.test(commit.messageHeadline))
    .map(commit => ({ sha: commit.oid.slice(0, SHORT_SHA_LENGTH), at: commit.committedDate }));
  return [{ headSha: commits[red].oid, url, suspects, afterRed, landings }];
}

const RUN_ID_IN_URL = /\/actions\/runs\/(\d+)/;

const GATE_FAILED_STEP = /check failed at: (.+)$/;
// A corpus case is `FAIL  <file>`; a spec case is `LOST <file>.md: <case>: <why>`, named by its file and case.
const GATE_FAILED_CASE = /^(?:FAIL|LOST)\s+([^\s:]+(?:: [^\s:]+)?)/;
const LOG_TIMESTAMP = /^\S+Z /;

// A failure is named by its lane, the gate step that stopped it and each case that step failed, so a step or case
// failing anew inside a lane that was already red is a new failure. A lane's job with no gate step line (setup, a
// workflow step outside the gate) is named by the lane alone.
function failures(runUrl) {
  const id = runUrl?.match(RUN_ID_IN_URL)?.[1];
  if (id === undefined) return null;
  const jobs = gh(['api', '--paginate', `repos/${PUBLIC_REPO}/actions/runs/${id}/jobs?per_page=100`,
    '-q', '.jobs[] | select(.conclusion == "failure") | "\\(.id)\\t\\(.name)"'], { repeat: REPEAT.safe });

  const named = new Set();
  for (const line of jobs.split('\n').filter(Boolean)) {
    const [job, lane] = line.split('\t');
    const log = gh(['api', `repos/${PUBLIC_REPO}/actions/jobs/${job}/logs`], { repeat: REPEAT.safe })
      .split('\n').map(text => text.replace(LOG_TIMESTAMP, '').trimEnd());
    const steps = log.map(text => GATE_FAILED_STEP.exec(text)?.[1]).filter(Boolean);
    if (steps.length === 0) {
      named.add(lane);
      continue;
    }
    for (const step of steps) named.add(`${lane}: ${step}`);
    for (const text of log) {
      const failedCase = GATE_FAILED_CASE.exec(text)?.[1];
      if (failedCase) named.add(`${lane}: ${failedCase}`);
    }
  }
  return named;
}

// While main stays red, every landing lands on a red main, and the next red verdict would name it a suspect of a red it
// did not cause. A red whose failures all failed in the previous red verdict, while a red has an owner (an open ci-red issue,
// or an open fleet task labelled ci-red), is that red, and no landing is named a suspect. A failure seen anew, or a red with
// no owner, names them.
function redStillOwned(runUrl, previousRunUrl) {
  const now = failures(runUrl);
  const before = failures(previousRunUrl);
  if (now === null || before === null || now.size === 0) return false;
  if (![...now].every(failure => before.has(failure))) return false;

  if (openIssues(LABELS.ciRed).some(issue => issue.labels.some(label => label.name === LABELS.task))) return true;
  const open = JSON.parse(gh(['issue', 'list', '-R', PUBLIC_REPO, '--label', LABELS.ciRed, '--state', 'open', '--json', 'number'],
    { repeat: REPEAT.safe }));
  return open.length > 0;
}

// Every landing of a task goes through landTaskCommit, which records on the task's issue the sha main holds, a cherry-picked
// one included. That record, not a worker's message or the commit's author, says whose task put a commit on main.
const LANDING_RECORD = /^Landed as ([0-9a-f]{7,40})\b/;
const SHA_PREFIX_MATCHED = 7;

function sameCommit(a, b) {
  return a.slice(0, SHA_PREFIX_MATCHED) === b.slice(0, SHA_PREFIX_MATCHED);
}

// Each landing recorded since `since`: its sha, its task's owner, and whether that task holds a red on main.
function landingsSince(since) {
  const tasks = apiAll(`repos/${repo()}/issues?labels=${LABELS.task}&state=all&since=${encodeURIComponent(since)}&per_page=100`);
  return tasks.flatMap(task => comments(task, since).flatMap(comment => {
    const sha = LANDING_RECORD.exec(comment.body)?.[1];
    if (!sha) return [];
    return [{ sha, owner: taskOwner(task.title), redOwner: task.labels.some(label => label.name === LABELS.ciRed) }];
  }));
}

function landers(suspects, landings) {
  const byWorker = new Map();
  const unclaimed = [];
  for (const { sha } of suspects) {
    const owner = landings.find(landing => sameCommit(landing.sha, sha))?.owner;
    if (owner) byWorker.set(owner, [...(byWorker.get(owner) ?? []), sha]);
    else unclaimed.push(sha);
  }

  return { byWorker, unclaimed };
}

// `pause` and `hold` leave every worker as it is, so only a pace the orchestrator acts on wakes it.
function budgetAsksAction(pace) {
  return pace.startsWith(PACE.start) || pace.startsWith(STOP_ACTION);
}

const NOTICE_KEY = 'wake';
const NOTICE_KEPT_DAYS = 7;
const SECONDS_PER_DAY = 86400;

// The wake's own record of what it has done, one comment on the fleet issue, kept a week.
function notices(fleet) {
  const entry = fleet.notices.find(candidate => candidate.key === NOTICE_KEY);
  const seen = { ...(entry?.data ?? {}) };
  let comment = entry?.comment;
  return {
    at: key => seen[key] ?? null,
    record(key) {
      const now = Math.round(nowSeconds());
      seen[key] = now;
      for (const [old, at] of Object.entries(seen)) if (at < now - NOTICE_KEPT_DAYS * SECONDS_PER_DAY) delete seen[old];
      comment = upsertComment(fleet.issue, comment, NOTICE_KIND, NOTICE_KEY, seen);
    },
  };
}

// Does `deed` once per key, when the wake may act; the line says what was done, or what would be.
function once(context, key, deed, description) {
  if (!context.act) return `${description} (not done: --dry-run)`;
  if (context.notices.at(key) !== null) return `${description} (done earlier)`;
  deed();
  context.notices.record(key);
  return description;
}

function liveWorkers(fleet) {
  return heartbeatRows(fleet).filter(row => row.id !== ORCHESTRATOR_ID && liveness(row) !== LIVENESS.silent);
}

// No worker is asked: the orchestrator reads the failing job and decides who fixes the red, so two workers never take one red.
function reportRed(run) {
  const red = `${CI_WORKFLOW} is red on ${MAIN_BRANCH} at ${run.headSha}: ${run.url}`;
  if (run.suspects.length === 0) {
    return run.afterRed
      ? `${red}; the same red as the previous verdict (no new code commit, or the same lanes failing while a red has an owner), whose owner already has it`
      : `${red}; no code commit is new since the last green verdict, so a case failed by chance: read the failing job, and give the flaky case an owner as a ci-red (orchestrator.md, \`main-red\`)`;
  }

  const { byWorker, unclaimed } = landers(run.suspects, run.landings);
  const suspects = [
    ...[...byWorker.entries()].map(([id, shas]) => `${shas.join(' ')} by ${id}`),
    ...unclaimed.map(sha => `${sha} by no fleet task`),
  ];
  return `${red}; suspects ${suspects.join(', ')}. Read the failing job, decide whose it is, and give it to the culprit or the worker best placed to fix it, ahead of everything: inside that worker's open task (label the task ci-red, no public issue), or as a ci-red issue (file-issue) when no open task takes it`;
}

// A silent owner keeps its task: a session is often held by a permission dialog only the user can answer, so an unanswered
// PING goes to the user, under a key of its own so that the wake fires again for it.
function silentFinding(context, row) {
  const base = `${row.id} (task ${row.task}, ${row.state}) last heartbeat ${Math.round(ageMinutes(row.at))} min ago`;
  const key = `${row.id}@${row.at}`;
  const pinged = context.notices.at(`ping:${key}`);
  if (pinged === null || !context.act) {
    return { key, line: `${base}; ${once(context, `ping:${key}`, () => postMessage(ORCHESTRATOR_ID, row.id, `PING ${row.task}\n\nNo heartbeat for ${Math.round(ageMinutes(row.at))} minutes: answer with a PROGRESS.`), 'PING sent')}` };
  }
  if (nowSeconds() - pinged < SILENT_HEARTBEAT_MINUTES * 60) return { key, line: `${base}; PING sent, waiting for its answer` };
  return { key: `${key} unanswered`, line: `${base}; its PING went unanswered: PushNotification the user that ${row.id} (task ${row.task}, on ${row.machine}) is silent, maybe held by a permission dialog. Its task stays its own` };
}

function pauseLines(context, entry) {
  const working = liveWorkers(context.fleet).filter(row => row.account === entry.account && row.state === STATE.working && row.task);
  return working.map(row => once(context, `pause:${row.id}:${row.task}:${entry.pace}`,
    () => postMessage(ORCHESTRATOR_ID, row.id, `PAUSE ${row.task} handover\n\nYour account is at its limit (${entry.action}). At your next step boundary, never inside your §8 gates or your push, commit your work to wip/${row.task}, push that branch, and answer with a PROGRESS giving the branch's commit, what is done and what is next.`),
    `PAUSE handover sent to ${row.id} (task ${row.task}): put its PROGRESS on the task issue`));
}

function staleClaimLine(context, issue) {
  const base = `#${issue.number} is claimed (${issue.status}, assigned to ${issue.assignees.nodes.map(node => node.login).join(', ') || 'no one'}) but no open fleet task names it: ${issue.title}`;
  if (isClassWork(issue)) return `${base}; a class plan's, so the maintainer's: left as it is`;
  // The fleet claims under the maintainer's own login, so an assignee alone may be the maintainer's own claim; only the
  // In progress status, which the maintainer's sessions do not set without a task, is the fleet's for certain.
  if (issue.status !== STATUS.inProgress) return `${base}; may be the maintainer's own: if it is the fleet's, run fleet.mjs assign for it (it takes the claim over) or unassign it`;
  return `${base}; ${once(context, `unclaimed:${issue.number}:${Math.round(nowSeconds())}`, () => unclaimIssue(issue.number), 'set back to Ready and unassigned')}`;
}

const WAKE_CHECKS = [
  {
    name: 'message',
    always: true,
    findings: ({ id }) => unread(id).map(message => ({ key: String(message.id), line: formatMessage(message) })),
  },
  {
    name: 'main-red',
    findings: context => redMain().map(run => ({ key: run.headSha, line: reportRed(run) })),
  },
  {
    name: 'silent',
    findings: context => heartbeatRows(context.fleet)
      .filter(row => liveness(row) === LIVENESS.silent)
      .map(row => silentFinding(context, row)),
  },
  {
    name: 'budget',
    findings: context => budgetPlan(context.fleet).filter(entry => budgetAsksAction(entry.pace)).map(entry => ({
      key: `${entry.account} ${entry.step}`,
      line: [`account ${accountTitle(context.fleet.names, entry.account)}: ${entry.action}`, ...(entry.pace.startsWith(STOP_ACTION) ? pauseLines(context, entry) : [])].join('; '),
    })),
  },
  {
    name: 'metrics',
    findings: ({ fleet }) => metricsFindings(fleet),
  },
  {
    name: 'unprioritized',
    findings: () => unprioritizedIssues().map(issue => ({ key: String(issue.number), line: `#${issue.number} ${issue.title}` })),
  },
  {
    name: 'stale-claim',
    findings: context => {
      const named = taskIssueNumbers();
      return claimedIssues(repo().split('/')[0])
        .filter(issue => !named.has(issue.number))
        .map(issue => ({ key: String(issue.number), line: staleClaimLine(context, issue) }));
    },
  },
  {
    name: 'release',
    findings: context => parkedTasks()
      .filter(task => task.pending.length === 0)
      .map(task => ({ key: String(task.issue.number), line: context.act ? releaseTask(task) : `task ${task.issue.number} (${task.owner}): nothing open left to wait on (not released: --dry-run)` })),
  },
];

// A check whose gh calls still fail after their retries answers with its error and the others go on; one that needs the fleet
// fails with the fleet's read, made once a round. Only the orchestrator's wake acts on what it finds.
async function evaluateChecks(id, act) {
  const fleet = await ghOutcome(readFleet);
  let recorded = null;
  const context = {
    id,
    act: act && id === ORCHESTRATOR_ID,
    get fleet() {
      if (fleet.error) throw fleet.error;
      return fleet.value;
    },
    get notices() {
      recorded ??= notices(context.fleet);
      return recorded;
    },
  };
  const results = [];
  for (const check of WAKE_CHECKS) {
    const { value, error } = await ghOutcome(() => check.findings(context));
    results.push({ check, findings: value ?? [], error });
  }
  return results;
}

// A failing check is reported when it starts failing and when it answers again. A check's findings are baselined at its
// first answer, so one that failed in the first round does not fire on what was already standing.
function wakeRound(results, memory) {
  for (const { check, error } of results) {
    if (error && !memory.failing.has(check)) console.error(`wake: the ${check.name} check failed, and the others go on: ${error.message}`);
    if (!error && memory.failing.has(check)) console.error(`wake: the ${check.name} check answers again`);
    if (error) memory.failing.set(check, error);
    else memory.failing.delete(check);
  }

  const answered = results.filter(result => !result.error);
  for (const { check, findings } of answered) {
    if (!memory.baseline.has(check)) memory.baseline.set(check, new Set(findings.map(finding => finding.key)));
  }
  const select = isNew => answered.map(({ check, findings }) => ({
    check,
    findings: findings.filter(finding => (check.always || !memory.baseline.get(check).has(finding.key)) === isNew),
  }));
  return { news: select(true), standing: select(false) };
}

function printFailing(failing) {
  if (failing.size === 0) return;
  console.log('--- failing');
  for (const [check, error] of failing) console.log(`${check.name}: ${error.message}`);
}

function printFindings(title, results) {
  const shown = results.filter(result => result.findings.length > 0);
  if (shown.length === 0) return;
  console.log(`--- ${title}`);
  for (const { check, findings } of shown) {
    for (const finding of findings) console.log(`${check.name}: ${finding.line}`);
  }
}

async function commandWake(options) {
  const id = required(options, 'as');
  const max = seconds(options, 'max', Infinity);
  const beat = { ...options, state: STATE.working };
  const memory = { baseline: new Map(), failing: new Map() };
  let standing = [];

  const fired = await watch(seconds(options, 'interval', DEFAULT_POLL_SECONDS), max, beat, async () => {
    const round = wakeRound(await evaluateChecks(id, options[DRY_RUN_OPTION] !== true), memory);
    standing = round.standing;
    return round.news.some(result => result.findings.length > 0) ? round.news : null;
  });

  if (!fired) {
    console.log(`wake: no check fired within ${max} s`);
    printFindings('standing', standing);
    printFailing(memory.failing);
    process.exit(WAIT_TIMEOUT_EXIT);
  }

  console.log(`wake: ${fired.filter(result => result.findings.length > 0).map(result => result.check.name).join(', ')}`);
  printFindings('fired', fired);
  printFindings('standing', standing);
  printFailing(memory.failing);
}

// A worker's start, which its heartbeat holds until retire deletes it; the finished and retired records keep it, so the
// panel's activity log still shows when and where the worker started.
function startOf(beat) {
  return beat ? { at: Math.round(Date.parse(beat.comment.created_at) / 1000), machine: beat.data.machine ?? null, account: beat.data.account ?? null } : null;
}

// A retired worker's open task would keep it on the panel, which names a task's owner from its title, and keep its public
// issue claimed. The task closes as moved, and the issue goes back to Ready: the next worker resumes from the task's
// handover and its `wip/<task>` branch, under a task of its own.
function releaseTasksOf(id) {
  for (const task of openIssues(LABELS.task).filter(candidate => taskOwner(candidate.title) === id)) {
    api('POST', `repos/${repo()}/issues/${task.number}/comments`, {
      repeat: REPEAT.once,
      body: { body: `Moved: ${id} is retired. The next worker resumes from this task's handover and \`wip/${task.number}\`, if pushed, under a task of its own.` },
    });
    api('PATCH', `repos/${repo()}/issues/${task.number}`, { repeat: REPEAT.safe, body: { state: 'closed', state_reason: 'not_planned' } });
    console.log(`task ${task.number} closed as moved`);
    for (const issue of publicIssuesOf(task).filter(number => publicIssueState(number) === 'open')) {
      unclaimIssue(issue);
      console.log(`maxon#${issue} back to Ready, unassigned`);
    }
  }
}

// A cloud worker is reaped here, so the panel offers it no reap; its session stays in the cloud until the user archives it.
function commandRetire(options) {
  const id = required(options, 'id');
  const archived = options.archived === 'yes';
  const cloud = options.cloud === 'yes';
  const { issue, heartbeats, retiredBeats, retired, finished } = readFleet();
  const beat = heartbeats.find(entry => entry.key === id);

  if (cloud) {
    for (const marker of finished.filter(entry => entry.key === id)) {
      api('DELETE', `repos/${repo()}/issues/comments/${marker.comment.id}`, { repeat: REPEAT.safe });
    }
    for (const stale of retiredBeats.filter(entry => entry.key === id)) {
      api('DELETE', `repos/${repo()}/issues/comments/${stale.comment.id}`, { repeat: REPEAT.safe });
    }
    const marker = finished.find(entry => entry.key === id);
    if (!retired.has(id)) {
      const data = { id, at: Math.round(nowSeconds()), started: startOf(beat) ?? marker?.data.started ?? null, finishedAt: marker?.data.at ?? null };
      api('POST', `repos/${repo()}/issues/${issue.number}/comments`, { repeat: REPEAT.once, body: { body: jsonBody(RETIRED_KIND, id, data) } });
    }
  } else if (!archived) {
    const data = {
      id,
      account: beat?.data.account ?? options.account ?? null,
      task: options.task ?? beat?.data.task ?? null,
      place: beat?.data.machine ?? options.place ?? null,
      at: Math.round(nowSeconds()),
      started: startOf(beat),
    };
    api('POST', `repos/${repo()}/issues/${issue.number}/comments`, { repeat: REPEAT.once, body: { body: jsonBody(FINISHED_KIND, id, data) } });
  }

  if (beat) api('DELETE', `repos/${repo()}/issues/comments/${beat.comment.id}`, { repeat: REPEAT.safe });
  for (const mailbox of mailboxes(id)) {
    api('PATCH', `repos/${repo()}/issues/${mailbox.number}`, { repeat: REPEAT.safe, body: { state: 'closed' } });
  }
  console.log(`retired ${id}${cloud ? ' (a cloud session, reaped)' : archived ? ' (archived itself)' : '; finished marker posted for the panel'}`);
  releaseTasksOf(id);
}

const COMMANDS = {
  done: commandDone,
  land: commandLand,
  prune: pruneBranches,
  waiting: commandWaiting,
  retire: commandRetire,
  init: commandInit,
  send: commandSend,
  inbox: commandInbox,
  ack: commandAck,
  wait: commandWait,
  step: commandStep,
  wake: commandWake,
  heartbeat: commandHeartbeat,
  status: commandStatus,
  name: commandName,
  budget: commandBudget,
  baseline: commandBaseline,
  gate: commandGate,
  poll: commandPoll,
  'install-poller': commandInstallPoller,
  hold: commandHold,
  'private-terms': commandPrivateTerms,
  next: commandNext,
  assign: commandAssign,
  cloud: commandCloud,
};

const [name, ...rest] = process.argv.slice(2);
const command = COMMANDS[name];
if (!command) fail(`usage: fleet.mjs <${Object.keys(COMMANDS).join('|')}> [--as <id>] …`);
const { options, positional } = parseArgs(rest);
await command(options, positional);
