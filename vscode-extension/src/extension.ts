import * as cp from 'child_process';
import * as fs from 'fs';
import * as os from 'os';
import * as path from 'path';
import * as vscode from 'vscode';
import {
	CloseAction,
	ErrorHandler,
	LanguageClient,
	LanguageClientOptions,
	RevealOutputChannelOn,
	ServerOptions,
	State
} from 'vscode-languageclient/node';
import {
	CompilerSearch,
	CompilerSource,
	compilerBinaryName,
	compilerToRestartOn,
	isExecutableFile,
	locateCompiler,
	LookupNotice,
	noLanguageServerMessage
} from './compilerLocator';
import { claudePluginFlag, ClaudePluginChoice, ClaudePluginName, firstRunnable, InstallMessages, installMessages, installRoot, installRootUnavailable, installedCompilerPath, parsePrintedRoot, printRootFlag } from './installerOptions';
import { log, initLogger } from './logger';
import { RestartCoordinator } from './restartCoordinator';
import { CompilerExplorerViewProvider } from './compilerExplorerPanel';
import { requestSessionCompiler, SessionCompiler } from './sessionCompiler';
import { registerSpecTestController, SpecTestController } from './specTestController';
import { registerUnitTestController, UnitTestController } from './testController';
import { trustGrantedParams, trustInitializationOptions, WorkspaceTrustNotificationMethod } from './workspaceTrust';

interface ExtensionState {
	client: MaxonLanguageClient;
	compilerExecutable: string;
	clientOptions: LanguageClientOptions;
	// Why the language server is not running, when it could not be started.
	serverProblem: string | undefined;
}

interface SpecSuite {
	checkout: string;
	tests: SpecTestController;
	registration: vscode.Disposable;
}

let state: ExtensionState | undefined;
let statusBarItem: vscode.StatusBarItem | undefined;
let clientSubscriptions: vscode.Disposable[] = [];
let unitTests: UnitTestController | undefined;
let specSuite: SpecSuite | undefined;

const ProjectLoadingNotification = 'maxon/projectLoading';
const RestartLanguageServerCommand = 'maxon.restartLanguageServer';
const ShowLanguageServerOutputCommand = 'maxon.showLanguageServerOutput';

interface ProjectLoadingParams {
	rootPath: string;
	loading: boolean;
}

const loadingProjectRoots = new Set<string>();

const isWindows = os.platform() === 'win32';
const CompilerCommand = 'maxon';
const LanguageServerCommand = 'lsp';
const ClaudeCommand = 'claude';

export function getClient(): LanguageClient | undefined {
	return state?.client;
}

function workspaceTrustGranted(): void {
	const client = state?.client;
	if (client && client.state !== State.Stopped) {
		client.sendNotification(WorkspaceTrustNotificationMethod, trustGrantedParams()).catch(
			error => log(`Could not tell the language server the workspace is trusted: ${error}`)
		);
	}

	// Listing a test runs its project's `.maxproj`, so an untrusted workspace has none listed yet.
	void unitTests?.discover();
	void reconsiderCompiler();
}

interface ProjectInfo {
	rootPath: string;
	isSingleFile: boolean;
	fileCount: number;
}

interface ListProjectsResponse {
	projects: ProjectInfo[];
}

let lastClientState: State = State.Stopped;
type ProjectsView =
	| { kind: 'loading'; }
	| { kind: 'loaded'; projects: ProjectInfo[]; }
	| { kind: 'unavailable'; reason: string; };

let projectsView: ProjectsView = { kind: 'loading' };
let projectRefreshTimer: NodeJS.Timeout | undefined;

function buildTooltip(): vscode.MarkdownString {
	const md = new vscode.MarkdownString(undefined, true);
	// Root paths are interpolated into this Markdown, so trust covers these two command links alone.
	md.isTrusted = { enabledCommands: [RestartLanguageServerCommand, ShowLanguageServerOutputCommand] };
	md.supportThemeIcons = true;

	const stateLabel =
		lastClientState === State.Running ? '$(check) Running' :
		lastClientState === State.Starting ? '$(sync~spin) Starting…' :
		'$(error) Stopped';
	md.appendMarkdown(`**Maxon Language Server** — ${stateLabel}\n\n`);

	appendCompiler(md);

	if (lastClientState === State.Running) {
		appendProjects(md);
	}

	md.appendMarkdown('\n\n---\n\n');
	md.appendMarkdown(`[$(debug-restart) Restart](command:${RestartLanguageServerCommand} "Restart the Maxon Language Server")`);
	md.appendMarkdown(' · ');
	md.appendMarkdown(`[$(output) Show Output](command:${ShowLanguageServerOutputCommand} "Open the Maxon Language Server output")`);
	return md;
}

