import { ChildProcessWithoutNullStreams, execFile, spawn, SpawnOptionsWithoutStdio } from 'child_process';
import { promisify } from 'util';
import { DapCommand } from './debugModel';

const execFileAsync = promisify(execFile);

/**
 * A wait on a process ends only once its standard output and error close, which a process it started can hold open long after
 * it exited; past this grace after the exit, the run fails naming that.
 */
export const OutputHeldGraceMs = 5_000;

/** How long an end at the deadline waits for the compiler, asked for the dump of its runtime's state, to write it, as `maxon test` waits for a program. */
export const DumpGraceMs = 500;

/** The compiler's end bound for the programs it runs (`treeEndBoundMs`) and its allowance to exit after them (`exitAllowanceMs`). */
export const EndBoundMs = 6_000;

/** Past this, a listing is ended and the folder it lists shows why. */
export const ListingDeadlineMs = 180_000;

/** How long the script that asks a Windows compiler for its dump may take: the first PowerShell of a fresh machine reads its files from a cold disk, and by then the run has failed, so only the dump is lost to a short bound. */
const DumpAskBoundMs = 30_000;

// Pinned by the runtime's dump (CLI_REFERENCE, "SIGQUIT dumps the runtime's state").
const DumpHeader = 'maxon: SIGQUIT: runtime state';
const DumpFooter = 'maxon: SIGQUIT: end of runtime state';

// Pinned by CLI_REFERENCE, "Exit Codes".
const TreeNotEndedExitCode = 7;

/** A child started with it ends every program it runs and exits when its standard input closes (CLI_REFERENCE, "Exit Codes"). */
export const ExitOnStdinEofFlag = '--exit-on-stdin-eof';
export const LanguageServerCommand = 'lsp';

/** The only place a `maxon` child's arguments are made: a start that left the flag out would leave its programs to outlive it. */
export function compilerArguments(args: string[]): string[] {
	return [ExitOnStdinEofFlag, ...args];
}

export interface CompilerStart {
	command: string;
	args: string[];
}

export function languageServerStart(compiler: string): CompilerStart {
	return { command: compiler, args: compilerArguments([LanguageServerCommand]) };
}

export function debugAdapterStart(compiler: string): CompilerStart {
	return { command: compiler, args: compilerArguments([DapCommand]) };
}

export function messageOf(failure: unknown): string {
	return failure instanceof Error ? failure.message : String(failure);
}

function pipeLines(stream: NodeJS.ReadableStream, onLine: (line: string) => void): void {
	let buffer = '';
	stream.setEncoding('utf8');
	stream.on('data', (chunk: string) => {
		// A listing is one line of megabytes, so only the new chunk is searched for its end.
		let nl = chunk.indexOf('\n');
		if (nl === -1) {
			buffer += chunk;
			return;
		}

		let start = 0;
		while (nl !== -1) {
			onLine(buffer + chunk.slice(start, nl));
			buffer = '';
			start = nl + 1;
			nl = chunk.indexOf('\n', start);
		}
		buffer = chunk.slice(start);
	});
	stream.on('end', () => {
		if (buffer.length > 0) onLine(buffer);
	});
}

export type CompilerOutcome =
	| { kind: 'exited'; code: number | null; stdout: string; stderr: string; }
	| { kind: 'failedToStart'; error: string; }
	/** `unended` says what the end of the run's programs left undone, where it left something. */
	| { kind: 'cancelled'; unended?: string; }
	/** The command did not finish, and reason says what it was left waiting on. */
	| { kind: 'unfinished'; reason: string; stdout: string; stderr: string; };

export type CompilerExit = Extract<CompilerOutcome, { kind: 'exited'; }>;

export interface Cancellation {
	readonly isCancellationRequested: boolean;
	onCancellationRequested(listener: () => void): { dispose(): void; };
}

export interface CompilerCommand {
	compiler: string;
	/** The command word and what follows it. */
	args: string[];
	cwd: string;
	token?: Cancellation;
	/** Past this, the command is asked for its dump, then ended by the close of its input, and it fails as unfinished. */
	deadlineMs?: number;
	/** Each line of stderr as it arrives, for a run's output. */
	onStderrLine?: (line: string) => void;
	/** Each line of stdout as it arrives, for a run's output. */
	onStdoutLine?: (line: string) => void;
}

/** Calls fire once ms have passed, unless the clear it gives back is called first. */
export type DeadlineClock = (ms: number, fire: () => void) => () => void;

export type ChildLauncher = (file: string, args: string[], options: SpawnOptionsWithoutStdio) => ChildProcessWithoutNullStreams;

export interface CompilerGraces {
	outputHeldMs: number;
	dumpMs: number;
	endMs: number;
	deadlineClock: DeadlineClock;
	launch: ChildLauncher;
}

