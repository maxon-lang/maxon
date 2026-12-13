import { spawn } from 'child_process';
import { endProcessTree, messageOf } from './processes';

/**
 * A wait on a process ends only once its standard output and error close, which a process it started can hold open long after
 * it exited; past this grace after the exit, the run fails naming that.
 */
export const OutputHeldGraceMs = 5_000;

/** How long an end at the deadline waits for the compiler, asked for the dump of its runtime's state, to write it, as `maxon test` waits for a program. */
export const DumpGraceMs = 500;

/** Past this, a listing is ended and the folder it lists shows why. */
export const ListingDeadlineMs = 180_000;

// Pinned by the runtime's dump (CLI_REFERENCE, "SIGQUIT dumps the runtime's state").
const DumpHeader = 'maxon: SIGQUIT: runtime state';
const DumpFooter = 'maxon: SIGQUIT: end of runtime state';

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
	| { kind: 'cancelled'; }
	/** The command did not finish, and reason says what it was left waiting on. */
	| { kind: 'unfinished'; reason: string; stdout: string; stderr: string; };

export type CompilerExit = Extract<CompilerOutcome, { kind: 'exited'; }>;

export interface Cancellation {
	readonly isCancellationRequested: boolean;
	onCancellationRequested(listener: () => void): { dispose(): void; };
}

export interface CompilerCommand {
	compiler: string;
	args: string[];
	cwd: string;
	token?: Cancellation;
	/** Past this, the command's process tree is ended, its dump asked for first, and it fails as unfinished. */
	deadlineMs?: number;
	/** Each line of stderr as it arrives, for a run's output. */
	onStderrLine?: (line: string) => void;
	/** Each line of stdout as it arrives, for a run's output. */
	onStdoutLine?: (line: string) => void;
}

/** Calls fire once ms have passed, unless the clear it gives back is called first. */
export type DeadlineClock = (ms: number, fire: () => void) => () => void;

export interface CompilerGraces {
	outputHeldMs: number;
	dumpMs: number;
	deadlineClock: DeadlineClock;
}

function wallClock(ms: number, fire: () => void): () => void {
	const timer = setTimeout(fire, ms);
	return () => clearTimeout(timer);
}

export const DefaultGraces: CompilerGraces = { outputHeldMs: OutputHeldGraceMs, dumpMs: DumpGraceMs, deadlineClock: wallClock };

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

type Ending =
	| { kind: 'cancelled'; }
	| { kind: 'deadline'; deadlineMs: number; };

export function runCompiler(command: CompilerCommand, graces: CompilerGraces = DefaultGraces): Promise<CompilerOutcome> {
	const { compiler, args, cwd, token, deadlineMs } = command;
	if (token?.isCancellationRequested) return Promise.resolve({ kind: 'cancelled' });

	return new Promise(resolve => {
		// On Linux and macOS the compiler leads a process group of its own, which its end takes whole.
		const child = spawn(compiler, args, { cwd, detached: process.platform !== 'win32' });
		const described = `${compiler} ${args.join(' ')} (process ${child.pid})`;
		let stdout = '';
		let stderr = '';
		let settled = false;
		let closed = false;
		let ending: Ending | undefined;
		let endFailure: string | undefined;
		let treeEnded = false;
		let clearDeadline = () => { };
		let held: NodeJS.Timeout | undefined;
		const rootExited = new Promise<void>(exited => child.once('exit', () => exited()));

		const settle = (outcome: CompilerOutcome) => {
			if (settled) return;
			settled = true;
			cancellation?.dispose();
			clearDeadline();
			clearTimeout(held);
			resolve(outcome);
		};

		const endedOutcome = (end: Ending): CompilerOutcome => {
			if (end.kind === 'cancelled') return { kind: 'cancelled' };

			const { dump, rest } = splitDump(stderr);
			const answered = dump !== undefined
				? `; the dump of its runtime's state:\n${dump}`
				: `; it wrote no dump of its runtime's state within ${seconds(graces.dumpMs)}`;
			const failed = endFailure !== undefined ? `; ending its process tree failed: ${endFailure}` : '';
			return { kind: 'unfinished', reason: `${described} did not finish within ${seconds(end.deadlineMs)}, and was ended${answered}${failed}`, stdout, stderr: rest };
		};

		// The streams are let go of, as no close will come to end them.
		const abandon = (outcome: CompilerOutcome) => {
			settle(outcome);
			child.stdout.destroy();
			child.stderr.destroy();
		};

		// An ended run is answered once its tree is ended and its output has closed, or a grace after that when a process outside
		// the tree holds the output.
		const end = (next: Ending) => {
			if (ending !== undefined || settled || child.pid === undefined) return;
			ending = next;
			clearDeadline();
			clearTimeout(held);
			endProcessTree(child.pid, { askDump: next.kind === 'deadline', dumpGraceMs: graces.dumpMs, rootExited })
				.catch(error => { endFailure = messageOf(error); })
				.then(() => {
					treeEnded = true;
					if (closed) {
						settle(endedOutcome(next));
						return;
					}
					held = setTimeout(() => abandon(endedOutcome(next)), graces.outputHeldMs);
				});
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

		if (deadlineMs !== undefined) {
			clearDeadline = graces.deadlineClock(deadlineMs, () => end({ kind: 'deadline', deadlineMs }));
		}

		child.on('error', err => {
			if (ending === undefined) settle({ kind: 'failedToStart', error: err.message });
		});
		child.on('exit', (code, signal) => {
			if (settled || ending !== undefined) return;
			const exited = code !== null ? `exited with code ${code}` : `was ended by ${signal}`;
			held = setTimeout(() => abandon({ kind: 'unfinished', reason: `${described} ${exited}, but its standard output and error were still open ${seconds(graces.outputHeldMs)} later: a process it started holds them`, stdout, stderr }), graces.outputHeldMs);
		});
		child.on('close', code => {
			closed = true;
			if (ending === undefined) {
				settle({ kind: 'exited', code, stdout, stderr });
				return;
			}
			if (treeEnded) settle(endedOutcome(ending));
		});
	});
}