function compilerVersionText(client: LanguageClient, clientState: State): string {
	const reported = client.initializeResult?.serverInfo?.version;
	if (reported) {
		return reported;
	}

	switch (clientState) {
		case State.Running:
			return 'unknown (this compiler does not report its version)';
		case State.Starting:
			return 'reported once the language server has started';
		case State.Stopped:
			return 'unknown (the language server is not running)';
		default:
			throw new Error(`compilerVersionText: unhandled client state ${clientState}`);
	}
}

function appendCompiler(md: vscode.MarkdownString) {
	if (!state) return;

	md.appendMarkdown('**Compiler**\n\n');
	md.appendMarkdown('Version: ');
	md.appendText(compilerVersionText(state.client, lastClientState));
	md.appendMarkdown('\n\nLocation: ');
	md.appendText(state.compilerExecutable);
	md.appendMarkdown('\n\n');

	if (state.serverProblem !== undefined) {
		md.appendText(state.serverProblem);
		md.appendMarkdown('\n\n');
	}
}

function appendProjects(md: vscode.MarkdownString) {
	if (loadingProjectRoots.size > 0) {
		md.appendMarkdown('**Loading projects**\n\n');
		for (const root of loadingProjectRoots) {
			md.appendMarkdown(`- $(sync~spin) \`${root}\`\n`);
		}
		md.appendMarkdown('\n');
	}

	switch (projectsView.kind) {
		case 'loading':
			md.appendMarkdown('_Loading projects…_');
			return;
		case 'unavailable':
			md.appendMarkdown('_Could not list the loaded projects:_ ');
			md.appendText(projectsView.reason);
			return;
		case 'loaded':
			break;
		default:
			throw new Error(`appendProjects: unhandled projects view ${JSON.stringify(projectsView)}`);
	}

	if (projectsView.projects.length === 0) {
		md.appendMarkdown('_No projects loaded_');
		return;
	}

	md.appendMarkdown('**Loaded projects**\n\n');
	for (const p of projectsView.projects) {
		md.appendMarkdown(projectLine(p));
	}
}

function projectLine(p: ProjectInfo): string {
	if (p.isSingleFile) {
		return `- \`${p.rootPath}\`\n`;
	}

	const fileText = p.fileCount === 1 ? '1 file' : `${p.fileCount} files`;
	return `- \`${p.rootPath}\` _(project, ${fileText})_\n`;
}

function updateStatusBar() {
	if (!statusBarItem) return;
	switch (lastClientState) {
		case State.Running:
			statusBarItem.text = '$(maxon-logo)';
			statusBarItem.backgroundColor = loadingProjectRoots.size > 0
				? new vscode.ThemeColor('statusBarItem.warningBackground')
				: undefined;
			break;
		case State.Starting:
			statusBarItem.text = '$(sync~spin)';
			statusBarItem.backgroundColor = undefined;
			break;
		case State.Stopped:
			statusBarItem.text = '$(maxon-logo)';
			statusBarItem.backgroundColor = new vscode.ThemeColor('statusBarItem.errorBackground');
			break;
		default:
			throw new Error(`updateStatusBar: unhandled client state ${lastClientState}`);
	}
	statusBarItem.tooltip = buildTooltip();
}

async function refreshProjects() {
	const client = state?.client;
	if (!client || client.state !== State.Running) {
		projectsView = { kind: 'loading' };
		updateStatusBar();
		return;
	}
	try {
		const response = await client.sendRequest<ListProjectsResponse>('maxon/listProjects', {});
		if (!Array.isArray(response?.projects)) {
			throw new Error(`the answer has no projects list: ${JSON.stringify(response)}`);
		}
		projectsView = { kind: 'loaded', projects: response.projects };
	} catch (error) {
		log(`maxon/listProjects failed: ${error}`);
		projectsView = { kind: 'unavailable', reason: error instanceof Error ? error.message : String(error) };
	}
	updateStatusBar();
}