function wallClock(ms: number, fire: () => void): () => void {
	const timer = setTimeout(fire, ms);
	return () => clearTimeout(timer);
}

export const DefaultGraces: CompilerGraces = { outputHeldMs: OutputHeldGraceMs, dumpMs: DumpGraceMs, endMs: EndBoundMs, deadlineClock: wallClock, launch: (file, args, options) => spawn(file, args, options) };

/** What the compiler printed, shown to the user as it is: no verdict is read from it. */
export function compilerSaid(outcome: { stdout: string; stderr: string; }): string {
	const said = outcome.stderr.trim() || outcome.stdout.trim();
	return said ? `:\n${said}` : '.';
}

export function seconds(ms: number): string {
	return `${ms / 1000} s`;
}

/** The dump of the runtime's state that standard error holds, and the rest of it. */
export function splitDump(stderr: string): { dump: string | undefined; rest: string; } {
	const lines = stderr.split('\n');
	const first = lines.indexOf(DumpHeader);
	if (first === -1) return { dump: undefined, rest: stderr };

	const footer = lines.indexOf(DumpFooter, first);
	const last = footer === -1 ? lines.length - 1 : footer;
	return {
		dump: lines.slice(first, last + 1).join('\n').trimEnd(),
		rest: [...lines.slice(0, first), ...lines.slice(last + 1)].join('\n')
	};
}

/**
 * The script block that asks the process `$Target` for its dump by setting its event. It holds the process's handle, so the id is
 * that process's while it runs, and asks only a process that started before the script's own process did: an id that another
 * program took meanwhile belongs to a process that started after it.
 */
export const WindowsDumpAskScript = [
	'param([int]$Target)',
	'$self = [System.Diagnostics.Process]::GetCurrentProcess()',
	'try { $process = [System.Diagnostics.Process]::GetProcessById($Target); [void]$process.Handle } catch { [Console]::Error.WriteLine("process $Target is gone"); exit 1 }',
	'if ($process.HasExited) { [Console]::Error.WriteLine("process $Target has exited"); exit 1 }',
	'if ($process.StartTime -ge $self.StartTime) { [Console]::Error.WriteLine("process $Target started after this script, so its id is no longer the compiler\'s"); exit 1 }',
	'$ask = $null',
	'if (-not [System.Threading.EventWaitHandle]::TryOpenExisting(\'Local\\maxon-dump-\' + $Target, [ref]$ask)) { [Console]::Error.WriteLine("process $Target has no event to ask for a dump: it runs no scheduler"); exit 1 }',
	'[void]$ask.Set()',
	'$ask.Dispose()'
].join('\n');

interface ExecFailure extends Error {
	killed?: boolean;
	stderr?: string;
}

async function askWindowsForDump(pid: number): Promise<string | undefined> {
	try {
		await execFileAsync('powershell.exe', ['-NoProfile', '-NonInteractive', '-Command', `& { ${WindowsDumpAskScript} } ${pid}`], { timeout: DumpAskBoundMs, windowsHide: true });
		return undefined;
	} catch (error) {
		const failure = error as ExecFailure;
		if (failure.killed) return `it did not finish within ${seconds(DumpAskBoundMs)}`;
		return failure.stderr?.trim() || failure.message;
	}
}

/** Asks the child alone for the dump of its runtime's state; the failure to ask, where there was one. */
function askForDump(child: ChildProcessWithoutNullStreams): Promise<string | undefined> {
	if (process.platform === 'win32') return askWindowsForDump(child.pid!);

	return Promise.resolve(child.kill('SIGQUIT') ? undefined : 'SIGQUIT could not be sent');
}

type Ending =
	| { kind: 'cancelled'; }
	| { kind: 'deadline'; deadlineMs: number; };

