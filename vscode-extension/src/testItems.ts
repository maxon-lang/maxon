import { spawn } from 'child_process';
import * as vscode from 'vscode';

export function childList(item: vscode.TestItem): vscode.TestItem[] {
	const out: vscode.TestItem[] = [];
	item.children.forEach(c => out.push(c));
	return out;
}

/** One line of a child's output in the run log, which wants `\r\n` whatever the child wrote. */
export function appendRunOutput(run: vscode.TestRun, line: string): void {
	run.appendOutput(line.replace(/\r?\n?$/, '') + '\r\n');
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
	| { kind: 'cancelled'; };

export type CompilerExit = Extract<CompilerOutcome, { kind: 'exited'; }>;

export interface CompilerCommand {
	compiler: string;
	args: string[];
	cwd: string;
	token?: vscode.CancellationToken;
	/** Each line of stderr as it arrives, for a run's output. */
	onStderrLine?: (line: string) => void;
	/** Each line of stdout as it arrives, for a run's output. */
	onStdoutLine?: (line: string) => void;
}

/** What the compiler printed, shown to the user as it is: no verdict is read from it. */
export function compilerSaid(outcome: { stdout: string; stderr: string; }): string {
	const said = outcome.stderr.trim() || outcome.stdout.trim();
	return said ? `:\n${said}` : '.';
}

export function runCompiler(command: CompilerCommand): Promise<CompilerOutcome> {
	const { compiler, args, cwd, token } = command;
	if (token?.isCancellationRequested) return Promise.resolve({ kind: 'cancelled' });

	return new Promise(resolve => {
		const child = spawn(compiler, args, { cwd });
		let stdout = '';
		let stderr = '';
		let settled = false;
		const settle = (outcome: CompilerOutcome) => {
			if (settled) return;
			settled = true;
			cancellation?.dispose();
			resolve(outcome);
		};

		const cancellation = token?.onCancellationRequested(() => child.kill());

		pipeLines(child.stdout, line => {
			stdout += line + '\n';
			command.onStdoutLine?.(line);
		});
		pipeLines(child.stderr, line => {
			stderr += line + '\n';
			command.onStderrLine?.(line);
		});

		child.on('error', err => settle({ kind: 'failedToStart', error: err.message }));
		child.on('close', code => settle(token?.isCancellationRequested ? { kind: 'cancelled' } : { kind: 'exited', code, stdout, stderr }));
	});
}