function scheduleProjectRefresh() {
	if (projectRefreshTimer) clearTimeout(projectRefreshTimer);
	projectRefreshTimer = setTimeout(() => refreshProjects(), 500);
}

function disposeClientSubscriptions() {
	for (const subscription of clientSubscriptions) {
		subscription.dispose();
	}
	clientSubscriptions = [];
}

function subscribeToClient(client: LanguageClient) {
	disposeClientSubscriptions();
	loadingProjectRoots.clear();
	applyClientState(client.state);
	clientSubscriptions.push(
		client.onDidChangeState((e) => applyClientState(e.newState)),
		client.onNotification(ProjectLoadingNotification, onProjectLoading)
	);
}

function applyClientState(newState: State) {
	lastClientState = newState;
	if (newState !== State.Running) {
		projectsView = { kind: 'loading' };
		loadingProjectRoots.clear();
	}
	updateStatusBar();
	if (newState === State.Running) {
		scheduleProjectRefresh();
	}
}

function onProjectLoading(params: ProjectLoadingParams) {
	if (typeof params?.rootPath !== 'string' || typeof params?.loading !== 'boolean') {
		throw new Error(`${ProjectLoadingNotification}: malformed params ${JSON.stringify(params)}`);
	}

	if (params.loading) {
		loadingProjectRoots.add(params.rootPath);
		updateStatusBar();
		return;
	}

	loadingProjectRoots.delete(params.rootPath);
	updateStatusBar();
	scheduleProjectRefresh();
}

/**
 * Remove the server copy (`maxon-lsp`) and its `stdlib` link from global storage, where an install
 * upgraded from an extension that ran the server from a copy still has them. Nothing reads either:
 * the server is the compiler itself, which a rebuild or an install renames aside while it runs.
 *
 * ⛔ The link is removed only if it IS a link — unlinking it leaves the standard library it points at
 * untouched, and anything else in that place is left alone and reported.
 */
async function removeServerCopy(storageDir: string): Promise<void> {
	const copy = path.join(storageDir, isWindows ? 'maxon-lsp.exe' : 'maxon-lsp');
	const link = path.join(storageDir, 'stdlib');

	try {
		await fs.promises.unlink(copy);
		log(`Removed ${copy}`);
	} catch (error) {
		if ((error as NodeJS.ErrnoException).code !== 'ENOENT') {
			log(`Could not remove ${copy}: ${error}`);
		}
	}

	let existing: fs.Stats;
	try {
		existing = await fs.promises.lstat(link);
	} catch {
		return;
	}

	if (!existing.isSymbolicLink()) {
		log(`${link} exists and is not a link; leaving it`);
		return;
	}

	try {
		await fs.promises.unlink(link);
		log(`Removed ${link}`);
	} catch (error) {
		log(`Could not remove ${link}: ${error}`);
	}
}

function serverOptionsFor(compilerExecutable: string): ServerOptions {
	return {
		command: compilerExecutable,
		args: [LanguageServerCommand]
	};
}

// `revealOutputChannelOn: Never` quiets only the client's ordinary error notifications. A start
// failure, a crash with no restart left and a failed restart pass `'force'`, which ignores that
// setting.
//
// A server whose connection ends before it answers `initialize` is a compiler without `maxon lsp`:
// a release before it refuses the command and exits at once. That is told apart by the protocol
// alone, never by what the compiler printed, and is not restarted.
//
// The connection ends in one of two orders, and both must be recorded before `start()` fails. When
// the server exits before `initialize` is written, the write fails and rejects `initialize` at
// once: its output's close is reported only after `start()` has failed.
class MaxonLanguageClient extends LanguageClient {
	private endedUnanswered = false;

	public override error(message: string, data?: any, _showNotification?: boolean | 'force'): void {
		super.error(message, data, false);
	}

	public override createDefaultErrorHandler(maxRestartCount?: number): ErrorHandler {
		const fallback = super.createDefaultErrorHandler(maxRestartCount);
		return {
			error: (error, message, count) => {
				// A message is passed only for a write that failed.
				if (message !== undefined) {
					this.recordEndIfUnanswered();
				}

				return fallback.error(error, message, count);
			},
			closed: () => {
				if (!this.recordEndIfUnanswered()) {
					return fallback.closed();
				}

				return { action: CloseAction.DoNotRestart, handled: true };
			}
		};
	}

