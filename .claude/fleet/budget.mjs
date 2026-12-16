// The pacing rule of `fleet.mjs budget`, as pure functions of what the fleet issue holds. Importing this file reads and
// writes nothing: the fleet-panel mod imports it from the session's checkout, so it imports only Node's built-ins.

import { createHash } from 'node:crypto';

export const LIMIT_PERCENT = 99;
// The orchestrator's own session spends from the account it runs on, so its workers keep below this there.
export const ORCHESTRATOR_LIMIT_PERCENT = 95;
export const LIVE_HEARTBEAT_MINUTES = 30;
// A worker on an open task heartbeats at its steps, and a step (a gate, a long build) can outlast LIVE_HEARTBEAT_MINUTES; it is
// silent, and pinged, only past this.
export const SILENT_HEARTBEAT_MINUTES = 60;
export const MIN_RATE_SPAN_MINUTES = 20;
export const HISTORY_HOURS = 12;
export const HISTORY_SPACING_SECONDS = 240;
export const SAME_WINDOW_TOLERANCE_SECONDS = 120;
export const SCOPE_SEPARATOR = ':';
export const PAUSE_ACTION = 'pause';
export const STOP_ACTION = 'stop';
export const HELD_ACTION = 'held';
// A cloud session sends READY within minutes of its start; a request older than this has failed, and the step asks again.
const CLOUD_REQUEST_MINUTES = 60;
export const WAIT_ACTION = 'wait';
export const PACE = { start: 'start', wait: WAIT_ACTION, pause: 'pause' };
export const ORCHESTRATOR_ID = 'orchestrator';
export const STATE = { working: 'working', idle: 'idle', paused: 'paused' };

// Usage windows last five hours or a week, so ten minutes loses nothing the pacing can use. It costs each account ~12 requests
// an hour (a usage and a profile call per poll). Three polls span the MIN_RATE_SPAN_MINUTES that `budget`'s burn rate needs.
export const POLL_INTERVAL_MINUTES = 10;
const POLL_MISSED_TOLERATED = 2;
const POLL_LIVE_MINUTES = POLL_INTERVAL_MINUTES * (POLL_MISSED_TOLERATED + 1);

const SECONDS_PER_MINUTE = 60;
const SECONDS_PER_HOUR = 3600;

export function usageAccount(row) {
  return row.usage.account ?? row.account;
}

function openLimits(sample, now) {
  return Object.fromEntries((sample?.limits ?? [])
    .filter(limit => limit.resetsAt > now)
    .map(limit => [limit.key, { used: limit.used, resetsAt: limit.resetsAt }]));
}

// A start adds a session and never lowers the burn, so the rate is the greater of the history's and the one measured since the
// last start. Usage is sampled in whole percents: a since-start span of under an hour often reads no rise at all, and alone it
// would let a start follow a start on an account already burning past its limit. `pending` is a start inside this window's
// samples whose own rate is not measured yet: the rate is then a floor. A start before the window's first sample is not one.
function burnRate(history, key, current, now, startedAt) {
  const points = windowPoints(history, key, current, now);
  const overHistory = rateOf(points, key);
  if (startedAt === null || !points.some(point => point.at < startedAt)) return { rate: overHistory, pending: false };

  const sinceStart = rateOf(points.filter(point => point.at >= startedAt), key);
  if (sinceStart === null) return { rate: overHistory, pending: true };
  return { rate: overHistory === null ? sinceStart : Math.max(sinceStart, overHistory), pending: false };
}

function windowPoints(history, key, current, now) {
  return history.filter(point =>
    point.limits?.[key] &&
    Math.abs(point.limits[key].resetsAt - current.resetsAt) < SAME_WINDOW_TOLERANCE_SECONDS &&
    point.at >= now - HISTORY_HOURS * SECONDS_PER_HOUR);
}

