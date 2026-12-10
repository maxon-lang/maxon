#!/usr/bin/env node
import { spawnSync } from 'node:child_process';
import { readFileSync, existsSync, readdirSync, statSync, openSync, readSync, closeSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { homedir, hostname } from 'node:os';
import { dirname, join, relative, resolve, isAbsolute } from 'node:path';
import { fileURLToPath } from 'node:url';
import { unprioritizedIssues } from '../roadmap/unprioritized.mjs';
import { REPEAT, GhError, gh, api, runGh, ghOutcome, sleep } from '../lib/gh.mjs';

const TARGET_PERCENT = 95;
const START_BELOW_PERCENT = 85;
const SESSION_KEY = 'session';
const STATUS_LINE_LIMIT_KINDS = { five_hour: SESSION_KEY, seven_day: 'weekly_all' };
const USAGE_COMMAND = '/usage';
const LIVE_HEARTBEAT_MINUTES = 30;
const SILENT_HEARTBEAT_MINUTES = 60;
const MIN_RATE_SPAN_MINUTES = 20;
const HISTORY_HOURS = 12;
const HISTORY_SPACING_SECONDS = 240;
const SAME_WINDOW_TOLERANCE_SECONDS = 120;
const DEFAULT_POLL_SECONDS = 30;
const WAITING_HEARTBEAT_SECONDS = 600;
const WAIT_TIMEOUT_EXIT = 3;
const ACCOUNT_LABEL_LENGTH = 8;
const SCOPE_SEPARATOR = ':';
const PAUSE_ACTION = 'pause';
const STOP_ACTION = 'stop';
const STOP_PERCENT = 99;
const PACE = { start: 'start', hold: 'hold', pause: 'pause' };
const ACCOUNT_NAME_KIND = 'account';
const ACCOUNT_NAME_WIDTH = 12;
const ORCHESTRATOR_ID = 'orchestrator';
const STATE = { working: 'working', idle: 'idle', paused: 'paused' };
const STATES = Object.values(STATE);
const LIVENESS = { waiting: 'waiting', live: 'live', stale: 'stale', silent: 'silent' };
const LABELS = { mailbox: 'mailbox', task: 'task', fleet: 'fleet' };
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

function repo() {
  if (fleetRepo) return fleetRepo;
  const result = spawnSync('git', ['config', '--global', '--get', FLEET_REPO_CONFIG_KEY], { encoding: 'utf8' });
  const name = result.status === 0 ? result.stdout.trim() : '';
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
  return { issue, heartbeats: pick('heartbeat'), histories: pick('history'), baselines: pick(BASELINE_KIND), gates: pick(GATE_KIND), usages: pick(USAGE_KIND), names };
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
const PROVIDER = { claude: 'claude', agy: 'agy' };
const PROVIDERS = Object.values(PROVIDER);
const AGY_USAGE_COMMAND = 'agy usage --json';
const AGY_PACED_GROUP = 'Gemini Models';
const AGY_WINDOW_KINDS = { weekly: 'weekly_all', '5h': 'session' };
// `agy usage` gives a bucket whose window has not started no reset time, or the epoch's.
const AGY_WINDOW_STARTED_AFTER_MS = Date.UTC(2000, 0, 1);
const ACCOUNT_OPTION_HINT = `pass --account <label> or set ${ACCOUNT_ENV}, the account's label as \`fleet.mjs status\` shows it`;

function accountLabel(orgId) {
  return createHash('sha256').update(orgId).digest('hex').slice(0, ACCOUNT_LABEL_LENGTH);
}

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

function usageAccount(row) {
  return row.usage.account ?? row.account;
}

const USAGE_KIND = 'usage';
const POLL_SOURCE = 'poll';
// Usage windows last five hours or a week, so ten minutes loses nothing the pacing can use. It costs each account ~12 requests
// an hour (a usage and a profile call per poll), against ~30 from the usage widget's own refresh, which reads the same
// endpoint every two minutes. Three polls span the MIN_RATE_SPAN_MINUTES that `budget`'s burn rate needs.
const POLL_INTERVAL_MINUTES = 10;
const POLL_MISSED_TOLERATED = 2;
const POLL_LIVE_MINUTES = POLL_INTERVAL_MINUTES * (POLL_MISSED_TOLERATED + 1);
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
const SECONDS_PER_MINUTE = 60;
const TOKEN_EXPIRY_MARGIN_SECONDS = 60;
const HTTP_REJECTED = [401, 403];
const CREDENTIALS_FILE = '.credentials.json';
const WIDGET_PROVIDER = { claude: 'claude', gemini: 'gemini' };
const WIDGET_ACCOUNTS_FILE = join(homedir(), 'Dev', 'ClaudeUsageWidget', 'accounts.json');
const DEFAULT_LOGIN_DIR = join(homedir(), '.claude');
const REPOSITORY_ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '..', '..');
const FLEET_SCRIPT = fileURLToPath(import.meta.url);
const LEGACY_USAGE_WINDOWS = {
  ...STATUS_LINE_LIMIT_KINDS,
  seven_day_opus: `weekly_scoped${SCOPE_SEPARATOR}Opus`,
  seven_day_sonnet: `weekly_scoped${SCOPE_SEPARATOR}Sonnet`,
};
const SCHEMA_CHANGED_FIX = 'the endpoint changed shape; update `windowLimit` and `usageLimits` in .claude/fleet/fleet.mjs';
const NEVER_REFRESH_REASON = 'this tool never refreshes a token: refresh tokens are single-use, and a second refresher racing the widget and Claude Code can get the login revoked';

class PollError extends Error {
  constructor(message, fix) {
    super(message);
    this.fix = fix;
  }
}

function claudeCommand(dir) {
  return dir === DEFAULT_LOGIN_DIR ? 'claude' : `CLAUDE_CONFIG_DIR=${dir} claude`;
}

function readAccessToken(dir) {
  const path = join(dir, CREDENTIALS_FILE);
  const relogin = `log in again with \`${claudeCommand(dir)} auth login\` (or the usage widget's Re-login account)`;
  if (!existsSync(path)) throw new PollError(`${path} does not exist`, relogin);

  let oauth;
  try {
    oauth = JSON.parse(readFileSync(path, 'utf8')).claudeAiOauth;
  } catch {
    throw new PollError(`${path} is not readable JSON`, 'nothing, when the widget or Claude Code was writing it: the next poll reads it again');
  }
  if (!oauth?.accessToken) throw new PollError(`${path} holds no claudeAiOauth access token`, relogin);

  const secondsLeft = oauth.expiresAt / MS_PER_SECOND - nowSeconds();
  if (secondsLeft < TOKEN_EXPIRY_MARGIN_SECONDS) {
    const when = secondsLeft <= 0 ? `expired ${Math.round(-secondsLeft / SECONDS_PER_MINUTE)} min ago` : 'expires within a minute';
    throw new PollError(`its access token ${when}, so this account's sample is stale`, `keep the usage widget running, or open \`${claudeCommand(dir)}\`, so one of them refreshes ${path}; ${NEVER_REFRESH_REASON}`);
  }
  return oauth.accessToken;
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

// The usage widget's `parse_usage`: `limits` where the response has them, the older named windows for what they do not list.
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
  const rejectedFix = `log in again with \`${claudeCommand(dir)} auth login\` (or the usage widget's Re-login account)`;
  const fromRoot = relative(REPOSITORY_ROOT, resolve(dir));
  if (!fromRoot.startsWith('..') && !isAbsolute(fromRoot)) {
    throw new PollError(`${dir} is inside the repository`, 'keep a login directory outside the checkout, where no commit can pick its credentials up');
  }

  const token = readAccessToken(dir);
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

// The accounts are the usage widget's own list, plus this machine's default login.
function pollTargets(options) {
  const file = options.accounts ?? WIDGET_ACCOUNTS_FILE;
  if (!existsSync(file)) fail(`the usage widget's account list ${file} does not exist; \`poll\` reads its accounts from it`);

  const listed = JSON.parse(readFileSync(file, 'utf8')).accounts;
  if (!Array.isArray(listed)) fail(`${file} has no "accounts" list`);

  const targets = [{ title: 'the default login', dir: DEFAULT_LOGIN_DIR }];
  for (const entry of listed) {
    const kind = entry.provider ?? WIDGET_PROVIDER.claude;
    if (kind === WIDGET_PROVIDER.gemini) targets.push({ title: entry.name, geminiDir: entry.gemini_dir && expandPath(entry.gemini_dir) });
    else if (kind === WIDGET_PROVIDER.claude && entry.config_dir) targets.push({ title: entry.name, dir: expandPath(entry.config_dir) });
    else fail(`${file}: the account ${entry.name} has neither a config_dir nor provider "${WIDGET_PROVIDER.gemini}"`);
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

function recipient(to, options) {
  if (options.account !== undefined && !ACCOUNT_LABEL_PATTERN.test(options.account)) fail(`the account label must be ${ACCOUNT_LABEL_LENGTH} lowercase hex digits`);
  const beat = readFleet().heartbeats.find(entry => entry.key === to)?.data;
  if (options.account === undefined && !beat) fail(`${to} has no heartbeat, so its account's budget is unknown; pass --account <label> for the account it will run on`);
  return options.account ?? beat.account;
}

function requireBudgetRoom(to, options) {
  const acct = recipient(to, options);
  const entry = budgetPlan().find(row => row.account === acct);
  if (!entry || !(entry.action.startsWith(PAUSE_ACTION) || entry.action.startsWith(STOP_ACTION))) return;

  const reason = `account ${acct} reads "${entry.action}"`;
  if (options[OVER_BUDGET_OPTION] === OVER_BUDGET_CONSENT) {
    console.error(`fleet: ${reason}; sending the ASSIGN to ${to} anyway (--${OVER_BUDGET_OPTION} ${OVER_BUDGET_CONSENT})`);
    return;
  }
  const windows = entry.windows.map(window => `${window.key} ${window.used}% (${window.why})`).join('; ');
  fail(`refusing ASSIGN to ${to}: ${reason} (${windows}). Such an account takes no new task; reply PAUSE instead. Only on the user's explicit word, pass --${OVER_BUDGET_OPTION} ${OVER_BUDGET_CONSENT}`);
}

function commandSend(options) {
  const from = required(options, 'as');
  const to = required(options, 'to');
  const text = readFileSync(required(options, 'file'), 'utf8').trim();
  if (text.split(/\s/, 1)[0] === ASSIGN_KIND) requireBudgetRoom(to, options);
  const box = ensureIssue(LABELS.mailbox, mailboxTitle(to));
  const posted = api('POST', `repos/${repo()}/issues/${box.number}/comments`, { repeat: REPEAT.once, body: { body: `FROM ${from}\n\n${text}` } });
  console.log(`sent ${posted.id} to ${to}`);
}

function commandInbox(options) {
  printMessages(unread(required(options, 'as')));
}

function commandAck(options, given) {
  const id = required(options, 'as');
  const ids = given.flatMap(arg => String(arg).split(ACK_SEPARATOR)).filter(Boolean);
  if (ids.length === 0) fail('ack needs the ids of the messages read');
  for (const comment of ids) api('POST', `repos/${repo()}/issues/comments/${comment}/reactions`, { repeat: REPEAT.safe, body: { content: READ_REACTION } });
  const acked = new Set(ids.map(String));
  for (const box of mailboxes(id)) advanceWatermark(box, acked);
  console.log(`acknowledged ${ids.length}`);
}

function waitHeartbeat(id, options) {
  const last = readFleet().heartbeats.find(entry => entry.key === id)?.data;
  const model = options.model ?? last?.model;
  if (model === undefined) fail(`wait heartbeats while it waits and needs --model: ${id} has no earlier heartbeat to take it from`);
  return {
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
  const { issue, heartbeats } = readFleet();
  upsertComment(issue, heartbeats.find(entry => entry.key === id)?.comment, 'heartbeat', id, data);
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

function openLimits(sample, now) {
  return Object.fromEntries((sample?.limits ?? [])
    .filter(limit => limit.resetsAt > now)
    .map(limit => [limit.key, { used: limit.used, resetsAt: limit.resetsAt }]));
}

function burnRate(history, key, current, now) {
  const points = history.filter(point =>
    point.limits?.[key] &&
    Math.abs(point.limits[key].resetsAt - current.resetsAt) < SAME_WINDOW_TOLERANCE_SECONDS &&
    point.at >= now - HISTORY_HOURS * 3600);
  if (points.length < 2) return null;
  const first = points[0];
  const last = points[points.length - 1];
  const spanHours = (last.at - first.at) / 3600;
  if (spanHours * 60 < MIN_RATE_SPAN_MINUTES) return null;
  return (last.limits[key].used - first.limits[key].used) / spanHours;
}

function windowPace(current, rate, now) {
  if (current.used >= TARGET_PERCENT) return { pace: PACE.pause, projected: current.used, why: `at ${current.used}%` };
  if (rate === null) return { pace: PACE.start, projected: null, why: 'burn rate not yet measured' };

  const hoursLeft = (current.resetsAt - now) / 3600;
  const projected = current.used + rate * hoursLeft;
  const why = `${rate.toFixed(2)}%/h, ${hoursLeft.toFixed(1)} h left, ${Math.round(projected)}% at the reset`;

  if (projected > TARGET_PERCENT) return { pace: PACE.pause, projected, why };
  return { pace: projected <= START_BELOW_PERCENT ? PACE.start : PACE.hold, projected, why };
}

function paceAction(pace, working, spent) {
  if (spent) return working > 0 ? `${STOP_ACTION} ${working}` : `${STOP_ACTION} (start nothing)`;
  if (working === 0 || pace === PACE.start) return 'start 1';
  return pace === PACE.hold ? 'hold' : `${PAUSE_ACTION} 1`;
}

function slowest(paces) {
  if (paces.includes(PACE.pause)) return PACE.pause;
  return paces.includes(PACE.hold) ? PACE.hold : PACE.start;
}

function budgetPlan(fleet = readFleet()) {
  const { issue, heartbeats, histories, usages, names } = fleet;
  const now = nowSeconds();
  const rows = heartbeats.map(entry => entry.data);
  const live = rows.filter(row => ageMinutes(row.at) < LIVE_HEARTBEAT_MINUTES);
  const heard = rows.flatMap(row => row.usage ? [row.account, usageAccount(row)] : [row.account]);
  const accounts = [...new Set([...heard, ...usages.map(entry => entry.key), ...histories.map(entry => entry.key), ...names.keys()])].sort();
  const plan = [];

  for (const acct of accounts) {
    const workers = live.filter(row => row.account === acct && row.id !== ORCHESTRATOR_ID);
    const working = workers.filter(row => row.state === STATE.working).length;
    const available = workers.length;
    const polled = usages.find(entry => entry.key === acct)?.data;
    const liveSample = [
      ...live.filter(row => row.usage && usageAccount(row) === acct).map(row => row.usage),
      ...(polled && ageMinutes(polled.at) < POLL_LIVE_MINUTES ? [polled] : []),
    ].sort((a, b) => b.at - a.at)[0] ?? null;

    const stored = histories.find(entry => entry.key === acct);
    const recorded = JSON.stringify(stored?.data ?? []);
    let history = stored?.data ?? [];
    const lastPoint = history[history.length - 1] ?? null;

    const sample = liveSample ?? (lastPoint ? { at: lastPoint.at, limits: Object.entries(lastPoint.limits).map(([key, limit]) => ({ key, ...limit })) } : null);
    const open = Object.entries(openLimits(sample, now));
    const limits = Object.fromEntries(open.filter(([key]) => !key.includes(SCOPE_SEPARATOR)));
    const scoped = open.filter(([key]) => key.includes(SCOPE_SEPARATOR)).map(([key, limit]) => ({ key, used: limit.used }));

    if (liveSample && (history.length === 0 || liveSample.at - history[history.length - 1].at >= HISTORY_SPACING_SECONDS)) {
      history.push({ at: liveSample.at, limits });
    }

    const newest = history[history.length - 1];
    history = history.filter(point => point === newest || point.at >= now - HISTORY_HOURS * 3600);
    if (JSON.stringify(history) !== recorded) upsertComment(issue, stored?.comment, 'history', acct, history);

    const windows = Object.entries(limits).map(([key, current]) => {
      const rate = burnRate(history, key, current, now);
      const paced = windowPace(current, rate, now);
      return {
        key,
        used: current.used,
        resetsAt: new Date(current.resetsAt * 1000).toISOString(),
        rate: rate === null ? null : Number(rate.toFixed(2)),
        projected: paced.projected === null ? null : Math.round(paced.projected),
        why: paced.why,
        pace: paced.pace,
      };
    });

    const paced = !sample ? 'hold (no usage sample)'
      : windows.length === 0 ? 'hold (no open account-wide window)'
        : paceAction(slowest(windows.map(window => window.pace)), working, windows.some(window => window.used >= STOP_PERCENT));
    const sampleAgeMinutes = sample ? Math.round(ageMinutes(sample.at)) : null;
    const action = sample && !liveSample ? `${paced} (last sample ${sampleAgeMinutes} min old)` : paced;

    plan.push({ account: acct, name: names.get(acct) ?? null, working, available, pace: paced, action, hasLiveSample: Boolean(liveSample), sampleSource: liveSample?.source ?? null, sampleAgeMinutes, windows, scoped });
  }

  return plan;
}

function commandBudget() {
  console.log(JSON.stringify(budgetPlan(), null, 2));
}

const MAIN_REMOTE = 'origin';
const MAIN_BRANCH = 'main';
const FINISHED_KIND = 'finished';

function git(args) {
  const result = spawnSync('git', args, { encoding: 'utf8' });
  if (result.status !== 0) fail(`git ${args.join(' ')}: ${(result.stderr || result.stdout).trim().split('\n')[0]}`);
  return result.stdout.trim();
}

function commandLand(options) {
  const task = required(options, 'task');
  const branch = required(options, 'branch');
  const main = `${MAIN_REMOTE}/${MAIN_BRANCH}`;
  const tip = `${MAIN_REMOTE}/${branch}`;
  git(['fetch', '--quiet', MAIN_REMOTE, MAIN_BRANCH, branch]);

  const ahead = Number(git(['rev-list', '--count', `${main}..${tip}`]));
  if (ahead !== 1) fail(`${branch} holds ${ahead} commits on ${main}; the worker squashes it to one`);
  if (spawnSync('git', ['merge-base', '--is-ancestor', main, tip]).status !== 0) fail(`${branch} does not fast-forward ${main}; the worker rebases it`);
  if (git(['rev-list', '--merges', `${main}..${tip}`])) fail(`${branch} holds a merge commit; the worker rebases it`);

  const sha = git(['rev-parse', '--short=9', tip]);
  git(['push', '--quiet', MAIN_REMOTE, `${tip}:refs/heads/${MAIN_BRANCH}`]);
  git(['push', '--quiet', MAIN_REMOTE, '--delete', branch]);
  api('POST', `repos/${repo()}/issues/${task}/comments`, { repeat: REPEAT.once, body: { body: `Landed as ${sha} (${branch} fast-forwarded to ${MAIN_BRANCH} and deleted).` } });
  api('PATCH', `repos/${repo()}/issues/${task}`, { repeat: REPEAT.safe, body: { state: 'closed' } });
  console.log(`landed ${sha}; ${branch} deleted; task ${task} closed`);
  releaseWaiters(task);
}

const WAITS_ON_PATTERN = /^Waits on:\s*(.+)$/im;

function waitsOn(issue) {
  const match = WAITS_ON_PATTERN.exec(issue.body ?? '');
  return match ? [...match[1].matchAll(/#(\d+)/g)].map(found => Number(found[1])) : [];
}

function ownerOf(issue) {
  const colon = issue.title.indexOf(': ');
  return colon > 0 && !issue.title.slice(0, colon).includes(' ') ? issue.title.slice(0, colon) : null;
}

function isOpen(number) {
  return get(`repos/${repo()}/issues/${number}`).data.state === 'open';
}

function parkedTasks(closed = null) {
  return openIssues(LABELS.task)
    .filter(issue => waitsOn(issue).length > 0 && (closed === null || waitsOn(issue).includes(closed)))
    .map(issue => ({ issue, owner: ownerOf(issue), pending: waitsOn(issue).filter(number => number !== closed && isOpen(number)) }));
}

function taskNumbers(numbers) {
  return numbers.map(number => `#${number}`).join(', ');
}

function releaseWaiters(closedTask) {
  const closed = Number(closedTask);
  for (const { issue: waiter, owner, pending } of parkedTasks(closed)) {
    if (pending.length > 0) {
      console.log(`task ${waiter.number} (${owner}) still waits on ${taskNumbers(pending)}`);
      continue;
    }
    const body = `GO ${waiter.number}\n\nEvery task it waited on is closed (the last was task ${closed}). Rebase onto origin/main and carry on.`;
    if (owner) {
      const box = ensureIssue(LABELS.mailbox, mailboxTitle(owner));
      api('POST', `repos/${repo()}/issues/${box.number}/comments`, { repeat: REPEAT.once, body: { body } });
    }
    api('POST', `repos/${repo()}/issues/${waiter.number}/comments`, { repeat: REPEAT.once, body: { body: `Released: task ${closed} closed, nothing left to wait on.` } });
    console.log(`task ${waiter.number}: GO sent to ${owner ?? '(no owner in title; tell it yourself)'}`);
  }
}

function commandRelease(options) {
  releaseWaiters(required(options, 'task'));
}

function parkedLine({ issue, owner, pending }) {
  const state = pending.length === 0 ? 'READY TO RELEASE (nothing open left): run release' : `waits on ${taskNumbers(pending)}`;
  return `task ${issue.number} (${owner ?? '?'}): ${state}`;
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
const METRICS_HOST_HEADING = 'Host';
const METRICS_CELLS_AFTER_STAGE = 10;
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

function selfCompileRows() {
  const file = get(`repos/${PUBLIC_REPO}/contents/${METRICS_FILE}?ref=${MAIN_BRANCH}`).data;
  const lines = Buffer.from(file.content, file.encoding).toString('utf8').split(/\r?\n/);
  const hosts = new Map();
  let hasHost = false;

  for (const line of lines) {
    if (!line.startsWith('|')) {
      hasHost = false;
      continue;
    }
    const cells = line.split('|').slice(1, -1).map(cell => cell.trim());
    if (line.startsWith(METRICS_TABLE_HEAD)) {
      hasHost = cells.includes(METRICS_HOST_HEADING);
      continue;
    }
    if (!hasHost || cells.length < METRICS_CELLS_AFTER_STAGE + 3) continue;

    const [sourceLines, , , c2, , peak, , host] = cells.slice(-METRICS_CELLS_AFTER_STAGE);
    const row = { commit: cells[1], lines: Number(sourceLines), c2: Number(c2), peak: Number(peak) };
    if (!Number.isFinite(row.lines) || !Number.isFinite(row.c2)) continue;

    const key = metricsHost(host);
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
      target { ... on Commit { history(first: $depth) { nodes { oid status { context(name: "${CI_VERDICT_CONTEXT}") { state targetUrl } } } } } }
    }
  }
}`;

// Main's last decided verdict (docs/COMPILER.md, "Continuous integration"): a commit whose verdict is undecided (pending or
// error, a lane GitHub never gave a runner) is passed over, as the next decided run covers it.
function redMain() {
  const [owner, name] = PUBLIC_REPO.split('/');
  const answer = JSON.parse(gh(['api', 'graphql', '-f', `query=${MAIN_VERDICTS_QUERY}`, '-f', `owner=${owner}`, '-f', `name=${name}`,
    '-f', `branch=${MAIN_BRANCH}`, '-F', `depth=${MAIN_COMMITS_SCANNED}`], { repeat: REPEAT.safe }));
  const decided = answer.data.repository.ref.target.history.nodes.find(commit => VERDICTS_DECIDED.includes(commit.status?.context?.state));
  return decided?.status.context.state === VERDICT_RED ? [{ headSha: decided.oid, url: decided.status.context.targetUrl }] : [];
}

// `pause` and `hold` leave every worker as it is, so only a pace the orchestrator acts on wakes it.
function budgetAsksAction(pace) {
  return pace.startsWith(PACE.start) || pace.startsWith(STOP_ACTION);
}

const WAKE_CHECKS = [
  {
    name: 'message',
    always: true,
    findings: ({ id }) => unread(id).map(message => ({ key: String(message.id), line: formatMessage(message) })),
  },
  {
    name: 'main-red',
    findings: () => redMain().map(run => ({ key: run.headSha, line: `${CI_WORKFLOW} is red on ${MAIN_BRANCH} at ${run.headSha}: ${run.url}` })),
  },
  {
    name: 'silent',
    findings: ({ fleet }) => heartbeatRows(fleet)
      .filter(row => liveness(row) === LIVENESS.silent)
      .map(row => ({ key: `${row.id}@${row.at}`, line: `${row.id} (task ${row.task}, ${row.state}) last heartbeat ${Math.round(ageMinutes(row.at))} min ago` })),
  },
  {
    name: 'budget',
    findings: ({ fleet }) => budgetPlan(fleet).filter(entry => budgetAsksAction(entry.pace)).map(entry => ({
      key: `${entry.account} ${entry.pace}`,
      line: `account ${accountTitle(fleet.names, entry.account)}: ${entry.action}`,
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
    name: 'release',
    findings: () => parkedTasks()
      .filter(task => task.pending.length === 0)
      .map(task => ({ key: String(task.issue.number), line: parkedLine(task) })),
  },
];

// A check whose gh calls still fail after their retries answers with its error and the others go on; one that needs the fleet
// fails with the fleet's read, made once a round.
async function evaluateChecks(id) {
  const fleet = await ghOutcome(readFleet);
  const context = {
    id,
    get fleet() {
      if (fleet.error) throw fleet.error;
      return fleet.value;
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
    const round = wakeRound(await evaluateChecks(id), memory);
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

function commandRetire(options) {
  const id = required(options, 'id');
  const archived = options.archived === 'yes';
  const { issue, heartbeats } = readFleet();
  const beat = heartbeats.find(entry => entry.key === id);

  if (!archived) {
    const data = {
      id,
      account: beat?.data.account ?? options.account ?? null,
      task: options.task ?? beat?.data.task ?? null,
      place: beat?.data.machine ?? options.place ?? null,
      at: Math.round(nowSeconds()),
    };
    api('POST', `repos/${repo()}/issues/${issue.number}/comments`, { repeat: REPEAT.once, body: { body: jsonBody(FINISHED_KIND, id, data) } });
  }

  if (beat) api('DELETE', `repos/${repo()}/issues/comments/${beat.comment.id}`, { repeat: REPEAT.safe });
  for (const mailbox of mailboxes(id)) {
    api('PATCH', `repos/${repo()}/issues/${mailbox.number}`, { repeat: REPEAT.safe, body: { state: 'closed' } });
  }
  console.log(`retired ${id}${archived ? ' (archived itself)' : '; finished marker posted for the panel'}`);
}

const COMMANDS = {
  land: commandLand,
  release: commandRelease,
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
};

const [name, ...rest] = process.argv.slice(2);
const command = COMMANDS[name];
if (!command) fail(`usage: fleet.mjs <${Object.keys(COMMANDS).join('|')}> [--as <id>] …`);
const { options, positional } = parseArgs(rest);
await command(options, positional);