	private recordEndIfUnanswered(): boolean {
		if (this.initializeResult !== undefined) {
			return false;
		}

		this.endedUnanswered = true;
		return true;
	}

	get endedBeforeAnswering(): boolean {
		return this.endedUnanswered;
	}
}

function createClient(compilerExecutable: string, clientOptions: LanguageClientOptions): MaxonLanguageClient {
	return new MaxonLanguageClient(
		'maxonLanguageServer',
		'Maxon Language Server',
		serverOptionsFor(compilerExecutable),
		clientOptions
	);
}

function searchFor(): CompilerSearch {
	return {
		configuredPath: vscode.workspace.getConfiguration('maxon').get<string>('serverPath')?.trim() ?? '',
		installRoot: currentInstallRoot(),
		binaryName: compilerBinaryName,
		findOnPath: () => findOnPath(CompilerCommand),
		isExecutable: isExecutableFile
	};
}

async function findCompiler(): Promise<string> {
	const lookup = await locateCompiler(searchFor());

	for (const notice of lookup.notices) {
		reportLookupNotice(notice);
	}

	if (!lookup.choice) {
		return '';
	}

	log(`Using ${CompilerSourceDescriptions[lookup.choice.source]}: ${lookup.choice.executable}`);
	return lookup.choice.executable;
}

const CompilerSourceDescriptions: Record<CompilerSource, string> = {
	setting: 'maxon.serverPath',
	path: 'compiler from PATH',
	install: 'installed compiler'
};

function reportLookupNotice(notice: LookupNotice): void {
	switch (notice.kind) {
		case 'settingPointsAtNothing':
			// ⚠ A SETTING THAT POINTS AT NOTHING IS SAID OUT LOUD rather than skipped. Someone who set it
			// meant it, and silently searching elsewhere hides a typo behind a working editor.
			vscode.window.showWarningMessage(`maxon.serverPath points at nothing: ${notice.configured}`);
			return;
		default:
			throw new Error(`reportLookupNotice: unhandled notice ${JSON.stringify(notice)}`);
	}
}

function currentInstallRoot(): string {
	return installRoot(process.env, os.homedir());
}

/** `command` on PATH, or '' — asked of the OS rather than by walking PATH ourselves. */
async function findOnPath(command: string): Promise<string> {
	const probe = isWindows ? 'where' : 'which';
	return new Promise(resolve => {
		cp.execFile(probe, [command], (err, stdout) => {
			if (err) {
				resolve('');
				return;
			}
			resolve(firstRunnable(stdout, isWindows) ?? '');
		});
	});
}

async function chooseClaudePlugin(): Promise<ClaudePluginChoice> {
	if (!await findOnPath(ClaudeCommand)) {
		return 'skip';
	}

	const InstallPlugin = 'Install Plugin';
	const answer = await vscode.window.showInformationMessage(
		`Claude Code is installed. Also install its ${ClaudePluginName} plugin, which gives it the Maxon language server?`,
		{ modal: true },
		InstallPlugin
	);
	return answer === InstallPlugin ? 'install' : 'skip';
}

/**
 * No compiler anywhere: offer to get one, rather than reporting a dead end.
 *
 * ⭐ INSTALL RUNS THE SAME ONE-LINE INSTALLER A PERSON WOULD, for this user, so there is no
 * administrator prompt and nothing to click through. Its output goes to the Maxon output channel.
 * Success is the compiler in the `bin` of the directory the script printed. The scripts move the
 * binary into place last, so a non-zero exit with it there is a completed install, reported as a
 * warning.
 */