function rateOf(points, key) {
  if (points.length < 2) return null;
  const first = points[0];
  const last = points[points.length - 1];
  const spanHours = (last.at - first.at) / SECONDS_PER_HOUR;
  if (spanHours * 60 < MIN_RATE_SPAN_MINUTES) return null;
  return (last.limits[key].used - first.limits[key].used) / spanHours;
}

// A pending start's rate is a floor: a projection past the limit pauses at once, and one under it waits for the measured rate.
function windowPace(current, { rate, pending }, now, limit, startedAt) {
  if (current.used >= limit) return { pace: PACE.pause, projected: current.used, why: `at ${current.used}%` };
  const unmeasured = `rate since the ${new Date(startedAt * 1000).toISOString().slice(11, 16)}Z start unmeasured`;
  if (rate === null) return pending ? { pace: PACE.wait, projected: null, why: unmeasured } : { pace: PACE.start, projected: null, why: 'rate unmeasured' };

  const hoursLeft = (current.resetsAt - now) / SECONDS_PER_HOUR;
  const projected = current.used + rate * hoursLeft;
  const why = `${rate.toFixed(2)}%/h, ${hoursLeft.toFixed(1)} h left, ${Math.round(projected)}% at the reset`;

  if (projected > limit) return { pace: PACE.pause, projected, why: pending ? `at least ${why}` : why };
  return pending ? { pace: PACE.wait, projected, why: `${why}; ${unmeasured}` } : { pace: PACE.start, projected, why };
}

// Until a window is spent, each account keeps one task running on a real machine, whatever its projection: an idle machine
// session there takes a task even past the limit. A cloud worker is never started for that floor, and never counts toward it.
function paceAction(pace, working, spent, floor) {
  if (spent) return working > 0 ? `${STOP_ACTION} ${working}` : STOP_ACTION;
  if (pace === PACE.wait) return `${WAIT_ACTION}: measuring the last start`;
  return floor || pace === PACE.start ? 'start 1' : `${PAUSE_ACTION} 1`;
}

export const CLOUD_ID_PATTERN = /^cloud-(\d+)$/;

function onMachine(row) {
  return !CLOUD_ID_PATTERN.test(row.id);
}

// A `start` names who takes the task, so the step never rests on the orchestrator remembering it: an idle session there,
// else a cloud worker (`fleet.mjs cloud`, which knows who can start one on the account), else the user. A `localOnly` account
// has no cloud sessions, so only the user can add one there.
function startStep(acct, workers, requested, orchestratorAccount, localOnly) {
  const idle = workers.filter(row => row.state !== STATE.working).map(row => row.id).sort();
  if (idle.length > 0) return `assign ${idle.join(' or ')} (fleet.mjs next, then fleet.mjs assign)`;
  if (requested.length > 0) return `cloud worker ${requested.join(', ')} requested: assign it on its READY`;
  if (localOnly.includes(acct)) return workers.length > 0 ? 'every session is busy, and this account runs no cloud sessions: ask the user to start another' : 'no session runs on this account: ask the user to start one';
  if (workers.length > 0 || acct === orchestratorAccount) return `every session is busy: plan the next task now (fleet.mjs next, then a planner), then run fleet.mjs cloud --account ${acct}`;
  return 'no session runs on this account: ask the user to start one';
}

function slowest(paces) {
  return [PACE.pause, PACE.wait].find(pace => paces.includes(pace)) ?? PACE.start;
}

export const RECORD_KIND = { heartbeat: 'heartbeat', history: 'history', usage: 'usage', hold: 'hold', cloud: 'cloud', start: 'start', retired: 'retired' };
export const PROVIDER = { claude: 'claude', agy: 'agy' };
export const ACCOUNT_LABEL_LENGTH = 8;

export function accountLabel(orgId) {
  return createHash('sha256').update(orgId).digest('hex').slice(0, ACCOUNT_LABEL_LENGTH);
}

