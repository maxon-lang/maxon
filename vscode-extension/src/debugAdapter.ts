import { randomUUID } from 'crypto';
import * as path from 'path';
import * as vscode from 'vscode';
import { NoCompilerMessage, NoDebugAdapterMessage } from './compilerLocator';
import { debugAdapterStart } from './compilerProcess';
import {
	holdsProjectFile,
	isProgramSource,
	MaxonDebugType,
	MaxonTestVerdict,
	MaxonTestVerdictEvent,
	parseMaxonTestVerdict
} from './debugModel';
import { log } from './logger';
import { SessionCompilerSource } from './sessionCompiler';
import { untrustedDebugRefusal } from './workspaceTrust';

export { MaxonDebugType } from './debugModel';

const LaunchRequest = 'launch';
const DebugRunTokenKey = '__maxonDebugRun';

const NoProgramMessage = 'Nothing to debug: open a .maxon file, open a folder that holds a .maxproj file, or set "program" in launch.json.';

export interface DebugTarget {
	name: string;
	program: string;
	args?: string[];
	cwd?: string;
}

export interface DebugTestTarget {
	name: string;
	path: string;
	select: string;
	cwd?: string;
}

function launchConfiguration(target: DebugTarget): vscode.DebugConfiguration {
	return { type: MaxonDebugType, request: LaunchRequest, ...target };
}

function testLaunchConfiguration(target: DebugTestTarget): vscode.DebugConfiguration {
	return {
		type: MaxonDebugType,
		request: LaunchRequest,
		name: target.name,
		test: { path: target.path, select: target.select },
		cwd: target.cwd
	};
}

export type DebugTestOutcome =
	| { kind: 'verdict'; verdict: MaxonTestVerdict; }
	| { kind: 'ended'; reason: string; }
	| { kind: 'cancelled'; };

interface PendingTestRun {
	verdict?: MaxonTestVerdict;
	refusal?: string;
	session?: vscode.DebugSession;
	stopRequested: boolean;
	finish(outcome: DebugTestOutcome): void;
}

const pendingRuns = new Map<string, PendingTestRun>();

function pendingRunOf(session: vscode.DebugSession): { token: string; pending: PendingTestRun; } | undefined {
	const token = session.configuration[DebugRunTokenKey];
	const pending = typeof token === 'string' ? pendingRuns.get(token) : undefined;
	return pending ? { token, pending } : undefined;
}

function endedOutcome(pending: PendingTestRun): DebugTestOutcome {
	if (pending.verdict !== undefined) {
		return { kind: 'verdict', verdict: pending.verdict };
	}

	return { kind: 'ended', reason: pending.refusal ?? 'The debug session ended before the test reported a verdict.' };
}

function stopSession(session: vscode.DebugSession): void {
	vscode.debug.stopDebugging(session).then(
		undefined,
		error => log(`Could not stop the debug session '${session.name}': ${error}`)
	);
}

function stopPendingRun(pending: PendingTestRun): void {
	pending.stopRequested = true;
	if (pending.session) stopSession(pending.session);
}

export async function debugTestToVerdict(
	folder: vscode.WorkspaceFolder | undefined,
	target: DebugTestTarget,
	options: vscode.DebugSessionOptions,
	cancellation: vscode.CancellationToken
): Promise<DebugTestOutcome> {
	if (cancellation.isCancellationRequested) return { kind: 'cancelled' };

	const token = randomUUID();
	const ended = new Promise<DebugTestOutcome>(resolve => pendingRuns.set(token, { stopRequested: false, finish: resolve }));
	const stopOnCancellation = cancellation.onCancellationRequested(() => {
		const pending = pendingRuns.get(token);
		if (pending) stopPendingRun(pending);
	});

	try {
		const config = { ...testLaunchConfiguration(target), [DebugRunTokenKey]: token };
		const outcome = await startedToVerdict(folder, config, options, token, ended);
		return cancellation.isCancellationRequested ? { kind: 'cancelled' } : outcome;
	} finally {
		stopOnCancellation.dispose();
	}
}

async function startedToVerdict(
	folder: vscode.WorkspaceFolder | undefined,
	config: vscode.DebugConfiguration,
	options: vscode.DebugSessionOptions,
	token: string,
	ended: Promise<DebugTestOutcome>
): Promise<DebugTestOutcome> {
	let started: boolean;
	try {
		started = await vscode.debug.startDebugging(folder, config, options);
	} catch (error) {
		pendingRuns.delete(token);
		return { kind: 'ended', reason: `VS Code could not start the debug session: ${error}` };
	}

	const pending = pendingRuns.get(token);
	if (!started && pending) {
		pendingRuns.delete(token);
		return { kind: 'ended', reason: pending.refusal ?? 'VS Code did not start the debug session.' };
	}

	return ended;
}

function activeSourceTarget(): DebugTarget | undefined {
	const document = vscode.window.activeTextEditor?.document;
	if (!document || document.uri.scheme !== 'file' || !isProgramSource(document.uri.fsPath)) {
		return undefined;
	}

	return { name: `Debug ${path.basename(document.uri.fsPath)}`, program: document.uri.fsPath };
}