async function offerToInstall(): Promise<string> {
	const Locate = 'Locate…';
	const asked = await askInstallRootShowingProgress();
	const root = asked.root;
	const existing = await compilerInstalledIn(root);
	if (existing !== '') {
		log(`Using ${CompilerSourceDescriptions.install}: ${existing}`);
		return existing;
	}

	const messages = installMessages(root);
	const choice = await vscode.window.showErrorMessage(
		'Maxon compiler not found. The extension needs it for diagnostics, completion and formatting.',
		{ modal: true, detail: asked.failure === undefined ? messages.prompt : installRootUnavailable(root, asked.failure) },
		InstallChoice,
		Locate
	);

	if (choice === InstallChoice) {
		return installMaxon(root, messages);
	}

	if (choice === Locate) {
		const picked = await vscode.window.showOpenDialog({
			canSelectFiles: true,
			canSelectMany: false,
			openLabel: 'Use this compiler',
			title: 'Select the maxon executable'
		});
		const chosen = picked?.[0]?.fsPath;
		if (chosen) {
			await vscode.workspace.getConfiguration('maxon').update('serverPath', chosen, vscode.ConfigurationTarget.Global);
			return chosen;
		}
	}

	return '';
}

const InstallChoice = 'Install';

/** The compiler the installer put in `root`, or '' when it put none there. */
async function installMaxon(root: string, messages: InstallMessages): Promise<string> {
	const claudePlugin = await chooseClaudePlugin();
	log(messages.progress);
	const run = await vscode.window.withProgress(
		{ location: vscode.ProgressLocation.Notification, title: messages.progress },
		() => runInstallScript([claudePluginFlag(isWindows, claudePlugin)])
	);
	const ok = run.code === 0;
	const found = await compilerInstalledIn(root);
	if (found !== '') {
		if (ok) {
			log(messages.installed);
			vscode.window.showInformationMessage(messages.installed);
		} else {
			log(messages.installedWithErrors);
			vscode.window.showWarningMessage(messages.installedWithErrors);
		}
		return found;
	}

	const failure = ok ? messages.finishedWithoutCompiler : messages.failed;
	log(failure);
	vscode.window.showErrorMessage(failure);
	return '';
}

// Not awaited: the restart that met the compiler ends while the message waits for an answer.
function offerInstallForNoLanguageServer(compiler: string): void {
	const message = noLanguageServerMessage(compiler);
	log(message);

	void vscode.window.showErrorMessage(message, InstallChoice).then(async choice => {
		if (choice !== InstallChoice) {
			return;
		}

		const asked = await askInstallRootShowingProgress();
		if (await installMaxon(asked.root, installMessages(asked.root)) !== '') {
			await restartClient();
		}
	}).then(undefined, error => log(`The offer to install Maxon for the language server ended: ${error}`));
}

function askInstallRootShowingProgress(): Thenable<InstallRootAnswer> {
	return vscode.window.withProgress(
		{ location: vscode.ProgressLocation.Window, title: 'Asking the Maxon installer where it installs…' },
		askInstallRoot
	);
}

async function compilerInstalledIn(root: string): Promise<string> {
	const candidate = installedCompilerPath(root, compilerBinaryName);
	return await isExecutableFile(candidate) ? candidate : '';
}

const INSTALL_SH = 'https://maxon.dev/install.sh';
const INSTALL_PS1 = 'https://maxon.dev/install.ps1';

interface InstallRootAnswer {
	root: string;
	failure?: string;
}

async function askInstallRoot(): Promise<InstallRootAnswer> {
	try {
		const run = await runInstallScript([printRootFlag(isWindows)]);
		if (run.code !== 0) {
			throw new Error(describeFailedRun(run));
		}
		return { root: parsePrintedRoot(run.stdout) };
	} catch (err) {
		const failure = err instanceof Error ? err.message : String(err);
		log(`Could not ask the installer for its install directory: ${failure}`);
		return { root: currentInstallRoot(), failure };
	}
}