// A fleet task issue is titled `<owner>: <goal>`: the owner is the title's first word when a colon closes it.
export function taskOwner(title) {
  const colon = title.indexOf(': ');
  return colon > 0 && !title.slice(0, colon).includes(' ') ? title.slice(0, colon) : null;
}

// The one reading of the fleet issue's records into `planBudget`'s input: `fleet.mjs budget` and the fleet panel both build it
// here, so neither can weigh records the other leaves out. `pick(kind)` gives the `{ key, data }` entries of one record kind;
// `openTasks` the open task issues, each `{ number, title }`.
export function budgetInput({ pick, names, openTasks, now }) {
  const retired = new Set(pick(RECORD_KIND.retired).map(entry => entry.key));
  const open = new Set(openTasks.map(task => String(task.number)));
  const owned = new Map(openTasks.map(task => [taskOwner(task.title), task.number]).filter(([owner]) => owner !== null));
  // The open tasks, not the heartbeats, say who is busy: a worker is busy from its ASSIGN, before it next heartbeats, and a
  // heartbeat sent before its task closed still reads `working`. A paused worker stays paused: the budget stopped it.
  const heartbeats = pick(RECORD_KIND.heartbeat).filter(entry => !retired.has(entry.key)).map(entry => entry.data)
    .map(data => {
      if (data.state === STATE.paused) return data;
      if (owned.has(data.id)) return { ...data, state: STATE.working, task: owned.get(data.id) };
      return data.state === STATE.working && data.task !== undefined && !open.has(String(data.task)) ? { ...data, state: STATE.idle } : data;
    });
  return {
    heartbeats,
    histories: pick(RECORD_KIND.history),
    usages: pick(RECORD_KIND.usage),
    holds: pick(RECORD_KIND.hold),
    clouds: pick(RECORD_KIND.cloud).filter(entry => !entry.data.assignedAt),
    starts: pick(RECORD_KIND.start),
    names,
    localOnly: [accountLabel(PROVIDER.agy)],
    now,
  };
}

