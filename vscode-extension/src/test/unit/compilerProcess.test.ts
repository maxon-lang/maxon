import * as assert from 'assert';
import { spawn, spawnSync } from 'child_process';
import * as os from 'os';
import { CompilerOutcome, debugAdapterStart, ExitOnStdinEofFlag, languageServerStart, runCompiler, splitDump, WindowsDumpAskScript } from '../../compilerProcess';
import {
	ArmedLine,
	AskedLine,
	DumpFooter,
	DumpHeader,
	DumpLine,
	fakeCompilerSource,
	FakeBehaviour,
	gracesWith,
	GrandchildPrefix,
	InputEndedLine,
	launchWithoutFlag,
	UnendedLine
} from '../fakeCompiler';
import { HeldDeadline } from '../heldDeadline';

const Node = process.execPath;
const ShortGraceMs = 300;
const ShortDumpGraceMs = 300;
const ShortEndMs = 300;
// The order's wait, which only a child that ignores the order uses up.
const LongEndMs = 20_000;
const LateDumpMs = 700;
const NamedDeadlineMs = 90_000;
// An end that asks on Windows starts PowerShell.
const AskTestTimeoutMs = 120_000;
const GonePollMs = 50;
const GoneBoundMs = 10_000;
// The ps states of a process that has ended but is still listed: a zombie, and on macOS one whose exit is under way (E).
const EndedStates = /[ZE]/;

// The grandchild inherits the child's standard output and error and outlives it, as a process a test starts and nobody ends.
const LeavesAHolderSource = [
	"const { spawn } = require('child_process');",
	"const holder = spawn(process.execPath, ['-e', 'setTimeout(() => {}, 60000)'], { stdio: 'inherit', detached: true });",
	'console.log(holder.pid);',
	'holder.unref();'
].join('\n');

function endHolder(stdout: string): void {
	const pid = Number(stdout.trim().split('\n')[0]);
	assert.ok(Number.isInteger(pid) && pid > 0, `the child named no holder: '${stdout}'`);
	process.kill(pid);
}

// A killed orphan is listed while its exit runs and then as a zombie until its new parent, init or launchd, reaps it: it has
// ended, though a probe of its id still answers. Windows keeps no zombie, and its end waits for each process to be gone.
function stillRunning(pid: number): string | undefined {
	if (process.platform === 'win32') {
		try {
			process.kill(pid, 0);
			return 'running';
		} catch (error) {
			if ((error as NodeJS.ErrnoException).code === 'ESRCH') return undefined;
			throw error;
		}
	}

	const listed = spawnSync('ps', ['-o', 'stat=,ppid=', '-p', String(pid)], { encoding: 'utf8' });
	const [state, parent] = listed.stdout.trim().split(/\s+/);
	if (state === undefined || state === '' || EndedStates.test(state)) return undefined;
	return `state ${state}, parent ${parent}`;
}

async function goneWithin(pid: number): Promise<string | undefined> {
	const started = Date.now();
	let running = stillRunning(pid);
	while (running !== undefined && Date.now() - started < GoneBoundMs) {
		await new Promise(resolve => setTimeout(resolve, GonePollMs));
		running = stillRunning(pid);
	}

	return running;
}

/** The reason past the command it names, whose arguments are the fake's own source. */
function afterCommand(reason: string): string {
	return reason.slice(reason.search(/\(process \d+\)/));
}

function grandchildOf(lines: string[]): number {
	const line = lines.find(one => one.startsWith(GrandchildPrefix));
	assert.ok(line, `the child named no grandchild: ${JSON.stringify(lines)}`);
	return Number(line.slice(GrandchildPrefix.length));
}

function unfinished(outcome: CompilerOutcome): Extract<CompilerOutcome, { kind: 'unfinished'; }> {
	assert.strictEqual(outcome.kind, 'unfinished', JSON.stringify(outcome));
	return outcome as Extract<CompilerOutcome, { kind: 'unfinished'; }>;
}

interface FakeRun {
	outcome: CompilerOutcome;
	lines: string[];
}

/** Runs a fake compiler, and passes its deadline by hand once it has said its armed line. */
async function runFakeAtDeadline(behaviour: FakeBehaviour, bounds: { dumpMs?: number; endMs?: number; }): Promise<FakeRun> {
	const deadline = new HeldDeadline();
	const lines: string[] = [];
	const outcome = await runCompiler({
		compiler: Node,
		args: ['-e', fakeCompilerSource(behaviour)],
		cwd: os.tmpdir(),
		deadlineMs: NamedDeadlineMs,
		onStdoutLine: line => {
			lines.push(line);
			if (line === ArmedLine) deadline.pass();
		}
	}, gracesWith(deadline, { outputHeldMs: ShortGraceMs, dumpMs: bounds.dumpMs ?? ShortDumpGraceMs, endMs: bounds.endMs }));

	return { outcome, lines };
}