async function runInstallScript(args: string[]): Promise<ScriptRun> {
	if (isWindows) {
		// The script-block form, because `irm | iex` leaves the exit code at 0 whatever happened.
		// `$LASTEXITCODE` starts at 1 because a failed `irm` never runs the script that sets it. UTF-8,
		// because powershell.exe writes redirected stdout in the OEM code page, which garbles a
		// non-ASCII directory printed by `-PrintRoot`.
		const command = `$LASTEXITCODE = 1; $ProgressPreference = 'SilentlyContinue'; [Console]::OutputEncoding = [Text.UTF8Encoding]::new($false); & ([scriptblock]::Create((irm -TimeoutSec ${ScriptFetchTimeoutSeconds} ${INSTALL_PS1}))) ${args.join(' ')}; exit $LASTEXITCODE`;
		return runLogged('powershell.exe', ['-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-Command', command]);
	}

	// Fetched first and piped second, so a failed download is a failure rather than an empty script
	// that `sh` runs successfully.
	const script = await new Promise<string>(resolve => {
		const curlArgs = [
			'--proto', '=https', '--tlsv1.2', '-fsSL',
			'--connect-timeout', String(ScriptConnectTimeoutSeconds),
			'--max-time', String(ScriptFetchTimeoutSeconds),
			INSTALL_SH
		];
		cp.execFile('curl', curlArgs, { maxBuffer: 1 << 20 }, (err, stdout) => {
			if (err) {
				log(`Could not download ${INSTALL_SH}: ${err.message}`);
				resolve('');
				return;
			}
			resolve(stdout);
		});
	});
	if (script === '') {
		return { code: UnrunExitCode, signal: null, stdout: '' };
	}
	return runLogged('/bin/sh', ['-s', '--', ...args], script);
}

interface ScriptRun {
	code: number;
	signal: NodeJS.Signals | null;
	stdout: string;
}

const UnrunExitCode = -1;
// Bounded because the "compiler not found" prompt waits on the `--print-root` ask.
const ScriptConnectTimeoutSeconds = 10;
const ScriptFetchTimeoutSeconds = 60;

function describeFailedRun(run: ScriptRun): string {
	if (run.signal) {
		return `the script was killed by ${run.signal}`;
	}
	return run.code === UnrunExitCode ? 'the script could not be fetched or run' : `the script exited ${run.code}`;
}

function runLogged(command: string, args: string[], stdin?: string): Promise<ScriptRun> {
	return new Promise(resolve => {
		const child = cp.spawn(command, args, { stdio: ['pipe', 'pipe', 'pipe'] });
		let stdout = '';
		child.stdout.setEncoding('utf8');
		child.stderr.setEncoding('utf8');
		child.stdout.on('data', (chunk: string) => {
			stdout += chunk;
			log(chunk.trimEnd());
		});
		child.stderr.on('data', (chunk: string) => log(chunk.trimEnd()));
		child.on('error', err => {
			log(`Could not run ${command}: ${err.message}`);
			resolve({ code: UnrunExitCode, signal: null, stdout });
		});
		child.on('close', (code, signal) => resolve({ code: code ?? UnrunExitCode, signal, stdout }));
		child.stdin.end(stdin ?? '');
	});
}

async function relocateCompiler(active: ExtensionState): Promise<void> {
	const lookup = await locateCompiler(searchFor());
	if (state !== active) {
		return;
	}

	const next = compilerToRestartOn(active.compilerExecutable, lookup);

	if (next !== active.compilerExecutable) {
		log(`The compiler changed: ${active.compilerExecutable} -> ${next}`);
		active.compilerExecutable = next;
	}
}

async function reconsiderCompiler(): Promise<void> {
	const active = state;
	if (!active) return;

	try {
		const lookup = await locateCompiler(searchFor());
		if (state !== active) {
			return;
		}

		for (const notice of lookup.notices) {
			reportLookupNotice(notice);
		}

		if (compilerToRestartOn(active.compilerExecutable, lookup) !== active.compilerExecutable) {
			await restartClient();
		}
	} catch (error) {
		log(`Re-locating the compiler failed: ${error}`);
	}
}

const restarts = new RestartCoordinator(performRestart);

export function restartClient(): Promise<void> {
	return restarts.request();
}

// A client whose start failed refuses `stop()`, and has no server left to stop.
async function stopClient(client: LanguageClient): Promise<void> {
	if (client.state !== State.Stopped) {
		await client.stop();
	}
}

async function performRestart(): Promise<void> {
	const active = state;
	if (!active) {
		throw new Error('Extension not activated yet');
	}

	log('Restarting LSP client...');

	await relocateCompiler(active);

	try {
		log('Stopping existing LSP client');
		await stopClient(active.client);
		log('LSP client stopped');
	} catch (error) {
		log(`Error stopping client: ${error}`);
	}

	if (state !== active) {
		log('The extension was deactivated during the restart; not starting a new client');
		return;
	}

	active.client = createClient(active.compilerExecutable, active.clientOptions);
	subscribeToClient(active.client);

	await startClient(active);
}