export function runCompiler(command: CompilerCommand, graces: CompilerGraces = DefaultGraces): Promise<CompilerOutcome> {
	const { compiler, args, cwd, token, deadlineMs } = command;
	if (token?.isCancellationRequested) return Promise.resolve({ kind: 'cancelled' });

	return new Promise(resolve => {
		const argv = compilerArguments(args);
		const child = graces.launch(compiler, argv, { cwd });
		const described = `${compiler} ${argv.join(' ')} (process ${child.pid})`;
		let stdout = '';
		let stderr = '';
		let settled = false;
		let ending: Ending | undefined;
		let exit: { code: number | null; signal: NodeJS.Signals | null; } | undefined;
		let ordered = false;
		let killed = false;
		let askFailure: string | undefined;
		let orderFailure: string | undefined;
		let clearDeadline = () => { };
		let held: NodeJS.Timeout | undefined;
		const exited = new Promise<void>(done => child.once('exit', () => done()));

		const settle = (outcome: CompilerOutcome) => {
			if (settled) return;
			settled = true;
			cancellation?.dispose();
			clearDeadline();
			clearTimeout(held);
			resolve(outcome);
		};

		// Whether the child exits within ms, the wait ending at its exit.
		const exitWithin = (ms: number): Promise<boolean> => new Promise(done => {
			const timer = setTimeout(() => done(false), ms);
			void exited.then(() => {
				clearTimeout(timer);
				done(true);
			});
		});

		const unendedOf = (rest: string): string | undefined => {
			const failures: string[] = [];
			if (killed) failures.push(`it did not exit within ${seconds(graces.endMs)} of the close of its input, and was killed`);
			if (ordered && exit?.code === TreeNotEndedExitCode) failures.push(`it exited with code ${TreeNotEndedExitCode}, so a program it ran could not be ended${compilerSaid({ stdout: '', stderr: rest })}`);
			if (orderFailure !== undefined) failures.push(`closing its input failed: ${orderFailure}`);

			return failures.length > 0 ? failures.join('; ') : undefined;
		};

		const endedOutcome = (end: Ending): CompilerOutcome => {
			const { dump, rest } = splitDump(stderr);
			const unended = unendedOf(rest);
			if (end.kind === 'cancelled') return unended === undefined ? { kind: 'cancelled' } : { kind: 'cancelled', unended };

			let reason = `${described} did not finish within ${seconds(end.deadlineMs)}, and was ended`;
			if (dump === undefined) reason += `; it wrote no dump of its runtime's state${askFailure !== undefined ? `; asking for it failed: ${askFailure}` : ''}`;
			if (unended !== undefined) reason += `; ${unended}`;
			if (dump !== undefined) reason += `; the dump of its runtime's state:\n${dump}`;

			const reportedAbove = ordered && exit?.code === TreeNotEndedExitCode;
			return { kind: 'unfinished', reason, stdout, stderr: reportedAbove ? '' : rest };
		};

		// The streams are let go of, as no close will come to end them.
		const abandon = (outcome: CompilerOutcome) => {
			settle(outcome);
			child.stdout.destroy();
			child.stderr.destroy();
			child.stdin.destroy();
		};

		// The one end of a run: the order is the close of the child's input, which ends every program it runs and then itself, and
		// the child that does not exit within its bound is killed, itself alone.
		const giveOrder = async () => {
			ordered = true;
			child.stdin.end();
			if (await exitWithin(graces.endMs)) return;

			killed = true;
			child.kill('SIGKILL');
		};

		// Asked only when the deadline is the reason, and before the order: a compiler that obeys the order leaves no dump.
		const conclude = async (next: Ending) => {
			if (next.kind === 'deadline') {
				askFailure = await askForDump(child);
				if (await exitWithin(graces.dumpMs)) return;
			}

			await giveOrder();
		};

		// An ended run is answered once the child has exited and its output has closed, or a grace after the exit when a process
		// outside it holds the output.
		const end = (next: Ending) => {
			if (ending !== undefined || settled || child.pid === undefined) return;
			ending = next;
			clearDeadline();
			if (exit !== undefined) return;

			conclude(next).catch(error => { orderFailure = messageOf(error); });
		};

		const cancellation = token?.onCancellationRequested(() => end({ kind: 'cancelled' }));

		pipeLines(child.stdout, line => {
			stdout += line + '\n';
			command.onStdoutLine?.(line);
		});
		pipeLines(child.stderr, line => {
			stderr += line + '\n';
			command.onStderrLine?.(line);
		});

		// A child that exited first is no failure.
		child.stdin.on('error', error => {
			if ((error as NodeJS.ErrnoException).code !== 'EPIPE') orderFailure = messageOf(error);
		});

		if (deadlineMs !== undefined) {
			clearDeadline = graces.deadlineClock(deadlineMs, () => end({ kind: 'deadline', deadlineMs }));
		}

		child.on('error', err => {
			if (ending === undefined) settle({ kind: 'failedToStart', error: err.message });
		});
		child.on('exit', (code, signal) => {
			exit = { code, signal };
			if (settled) return;

			held = setTimeout(() => {
				if (ending !== undefined) {
					abandon(endedOutcome(ending));
					return;
				}

				const exited = code !== null ? `exited with code ${code}` : `was ended by ${signal}`;
				abandon({ kind: 'unfinished', reason: `${described} ${exited}, but its standard output and error were still open ${seconds(graces.outputHeldMs)} later: a process it started holds them`, stdout, stderr });
			}, graces.outputHeldMs);
		});
		child.on('close', code => {
			settle(ending === undefined ? { kind: 'exited', code, stdout, stderr } : endedOutcome(ending));
		});
	});
}