suite('runCompiler', () => {
	test('a command that exits is answered with its code and what it printed', async () => {
		const outcome = await runCompiler({ compiler: Node, args: ['-e', "console.log('listed')"], cwd: os.tmpdir() }, gracesWith(new HeldDeadline()));

		assert.deepStrictEqual(outcome, { kind: 'exited', code: 0, stdout: 'listed\n', stderr: '' });
	});

	test('a command that exits while a process it started holds its output fails naming that, after the grace', async () => {
		const outcome = await runCompiler({ compiler: Node, args: ['-e', LeavesAHolderSource], cwd: os.tmpdir() }, gracesWith(new HeldDeadline(), { outputHeldMs: ShortGraceMs }));

		assert.strictEqual(outcome.kind, 'unfinished', JSON.stringify(outcome));
		endHolder(unfinished(outcome).stdout);
		assert.match(unfinished(outcome).reason, /\(process \d+\) exited with code 0, but its standard output and error were still open 0\.3 s later: a process it started holds them$/);
	});

	test('every start gives the child the flag before its command word', async () => {
		const started: string[][] = [];
		await runCompiler({ compiler: Node, args: ['-e', 'process.exit(0)'], cwd: os.tmpdir() }, gracesWith(new HeldDeadline(), {}, launchWithoutFlag(started)));

		assert.deepStrictEqual(started, [[ExitOnStdinEofFlag, '-e', 'process.exit(0)']]);
		assert.deepStrictEqual(languageServerStart('maxon'), { command: 'maxon', args: [ExitOnStdinEofFlag, 'lsp'] });
		assert.deepStrictEqual(debugAdapterStart('maxon'), { command: 'maxon', args: [ExitOnStdinEofFlag, 'dap'] });
	});

	test('a command asked for its dump at its deadline has the dump in the reason, and not in what it printed', async function () {
		this.timeout(AskTestTimeoutMs);
		const { outcome, lines } = await runFakeAtDeadline({ dumpAfterMs: 0 }, { endMs: LongEndMs });

		assert.ok(lines.includes(AskedLine), JSON.stringify(lines));
		assert.ok(
			unfinished(outcome).reason.endsWith(`did not finish within 90 s, and was ended; the dump of its runtime's state:\n${DumpHeader}\n${DumpLine}\n${DumpFooter}`),
			unfinished(outcome).reason
		);
		assert.strictEqual(unfinished(outcome).stderr.includes(DumpHeader), false, unfinished(outcome).stderr);
	});

	test('a command that ignores the ask and obeys the end of its input is ended by it, and so is the grandchild it ends', async function () {
		this.timeout(AskTestTimeoutMs);
		const { outcome, lines } = await runFakeAtDeadline({ exitsOnInputEndWith: 130, grandchild: true }, { endMs: LongEndMs });

		const reason = unfinished(outcome).reason;
		assert.match(reason, /\(process \d+\) did not finish within 90 s, and was ended; it wrote no dump of its runtime's state/);
		assert.strictEqual(afterCommand(reason).includes(DumpHeader), false, reason);
		assert.strictEqual(afterCommand(reason).includes('was killed'), false, reason);
		assert.ok(lines.includes(InputEndedLine), JSON.stringify(lines));
		assert.strictEqual(await goneWithin(grandchildOf(lines)), undefined, 'the grandchild outlived the end of its parent\'s input');
	});

	test('a command that ignores both the ask and the end of its input is killed, and the reason says so', async function () {
		this.timeout(AskTestTimeoutMs);
		const { outcome, lines } = await runFakeAtDeadline({ grandchild: false }, { endMs: ShortEndMs });

		const reason = unfinished(outcome).reason;
		assert.ok(lines.includes(AskedLine), `the child was not asked: ${JSON.stringify(lines)}`);
		assert.match(reason, /\(process \d+\) did not finish within 90 s, and was ended; it wrote no dump of its runtime's state; it did not exit within 0\.3 s of the close of its input, and was killed$/);
	});

	test('a command that writes its dump after the grace has the dump in the reason', async function () {
		this.timeout(AskTestTimeoutMs);
		const { outcome } = await runFakeAtDeadline({ dumpAfterMs: LateDumpMs }, { dumpMs: ShortDumpGraceMs, endMs: LongEndMs });

		const reason = unfinished(outcome).reason;
		assert.ok(reason.endsWith(`; the dump of its runtime's state:\n${DumpHeader}\n${DumpLine}\n${DumpFooter}`), reason);
		assert.strictEqual(afterCommand(reason).includes('was killed'), false, reason);
	});

	test('a command that exits with 7 after the order says a program it ran could not be ended, with what it wrote', async function () {
		this.timeout(AskTestTimeoutMs);
		const { outcome } = await runFakeAtDeadline({ exitsOnInputEndWith: 7 }, { endMs: LongEndMs });

		const unended = unfinished(outcome);
		assert.match(unended.reason, new RegExp(`; it exited with code 7, so a program it ran could not be ended:\\n${UnendedLine}$`), unended.reason);
		assert.strictEqual(unended.stderr, '', 'what the child wrote is in the reason, not in its error as well');
	});

	test('a cancelled command sees the end of its input, and is never asked for its dump', async function () {
		this.timeout(AskTestTimeoutMs);
		const listeners: (() => void)[] = [];
		const lines: string[] = [];
		let cancelled = false;
		const token = {
			get isCancellationRequested() { return cancelled; },
			onCancellationRequested(listener: () => void) {
				listeners.push(listener);
				return { dispose: () => { } };
			}
		};
		const outcome = await runCompiler({
			compiler: Node,
			args: ['-e', fakeCompilerSource({ exitsOnInputEndWith: 130 })],
			cwd: os.tmpdir(),
			token,
			onStdoutLine: line => {
				lines.push(line);
				if (line !== ArmedLine) return;

				cancelled = true;
				for (const listener of listeners) listener();
			}
		}, gracesWith(new HeldDeadline(), { endMs: LongEndMs }));

		assert.deepStrictEqual(outcome, { kind: 'cancelled' });
		assert.deepStrictEqual(lines, [ArmedLine, InputEndedLine]);
	});

	test('a cancelled command that exits with 7 is answered as cancelled, naming what it could not end', async function () {
		this.timeout(AskTestTimeoutMs);
		const listeners: (() => void)[] = [];
		const token = {
			isCancellationRequested: false,
			onCancellationRequested(listener: () => void) {
				listeners.push(listener);
				return { dispose: () => { } };
			}
		};
		const outcome = await runCompiler({
			compiler: Node,
			args: ['-e', fakeCompilerSource({ exitsOnInputEndWith: 7 })],
			cwd: os.tmpdir(),
			token,
			onStdoutLine: line => {
				if (line === ArmedLine) for (const listener of listeners) listener();
			}
		}, gracesWith(new HeldDeadline(), { endMs: LongEndMs }));

		assert.deepStrictEqual(outcome, { kind: 'cancelled', unended: `it exited with code 7, so a program it ran could not be ended:\n${UnendedLine}` });
	});

	test('a command that exits before the end of its input reaches it is no failure', async () => {
		const listeners: (() => void)[] = [];
		const token = {
			isCancellationRequested: false,
			onCancellationRequested(listener: () => void) {
				listeners.push(listener);
				return { dispose: () => { } };
			}
		};
		const outcome = await runCompiler({
			compiler: Node,
			args: ['-e', "console.log('started'); process.exit(0)"],
			cwd: os.tmpdir(),
			token,
			onStdoutLine: () => { for (const listener of listeners) listener(); }
		}, gracesWith(new HeldDeadline(), { endMs: LongEndMs }));

		assert.ok(outcome.kind === 'cancelled' || outcome.kind === 'exited', JSON.stringify(outcome));
	});
});

suite('the ask for the dump on Windows', () => {
	const ReadyLine = 'ready';
	const StartedBeforeMs = 400;

	/** A PowerShell that runs the ask script on the process id it reads from its input, once it has said it is ready. */
	function startAskScript(): { script: ReturnType<typeof spawn>; lines: string[]; errors: string[]; exited: Promise<number | null>; } {
		const command = `[Console]::Out.WriteLine('${ReadyLine}'); $target = [Console]::In.ReadLine(); & { ${WindowsDumpAskScript} } $target`;
		const script = spawn('powershell.exe', ['-NoProfile', '-NonInteractive', '-Command', command], { windowsHide: true });
		const lines: string[] = [];
		const errors: string[] = [];
		script.stdout!.setEncoding('utf8');
		script.stdout!.on('data', (text: string) => lines.push(...text.split(/\r?\n/).filter(line => line !== '')));
		script.stderr!.setEncoding('utf8');
		script.stderr!.on('data', (text: string) => errors.push(text));
		const exited = new Promise<number | null>(resolve => script.once('close', code => resolve(code)));
		return { script, lines, errors, exited };
	}

	async function until(what: string, probe: () => boolean): Promise<void> {
		const started = Date.now();
		while (!probe()) {
			assert.ok(Date.now() - started < AskTestTimeoutMs, `waited for ${what}`);
			await new Promise(resolve => setTimeout(resolve, GonePollMs));
		}
	}

	/** A fake compiler that is asked only by its event, started `before` or after the ask script is running. */
	async function askedBy(startsBeforeScript: boolean): Promise<{ code: number | null; errors: string; asked: boolean; }> {
		const startTarget = async () => {
			const lines: string[] = [];
			const target = spawn(Node, ['-e', fakeCompilerSource({})], { windowsHide: true });
			target.stdout.setEncoding('utf8');
			target.stdout.on('data', (text: string) => lines.push(...text.split(/\r?\n/).filter(line => line !== '')));
			await until('the target to be armed', () => lines.includes(ArmedLine));
			return { target, lines };
		};

		const first = startsBeforeScript ? await startTarget() : undefined;
		const ask = startAskScript();
		await until('the script to be ready', () => ask.lines.includes(ReadyLine));
		await new Promise(resolve => setTimeout(resolve, StartedBeforeMs));
		const { target, lines } = first ?? await startTarget();

		try {
			ask.script.stdin!.write(`${target.pid}\n`);
			const code = await ask.exited;
			await new Promise(resolve => setTimeout(resolve, StartedBeforeMs * 2));
			return { code, errors: ask.errors.join(''), asked: lines.includes(AskedLine) };
		} finally {
			target.kill();
		}
	}

	test('the ask sets the event of a process that started before the script did', async function () {
		if (process.platform !== 'win32') return this.skip();
		this.timeout(AskTestTimeoutMs);

		const answer = await askedBy(true);

		assert.deepStrictEqual({ code: answer.code, asked: answer.asked }, { code: 0, asked: true }, answer.errors);
	});

	test('the ask does not set the event of a process that started after the script did', async function () {
		if (process.platform !== 'win32') return this.skip();
		this.timeout(AskTestTimeoutMs);

		const answer = await askedBy(false);

		assert.strictEqual(answer.asked, false, 'a process that started after the script was asked');
		assert.strictEqual(answer.code, 1, answer.errors);
		assert.match(answer.errors, /started after this script/);
	});

	test('a command with no event to ask is reported with the ask\'s failure, and ended by the order', async function () {
		if (process.platform !== 'win32') return this.skip();
		this.timeout(AskTestTimeoutMs);
		const deadline = new HeldDeadline();
		const outcome = await runCompiler({
			compiler: Node,
			args: ['-e', "process.stdin.resume(); process.stdin.on('end', () => process.exit(130)); console.log('armed'); setInterval(() => {}, 1000)"],
			cwd: os.tmpdir(),
			deadlineMs: NamedDeadlineMs,
			onStdoutLine: line => { if (line === ArmedLine) deadline.pass(); }
		}, gracesWith(deadline, { dumpMs: ShortDumpGraceMs, endMs: LongEndMs }));

		assert.match(unfinished(outcome).reason, /; it wrote no dump of its runtime's state; asking for it failed: process \d+ has no event to ask for a dump: it runs no scheduler\s*$/);
	});
});

suite('splitDump', () => {
	test('the dump is taken out of standard error whole, and the rest kept in order', () => {
		const stderr = `before\n${DumpHeader}\n${DumpLine}\n${DumpFooter}\nafter\n`;

		assert.deepStrictEqual(splitDump(stderr), { dump: `${DumpHeader}\n${DumpLine}\n${DumpFooter}`, rest: 'before\nafter\n' });
	});

	test('a dump cut off before its last line is taken to the end', () => {
		assert.deepStrictEqual(splitDump(`${DumpHeader}\n${DumpLine}\n`), { dump: `${DumpHeader}\n${DumpLine}`, rest: '' });
	});

	test('standard error without a dump is kept as it is', () => {
		assert.deepStrictEqual(splitDump('refused\n'), { dump: undefined, rest: 'refused\n' });
	});
});