// A start that fails because the compiler has no `maxon lsp` is said once, as a message offering
// Install, and the server stays stopped: no other compiler is tried in its place.
async function startClient(active: ExtensionState): Promise<void> {
	const client = active.client;
	active.serverProblem = undefined;

	let failure: unknown;
	try {
		await client.start();
	} catch (error) {
		failure = error ?? new Error('the client refused to start');
	}

	// `start()` resolves when the connection closes during it: the client drops the promise it returns.
	if (failure === undefined && client.state !== State.Running) {
		failure = new Error(`the client is ${State[client.state]} after starting`);
	}

	if (failure !== undefined) {
		if (state === active && active.client === client && client.endedBeforeAnswering) {
			active.serverProblem = noLanguageServerMessage(active.compilerExecutable);
			updateStatusBar();
			offerInstallForNoLanguageServer(active.compilerExecutable);
		}

		log(`LSP client start failed: ${failure}`);
		throw failure;
	}

	log('LSP client started successfully');
	await registerSpecSuiteFor(active);

	// The tests are listed by the compiler the session names, which is known only once the server runs.
	void unitTests?.discover();
}

// The spec suite is shown for the checkout the session names, and only then.
async function registerSpecSuiteFor(active: ExtensionState): Promise<void> {
	let checkout: string | null;
	try {
		checkout = (await requestSessionCompiler(active.client)).checkout;
	} catch (error) {
		log(`Could not ask the language server which checkout its session is for: ${error}`);
		return;
	}

	if (state !== active || specSuite?.checkout === checkout) {
		return;
	}

	disposeSpecSuite();
	if (checkout === null) {
		return;
	}

	log(`The language server's session is for the Maxon checkout ${checkout}; registering its spec suite`);
	const registered = registerSpecTestController(checkout, sessionCompiler);
	specSuite = { checkout, tests: registered, registration: registered.registration };
}

function disposeSpecSuite(): void {
	specSuite?.registration.dispose();
	specSuite = undefined;
}

/** The compiler `maxon/compiler` names, or undefined when no compiler was found to start a server with. */
async function sessionCompiler(): Promise<SessionCompiler | undefined> {
	const active = state;
	if (!active) {
		return undefined;
	}

	// A request to a stopped client would start it again.
	if (active.client.state !== State.Running) {
		throw new Error(active.serverProblem ?? 'The Maxon language server is not running. See the Maxon Language Server output.');
	}

	return requestSessionCompiler(active.client);
}

export function registerCompilerIndependentFeatures(ctx: vscode.ExtensionContext): void {
	registerGuarded('the Test Explorer', () => {
		const registered = registerUnitTestController(sessionCompiler);
		ctx.subscriptions.push(registered.registration);
		unitTests = registered;
	});
}

function registerGuarded(feature: string, register: () => void): void {
	try {
		register();
	} catch (error) {
		log(`Failed to register ${feature}: ${error}`);
		void vscode.window.showErrorMessage(`Maxon could not register ${feature}: ${error}`);
	}
}