function projectTarget(folder: vscode.WorkspaceFolder | undefined): DebugTarget | undefined {
	const root = (folder ?? vscode.workspace.workspaceFolders?.[0])?.uri.fsPath;
	if (!root || !holdsProjectFile(root)) {
		return undefined;
	}

	return { name: `Debug ${path.basename(root)}`, program: root };
}

function debugTargets(folder: vscode.WorkspaceFolder | undefined): DebugTarget[] {
	return [activeSourceTarget(), projectTarget(folder)].filter((target): target is DebugTarget => target !== undefined);
}

class MaxonDebugConfigurationProvider implements vscode.DebugConfigurationProvider {
	resolveDebugConfiguration(folder: vscode.WorkspaceFolder | undefined, config: vscode.DebugConfiguration): vscode.DebugConfiguration | undefined {
		const refusal = untrustedDebugRefusal(vscode.workspace.isTrusted);
		if (refusal) {
			vscode.window.showErrorMessage(refusal);
			return undefined;
		}

		if (config.test !== undefined) {
			return config;
		}

		if (typeof config.program === 'string' && config.program.trim() !== '') {
			return config;
		}

		const target = debugTargets(folder)[0];
		if (!target) {
			vscode.window.showErrorMessage(NoProgramMessage);
			return undefined;
		}

		log(`Debugging ${target.program}: the launch configuration names no program`);
		return { ...launchConfiguration(target), ...config, program: target.program };
	}
}

class MaxonDynamicDebugConfigurationProvider implements vscode.DebugConfigurationProvider {
	provideDebugConfigurations(folder: vscode.WorkspaceFolder | undefined): vscode.DebugConfiguration[] {
		return debugTargets(folder).map(target => launchConfiguration(target));
	}
}

class MaxonDebugAdapterFactory implements vscode.DebugAdapterDescriptorFactory {
	constructor(private readonly sessionCompiler: SessionCompilerSource) { }

	async createDebugAdapterDescriptor(session: vscode.DebugSession): Promise<vscode.DebugAdapterDescriptor> {
		const refusal = untrustedDebugRefusal(vscode.workspace.isTrusted);
		if (refusal) {
			throw new Error(refusal);
		}

		const compiler = await this.sessionCompiler();
		if (!compiler) {
			throw new Error(NoCompilerMessage);
		}

		const cwd = session.workspaceFolder?.uri.fsPath;
		const start = debugAdapterStart(compiler.path);
		log(`Starting ${start.command} ${start.args.join(' ')} for '${session.name}'${cwd ? ` in ${cwd}` : ''}`);
		return new vscode.DebugAdapterExecutable(start.command, start.args, cwd ? { cwd } : undefined);
	}
}

export function registerDebugging(sessionCompiler: SessionCompilerSource): vscode.Disposable {
	const disposables: vscode.Disposable[] = [
		vscode.debug.registerDebugAdapterDescriptorFactory(MaxonDebugType, new MaxonDebugAdapterFactory(sessionCompiler)),
		vscode.debug.registerDebugConfigurationProvider(MaxonDebugType, new MaxonDebugConfigurationProvider()),
		vscode.debug.registerDebugConfigurationProvider(
			MaxonDebugType,
			new MaxonDynamicDebugConfigurationProvider(),
			vscode.DebugConfigurationProviderTriggerKind.Dynamic
		),
		vscode.debug.registerDebugAdapterTrackerFactory(MaxonDebugType, {
			createDebugAdapterTracker(session) {
				const run = pendingRunOf(session);
				let answered = false;

				return {
					onDidSendMessage: message => {
						answered = true;
						if (!run) return;

						if (message.type === 'event' && message.event === MaxonTestVerdictEvent) {
							const verdict = parseMaxonTestVerdict(message.body);
							if (verdict !== undefined) run.pending.verdict = verdict;
						} else if (message.type === 'response' && message.command === LaunchRequest && message.success === false) {
							run.pending.refusal = `The debug adapter refused to launch '${session.name}': ${message.message}`;
						}
					},
					// An adapter that ends before its first message is a compiler that refused its command line, as a language server does.
					onExit: () => {
						if (answered) return;

						log(NoDebugAdapterMessage);
						if (run) {
							run.pending.refusal = NoDebugAdapterMessage;
						} else {
							void vscode.window.showErrorMessage(NoDebugAdapterMessage);
						}
					}
				};
			}
		}),
		vscode.debug.onDidStartDebugSession(session => {
			const run = pendingRunOf(session);
			if (!run) return;

			run.pending.session = session;
			if (run.pending.stopRequested) stopSession(session);
		}),
		vscode.debug.onDidTerminateDebugSession(session => {
			const run = pendingRunOf(session);
			if (!run) return;

			pendingRuns.delete(run.token);
			run.pending.finish(endedOutcome(run.pending));
		})
	];

	return new vscode.Disposable(() => disposables.forEach(d => d.dispose()));
}
