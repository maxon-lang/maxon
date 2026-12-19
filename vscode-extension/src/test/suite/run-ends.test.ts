import * as assert from 'assert';
import * as fs from 'fs';
import * as path from 'path';
import { CompilerOutcome, DefaultGraces, runCompiler } from '../../compilerProcess';
import { HeldDeadline } from '../heldDeadline';
import { pinnedCompiler, until } from './fakeServers';
import { stageProject } from './fixtures';

const PidFileName = 'sleeper.pid';
const SleepingTestName = 'sleeps until it is ended';
const NamedDeadlineMs = 90_000;
const PidWaitMs = 120_000;
const GoneWaitMs = 30_000;
const DumpHeader = 'maxon: SIGQUIT: runtime state';
const DumpFooter = 'maxon: SIGQUIT: end of runtime state';
const SleepMs = 600_000;

function isRunning(pid: number): boolean {
	try {
		process.kill(pid, 0);
		return true;
	} catch (error) {
		if ((error as NodeJS.ErrnoException).code === 'ESRCH') return false;
		throw error;
	}
}

function writtenPid(file: string): number | undefined {
	const text = fs.existsSync(file) ? fs.readFileSync(file, 'utf8').trim() : '';
	return /^\d+$/.test(text) ? Number(text) : undefined;
}

/** A run that has outlived its deadline is ended as the extension ends it, by the compiler itself, which takes the test's program with it. */
suite('A run past its deadline', () => {
	test('has the compiler\'s dump in its reason, and its test program gone', async function () {
		this.timeout(PidWaitMs + GoneWaitMs + 60_000);

		const compiler = await pinnedCompiler();
		const root = stageProject('run-ends-at-its-deadline', {});
		const pidFile = path.join(root, PidFileName).replace(/\\/g, '/');
		fs.writeFileSync(path.join(root, 'sleeper.maxtest'), [
			`test '${SleepingTestName}'`,
			`\ttry File.writeText(try FilePath.from("${pidFile}") otherwise panic("no path"), content: "{Process.id()}") otherwise panic("could not write the process id")`,
			`\tsleep(${SleepMs})`,
			`end '${SleepingTestName}'`,
			''
		].join('\n'));

		const deadline = new HeldDeadline();
		const running: Promise<CompilerOutcome> = runCompiler(
			{ compiler, args: ['test', root, '--json'], cwd: root, deadlineMs: NamedDeadlineMs },
			{ ...DefaultGraces, deadlineClock: deadline.clock }
		);

		const sleeper = await until('the test to write its process id', PidWaitMs, () => writtenPid(pidFile));
		deadline.pass();
		const outcome = await running;

		assert.strictEqual(outcome.kind, 'unfinished', JSON.stringify(outcome));
		if (outcome.kind !== 'unfinished') return;

		assert.ok(outcome.reason.includes(`did not finish within 90 s, and was ended; the dump of its runtime's state:\n${DumpHeader}`), outcome.reason);
		assert.ok(outcome.reason.includes(DumpFooter), outcome.reason);
		await until(`the test's program ${sleeper} to be gone`, GoneWaitMs, () => isRunning(sleeper) ? undefined : true);
	});
});