export async function activate(ctx: vscode.ExtensionContext) {
	const outputChannel = vscode.window.createOutputChannel('Maxon Language Server');
	initLogger(outputChannel);
	log('Maxon extension activating...');

	// Registered before the compiler is looked for, so the Test Explorer exists even when none is
	// found and activation returns early; it asks for the compiler when it runs.
	registerCompilerIndependentFeatures(ctx);
	ctx.subscriptions.push(vscode.workspace.onDidGrantWorkspaceTrust(workspaceTrustGranted), { dispose: disposeSpecSuite });

	await removeServerCopy(ctx.globalStorageUri.fsPath);

	let compilerExecutable = await findCompiler();

	// Someone who installs this extension from the marketplace often has no compiler at all, and an
	// error naming directories they have never heard of leaves them nothing to do. See
	// `offerToInstall`.
	if (!compilerExecutable) {
		compilerExecutable = await offerToInstall();
	}

	if (!compilerExecutable) {
		log('No Maxon compiler found and none installed');
		return;
	}

	log(`Maxon compiler path: ${compilerExecutable}`);

	const clientOptions: LanguageClientOptions = {
		documentSelector: [
			{ scheme: 'file', language: 'maxon', pattern: '**/*.maxon' },
			{ scheme: 'file', language: 'maxon', pattern: '**/*.maxproj' },
			{ scheme: 'file', language: 'maxon', pattern: '**/*.maxtasks' },
			{ scheme: 'file', language: 'maxon', pattern: '**/*.maxtest' },
			{ scheme: 'file', language: 'maxon', pattern: '**/*.test' }
		],
		synchronize: {
			fileEvents: vscode.workspace.createFileSystemWatcher('**/*.{maxon,maxproj,maxtasks,maxtest,test}'),
			configurationSection: 'maxon'
		},
		initializationOptions: () => trustInitializationOptions(vscode.workspace.isTrusted),
		outputChannel: outputChannel,
		revealOutputChannelOn: RevealOutputChannelOn.Never,
		// Without a handler the client shows a failed `initialize` with `window.showErrorMessage`.
		initializationFailedHandler: (error) => {
			log(`Server initialization failed: ${error instanceof Error ? error.message : JSON.stringify(error)}`);
			return false;
		}
	};

	const client = createClient(compilerExecutable, clientOptions);

	const active: ExtensionState = {
		client,
		compilerExecutable,
		clientOptions,
		serverProblem: undefined
	};
	state = active;

	statusBarItem = vscode.window.createStatusBarItem(vscode.StatusBarAlignment.Right, 100);
	statusBarItem.show();
	ctx.subscriptions.push(statusBarItem);
	ctx.subscriptions.push({ dispose: disposeClientSubscriptions });
	ctx.subscriptions.push({ dispose: () => { if (projectRefreshTimer) clearTimeout(projectRefreshTimer); } });
	subscribeToClient(client);

	// Registered before `client.start()` is awaited: the tooltip links to these commands while the
	// server is still starting.
	ctx.subscriptions.push(
		vscode.commands.registerCommand(RestartLanguageServerCommand, async () => {
			log('Restart language server command invoked');
			try {
				await restartClient();
				vscode.window.showInformationMessage('Maxon Language Server restarted successfully');
			} catch (error) {
				log(`Restart command failed: ${error}`);
			}
		}),
		vscode.commands.registerCommand(ShowLanguageServerOutputCommand, () => outputChannel.show(true))
	);

	ctx.subscriptions.push(
		vscode.window.onDidChangeActiveTextEditor(scheduleProjectRefresh),
		vscode.workspace.onDidSaveTextDocument(scheduleProjectRefresh),
		vscode.workspace.onDidOpenTextDocument(scheduleProjectRefresh),
		vscode.workspace.onDidCloseTextDocument(scheduleProjectRefresh)
	);

	// `startClient` has logged a failure and said what it can; the extension stays active, so a restart
	// can start the server later.
	await startClient(active).catch(() => undefined);

	const compilerExplorerProvider = new CompilerExplorerViewProvider(
		ctx.extensionUri,
		() => state?.client
	);
	ctx.subscriptions.push(
		vscode.window.registerWebviewViewProvider(
			CompilerExplorerViewProvider.viewType,
			compilerExplorerProvider
		)
	);

	const compilerExplorerCommand = vscode.commands.registerCommand(
		'maxon.openCompilerExplorer',
		async () => {
			log('Opening Compiler Explorer');
			await vscode.commands.executeCommand(`${CompilerExplorerViewProvider.viewType}.focus`);
		}
	);

	ctx.subscriptions.push(compilerExplorerCommand);

	const generateIRCommand = vscode.commands.registerCommand(
		'maxon.generateIR',
		async (params: { source: string; filename: string; }) => {
			if (!state?.client) {
				throw new Error('Language server not started');
			}
			return state.client.sendRequest('maxon/generateIR', params);
		}
	);
	ctx.subscriptions.push(generateIRCommand);

	ctx.subscriptions.push(
		vscode.workspace.onDidChangeConfiguration(event => {
			if (event.affectsConfiguration('maxon.serverPath')) {
				void reconsiderCompiler();
			}
		})
	);

	log('Maxon extension activated successfully');

	return { client, getClient, getUnitTests: () => unitTests, getSpecTests: () => specSuite?.tests, serverProblem: () => state?.serverProblem };
}

export function deactivate(): Thenable<void> | undefined {
	log('Maxon extension deactivating...');
	if (!state) {
		return undefined;
	}
	const stopPromise = stopClient(state.client);
	state = undefined;
	return stopPromise;
}