// The input is `budgetInput`'s. Returns the plan, one row per account, and the histories whose stored comment now differs,
// for the caller to write if it may. Nothing passed in is modified.
// `holds` are the user's rulings that keep an account off work until a time, and `clouds` the cloud workers requested and not
// yet heard from, both `{ key, data }` entries.
// `starts` holds, per account, the time of the last session started on it (`{ key: account, data: { at } }`).
export function planBudget({ heartbeats, histories, usages, names, now, holds, clouds, starts, localOnly }) {
  const ageMinutes = at => (now - at) / SECONDS_PER_MINUTE;
  const live = heartbeats.filter(row => ageMinutes(row.at) < LIVE_HEARTBEAT_MINUTES);
  // A worker whose last heartbeat carried a task counts until it is silent, whether that task is open or just closed: counting it
  // out at a long step would start a second session beside it, and counting it out after its DONE, before its next heartbeat,
  // would leave the account no session for its floor.
  const counted = heartbeats.filter(row => ageMinutes(row.at) < (row.task != null ? SILENT_HEARTBEAT_MINUTES : LIVE_HEARTBEAT_MINUTES));
  const heard = heartbeats.flatMap(row => row.usage ? [row.account, usageAccount(row)] : [row.account]);
  const orchestratorAccount = heartbeats.filter(row => row.id === ORCHESTRATOR_ID && row.account).sort((a, b) => b.at - a.at)[0]?.account ?? null;
  const accounts = [...new Set([...heard, ...usages.map(entry => entry.key), ...histories.map(entry => entry.key), ...names.keys()])].sort();
  const plan = [];
  const changed = [];

  for (const acct of accounts) {
    const limit = acct === orchestratorAccount ? ORCHESTRATOR_LIMIT_PERCENT : LIMIT_PERCENT;
    const workers = counted.filter(row => row.account === acct && row.id !== ORCHESTRATOR_ID);
    const working = workers.filter(row => row.state === STATE.working).length;
    const available = workers.length;
    const polled = usages.find(entry => entry.key === acct)?.data;
    const liveSample = [
      ...live.filter(row => row.usage && usageAccount(row) === acct).map(row => row.usage),
      ...(polled && ageMinutes(polled.at) < POLL_LIVE_MINUTES ? [polled] : []),
    ].sort((a, b) => b.at - a.at)[0] ?? null;

    const stored = histories.find(entry => entry.key === acct);
    const recorded = JSON.stringify(stored?.data ?? []);
    let history = [...(stored?.data ?? [])];
    const lastPoint = history[history.length - 1] ?? null;

    const sample = liveSample ?? (lastPoint ? { at: lastPoint.at, limits: Object.entries(lastPoint.limits).map(([key, limit]) => ({ key, ...limit })) } : null);
    const open = Object.entries(openLimits(sample, now));
    const limits = Object.fromEntries(open.filter(([key]) => !key.includes(SCOPE_SEPARATOR)));
    const scoped = open.filter(([key]) => key.includes(SCOPE_SEPARATOR)).map(([key, limit]) => ({ key, used: limit.used }));

    if (liveSample && (history.length === 0 || liveSample.at - history[history.length - 1].at >= HISTORY_SPACING_SECONDS)) {
      history.push({ at: liveSample.at, limits });
    }

    const newest = history[history.length - 1];
    history = history.filter(point => point === newest || point.at >= now - HISTORY_HOURS * SECONDS_PER_HOUR);
    if (JSON.stringify(history) !== recorded) changed.push({ account: acct, comment: stored?.comment, history });

    const startedAt = starts.find(entry => entry.key === acct)?.data.at ?? null;
    const windows = Object.entries(limits).map(([key, current]) => {
      const burn = burnRate(history, key, current, now, startedAt);
      const paced = windowPace(current, burn, now, limit, startedAt);
      return {
        key,
        used: current.used,
        resetsAt: new Date(current.resetsAt * 1000).toISOString(),
        rate: burn.rate === null ? null : Number(burn.rate.toFixed(2)),
        projected: paced.projected === null ? null : Math.round(paced.projected),
        why: paced.why,
        pace: paced.pace,
      };
    });

    const held = holds.find(entry => entry.key === acct && entry.data.until > now)?.data;
    const machine = workers.filter(onMachine);
    const floor = !machine.some(row => row.state === STATE.working) && machine.length > 0;
    const requested = clouds
      .filter(entry => entry.data.account === acct && ageMinutes(entry.data.at) < CLOUD_REQUEST_MINUTES && !heartbeats.some(row => row.id === entry.key))
      .map(entry => entry.key);
    const paced = held ? `${HELD_ACTION} until ${new Date(held.until * 1000).toISOString()} (the user's ruling: ${held.reason})`
      : !sample ? 'hold (no usage sample)'
        : windows.length === 0 ? 'hold (no open account-wide window)'
          : paceAction(slowest(windows.map(window => window.pace)), working, windows.some(window => window.used >= limit), floor);
    const sampleAgeMinutes = sample ? Math.round(ageMinutes(sample.at)) : null;
    const stepped = !paced.startsWith(PACE.start) ? paced
      : floor && slowest(windows.map(window => window.pace)) !== PACE.start ? `${paced}: ${startStep(acct, machine, [], orchestratorAccount, localOnly)}`
        : `${paced}: ${startStep(acct, workers, requested, orchestratorAccount, localOnly)}`;
    const action = sample && !liveSample ? `${stepped} (last sample ${sampleAgeMinutes} min old)` : stepped;

    plan.push({ account: acct, name: names.get(acct) ?? null, working, available, limit, pace: paced, step: stepped, action, hasLiveSample: Boolean(liveSample), sampleSource: liveSample?.source ?? null, sampleAgeMinutes, windows, scoped });
  }

  return { plan, changed };
}
