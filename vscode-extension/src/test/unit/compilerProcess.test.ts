import * as assert from 'assert';
import { spawnSync } from 'child_process';
import * as os from 'os';
import { CompilerGraces, DeadlineClock, DefaultGraces, runCompiler, splitDump } from '../../compilerProcess';

const Node = process.execPath;
const ShortGraceMs = 300;
const ShortDumpGraceMs = 300;
const NamedDeadlineMs = 90_000;
// An end lists the processes, which on Windows starts PowerShell.
const TreeEndTestTimeoutMs = 120_000;
// The ps states of a process that has ended but is still listed: a zombie, and on macOS one whose exit is under way (E).
const EndedStates = /[ZE]/;
const ArmedLine = 'armed';
const DumpHeader = 'maxon: SIGQUIT: runtime state';
const DumpLine = 'live: 1';
const DumpFooter = 'maxon: SIGQUIT: end of runtime state';

// The grandchild inherits the child's standard output and error and outlives it, as a process a test starts and nobody ends.
const LeavesAHolderSource = [
	"const { spawn } = require('child_process');",
	"const holder = spawn(process.execPath, ['-e', 'setTimeout(() => {}, 60000)'], { stdio: 'inherit', detached: true });",
	'console.log(holder.pid);',
	'holder.unref();'
].join('\n');

// The grandchild leads a process group of its own and holds none of the child's output, so only a walk of the tree finds it.
const KeepsAGrandchildSource = [
	"const { spawn } = require('child_process');",
	"const grandchild = spawn(process.execPath, ['-e', 'setInterval(() => {}, 1000)'], { stdio: 'ignore', detached: true, windowsHide: true });",
	"grandchild.on('spawn', () => console.log(grandchild.pid));",
	'setInterval(() => {}, 1000);'
].join('\n');

// A compiler that answers the ask for its dump as the runtime does: SIGQUIT on Linux and macOS, its named event on Windows,
// which a PowerShell child makes and waits on for it. It prints the armed line once the ask can reach it.
const AnswersTheDumpSource = [
	"const { spawn } = require('child_process');",
	`const dump = () => { process.stderr.write(${JSON.stringify(`${DumpHeader}\n${DumpLine}\n${DumpFooter}\n`)}); process.exit(2); };`,
	"if (process.platform === 'win32') {",
	"  const script = `$e = New-Object System.Threading.EventWaitHandle($false, 'ManualReset', 'Local\\\\maxon-dump-${process.pid}'); 'armed'; [void]$e.WaitOne(); 'asked'`;",
	"  const waiter = spawn('powershell.exe', ['-NoProfile', '-NonInteractive', '-Command', script], { stdio: ['ignore', 'pipe', 'inherit'], windowsHide: true });",
	"  waiter.stdout.setEncoding('utf8');",
	`  waiter.stdout.on('data', text => { if (text.includes('${ArmedLine}')) console.log('${ArmedLine}'); if (text.includes('asked')) dump(); });`,
	'} else {',
	"  process.on('SIGQUIT', dump);",
	`  console.log('${ArmedLine}');`,
	'}',
	'setInterval(() => {}, 1000);'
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

/** A deadline the test passes by hand, so the command is at the point the case needs when it does. */
class HeldDeadline {
	private fire: (() => void) | undefined;
	readonly clock: DeadlineClock = (_ms, fire) => {
		this.fire = fire;
		return () => { this.fire = undefined; };
	};

	pass(): void {
		assert.ok(this.fire, 'the command was given no deadline, or its deadline was cleared');
		this.fire();
	}
}

function gracesWith(deadline: HeldDeadline): CompilerGraces {
	return { outputHeldMs: ShortGraceMs, dumpMs: ShortDumpGraceMs, deadlineClock: deadline.clock };
}

suite('runCompiler', () => {
	test('a command that exits is answered with its code and what it printed', async () => {
		const outcome = await runCompiler({ compiler: Node, args: ['-e', "console.log('listed')"], cwd: os.tmpdir() });

		assert.deepStrictEqual(outcome, { kind: 'exited', code: 0, stdout: 'listed\n', stderr: '' });
	});

	test('a command that exits while a process it started holds its output fails naming that, after the grace', async () => {
		const outcome = await runCompiler({ compiler: Node, args: ['-e', LeavesAHolderSource], cwd: os.tmpdir() }, { ...DefaultGraces, outputHeldMs: ShortGraceMs });

		assert.strictEqual(outcome.kind, 'unfinished', JSON.stringify(outcome));
		endHolder(outcome.stdout);
		assert.match(outcome.reason, /\(process \d+\) exited with code 0, but its standard output and error were still open 0\.3 s later: a process it started holds them$/);
	});

	test('a command still running at its deadline is ended with its whole process tree, and fails naming the deadline', async function () {
		this.timeout(TreeEndTestTimeoutMs);
		const deadline = new HeldDeadline();
		let grandchild = 0;
		const outcome = await runCompiler({
			compiler: Node,
			args: ['-e', KeepsAGrandchildSource],
			cwd: os.tmpdir(),
			deadlineMs: NamedDeadlineMs,
			onStdoutLine: line => {
				grandchild = Number(line);
				deadline.pass();
			}
		}, gracesWith(deadline));

		assert.strictEqual(outcome.kind, 'unfinished', JSON.stringify(outcome));
		assert.match(outcome.reason, /\(process \d+\) did not finish within 90 s, and was ended; it wrote no dump of its runtime's state within 0\.3 s$/);
		assert.ok(grandchild > 0, `the child named no grandchild: '${outcome.stdout}'`);
		assert.strictEqual(stillRunning(grandchild), undefined, `the grandchild ${grandchild} outlived the end of the tree`);
	});

	test('a command asked for its dump at its deadline has the dump in the reason, and not in what it printed', async function () {
		this.timeout(TreeEndTestTimeoutMs);
		const deadline = new HeldDeadline();
		const outcome = await runCompiler({
			compiler: Node,
			args: ['-e', AnswersTheDumpSource],
			cwd: os.tmpdir(),
			deadlineMs: NamedDeadlineMs,
			onStdoutLine: line => {
				if (line === ArmedLine) deadline.pass();
			}
		}, gracesWith(deadline));

		assert.strictEqual(outcome.kind, 'unfinished', JSON.stringify(outcome));
		assert.ok(
			outcome.reason.endsWith(`did not finish within 90 s, and was ended; the dump of its runtime's state:\n${DumpHeader}\n${DumpLine}\n${DumpFooter}`),
			outcome.reason
		);
		assert.strictEqual(outcome.stderr.includes(DumpHeader), false, outcome.stderr);
	});

	test('a cancelled command is ended and answered as cancelled', async function () {
		this.timeout(TreeEndTestTimeoutMs);
		const listeners: (() => void)[] = [];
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
			args: ['-e', "console.log('started'); setInterval(() => {}, 1000)"],
			cwd: os.tmpdir(),
			token,
			onStdoutLine: () => {
				cancelled = true;
				for (const listener of listeners) listener();
			}
		});

		assert.deepStrictEqual(outcome, { kind: 'cancelled' });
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
